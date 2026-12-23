import Foundation
import PaceCore

/// Deadlines follow campus time, even while travelling.
enum Campus {
    static let timeZone = TimeZone(identifier: "Europe/Lisbon")!
    static var today: Day { Day(.now, in: timeZone) }

    /// In the language the system chose for this app: Portuguese, or English for everyone else.
    static let format = PaceFormat(
        language: AppLanguage(localization: Bundle.main.preferredLocalizations.first), timeZone: timeZone)
}

extension Day {
    var campusDate: Date { startDate(in: Campus.timeZone) }
    var shortText: String { Campus.format.short(self) }
    var fullText: String { Campus.format.full(self) }
}

extension Date {
    /// For example "20/12, 15:00", in campus time.
    var agendaText: String { Campus.format.agenda(self) }
}
