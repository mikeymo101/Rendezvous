import SwiftUI

struct PairingSettingsView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var locationManager: LocationManager

    var body: some View {
        NavigationStack {
            Form {
                Section("Couple Pairing") {
                    HStack {
                        Text("Room Code")
                        Spacer()
                        Text(appState.coupleCode)
                            .font(.system(.body, design: .monospaced).bold())
                            .foregroundColor(Theme.waypoint)
                    }
                    HStack {
                        Text("Partner")
                        Spacer()
                        Text(appState.partner.name)
                            .foregroundColor(Theme.partner)
                    }
                }

                Section("Live Radar Privacy") {
                    Toggle("Share My Live Location", isOn: $appState.isSharingMyLocation)
                        .onChange(of: appState.isSharingMyLocation) { _, enabled in
                            locationManager.enableBackgroundSharing(enabled)
                        }
                    Text("When enabled, your partner sees your live blip on the minimap. Toggle off anytime for privacy.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }

                Section("App Rating & Content") {
                    Text("Configured for 18+ couples mode. Custom rewards stay private inside your paired room.")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("Couple & Radar")
        }
    }
}
