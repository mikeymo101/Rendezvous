import Foundation
import CoreLocation
import Combine

final class LocationManager: NSObject, ObservableObject, CLLocationManagerDelegate {
    private let manager = CLLocationManager()

    @Published var currentLocation: CLLocation?
    @Published var authorizationStatus: CLAuthorizationStatus = .notDetermined
    @Published var arrivedMissionID: String?

    private var monitoredMissions: [Mission] = []

    override init() {
        super.init()
        manager.delegate = self
        manager.desiredAccuracy = kCLLocationAccuracyBest
        manager.distanceFilter = 10
        manager.allowsBackgroundLocationUpdates = true
        manager.pausesLocationUpdatesAutomatically = false
    }

    func requestPermissions() {
        manager.requestWhenInUseAuthorization()
    }

    func enableBackgroundSharing(_ enabled: Bool) {
        if enabled {
            manager.requestAlwaysAuthorization()
            manager.startUpdatingLocation()
        } else {
            manager.stopUpdatingLocation()
        }
    }

    func updateGeofences(for missions: [Mission]) {
        monitoredMissions = missions.filter { $0.status == .active }
        for region in manager.monitoredRegions {
            manager.stopMonitoring(for: region)
        }
        guard CLLocationManager.isMonitoringAvailable(for: CLCircularRegion.self) else { return }
        for mission in monitoredMissions.prefix(15) {
            let region = CLCircularRegion(
                center: mission.currentTarget,
                radius: min(mission.radiusMeters, manager.maximumRegionMonitoringDistance),
                identifier: mission.id
            )
            region.notifyOnEntry = true
            region.notifyOnExit = false
            manager.startMonitoring(for: region)
        }
    }

    func distanceString(to coordinate: CLLocationCoordinate2D) -> String {
        guard let current = currentLocation else { return "Locating..." }
        let target = CLLocation(latitude: coordinate.latitude, longitude: coordinate.longitude)
        let meters = current.distance(from: target)
        if meters < 1000 {
            return "\(Int(meters)) m"
        } else {
            return String(format: "%.1f mi", meters / 1609.34)
        }
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        authorizationStatus = manager.authorizationStatus
        if authorizationStatus == .authorizedWhenInUse || authorizationStatus == .authorizedAlways {
            manager.startUpdatingLocation()
        }
    }

    func locationManager(_ manager: CLLocationManager, didUpdateLocations locations: [CLLocation]) {
        guard let latest = locations.last else { return }
        currentLocation = latest

        for mission in monitoredMissions {
            let target = CLLocation(latitude: mission.currentTarget.latitude, longitude: mission.currentTarget.longitude)
            if latest.distance(from: target) <= mission.radiusMeters {
                arrivedMissionID = mission.id
            }
        }
    }

    func locationManager(_ manager: CLLocationManager, didEnterRegion region: CLRegion) {
        DispatchQueue.main.async {
            self.arrivedMissionID = region.identifier
        }
    }
}
