import Foundation
import OSLog
@testable import PocketRep

/// Remembers the choice like the system does, without touching the app's own settings.
@MainActor
final class FakeLanguageStore: LanguageStoring {
    private(set) var saved: String?
    init(_ saved: String? = nil) { self.saved = saved }
    func load() -> String? { saved }
    func save(_ identifier: String) { saved = identifier }
}

extension LanguageService {
    static func test(_ language: AppLanguage = .english) -> LanguageService { LanguageService(store: FakeLanguageStore(language.rawValue)) }
}
