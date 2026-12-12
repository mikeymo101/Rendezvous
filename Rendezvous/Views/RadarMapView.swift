import SwiftUI
import MapKit
import CoreLocation

/// Neon-on-dark radar: Apple Maps in muted dark mode, with custom blips layered on top.
struct RadarMap: View {
    var partner: PartnerProfile
    var missions: [Mission]
    var onLongPress: (CLLocationCoordinate2D) -> Void

    @State private var position: MapCameraPosition = .automatic

    var body: some View {
        MapReader { proxy in
            Map(position: $position) {
                UserAnnotation()

                if partner.isSharingLocation {
                    Annotation(partner.name, coordinate: partner.coordinate, anchor: .center) {
                        PulsingBlip(color: Theme.partner)
                    }
                }

                ForEach(missions.filter { $0.status == .active }) { mission in
                    MapCircle(center: mission.coordinate, radius: mission.radiusMeters)
                        .foregroundStyle(Theme.waypoint.opacity(0.12))
                        .stroke(Theme.waypoint.opacity(0.8), lineWidth: 1.5)
                    Annotation(mission.title, coordinate: mission.coordinate, anchor: .bottom) {
                        WaypointPin()
                    }
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .mapControls {
                MapUserLocationButton()
                MapCompass()
            }
            // Long-press drops a waypoint; sequencing keeps normal pans and pinches working.
            .simultaneousGesture(
                LongPressGesture(minimumDuration: 0.5)
                    .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .local))
                    .onEnded { value in
                        guard case .second(true, let drag?) = value,
                              let coordinate = proxy.convert(drag.location, from: .local) else { return }
                        onLongPress(coordinate)
                    }
            )
        }
        .overlay(
            // Vignette sells the "radar screen" look without hiding the map.
            RadialGradient(colors: [.clear, .black.opacity(0.55)], center: .center, startRadius: 180, endRadius: 520)
                .allowsHitTesting(false)
                .ignoresSafeArea()
        )
    }
}

private struct PulsingBlip: View {
    let color: Color
    @State private var pulse = false

    var body: some View {
        ZStack {
            Circle()
                .fill(color.opacity(0.35))
                .frame(width: 38, height: 38)
                .scaleEffect(pulse ? 1.2 : 0.6)
                .opacity(pulse ? 0 : 1)
            Circle()
                .fill(color)
                .frame(width: 14, height: 14)
                .overlay(Circle().stroke(.white, lineWidth: 2))
                .shadow(color: color, radius: 6)
        }
        .onAppear {
            withAnimation(.easeOut(duration: 1.4).repeatForever(autoreverses: false)) { pulse = true }
        }
    }
}

private struct WaypointPin: View {
    var body: some View {
        Image(systemName: "mappin.circle.fill")
            .font(.system(size: 30))
            .foregroundStyle(.black, Theme.waypoint)
            .shadow(color: Theme.waypoint, radius: 8)
    }
}

struct RadarScreenView: View {
    @EnvironmentObject var appState: AppState
    @EnvironmentObject var locationManager: LocationManager

    @State private var showCreateMission = false
    @State private var droppedCoordinate: CLLocationCoordinate2D?

    var body: some View {
        ZStack(alignment: .top) {
            RadarMap(partner: appState.partner, missions: appState.missions) { coordinate in
                droppedCoordinate = coordinate
                showCreateMission = true
            }
            .ignoresSafeArea(edges: .top)

            VStack(spacing: 10) {
                HStack {
                    HUDChip {
                        Image(systemName: "heart.fill").foregroundColor(Theme.partner)
                        Text("\(appState.heartsBalance)")
                            .font(.system(.headline, design: .monospaced).bold())
                    }
                    Spacer()
                    if appState.partner.isSharingLocation {
                        HUDChip {
                            Circle().fill(Theme.partner).frame(width: 8, height: 8)
                            Text("\(appState.partner.name) · \(locationManager.distanceString(to: appState.partner.coordinate))")
                                .font(.caption.bold())
                        }
                    }
                }

                if let mission = appState.activeMission {
                    ObjectiveCard(mission: mission)
                }

                Spacer()

                HStack {
                    Text("Hold the map to drop a pin")
                        .font(.caption2)
                        .foregroundColor(.white.opacity(0.6))
                    Spacer()
                    Button {
                        droppedCoordinate = locationManager.currentLocation?.coordinate ?? appState.partner.coordinate
                        showCreateMission = true
                    } label: {
                        Label("New Mission", systemImage: "plus")
                            .font(.headline.bold())
                            .foregroundColor(.black)
                            .padding(.horizontal, 18)
                            .padding(.vertical, 12)
                            .background(Theme.waypoint)
                            .cornerRadius(24)
                            .shadow(color: Theme.waypoint.opacity(0.6), radius: 8)
                    }
                }
                .padding(.bottom, 12)
            }
            .padding()
        }
        .sheet(isPresented: $showCreateMission) {
            CreateMissionView(initialCoordinate: droppedCoordinate ?? appState.partner.coordinate)
        }
    }
}

private struct HUDChip<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        HStack(spacing: 6) { content }
            .foregroundColor(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.black.opacity(0.85))
            .cornerRadius(10)
    }
}

private struct ObjectiveCard: View {
    @EnvironmentObject var locationManager: LocationManager
    let mission: Mission

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text("CURRENT OBJECTIVE")
                    .font(.caption2.bold())
                    .foregroundColor(Theme.waypoint)
                Spacer()
                if let expiresAt = mission.expiresAt {
                    // Text(timerInterval:) ticks on its own, so no Timer publisher is needed.
                    Text(timerInterval: Date()...max(Date(), expiresAt), countsDown: true)
                        .font(.system(.caption, design: .monospaced).bold())
                        .foregroundColor(Theme.danger)
                        .multilineTextAlignment(.trailing)
                }
            }
            Text(mission.title)
                .font(.headline.bold())
                .foregroundColor(.white)
            HStack {
                Text("+\(mission.heartReward) ❤️")
                    .font(.caption.bold())
                    .foregroundColor(Theme.partner)
                if let direct = mission.directRewardText {
                    Text("• \(direct)")
                        .font(.caption)
                        .foregroundColor(.white.opacity(0.85))
                }
                Spacer()
                Text(locationManager.distanceString(to: mission.coordinate))
                    .font(.caption2)
                    .foregroundColor(Theme.accent)
            }
        }
        .padding()
        .background(.black.opacity(0.85))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(Theme.waypoint.opacity(0.7), lineWidth: 1.5))
        .cornerRadius(12)
    }
}
