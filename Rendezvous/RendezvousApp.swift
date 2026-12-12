import SwiftUI

@main
struct RendezvousApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var locationManager = LocationManager()

    init() {
        Notifier.shared.setUp()
        // Large nav titles in the same heavy condensed voice as the HUD.
        let appearance = UINavigationBarAppearance()
        appearance.configureWithTransparentBackground()
        appearance.largeTitleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 40, weight: .black, width: .condensed),
            .foregroundColor: UIColor(Theme.waypoint)
        ]
        appearance.titleTextAttributes = [
            .font: UIFont.systemFont(ofSize: 18, weight: .heavy, width: .condensed),
            .foregroundColor: UIColor.white
        ]
        UINavigationBar.appearance().standardAppearance = appearance
        UINavigationBar.appearance().scrollEdgeAppearance = appearance
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environmentObject(appState)
                .environmentObject(locationManager)
                .preferredColorScheme(.dark)
                .onAppear {
                    locationManager.requestPermissions()
                    locationManager.updateGeofences(for: appState.missions)
                }
                .onReceive(appState.$missions) { missions in
                    locationManager.updateGeofences(for: missions)
                    LiveActivityController.sync(activeMission: missions.first { $0.status == .active })
                }
                .onReceive(locationManager.$arrivedMissionID.compactMap { $0 }) { missionID in
                    appState.handleArrival(missionID: missionID)
                }
        }
    }
}
