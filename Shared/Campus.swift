import Foundation
import PaceCore

/// Deadlines follow campus time, even while travelling.
enum Campus {
    static let timeZone = TimeZone(identifier: "Europe/Lisbon")!
    static var today: Day { Day(.now, in: timeZone) }
}

extension Day {
    var campusDate: Date { startDate(in: Campus.timeZone) }

    var shortText: String {
        var style = Date.FormatStyle(locale: Locale(identifier: "pt_PT"), timeZone: Campus.timeZone)
        style = style.day().month(.abbreviated)
        return campusDate.formatted(style)
    }

    var fullText: String {
        var style = Date.FormatStyle(locale: Locale(identifier: "pt_PT"), timeZone: Campus.timeZone)
        style = style.day(.twoDigits).month(.twoDigits).year()
        return campusDate.formatted(style)
    }
}

extension Date {
    /// For example "20/12, 15:00", in campus time.
    var agendaText: String {
        formatted(Date.FormatStyle(locale: Locale(identifier: "pt_PT"), timeZone: Campus.timeZone)
            .day(.twoDigits).month(.twoDigits).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }
}
