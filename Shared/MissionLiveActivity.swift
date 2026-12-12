import ActivityKit
import WidgetKit
import SwiftUI

struct MissionAttributes: ActivityAttributes {
    public struct ContentState: Codable, Hashable {
        var expiresAt: Date
        var distanceText: String
    }

    var missionTitle: String
    var heartReward: Int
}

@available(iOS 16.2, *)
struct MissionLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MissionAttributes.self) { context in
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("ACTIVE MISSION")
                        .font(.caption2.bold())
                        .foregroundColor(.yellow)
                    Spacer()
                    Text(context.state.expiresAt, style: .timer)
                        .font(.system(.headline, design: .monospaced).bold())
                        .foregroundColor(.red)
                }
                Text(context.attributes.missionTitle)
                    .font(.headline.bold())
                    .foregroundColor(.white)
                HStack {
                    Text("+\(context.attributes.heartReward) ❤️")
                        .foregroundColor(.pink)
                    Spacer()
                    Text(context.state.distanceText)
                        .foregroundColor(.teal)
                }
                .font(.caption.bold())
            }
            .padding()
            .activityBackgroundTint(.black)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Text("🎯 \(context.attributes.missionTitle)")
                        .font(.caption.bold())
                }
                DynamicIslandExpandedRegion(.trailing) {
                    Text(context.state.expiresAt, style: .timer)
                        .font(.system(.caption, design: .monospaced).bold())
                        .foregroundColor(.red)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("+\(context.attributes.heartReward) ❤️ • \(context.state.distanceText)")
                        .font(.caption)
                        .foregroundColor(.pink)
                }
            } compactLeading: {
                Text("🎯")
            } compactTrailing: {
                Text(context.state.expiresAt, style: .timer)
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(.yellow)
            } minimal: {
                Text("❤️")
            }
        }
    }
}
