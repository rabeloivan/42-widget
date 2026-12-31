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

// MARK: - API v2 responses

let commonCoreCursus = 21

struct MeResponse: Decodable {
    struct CursusUser: Decodable { var level: Double?; var cursusId: Int; var beginAt: Date?; var blackholedAt: Date? }
    struct CampusUser: Decodable { var campusId: Int; var isPrimary: Bool? }
    struct Campus: Decodable { var id: Int }
    struct ProjectUser: Decodable {
        struct Project: Decodable { var id: Int; var name: String }
        var status: String?
        var cursusIds: [Int]?
        var project: Project
        var finalMark: Int?
        var validated: Bool?
        var markedAt: Date?

        private enum CodingKeys: String, CodingKey {
            case status, cursusIds, project, finalMark, markedAt
            case validated = "validated?"
        }

        var isCommonCore: Bool { cursusIds?.contains(commonCoreCursus) ?? true }
    }

    var id: Int
    var login: String?
    var correctionPoint: Int?
    var wallet: Int?
    var campus: [Campus]?
    var campusUsers: [CampusUser]?
    var cursusUsers: [CursusUser]
    var projectsUsers: [ProjectUser]

    var campusID: Int? { campusUsers?.first { $0.isPrimary == true }?.campusId ?? campus?.last?.id }
    var commonCore: CursusUser? { cursusUsers.first { $0.cursusId == commonCoreCursus } }

    var activeProjects: [IntraSnapshot.Project] {
        let active: Set = ["in_progress", "waiting_for_correction", "searching_a_group", "creating_group"]
        return projectsUsers.compactMap { item in
            guard let status = item.status, active.contains(status), item.isCommonCore else { return nil }
            return .init(id: item.project.id, name: item.project.name, status: status)
        }
    }

    /// The last ones with a result, newest first.
    var finishedProjects: [IntraSnapshot.FinishedProject] {
        let finished = projectsUsers.compactMap { item -> IntraSnapshot.FinishedProject? in
            guard item.status == "finished", item.isCommonCore,
                let markedAt = item.markedAt, let passed = item.validated
            else { return nil }
            return .init(id: item.project.id, name: item.project.name, mark: item.finalMark, passed: passed, markedAt: markedAt)
        }
        return Array(finished.sorted { $0.markedAt > $1.markedAt }.prefix(5))
    }
}

struct ScaleTeamResponse: Decodable {
    struct Person: Decodable { var id: Int }
    struct Team: Decodable { var projectId: Int?; var projectGitlabPath: String? }

    var id: Int
    var beginAt: Date
    /// `nil` when the intra hides the evaluator (it returns the string "invisible").
    var corrector: Person?
    var team: Team?

    private enum CodingKeys: CodingKey { case id, beginAt, corrector, team }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        id = try values.decode(Int.self, forKey: .id)
        beginAt = try values.decode(Date.self, forKey: .beginAt)
        corrector = try? values.decode(Person.self, forKey: .corrector)
        team = try? values.decode(Team.self, forKey: .team)
    }

    func evaluation(me: MeResponse) -> IntraSnapshot.Evaluation {
        let known = me.projectsUsers.first { $0.project.id == team?.projectId }?.project.name
        let slug = team?.projectGitlabPath?.split(separator: "/").last.map(String.init)
        return .init(id: id, beginAt: beginAt, project: known ?? slug, isEvaluator: corrector?.id == me.id)
    }
}

struct EventResponse: Decodable {
    var id: Int
    var name: String
    var beginAt: Date
    var location: String?
}

/// Campus hours by day, as the intra sends them: `{"2026-12-23": "07:41:12.345678"}`.
func campusSeconds(_ days: [String: String], since first: String) -> [String: TimeInterval] {
    days.filter { $0.key >= first }.compactMapValues { text in
        let parts = text.split(separator: ":").map { Double($0) }
        guard parts.count == 3, let hours = parts[0], let minutes = parts[1], let seconds = parts[2] else { return nil }
        return hours * 3600 + minutes * 60 + seconds
    }
}

extension JSONDecoder {
    static var intra: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        decoder.dateDecodingStrategy = .custom { decoder in
            let text = try decoder.singleValueContainer().decode(String.self)
            if let date = try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)) { return date }
            return try Date(text, strategy: .iso8601)
        }
        return decoder
    }
}
