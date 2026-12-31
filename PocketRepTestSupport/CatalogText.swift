import Foundation

/// Looks texts up by their key in the app's own catalogs, for the language under test.
struct CatalogText {
    /// The key is in no catalog, or not in this language.
    struct Missing: Error, CustomStringConvertible {
        let key: String, language: String
        var description: String { "No text for the key \(key) in \(language)" }
    }

    /// Stand-ins for values a test does not know. `parts(of:)` cuts the text where they are.
    static let anyText = "¤"
    static let anyNumber = 777

    private static let stringTypes = ["strings", "stringsdict"]

    let locale: Locale
    private let language: String
    private let bundle: Bundle

    /// - Parameter bundle: the one the catalogs are built into.
    init(language: String, locale: Locale, bundle: Bundle) {
        self.language = language
        self.locale = locale
        self.bundle = bundle
    }

    /// Never falls back to the key or to another language.
    func callAsFunction(_ resource: LocalizedStringResource) throws -> String {
        guard try hasText(for: resource) else { throw Missing(key: resource.key, language: language) }
        var resource = resource
        resource.locale = locale
        return String(localized: resource)
    }

    /// What is always there, whatever the stand-ins become.
    func parts(of resource: LocalizedStringResource) throws -> [String] {
        try self(resource).replacing(String(Self.anyNumber), with: Self.anyText).split(separator: Self.anyText).map(String.init)
    }

    /// All catalogs of the bundle.
    func tables() throws -> Set<String> {
        let files = try FileManager.default.contentsOfDirectory(at: folder(), includingPropertiesForKeys: nil)
        return Set(files.filter { Self.stringTypes.contains($0.pathExtension) }.map { $0.deletingPathExtension().lastPathComponent })
    }

    func keys(in table: String) throws -> Set<String> {
        Set(try content(of: table).flatMap(\.keys))
    }

    /// Words in the letters of the other language that no text of this language uses. Names such as the app's own are in both.
    func foreignWords(in shown: [String]) throws -> [String] {
        let own = Set(try tables().flatMap { try values(in: $0) }.flatMap(foreignWords))
        return shown.flatMap(foreignWords).filter { !own.contains($0) }
    }

    private func foreignWords(_ text: String) -> [String] {
        let isRussian = locale.language.languageCode == .russian
        return isRussian ? text.matches(of: /[A-Za-z]{3,}/).map { String($0.0) } : text.matches(of: /\p{Cyrillic}+/).map { String($0.0) }
    }

    /// All texts of a catalog, with every plural form.
    private func values(in table: String) throws -> [String] {
        func texts(_ value: Any) -> [String] {
            switch value {
            case let text as String: [text]
            case let nested as [String: Any]: nested.values.flatMap(texts)
            default: []
            }
        }
        return try content(of: table).flatMap { texts($0) }
    }

    private func hasText(for resource: LocalizedStringResource) throws -> Bool {
        guard let table = resource.table else { return try tables().contains { try keys(in: $0).contains(resource.key) } }
        return try keys(in: table).contains(resource.key)
    }

    private func content(of table: String) throws -> [[String: Any]] {
        try Self.stringTypes.compactMap { type in
            let file = try folder().appending(path: "\(table).\(type)")
            guard FileManager.default.fileExists(atPath: file.path()) else { return nil }
            return try PropertyListSerialization.propertyList(from: Data(contentsOf: file), format: nil) as? [String: Any]
        }
    }

    private func folder() throws -> URL {
        guard let path = bundle.path(forResource: language, ofType: "lproj") else { throw Missing(key: "*", language: language) }
        return URL(filePath: path)
    }
}
