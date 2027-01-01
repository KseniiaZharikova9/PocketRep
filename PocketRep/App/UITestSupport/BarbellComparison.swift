#if DEBUG
    import RealityKit
    import SwiftUI

    /// The barbell as a live scene at the end of its turn, and under it the still picture that takes its place. For UI tests.
    struct BarbellComparison: View {
        /// The height on Today is the same for every text size. On Welcome it is the one for the largest texts, so that both fit.
        enum Place: String, CaseIterable { case today, welcome }

        static func isWanted(in environment: [String: String]) -> Bool { environment[SampleKey.comparesBarbells.rawValue] != nil }

        var body: some View {
            VStack(spacing: 0) {
                ForEach(Place.allCases, id: \.self) { place in
                    row(at: place) { finishedScene }.elementID(.barbellScene(at: place.rawValue))
                    row(at: place) { BarbellView(stage: BarbellStage(hasScene: false)) }.elementID(.barbellPicture(at: place.rawValue))
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Palette.backdrop)
        }

        @ViewBuilder private func row(at place: Place, @ViewBuilder barbell: () -> some View) -> some View {
            switch place {
            case .today: barbell().frame(height: Artwork.todayHeight).accessibilityElement(children: .ignore)
            case .welcome:
                barbell()
                    .containerRelativeFrame(.vertical) { height, _ in (height * Artwork.welcomeShareLargeText).rounded() }
                    .accessibilityElement(children: .ignore)
            }
        }

        private var finishedScene: some View {
            RealityView { content in
                content.camera = .virtual
                // Without a scene this half stays empty, and the test fails.
                guard let scene = try? await BarbellScene(pose: .final) else { return }
                scene.entities.forEach(content.add)
            }
        }
    }
#endif
