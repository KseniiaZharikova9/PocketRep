import AVFoundation
import SwiftUI

/// Shows the clip of an exercise, or a calm placeholder of the same size.
struct ExerciseDemoView: View {
    let exercise: Exercise
    @Environment(\.exerciseDemos) private var demos

    var body: some View {
        Group {
            if exercise.hasClip, let demo = demos.demo(for: exercise.id) {
                DemoClip(exercise: exercise, url: demo.video).id(demo)
            } else {
                DemoPlaceholder(muscle: exercise.muscle)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: Artwork.demoHeight)
    }
}

private struct DemoPlaceholder: View {
    let muscle: MuscleGroup
    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: Spacing.small) {
            Image(systemName: Icon.barbell).font(Typography.hero)
            Text(muscle.title).font(Typography.caption)
        }
        .captionColor()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(.demoMuscle(muscle: muscle.title.string(in: locale))))
    }
}

private struct DemoClip: View {
    @Environment(\.protectedAreas) private var protectedAreas
    let exercise: Exercise
    @Environment(\.locale) private var locale
    let url: URL
    /// Loaded when the clip is first seen and released when its card is gone. Making it in `init` would add a player on every redraw.
    @State private var video: LoopingVideoPlayer?
    @State private var isVisible = false
    @State private var isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
    @State private var hasFailed = false
    /// What the user chose with a tap. Until then the clip plays unless motion or energy should be saved.
    @State private var choice: Bool?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase

    private var wantsToPlay: Bool { choice ?? !(reduceMotion || isLowPower) }
    private var plays: Bool { wantsToPlay && isVisible && scenePhase == .active }

    var body: some View {
        if hasFailed {
            DemoPlaceholder(muscle: exercise.muscle)
        } else {
            Button {
                choice = !wantsToPlay
            } label: {
                VideoSurface(player: video?.player)
                    .overlay {
                        if !wantsToPlay {
                            Label(.demoTapToPlay, systemImage: Icon.play)
                                .font(Typography.rowDetail)
                                .padding(.horizontal, Spacing.card)
                                .frame(minHeight: TouchTarget.comfortable)
                                .glassEffect(.regular, in: .capsule)
                        }
                    }
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(
                Text(
                    .demoLabel(exercise: exercise.name.string(in: locale), cue: exercise.cue(for: protectedAreas)?.string(in: locale) ?? "")
                )
            )
            .accessibilityValue(Text(wantsToPlay ? .demoPlaying : .demoPaused))
            .accessibilityHint(Text(wantsToPlay ? .demoHintPause : .demoHintPlay))
            .accessibilityAddTraits([.isButton, .isImage])
            .onScrollVisibilityChange { isVisible = $0 }
            .task(id: isVisible) { if isVisible { await loadVideo() } }
            .onDisappear {
                isVisible = false
                video?.stop()
                video = nil
            }
            .onChange(of: plays) { video?.isPlaying = plays }
            .onReceive(NotificationCenter.default.publisher(for: .NSProcessInfoPowerStateDidChange).receive(on: RunLoop.main)) { _ in
                isLowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            }
        }
    }

    private func loadVideo() async {
        guard video == nil else { return }
        do {
            let loaded = try await LoopingVideoPlayer.load(url)
            guard !Task.isCancelled else { return loaded.stop() }
            loaded.isPlaying = plays
            video = loaded
        } catch {
            // Scrolled away before the clip was loaded: it is not broken.
            if !Task.isCancelled { hasFailed = true }
        }
    }
}

extension EnvironmentValues {
    /// Some exercises have another cue for people who protect an area.
    @Entry var protectedAreas: Set<Limitation> = []
}
