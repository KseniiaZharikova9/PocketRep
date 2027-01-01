import SwiftUI

/// The only question about a break. Closing it counts as "did not train".
struct BreakCard: View {
    let question: BreakRules.Question
    let onAnswer: (_ trained: Bool) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Spacing.medium) {
            Text(.breakQuestion(days: question.days)).font(Typography.cardTitle)
            Button(.breakDidNotTrain) { onAnswer(false) }.secondaryActionStyle().elementID(.didNotTrain)
            Button(.breakForgotToLog) { onAnswer(true) }.secondaryActionStyle().elementID(.forgotToLog)
        }
        .card()
    }
}
