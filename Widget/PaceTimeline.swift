import IntraAPI
import PaceCore
import WidgetKit

struct PaceEntry: TimelineEntry {
    let date: Date
    let settings: PaceSettings?
    var intra = IntraState()

    var today: Day { Day(date, in: Campus.timeZone) }
    /// The app may not have been opened since a missed deadline.
    var current: PaceSettings? { settings?.updated(on: today) }
}

struct PaceProvider: TimelineProvider {
    func placeholder(in context: Context) -> PaceEntry { PaceEntry(date: .now, settings: .sample, intra: .sample) }

    func getSnapshot(in context: Context, completion: @escaping (PaceEntry) -> Void) {
        if context.isPreview {
            completion(placeholder(in: context))
        } else {
            completion(PaceEntry(date: .now, settings: PaceStore.load(), intra: IntraSync.saved))
        }
    }

    func getTimeline(in context: Context, completion: @escaping @Sendable (Timeline<PaceEntry>) -> Void) {
        Task {
            let intra = await IntraSync.refresh(ifOlderThan: 20 * 60)
            let settings = PaceStore.load()
            // One entry now and one at each midnight, so the countdown changes without a network.
            let today = Campus.today
            let midnights = (1...7).map { today.adding($0).campusDate }
            let entries = ([Date.now] + midnights).map { PaceEntry(date: $0, settings: settings, intra: intra) }
            // Without an intra session there is nothing to fetch. A failed first fetch is retried.
            let loggedOut = intra.snapshot == nil && KeychainStore().loadToken() == nil
            completion(Timeline(entries: entries, policy: loggedOut ? .atEnd : .after(.now + 45 * 60)))
        }
    }
}
