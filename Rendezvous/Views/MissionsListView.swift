import SwiftUI
import PhotosUI

struct MissionsListView: View {
    @EnvironmentObject var appState: AppState

    var body: some View {
        NavigationStack {
            List {
                if appState.missions.isEmpty {
                    Text("No missions yet. Drop a pin on the Radar to send one.")
                        .foregroundColor(.secondary)
                }
                ForEach(appState.missions) { mission in
                    MissionRow(mission: mission)
                }
            }
            .navigationTitle("Missions")
        }
    }
}

/// Each row owns its own photo picker state, so a proof photo always lands on the right mission.
private struct MissionRow: View {
    @EnvironmentObject var appState: AppState
    let mission: Mission
    @State private var pickedPhoto: PhotosPickerItem?

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(mission.status.label)
                    .font(.caption2.bold())
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(statusColor.opacity(0.2))
                    .foregroundColor(statusColor)
                    .cornerRadius(6)
                if mission.status == .waiting, let mins = mission.durationMinutes {
                    Text(mins >= 60 ? "\(mins / 60) hr limit" : "\(mins) min limit")
                        .font(.caption.bold())
                        .foregroundColor(.secondary)
                }
                if let expiresAt = mission.expiresAt, mission.status == .active {
                    Text(timerInterval: Date()...max(Date(), expiresAt), countsDown: true)
                        .font(.caption.monospacedDigit().bold())
                        .foregroundColor(Theme.danger)
                }
                Spacer()
                Text("+\(mission.heartReward) ❤️")
                    .font(.subheadline.bold())
                    .foregroundColor(Theme.partner)
            }

            Text(mission.title.uppercased()).font(Theme.display(22))

            if mission.status == .active {
                Text(mission.stepLabel)
                    .font(.caption2.weight(.heavy))
                    .foregroundColor(mission.pickedUp ? Theme.waypoint : Theme.pickup)
            }

            VStack(alignment: .leading, spacing: 3) {
                if let address = mission.pickupAddress {
                    Label(address, systemImage: "bag.fill")
                        .foregroundColor(mission.pickedUp ? .secondary : Theme.pickup)
                }
                if mission.meetCoordinate != nil {
                    Label(mission.meetAddress ?? "Meet spot on map", systemImage: "flag.fill")
                        .foregroundColor(Theme.waypoint)
                }
            }
            .font(.caption.weight(.semibold))

            if !mission.details.isEmpty {
                Text(mission.details)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }

            if let direct = mission.directRewardText {
                Text("Unlocks: \(direct)")
                    .font(.caption.bold())
                    .foregroundColor(Theme.waypoint)
            }

            if let data = mission.proofImageData, let image = UIImage(data: data) {
                Image(uiImage: image)
                    .resizable()
                    .scaledToFill()
                    .frame(height: 140)
                    .clipped()
                    .cornerRadius(8)
            }

            HStack(spacing: 12) {
                switch mission.status {
                case .waiting where mission.sentByMe:
                    Label("Waiting for \(appState.partner.name) to start", systemImage: "hourglass")
                        .font(.caption.bold())
                        .foregroundColor(Theme.accent)
                case .waiting:
                    Button {
                        appState.startMission(missionID: mission.id)
                    } label: {
                        Text("START MISSION")
                            .font(Theme.display(18))
                            .foregroundColor(.black)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 8)
                            .background(Theme.waypoint)
                            .clipShape(Parallelogram())
                    }
                    .buttonStyle(.borderless)
                case .active where appState.isLive && mission.sentByMe:
                    Label(mission.pickedUp ? "\(appState.partner.name) picked it up" : "\(appState.partner.name) is on it",
                          systemImage: "figure.walk")
                        .font(.caption.bold())
                        .foregroundColor(Theme.accent)
                case .pendingApproval where appState.isLive && !mission.sentByMe:
                    Label("Waiting for \(appState.partner.name) to approve", systemImage: "hourglass")
                        .font(.caption.bold())
                        .foregroundColor(Theme.accent)
                case .active where mission.isOnPickupLeg:
                    Button("Picked Up") {
                        appState.reachCurrentTarget(missionID: mission.id)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.pickup)
                    .foregroundColor(.black)
                case .active:
                    if mission.requiresPhotoProof {
                        PhotosPicker(selection: $pickedPhoto, matching: .images) {
                            Label("Upload Proof", systemImage: "camera.fill")
                                .font(.caption.bold())
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.waypoint)
                        .foregroundColor(.black)
                    } else {
                        Button("Mark Arrived") {
                            appState.reachCurrentTarget(missionID: mission.id)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(Theme.waypoint)
                        .foregroundColor(.black)
                    }
                case .pendingApproval:
                    Button("Approve & Pay +\(mission.heartReward) ❤️") {
                        appState.approveMission(missionID: mission.id)
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Theme.success)
                case .completed, .expired:
                    EmptyView()
                }

                Spacer()

                Button(role: .destructive) {
                    appState.deleteMission(missionID: mission.id)
                } label: {
                    Image(systemName: "trash").font(.caption)
                }
                .buttonStyle(.borderless)
            }
            .padding(.top, 4)
        }
        .padding(.vertical, 6)
        .onChange(of: pickedPhoto) { _, newItem in
            guard let newItem else { return }
            Task {
                guard let data = try? await newItem.loadTransferable(type: Data.self) else { return }
                appState.submitMissionProof(missionID: mission.id, imageData: Self.downscaled(data))
            }
        }
    }

    private var statusColor: Color {
        switch mission.status {
        case .waiting: return Theme.accent
        case .active: return Theme.waypoint
        case .pendingApproval: return .orange
        case .completed: return Theme.success
        case .expired: return Theme.danger
        }
    }

    /// Full-size photos are several MB; shrink before storing so the mission list stays light.
    private static func downscaled(_ data: Data) -> Data {
        guard let image = UIImage(data: data) else { return data }
        let maxSide: CGFloat = 1024
        let scale = min(1, maxSide / max(image.size.width, image.size.height))
        let size = CGSize(width: image.size.width * scale, height: image.size.height * scale)
        let resized = UIGraphicsImageRenderer(size: size).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        return resized.jpegData(compressionQuality: 0.7) ?? data
    }
}
