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

                ForEach(missions.filter { $0.status == .active || $0.status == .waiting }) { mission in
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
                StopPin(symbol: "flag.fill", color: Theme.waypoint, dimmed: false, isTarget: mission.pickedUp)
            }
        }

        Annotation(mission.meetCoordinate == nil ? mission.title : "Pickup", coordinate: mission.pickupCoordinate, anchor: .bottom) {
            StopPin(symbol: "bag.fill", color: Theme.pickup, dimmed: mission.pickedUp, isTarget: !mission.pickedUp)
        }
    }
}

/// Black teardrop pin with a colored glyph. The stop you're heading to gets a heart badge
/// and a spinning white ring so it reads as "go here" at a glance.
private struct StopPin: View {
    let symbol: String
    let color: Color
    let dimmed: Bool
    var isTarget: Bool = false

    @State private var spin = false

    var body: some View {
        ZStack {
            if isTarget {
                Circle()
                    .trim(from: 0, to: 0.72)
                    .stroke(.white, style: StrokeStyle(lineWidth: 3, lineCap: .round))
                    .frame(width: 54, height: 54)
                    .rotationEffect(.degrees(spin ? 360 : 0))
                    .offset(y: -4)
                    .shadow(color: .black.opacity(0.5), radius: 2)
            }

            ZStack {
                Teardrop()
                    .fill(Color(red: 0.07, green: 0.07, blue: 0.1))
                    .overlay(Teardrop().stroke(.white.opacity(0.25), lineWidth: 1))
                    .frame(width: 34, height: 44)
                Image(systemName: symbol)
                    .font(.system(size: 15, weight: .black))
                    .foregroundColor(color)
                    .offset(y: -5)
            }
            .overlay(alignment: .topTrailing) {
                if isTarget {
                    Image(systemName: "heart.fill")
                        .font(.system(size: 9, weight: .black))
                        .foregroundColor(.white)
                        .padding(4)
                        .background(Circle().fill(Theme.partner))
                        .offset(x: 7, y: -5)
                }
            }
        }
        // Anchor point is the bottom of the frame, so the teardrop's tip sits on the coordinate.
        .frame(width: 60, height: 60, alignment: .bottom)
        .shadow(color: .black.opacity(0.4), radius: 4, y: 2)
        .opacity(dimmed ? 0.35 : 1)
        .onAppear {
            guard isTarget else { return }
            withAnimation(.linear(duration: 2.5).repeatForever(autoreverses: false)) { spin = true }
        }
    }
}

/// Classic map-pin silhouette: round head tapering to a point at the bottom.
private struct Teardrop: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.width / 2
        let center = CGPoint(x: rect.midX, y: rect.minY + r)
        return Path { p in
            p.move(to: CGPoint(x: rect.midX, y: rect.maxY))
            p.addCurve(to: CGPoint(x: rect.minX, y: center.y),
                       control1: CGPoint(x: rect.midX - r * 0.35, y: rect.maxY - r * 0.55),
                       control2: CGPoint(x: rect.minX, y: center.y + r * 0.75))
            p.addArc(center: center, radius: r, startAngle: .degrees(180), endAngle: .degrees(0), clockwise: false)
            p.addCurve(to: CGPoint(x: rect.midX, y: rect.maxY),
                       control1: CGPoint(x: rect.maxX, y: center.y + r * 0.75),
                       control2: CGPoint(x: rect.midX + r * 0.35, y: rect.maxY - r * 0.55))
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

                if let mission = appState.focusMission {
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
    @EnvironmentObject var appState: AppState
    let mission: Mission

    private var stepColor: Color { mission.pickedUp ? Theme.waypoint : Theme.pickup }
    /// Live mode only: in the demo you play both sides, so the card keeps the receiver's wording.
    private var sentByMe: Bool { appState.isLive && mission.sentByMe }
    private var isNew: Bool { Date().timeIntervalSince(mission.createdAt) < 10 * 60 }
    private var initial: String { String(mission.title.first.map { String($0) } ?? "R").uppercased() }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(sentByMe ? "SENT TO \(appState.partner.name.uppercased())" : "\(appState.partner.name.uppercased())'S MISSION")
                    .font(.system(size: 10, weight: .bold, design: .monospaced))
                    .foregroundColor(Theme.cardPink)
                Spacer()
                if let expiresAt = mission.expiresAt {
                    // Text(timerInterval:) ticks on its own, so no Timer publisher is needed.
                    Text(timerInterval: Date()...max(Date(), expiresAt), countsDown: true)
                        .font(Theme.display(18).monospacedDigit())
                        .foregroundColor(Theme.danger)
                        .multilineTextAlignment(.trailing)
                        .frame(maxWidth: 70, alignment: .trailing)
                }
                if isNew {
                    Text("NEW")
                        .font(.system(size: 10, weight: .heavy, design: .monospaced))
                        .foregroundColor(.black)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Theme.cardPink)
                }
            }

            HStack(spacing: 10) {
                Text(initial)
                    .font(Theme.display(24))
                    .foregroundColor(.black)
                    .frame(width: 38, height: 38)
                    .background(Theme.cardPink)
                Text(mission.title.uppercased())
                    .font(Theme.display(26))
                    .foregroundColor(.white)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
            }

            HStack(spacing: 4) {
                Text("+\(mission.heartReward)")
                    .foregroundColor(Theme.cardPink)
                    .bold()
                Image(systemName: "heart.fill").foregroundColor(Theme.cardPink)
                Text(mission.directRewardText.map { "· \($0)" } ?? (sentByMe ? "· paid on your approval" : "· \(appState.partner.name) will appreciate this"))
                    .foregroundColor(.white.opacity(0.85))
                    .lineLimit(1)
            }
            .font(.subheadline)

            Divider().overlay(.white.opacity(0.15))

            if mission.status == .waiting {
                waitingFooter
            } else {
                stepFooter
            }
        }
        .padding(14)
        .background(Theme.cardNavy.opacity(0.95))
        .overlay(alignment: .top) { Rectangle().fill(Theme.cardPink).frame(height: 3) }
        .shadow(color: .black.opacity(0.5), radius: 10, y: 4)
    }

    @ViewBuilder private var waitingFooter: some View {
        if mission.sentByMe {
            Label("Waiting for \(appState.partner.name) to start", systemImage: "hourglass")
                .font(.caption.bold())
                .foregroundColor(Theme.accent)
        } else {
            HStack {
                Text(mission.durationMinutes.map { $0 >= 60 ? "\($0 / 60) HR LIMIT" : "\($0) MIN LIMIT" } ?? "NO TIME LIMIT")
                    .font(.system(size: 11, weight: .heavy, design: .monospaced))
                    .foregroundColor(.white.opacity(0.7))
                Spacer()
                Button {
                    appState.startMission(missionID: mission.id)
                } label: {
                    Text("START MISSION")
                        .font(Theme.display(20))
                        .foregroundColor(.black)
                        .padding(.horizontal, 18)
                        .padding(.vertical, 8)
                        .background(Theme.waypoint)
                        .clipShape(Parallelogram())
                }
            }
        }
    }

    private var stepFooter: some View {
            HStack {
                Image(systemName: mission.pickedUp ? "flag.fill" : "bag.fill")
                    .foregroundColor(stepColor)
                VStack(alignment: .leading, spacing: 1) {
                    Text("\(mission.stepLabel) · \(locationManager.distanceString(to: mission.currentTarget))")
                        .foregroundColor(.white.opacity(0.75))
                    if let address = mission.currentAddress {
                        Text(address)
                            .foregroundColor(.white)
                            .lineLimit(1)
                    }
                }
                Spacer()
                Text("RENDEZVOUS")
                    .font(.system(size: 10, weight: .heavy, design: .monospaced))
                    .foregroundColor(Theme.cardPink)
            }
            .font(.caption.weight(.semibold))
    }
}
