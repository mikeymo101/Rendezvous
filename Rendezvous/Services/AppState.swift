import Foundation
import Combine
import CoreLocation

/// Holds everything for one couple. Two modes:
/// - live: synced through Supabase with a real partner (default when a backend is configured)
/// - demo: fully local with a simulated partner "Sam" (launch arg `-demo YES`, or "Try demo" on the pairing screen)
@MainActor
final class AppState: ObservableObject {
    enum Mode { case demo, live }
    enum Pairing: Equatable {
        case connecting
        case needsCouple
        case waitingForPartner
        case paired
        case failed(String)
    }

    @Published private(set) var mode: Mode
    @Published private(set) var pairing: Pairing = .connecting
    @Published var coupleCode: String = ""
    @Published var myName: String = ""
    @Published var heartsBalance: Int = 120
    @Published var isSharingMyLocation: Bool = true
    @Published var partner: PartnerProfile
    @Published var missions: [Mission] = []
    @Published var rewards: [RewardItem]
    @Published var lastBannerMessage: String?
    @Published var celebration: Celebration?

    private let sync: SyncService?
    private var myID: UUID?
    private var hasLoadedOnce = false
    private var expirationTimer: AnyCancellable?
    private var partnerSimTimer: AnyCancellable?
    /// Location updates fire repeatedly while inside a radius; only react once per mission leg.
    private var handledArrivals: Set<String> = []

    // Downtown Denver: matches the default Simulator location set in the README.
    static let demoOrigin = CLLocationCoordinate2D(latitude: 39.7392, longitude: -104.9903)

    init() {
        let sync = UserDefaults.standard.bool(forKey: "demo") ? nil : SyncService.fromInfoPlist()
        self.sync = sync
        mode = sync == nil ? .demo : .live
        partner = PartnerProfile(name: "Sam", latitude: 39.7435, longitude: -104.9885, isSharingLocation: true, lastSeen: Date())
        rewards = Self.starterRewards

        startExpirationCheck()
        startPartnerSimulation()

        if mode == .demo {
            loadDemo()
        } else {
            Task { await connect() }
        }
    }

    var isLive: Bool { mode == .live }

    var activeMission: Mission? {
        missions.first { $0.status == .active }
    }

    /// What the radar card shows: the running mission, else the next one waiting to be started.
    var focusMission: Mission? {
        activeMission ?? missions.first { $0.status == .waiting }
    }

    // MARK: Pairing (live mode)

    private func connect() async {
        guard let sync else { return }
        pairing = .connecting
        do {
            let id = try await sync.signIn()
            myID = id
            if let me = try await sync.myMembership(userID: id) {
                myName = me.name
                coupleCode = me.coupleCode
                await startSyncing()
            } else {
                pairing = .needsCouple
                #if DEBUG
                await debugAutoPair()
                #endif
            }
        } catch {
            pairing = .failed("Can't reach the server. \(error.localizedDescription)")
        }
    }

    func retryConnect() {
        Task { await connect() }
    }

    func createCouple(name: String) async {
        guard let sync else { return }
        do {
            coupleCode = try await sync.createCouple(name: name)
            myName = name
            await startSyncing()
        } catch {
            lastBannerMessage = Self.message(for: error)
        }
    }

    func joinCouple(code: String, name: String) async {
        guard let sync else { return }
        do {
            coupleCode = try await sync.joinCouple(code: code, name: name)
            myName = name
            await startSyncing()
            if case .paired = pairing {
                Notifier.shared.post(title: "💞 Paired with \(partner.name)", body: "Send your first mission.")
            }
        } catch {
            lastBannerMessage = Self.message(for: error)
        }
    }

    /// Switch this install to the local demo (no backend, simulated partner).
    func useDemoMode() {
        Task { await sync?.stopListening() }
        mode = .demo
        loadDemo()
    }

    private func startSyncing() async {
        // Listen first, then load: anything the partner does in between still triggers a refresh.
        await sync?.listen(coupleCode: coupleCode) { [weak self] in
            Task { await self?.refresh() }
        }
        await refresh()
    }

    /// Pull the couple's current state, then announce anything the partner changed since last time.
    func refresh() async {
        guard let sync, let myID else { return }
        do {
            async let memberRows = sync.members()
            async let missionRows = sync.missions()
            let (members, rows) = try await (memberRows, missionRows)

            if let me = members.first(where: { $0.userID == myID }) {
                heartsBalance = me.hearts
                myName = me.name
            }
            let partnerRow = members.first { $0.userID != myID }
            if let partnerRow {
                partner.name = partnerRow.name
            }
            let wasWaiting = pairing == .waitingForPartner
            pairing = partnerRow == nil ? .waitingForPartner : .paired
            if wasWaiting, pairing == .paired {
                Notifier.shared.post(title: "💞 \(partner.name) joined", body: "You're paired. Send a mission.")
            }

            let previous = Dictionary(uniqueKeysWithValues: missions.map { ($0.id, $0) })
            var updated = rows.map { $0.toMission(myID: myID) }
            for idx in updated.indices {
                // Proof photos stay on the phone that took them (not synced in v1).
                updated[idx].proofImageData = previous[updated[idx].id]?.proofImageData
            }
            if hasLoadedOnce {
                announceChanges(from: previous, to: updated)
            }
            missions = updated
            hasLoadedOnce = true
            #if DEBUG
            debugAutoplay()
            #endif
        } catch {
            print("[Sync] refresh failed: \(error)")
        }
    }

    /// Local optimistic updates mean my own edits match `previous`, so only partner actions trigger these.
    private func announceChanges(from previous: [String: Mission], to updated: [Mission]) {
        let name = partner.name
        for mission in updated {
            guard let old = previous[mission.id] else {
                if !mission.sentByMe {
                    Notifier.shared.post(title: "📬 New mission from \(name)", body: mission.title)
                    lastBannerMessage = "New mission from \(name): \(mission.title)"
                }
                continue
            }
            guard old.status != mission.status || old.pickedUp != mission.pickedUp else { continue }

            if mission.sentByMe {
                switch (old.status, mission.status) {
                case (.waiting, .active):
                    Notifier.shared.post(
                        title: "🎯 \(name) is on it",
                        body: "Started \(mission.title). \(mission.durationMinutes.map { "\($0) min on the clock." } ?? "")"
                    )
                    lastBannerMessage = "\(name) started \(mission.title)."
                case (.active, .active) where mission.pickedUp && !old.pickedUp:
                    Notifier.shared.post(title: "🛍️ \(name) picked it up", body: "Heading to the meet spot.")
                    lastBannerMessage = "\(name) picked it up."
                case (_, .pendingApproval):
                    Notifier.shared.post(title: "📸 \(name) finished \(mission.title)", body: "Approve to pay \(mission.heartReward) ❤️.")
                    lastBannerMessage = "\(name) finished. Approve it in Missions."
                case (_, .expired):
                    lastBannerMessage = "\(name) ran out of time on \(mission.title)."
                default:
                    break
                }
            } else if mission.status == .completed && old.status != .completed {
                Notifier.shared.post(title: "❤️ +\(mission.heartReward) from \(name)", body: "\(mission.title) approved.")
                celebration = Celebration(title: "MISSION COMPLETE", subtitle: "+\(mission.heartReward) ❤️")
            }
        }
    }

    /// Runs a backend write; on failure, show why and resync so the screen matches the server again.
    private func push(_ work: @escaping @MainActor (SyncService) async throws -> Void) {
        guard let sync else { return }
        Task {
            do {
                try await work(sync)
            } catch {
                lastBannerMessage = Self.message(for: error)
                await refresh()
            }
        }
    }

    private static func message(for error: Error) -> String {
        // Postgres `raise exception` text comes through as the error message.
        let text = (error as? LocalizedError)?.errorDescription ?? error.localizedDescription
        return text.isEmpty ? "Something went wrong." : text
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

        if isLive {
            guard let myID else { return }
            let row = MissionRecord(mission: mission, coupleCode: coupleCode, senderID: myID)
            push { try await $0.insert(row) }
        } else {
            // Demo: the simulated partner accepts a few seconds later so the "they're on it" alert can be seen.
            Task { [weak self, id = mission.id] in
                try? await Task.sleep(for: .seconds(6))
                self?.demoPartnerStarts(missionID: id)
            }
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
        celebration = Celebration(title: "MISSION STARTED", subtitle: "Go to the pickup")

        let m = missions[idx]
        push { try await $0.update(missionID: missionID, MissionPatch(status: m.status.rawValue, startedAt: m.startedAt, expiresAt: m.expiresAt)) }
    }

    /// Demo only: what the sender sees when the simulated partner taps Start.
    private func demoPartnerStarts(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .waiting else { return }
        let now = Date()
        missions[idx].status = .active
        missions[idx].startedAt = now
        missions[idx].expiresAt = missions[idx].durationMinutes.map { now.addingTimeInterval(TimeInterval($0 * 60)) }
        let mission = missions[idx]
        Notifier.shared.post(
            title: "🎯 \(partner.name) is on it",
            body: "Started \(mission.title). \(mission.durationMinutes.map { "\($0) min on the clock." } ?? "")"
        )
        lastBannerMessage = "\(partner.name) started \(mission.title)."
    }

    /// Called by the geofence or the "Picked Up" / "Mark Arrived" buttons.
    func reachCurrentTarget(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .active else { return }
        // Only the person running the mission checks in; the sender's own geofence shouldn't trip it.
        if isLive && missions[idx].sentByMe { return }

        if missions[idx].isOnPickupLeg {
            missions[idx].pickedUp = true
            lastBannerMessage = "Got it. Now head to the meet spot."
            push { try await $0.update(missionID: missionID, MissionPatch(pickedUp: true)) }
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
        lastBannerMessage = isLive ? "Proof sent. Waiting for \(partner.name) to approve." : "Proof sent. Waiting for approval."
        push { try await $0.update(missionID: missionID, MissionPatch(status: MissionStatus.pendingApproval.rawValue)) }
    }

    func approveMission(missionID: String) {
        guard let idx = missions.firstIndex(where: { $0.id == missionID }),
              missions[idx].status == .pendingApproval else { return }
        missions[idx].status = .completed
        let reward = missions[idx].heartReward
        if isLive {
            // Hearts go to the partner who ran it; the server pays them.
            celebration = Celebration(title: "MISSION COMPLETE", subtitle: "\(partner.name) +\(reward) ❤️")
            push { try await $0.approve(missionID: missionID) }
        } else {
            heartsBalance += reward
            celebration = Celebration(title: "MISSION COMPLETE", subtitle: "+\(reward) ❤️")
        }
    }

    func deleteMission(missionID: String) {
        missions.removeAll { $0.id == missionID }
        push { try await $0.delete(missionID: missionID) }
    }

    // MARK: Rewards

    @discardableResult
    func redeemReward(_ reward: RewardItem) -> Bool {
        guard heartsBalance >= reward.heartCost,
              let idx = rewards.firstIndex(where: { $0.id == reward.id }) else { return false }
        heartsBalance -= reward.heartCost
        rewards[idx].redeemedCount += 1
        celebration = Celebration(title: "REWARD UNLOCKED", subtitle: reward.title)
        push { [weak self] sync in
            let balance = try await sync.redeem(cost: reward.heartCost)
            self?.heartsBalance = balance
        }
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
        // Rewards catalog is per-phone in v1.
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
                    let id = self.missions[idx].id
                    if !self.missions[idx].sentByMe || !self.isLive {
                        self.celebration = Celebration(title: "MISSION FAILED", subtitle: "Time's up")
                    }
                    self.push { try await $0.update(missionID: id, MissionPatch(status: MissionStatus.expired.rawValue)) }
                }
            }
    }

    /// Partner location isn't shared yet (v2), so the partner blip drifts toward the current objective.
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

    // MARK: Debug automation
    #if DEBUG
    // Lets two Simulators run the whole loop without tapping:
    //   phone A: -pairName Mike -pairCode NEW -autoSend YES
    //   phone B: -pairName Sam  -pairCode RDV-1234 -autoStart YES
    // Add -autoFinish YES on B and -autoApprove YES on A to run through to hearts paid.
    private var debugSent = false

    private func debugAutoPair() async {
        let defaults = UserDefaults.standard
        guard let name = defaults.string(forKey: "pairName"), let code = defaults.string(forKey: "pairCode") else { return }
        if code == "NEW" {
            await createCouple(name: name)
        } else {
            await joinCouple(code: code, name: name)
        }
    }

    private func debugAutoplay() {
        let defaults = UserDefaults.standard
        if defaults.bool(forKey: "autoSend"), pairing == .paired, !debugSent {
            debugSent = true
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
        if defaults.bool(forKey: "autoStart") {
            for mission in missions where !mission.sentByMe && mission.status == .waiting {
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(4))
                    self?.startMission(missionID: mission.id)
                }
            }
        }
        // Receiver checks in a few seconds after starting; sender approves a few seconds after that.
        if defaults.bool(forKey: "autoFinish") {
            for mission in missions where !mission.sentByMe && mission.status == .active {
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(4))
                    self?.reachCurrentTarget(missionID: mission.id)
                }
            }
        }
        if defaults.bool(forKey: "autoApprove") {
            for mission in missions where mission.sentByMe && mission.status == .pendingApproval {
                Task { [weak self] in
                    try? await Task.sleep(for: .seconds(4))
                    self?.approveMission(missionID: mission.id)
                }
            }
        }
    }
    #endif

    // MARK: Demo data

    private func loadDemo() {
        let now = Date()
        coupleCode = "RDV-4821"
        myName = "You"
        partner.name = "Sam"
        heartsBalance = 120
        pairing = .paired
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

    private static let starterRewards: [RewardItem] = [
        RewardItem(id: "r1", title: "Cuddles & Movie Pick", description: "You pick the movie, zero complaints, full couch cuddles.", category: .sweet, heartCost: 25, isCustom: false, redeemedCount: 0),
        RewardItem(id: "r2", title: "Breakfast in Bed", description: "Coffee and your favorite breakfast, delivered.", category: .sweet, heartCost: 35, isCustom: false, redeemedCount: 0),
        RewardItem(id: "r3", title: "20-Min Back Massage", description: "Uninterrupted, with oil or lotion.", category: .pamper, heartCost: 60, isCustom: false, redeemedCount: 0),
        RewardItem(id: "r4", title: "Chore Pass", description: "Skip one household chore, no questions asked.", category: .pamper, heartCost: 50, isCustom: false, redeemedCount: 0),
        RewardItem(id: "r5", title: "Bedroom Pass", description: "Redeem for undivided intimacy tonight.", category: .intimacy, heartCost: 100, isCustom: false, redeemedCount: 0),
        RewardItem(id: "r6", title: "Spicy Date Night", description: "Dress up, drinks, and a private night in.", category: .intimacy, heartCost: 120, isCustom: false, redeemedCount: 0)
    ]
}
