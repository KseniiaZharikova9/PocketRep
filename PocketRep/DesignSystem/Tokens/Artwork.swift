import SwiftUI

/// Sizes of decoration and charts, which do not hold text.
enum Artwork {
    /// Share of the welcome screen.
    static let welcomeShare: CGFloat = 0.68
    /// Share of the welcome screen at accessibility text sizes, where the words need the room.
    static let welcomeShareLargeText: CGFloat = 0.3
    static let todayHeight: CGFloat = 130
    /// Leaves room for the sets on the smallest supported Pro iPhone. The 3:2 clip keeps its shape inside.
    static let demoHeight: CGFloat = 160
    static let barThickness: CGFloat = 6
    static let chartRowHeight: CGFloat = 32
    static let lineChartHeight: CGFloat = 200
    static let lineWidth: CGFloat = 2
    static let pointArea: CGFloat = 50
    static let selectedPointArea: CGFloat = 120
}
