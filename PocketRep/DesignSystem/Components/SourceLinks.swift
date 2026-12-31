import SwiftUI

/// Web pages a text is based on, each named by its site.
struct SourceLinks: View {
    let sources: [URL]

    var body: some View {
        FlowLayout(spacing: Spacing.medium) {
            ForEach(sources, id: \.self) { url in
                Link(destination: url) {
                    Text(.sourceLink(site: url.host()?.replacing("www.", with: "") ?? url.absoluteString))
                        .underline()
                        .frame(minHeight: TouchTarget.minimum)
                }
            }
        }
        .font(Typography.caption)
    }
}
