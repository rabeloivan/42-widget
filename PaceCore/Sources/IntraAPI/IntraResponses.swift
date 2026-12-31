import Foundation

// What API v2 answers, and how it becomes an `IntraSnapshot`.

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
