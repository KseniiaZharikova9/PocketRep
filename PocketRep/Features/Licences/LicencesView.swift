import SwiftUI

/// Credits and licences of everything in the app that others made.
struct LicencesView: View {
    var body: some View {
        CardScreen {
            Note(text: .licencesNotEndorsed)
            ForEach(UsedWork.allCases, id: \.self) { work in
                CardSection(title: work.title) {
                    Text(work.credit).font(Typography.rowDetail)
                    if let source = work.source { SourceLinks(sources: [source]) }
                    ForEach(work.licences, id: \.self) { licence in
                        if let page = licence.page { link(to: page, title: licence.title) }
                    }
                    if work == .sentry {
                        NavigationLink {
                            SentryLicenceView()
                        } label: {
                            linkText(.licencesFullText)
                        }
                        .elementID(.sentryLicence)
                    }
                }
            }
        }
        .screenTitle(.licencesTitle)
        .navigationBarTitleDisplayMode(.inline)
    }

    private func link(to page: URL, title: LocalizedStringResource) -> some View {
        Link(destination: page) { linkText(title) }
    }

    private func linkText(_ title: LocalizedStringResource) -> some View {
        Text(title).font(Typography.caption).underline().frame(minHeight: TouchTarget.minimum)
    }
}

/// In English in every language, because only the original counts.
struct SentryLicenceView: View {
    var body: some View {
        CardScreen {
            if let text = SentryLicence.text() {
                Text(verbatim: text).font(Typography.caption).captionColor().textSelection(.enabled)
            }
        }
        .screenTitle(.licencesSentryTitle)
        .navigationBarTitleDisplayMode(.inline)
    }
}
