public enum Milestone: Int, CaseIterable, Codable, Sendable {
    case m0, m1, m2, m3, m4, m5, m6
}

/// Chosen length of the Common Core, in months.
public enum Pace: Int, CaseIterable, Codable, Sendable {
    case months8 = 8, months12 = 12, months15 = 15, months18 = 18, months22 = 22, months24 = 24

    /// The pace a missed deadline leads to. `nil` for the last one, which ends in the blackhole.
    public var next: Pace? { Pace.allCases.first { $0.rawValue > rawValue } }

    /// Cumulative days from kickoff to the end of the milestone ("Paced System" table).
    public func days(until milestone: Milestone) -> Int {
        let table =
            switch self {
            case .months8: [8, 32, 54, 90, 141, 212, 244]
            case .months12: [13, 48, 81, 134, 211, 318, 365]
            case .months15: [18, 60, 101, 168, 264, 398, 457]
            case .months18: [24, 72, 121, 201, 316, 478, 548]
            case .months22: [30, 88, 148, 246, 387, 584, 670]
            case .months24: [45, 118, 178, 306, 447, 644, 730]
            }
        return table[milestone.rawValue]
    }
}
