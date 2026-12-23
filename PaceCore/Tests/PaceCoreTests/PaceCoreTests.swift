import Foundation
import Testing
@testable import PaceCore

private func day(_ y: Int, _ m: Int, _ d: Int) -> Day { Day(year: y, month: m, day: d)! }

/// Made-up plan whose intra deadline is one day later than the table says.
private func samplePlan() -> PacePlan {
    var plan = PacePlan(kickoff: day(2027, 3, 1), pace: .months15)
    plan.calibrate(milestone: .m1, intraDeadline: day(2027, 5, 1))
    return plan
}

@Test func calibrationIsTheDifferenceToTheTable() {
    #expect(samplePlan().calibrationDays == 1)
}

@Test func calibratedPlanMatchesIntraEndOfCommonCore() {
    #expect(samplePlan().deadline(for: .m6) == day(2028, 6, 1))
}

@Test func uncalibratedPlanIsKickoffPlusTable() {
    let plan = PacePlan(kickoff: day(2027, 3, 1), pace: .months15)
    #expect(plan.deadline(for: .m1) == day(2027, 4, 30))
}

@Test func extraDaysSurvivePaceChange() {
    var plan = samplePlan()
    plan.pace = .months12
    #expect(plan.deadline(for: .m1) == day(2027, 4, 19))
    plan.adjustments.append(DayAdjustment(days: 2, reason: .compensation, grantedOn: day(2027, 4, 20)))
    plan.pace = .months15
    #expect(plan.deadline(for: .m1) == day(2027, 5, 3))
}

@Test func recalibratingDoesNotCountExistingAdjustmentsTwice() {
    var plan = samplePlan()
    plan.adjustments.append(DayAdjustment(days: 2, reason: .compensation, grantedOn: day(2027, 4, 20)))
    plan.calibrate(milestone: .m1, intraDeadline: day(2027, 5, 3))
    #expect(plan.deadline(for: .m1) == day(2027, 5, 3))
    #expect(plan.calibrationDays == 1)
}

@Test func statusMatchesIntraRing() {
    let status = samplePlan().status(milestone: .m1, startedOn: day(2027, 3, 11), today: day(2027, 4, 22))
    #expect(status.daysRemaining == 9)
    #expect(status.elapsedDays == 42)
    #expect(status.totalDays == 51)
    #expect(!status.isOverdue)
}

@Test func deadlineDayIsNotOverdueButNextDayIs() {
    let plan = samplePlan()
    #expect(!plan.status(milestone: .m1, today: day(2027, 5, 1)).isOverdue)
    let late = plan.status(milestone: .m1, today: day(2027, 5, 2))
    #expect(late.isOverdue)
    #expect(late.daysRemaining == -1)
}

@Test func missedDeadlineMovesToTheNextPaceTheDayAfter() {
    let plan = PacePlan(kickoff: day(2027, 1, 16), pace: .months18)
    #expect(plan.deadline(for: .m1) == day(2027, 3, 29))
    #expect(plan.movedToNextPace(milestone: .m1, today: day(2027, 3, 29)) == plan)
    let moved = plan.movedToNextPace(milestone: .m1, today: day(2027, 3, 30))
    #expect(moved.pace == .months22)
    #expect(moved.deadline(for: .m1) == day(2027, 4, 14))
}

@Test func movingToTheNextPaceKeepsExtraDaysAndCalibration() {
    var plan = samplePlan()
    plan.adjustments.append(DayAdjustment(days: 2, reason: .compensation, grantedOn: day(2027, 4, 20)))
    let moved = plan.movedToNextPace(milestone: .m1, today: day(2027, 5, 4))
    #expect(moved.pace == .months18)
    #expect(moved.deadline(for: .m1) == day(2027, 5, 15))
}

@Test func severalMissedDeadlinesEndInTheLastPace() {
    let plan = PacePlan(kickoff: day(2027, 1, 1), pace: .months8)
    let moved = plan.movedToNextPace(milestone: .m0, today: day(2027, 3, 1))
    #expect(moved.pace == .months24)
    #expect(moved.status(milestone: .m0, today: day(2027, 3, 1)).isOverdue)
}

@Test func tableMatchesIntra() {
    let expected: [Pace: [Int]] = [
        .months8: [8, 32, 54, 90, 141, 212, 244],
        .months12: [13, 48, 81, 134, 211, 318, 365],
        .months15: [18, 60, 101, 168, 264, 398, 457],
        .months18: [24, 72, 121, 201, 316, 478, 548],
        .months22: [30, 88, 148, 246, 387, 584, 670],
        .months24: [45, 118, 178, 306, 447, 644, 730],
    ]
    for pace in Pace.allCases {
        #expect(Milestone.allCases.map { pace.days(until: $0) } == expected[pace])
    }
}

@Test func dayUsesLisbonMidnightAndRejectsInvalidDates() {
    let lisbon = TimeZone(identifier: "Europe/Lisbon")!
    // In summer, 23:30 UTC is already the next day in Lisbon.
    let instant = ISO8601DateFormatter().date(from: "2027-07-01T23:30:00Z")!
    #expect(Day(instant, in: lisbon) == day(2027, 7, 2))
    #expect(Day(year: 2026, month: 2, day: 30) == nil)
}

@Test func planSurvivesSaveAndLoad() throws {
    var plan = samplePlan()
    plan.adjustments.append(DayAdjustment(days: 2, reason: .event, grantedOn: day(2027, 4, 20), note: "Evento"))
    let data = try JSONEncoder().encode(plan)
    #expect(try JSONDecoder().decode(PacePlan.self, from: data) == plan)
}

@Test func dayConvertsToLocalMidnightAndBack() {
    let lisbon = TimeZone(identifier: "Europe/Lisbon")!
    for d in [day(2027, 1, 15), day(2027, 3, 28), day(2027, 7, 2), day(2027, 10, 31)] {
        let date = d.startDate(in: lisbon)
        #expect(Day(date, in: lisbon) == d)
        #expect(Day(date.addingTimeInterval(-1), in: lisbon) == d.adding(-1))
    }
}
