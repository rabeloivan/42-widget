import IntraAPI
import PaceCore
import SwiftUI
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

extension IntraState {
    /// Made-up data, only for the widget gallery.
    static var sample: IntraState {
        IntraState(
            snapshot: IntraSnapshot(
                fetchedAt: .now, level: 2.42, correctionPoints: 5, wallet: 42,
                projects: [.init(id: 1, name: "push_swap", status: "in_progress")],
                evaluations: [.init(id: 1, beginAt: .now + 7200, project: "ft_printf", isEvaluator: true)],
                events: [
                    .init(id: 1, name: String(localized: "Talk"), beginAt: .now + 90_000, location: nil, isRegistered: true),
                    .init(id: 2, name: "Workshop", beginAt: .now + 180_000, location: nil, isRegistered: false),
                ],
                campusTime: sampleCampusTime,
                finishedProjects: [
                    .init(id: 2, name: "get_next_line", mark: 110, passed: true, markedAt: .now - 400_000),
                    .init(id: 3, name: "Libft", mark: 125, passed: true, markedAt: .now - 2_000_000),
                ]))
    }
}

private var sampleCampusTime: [String: TimeInterval] {
    let format = Date.ISO8601FormatStyle(timeZone: Campus.timeZone).year().month().day()
    let hours = [5.2, 7.5, 3.1, 8.4, 6.0, 0, 2.3]
    return Dictionary(
        uniqueKeysWithValues: hours.enumerated().map { offset, value in
            (Campus.today.adding(-offset).campusDate.formatted(format), value * 3600)
        })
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
            if let settings = entry.current {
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
        .padding(14)
        .environment(\.colorScheme, .dark)
        // The widget cannot grow or scroll, so larger text would be cut off.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .containerBackground(for: .widget) {
            WidgetBackground(tint: entry.current?.status(on: entry.today).tint ?? .pace)
        }
    }
}

struct WidgetBackground: View {
    let tint: Color

    var body: some View {
        Rectangle().fill(.paceBackground).overlay { StateLight(tint: tint) }
            // Outside the view, so it does not get the widget's dark appearance.
            .environment(\.colorScheme, .dark)
    }
}

private struct SmallView: View {
    let settings: PaceSettings
    let status: MilestoneStatus

    var body: some View {
        VStack(spacing: 8) {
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

/// The ring, the deadline and, in the medium size, the figures under it.
private struct MediumView: View {
    let settings: PaceSettings
    let status: MilestoneStatus
    let intra: IntraState
    let now: Date
    var showsFigures = true

    var body: some View {
        HStack(spacing: 16) {
            DaysRing(status: status).aspectRatio(1, contentMode: .fit).widgetAccentable()
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: "Milestone \(status.milestone.rawValue) · Pace \(settings.plan.pace.rawValue)")
                    .font(.caption).fontWeight(.medium).foregroundStyle(.secondary)
                Text(status.deadline.fullText).font(.title2).fontWeight(.semibold)
                    .accessibilityLabel("Deadline: \(status.deadline.fullText)")
                if intra.needsLogin {
                    NoticeRow(text: String(localized: "Log in from the app"), icon: "exclamationmark.triangle.fill")
                } else if let snapshot = intra.snapshot, snapshot.isStale(at: now) {
                    NoticeRow(
                        text: String(localized: "Data from \(snapshot.fetchedAt.agendaText)"), icon: "clock.arrow.circlepath")
                } else if let snapshot = intra.snapshot {
                    Text(snapshot.projectText).font(.caption).foregroundStyle(.secondary)
                } else {
                    Text("End of core: \(settings.plan.deadline(for: .m6).fullText)").font(.caption).foregroundStyle(.secondary)
                }
                if showsFigures, let snapshot = intra.snapshot {
                    Spacer(minLength: 4)
                    HStack(alignment: .top, spacing: 8) {
                        Figure(label: String(localized: "Level"), value: snapshot.levelText)
                        Figure(label: String(localized: "Ev. points"), value: snapshot.correctionPoints.map(String.init) ?? "–")
                        Figure(label: String(localized: "This week"), value: snapshot.weekText(at: now))
                    }
                }
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .frame(maxWidth: .infinity, alignment: .leading)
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
            MediumView(settings: settings, status: status, intra: intra, now: now, showsFigures: false).frame(height: 84)
            if let snapshot = intra.snapshot {
                HStack(spacing: 10) {
                    WeekCard(snapshot: snapshot, now: now)
                    VStack(alignment: .leading, spacing: 6) {
                        Figure(label: String(localized: "Level"), value: snapshot.levelText)
                        Figure(label: String(localized: "Ev. points"), value: snapshot.correctionPoints.map(String.init) ?? "–")
                    }
                    .card(fillsHeight: true)
                    .frame(width: 98)
                }
                .frame(height: 86)
                ViewThatFits(in: .vertical) {
                    IntraLists(snapshot: snapshot, now: now, upcoming: 4, finished: 2)
                    IntraLists(snapshot: snapshot, now: now, upcoming: 3, finished: 2)
                    IntraLists(snapshot: snapshot, now: now, upcoming: 2, finished: 2)
                    IntraLists(snapshot: snapshot, now: now, upcoming: 2, finished: 1)
                    IntraLists(snapshot: snapshot, now: now, upcoming: 1, finished: 1)
                }
                Spacer(minLength: 0)
            } else {
                MilestoneList(settings: settings, status: status).card()
                Spacer(minLength: 0)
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
                        .foregroundStyle(current ? status.tint : done ? .primary : .secondary)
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

@main
struct PaceWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "PaceWidget", provider: PaceProvider()) { PaceWidgetView(entry: $0) }
            .configurationDisplayName("42 Widget")
            .description("Milestone deadline and intra data.")
            .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
            // The views set their own, tighter margins.
            .contentMarginsDisabled()
    }
}
