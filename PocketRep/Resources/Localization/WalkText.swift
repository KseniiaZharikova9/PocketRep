import Foundation

extension Walks.Place {
    var title: LocalizedStringResource {
        switch self {
        case .before: .walkBeforeTitle
        case .after: .walkAfterTitle
        }
    }

    var advice: LocalizedStringResource {
        switch self {
        case .before: .walkBeforeAdvice
        case .after: .walkAfterAdvice
        }
    }

    func line(minutes: String, speed: String) -> LocalizedStringResource {
        switch self {
        case .before: .walkBeforeLine(minutes: minutes, speed: speed)
        case .after: .walkAfterLine(minutes: minutes, speed: speed)
        }
    }

    var skipped: LocalizedStringResource {
        switch self {
        case .before: .walkBeforeSkipped
        case .after: .walkAfterSkipped
        }
    }
}
