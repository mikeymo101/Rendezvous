import ActivityKit
import Foundation

/// Compiled into both the app (to start the activity) and the widget (to draw it).
struct MissionAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var expiresAt: Date
        var subtitle: String
    }

    var missionID: String
    var missionTitle: String
    var heartReward: Int
}
