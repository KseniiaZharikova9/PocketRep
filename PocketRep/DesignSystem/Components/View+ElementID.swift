import SwiftUI

extension View {
    func elementID(_ id: ElementID) -> some View { accessibilityIdentifier(id.name) }
}
