import IntraAPI
import SwiftUI

// Intra data as both the app and the widget show it.

struct Figure: View {
    let label: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label).font(.caption2).foregroundStyle(.secondary)
            Text(value).font(.callout).fontWeight(.semibold).monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}

struct WeekCard: View {
    let snapshot: IntraSnapshot
    let now: Date

    var body: some View {
        let week = snapshot.campusWeek(of: now, in: Campus.timeZone)
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 1) {
                Text("This week").font(.caption2).foregroundStyle(.secondary)
                Text(snapshot.weekText(at: now)).font(.title2).fontWeight(.semibold).monospacedDigit()
                Text("on campus").font(.caption2).foregroundStyle(.secondary)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            Spacer(minLength: 0)
            if let week {
                // At least 4 hours tall, so a short first day does not look like a full one.
                let top = max(week.max() ?? 0, 4 * 3600)
                HStack(alignment: .bottom, spacing: 4) {
                    ForEach(0..<7, id: \.self) { day in
                        Capsule()
                            .fill(week[day] > 0 ? Color.primary : Color.paceTrack)
                            .frame(width: 7, height: max(7, 58 * week[day] / top))
                    }
                }
                .accessibilityHidden(true)
            }
        }
        .card(fillsHeight: true)
        .accessibilityElement(children: .combine)
    }
}

/// What is next and what is finished, on one card.
struct IntraLists: View {
    let snapshot: IntraSnapshot
    let now: Date
    let upcoming: Int
    let finished: Int
    /// The window has room for larger text than the widget.
    var font = Font.caption

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            let next = snapshot.upcoming(after: now)
            Text("Next").font(.caption2).fontWeight(.medium).foregroundStyle(.secondary)
            ForEach(next.prefix(upcoming)) { ListRow(row: $0, font: font) }
            // Not the same as having none.
            if snapshot.evaluations == nil {
                Text("Evaluations unavailable").font(font).foregroundStyle(.secondary)
            }
            if snapshot.events == nil {
                Text("Events unavailable").font(font).foregroundStyle(.secondary)
            }
            if next.isEmpty, snapshot.evaluations != nil, snapshot.events != nil {
                Text("None scheduled").font(font).foregroundStyle(.secondary)
            }
            if let projects = snapshot.finishedProjects, !projects.isEmpty {
                Rectangle().fill(.paceHairline).frame(height: 1).padding(.vertical, 1)
                Text("Finished").font(.caption2).fontWeight(.medium).foregroundStyle(.secondary)
                ForEach(projects.prefix(finished)) { project in
                    ListRow(
                        row: .init(
                            id: "p\(project.id)", icon: project.passed ? "checkmark" : "xmark", title: project.name,
                            value: project.mark.map(String.init) ?? "–", isLit: project.passed,
                            spokenState: project.passed ? String(localized: "passed") : String(localized: "failed")), font: font)
                }
            }
        }
        .card()
    }
}

struct ListRow: View {
    struct Row: Identifiable {
        let id: String
        let icon: String
        let title: String
        let value: String
        /// What concerns you: your evaluations, the events you registered for, what you passed.
        let isLit: Bool
        var spokenState: String?
    }

    let row: Row
    let font: Font

    var body: some View {
        HStack(spacing: 7) {
            Image(systemName: row.icon)
                .fontWeight(.semibold).imageScale(.small)
                .foregroundStyle(row.isLit ? .primary : .secondary)
                .frame(minWidth: 14)
                .accessibilityHidden(true)
            Text(row.title).lineLimit(1).foregroundStyle(row.isLit ? .primary : .secondary)
            Spacer(minLength: 4)
            Text(row.value).monospacedDigit().foregroundStyle(.secondary).fixedSize()
        }
        .font(font)
        .accessibilityElement(children: .combine)
        .accessibilityValue(row.spokenState ?? "")
    }
}

extension IntraSnapshot {
    /// For example "23h 40m", or a dash if the intra did not answer.
    func weekText(at date: Date) -> String {
        guard let week = campusWeek(of: date, in: Campus.timeZone) else { return "–" }
        let minutes = Int(week.reduce(0, +)) / 60
        return minutes < 60 ? "\(minutes)m" : "\(minutes / 60)h \(minutes % 60)m"
    }

    /// Evaluations and events in one list, by date.
    func upcoming(after date: Date) -> [ListRow.Row] {
        let rows =
            (evaluations ?? []).map { item in
                (
                    item.beginAt,
                    ListRow.Row(
                        id: "v\(item.id)", icon: item.isEvaluator ? "checklist" : "person.fill.questionmark",
                        title: item.title, value: item.beginAt.agendaText, isLit: true)
                )
            }
            + (events ?? []).map { item in
                let registered = item.isRegistered == true
                return (
                    item.beginAt,
                    ListRow.Row(
                        id: "e\(item.id)", icon: registered ? "calendar.badge.checkmark" : "calendar",
                        title: item.name, value: item.beginAt.agendaText, isLit: registered,
                        spokenState: registered ? String(localized: "registered") : nil)
                )
            }
        return rows.filter { $0.0 > date }.sorted { $0.0 < $1.0 }.map(\.1)
    }
}

private extension IntraSnapshot.Evaluation {
    var title: String {
        let name = project ?? String(localized: "Project")
        return isEvaluator ? String(localized: "Evaluate \(name)") : String(localized: "Be evaluated: \(name)")
    }
}
