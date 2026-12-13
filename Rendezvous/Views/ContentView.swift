import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    // Launch argument `-tab 1` opens a given tab; used for README screenshots.
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some View {
        if appState.pairing == .paired {
            main
        } else {
            PairingGateView()
        }
    }

    private var main: some View {
        ZStack(alignment: .top) {
            TabView(selection: $tab) {
                RadarScreenView()
                    .tabItem { Label("Radar", systemImage: "map.fill") }
                    .tag(0)
                MissionsListView()
                    .tabItem { Label("Missions", systemImage: "flag.checkered") }
                    .tag(1)
                RewardsVaultView()
                    .tabItem { Label("Rewards", systemImage: "heart.fill") }
                    .tag(2)
                PairingSettingsView()
                    .tabItem { Label("Couple", systemImage: "person.2.fill") }
                    .tag(3)
            }
            .tint(Theme.partner)

            if let banner = appState.lastBannerMessage {
                BriefingBanner(text: banner)
                    .padding(.top, 110)
                    .transition(.opacity)
                    // task(id:) restarts the timer per message, so a new banner isn't cut short by the old one.
                    .task(id: banner) {
                        try? await Task.sleep(for: .seconds(3.5))
                        if appState.lastBannerMessage == banner {
                            withAnimation { appState.lastBannerMessage = nil }
                        }
                    }
            }

            if let celebration = appState.celebration {
                CelebrationOverlay(celebration: celebration)
                    .task(id: celebration.id) {
                        try? await Task.sleep(for: .seconds(3))
                        if appState.celebration == celebration {
                            withAnimation(.easeOut(duration: 0.3)) { appState.celebration = nil }
                        }
                    }
                    .onTapGesture { appState.celebration = nil }
            }
        }
    }
}

/// Subtitle-style message: white outlined text on a dark strip.
private struct BriefingBanner: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.headline.weight(.heavy))
            .foregroundColor(.white)
            .multilineTextAlignment(.center)
            .hudOutline()
            .padding(.horizontal, 18)
            .padding(.vertical, 10)
            .background(.black.opacity(0.75))
            .overlay(alignment: .bottom) {
                Rectangle().fill(Theme.sunset).frame(height: 3)
            }
            .padding(.horizontal, 24)
    }
}

/// Full-screen "mission complete" moment: big outlined headline over a sunset stripe.
private struct CelebrationOverlay: View {
    let celebration: Celebration
    @State private var shown = false

    private var isFailure: Bool { celebration.title.contains("FAILED") }

    var body: some View {
        ZStack {
            Color.black.opacity(0.55).ignoresSafeArea()
            VStack(spacing: 6) {
                Text(celebration.title)
                    .font(Theme.display(52))
                    .foregroundColor(isFailure ? Theme.danger : Theme.waypoint)
                    .hudOutline()
                    .padding(.vertical, 6)
                    .frame(maxWidth: .infinity)
                    .background(
                        (isFailure ? AnyShapeStyle(Color.black.opacity(0.6)) : AnyShapeStyle(Theme.sunset))
                            .opacity(0.85)
                    )
                Text(celebration.subtitle)
                    .font(Theme.display(30))
                    .foregroundColor(.white)
                    .hudOutline()
            }
            .scaleEffect(shown ? 1 : 1.5)
            .opacity(shown ? 1 : 0)
        }
        .onAppear {
            withAnimation(.spring(response: 0.35, dampingFraction: 0.65)) { shown = true }
        }
    }
}
