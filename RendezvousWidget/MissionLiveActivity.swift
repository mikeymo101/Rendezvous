import ActivityKit
import WidgetKit
import SwiftUI

private let amber = Color(red: 1.0, green: 0.82, blue: 0.2)
private let pink = Color(red: 1.0, green: 0.27, blue: 0.55)
private let red = Color(red: 1.0, green: 0.3, blue: 0.3)

@main
struct RendezvousWidgetBundle: WidgetBundle {
    var body: some Widget {
        MissionLiveActivityWidget()
    }
}

struct MissionLiveActivityWidget: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: MissionAttributes.self) { context in
            // Lock Screen / banner
            VStack(alignment: .leading, spacing: 6) {
                HStack {
                    Text("CURRENT OBJECTIVE")
                        .font(.caption2.bold())
                        .foregroundColor(amber)
                    Spacer()
                    countdown(context.state.expiresAt)
                        .font(.system(.headline, design: .monospaced).bold())
                        .foregroundColor(red)
                }
                Text(context.attributes.missionTitle)
                    .font(.headline.bold())
                    .foregroundColor(.white)
                HStack {
                    Text("+\(context.attributes.heartReward) ❤️")
                        .foregroundColor(pink)
                    if !context.state.subtitle.isEmpty {
                        Text("• \(context.state.subtitle)")
                            .foregroundColor(.white.opacity(0.8))
                    }
                }
                .font(.caption.bold())
            }
            .padding()
            .activityBackgroundTint(.black)
            .activitySystemActionForegroundColor(amber)
        } dynamicIsland: { context in
            DynamicIsland {
                DynamicIslandExpandedRegion(.leading) {
                    Label(context.attributes.missionTitle, systemImage: "mappin.circle.fill")
                        .font(.caption.bold())
                        .foregroundColor(amber)
                        .lineLimit(1)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    countdown(context.state.expiresAt)
                        .font(.system(.caption, design: .monospaced).bold())
                        .foregroundColor(red)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    Text("+\(context.attributes.heartReward) ❤️  \(context.state.subtitle)")
                        .font(.caption)
                        .foregroundColor(pink)
                }
            } compactLeading: {
                Image(systemName: "mappin.circle.fill").foregroundColor(amber)
            } compactTrailing: {
                countdown(context.state.expiresAt)
                    .font(.caption2.monospacedDigit())
                    .foregroundColor(amber)
                    .frame(maxWidth: 44)
            } minimal: {
                Image(systemName: "heart.fill").foregroundColor(pink)
            }
        }
    }

    private func countdown(_ expiresAt: Date) -> some View {
        Text(timerInterval: Date()...max(Date(), expiresAt), countsDown: true)
            .multilineTextAlignment(.trailing)
    }
}
