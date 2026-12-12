import SwiftUI

@main
struct RendezvousApp: App {
    @StateObject private var appState = AppState()
    @StateObject private var locationManager = LocationManager()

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
                }
                .onReceive(locationManager.$arrivedMissionID.compactMap { $0 }) { missionID in
                    appState.handleArrival(missionID: missionID)
                }
        }
    }
}
