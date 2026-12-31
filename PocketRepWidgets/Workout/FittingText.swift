import SwiftUI

/// One line in the normal size, or a smaller one where that does not fit.
struct FittingText: View {
    let text: String
    let font: Font
    let smallerFont: Font

    init(_ text: String, font: Font, smallerFont: Font) {
        self.text = text
        self.font = font
        self.smallerFont = smallerFont
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(text).font(font).fixedSize()
            Text(text).font(smallerFont).lineLimit(1).minimumScaleFactor(ActivityLayout.smallestTextScale)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// Exercises have long names. A second line is easier to read than a very small one.
struct StepTitle: View {
    let title: String
    let lines: Int

    var body: some View {
        if lines > 1 {
            ViewThatFits(in: .horizontal) {
                Text(title).font(ActivityFont.title).fixedSize()
                Text(title).font(Self.smallerFont).lineLimit(lines).fixedSize(horizontal: false, vertical: true)
            }
        } else {
            FittingText(title, font: ActivityFont.title, smallerFont: Self.smallerFont)
        }
    }

    private static let smallerFont = ActivityFont.smallTitle
}
