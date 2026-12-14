import Foundation
import Testing

@testable import EOCAlert

struct TranslationTests {
    nonisolated static let languages = Bundle.main.localizations.filter { $0 != "Base" }

    @Test func thereAreLanguagesToCheck() {
        #expect(Self.languages.contains("en") && Self.languages.contains("fr"))
    }

    /// A phrase added later must be translated into every language before it ships.
    @Test(arguments: languages)
    func everyPhraseIsTranslated(language: String) throws {
        let english = try phrases(in: "en")
        let translated = try phrases(in: language)
        #expect(Set(translated.keys) == Set(english.keys))
        for (key, text) in translated {
            #expect(!text.isEmpty)
            #expect(text.contains("%@") == key.contains("%@"), "The app's name is missing from: \(text)")
        }
    }

    private func phrases(in language: String) throws -> [String: String] {
        let url = try #require(
            Bundle.main.url(
                forResource: "Localizable", withExtension: "strings", subdirectory: nil,
                localization: language))
        let data = try Data(contentsOf: url)
        return try #require(
            PropertyListSerialization.propertyList(from: data, format: nil) as? [String: String])
    }
}
