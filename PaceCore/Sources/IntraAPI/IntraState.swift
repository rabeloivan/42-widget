import Foundation

/// Latest intra data and, if the last attempt failed, the reason. Saved as JSON.
public struct IntraState: Codable, Equatable, Sendable {
    public var snapshot: IntraSnapshot?
    /// The kind of error, not its text, so the message follows the current language.
    public private(set) var failure: IntraError?
    /// Text saved by versions before `failure` existed. Only read; the next refresh drops it.
    private var error: String?
    public private(set) var needsLogin = false

    public init(snapshot: IntraSnapshot? = nil, failure: IntraError? = nil) {
        self.snapshot = snapshot
        self.failure = failure
        needsLogin = failure?.needsUser ?? false
    }

    /// `nil` if the last attempt worked.
    public var message: String? { failure?.errorDescription ?? error }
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
