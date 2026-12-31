import SwiftUI

/// One line in the normal size, or the smaller font where that does not fit.
/// The system draws a text with only a scale factor too small, also when there is enough room.
struct FittingText: View {
    let text: String
    let font: Font
    let smallerFont: Font
    var smallerLines = 1

    init(_ text: String, font: Font, smallerFont: Font, smallerLines: Int = 1) {
        self.text = text
        self.font = font
        self.smallerFont = smallerFont
        self.smallerLines = smallerLines
    }

    var body: some View {
        ViewThatFits(in: .horizontal) {
            Text(text).font(font).lineLimit(1)
            // A second line is easier to read than a very small one.
            Text(text).font(smallerFont).lineLimit(smallerLines)
                .minimumScaleFactor(smallerLines > 1 ? 1 : ActivityLayout.smallestTextScale)
        }
    }
}
