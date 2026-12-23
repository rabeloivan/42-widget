import Foundation
import Testing
@testable import IntraAPI

private let allErrors: [IntraError] = [
    .notLoggedIn, .invalidClient, .sessionExpired, .badCallback, .rateLimited, .offline, .unexpected, .http(503),
]

private func bundle(_ language: String) throws -> Bundle {
    // The build may write the folder name in lower case.
    let path = IntraError.resources.path(forResource: language, ofType: "lproj")
        ?? IntraError.resources.path(forResource: language.lowercased(), ofType: "lproj")
    let folder = try #require(path)
    return try #require(Bundle(path: folder))
}

@Test func everyErrorIsTranslated() throws {
    let english = try bundle("en"), portuguese = try bundle("pt-PT")
    for error in allErrors {
        let en = error.message(in: english), pt = error.message(in: portuguese)
        #expect(!en.hasPrefix("error.") && !pt.hasPrefix("error."), "\(error)")
        #expect(en != pt, "\(error)")
    }
    #expect(IntraError.http(503).message(in: english) == "The intra replied with error 503.")
    #expect(IntraError.http(503).message(in: portuguese) == "O intra respondeu com o erro 503.")
    #expect(IntraError.sessionExpired.message(in: portuguese) == "A sessão expirou. Inicia sessão outra vez.")
}

@Test func savedStateKeepsTheKindOfErrorAndNotItsText() throws {
    for error in allErrors {
        let state = IntraState(failure: error)
        let data = try JSONEncoder().encode(state)
        #expect(try JSONDecoder().decode(IntraState.self, from: data) == state)
        let text = try #require(error.errorDescription)
        #expect(!String(decoding: data, as: UTF8.self).contains(text))
        #expect(state.needsLogin == error.needsUser)
    }
}

@Test func filesFromOlderVersionsStillLoad() throws {
    let old = #"""
    {"snapshot":{"fetchedAt":800000000,"level":2.42,"projects":[],
      "evaluations":[{"id":1,"beginAt":800007200,"project":"Projeto","isEvaluator":true}],"events":[]},
     "error":"A sessão expirou. Inicia sessão outra vez.","needsLogin":true}
    """#
    let state = try JSONDecoder().decode(IntraState.self, from: Data(old.utf8))
    #expect(state.snapshot?.level == 2.42)
    #expect(state.snapshot?.evaluations?.first?.project == "Projeto")
    #expect(state.message == "A sessão expirou. Inicia sessão outra vez.")
    #expect(state.needsLogin)

    let working = try JSONDecoder().decode(IntraState.self, from: Data(#"{"needsLogin":false}"#.utf8))
    #expect(working == IntraState())
    #expect(working.message == nil)
}

@Test func unknownErrorCodeDoesNotLoseTheData() throws {
    let state = try JSONDecoder().decode(IntraState.self, from: Data(#"{"failure":"new","needsLogin":false}"#.utf8))
    #expect(state.failure == .unexpected)
}

@Test func anyErrorBecomesOneThatCanBeTranslated() {
    #expect(IntraError(URLError(.notConnectedToInternet)) == .offline)
    #expect(IntraError(IntraError.rateLimited) == .rateLimited)
    #expect(IntraError(CocoaError(.fileNoSuchFile)) == .unexpected)
}

/// The catalog is outside the package, but a missing translation would only show on screen.
@Test func appCatalogHasBothLanguages() throws {
    struct Catalog: Decodable {
        struct Entry: Decodable { var localizations: [String: Localization]? }
        struct Localization: Decodable { var stringUnit: Unit? }
        struct Unit: Decodable { var state: String; var value: String }
        var sourceLanguage: String
        var strings: [String: Entry]
    }
    let file = URL(filePath: #filePath).appending(path: "../../../../Shared/Localizable.xcstrings").standardizedFileURL
    let catalog = try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: file))
    #expect(catalog.sourceLanguage == "en")
    let specifier = /%(?:\d+\$)?(?:lld|@)/
    for (key, entry) in catalog.strings {
        for language in ["en", "pt-PT"] {
            let unit = try #require(entry.localizations?[language]?.stringUnit, "\(language): \(key)")
            #expect(unit.state == "translated" && !unit.value.isEmpty, "\(language): \(key)")
            #expect(unit.value.matches(of: specifier).count == key.matches(of: specifier).count, "\(language): \(key)")
        }
    }
    func portuguese(_ key: String) -> String? { catalog.strings[key]?.localizations?["pt-PT"]?.stringUnit?.value }
    #expect(portuguese("day left") == "dia restante")
    #expect(portuguese("days left") == "dias restantes")
    #expect(portuguese("day overdue") == "dia de atraso")
    #expect(portuguese("days overdue") == "dias de atraso")
}
