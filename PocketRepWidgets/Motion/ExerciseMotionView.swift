import SwiftUI

/// Repeats an exercise on the Lock Screen, where the system plays no video and runs no code of the app.
///
/// Only timer texts move there by themselves. So every frame lies behind a timer whose font, `MotionWindow`, draws a full
/// square for the seconds that end in 0 or 5 and nothing for all others: the frame is seen for one second out of five.
/// Each timer starts a quarter of a second after the one before, and the newest frame lies on top.
struct ExerciseMotionView: View {
    let motion: ExerciseMotion
    let isMoving: Bool
    @Environment(\.isLuminanceReduced) private var isLuminanceReduced
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let secondsPerLoop = 5.0
    private static let secondsPerFrame = secondsPerLoop / Double(ExerciseMotion.frameCount)
    /// How many frames are seen at once, because each one stays for a whole second.
    private static let framesPerSecond = Int(1 / secondsPerFrame)
    /// All timers have to be running already.
    private static let headStart = 2 * secondsPerLoop
    private static let scale: CGFloat = 3
    /// The system removes every activity after 12 hours.
    private static let longestActivityInSeconds: TimeInterval = 13 * 3600
    /// As in 12:00:00.
    private static let mostCharacters: CGFloat = 8

    var body: some View {
        // The always-on display updates once a minute, so a frame could be missing there.
        if isMoving, !isLuminanceReduced, !reduceMotion {
            let start = Date(timeIntervalSinceReferenceDate: (Date.now.timeIntervalSinceReferenceDate - Self.headStart).rounded(.down))
            GeometryReader { geometry in
                ZStack {
                    picture(0)
                    ForEach(motion.frames.indices, id: \.self) { frame in
                        let isOnTopOfTheNextLoop = frame > ExerciseMotion.frameCount - Self.framesPerSecond
                        picture(frame)
                            .mask { window(frame, start, geometry.size.width) }
                            // The last frames lie above the first ones, so they have to be gone when the loop starts again.
                            .mask {
                                if isOnTopOfTheNextLoop {
                                    window(ExerciseMotion.frameCount - Self.framesPerSecond, start, geometry.size.width)
                                } else {
                                    Rectangle()
                                }
                            }
                    }
                }
            }
        } else {
            picture(0)
        }
    }

    private func picture(_ frame: Int) -> some View {
        Image(decorative: motion.frames[frame], scale: Self.scale).resizable().scaledToFit()
    }

    /// Only the last digit is inside of the frame. It is as wide as the picture.
    /// The text gets a fixed width, because the Lock Screen draws no timer that has to find its own.
    private func window(_ frame: Int, _ start: Date, _ width: CGFloat) -> some View {
        let start = start.addingTimeInterval(Double(frame) * Self.secondsPerFrame)
        return Color.clear
            .overlay(alignment: .trailing) {
                Text(timerInterval: start...start.addingTimeInterval(Self.longestActivityInSeconds), countsDown: false)
                    .font(.custom(MotionWindowFont.name, fixedSize: width))
                    .lineLimit(1)
                    .multilineTextAlignment(.trailing)
                    .frame(width: width * Self.mostCharacters, alignment: .trailing)
            }
            .clipped()
    }
}

/// `Tools/make-motion-window-font.py` makes this font.
private enum MotionWindowFont { static let name = "MotionWindow" }
