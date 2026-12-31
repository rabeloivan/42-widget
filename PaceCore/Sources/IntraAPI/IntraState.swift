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
