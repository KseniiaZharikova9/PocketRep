import SwiftUI

/// The system cuts off everything above 160 points, so the parts have fixed sizes that add up to less.
enum ActivityLayout {
    /// The 3:2 shape of the clips.
    static let pictureWidth: CGFloat = 111
    static let pictureHeight: CGFloat = 74
    static let buttonHeight: CGFloat = 44
    static let smallestButtonWidth: CGFloat = 52
    /// Fits 00:00 in the size of a value.
    static let timerWidth: CGFloat = 68
    static let compactTimerWidth: CGFloat = 42
    /// Fits 0:00:00 in the size of a caption.
    static let workoutTimeWidth: CGFloat = 58
    static let titleLines = 2
    static let smallestTextScale = 0.7
}
