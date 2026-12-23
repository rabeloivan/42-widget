import Foundation
import IntraAPI

/// Latest intra data and, if the last attempt failed, the reason.
struct IntraState: Codable, Equatable {
    var snapshot: IntraSnapshot?
    var error: String?
    var needsLogin = false
}

enum IntraSync {
    static var saved: IntraState { SharedFile.intra.load() ?? IntraState() }

    /// Fetches from the intra if the saved data is older than `age` seconds.
    /// On failure, keeps the previous data.
    static func refresh(ifOlderThan age: TimeInterval = 0) async -> IntraState {
        var state = saved
        guard KeychainStore().loadToken() != nil else { return state }
        if let last = state.snapshot?.fetchedAt, state.error == nil, Date.now.timeIntervalSince(last) < age { return state }

        do {
            state = IntraState(snapshot: try await IntraClient(store: KeychainStore()).fetchSnapshot())
        } catch is CancellationError {
            return state
        } catch {
            state.error = error is URLError ? "Sem ligação ao intra." : error.localizedDescription
            state.needsLogin = (error as? IntraError)?.needsUser ?? false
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
        level?.formatted(.number.precision(.fractionLength(2)).locale(Locale(identifier: "pt_PT"))) ?? "–"
    }

    var projectText: String {
        guard let first = projects.first else { return "Nenhum" }
        return projects.count > 1 ? "\(first.name) +\(projects.count - 1)" : first.name
    }
}
