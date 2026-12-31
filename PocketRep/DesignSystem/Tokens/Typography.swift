import SwiftUI

/// Text roles. All of them follow Dynamic Type.
enum Typography {
    static let hero = Font.system(.largeTitle, weight: .medium)
    static let screenTitle = Font.system(.title, weight: .semibold)
    static let cardTitle = Font.system(.title2, weight: .semibold)
    static let rowTitle = Font.body
    static let sectionTitle = Font.headline
    static let value = Font.system(.title2, weight: .semibold).monospacedDigit()
    static let mainValue = Font.system(.largeTitle, weight: .semibold).monospacedDigit()
    static let rowDetail = Font.subheadline
    static let caption = Font.footnote
}
