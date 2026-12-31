import SwiftUI

struct StorageUnavailableView: View {
    let onRetry: () async -> Void

    var body: some View {
        ScrollView {
            ContentUnavailableView {
                Label(.storageTitle, systemImage: Icon.storageProblem)
            } description: {
                Text(.storageMessage).captionColor()
            }
            .containerRelativeFrame(.vertical) { height, _ in height }
        }
        .scrollBounceBehavior(.basedOnSize)
        .screenBackdrop()
        .bottomAction {
            Button(.storageRetry) { Task { await onRetry() } }
                .primaryActionStyle()
        }
    }
}
