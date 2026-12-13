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
                        Text("You")
                        Spacer()
                        Text(appState.myName)
                    }
                    HStack {
                        Text("Partner")
                        Spacer()
                        Text(appState.partner.name)
                            .foregroundColor(Theme.partner)
                    }
                    HStack {
                        Text("Mode")
                        Spacer()
                        Text(appState.isLive ? "Live sync" : "Demo (simulated partner)")
                            .foregroundColor(.secondary)
                    }
                }

                Section("Live Radar Privacy") {
                    Toggle("Share My Live Location", isOn: $appState.isSharingMyLocation)
                        .onChange(of: appState.isSharingMyLocation) { _, enabled in
                            locationManager.enableBackgroundSharing(enabled)
                        }
                    Text("Live location sharing between phones is coming next. For now your partner's blip on the radar is simulated.")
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
