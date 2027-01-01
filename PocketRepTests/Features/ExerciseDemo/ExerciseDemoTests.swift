import AVFoundation
import Testing
@testable import PocketRep

extension OneAtATime {
    @MainActor
    struct ExerciseDemoTests {
        private func clip(_ id: Exercise.ID = "back-squat") throws -> URL { try #require(BundledExerciseDemos().demo(for: id)).video }

        @Test func clipsLoopSilentlyAndPause() async throws {
            let video = try await LoopingVideoPlayer.load(try clip())
            video.isPlaying = true
            try await Task.sleep(for: .seconds(1))
            #expect(video.isPlaying && video.player.isMuted)
            // Jump to just before the end. The loop goes on with the next copy.
            let first = try #require(video.player.currentItem)
            await video.player.seek(to: first.duration - CMTime(value: 1, timescale: 4), toleranceBefore: .zero, toleranceAfter: .zero)
            // A busy Mac needs longer.
            for _ in 0..<10 where video.player.currentItem === first { try await Task.sleep(for: .seconds(1)) }
            #expect(video.isPlaying && video.player.currentItem != nil && video.player.currentItem !== first)
            // Other apps' music goes on with this category.
            #expect(AVAudioSession.sharedInstance().category == .ambient)
            #expect(AVAudioSession.sharedInstance().categoryOptions.contains(.mixWithOthers))
            video.isPlaying = false
            #expect(!video.isPlaying)
            await #expect(throws: (any Error).self) {
                try await LoopingVideoPlayer.load(URL.temporaryDirectory.appending(path: "missing.mp4"))
            }
        }

        /// Every clip of the first workout, played on the device the test runs on.
        @Test func clipsOfTheFirstWorkoutPlay() async throws {
            let catalog = try ExerciseCatalog.test()
            let ids = try #require(try TrainingPlan.sample().schedule.days.first).exercises.map(\.exerciseID).filter {
                catalog[$0]?.hasClip == true
            }
            #expect(ids.count >= 3)
            for id in ids {
                let video = try await LoopingVideoPlayer.load(try clip(id))
                video.isPlaying = true
                // A busy computer may need longer to start.
                for _ in 0..<10 where !(video.player.currentTime().seconds > 0.5) { try await Task.sleep(for: .seconds(0.5)) }
                let time = video.player.currentTime().seconds
                #expect(video.player.currentItem?.status == .readyToPlay && time > 0.5, "\(id)")
                print(
                    "PLAY \(id) ready \(video.player.currentItem?.status == .readyToPlay) time \(time.formatted(.number.precision(.fractionLength(2)))) s"
                )
                video.stop()
            }
        }

        @Test func closedClipsAreReleased() async throws {
            weak var player: AVQueuePlayer?
            for _ in 0..<5 {
                let video = try await LoopingVideoPlayer.load(try clip())
                video.isPlaying = true
                player = video.player
                try await Task.sleep(for: .milliseconds(100))
                video.stop()
            }
            try await Task.sleep(for: .milliseconds(300))
            #expect(player == nil)
        }

        /// Same format for all, so no clip shows edges or a sound icon.
        @Test func clipsHaveOneFormat() async throws {
            let shown = (try ExerciseCatalog.test()).exercises.filter(\.hasClip)
            #expect(shown.count == 64)
            for exercise in shown {
                let asset = AVURLAsset(url: try clip(exercise.id))
                let track = try #require(try await asset.loadTracks(withMediaType: .video).first)
                #expect(try await track.load(.naturalSize) == CGSize(width: 1080, height: 720), "\(exercise.id)")
                #expect(try await asset.loadTracks(withMediaType: .audio).isEmpty, "\(exercise.id)")
            }
        }

        /// No active exercise without a clip, and no clip nobody uses.
        @Test func everyActiveExerciseHasAClip() throws {
            let active = try ExerciseCatalog.test().exercises.filter { $0.role != .archived }
            #expect(active.allSatisfy { $0.hasClip && BundledExerciseDemos().demo(for: $0.id) != nil })
            let bundled = (Bundle.main.urls(forResourcesWithExtension: "mp4", subdirectory: nil) ?? []).map {
                $0.deletingPathExtension().lastPathComponent
            }
            #expect(Set(bundled) == Set(active.map(\.id)))
        }

        /// Two of the newest clips.
        @Test(arguments: ["glute-kickback-machine", "torso-rotation-machine"])
        func newClipsPlay(id: String) async throws {
            let video = try await LoopingVideoPlayer.load(try clip(id))
            video.isPlaying = true
            for _ in 0..<10 where !(video.player.currentTime().seconds > 0.5) { try await Task.sleep(for: .seconds(0.5)) }
            let time = video.player.currentTime().seconds
            #expect(video.player.currentItem?.status == .readyToPlay && time > 0.5)
            print("PLAY \(id) time \(time.formatted(.number.precision(.fractionLength(2)))) s")
            video.stop()
        }

        @Test func anExerciseWithoutAClipHasNoDemo() {
            #expect(BundledExerciseDemos().demo(for: "no-such-exercise") == nil)
        }
    }
}
