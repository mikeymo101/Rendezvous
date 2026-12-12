import SwiftUI

struct ContentView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        ZStack(alignment: .top) {
            TabView {
                RadarScreenView()
                    .tabItem {
                        Label("Radar", systemImage: "map.fill")
                    }

                MissionsListView()
                    .tabItem {
                        Label("Missions", systemImage: "flag.checkered")
                    }

                RewardsVaultView()
                    .tabItem {
                        Label("Rewards", systemImage: "heart.fill")
                    }

                PairingSettingsView()
                    .tabItem {
                        Label("Couple", systemImage: "person.2.fill")
                    }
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
                    .onAppear {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                            appState.lastBannerMessage = nil
                        }
                    }
            }
        }
    }
}
