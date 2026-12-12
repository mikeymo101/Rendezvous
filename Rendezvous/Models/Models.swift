import Foundation
import CoreLocation

enum MissionStatus: String, Codable, CaseIterable {
    case active
    case pendingApproval
    case completed
    case expired

    var label: String {
        switch self {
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

    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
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
