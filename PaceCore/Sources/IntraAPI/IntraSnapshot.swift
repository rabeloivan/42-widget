import Foundation

/// Only what the widget shows. No email, phone or photo.
public struct IntraSnapshot: Codable, Equatable, Sendable {
    public struct Project: Codable, Equatable, Sendable, Identifiable {
        public var id: Int
        public var name: String
        public var status: String

        public init(id: Int, name: String, status: String) {
            self.id = id
            self.name = name
            self.status = status
        }
    }

    public struct Evaluation: Codable, Equatable, Sendable, Identifiable {
        public var id: Int
        public var beginAt: Date
        /// `nil` if the intra did not name it.
        public var project: String?
        /// `true` if you are the evaluator, `false` if you are being evaluated.
        public var isEvaluator: Bool

        public init(id: Int, beginAt: Date, project: String?, isEvaluator: Bool) {
            self.id = id
            self.beginAt = beginAt
            self.project = project
            self.isEvaluator = isEvaluator
        }
    }

    public struct Event: Codable, Equatable, Sendable, Identifiable {
        public var id: Int
        public var name: String
        public var beginAt: Date
        public var location: String?
        /// `nil` in older files, or if the intra did not say.
        public var isRegistered: Bool?

        public init(id: Int, name: String, beginAt: Date, location: String?, isRegistered: Bool? = nil) {
            self.id = id
            self.name = name
            self.beginAt = beginAt
            self.location = location
            self.isRegistered = isRegistered
        }
    }

    public struct FinishedProject: Codable, Equatable, Sendable, Identifiable {
        public var id: Int
        public var name: String
        public var mark: Int?
        public var passed: Bool
        public var markedAt: Date

        public init(id: Int, name: String, mark: Int?, passed: Bool, markedAt: Date) {
            self.id = id
            self.name = name
            self.mark = mark
            self.passed = passed
            self.markedAt = markedAt
        }
    }

    public var fetchedAt: Date
    public var login: String?
    public var level: Double?
    public var correctionPoints: Int?
    public var wallet: Int?
    public var projects: [Project]
    /// `nil` if the intra did not return the list (not the same as an empty one).
    public var evaluations: [Evaluation]?
    public var events: [Event]?
    public var cursusBeginAt: Date?
    public var blackholedAt: Date?
    /// Seconds on campus by day ("2026-12-23"), only the last days. `nil` if the intra did not answer.
    public var campusTime: [String: TimeInterval]?
    /// Newest first. `nil` in files from older versions.
    public var finishedProjects: [FinishedProject]?

    public init(
        fetchedAt: Date, login: String? = nil, level: Double?, correctionPoints: Int?, wallet: Int?, projects: [Project],
        evaluations: [Evaluation]?, events: [Event]?, cursusBeginAt: Date? = nil, blackholedAt: Date? = nil,
        campusTime: [String: TimeInterval]? = nil, finishedProjects: [FinishedProject]? = nil
    ) {
        self.fetchedAt = fetchedAt
        self.login = login
        self.level = level
        self.correctionPoints = correctionPoints
        self.wallet = wallet
        self.projects = projects
        self.evaluations = evaluations
        self.events = events
        self.cursusBeginAt = cursusBeginAt
        self.blackholedAt = blackholedAt
        self.campusTime = campusTime
        self.finishedProjects = finishedProjects
    }

    /// Seconds on campus for each day of the week of `date`, Monday first.
    /// `nil` if the intra did not answer.
    public func campusWeek(of date: Date, in timeZone: TimeZone) -> [TimeInterval]? {
        guard let campusTime else { return nil }
        var calendar = Calendar(identifier: .iso8601)
        calendar.timeZone = timeZone
        guard let monday = calendar.dateInterval(of: .weekOfYear, for: date)?.start else { return nil }
        let format = Date.ISO8601FormatStyle(timeZone: timeZone).year().month().day()
        return (0..<7).map { offset in
            calendar.date(byAdding: .day, value: offset, to: monday).flatMap { campusTime[$0.formatted(format)] } ?? 0
        }
    }

    /// Too old to show without saying when it was fetched. The widget normally refreshes
    /// every 45 minutes, so several attempts have failed or been skipped by then.
    public func isStale(at date: Date) -> Bool { date.timeIntervalSince(fetchedAt) > 6 * 3600 }
}
