import Foundation
import OSLog
import PaceCore
import Security

/// What the user configured. The app writes it, the widget only reads it.
struct PaceSettings: Codable, Equatable {
    var plan: PacePlan
    var milestone: Milestone
    /// Day the current milestone started (optional, only for the progress ring).
    var milestoneStartedOn: Day?
    /// The pace whose deadline was missed, until the user confirms the change.
    var missedPace: Pace?

    /// With the pace of that day, after any missed deadline.
    func updated(on today: Day) -> PaceSettings {
        var new = self
        new.plan = plan.movedToNextPace(milestone: milestone, today: today)
        if new.plan.pace != plan.pace { new.missedPace = missedPace ?? plan.pace }
        return new
    }

    func status(on today: Day) -> MilestoneStatus {
        plan.status(milestone: milestone, startedOn: milestoneStartedOn, today: today)
    }
}

/// "<ID_PREFIX>.Widget42", read from the bundle: the widget's identifier only adds a suffix.
let appIdentifier: String = {
    let id = Bundle.main.bundleIdentifier ?? "Widget42"
    let suffix = ".PaceWidget"
    return id.hasSuffix(suffix) ? String(id.dropLast(suffix.count)) : id
}()

/// JSON files in the container shared by the app and the widget.
enum SharedFile: String {
    case settings = "pace-settings.json"
    case intra = "intra.json"

    private static let log = Logger(subsystem: appIdentifier, category: "SharedFile")

    /// On macOS the group starts with the signing team identifier, so it is read from
    /// the signature itself. The system would refuse a "group." one.
    private static let appGroup: String = {
        #if os(macOS)
            let key = "com.apple.security.application-groups" as CFString
            if let task = SecTaskCreateFromSelf(nil),
                let groups = SecTaskCopyValueForEntitlement(task, key, nil) as? [String],
                let group = groups.first
            {
                return group
            }
        #endif
        return "group.\(appIdentifier)"
    }()

    private func url() throws -> URL {
        guard let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: Self.appGroup) else {
            throw CocoaError(.fileNoSuchFile)
        }
        return container.appending(path: "Library/Application Support/\(rawValue)")
    }

    /// `nil` if the file does not exist yet or cannot be read.
    func load<T: Decodable>() -> T? {
        do {
            let value = try JSONDecoder().decode(T.self, from: Data(contentsOf: url()))
            Self.log.notice("Read: \(rawValue, privacy: .public)")
            return value
        } catch {
            Self.log.error("Not read: \(rawValue, privacy: .public): \(error.localizedDescription, privacy: .public)")
            return nil
        }
    }

    func save(_ value: some Encodable) throws {
        let url = try url()
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(value).write(to: url, options: .atomic)
    }

    func delete() { try? FileManager.default.removeItem(at: url()) }
}

enum PaceStore {
    static func load() -> PaceSettings? { SharedFile.settings.load() }
    static func save(_ settings: PaceSettings) throws { try SharedFile.settings.save(settings) }
}
