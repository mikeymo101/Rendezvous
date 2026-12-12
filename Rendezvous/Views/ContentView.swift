import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState
    // Launch argument `-tab 1` opens a given tab; used for README screenshots.
    @State private var tab = UserDefaults.standard.integer(forKey: "tab")

    var body: some View {
        ZStack(alignment: .top) {
            TabView(selection: $tab) {
                RadarScreenView()
                    .tabItem {
                        Label("Radar", systemImage: "map.fill")
                    }
                    .tag(0)

                MissionsListView()
                    .tabItem {
                        Label("Missions", systemImage: "flag.checkered")
                    }
                    .tag(1)

                RewardsVaultView()
                    .tabItem {
                        Label("Rewards", systemImage: "heart.fill")
                    }
                    .tag(2)

                PairingSettingsView()
                    .tabItem {
                        Label("Couple", systemImage: "person.2.fill")
                    }
                    .tag(3)
            }
            .tint(Theme.partner)

            if let banner = appState.lastBannerMessage {
                Text(banner)
                    .font(.headline.bold())
                    .foregroundColor(.black)
                    .padding(.horizontal, 20)
                    .padding(.vertical, 10)
                    .background(Theme.waypoint)
                    .cornerRadius(20)
                    .shadow(radius: 10)
                    .padding(.top, 56)
                    // task(id:) restarts the 3s timer per message, so a new banner isn't cut short by the old one.
                    .task(id: banner) {
                        try? await Task.sleep(for: .seconds(3))
                        if appState.lastBannerMessage == banner { appState.lastBannerMessage = nil }
                    }
            }
        }
    }
}
