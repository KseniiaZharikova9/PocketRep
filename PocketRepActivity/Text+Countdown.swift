import SwiftUI

extension Text {
    /// The time that is left. During a pause it stands still.
    /// The pause of `Text(timerInterval:)` works only when the time counts up, so a pause shows a plain text here.
    static func countdown(_ time: ClosedRange<Date>, pausedAt: Date?) -> Text {
        guard let pausedAt else { return Text(timerInterval: time, countsDown: true) }
        let left = Duration.seconds(max(time.upperBound.timeIntervalSince(pausedAt), 0))
        return Text(left, format: .time(pattern: .minuteSecond(padMinuteToLength: 1, roundFractionalSeconds: .up)))
    }
}
