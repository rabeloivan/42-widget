import Foundation

/// A calendar day with no time or time zone, so daylight saving cannot shift it.
public struct Day: Hashable, Comparable, Codable, Sendable {
    /// Days since 1970-01-01.
    private let ordinal: Int

    private init(ordinal: Int) { self.ordinal = ordinal }

    private static let utc: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(secondsFromGMT: 0)!
        return calendar
    }()

    /// Returns `nil` if the date does not exist (February 30, for example).
    public init?(year: Int, month: Int, day: Int) {
        let components = DateComponents(year: year, month: month, day: day)
        guard let date = Self.utc.date(from: components),
              Self.utc.dateComponents([.year, .month, .day], from: date) == components
        else { return nil }
        ordinal = Int((date.timeIntervalSince1970 / 86_400).rounded(.down))
    }

    /// The day `date` falls on in the given time zone.
    public init(_ date: Date, in timeZone: TimeZone) {
        let offset = TimeInterval(timeZone.secondsFromGMT(for: date))
        ordinal = Int(((date.timeIntervalSince1970 + offset) / 86_400).rounded(.down))
    }

    /// The instant this day starts in the given time zone.
    public func startDate(in timeZone: TimeZone) -> Date {
        let parts = Self.utc.dateComponents([.year, .month, .day], from: Date(timeIntervalSince1970: Double(ordinal) * 86_400))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = timeZone
        return calendar.startOfDay(for: calendar.date(from: parts)!)
    }

    public func adding(_ days: Int) -> Day { Day(ordinal: ordinal + days) }

    public func days(until other: Day) -> Int { other.ordinal - ordinal }

    public static func < (lhs: Day, rhs: Day) -> Bool { lhs.ordinal < rhs.ordinal }
}
