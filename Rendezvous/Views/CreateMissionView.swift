import SwiftUI
import MapKit
import CoreLocation

struct CreateMissionView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    @State private var pickup: CLLocationCoordinate2D
    @State private var meet: CLLocationCoordinate2D?
    @State private var pickupAddress: String?
    @State private var meetAddress: String?
    /// Which stop the search box and map taps set.
    @State private var placing: Stop = .pickup
    @State private var mapPosition: MapCameraPosition
    @StateObject private var search = AddressSearch()
    @FocusState private var searchFocused: Bool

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
        _mapPosition = State(initialValue: .region(MKCoordinateRegion(
            center: pickup, latitudinalMeters: 1500, longitudinalMeters: 1500
        )))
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

                    HStack {
                        Image(systemName: "magnifyingglass").foregroundColor(.secondary)
                        TextField("Search address or place for \(placing.rawValue.lowercased())", text: $search.query)
                            .focused($searchFocused)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled()
                        if !search.query.isEmpty {
                            Button { search.clear() } label: {
                                Image(systemName: "xmark.circle.fill").foregroundColor(.secondary)
                            }
                            .buttonStyle(.borderless)
                        }
                    }

                    ForEach(search.results, id: \.self) { result in
                        Button {
                            Task { await choose(result) }
                        } label: {
                            VStack(alignment: .leading, spacing: 2) {
                                Text(result.title).foregroundColor(.primary)
                                if !result.subtitle.isEmpty {
                                    Text(result.subtitle).font(.caption).foregroundColor(.secondary)
                                }
                            }
                        }
                    }

                    StopRow(symbol: "bag.fill", color: Theme.pickup, label: "Pickup",
                            address: pickupAddress ?? "Search above or tap the map")
                        .onTapGesture { placing = .pickup }
                    StopRow(symbol: "flag.fill", color: Theme.waypoint, label: "Meet",
                            address: meet == nil ? "Optional" : (meetAddress ?? "Looking up address…"))
                        .onTapGesture { placing = .meet }

                    StopPickerMap(pickup: pickup, meet: meet, position: $mapPosition) { coordinate in
                        Task { await place(coordinate, label: nil) }
                    }
                    .frame(height: 220)
                    .listRowInsets(EdgeInsets())

                    if meet != nil {
                        Button("Remove meet spot", role: .destructive) {
                            meet = nil
                            meetAddress = nil
                            placing = .pickup
                        }
                    }
                } header: {
                    Text("Route")
                } footer: {
                    Text("Pickup is required. Add a meet spot if they should bring it to you. Search for an address, or tap the map to drop the selected pin.")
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
                            pickupAddress: pickupAddress,
                            meet: meet,
                            meetAddress: meetAddress,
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
            .task {
                search.bias(to: pickup)
                pickupAddress = await AddressSearch.address(for: pickup)
            }
        }
    }

    private func choose(_ result: MKLocalSearchCompletion) async {
        guard let found = await search.resolve(result) else { return }
        search.clear()
        searchFocused = false
        await place(found.coordinate, label: found.label)
        withAnimation {
            mapPosition = .region(MKCoordinateRegion(center: found.coordinate, latitudinalMeters: 1500, longitudinalMeters: 1500))
        }
    }

    /// Sets the selected stop; if no label came from search, reverse-geocode one.
    private func place(_ coordinate: CLLocationCoordinate2D, label: String?) async {
        let stop = placing
        switch stop {
        case .pickup:
            pickup = coordinate
            pickupAddress = label
        case .meet:
            meet = coordinate
            meetAddress = label
        }
        guard label == nil else { return }
        let looked = await AddressSearch.address(for: coordinate)
        switch stop {
        case .pickup: pickupAddress = looked
        case .meet: meetAddress = looked
        }
    }
}

private struct StopRow: View {
    let symbol: String
    let color: Color
    let label: String
    let address: String

    var body: some View {
        HStack(spacing: 10) {
            Image(systemName: symbol)
                .foregroundColor(color)
                .frame(width: 20)
            VStack(alignment: .leading, spacing: 1) {
                Text(label).font(.caption.bold()).foregroundColor(.secondary)
                Text(address).font(.subheadline).lineLimit(2)
            }
        }
        .contentShape(Rectangle())
    }
}

/// Small map inside the form: tap to drop whichever stop is selected.
private struct StopPickerMap: View {
    let pickup: CLLocationCoordinate2D
    let meet: CLLocationCoordinate2D?
    @Binding var position: MapCameraPosition
    let onTap: (CLLocationCoordinate2D) -> Void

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
                onTap(coordinate)
            }
        }
    }
}
