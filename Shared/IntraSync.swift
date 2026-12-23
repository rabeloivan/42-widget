import Foundation
import IntraAPI

enum IntraSync {
    static var saved: IntraState { SharedFile.intra.load() ?? IntraState() }

    /// Fetches from the intra if the saved data is older than `age` seconds.
    /// On failure, keeps the previous data.
    static func refresh(ifOlderThan age: TimeInterval = 0) async -> IntraState {
        var state = saved
        guard KeychainStore().loadToken() != nil else { return state }
        if let last = state.snapshot?.fetchedAt, state.message == nil, Date.now.timeIntervalSince(last) < age { return state }

        do {
            state = IntraState(snapshot: try await IntraClient(store: KeychainStore()).fetchSnapshot())
        } catch is CancellationError {
            return state
        } catch {
            state = IntraState(snapshot: state.snapshot, failure: IntraError(error))
        }
        // Logged out during the fetch: do not bring the deleted data back.
        guard KeychainStore().loadCredentials() != nil else { return saved }
        try? SharedFile.intra.save(state)
        return state
    }

    static func logOut() {
        KeychainStore().deleteAll()
        SharedFile.intra.delete()
    }
}

extension IntraSnapshot {
    var levelText: String {
        level.map(Campus.format.level) ?? "–"
    }

    var projectText: String {
        guard let first = projects.first else { return String(localized: "None") }
        return projects.count > 1 ? "\(first.name) +\(projects.count - 1)" : first.name
    }
}
