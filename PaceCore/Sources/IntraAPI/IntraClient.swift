import Foundation

public struct Credentials: Codable, Equatable, Sendable {
    public var uid: String
    public var secret: String
    public init(uid: String, secret: String) {
        self.uid = uid
        self.secret = secret
    }
}

public struct Token: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date
}

/// Where the secret and the token live (the Keychain, in the app).
public protocol SecretStore: Sendable {
    func loadCredentials() -> Credentials?
    func loadToken() -> Token?
    func save(_ token: Token) throws
}

public enum IntraError: LocalizedError, Equatable, Sendable {
    case notLoggedIn, invalidClient, sessionExpired, badCallback, rateLimited, offline, unexpected, http(Int)

    /// Any error of a refresh, reduced to one that can be saved and translated later.
    public init(_ error: any Error) {
        self = error as? IntraError ?? (error is URLError ? .offline : .unexpected)
    }

    static let resources = Bundle.module

    public var errorDescription: String? { message(in: Self.resources) }

    func message(in bundle: Bundle) -> String {
        switch self {
        case .notLoggedIn: String(localized: "error.notLoggedIn", bundle: bundle)
        case .invalidClient: String(localized: "error.invalidClient", bundle: bundle)
        case .sessionExpired: String(localized: "error.sessionExpired", bundle: bundle)
        case .badCallback: String(localized: "error.badCallback", bundle: bundle)
        case .rateLimited: String(localized: "error.rateLimited", bundle: bundle)
        case .offline: String(localized: "error.offline", bundle: bundle)
        case .unexpected: String(localized: "error.unexpected", bundle: bundle)
        case .http(let code): String(localized: "error.http \(code)", bundle: bundle)
        }
    }

    /// Needs an action in the app; retrying will not help.
    public var needsUser: Bool { [.notLoggedIn, .invalidClient, .sessionExpired].contains(self) }
}

public struct IntraClient: Sendable {
    public typealias Transport = @Sendable (URLRequest) async throws -> (Data, HTTPURLResponse)

    public static let callbackScheme = "widget42"
    private static let redirectURI = "widget42://callback"
    private static let host = "https://api.intra.42.fr"

    private let store: any SecretStore
    private let transport: Transport
    private let now: @Sendable () -> Date
    private let spacing: Duration

    /// `spacing` keeps the client under the limit of 2 requests per second.
    public init(
        store: any SecretStore,
        transport: @escaping Transport = IntraClient.urlSession,
        now: @escaping @Sendable () -> Date = { .now },
        spacing: Duration = .milliseconds(600)
    ) {
        self.store = store
        self.transport = transport
        self.now = now
        self.spacing = spacing
    }

    /// `/v2/me` includes the email and phone, so responses must not reach the disk cache.
    static let session: URLSession = {
        // Earlier builds used the shared session, which may have left some there.
        URLCache.shared.removeAllCachedResponses()
        return URLSession(configuration: .ephemeral)
    }()

    public static let urlSession: Transport = { request in
        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw URLError(.badServerResponse) }
        return (data, http)
    }

    // MARK: Login

    public func authorizeURL(state: String) throws -> URL {
        guard let credentials = store.loadCredentials() else { throw IntraError.notLoggedIn }
        let query = Self.form([
            ("client_id", credentials.uid), ("redirect_uri", Self.redirectURI),
            ("response_type", "code"), ("scope", "public"), ("state", state),
        ])
        return URL(string: "\(Self.host)/oauth/authorize?\(query)")!
    }

    public func finishLogin(callback: URL, state: String) async throws {
        let items = URLComponents(url: callback, resolvingAgainstBaseURL: false)?.queryItems ?? []
        func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
        guard value("state") == state, let code = value("code") else { throw IntraError.badCallback }
        _ = try await requestToken([
            ("grant_type", "authorization_code"), ("code", code),
            ("redirect_uri", Self.redirectURI), ("state", state),
        ])
    }

    private func requestToken(_ fields: [(String, String)]) async throws -> Token {
        struct Response: Decodable { var accessToken: String; var refreshToken: String; var expiresIn: Double }
        struct Failure: Decodable { var error: String? }

        guard let credentials = store.loadCredentials() else { throw IntraError.notLoggedIn }
        var request = URLRequest(url: URL(string: "\(Self.host)/oauth/token")!)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.httpBody = Data(
            Self.form(
                fields + [("client_id", credentials.uid), ("client_secret", credentials.secret)]
            ).utf8)

        let (data, response) = try await transport(request)
        guard response.statusCode == 200 else {
            switch (try? JSONDecoder.intra.decode(Failure.self, from: data))?.error {
            case "invalid_client": throw IntraError.invalidClient
            case "invalid_grant": throw IntraError.sessionExpired
            default: throw response.statusCode == 429 ? IntraError.rateLimited : .http(response.statusCode)
            }
        }
        let body = try JSONDecoder.intra.decode(Response.self, from: data)
        let token = Token(
            accessToken: body.accessToken, refreshToken: body.refreshToken,
            expiresAt: now().addingTimeInterval(body.expiresIn))
        // Logged out during the request: do not bring the session back.
        guard store.loadCredentials() == credentials else { throw IntraError.notLoggedIn }
        try store.save(token)
        return token
    }

    /// Renews the token, unless the app or the widget has already done it meanwhile.
    private func renew(_ old: Token) async throws -> Token {
        if let current = store.loadToken(), current != old { return current }
        do {
            return try await requestToken([("grant_type", "refresh_token"), ("refresh_token", old.refreshToken)])
        } catch IntraError.sessionExpired {
            if let current = store.loadToken(), current != old { return current }
            throw IntraError.sessionExpired
        }
    }

    // MARK: Data

    public func fetchSnapshot() async throws -> IntraSnapshot {
        let me: MeResponse = try await get("/v2/me")
        let upcoming = "filter[future]=true&sort=begin_at&page[size]=10"
        let evaluations: [ScaleTeamResponse]? = try await optional("/v2/me/scale_teams?\(upcoming)")
        let registered: [EventResponse]? = try await optional("/v2/users/\(me.id)/events?\(upcoming)")
        var events: [EventResponse]?
        if let campus = me.campusID {
            events = try await optional("/v2/campus/\(campus)/cursus/\(commonCoreCursus)/events?\(upcoming)")
        }
        let campusDays: [String: String]? = try await optional("/v2/users/\(me.id)/locations_stats")
        // Enough for the current week in any time zone.
        let firstDay = now().addingTimeInterval(-14 * 86_400).formatted(.iso8601.year().month().day())

        return IntraSnapshot(
            fetchedAt: now(),
            login: me.login,
            level: me.commonCore?.level,
            correctionPoints: me.correctionPoint,
            wallet: me.wallet,
            projects: me.activeProjects,
            evaluations: evaluations?.map { $0.evaluation(me: me) }.sorted { $0.beginAt < $1.beginAt },
            events: Self.merge(events, registered: registered),
            cursusBeginAt: me.commonCore?.beginAt,
            blackholedAt: me.commonCore?.blackholedAt,
            campusTime: campusDays.map { campusSeconds($0, since: firstDay) },
            finishedProjects: me.finishedProjects
        )
    }

    /// Campus events plus the ones the user registered for, which may be further ahead than the first page.
    private static func merge(_ events: [EventResponse]?, registered: [EventResponse]?) -> [IntraSnapshot.Event]? {
        guard events != nil || registered != nil else { return nil }
        let mine = Set((registered ?? []).map(\.id))
        let others = (events ?? []).filter { !mine.contains($0.id) }
        return ((registered ?? []) + others)
            .map {
                .init(
                    id: $0.id, name: $0.name, beginAt: $0.beginAt, location: $0.location,
                    isRegistered: registered == nil ? nil : mine.contains($0.id))
            }
            .sorted { $0.beginAt < $1.beginAt }
    }

    /// `nil` if it fails: only `/v2/me` is required. Tries once more after "too many requests",
    /// because the app and the widget share the limit.
    private func optional<T: Decodable>(_ path: String) async throws -> T? {
        try await Task.sleep(for: spacing)
        do {
            return try await get(path)
        } catch IntraError.rateLimited {
            try await Task.sleep(for: spacing * 2)
            return try? await get(path)
        } catch {
            return nil
        }
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        guard var token = store.loadToken() else { throw IntraError.notLoggedIn }
        if token.expiresAt < now().addingTimeInterval(60) { token = try await renew(token) }

        var (data, response) = try await send(path, token: token)
        if response.statusCode == 401 {
            token = try await renew(token)
            (data, response) = try await send(path, token: token)
        }
        switch response.statusCode {
        case 200: return try JSONDecoder.intra.decode(T.self, from: data)
        case 401: throw IntraError.sessionExpired
        case 429: throw IntraError.rateLimited
        default: throw IntraError.http(response.statusCode)
        }
    }

    private func send(_ path: String, token: Token) async throws -> (Data, HTTPURLResponse) {
        let escaped = path.replacingOccurrences(of: "[", with: "%5B").replacingOccurrences(of: "]", with: "%5D")
        var request = URLRequest(url: URL(string: Self.host + escaped)!)
        request.setValue("Bearer \(token.accessToken)", forHTTPHeaderField: "Authorization")
        return try await transport(request)
    }

    private static func form(_ fields: [(String, String)]) -> String {
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        return fields.map { "\($0)=\($1.addingPercentEncoding(withAllowedCharacters: allowed)!)" }.joined(separator: "&")
    }
}
