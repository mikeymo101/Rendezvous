import SwiftUI

/// First launch in live mode: pick a name, then start a couple (get a code) or join your partner's code.
struct PairingGateView: View {
    @EnvironmentObject var appState: AppState
    @State private var name = ""
    @State private var code = ""
    @State private var busy = false
    @FocusState private var focused: Field?

    private enum Field { case name, code }

    var body: some View {
        ZStack {
            LinearGradient(colors: [Theme.sunsetPurple.opacity(0.55), .black, .black], startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("RENDEZVOUS")
                            .font(Theme.display(54))
                            .foregroundColor(Theme.waypoint)
                            .hudOutline()
                        Rectangle().fill(Theme.sunset).frame(width: 180, height: 4)
                    }
                    .padding(.top, 40)

                    content
                }
                .padding(24)
            }
        }
        .preferredColorScheme(.dark)
    }

    @ViewBuilder
    private var content: some View {
        switch appState.pairing {
        case .connecting:
            HStack(spacing: 10) {
                ProgressView()
                Text("Connecting…").foregroundColor(.secondary)
            }
        case .failed(let message):
            VStack(alignment: .leading, spacing: 14) {
                Text(message).foregroundColor(Theme.danger)
                Button("Try again") { appState.retryConnect() }
                    .buttonStyle(.borderedProminent).tint(Theme.partner)
                demoButton
            }
        case .needsCouple:
            setup
        case .waitingForPartner:
            waiting
        case .paired:
            EmptyView()
        }
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 20) {
            Text("Missions for two. Pair your phones to start sending each other missions.")
                .foregroundColor(.white.opacity(0.8))

            field(title: "YOUR NAME") {
                TextField("e.g. Mike", text: $name)
                    .textInputAutocapitalization(.words)
                    .focused($focused, equals: .name)
            }

            sectionHeader("NEW HERE?")
            Button {
                run { await appState.createCouple(name: trimmedName) }
            } label: {
                bigLabel("START A COUPLE", color: Theme.waypoint)
            }
            .disabled(trimmedName.isEmpty || busy)

            sectionHeader("GOT A CODE FROM YOUR PARTNER?")
            field(title: "COUPLE CODE") {
                TextField("RDV-1234", text: $code)
                    .textInputAutocapitalization(.characters)
                    .autocorrectionDisabled()
                    .font(.system(.title3, design: .monospaced).bold())
                    .focused($focused, equals: .code)
            }
            Button {
                run { await appState.joinCouple(code: code, name: trimmedName) }
            } label: {
                bigLabel("JOIN", color: Theme.partner)
            }
            .disabled(trimmedName.isEmpty || code.trimmingCharacters(in: .whitespaces).isEmpty || busy)

            if busy { ProgressView() }
            if let banner = appState.lastBannerMessage {
                Text(banner).font(.callout).foregroundColor(Theme.danger)
            }

            demoButton.padding(.top, 10)
        }
    }

    private var waiting: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text("Send this code to your partner. They tap Join and enter it.")
                .foregroundColor(.white.opacity(0.8))
            Text(appState.coupleCode)
                .font(.system(size: 44, weight: .black, design: .monospaced))
                .foregroundColor(Theme.waypoint)
                .hudOutline()
                .textSelection(.enabled)
            ShareLink(item: "Join me on Rendezvous. Our couple code is \(appState.coupleCode)") {
                bigLabel("SHARE CODE", color: Theme.partner)
            }
            HStack(spacing: 10) {
                ProgressView()
                Text("Waiting for your partner to join…").foregroundColor(.secondary)
            }
        }
    }

    private var demoButton: some View {
        Button("Just looking? Try the demo") { appState.useDemoMode() }
            .font(.footnote)
            .foregroundColor(.secondary)
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private func run(_ work: @escaping () async -> Void) {
        focused = nil
        busy = true
        appState.lastBannerMessage = nil
        Task {
            await work()
            busy = false
        }
    }

    private func sectionHeader(_ text: String) -> some View {
        Text(text).font(.caption.weight(.heavy)).foregroundColor(.secondary).padding(.top, 6)
    }

    private func field<Content: View>(title: String, @ViewBuilder _ content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.caption.weight(.heavy)).foregroundColor(Theme.accent)
            content()
                .padding(12)
                .background(Color.white.opacity(0.08))
                .overlay(Rectangle().stroke(Color.white.opacity(0.15)))
        }
    }

    private func bigLabel(_ text: String, color: Color) -> some View {
        Text(text)
            .font(Theme.display(24))
            .foregroundColor(.black)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 12)
            .background(Parallelogram().fill(color))
    }
}
