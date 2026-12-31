import Foundation
import IntraAPI
import PaceCore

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
