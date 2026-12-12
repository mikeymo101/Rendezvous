import SwiftUI
import MapKit
import CoreLocation

struct CreateMissionView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var pickup: CLLocationCoordinate2D
    @State private var meet: CLLocationCoordinate2D?
    /// Which pin a tap on the mini map moves.
    @State private var placing: Stop = .pickup

    @State private var title: String = ""
    @State private var details: String = ""
    @State private var useTimer: Bool = true
    @State private var durationMinutes: Int = 45
    @State private var heartReward: Int = 50
    @State private var directReward: String = ""
    @State private var requiresPhotoProof: Bool = true

    private let timerPresets = [15, 30, 45, 60, 120, 240, 1440]

    enum Stop: String, CaseIterable, Identifiable {
        case pickup = "Pickup"
        case meet = "Meet spot"
        var id: String { rawValue }
    }

    init(pickup: CLLocationCoordinate2D) {
        _pickup = State(initialValue: pickup)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Briefing") {
                    TextField("Mission title (e.g. Supply Drop)", text: $title)
                    TextField("Instructions", text: $details, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section {
                    Picker("Placing", selection: $placing) {
                        ForEach(Stop.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)

                    StopPickerMap(pickup: $pickup, meet: $meet, placing: placing)
                        .frame(height: 220)
                        .listRowInsets(EdgeInsets())

                    if meet != nil {
                        Button("Remove meet spot", role: .destructive) {
                            meet = nil
                            placing = .pickup
                        }
                    }
                } header: {
                    Text("Route")
                } footer: {
                    Text("Pickup is required. Add a meet spot if they should bring it to you. Tap the map to move the selected pin.")
                }

                Section("Timer") {
                    Toggle("Countdown", isOn: $useTimer)
                    if useTimer {
                        Picker("Time limit", selection: $durationMinutes) {
                            ForEach(timerPresets, id: \.self) { mins in
                                Text(mins >= 60 ? "\(mins / 60) hr" : "\(mins) min").tag(mins)
                            }
                        }
                    }
                }

                Section("Rewards") {
                    Stepper("Hearts: +\(heartReward) ❤️", value: $heartReward, in: 10...500, step: 10)
                    TextField("Bonus reward (e.g. Massage, Bedroom Pass)", text: $directReward)
                }

                Section("Proof") {
                    Toggle("Require photo at the end", isOn: $requiresPhotoProof)
                }
            }
            .navigationTitle("New Mission")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        appState.createMission(
                            title: title.isEmpty ? "Rendezvous" : title,
                            details: details,
                            pickup: pickup,
                            meet: meet,
                            durationMinutes: useTimer ? durationMinutes : nil,
                            heartReward: heartReward,
                            directRewardText: directReward,
                            requiresPhotoProof: requiresPhotoProof
                        )
                        dismiss()
                    }
                    .bold()
                }
            }
        }
    }
}

/// Small map inside the form: tap to place whichever stop is selected.
private struct StopPickerMap: View {
    @Binding var pickup: CLLocationCoordinate2D
    @Binding var meet: CLLocationCoordinate2D?
    let placing: CreateMissionView.Stop

    @State private var position: MapCameraPosition

    init(pickup: Binding<CLLocationCoordinate2D>, meet: Binding<CLLocationCoordinate2D?>, placing: CreateMissionView.Stop) {
        _pickup = pickup
        _meet = meet
        self.placing = placing
        _position = State(initialValue: .region(MKCoordinateRegion(
            center: pickup.wrappedValue,
            latitudinalMeters: 1500,
            longitudinalMeters: 1500
        )))
    }

    var body: some View {
        MapReader { proxy in
            Map(position: $position) {
                if let meet {
                    MapPolyline(coordinates: [pickup, meet])
                        .stroke(Theme.waypoint, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [2, 8]))
                    Marker("Meet", systemImage: "flag.fill", coordinate: meet)
                        .tint(Theme.waypoint)
                }
                Marker("Pickup", systemImage: "bag.fill", coordinate: pickup)
                    .tint(Theme.pickup)
            }
            .mapStyle(.standard(elevation: .flat, emphasis: .muted, pointsOfInterest: .excludingAll))
            .onTapGesture { point in
                guard let coordinate = proxy.convert(point, from: .local) else { return }
                switch placing {
                case .pickup: pickup = coordinate
                case .meet: meet = coordinate
                }
            }
        }
    }
}
