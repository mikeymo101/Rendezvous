import ActivityKit
import Foundation

/// Keeps exactly one Live Activity showing the current timed objective.
@MainActor
enum LiveActivityController {
    static func sync(activeMission: Mission?) {
        guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
        let running = Activity<MissionAttributes>.activities

        guard let mission = activeMission,
              let expiresAt = mission.expiresAt,
              expiresAt > Date() else {
            endAll(running)
            return
        }

        // Already showing this mission: nothing to do.
        if running.count == 1, running[0].attributes.missionID == mission.id { return }

        endAll(running)
        let attributes = MissionAttributes(
            missionID: mission.id,
            missionTitle: mission.title,
            heartReward: mission.heartReward
        )
        let state = MissionAttributes.ContentState(
            expiresAt: expiresAt,
            subtitle: mission.directRewardText ?? ""
        )
        do {
            _ = try Activity.request(
                attributes: attributes,
                content: ActivityContent(state: state, staleDate: expiresAt)
            )
        } catch {
            print("Live Activity request failed: \(error)")
        }
    }

    private static func endAll(_ activities: [Activity<MissionAttributes>]) {
        for activity in activities {
            Task { await activity.end(nil, dismissalPolicy: .immediate) }
        }
    }
}
