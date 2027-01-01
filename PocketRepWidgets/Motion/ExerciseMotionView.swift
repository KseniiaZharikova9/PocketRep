import SwiftUI

/// Repeats an exercise on the Lock Screen, where the system plays no video and runs no code of the app.
///
/// Only timer texts move there by themselves. So every frame lies behind a timer whose font, `MotionWindow`, draws a full
/// square for the seconds that end in 0 or 5 and nothing for all others: the frame is seen for one second out of five.
/// Each timer starts a tenth of a second after the one before, and the newest frame lies on top.
///
/// The system draws all timers again every second. So they are tiny, and only their result is made as large as the picture.
struct ExerciseMotionView: View {
    let motion: ExerciseMotion
    let isMoving: Bool
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let secondsPerLoop = 5.0
    private static let secondsPerFrame = secondsPerLoop / Double(ExerciseMotion.frameCount)
    /// The frames of the last second of the loop. They lie above the first ones and would still be seen when it starts again.
    private static let firstFrameOfTheLastSecond = ExerciseMotion.frameCount - ExerciseMotion.frameCount / Int(secondsPerLoop)
    /// All timers have to be running already.
    private static let headStart = 2 * secondsPerLoop
    private static let scale: CGFloat = 2
    private static let fontSize: CGFloat = 4
    /// The system removes every activity after 12 hours.
    private static let longestActivityInSeconds: TimeInterval = 13 * 3600
    /// As in 12:00:00.
    private static let mostCharacters: CGFloat = 8

    var body: some View {
        // The always-on display updates once a minute, so a frame could be missing there.
        if isMoving, !isLuminanceReduced, !reduceMotion {
            let start = Date(timeIntervalSinceReferenceDate: (Date.now.timeIntervalSinceReferenceDate - Self.headStart).rounded(.down))
            GeometryReader { geometry in
                let width = geometry.size.width
                ZStack {
                    picture(0)
                    frames(0..<Self.firstFrameOfTheLastSecond, start, width)
                    // All of them are gone with the first of them.
                    ZStack { frames(Self.firstFrameOfTheLastSecond..<ExerciseMotion.frameCount, start, width) }
                        .mask { window(Self.firstFrameOfTheLastSecond, start, width) }
                }
            }
        } else {
            picture(0)
        }
    }

    private func frames(_ range: Range<Int>, _ start: Date, _ width: CGFloat) -> some View {
        ForEach(range, id: \.self) { frame in
            picture(frame).mask { window(frame, start, width) }
        }
    }

    private func picture(_ frame: Int) -> some View {
        Image(decorative: motion.frames[frame], scale: Self.scale).resizable().scaledToFit()
    }

    /// Only the last digit is inside of the frame. It becomes as wide as the picture.
    /// The text gets a fixed width, because the Lock Screen draws no timer that has to find its own.
    private func window(_ frame: Int, _ start: Date, _ width: CGFloat) -> some View {
        let start = start.addingTimeInterval(Double(frame) * Self.secondsPerFrame)
        return Color.clear
            .overlay(alignment: .trailing) {
                Text(timerInterval: start...start.addingTimeInterval(Self.longestActivityInSeconds), countsDown: false)
                    .font(.custom(MotionWindowFont.name, fixedSize: Self.fontSize))
                    .lineLimit(1)
                    .multilineTextAlignment(.trailing)
                    .frame(width: Self.fontSize * Self.mostCharacters, alignment: .trailing)
                    .scaleEffect(width / Self.fontSize, anchor: .trailing)
            }
            .clipped()
    }
}

/// `Tools/make-motion-window-font.py` makes this font.
private enum MotionWindowFont { static let name = "MotionWindow" }
