import Foundation
import Testing
@testable import PaceCore

private let lisbon = TimeZone(identifier: "Europe/Lisbon")!
private let portuguese = PaceFormat(language: .portuguese, timeZone: lisbon)
private let english = PaceFormat(language: .english, timeZone: lisbon)

@Test func languageFallsBackToEnglish() {
    #expect(AppLanguage(localization: "pt-PT") == .portuguese)
    #expect(AppLanguage(localization: "pt-pt") == .portuguese)
    #expect(AppLanguage(localization: "en") == .english)
    #expect(AppLanguage(localization: nil) == .english)
}

/// What the system chooses for a bundle with the two languages.
@Test func systemLanguageChoosesTheTranslation() {
    func choice(_ preferred: String...) -> String? {
        Bundle.preferredLocalizations(from: ["en", "pt-PT"], forPreferences: preferred).first
    }
    #expect(choice("pt-PT") == "pt-PT")
    #expect(choice("pt-BR") == "pt-PT")
    #expect(choice("en-US", "pt-PT") == "en")
    #expect(choice("fr-FR") == "en")
}

@Test func datesFollowTheLanguage() {
    let day = Day(year: 2026, month: 12, day: 5)!
    #expect(portuguese.short(day) == "5/12")
    #expect(english.short(day) == "5 Dec")
    #expect(portuguese.full(day) == "05/12/2026")
    #expect(english.full(day) == "05/12/2026")
}

@Test func timesUse24HoursAndLisbonInBothLanguages() {
    let summer = Date(timeIntervalSince1970: 1_783_346_400)  // 2026-07-06 14:00 UTC, 15:00 in Lisbon
    for format in [portuguese, english] {
        #expect(format.agenda(summer) == "06/07, 15:00")
        #expect(format.dateAndTime(summer) == "06/07/2026, 15:00")
    }
}

@Test func numbersFollowTheLanguage() {
    #expect(portuguese.level(2.4) == "2,40")
    #expect(english.level(2.4) == "2.40")
    #expect([2, 0, -1].map(english.signed) == ["+2", "+0", "-1"])
}
