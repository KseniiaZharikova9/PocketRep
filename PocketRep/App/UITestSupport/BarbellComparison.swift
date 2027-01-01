#if DEBUG
    import RealityKit
    import SwiftUI

    /// The barbell as a live scene at the end of its turn, and the still picture that takes its place. For UI tests.
    struct BarbellComparison: View {
        private enum Place: String {
            /// The same height for every text size.
            case today
            case welcomeLargestText
            case welcome

            /// Of the screen. Nil where the height is fixed.
            var share: CGFloat? {
                switch self {
                case .today: nil
                case .welcomeLargestText: Artwork.welcomeShareLargeText
                case .welcome: Artwork.welcomeShare
                }
            }
        }

        private let page: BarbellPage

        /// Nil in every other start.
        init?(environment: [String: String]) {
            guard let page = environment[SampleKey.comparesBarbells.rawValue].flatMap(BarbellPage.init(rawValue:)) else { return nil }
            self.page = page
        }

        var body: some View {
            VStack(spacing: 0) {
                switch page {
                case .sceneAbovePicture:
                    scene(at: .today)
                    picture(at: .today)
                    scene(at: .welcomeLargestText)
                    picture(at: .welcomeLargestText)
                case .largeScene: scene(at: .welcome)
                case .largePicture: picture(at: .welcome)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.backdrop)
        }

        private func scene(at place: Place) -> some View {
            sized(finishedScene, for: place).elementID(.barbellScene(at: place.rawValue))
        }

        private func picture(at place: Place) -> some View {
            sized(BarbellView(stage: BarbellStage(hasScene: false)), for: place).elementID(.barbellPicture(at: place.rawValue))
        }

        @ViewBuilder private func sized(_ barbell: some View, for place: Place) -> some View {
            if let share = place.share {
                barbell.containerRelativeFrame(.vertical) { height, _ in (height * share).rounded() }
                    .accessibilityElement(children: .ignore)
            } else {
                barbell.frame(height: Artwork.todayHeight).accessibilityElement(children: .ignore)
            }
        }

        private var finishedScene: some View {
            RealityView { content in
                content.camera = .virtual
                // Without a scene this place stays empty, and the test fails.
                guard let scene = try? await BarbellScene(pose: .final) else { return }
                scene.entities.forEach(content.add)
            }
        }
    }
#endif
