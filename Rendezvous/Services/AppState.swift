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
    @Published var celebration: Celebration?

    private var expirationTimer: AnyCancellable?
    private var partnerSimTimer: AnyCancellable?
    /// Location updates fire repeatedly while inside a radius; only react once per mission leg.
    private var handledArrivals: Set<String> = []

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
                details: "Grab an iced matcha latte, then bring it to me before the timer hits zero.",
                latitude: 39.7405,
                longitude: -104.9890,
                radiusMeters: 120,
                expiresAt: now.addingTimeInterval(45 * 60),
                heartReward: 40,
                directRewardText: "15-min shoulder massage",
                requiresPhotoProof: true,
                status: .active,
                proofImageData: nil,
                createdAt: now,
                meetLatitude: 39.7445,
                meetLongitude: -104.9850,
                pickupAddress: "Matcha bar, 16th St Mall, Denver",
                meetAddress: "Home, Uptown, Denver",
                durationMinutes: 45,
                startedAt: now
            ),
            Mission(
                id: UUID().uuidString,
                title: "Sunset Rendezvous",
                details: "Grab sunflowers from the market. Phones away for 20 minutes once you're there.",
                latitude: 39.7470,
                longitude: -104.9780,
                radiusMeters: 150,
                expiresAt: nil,
                heartReward: 75,
                directRewardText: "Bedroom Pass",
                requiresPhotoProof: false,
                status: .waiting,
                proofImageData: nil,
                createdAt: now,
                pickupAddress: "Union Station Farmers Market, Denver",
                durationMinutes: 180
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

        #if DEBUG
        // `-demoSend YES` sends a test mission at launch to exercise the partner-start notification.
        if UserDefaults.standard.bool(forKey: "demoSend") {
            createMission(
                title: "Taco Run",
                details: "Two al pastor, extra lime.",
                pickup: CLLocationCoordinate2D(latitude: 39.7380, longitude: -104.9850),
                pickupAddress: "Taqueria, Colfax Ave, Denver",
                meet: nil,
                durationMinutes: 30,
                heartReward: 30,
                directRewardText: nil,
                requiresPhotoProof: false
            )
        }
        #endif
    }

    var activeMission: Mission? {
        missions.first { $0.status == .active }
    }

    /// What the radar card shows: the running mission, else the next one waiting to be started.
    var focusMission: Mission? {
        activeMission ?? missions.first { $0.status == .waiting }
    }

    // MARK: Missions

    func createMission(
        title: String,
        details: String,
        pickup: CLLocationCoordinate2D,
        pickupAddress: String? = nil,
        meet: CLLocationCoordinate2D?,
        meetAddress: String? = nil,
        durationMinutes: Int?,
        heartReward: Int,
        directRewardText: String?,
        requiresPhotoProof: Bool
    ) {
        let mission = Mission(
            id: UUID().uuidString,
            title: title,
            details: details,
            latitude: pickup.latitude,
            longitude: pickup.longitude,
            radiusMeters: 120,
            expiresAt: nil,
            heartReward: heartReward,
            directRewardText: directRewardText?.isEmpty == true ? nil : directRewardText,
            requiresPhotoProof: requiresPhotoProof,
            status: .waiting,
            proofImageData: nil,
            createdAt: Date(),
            meetLatitude: meet?.latitude,
            meetLongitude: meet?.longitude,
            pickupAddress: pickupAddress,
            meetAddress: meetAddress,
            durationMinutes: durationMinutes,
            sentByMe: true
        )
        missions.insert(mission, at: 0)
        lastBannerMessage = "Mission sent to \(partner.name)."
        // SYNC: insert mission row for coupleCode + push "new mission" to partner

        // Demo mode: the partner accepts a few seconds later so the "they're on it" alert can be seen.
        Task { [weak self, id = mission.id] in
            try? await Task.sleep(for: .seconds(6))
            self?.startMission(missionID: id)
        }
    }

    /// Receiver taps Start: the clock begins now and the sender is told they're on it.
    func startMission(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .waiting else { return }
        let now = Date()
        missions[idx].status = .active
        missions[idx].startedAt = now
        missions[idx].expiresAt = missions[idx].durationMinutes.map { now.addingTimeInterval(TimeInterval($0 * 60)) }

        let mission = missions[idx]
        if mission.sentByMe {
            // I'm the sender: this is the alert I'd get when my partner starts.
            Notifier.shared.post(
                title: "🎯 \(partner.name) is on it",
                body: "Started \(mission.title). \(mission.durationMinutes.map { "\($0) min on the clock." } ?? "")"
            )
            lastBannerMessage = "\(partner.name) started \(mission.title)."
        } else {
            celebration = Celebration(title: "MISSION STARTED", subtitle: "Go to the pickup")
            // SYNC: update mission + push "🎯 <me> is on it" to partner
        }
    }

    /// Called by the geofence or the "Picked Up" / "Mark Arrived" buttons.
    func reachCurrentTarget(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .active else { return }

        if missions[idx].isOnPickupLeg {
            missions[idx].pickedUp = true
            lastBannerMessage = "Got it. Now head to the meet spot."
            // SYNC: update mission
            return
        }

        if missions[idx].requiresPhotoProof {
            lastBannerMessage = "You're here. Snap your proof photo."
        } else {
            submitMissionProof(missionID: missionID, imageData: nil)
        }
    }

    func handleArrival(missionID: String) {
        guard let mission = missions.first(where: { $0.id == missionID }) else { return }
        let key = "\(missionID)-\(mission.pickedUp)"
        guard !handledArrivals.contains(key) else { return }
        handledArrivals.insert(key)
        reachCurrentTarget(missionID: missionID)
    }

    func submitMissionProof(missionID: String, imageData: Data?) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .active else { return }
        missions[idx].proofImageData = imageData
        missions[idx].status = .pendingApproval
        lastBannerMessage = "Proof sent. Waiting for approval."
        // SYNC: update mission + push notification to partner
    }

    func approveMission(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .pendingApproval else { return }
        missions[idx].status = .completed
        heartsBalance += missions[idx].heartReward
        celebration = Celebration(title: "MISSION COMPLETE", subtitle: "+\(missions[idx].heartReward) ❤️")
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
        celebration = Celebration(title: "REWARD UNLOCKED", subtitle: reward.title)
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
                    self.celebration = Celebration(title: "MISSION FAILED", subtitle: "Time's up")
                }
            }
    }

    /// Demo mode: the partner blip drifts toward the current objective so the radar feels alive.
    private func startPartnerSimulation() {
        partnerSimTimer = Timer.publish(every: 2, on: .main, in: .common)
            .autoconnect()
            .sink { [weak self] _ in
                guard let self, self.partner.isSharingLocation else { return }
                let target = self.activeMission?.currentTarget ?? Self.demoOrigin
                let dLat = target.latitude - self.partner.latitude
                let dLon = target.longitude - self.partner.longitude
                // ~4% of the remaining distance per tick, plus a little jitter so it looks like walking.
                self.partner.latitude += dLat * 0.04 + Double.random(in: -0.00005...0.00005)
                self.partner.longitude += dLon * 0.04 + Double.random(in: -0.00005...0.00005)
                self.partner.lastSeen = Date()
            }
    }
}
