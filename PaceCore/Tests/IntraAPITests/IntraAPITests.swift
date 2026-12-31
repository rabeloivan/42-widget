import Foundation
import Testing
@testable import IntraAPI

/// Fake server: replies by path and records the requests.
private actor FakeServer {
    private(set) var requests: [URLRequest] = []
    private var replies: [String: [(Int, String)]]
    init(_ replies: [String: [(Int, String)]]) { self.replies = replies }

    func handle(_ request: URLRequest) -> (Data, HTTPURLResponse) {
        requests.append(request)
        let path = request.url!.path()
        var queue = replies[path] ?? [(404, "{}")]
        let (status, body) = queue.count > 1 ? queue.removeFirst() : queue[0]
        replies[path] = queue
        return (Data(body.utf8), HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!)
    }
    func paths() -> [String] { requests.map { $0.url!.path() } }
    func bodies(_ path: String) -> [String] {
        requests.filter { $0.url!.path() == path }.map { String(decoding: $0.httpBody ?? Data(), as: UTF8.self) }
    }
}

private final class MemoryStore: SecretStore, @unchecked Sendable {
    var credentials: Credentials? = Credentials(uid: "uid", secret: "s+e/c&ret")
    var token: Token?
    init(token: Token?) { self.token = token }
    func loadCredentials() -> Credentials? { credentials }
    func loadToken() -> Token? { token }
    func save(_ token: Token) { self.token = token }
}

private let now = Date(timeIntervalSince1970: 1_797_588_000)
private let fresh = Token(accessToken: "good", refreshToken: "r1", expiresAt: now + 3600)
private let expired = Token(accessToken: "old", refreshToken: "r1", expiresAt: now - 10)
private let newToken = #"{"access_token":"new","refresh_token":"r2","expires_in":7200}"#

private let me = #"""
    {"id":7,"login":"x","correction_point":15,"wallet":10,
     "campus":[{"id":1},{"id":38}],
     "campus_users":[{"campus_id":1,"is_primary":false},{"campus_id":38,"is_primary":true}],
     "cursus_users":[{"level":8.4,"cursus_id":9,"begin_at":"2026-07-06T08:00:00.000Z","blackholed_at":null},
                     {"level":3.2,"cursus_id":21,"begin_at":"2026-10-05T09:00:00.000Z","blackholed_at":"2027-01-04T09:00:00Z"}],
     "projects_users":[
       {"status":"finished","cursus_ids":[21],"final_mark":125,"validated?":true,"marked_at":"2026-11-02T10:00:00.000Z","project":{"id":1,"name":"Libft","slug":"libft"}},
       {"status":"finished","cursus_ids":[21],"final_mark":0,"validated?":false,"marked_at":"2026-12-01T10:00:00.000Z","project":{"id":5,"name":"Project C","slug":"project-c"}},
       {"status":"finished","cursus_ids":[9],"final_mark":100,"validated?":true,"marked_at":"2026-08-01T10:00:00.000Z","project":{"id":6,"name":"C 00","slug":"c-00"}},
       {"status":"in_progress","cursus_ids":[21],"project":{"id":2,"name":"Project A","slug":"project-a"}},
       {"status":"waiting_for_correction","cursus_ids":[21],"project":{"id":3,"name":"Project B","slug":"project-b"}},
       {"status":"in_progress","cursus_ids":[9],"project":{"id":4,"name":"C Piscine","slug":"c"}}]}
    """#
private let evaluations = #"""
    [{"id":2,"begin_at":"2026-12-20T15:00:00.000Z","corrector":{"id":7,"login":"x"},"correcteds":"invisible","team":{"project_id":99,"project_gitlab_path":"pedago_world/42-cursus/get_next_line"}},
     {"id":1,"begin_at":"2026-12-19T10:00:00.000Z","corrector":"invisible","correcteds":[{"id":7,"login":"x"}],"team":{"project_id":3,"project_gitlab_path":null}}]
    """#
private let events = #"[{"id":5,"name":"Talk","begin_at":"2026-12-21T18:00:00.000Z","end_at":null,"location":null}]"#
private let registered = #"""
    [{"id":5,"name":"Talk","begin_at":"2026-12-21T18:00:00.000Z","location":null},
     {"id":9,"name":"Far workshop","begin_at":"2027-02-01T18:00:00.000Z","location":"Room 1"}]
    """#
private let campusDays =
    #"{"2026-12-14":"01:30:00.5","2026-12-16":"07:00:00","2026-12-13":"02:00:00","2026-09-01":"09:00:00","2026-12-15":"?"}"#

private func server(
    me meReplies: [(Int, String)] = [(200, me)], token: [(Int, String)] = [(200, newToken)],
    evals: [(Int, String)] = [(200, evaluations)],
    mine: [(Int, String)] = [(200, registered)], days: [(Int, String)] = [(200, campusDays)]
) -> FakeServer {
    FakeServer([
        "/oauth/token": token, "/v2/me": meReplies, "/v2/me/scale_teams": evals,
        "/v2/users/7/events": mine, "/v2/users/7/locations_stats": days,
        "/v2/campus/38/cursus/21/events": [(200, events)],
    ])
}
private func client(_ server: FakeServer, _ store: MemoryStore) -> IntraClient {
    IntraClient(store: store, transport: { await server.handle($0) }, now: { now }, spacing: .zero)
}

@Test func snapshotKeepsOnlyCommonCoreData() async throws {
    let s = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.login == "x")
    #expect(s.level == 3.2)
    #expect(s.correctionPoints == 15)
    #expect(s.projects.map(\.name) == ["Project A", "Project B"])
    #expect(s.blackholedAt != nil)
    #expect(s.events?.map(\.name) == ["Talk", "Far workshop"])
}

@Test func onlyWhatTheAppShowsIsSaved() async throws {
    let s = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    let saved = String(decoding: try JSONEncoder().encode(s), as: UTF8.self)
    #expect(saved.contains("Far workshop"))
    for hidden in ["wallet", "location", "Room 1", "status", "in_progress"] {
        #expect(!saved.contains(hidden))
    }
}

@Test func filesWithTheFieldsOfOlderVersionsStillOpen() throws {
    let file = #"""
        {"fetchedAt":0,"level":3.2,"wallet":10,"projects":[{"id":2,"name":"Project A","status":"in_progress"}],
         "events":[{"id":5,"name":"Talk","beginAt":0,"location":"Room 1"}]}
        """#
    let s = try JSONDecoder().decode(IntraSnapshot.self, from: Data(file.utf8))
    #expect(s.level == 3.2)
    #expect(s.projects.map(\.name) == ["Project A"])
    #expect(s.events?.map(\.name) == ["Talk"])
}

@Test func evaluationsAreSortedAndTolerateHiddenPeople() async throws {
    let s = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.evaluations?.map(\.id) == [1, 2])
    #expect(s.evaluations?.map(\.isEvaluator) == [false, true])
    #expect(s.evaluations?.map(\.project) == ["Project B", "get_next_line"])
}

@Test func failedEvaluationsDoNotHideTheRest() async throws {
    let s = try await client(server(evals: [(403, "{}")]), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.evaluations == nil)
    #expect(s.level == 3.2)
}

@Test func expiredTokenIsRefreshedBeforeUse() async throws {
    let srv = server(), store = MemoryStore(token: expired)
    _ = try await client(srv, store).fetchSnapshot()
    #expect(await srv.paths().first == "/oauth/token")
    #expect(store.token?.refreshToken == "r2")
    let body = await srv.bodies("/oauth/token")[0]
    #expect(body.contains("grant_type=refresh_token"))
    #expect(body.contains("client_secret=s%2Be%2Fc%26ret"))
}

@Test func rejectedTokenIsRefreshedOnce() async throws {
    let srv = server(me: [(401, "{}"), (200, me)])
    let s = try await client(srv, MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.level == 3.2)
    #expect(await srv.bodies("/oauth/token").count == 1)
}

@Test func rotatedSecretAndExpiredSessionAreDistinguished() async {
    await #expect(throws: IntraError.invalidClient) {
        try await client(server(token: [(401, #"{"error":"invalid_client"}"#)]), MemoryStore(token: expired)).fetchSnapshot()
    }
    await #expect(throws: IntraError.sessionExpired) {
        try await client(server(token: [(401, #"{"error":"invalid_grant"}"#)]), MemoryStore(token: expired)).fetchSnapshot()
    }
    await #expect(throws: IntraError.notLoggedIn) {
        try await client(server(), MemoryStore(token: nil)).fetchSnapshot()
    }
}

@Test func loggingOutDuringARenewalKeepsTheNewTokenOut() async {
    let srv = server(), store = MemoryStore(token: expired)
    let client = IntraClient(
        store: store,
        transport: { request in
            let reply = await srv.handle(request)
            store.credentials = nil
            store.token = nil
            return reply
        }, now: { now }, spacing: .zero)
    await #expect(throws: IntraError.notLoggedIn) { try await client.fetchSnapshot() }
    #expect(store.token == nil)
}

@Test func loginChecksStateAndSavesToken() async throws {
    let srv = server(), store = MemoryStore(token: nil), c = client(srv, store)
    let url = try c.authorizeURL(state: "abc")
    #expect(url.absoluteString.contains("redirect_uri=widget42%3A%2F%2Fcallback"))
    await #expect(throws: IntraError.badCallback) {
        try await c.finishLogin(callback: URL(string: "widget42://callback?code=1&state=evil")!, state: "abc")
    }
    try await c.finishLogin(callback: URL(string: "widget42://callback?code=1&state=abc")!, state: "abc")
    #expect(store.token?.accessToken == "new")
}

@Test func snapshotIsStaleOnlyAfterSixHours() async throws {
    let s = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(!s.isStale(at: now + 6 * 3600))
    #expect(s.isStale(at: now + 6 * 3600 + 1))
}

@Test func responsesAreNeverCachedOnDisk() {
    #expect(IntraClient.session.configuration.urlCache?.diskCapacity ?? 0 == 0)
}

@Test func finishedProjectsAreNewestFirstWithTheirResult() async throws {
    let s = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.finishedProjects?.map(\.name) == ["Project C", "Libft"])
    #expect(s.finishedProjects?.map(\.passed) == [false, true])
    #expect(s.finishedProjects?.map(\.mark) == [0, 125])
}

@Test func registeredEventsAreMarkedAndKeptWhenOneListFails() async throws {
    let both = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(both.events?.map(\.isRegistered) == [true, true])
    let campusOnly = try await client(server(mine: [(500, "{}")]), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(campusOnly.events?.map(\.name) == ["Talk"])
    #expect(campusOnly.events?.first?.isRegistered == nil)
}

@Test func campusWeekStartsOnMondayAndSkipsUnreadableDays() async throws {
    let s = try await client(server(), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.campusTime?["2026-09-01"] == nil)
    let lisbon = TimeZone(identifier: "Europe/Lisbon")!
    let wednesday = try Date("2026-12-16T12:00:00Z", strategy: .iso8601)
    #expect(s.campusWeek(of: wednesday, in: lisbon) == [5400.5, 0, 25200, 0, 0, 0, 0])
    let failed = try await client(server(days: [(403, "{}")]), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(failed.campusWeek(of: wednesday, in: lisbon) == nil)
}

@Test func tooManyRequestsIsTriedOnceMore() async throws {
    let s = try await client(server(days: [(429, "{}"), (200, campusDays)]), MemoryStore(token: fresh)).fetchSnapshot()
    #expect(s.campusTime != nil)
}
