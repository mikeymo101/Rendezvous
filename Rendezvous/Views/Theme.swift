import SwiftUI

/// Neon-sunset crime-game palette. One place so radar, lists and widget stay consistent.
enum Theme {
    static let waypoint = Color(red: 1.0, green: 0.82, blue: 0.2)    // amber: meet spot, primary actions
    static let pickup = Color(red: 0.2, green: 0.95, blue: 0.55)     // green: pickup spot
    static let partner = Color(red: 1.0, green: 0.18, blue: 0.53)    // hot pink
    static let accent = Color(red: 0.18, green: 0.89, blue: 0.9)     // teal
    static let sunsetOrange = Color(red: 1.0, green: 0.54, blue: 0.24)
    static let sunsetPurple = Color(red: 0.48, green: 0.17, blue: 0.75)
    static let danger = Color(red: 1.0, green: 0.3, blue: 0.3)
    static let success = Color(red: 0.3, green: 0.9, blue: 0.5)
    // Mission card: soft pink on deep navy.
    static let cardPink = Color(red: 0.96, green: 0.62, blue: 0.78)
    static let cardNavy = Color(red: 0.13, green: 0.14, blue: 0.22)

    static let sunset = LinearGradient(
        colors: [sunsetPurple, partner, sunsetOrange],
        startPoint: .leading,
        endPoint: .trailing
    )

    /// Heavy, condensed italic: the "game HUD" headline voice.
    static func display(_ size: CGFloat) -> Font {
        .system(size: size, weight: .black).width(.condensed).italic()
    }
}

extension View {
    /// Hard black outline, like on-screen game text, so it reads over any map.
    func hudOutline() -> some View {
        self
            .shadow(color: .black, radius: 0, x: 1.5, y: 1.5)
            .shadow(color: .black, radius: 0, x: -1.5, y: -1.5)
            .shadow(color: .black, radius: 0, x: 1.5, y: -1.5)
            .shadow(color: .black, radius: 0, x: -1.5, y: 1.5)
    }
}
