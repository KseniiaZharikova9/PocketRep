import Foundation
import Testing
@testable import PocketRep

/// Tests use the keys of the catalogs, so a changed text never breaks them and is never copied.
struct TestTextTests {
    private struct Catalog: Decodable {
        struct Entry: Decodable { let localizations: [String: Localization]? }

        struct Localization: Decodable {
            struct Unit: Decodable { let value: String }
            struct Variations: Decodable { let plural: [String: Localization]? }

            let stringUnit: Unit?, variations: Variations?, substitutions: [String: Localization]?

            var values: [String] {
                let nested = Array((variations?.plural ?? [:]).values) + Array((substitutions ?? [:]).values)
                return [stringUnit?.value].compactMap { $0 } + nested.flatMap(\.values)
            }
        }

        let strings: [String: Entry]
    }

    private static let english = "en"
    private static let testFolders = ["PocketRepTests", "PocketRepUITests", "PocketRepTestSupport"]
    /// Shorter texts, such as "3" or "OK", are ordinary values in a test too.
    private static let fewestLetters = 3
    /// A quote of this many words is a copied text even when it is only a part of it.
    private static let fewestQuotedWords = 3

    private func files(in folder: String, type: String) throws -> [URL] {
        let all = FileManager.default.enumerator(at: ProjectFolder.root.appending(path: folder), includingPropertiesForKeys: nil)
        let files = try #require(all).compactMap { $0 as? URL }.filter { $0.pathExtension == type }
        return try files.isEmpty ? #require(nil as [URL]?, "No \(type) files in \(folder)") : files
    }

    private func englishTexts() throws -> [String] {
        try files(in: "PocketRep/Resources", type: "xcstrings").flatMap { file in
            try JSONDecoder().decode(Catalog.self, from: Data(contentsOf: file)).strings.values.flatMap {
                $0.localizations?[Self.english]?.values ?? []
            }
        }
    }

    /// Values match too: a number where the text has a number, and anything where it has a text.
    private func pattern(_ text: String) throws -> Regex<AnyRegexOutput>? {
        let number = /%(\d+\$)?(\([^)]*\))?(#@\w+@|lld|arg)/, words = /%(\d+\$)?(\([^)]*\))?@/
        let fixed = text.replacing(number, with: "").replacing(words, with: "")
        guard fixed.count(where: \.isLetter) >= Self.fewestLetters else { return nil }
        let numbers = text.split(separator: number, omittingEmptySubsequences: false).map { part in
            part.split(separator: words, omittingEmptySubsequences: false).map { NSRegularExpression.escapedPattern(for: String($0)) }
                .joined(separator: ".+")
        }
        return try Regex(numbers.joined(separator: "[0-9]+"))
    }

    private func literals(in source: String) -> [String] { source.matches(of: /"((?:[^"\\]|\\.)*)"/).map { String($0.1) } }

    @Test func testsHaveNoTextsOfTheApp() throws {
        let texts = try englishTexts(), patterns = try texts.compactMap(pattern)
        #expect(patterns.count > 0)
        for file in try Self.testFolders.flatMap({ try files(in: $0, type: "swift") }) {
            let source = try String(contentsOf: file, encoding: .utf8), name = file.lastPathComponent
            #expect(source.firstMatch(of: /\p{Cyrillic}/) == nil, "Cyrillic text in \(name)")
            for literal in literals(in: source) where literal.count(where: \.isLetter) >= Self.fewestLetters {
                let isQuote = literal.split(separator: " ").count >= Self.fewestQuotedWords && texts.contains { $0.contains(literal) }
                #expect(
                    !isQuote && !patterns.contains { literal.wholeMatch(of: $0) != nil }, "\(name) copies a text of the app: \(literal)")
            }
        }
    }

    @Test func aMissingKeyIsAnError() throws {
        let resource = LocalizedStringResource("a.key.of.no.catalog", table: "Localizable", bundle: .main)
        #expect(throws: CatalogText.Missing.self) { try CatalogText.app(.russian)(resource) }
    }
}
