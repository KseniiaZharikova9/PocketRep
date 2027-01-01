import Foundation
import Testing
@testable import PocketRep

struct LicencesTests {
    @Test(arguments: UsedWork.allCases)
    func everyWorkIsCreditedInBothLanguages(work: UsedWork) throws {
        #expect(work.source != nil)
        for language in AppLanguage.allCases {
            let text = CatalogText.app(language)
            #expect(try !text(work.title).isEmpty && !text(work.credit).isEmpty)
        }
    }

    @Test(arguments: OpenLicence.allCases)
    func everyOpenLicenceHasAPage(licence: OpenLicence) { #expect(licence.page != nil) }

    @Test func theLicenceOfSentryIsInTheApp() throws { #expect(try !#require(SentryLicence.text()).isEmpty) }

    @Test(arguments: AppLanguage.allCases)
    func thePrivacyPolicyIsInEveryLanguage(language: AppLanguage) throws {
        let address = try #require(PrivacyConstants.policyAddresses[language].flatMap(URL.init(string:)))
        #expect(FileManager.default.fileExists(atPath: ProjectFolder.root.appending(path: address.lastPathComponent).path()))
    }
}
