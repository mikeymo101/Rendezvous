import SwiftUI
import CoreLocation

struct CreateMissionView: View {
    @EnvironmentObject var appState: AppState
    @Environment(\.dismiss) var dismiss

    let initialCoordinate: CLLocationCoordinate2D

    @State private var title: String = ""
    @State private var details: String = ""
    @State private var useTimer: Bool = true
    @State private var durationMinutes: Int = 45
    @State private var heartReward: Int = 50
    @State private var directReward: String = ""
    @State private var requiresPhotoProof: Bool = true

    private let timerPresets = [15, 30, 45, 60, 120, 240]

    var body: some View {
        NavigationStack {
            Form {
                Section("Mission Briefing") {
                    TextField("Mission title (e.g. Coffee Run)", text: $title)
                    TextField("Instructions", text: $details, axis: .vertical)
                        .lineLimit(2...4)
                }

                Section("Timed Objective") {
                    Toggle("Set Countdown Timer", isOn: $useTimer)
                    if useTimer {
                        Picker("Time Limit", selection: $durationMinutes) {
                            ForEach(timerPresets, id: \.self) { mins in
                                Text("\(mins) mins").tag(mins)
                            }
                        }
                    }
                }

                Section("Rewards") {
                    Stepper("Heart Bonus: +\(heartReward) ❤️", value: $heartReward, in: 10...500, step: 10)
                    TextField("Direct Reward (e.g. Massage, Bedroom Pass)", text: $directReward)
                }

                Section("Verification") {
                    Toggle("Require Photo Proof", isOn: $requiresPhotoProof)
                    Text(String(format: "Waypoint: %.4f, %.4f", initialCoordinate.latitude, initialCoordinate.longitude))
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }
            .navigationTitle("New Mission")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Send") {
                        appState.createMission(
                            title: title.isEmpty ? "Rendezvous" : title,
                            details: details,
                            coordinate: initialCoordinate,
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
