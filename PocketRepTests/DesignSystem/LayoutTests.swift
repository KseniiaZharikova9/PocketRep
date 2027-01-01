import SwiftUI
import Testing
@testable import PocketRep

/// Measures views without drawing a screen. The widths are those of the iPhone 15 Pro and the iPhone 18 Pro.
@MainActor
struct LayoutTests {
    private nonisolated static let screenWidths: [CGFloat] = [393, 402]
    private static let screenHeight: CGFloat = 852

    private func size(_ view: some View, width: CGFloat, text: DynamicTypeSize = .large) -> CGSize {
        let host = UIHostingController(rootView: view.dynamicTypeSize(text))
        host.safeAreaRegions = []
        return host.sizeThatFits(in: CGSize(width: width, height: .greatestFiniteMagnitude))
    }

    @Test func buttonsAreLargeEnoughToTap() {
        let primary = size(Button(.onboardingCreate) {}.primaryActionStyle(), width: 393)
        let chip = size(ChipGroup(options: [Goal.technique], title: \.title, isSelected: { _ in false }, onTap: { _ in }), width: 393)
        #expect(chip.height >= TouchTarget.minimum)
        #expect(primary.height >= TouchTarget.minimum && primary.width == 393)
    }

    @Test(arguments: screenWidths, [DynamicTypeSize.large, .accessibility5])
    func nothingIsWiderThanTheScreen(width: CGFloat, text: DynamicTypeSize) throws {
        let content = width - Spacing.large * 2 - Spacing.card * 2
        let exercise = try #require(try ExerciseCatalog.test()["dumbbell-bench-press"])
        let sets = AppLanguage.allCases.map { language in
            size(
                PlannedSetList(
                    sets: [PlannedSet(kind: .warmUp, count: 10, weightKg: 0), PlannedSet(kind: .working, count: 12, weightKg: 22.5)],
                    exercise: exercise
                )
                .environment(\.locale, language.locale), width: content, text: text
            ).width
        }
        let row = size(
            WheelRow(title: .onboardingWeight, values: [250.0], selection: .constant(250)) {
                Units.weight($0, locale: Locale(identifier: "en_US"))
            },
            width: content, text: text)
        let chips = size(
            ChipGroup(options: Limitation.allCases, title: \.title, isSelected: { _ in true }, onTap: { _ in }),
            width: content, text: text)
        let button = size(Button(.onboardingCreate) {}.primaryActionStyle(), width: width - Spacing.large * 2, text: text)
        let errors = [PlanError.profileOutOfRange, .noSafeExercise(.shoulders), .generationFailed]
            .map {
                size(ErrorNote(text: $0.message(in: Locale(identifier: "ru"))).card(), width: width - Spacing.large * 2, text: text).height
            }
        #expect(sets.allSatisfy { $0 <= content } && row.width <= content && chips.width <= content && button.width <= width)
        // At accessibility sizes the action scrolls with the form, so only the pinned bar has to stay small.
        if !text.isAccessibilitySize {
            #expect(button.height + (errors.max() ?? 0) < Self.screenHeight / 4)
        }
    }
}
