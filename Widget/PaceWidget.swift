import IntraAPI
import PaceCore
import SwiftUI
import WidgetKit

struct PaceEntry: TimelineEntry {
    let date: Date
    let settings: PaceSettings?
    var intra = IntraState()

    var today: Day { Day(date, in: Campus.timeZone) }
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

extension IntraState {
    /// Made-up data, only for the widget gallery.
    static var sample: IntraState {
        IntraState(snapshot: IntraSnapshot(
            fetchedAt: .now, level: 2.42, correctionPoints: 5, wallet: 42,
            projects: [.init(id: 1, name: "push_swap", status: "in_progress")],
            evaluations: [.init(id: 1, beginAt: .now + 7200, project: "ft_printf", isEvaluator: true)],
            events: [.init(id: 1, name: String(localized: "Talk"), beginAt: .now + 90_000, location: nil)]))
    }
}

extension PaceSettings {
    /// Made-up data, only for the widget gallery.
    static var sample: PaceSettings {
        let today = Campus.today
        return PaceSettings(
            plan: PacePlan(kickoff: today.adding(-40), pace: .months15),
            milestone: .m1,
            milestoneStartedOn: today.adding(-25)
        )
    }
}

struct PaceWidgetView: View {
    @Environment(\.widgetFamily) private var family
    let entry: PaceEntry

    var body: some View {
        Group {
            if let settings = entry.settings {
                let status = settings.status(on: entry.today)
                switch family {
                case .systemMedium: MediumView(settings: settings, status: status, intra: entry.intra, now: entry.date)
                case .systemLarge: LargeView(settings: settings, status: status, intra: entry.intra, now: entry.date)
                default: SmallView(settings: settings, status: status)
                }
            } else {
                VStack(spacing: 6) {
                    Image(systemName: "gearshape").font(.title2).foregroundStyle(Color.pace)
                    Text("Open the app to set it up").font(.caption).multilineTextAlignment(.center)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .environment(\.colorScheme, .dark)
        // The widget cannot grow or scroll, so larger text would be cut off.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .containerBackground(Color.paceBackground, for: .widget)
    }
}

private struct SmallView: View {
    let settings: PaceSettings
    let status: MilestoneStatus

    var body: some View {
        VStack(spacing: 6) {
            DaysRing(status: status).widgetAccentable()
            HStack {
                Text(verbatim: "M\(status.milestone.rawValue) · \(status.deadline.shortText)").fontWeight(.semibold)
                Spacer(minLength: 4)
                Text(verbatim: "P\(settings.plan.pace.rawValue)").foregroundStyle(.secondary)
            }
            .font(.caption)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
    }
}

private struct MediumView: View {
    let settings: PaceSettings
    let status: MilestoneStatus
    let intra: IntraState
    let now: Date

    var body: some View {
        HStack(spacing: 16) {
            DaysRing(status: status).aspectRatio(1, contentMode: .fit).widgetAccentable()
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text("Milestone \(status.milestone.rawValue)").font(.headline).lineLimit(1).minimumScaleFactor(0.7)
                    Spacer(minLength: 4)
                    Text("Pace \(settings.plan.pace.rawValue)").font(.caption).foregroundStyle(.secondary).lineLimit(1)
                }
                InfoRow(label: String(localized: "Deadline"), value: status.deadline.fullText)
                if let snapshot = intra.snapshot {
                    InfoRow(label: String(localized: "Level"), value: snapshot.levelText)
                    InfoRow(label: String(localized: "Project"), value: snapshot.projectText)
                    InfoRow(label: String(localized: "Ev. points"), value: snapshot.correctionPoints.map(String.init) ?? "–")
                } else {
                    InfoRow(label: String(localized: "End of core"), value: settings.plan.deadline(for: .m6).fullText)
                }
                if intra.needsLogin {
                    NoticeRow(text: String(localized: "Log in from the app"), icon: "exclamationmark.triangle.fill")
                } else if let snapshot = intra.snapshot, snapshot.isStale(at: now) {
                    NoticeRow(text: String(localized: "Data from \(snapshot.fetchedAt.agendaText)"), icon: "clock.arrow.circlepath")
                }
            }
        }
    }
}

private struct LargeView: View {
    let settings: PaceSettings
    let status: MilestoneStatus
    let intra: IntraState
    let now: Date

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            MediumView(settings: settings, status: status, intra: intra, now: now).frame(height: 116)
            Divider()
            if let snapshot = intra.snapshot {
                ViewThatFits(in: .vertical) {
                    agenda(snapshot, limit: 3)
                    agenda(snapshot, limit: 2)
                    agenda(snapshot, limit: 1)
                }
                Spacer(minLength: 0)
                // When stale, the notice above already gives the date.
                if intra.needsLogin || !snapshot.isStale(at: now) {
                    Text("Updated \(snapshot.fetchedAt.agendaText)").font(.caption).foregroundStyle(.secondary)
                }
            } else {
                MilestoneList(settings: settings, status: status)
            }
        }
    }

    private func agenda(_ snapshot: IntraSnapshot, limit: Int) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            AgendaView(
                title: String(localized: "Evaluations"), empty: String(localized: "None scheduled"),
                rows: snapshot.evaluations?.filter { $0.beginAt > now }.prefix(limit).map {
                    .init(id: $0.id, icon: $0.isEvaluator ? "checklist" : "person.fill.questionmark",
                          title: $0.title, date: $0.beginAt)
                })
            AgendaView(
                title: String(localized: "Events"), empty: String(localized: "None upcoming"),
                rows: snapshot.events?.filter { $0.beginAt > now }.prefix(limit).map {
                    .init(id: $0.id, icon: "calendar", title: $0.name, date: $0.beginAt)
                })
        }
    }
}

private extension IntraSnapshot.Evaluation {
    var title: String {
        let name = project ?? String(localized: "Project")
        return isEvaluator ? String(localized: "Evaluate \(name)") : String(localized: "Be evaluated: \(name)")
    }
}

private struct AgendaView: View {
    struct Row: Identifiable {
        let id: Int
        let icon: String
        let title: String
        let date: Date
    }

    let title: String
    let empty: String
    /// `nil` if the intra did not answer.
    let rows: [Row]?

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title).font(.caption).fontWeight(.semibold).foregroundStyle(Color.pace)
            if let rows, !rows.isEmpty {
                ForEach(rows) { row in
                    HStack(spacing: 6) {
                        Image(systemName: row.icon).foregroundStyle(.secondary).frame(width: 14).accessibilityHidden(true)
                        Text(row.title).lineLimit(1)
                        Spacer(minLength: 4)
                        Text(row.date.agendaText).monospacedDigit().foregroundStyle(.secondary).fixedSize()
                    }
                    .font(.caption)
                    .accessibilityElement(children: .combine)
                }
            } else {
                Text(rows == nil ? String(localized: "Unavailable") : empty).font(.caption).foregroundStyle(.secondary)
            }
        }
    }
}

private struct MilestoneList: View {
    let settings: PaceSettings
    let status: MilestoneStatus

    var body: some View {
        VStack(spacing: 6) {
            ForEach(Milestone.allCases, id: \.self) { milestone in
                let done = milestone.rawValue < status.milestone.rawValue
                let current = milestone == status.milestone
                HStack {
                    Image(systemName: done ? "checkmark.circle.fill" : current ? "circle.inset.filled" : "circle")
                        .foregroundStyle(done || current ? Color.pace : .secondary)
                        .accessibilityHidden(true)
                    Text("Milestone \(milestone.rawValue)").fontWeight(current ? .semibold : .regular)
                    Spacer()
                    Text(done ? String(localized: "done") : settings.plan.deadline(for: milestone).fullText)
                        .monospacedDigit()
                        .foregroundStyle(current ? .primary : .secondary)
                }
                .font(.caption)
                .accessibilityElement(children: .combine)
                .accessibilityValue(current ? String(localized: "current") : "")
            }
        }
    }
}

private struct NoticeRow: View {
    let text: String
    let icon: String

    var body: some View {
        Label(text, systemImage: icon)
            .font(.caption)
            .foregroundStyle(.orange)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

private struct InfoRow: View {
    let label: String
    let value: String

    var body: some View {
        HStack {
            Text(label).foregroundStyle(.secondary)
            Spacer(minLength: 4)
            Text(value).fontWeight(.medium).monospacedDigit()
        }
        .font(.caption)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .combine)
    }
}

@main
struct PaceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PaceWidget", provider: PaceProvider()) { PaceWidgetView(entry: $0) }
            .configurationDisplayName("42 Pace")
            .description("Milestone deadline and intra data.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}
