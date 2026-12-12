import Foundation
import Combine
import CoreLocation

/// Holds everything for one couple. Runs fully local in demo mode; the `// SYNC:` markers
/// are where a real backend (Supabase Realtime, keyed by `coupleCode`) plugs in later.
@MainActor
final class AppState: ObservableObject {
    @Published var coupleCode: String = "RDV-4821"
    @Published var heartsBalance: Int = 120
    @Published var isSharingMyLocation: Bool = true
    @Published var partner: PartnerProfile
    @Published var missions: [Mission]
    @Published var rewards: [RewardItem]
    @Published var lastBannerMessage: String?

    private var expirationTimer: AnyCancellable?
    private var partnerSimTimer: AnyCancellable?

    // Downtown Denver: matches the default Simulator location set in the README.
    static let demoOrigin = CLLocationCoordinate2D(latitude: 39.7392, longitude: -104.9903)

    init() {
        let now = Date()
        partner = PartnerProfile(
            name: "Sam",
            latitude: 39.7435,
            longitude: -104.9885,
            isSharingLocation: true,
            lastSeen: now
        )

        missions = [
            Mission(
                id: UUID().uuidString,
                title: "Supply Drop: Iced Matcha",
                details: "Grab an iced matcha latte before the timer hits zero.",
                latitude: 39.7405,
                longitude: -104.9890,
                radiusMeters: 120,
                expiresAt: now.addingTimeInterval(45 * 60),
                heartReward: 40,
                directRewardText: "15-min shoulder massage",
                requiresPhotoProof: true,
                status: .active,
                proofImageData: nil,
                createdAt: now
            ),
            Mission(
                id: UUID().uuidString,
                title: "Sunset Rendezvous",
                details: "Meet me at the park overlook. Phones away for 20 minutes.",
                latitude: 39.7470,
                longitude: -104.9780,
                radiusMeters: 150,
                expiresAt: now.addingTimeInterval(180 * 60),
                heartReward: 75,
                directRewardText: "Bedroom Pass",
                requiresPhotoProof: false,
                status: .active,
                proofImageData: nil,
                createdAt: now
            )
        ]

        rewards = [
            RewardItem(id: "r1", title: "Cuddles & Movie Pick", description: "You pick the movie, zero complaints, full couch cuddles.", category: .sweet, heartCost: 25, isCustom: false, redeemedCount: 0),
            RewardItem(id: "r2", title: "Breakfast in Bed", description: "Coffee and your favorite breakfast, delivered.", category: .sweet, heartCost: 35, isCustom: false, redeemedCount: 0),
            RewardItem(id: "r3", title: "20-Min Back Massage", description: "Uninterrupted, with oil or lotion.", category: .pamper, heartCost: 60, isCustom: false, redeemedCount: 0),
            RewardItem(id: "r4", title: "Chore Pass", description: "Skip one household chore, no questions asked.", category: .pamper, heartCost: 50, isCustom: false, redeemedCount: 0),
            RewardItem(id: "r5", title: "Bedroom Pass", description: "Redeem for undivided intimacy tonight.", category: .intimacy, heartCost: 100, isCustom: false, redeemedCount: 0),
            RewardItem(id: "r6", title: "Spicy Date Night", description: "Dress up, drinks, and a private night in.", category: .intimacy, heartCost: 120, isCustom: false, redeemedCount: 0)
        ]

        startExpirationCheck()
        startPartnerSimulation()
    }

    var activeMission: Mission? {
        missions.first { $0.status == .active }
    }

    // MARK: Missions

    func createMission(
        title: String,
        details: String,
        coordinate: CLLocationCoordinate2D,
        durationMinutes: Int?,
        heartReward: Int,
        directRewardText: String?,
        requiresPhotoProof: Bool
    ) {
        let mission = Mission(
            id: UUID().uuidString,
            title: title,
            details: details,
            latitude: coordinate.latitude,
            longitude: coordinate.longitude,
            radiusMeters: 120,
            expiresAt: durationMinutes.map { Date().addingTimeInterval(TimeInterval($0 * 60)) },
            heartReward: heartReward,
            directRewardText: directRewardText?.isEmpty == true ? nil : directRewardText,
            requiresPhotoProof: requiresPhotoProof,
            status: .active,
            proofImageData: nil,
            createdAt: Date()
        )
        missions.insert(mission, at: 0)
        lastBannerMessage = "MISSION SENT: \(mission.title)"
        // SYNC: insert mission row for coupleCode
    }

    func submitMissionProof(missionID: String, imageData: Data?) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .active else { return }
        missions[idx].proofImageData = imageData
        missions[idx].status = .pendingApproval
        lastBannerMessage = "PROOF SENT. Waiting for approval."
        // SYNC: update mission + push notification to partner
    }

    /// Geofence hit. Photo missions still need a photo; arrival-only missions complete the step.
    func handleArrival(missionID: String) {
        guard let mission = missions.first(where: { $0.id == missionID }),
              mission.status == .active else { return }
        if mission.requiresPhotoProof {
            lastBannerMessage = "YOU'RE HERE. Snap your proof photo."
        } else {
            submitMissionProof(missionID: missionID, imageData: nil)
        }
    }

    func approveMission(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .pendingApproval else { return }
        missions[idx].status = .completed
        heartsBalance += missions[idx].heartReward
        lastBannerMessage = "MISSION COMPLETE! +\(missions[idx].heartReward) ❤️"
        // SYNC: update mission + heartsBalance
    }

    func deleteMission(missionID: String) {
        missions.removeAll { $0.id == missionID }
        // SYNC: delete mission row
    }

    // MARK: Rewards

    @discardableResult
    func redeemReward(_ reward: RewardItem) -> Bool {
        guard heartsBalance >= reward.heartCost,
              let idx = rewards.firstIndex(where: { $0.id == reward.id }) else { return false }
        heartsBalance -= reward.heartCost
        rewards[idx].redeemedCount += 1
        lastBannerMessage = "REDEEMED: \(reward.title)"
        // SYNC: redemption row + notify partner
        return true
    }

    func addCustomReward(title: String, description: String, category: RewardCategory, heartCost: Int) {
        rewards.append(RewardItem(
            id: UUID().uuidString,
            title: title,
            description: description,
            category: category,
            heartCost: heartCost,
            isCustom: true,
            redeemedCount: 0
        ))
        // SYNC: insert reward row
    }

    // MARK: Timers

    private func startExpirationCheck() {
        expirationTimer = Timer.publish(every: 5, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] now in
                guard let self else { return }
                for idx in self.missions.indices
                where self.missions[idx].status == .active && (self.missions[idx].expiresAt.map { $0 <= now } ?? false) {
                    self.missions[idx].status = .expired
                }
            }
    }

    /// Demo mode: the partner blip drifts toward the current objective so the radar feels alive.
    private func startPartnerSimulation() {
        partnerSimTimer = Timer.publish(every: 2, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, self.partner.isSharingLocation else { return }
                let target = self.activeMission?.coordinate ?? Self.demoOrigin
                let dLat = target.latitude - self.partner.latitude
                let dLon = target.longitude - self.partner.longitude
                // ~4% of the remaining distance per tick, plus a little jitter so it looks like walking.
                self.partner.latitude += dLat * 0.04 + Double.random(in: -0.00005...0.00005)
                self.partner.longitude += dLon * 0.04 + Double.random(in: -0.00005...0.00005)
                self.partner.lastSeen = Date()
            }
    }
}
