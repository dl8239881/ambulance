import SwiftUI

struct RootView: View {
    @EnvironmentObject private var game: GameStore
    @State private var tab = Desk.incidents

    var body: some View {
        let _ = game.revision
        ZStack(alignment: .top) {
            ConsoleColor.bg.ignoresSafeArea()
            if game.carMode, game.state.place != nil {
                VehicleDisplay()
            } else if game.state.place == nil {
                StartGate()
            } else {
                VStack(spacing: 0) {
                    CommandBar()
                    Group {
                        switch tab {
                        case .incidents: IncidentDesk()
                        case .units: UnitDesk()
                        case .dispatch: RadioDesk()
                        case .map: MapDesk()
                        case .alerts: AlertsDesk()
                        case .settings: SettingsDesk()
                        }
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    CommandTabBar(tab: $tab)
                }
            }
            if let alert = game.alert, alert.until > Date(), game.state.place != nil, !game.carMode {
                liveAlert(alert)
            }
        }
        .preferredColorScheme(.dark)
    }

    private func liveAlert(_ alert: LiveAlert) -> some View {
        Button {
            tab = .incidents
            if let open = game.state.incidents.first(where: { $0.status.isOpen }) {
                game.selectCall(open.id)
            }
        } label: {
            HStack {
                Circle().fill(ConsoleColor.priority(alert.priority)).frame(width: 10, height: 10)
                VStack(alignment: .leading) {
                    Text(alert.title).font(.system(size: 16, weight: .bold, design: .rounded))
                    Text(alert.body).font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                }
                Spacer()
            }
            .padding(12)
            .commandCard()
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 12)
        .padding(.top, 8)
        .frame(maxWidth: .infinity, alignment: .top)
    }
}

struct StartGate: View {
    @EnvironmentObject private var game: GameStore
    @State private var query = ""

    private let quick = [
        ("Perth, Western Australia", "Perth"),
        ("London, United Kingdom", "London"),
        ("Singapore", "Singapore"),
        ("Toronto, Canada", "Toronto"),
        ("Nairobi, Kenya", "Nairobi")
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                PSWordmark(mark: 72)
                Text("Command center")
                    .font(.system(size: 28, weight: .heavy, design: .rounded))
                Text("A fictional public-safety desk on a real map. Search any town, triage calls, and send crews along real roads.")
                    .foregroundColor(ConsoleColor.muted)
                Text("PSCore EMS is a game. It is not a real emergency service and is not affiliated with any ambulance service, government agency, or equipment manufacturer. Do not use it for an emergency.")
                    .font(.system(size: 13))
                    .foregroundColor(ConsoleColor.muted)
                HStack {
                    TextField("Search a city or town", text: $query)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.search)
                        .padding(12)
                        .background(Color.white.opacity(0.06))
                        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                        .onSubmit { game.search(query) }
                    Button(game.searching || game.loadingPlace ? "Loading…" : "Search") { game.search(query) }
                        .buttonStyle(.borderedProminent)
                        .tint(ConsoleColor.accent)
                        .disabled(game.loadingPlace)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(quick, id: \.1) { item in
                            Button(item.1) { game.quick(item.0) }
                                .buttonStyle(.bordered)
                                .tint(ConsoleColor.accent)
                                .disabled(game.loadingPlace)
                        }
                    }
                }
                ForEach(game.searchHits) { hit in
                    Button { game.choose(hit) } label: {
                        VStack(alignment: .leading) {
                            Text(hit.name).font(.system(size: 16, weight: .semibold, design: .rounded))
                            Text(hit.label).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                }
                if let error = game.loadError {
                    Text(error).foregroundColor(ConsoleColor.danger)
                }
                if let resume = game.bootResume {
                    Button("Resume \(resume.place) · \(resume.clock)") { _ = game.load() }
                        .buttonStyle(.bordered)
                        .tint(ConsoleColor.accent)
                }
            }
            .padding(16)
        }
    }
}
