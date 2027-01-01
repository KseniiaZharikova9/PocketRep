import Foundation
import OSLog
@testable import PocketRep

/// Remembers the choice like the system does, without touching the app's own settings.
@MainActor
final class FakeLanguageStore: LanguageStoring {
    private(set) var saved: String?
    private let phoneLanguage: String?
    init(_ saved: String? = nil, phoneLanguage: String? = nil) {
        self.saved = saved
        self.phoneLanguage = phoneLanguage
    }
    func load() -> String? { saved }
    func loadPhoneLanguage() -> String? { phoneLanguage }
    func save(_ identifier: String) { saved = identifier }
}

extension LanguageService {
    static func test(_ language: AppLanguage = .english) -> LanguageService { LanguageService(store: FakeLanguageStore(language.rawValue)) }
}
