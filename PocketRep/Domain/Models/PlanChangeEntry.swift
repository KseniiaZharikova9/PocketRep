import Foundation

struct PlanChangeEntry: Codable, Hashable, Identifiable, Sendable {
    let id: UUID
    let date: Date
    let changes: [PlanChange]
    /// Only the newest change can be undone.
    var before: PlanState?
}
