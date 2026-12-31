import SwiftUI

/// The standard sizes of the text styles as fixed numbers.
/// The system measures a text style smaller than it draws it here, so texts would be cut off or stand beside their center.
/// The height has a limit too, so bigger texts would not fit.
enum ActivityFont {
    static let symbol = Font.system(size: 34, weight: .medium)
    static let value = Font.system(size: 22, weight: .semibold)
    static let title = Font.system(size: 17, weight: .semibold)
    static let smallTitle = Font.system(size: 15, weight: .semibold)
    static let detail = Font.system(size: 15)
    static let caption = Font.system(size: 13)
    static let smallButton = Font.system(size: 13, weight: .semibold)
}
