import Foundation
import Supabase

/// Talks to Supabase: anonymous sign-in, couple pairing, mission rows, hearts, and the live change feed.
/// Every phone install is its own anonymous user, so two Simulators are two different people.
@MainActor
final class SyncService {
    let client: SupabaseClient
    private var channel: RealtimeChannelV2?
    private var listenTasks: [Task<Void, Never>] = []

    /// nil when the build has no backend configured (falls back to demo mode).
    static func fromInfoPlist() -> SyncService? {
        guard let urlString = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_URL") as? String,
              let key = Bundle.main.object(forInfoDictionaryKey: "SUPABASE_ANON_KEY") as? String,
              let url = URL(string: urlString), !key.isEmpty, url.host != nil else { return nil }
        return SyncService(url: url, key: key)
    }

    init(url: URL, key: String) {
        client = SupabaseClient(
            supabaseURL: url,
            supabaseKey: key,
            options: SupabaseClientOptions(auth: .init(storage: Self.sessionStorage, emitLocalSessionAsInitialSession: true))
        )
    }

    /// Keychain on a real phone. Unsigned Simulator builds can't write the Keychain, so the session would vanish
    /// and every call would go out as an anonymous visitor; keep it in app storage there instead.
    private static var sessionStorage: any AuthLocalStorage {
        #if targetEnvironment(simulator)
        return DefaultsSessionStorage()
        #else
        return KeychainLocalStorage()
        #endif
    }

    /// Reuses the stored session, or makes a new anonymous user on first launch.
    func signIn() async throws -> UUID {
        if let session = try? await client.auth.session, !session.isExpired {
            return session.user.id
        }
        if let refreshed = try? await client.auth.refreshSession() {
            return refreshed.user.id
        }
        return try await client.auth.signInAnonymously().user.id
    }

    // MARK: Pairing

    func myMembership(userID: UUID) async throws -> MemberRecord? {
        let rows: [MemberRecord] = try await client.from("members")
            .select()
            .eq("user_id", value: userID)
            .execute()
            .value
        return rows.first
    }

    func createCouple(name: String) async throws -> String {
        try await client.rpc("create_couple", params: ["p_name": name]).execute().value
    }

    func joinCouple(code: String, name: String) async throws -> String {
        try await client.rpc("join_couple", params: ["p_code": code, "p_name": name]).execute().value
    }

    // MARK: Reads

    func members() async throws -> [MemberRecord] {
        try await client.from("members").select().execute().value
    }

    func missions() async throws -> [MissionRecord] {
        try await client.from("missions").select().order("created_at", ascending: false).execute().value
    }

    // MARK: Writes

    func insert(_ row: MissionRecord) async throws {
        try await client.from("missions").insert(row).execute()
    }

    func update(missionID: String, _ patch: MissionPatch) async throws {
        try await client.from("missions").update(patch).eq("id", value: missionID).execute()
    }

    func delete(missionID: String) async throws {
        try await client.from("missions").delete().eq("id", value: missionID).execute()
    }

    func approve(missionID: String) async throws {
        _ = try await client.rpc("approve_mission", params: ["p_mission_id": missionID]).execute()
    }

    func redeem(cost: Int) async throws -> Int {
        try await client.rpc("redeem_hearts", params: ["p_cost": cost]).execute().value
    }

    // MARK: Live feed

    /// Calls `onChange` whenever a mission or member row in this couple changes. The caller refetches;
    /// with two people and a handful of rows that's simpler and safer than patching from payloads.
    func listen(coupleCode: String, onChange: @escaping @MainActor () -> Void) async {
        await stopListening()
        let channel = client.channel("couple-\(coupleCode)")
        let missionChanges = channel.postgresChange(
            AnyAction.self, schema: "public", table: "missions", filter: .eq("couple_code", value: coupleCode)
        )
        let memberChanges = channel.postgresChange(
            AnyAction.self, schema: "public", table: "members", filter: .eq("couple_code", value: coupleCode)
        )
        // Deletes can't be filtered server-side, so listen for them unfiltered; RLS still limits what arrives.
        let missionDeletes = channel.postgresChange(DeleteAction.self, schema: "public", table: "missions")

        listenTasks = [
            Task { for await _ in missionChanges { onChange() } },
            Task { for await _ in memberChanges { onChange() } },
            Task { for await _ in missionDeletes { onChange() } }
        ]
        do {
            try await channel.subscribeWithError()
            self.channel = channel
        } catch {
            print("[Sync] realtime subscribe failed: \(error)")
        }
    }

    func stopListening() async {
        listenTasks.forEach { $0.cancel() }
        listenTasks = []
        if let channel {
            await client.removeChannel(channel)
            self.channel = nil
        }
    }
}

private struct DefaultsSessionStorage: AuthLocalStorage {
    func store(key: String, value: Data) throws { UserDefaults.standard.set(value, forKey: "sb." + key) }
    func retrieve(key: String) throws -> Data? { UserDefaults.standard.data(forKey: "sb." + key) }
    func remove(key: String) throws { UserDefaults.standard.removeObject(forKey: "sb." + key) }
}

// MARK: Row types (snake_case to match Postgres)

struct MemberRecord: Codable, Equatable {
    let userID: UUID
    let coupleCode: String
    var name: String
    var hearts: Int

    enum CodingKeys: String, CodingKey {
        case userID = "user_id", coupleCode = "couple_code", name, hearts
    }
}

struct MissionRecord: Codable {
    var id: UUID
    var coupleCode: String
    var senderID: UUID
    var title: String
    var details: String
    var latitude: Double
    var longitude: Double
    var radiusMeters: Double
    var meetLatitude: Double?
    var meetLongitude: Double?
    var pickupAddress: String?
    var meetAddress: String?
    var durationMinutes: Int?
    var heartReward: Int
    var directRewardText: String?
    var requiresPhotoProof: Bool
    var status: String
    var pickedUp: Bool
    var startedAt: Date?
    var expiresAt: Date?
    var createdAt: Date?

    enum CodingKeys: String, CodingKey {
        case id, title, details, latitude, longitude, status
        case coupleCode = "couple_code", senderID = "sender_id", radiusMeters = "radius_meters"
        case meetLatitude = "meet_latitude", meetLongitude = "meet_longitude"
        case pickupAddress = "pickup_address", meetAddress = "meet_address"
        case durationMinutes = "duration_minutes", heartReward = "heart_reward"
        case directRewardText = "direct_reward_text", requiresPhotoProof = "requires_photo_proof"
        case pickedUp = "picked_up", startedAt = "started_at", expiresAt = "expires_at", createdAt = "created_at"
    }

    init(mission: Mission, coupleCode: String, senderID: UUID) {
        id = UUID(uuidString: mission.id) ?? UUID()
        self.coupleCode = coupleCode
        self.senderID = senderID
        title = mission.title
        details = mission.details
        latitude = mission.latitude
        longitude = mission.longitude
        radiusMeters = mission.radiusMeters
        meetLatitude = mission.meetLatitude
        meetLongitude = mission.meetLongitude
        pickupAddress = mission.pickupAddress
        meetAddress = mission.meetAddress
        durationMinutes = mission.durationMinutes
        heartReward = mission.heartReward
        directRewardText = mission.directRewardText
        requiresPhotoProof = mission.requiresPhotoProof
        status = mission.status.rawValue
        pickedUp = mission.pickedUp
        startedAt = mission.startedAt
        expiresAt = mission.expiresAt
        createdAt = nil // server default
    }

    func toMission(myID: UUID) -> Mission {
        Mission(
            id: id.uuidString,
            title: title,
            details: details,
            latitude: latitude,
            longitude: longitude,
            radiusMeters: radiusMeters,
            expiresAt: expiresAt,
            heartReward: heartReward,
            directRewardText: directRewardText,
            requiresPhotoProof: requiresPhotoProof,
            status: MissionStatus(rawValue: status) ?? .waiting,
            proofImageData: nil,
            createdAt: createdAt ?? Date(),
            meetLatitude: meetLatitude,
            meetLongitude: meetLongitude,
            pickedUp: pickedUp,
            pickupAddress: pickupAddress,
            meetAddress: meetAddress,
            durationMinutes: durationMinutes,
            startedAt: startedAt,
            sentByMe: senderID == myID
        )
    }
}

/// Only the fields that change after a mission is sent. nil fields are left out of the update.
struct MissionPatch: Encodable {
    var status: String?
    var pickedUp: Bool?
    var startedAt: Date?
    var expiresAt: Date?

    enum CodingKeys: String, CodingKey {
        case status, pickedUp = "picked_up", startedAt = "started_at", expiresAt = "expires_at"
    }
}
