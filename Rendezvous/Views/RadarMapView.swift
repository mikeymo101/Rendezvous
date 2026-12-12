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
                    MissionMapContent(mission: mission)
                }
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .mapControls {
                MapUserLocationButton()
                MapCompass()
            }
            // Long-press drops a pickup pin; sequencing keeps normal pans and pinches working.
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
            // Sunset tint + vignette sells the "game radar" look without hiding the map.
            ZStack {
                LinearGradient(colors: [Theme.sunsetPurple.opacity(0.18), .clear, Theme.partner.opacity(0.10)],
                               startPoint: .top, endPoint: .bottom)
                RadialGradient(colors: [.clear, .black.opacity(0.55)], center: .center, startRadius: 180, endRadius: 520)
            }
            .allowsHitTesting(false)
            .ignoresSafeArea()
        )
    }
}

/// Pickup pin (required), optional meet pin, the dashed route between them, and a ring on the current target.
struct MissionMapContent: MapContent {
    let mission: Mission

    var body: some MapContent {
        MapCircle(center: mission.currentTarget, radius: mission.radiusMeters)
            .foregroundStyle((mission.pickedUp ? Theme.waypoint : Theme.pickup).opacity(0.12))
            .stroke((mission.pickedUp ? Theme.waypoint : Theme.pickup).opacity(0.85), lineWidth: 1.5)

        if let meet = mission.meetCoordinate {
            MapPolyline(coordinates: [mission.pickupCoordinate, meet])
                .stroke(Theme.waypoint.opacity(0.8), style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 8]))

            Annotation("Meet", coordinate: meet, anchor: .bottom) {
                StopPin(symbol: "flag.fill", color: Theme.waypoint, dimmed: false)
            }
        }

        Annotation(mission.meetCoordinate == nil ? mission.title : "Pickup", coordinate: mission.pickupCoordinate, anchor: .bottom) {
            StopPin(symbol: "bag.fill", color: Theme.pickup, dimmed: mission.pickedUp)
        }
    }
}

private struct StopPin: View {
    let symbol: String
    let color: Color
    let dimmed: Bool

    var body: some View {
        VStack(spacing: 0) {
            Image(systemName: symbol)
                .font(.system(size: 14, weight: .black))
                .foregroundColor(.black)
                .frame(width: 30, height: 30)
                .background(Circle().fill(color))
                .overlay(Circle().stroke(.black, lineWidth: 2))
            Triangle()
                .fill(color)
                .frame(width: 10, height: 7)
        }
        .shadow(color: color.opacity(dimmed ? 0 : 0.9), radius: 8)
        .opacity(dimmed ? 0.35 : 1)
    }
}

private struct Triangle: Shape {
    func path(in rect: CGRect) -> Path {
        Path { p in
            p.move(to: CGPoint(x: rect.minX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
            p.closeSubpath()
        }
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
                HStack(alignment: .top) {
                    if appState.partner.isSharingLocation {
                        HStack(spacing: 6) {
                            Circle().fill(Theme.partner).frame(width: 8, height: 8)
                            Text("\(appState.partner.name.uppercased()) · \(locationManager.distanceString(to: appState.partner.coordinate))")
                                .font(.caption.bold())
                                .foregroundColor(.white)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(.black.opacity(0.8))
                        .cornerRadius(6)
                    }
                    Spacer()
                    // Big outlined counter, top-right, like an in-game cash display.
                    Text("❤️\(appState.heartsBalance)")
                        .font(Theme.display(34))
                        .foregroundColor(Theme.partner)
                        .hudOutline()
                }

                if let mission = appState.activeMission {
                    ObjectiveCard(mission: mission)
                }

                Spacer()

                HStack(alignment: .bottom) {
                    Text("Hold the map to drop a pickup pin")
                        .font(.caption2.bold())
                        .foregroundColor(.white.opacity(0.7))
                        .hudOutline()
                    Spacer()
                    Button {
                        droppedCoordinate = locationManager.currentLocation?.coordinate ?? appState.partner.coordinate
                        showCreateMission = true
                    } label: {
                        Text("NEW MISSION")
                            .font(Theme.display(22))
                            .foregroundColor(.black)
                            .padding(.horizontal, 20)
                            .padding(.vertical, 10)
                            .background(Theme.waypoint)
                            .clipShape(Parallelogram())
                            .shadow(color: Theme.waypoint.opacity(0.6), radius: 10)
                    }
                }
                .padding(.bottom, 12)
            }
            .padding()
        }
        .sheet(isPresented: $showCreateMission) {
            CreateMissionView(pickup: droppedCoordinate ?? appState.partner.coordinate)
        }
    }
}

/// Slanted button shape that matches the italic display type.
struct Parallelogram: Shape {
    func path(in rect: CGRect) -> Path {
        let slant = rect.height * 0.3
        return Path { p in
            p.move(to: CGPoint(x: rect.minX + slant, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
            p.addLine(to: CGPoint(x: rect.maxX - slant, y: rect.maxY))
            p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            p.closeSubpath()
        }
    }
}

private struct ObjectiveCard: View {
    @EnvironmentObject var locationManager: LocationManager
    let mission: Mission

    private var stepColor: Color { mission.pickedUp ? Theme.waypoint : Theme.pickup }

    var body: some View {
        HStack(spacing: 0) {
            Rectangle().fill(Theme.sunset).frame(width: 5)
            VStack(alignment: .leading, spacing: 4) {
                HStack {
                    Text(mission.stepLabel)
                        .font(.caption2.weight(.heavy))
                        .foregroundColor(stepColor)
                    Spacer()
                    if let expiresAt = mission.expiresAt {
                        // Text(timerInterval:) ticks on its own, so no Timer publisher is needed.
                        Text(timerInterval: Date()...max(Date(), expiresAt), countsDown: true)
                            .font(Theme.display(20).monospacedDigit())
                            .foregroundColor(Theme.danger)
                            .multilineTextAlignment(.trailing)
                    }
                }
                Text(mission.title.uppercased())
                    .font(Theme.display(24))
                    .foregroundColor(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                // Subtitle-style briefing with the destination word highlighted.
                (Text("Go to the ")
                 + Text(mission.isOnPickupLeg || mission.meetCoordinate == nil ? "pickup" : "meet spot")
                    .foregroundColor(stepColor).bold()
                 + Text(" · \(locationManager.distanceString(to: mission.currentTarget))"))
                    .font(.subheadline)
                    .foregroundColor(.white.opacity(0.9))
                HStack {
                    Text("+\(mission.heartReward) ❤️")
                        .font(.caption.bold())
                        .foregroundColor(Theme.partner)
                    if let direct = mission.directRewardText {
                        Text("· \(direct)")
                            .font(.caption)
                            .foregroundColor(.white.opacity(0.75))
                    }
                }
            }
            .padding(12)
        }
        // Without this the stripe Rectangle grows to fill the whole screen height.
        .fixedSize(horizontal: false, vertical: true)
        .background(.black.opacity(0.85))
        .cornerRadius(4)
    }
}
