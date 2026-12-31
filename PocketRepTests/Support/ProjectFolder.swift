import Foundation

/// The sources of the project, for tests that read files.
enum ProjectFolder {
    /// This file is in PocketRepTests/Support.
    static let root = URL(filePath: #filePath).deletingLastPathComponent().deletingLastPathComponent().deletingLastPathComponent()
    static let app = root.appending(path: "PocketRep/")
    static let package = root.appending(path: "Packages/PocketRepAI/Sources")
    static let widgets = root.appending(path: "PocketRepWidgets/")
    static let activity = root.appending(path: "PocketRepActivity/")
    static let fixtures = root.appending(path: "PocketRepTests/Fixtures")
}
