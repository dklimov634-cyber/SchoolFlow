import ActivityKit
import Foundation

struct SchoolActivity: ActivityAttributes {
    struct ContentState: Codable, Hashable {
        let title: String
        let room: String
        let phase: String
        let deadline: Date
    }
}
