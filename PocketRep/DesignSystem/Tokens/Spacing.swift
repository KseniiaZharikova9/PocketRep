import SwiftUI

// Sizes follow Apple's iOS and iPadOS 27 UI kit for Figma, Examples > iPhone.
// Native bars, pickers, switches and sheets already draw the kit's metrics. These tokens are only for the
// views the app draws itself.

enum Spacing {
    /// Between a value and its caption.
    static let xSmall: CGFloat = 4
    /// Between chips, and between lines of one card.
    static let small: CGFloat = 8
    /// Between cards.
    static let medium: CGFloat = 12
    /// Screen margin and inner row padding.
    static let large: CGFloat = 16
    /// Inner padding of a card.
    static let card: CGFloat = 20
    /// Between groups of content.
    static let section: CGFloat = 28
}
