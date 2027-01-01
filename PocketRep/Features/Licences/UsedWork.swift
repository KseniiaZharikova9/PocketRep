import Foundation

/// The work of others that the app is built on.
enum UsedWork: CaseIterable {
    case trainingLogs, articles, figure, sentry

    var title: LocalizedStringResource {
        switch self {
        case .trainingLogs: .licencesTrainingLogsTitle
        case .articles: .licencesArticlesTitle
        case .figure: .licencesFigureTitle
        case .sentry: .licencesSentryTitle
        }
    }

    /// Who made it, and what was changed.
    var credit: LocalizedStringResource {
        switch self {
        case .trainingLogs: .licencesTrainingLogsCredit
        case .articles: .licencesArticlesCredit
        case .figure: .licencesFigureCredit
        case .sentry: .licencesSentryCredit
        }
    }

    var source: URL? {
        switch self {
        case .trainingLogs: URL(string: LicenceConstants.trainingLogs)
        case .articles: URL(string: LicenceConstants.articles)
        case .figure: URL(string: LicenceConstants.figure)
        case .sentry: URL(string: LicenceConstants.sentry)
        }
    }

    /// Licences with a page of their own. The text of the others is in the app.
    var licences: [OpenLicence] {
        switch self {
        case .trainingLogs: [.attribution]
        case .articles: [.attribution, .publicDomain]
        case .figure: [.publicDomain]
        case .sentry: []
        }
    }
}

enum OpenLicence: CaseIterable {
    case attribution, publicDomain

    var title: LocalizedStringResource {
        switch self {
        case .attribution: .licencesAttribution
        case .publicDomain: .licencesPublicDomain
        }
    }

    var page: URL? {
        switch self {
        case .attribution: URL(string: LicenceConstants.attribution)
        case .publicDomain: URL(string: LicenceConstants.publicDomain)
        }
    }
}

/// The licence of Sentry has to come with every copy of the app, word for word.
enum SentryLicence {
    static func text(in bundle: Bundle = .main) -> String? {
        bundle.url(forResource: ResourceNames.sentryLicence, withExtension: ResourceNames.licenceExtension)
            .flatMap { try? String(contentsOf: $0, encoding: .utf8) }
    }
}
