import SwiftUI

struct RewardsVaultView: View {
    @EnvironmentObject var appState: AppState
    @State private var selectedCategory: RewardCategory? = nil
    @State private var showAddReward = false

    @State private var newTitle = ""
    @State private var newDesc = ""
    @State private var newCategory: RewardCategory = .intimacy
    @State private var newCost = 80

    private var filteredRewards: [RewardItem] {
        guard let cat = selectedCategory else { return appState.rewards }
        return appState.rewards.filter { $0.category == cat }
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 8) {
                        FilterChip(title: "All", isSelected: selectedCategory == nil) {
                            selectedCategory = nil
                        }
                        ForEach(RewardCategory.allCases) { cat in
                            FilterChip(title: "\(cat.emoji) \(cat.rawValue)", isSelected: selectedCategory == cat) {
                                selectedCategory = cat
                            }
                        }
                    }
                    .padding(.horizontal)
                    .padding(.vertical, 10)
                }

                List(filteredRewards) { reward in
                    HStack {
                        VStack(alignment: .leading, spacing: 4) {
                            HStack {
                                Text("\(reward.category.emoji) \(reward.title)")
                                    .font(.headline)
                                if reward.redeemedCount > 0 {
                                    Text("×\(reward.redeemedCount)")
                                        .font(.caption.bold())
                                        .foregroundColor(Theme.partner)
                                }
                            }
                            Text(reward.description)
                                .font(.caption)
                                .foregroundColor(.secondary)
                        }

                        Spacer()

                        Button {
                            appState.redeemReward(reward)
                        } label: {
                            Text("\(reward.heartCost) ❤️")
                                .font(.caption.bold())
                                .padding(.horizontal, 12)
                                .padding(.vertical, 6)
                        }
                        .buttonStyle(.borderedProminent)
                        .tint(appState.heartsBalance >= reward.heartCost ? Theme.partner : .gray)
                        .disabled(appState.heartsBalance < reward.heartCost)
                    }
                    .padding(.vertical, 4)
                }
            }
            .navigationTitle("Rewards Vault (\(appState.heartsBalance) ❤️)")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        showAddReward = true
                    } label: {
                        Image(systemName: "plus.circle.fill")
                    }
                }
            }
            .sheet(isPresented: $showAddReward) {
                NavigationStack {
                    Form {
                        TextField("Reward Title", text: $newTitle)
                        TextField("Description", text: $newDesc)
                        Picker("Category", selection: $newCategory) {
                            ForEach(RewardCategory.allCases) { cat in
                                Text("\(cat.emoji) \(cat.rawValue)").tag(cat)
                            }
                        }
                        Stepper("Cost: \(newCost) ❤️", value: $newCost, in: 10...500, step: 10)
                    }
                    .navigationTitle("Add Custom Reward")
                    .toolbar {
                        ToolbarItem(placement: .cancellationAction) {
                            Button("Cancel") { showAddReward = false }
                        }
                        ToolbarItem(placement: .confirmationAction) {
                            Button("Save") {
                                appState.addCustomReward(
                                    title: newTitle.isEmpty ? "Custom Reward" : newTitle,
                                    description: newDesc,
                                    category: newCategory,
                                    heartCost: newCost
                                )
                                newTitle = ""
                                newDesc = ""
                                showAddReward = false
                            }
                        }
                    }
                }
            }
        }
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.caption.bold())
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(isSelected ? Theme.partner : Color.secondary.opacity(0.2))
                .foregroundColor(.white)
                .cornerRadius(16)
        }
    }
}
