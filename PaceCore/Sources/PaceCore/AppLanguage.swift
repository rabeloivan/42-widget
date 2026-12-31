import Foundation

/// The two languages of the interface.
public enum AppLanguage: Sendable {
    case english, portuguese

    /// `localization` is the one the system chose from the bundle, such as "pt-PT".
    public init(localization: String?) {
        self = localization?.lowercased().hasPrefix("pt") == true ? .portuguese : .english
    }

    /// Fixed by language, not by the device's region: day first and 24 hours, as on the intra.
    public var locale: Locale { Locale(identifier: self == .portuguese ? "pt_PT" : "en_GB") }
}

/// Dates and numbers as the interface writes them.
public struct PaceFormat: Sendable {
    public let locale: Locale
    public let timeZone: TimeZone

    public init(language: AppLanguage, timeZone: TimeZone) {
        locale = language.locale
        self.timeZone = timeZone
    }

    private var date: Date.FormatStyle { Date.FormatStyle(locale: locale, timeZone: timeZone) }

    /// "5/12" or "5 Dec".
    public func short(_ day: Day) -> String {
        day.startDate(in: timeZone).formatted(date.day().month(.abbreviated))
    }

    /// "20/12/2026".
    public func full(_ day: Day) -> String {
        day.startDate(in: timeZone).formatted(date.day(.twoDigits).month(.twoDigits).year())
    }

    /// "20/12, 15:00".
    public func agenda(_ date: Date) -> String {
        date.formatted(self.date.day(.twoDigits).month(.twoDigits).hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// "20/12/2026, 15:00".
    public func dateAndTime(_ date: Date) -> String {
        date.formatted(
            self.date.day(.twoDigits).month(.twoDigits).year()
                .hour(.twoDigits(amPM: .omitted)).minute(.twoDigits))
    }

    /// "2,42" or "2.42".
    public func level(_ level: Double) -> String {
        level.formatted(.number.precision(.fractionLength(2)).locale(locale))
    }

    /// "+2", "-1" or "+0".
    public func signed(_ days: Int) -> String {
        days.formatted(.number.sign(strategy: .always()).locale(locale))
    }
}
