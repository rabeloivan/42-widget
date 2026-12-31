import IntraAPI
import PaceCore
import SwiftUI
import WidgetKit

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
