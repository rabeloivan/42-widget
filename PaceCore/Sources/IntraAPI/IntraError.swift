import Foundation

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

/// Saved as a short text, such as "offline" or "http 503".
extension IntraError: Codable {
    private static let plain: [String: IntraError] = [
        "notLoggedIn": .notLoggedIn, "invalidClient": .invalidClient, "sessionExpired": .sessionExpired,
        "badCallback": .badCallback, "rateLimited": .rateLimited, "offline": .offline, "unexpected": .unexpected,
    ]

    /// An unknown code must not make the whole file unreadable.
    public init(from decoder: Decoder) throws {
        let code = try decoder.singleValueContainer().decode(String.self)
        if code.hasPrefix("http "), let status = Int(code.dropFirst(5)) {
            self = .http(status)
        } else {
            self = Self.plain[code] ?? .unexpected
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        if case .http(let status) = self {
            try container.encode("http \(status)")
        } else {
            try container.encode(Self.plain.first { $0.value == self }?.key ?? "unexpected")
        }
    }
}
