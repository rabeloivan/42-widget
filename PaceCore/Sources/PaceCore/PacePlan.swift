import Foundation

/// Extra days added by hand. They do not depend on the pace.
public struct DayAdjustment: Identifiable, Hashable, Codable, Sendable {
    public enum Reason: String, CaseIterable, Codable, Sendable {
        case compensation, event, bonus, freeze, other
    }

    public var id: UUID
    public var days: Int
    public var reason: Reason
    public var grantedOn: Day
    public var note: String

    public init(id: UUID = UUID(), days: Int, reason: Reason, grantedOn: Day, note: String = "") {
        self.id = id
        self.days = days
        self.reason = reason
        self.grantedOn = grantedOn
        self.note = note
    }
}

public struct PacePlan: Hashable, Codable, Sendable {
    public var kickoff: Day
    public var pace: Pace
    public var adjustments: [DayAdjustment]
    /// Difference between the intra and the calculation that `adjustments` do not explain.
    public private(set) var calibrationDays = 0

    public init(kickoff: Day, pace: Pace, adjustments: [DayAdjustment] = []) {
        self.kickoff = kickoff
        self.pace = pace
        self.adjustments = adjustments
    }

    public func deadline(for milestone: Milestone) -> Day {
        let extra = adjustments.reduce(0) { $0 + $1.days }
        return kickoff.adding(pace.days(until: milestone) + extra + calibrationDays)
    }

    /// Aligns the calculation with the deadline the intra shows. That deadline must already
    /// include the existing `adjustments`; the ones created later are added to it.
    public mutating func calibrate(milestone: Milestone, intraDeadline: Day) {
        calibrationDays += deadline(for: milestone).days(until: intraDeadline)
    }

    /// The plan as the intra has it on that day: each missed deadline moves to the next pace.
    /// Only the last pace can stay overdue.
    public func movedToNextPace(milestone: Milestone, today: Day) -> PacePlan {
        var plan = self
        while plan.deadline(for: milestone) < today, let next = plan.pace.next { plan.pace = next }
        return plan
    }

    public func status(milestone: Milestone, startedOn: Day? = nil, today: Day) -> MilestoneStatus {
        MilestoneStatus(milestone: milestone, deadline: deadline(for: milestone), startedOn: startedOn, today: today)
    }
}

public struct MilestoneStatus: Hashable, Sendable {
    public let milestone: Milestone
    public let deadline: Day
    public let startedOn: Day?
    public let today: Day

    /// Negative once the deadline has passed.
    public var daysRemaining: Int { today.days(until: deadline) }
    public var isOverdue: Bool { daysRemaining < 0 }
    public var elapsedDays: Int? { startedOn?.days(until: today) }
    public var totalDays: Int? { startedOn?.days(until: deadline) }
}
