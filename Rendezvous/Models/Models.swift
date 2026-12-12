import Foundation
import CoreLocation

enum MissionStatus: String, Codable, CaseIterable {
    case waiting
    case active
    case pendingApproval
    case completed
    case expired

    var label: String {
        switch self {
        case .waiting: return "NOT STARTED"
        case .active: return "ACTIVE"
        case .pendingApproval: return "AWAITING APPROVAL"
        case .completed: return "MISSION COMPLETE"
        case .expired: return "TIME'S UP"
        }
    }
}

enum RewardCategory: String, Codable, CaseIterable, Identifiable {
    case sweet = "Sweet"
    case pamper = "Pamper"
    case intimacy = "Intimacy"

    var id: String { rawValue }

    var emoji: String {
        switch self {
        case .sweet: return "☕️"
        case .pamper: return "💆"
        case .intimacy: return "🔥"
        }
    }
}

struct Mission: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var details: String
    var latitude: Double
    var longitude: Double
    var radiusMeters: Double
    var expiresAt: Date?
    var heartReward: Int
    var directRewardText: String?
    var requiresPhotoProof: Bool
    var status: MissionStatus
    var proofImageData: Data?
    var createdAt: Date
    /// Optional second stop. `latitude`/`longitude` above is always the (required) pickup.
    var meetLatitude: Double? = nil
    var meetLongitude: Double? = nil
    var pickedUp: Bool = false
    /// Human-readable labels for the stops (from search, or reverse-geocoded from a dropped pin).
    var pickupAddress: String? = nil
    var meetAddress: String? = nil

    /// Time limit chosen by the sender; the clock starts when the receiver taps Start.
    var durationMinutes: Int? = nil
    var startedAt: Date? = nil
    /// Demo-mode stand-in for "who sent it" until real pairing exists.
    var sentByMe: Bool = false

    var currentAddress: String? { pickedUp ? (meetAddress ?? pickupAddress) : pickupAddress }

    var pickupCoordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }

    var meetCoordinate: CLLocationCoordinate2D? {
        guard let meetLatitude, let meetLongitude else { return nil }
        return CLLocationCoordinate2D(latitude: meetLatitude, longitude: meetLongitude)
    }

    /// Where the player should be heading right now.
    var currentTarget: CLLocationCoordinate2D {
        pickedUp ? (meetCoordinate ?? pickupCoordinate) : pickupCoordinate
    }

    /// True while there is still a pickup to make before heading to the meet spot.
    var isOnPickupLeg: Bool { meetCoordinate != nil && !pickedUp }

    var stepLabel: String {
        guard meetCoordinate != nil else { return "PICK UP" }
        return pickedUp ? "STEP 2 · MEET UP" : "STEP 1 · PICK UP"
    }
}

struct Celebration: Equatable {
    let id = UUID()
    let title: String
    let subtitle: String
}

struct RewardItem: Identifiable, Codable, Equatable {
    let id: String
    var title: String
    var description: String
    var category: RewardCategory
    var heartCost: Int
    var isCustom: Bool
    var redeemedCount: Int
}

struct PartnerProfile: Codable, Equatable {
    var name: String
    var latitude: Double
    var longitude: Double
    var isSharingLocation: Bool
    var lastSeen: Date

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
}
