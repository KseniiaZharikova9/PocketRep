import SwiftUI

/// The system cuts off everything above 160 points, so the parts have fixed sizes that add up to less.
enum ActivityLayout {
    /// What differs between the two places.
    struct Place {
        /// In the 3:2 shape of the clips.
        let picture: CGSize
        let titleLines: Int
        let buttonHeight: CGFloat
    }

    static let lockScreen = Place(picture: CGSize(width: 111, height: 74), titleLines: 2, buttonHeight: 44)
    /// The camera takes a part of the height.
    static let dynamicIsland = Place(picture: CGSize(width: 84, height: 56), titleLines: 1, buttonHeight: 38)
    static let pictureCornerRadius: CGFloat = 10
    static let smallestButtonWidth: CGFloat = 52
    /// Fits 00:00 in the size of a value.
    static let timerWidth: CGFloat = 68
    static let compactTimerWidth: CGFloat = 42
    /// Fits 0:00:00 in the size of a caption.
    static let workoutTimeWidth: CGFloat = 58
    static let smallestTextScale = 0.7
}
