import SwiftUI

struct CommandBar: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                PSWordmark(mark: 34)
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(GameClock.text(game.state.simSeconds))
                        .font(.system(.body, design: .monospaced))
                        .foregroundColor(ConsoleColor.accent)
                    Text(GameClock.money(game.state.money))
                        .font(.system(size: 13, weight: .semibold, design: .rounded))
                }
            }
            HStack(spacing: 6) {
                speedButton(0, "Pause")
                speedButton(1, "1×")
                speedButton(2, "2×")
                speedButton(4, "4×")
            }
            Text(game.state.place?.name ?? "No city")
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(ConsoleColor.muted)
                .lineLimit(1)
            Text("Game — not a real emergency service, and not affiliated with any provider or manufacturer.")
                .font(.system(size: 10))
                .foregroundColor(ConsoleColor.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(ConsoleColor.bg.opacity(0.96))
        .overlay(Rectangle().frame(height: 1).foregroundColor(ConsoleColor.accent.opacity(0.45)), alignment: .bottom)
    }

    private func speedButton(_ speed: Int, _ title: String) -> some View {
        Button(title) { game.setSpeed(speed) }
            .font(.system(size: 14, weight: .bold, design: .rounded))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(game.state.speed == speed ? ConsoleColor.accent.opacity(0.85) : Color.white.opacity(0.05))
            .foregroundColor(.white)
            .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .stroke(game.state.speed == speed ? Color.white.opacity(0.4) : Color.white.opacity(0.08))
            )
    }
}

struct CommandTabBar: View {
    @Binding var tab: Desk

    private let items: [(Desk, String, String)] = [
        (.incidents, "Incidents", "staroflife.fill"),
        (.units, "Units", "cross.case.fill"),
        (.dispatch, "Dispatch", "antenna.radiowaves.left.and.right"),
        (.map, "Map", "map.fill"),
        (.alerts, "Alerts", "bell.badge.fill"),
        (.settings, "Settings", "gearshape.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { item in
                Button {
                    tab = item.0
                    Haptics.selection()
                } label: {
                    VStack(spacing: 2) {
                        Image(systemName: item.2)
                            .font(.system(size: 16, weight: .semibold))
                        Text(item.1)
                            .font(.system(size: 9, weight: .semibold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                    .foregroundColor(tab == item.0 ? .white : ConsoleColor.muted)
                    .frame(maxWidth: .infinity, minHeight: 48)
                    .background(tab == item.0 ? ConsoleColor.accent.opacity(0.9) : Color.clear)
                    .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.1)
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 6)
        .padding(.bottom, 4)
        .background(ConsoleColor.panel)
        .overlay(Rectangle().frame(height: 1).foregroundColor(Color.white.opacity(0.08)), alignment: .top)
    }
}

struct IncidentDesk: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("INCIDENTS")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(1.2)
                    .foregroundColor(ConsoleColor.accent)
                Spacer()
                Text(String(format: "Next INC-%04d", game.state.incidentCounter + 1))
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(ConsoleColor.muted)
            }
            Button("New incident") { game.createManualIncident() }
                .buttonStyle(.borderedProminent)
                .tint(ConsoleColor.accent)
            if let callId = game.selectedCallId, game.state.incidents.contains(where: { $0.id == callId }) {
                CallCard(callId: callId)
            } else {
                CallList()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct UnitDesk: View {
    @EnvironmentObject private var game: GameStore
    @State private var section = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("UNITS")
                .font(.system(size: 12, weight: .heavy))
                .tracking(1.2)
                .foregroundColor(ConsoleColor.accent)
            Picker("Unit section", selection: $section) {
                Text("Vehicles").tag(0)
                Text("Roster").tag(1)
            }
            .pickerStyle(.segmented)
            if section == 0 {
                if let unitId = game.selectedUnitId, game.state.vehicles.contains(where: { $0.id == unitId }) {
                    UnitCard(unitId: unitId)
                } else {
                    UnitList()
                }
            } else {
                CrewPanel()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct RadioDesk: View {
    @EnvironmentObject private var game: GameStore
    @State private var page = 0
    private let phrases = ["Copy that.", "Priority traffic, hold the air.", "Confirm status.", "Scene is safe, continue."]

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("DISPATCH")
                .font(.system(size: 12, weight: .heavy))
                .tracking(1.2)
                .foregroundColor(ConsoleColor.accent)
            HStack(spacing: 16) {
                PTTButton()
                VStack(alignment: .leading, spacing: 6) {
                    Text(game.pttHeld ? "Carrier open" : "Hold PTT to key")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(ConsoleColor.gloss)
                    Text("Synthesized tones. Not a manufacturer sound.")
                        .font(.system(size: 11))
                        .foregroundColor(ConsoleColor.muted)
                    PanicButton()
                }
                Spacer(minLength: 0)
            }
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(phrases, id: \.self) { phrase in
                        Button(phrase) { game.ptt(phrase) }
                            .buttonStyle(.bordered)
                            .tint(ConsoleColor.accent)
                    }
                }
            }
            Picker("Radio page", selection: $page) {
                Text("Radio log").tag(0)
                Text("Call history").tag(1)
            }
            .pickerStyle(.segmented)
            if page == 0 {
                RadioLog()
            } else {
                CallHistory()
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}

struct PTTButton: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        Text(game.pttHeld ? "ON" : "PTT")
            .font(.system(size: 18, weight: .heavy, design: .rounded))
            .foregroundColor(.white)
            .frame(width: 92, height: 92)
            .background(
                Circle().fill(
                    LinearGradient(
                        colors: game.pttHeld
                            ? [Color.white, ConsoleColor.accent]
                            : [Color.white.opacity(0.2), Color.black.opacity(0.4)],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
            )
            .overlay(Circle().stroke(Color.white.opacity(0.55), lineWidth: 3))
            .shadow(color: ConsoleColor.accent.opacity(game.pttHeld ? 0.9 : 0.35), radius: 12)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in game.pttDown() }
                    .onEnded { _ in game.pttUp(nil) }
            )
            .accessibilityLabel(game.pttHeld ? "Push to talk, transmitting" : "Push to talk")
            .accessibilityAddTraits(.isButton)
    }
}

struct PanicButton: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        Button {
            game.panic()
        } label: {
            Text("PANIC")
                .font(.system(size: 14, weight: .heavy, design: .rounded))
                .tracking(1)
                .foregroundColor(.white)
                .padding(.horizontal, 16)
                .frame(minHeight: 40)
                .background(
                    Capsule().fill(
                        LinearGradient(colors: [Color(red: 1, green: 0.35, blue: 0.4), ConsoleColor.accent], startPoint: .top, endPoint: .bottom)
                    )
                )
                .overlay(Capsule().stroke(Color.white.opacity(0.5), lineWidth: 1))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Panic tone. Fictional game sound.")
    }
}

struct RadioLog: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if game.state.radio.isEmpty {
                    Text("The radio log is empty. Traffic appears here as the shift runs.")
                        .foregroundColor(ConsoleColor.muted)
                }
                ForEach(game.state.radio) { line in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(GameClock.text(line.time))
                            .font(.system(size: 11, design: .monospaced))
                            .foregroundColor(ConsoleColor.accent)
                        Text(line.text)
                            .foregroundColor(color(line.kind))
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
                    .commandCard()
                }
            }
        }
    }

    private func color(_ kind: String) -> Color {
        switch kind {
        case "panic": return ConsoleColor.accent
        case "rx": return ConsoleColor.gloss
        case "ptt": return .white
        default: return ConsoleColor.muted
        }
    }
}

struct CallHistory: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let rows = game.state.incidents.filter { !$0.status.isOpen }
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                if rows.isEmpty {
                    Text("Resolved and archived incidents show up here. The board starts empty.")
                        .foregroundColor(ConsoleColor.muted)
                }
                ForEach(rows) { call in
                    VStack(alignment: .leading, spacing: 4) {
                        HStack {
                            Text(call.priority.short).foregroundColor(ConsoleColor.priority(call.priority))
                            Text("\(call.number) · \(call.type)")
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                            Spacer()
                            Text(call.status.label)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(ConsoleColor.accent)
                        }
                        Text(call.address)
                            .font(.system(size: 12))
                            .foregroundColor(ConsoleColor.muted)
                            .lineLimit(2)
                        if call.status == .closed {
                            Button("Archive") { game.archiveCall(call.id) }
                                .buttonStyle(.bordered)
                                .tint(ConsoleColor.accent)
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .commandCard()
                }
            }
        }
    }
}

struct MapDesk: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ZStack(alignment: .bottom) {
            MapBoard()
            VStack(spacing: 8) {
                livePill
                if let callId = game.selectedCallId, game.state.incidents.contains(where: { $0.id == callId }) {
                    CallCard(callId: callId)
                        .frame(maxHeight: 280)
                        .padding(8)
                        .commandCard()
                } else if let unitId = game.selectedUnitId, game.state.vehicles.contains(where: { $0.id == unitId }) {
                    UnitCard(unitId: unitId)
                        .frame(maxHeight: 280)
                        .padding(8)
                        .commandCard()
                }
            }
            .padding(.horizontal, 10)
            .padding(.bottom, 8)
        }
    }

    private var livePill: some View {
        let top = game.summary()
        return HStack(spacing: 8) {
            Circle().fill(ConsoleColor.accent).frame(width: 8, height: 8)
            Text(top.priority).font(.system(size: 12, weight: .bold)).foregroundColor(ConsoleColor.accent)
            Text(top.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
            Text(top.body).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .commandCard()
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(top.priority). \(top.title). \(top.body)")
    }
}

struct AlertsDesk: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                Text("ALERTS")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(1.2)
                    .foregroundColor(ConsoleColor.accent)
                if let alert = game.alert {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(alert.title).font(.system(size: 16, weight: .bold, design: .rounded))
                        Text(alert.body).foregroundColor(ConsoleColor.muted)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .commandCard()
                } else {
                    Text("No banner up. New calls and the panic tone land here while the game is open.")
                        .foregroundColor(ConsoleColor.muted)
                }
                Text("FEEDS")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(1.2)
                    .foregroundColor(ConsoleColor.muted)
                ForEach(game.feeds) { feed in
                    VStack(alignment: .leading, spacing: 2) {
                        HStack {
                            Text(feed.name).font(.system(size: 15, weight: .semibold, design: .rounded))
                            Spacer()
                            Text(feed.reported, style: .time)
                                .font(.system(size: 12, design: .monospaced))
                                .foregroundColor(ConsoleColor.accent)
                        }
                        Text(feed.detail)
                            .font(.system(size: 12))
                            .foregroundColor(ConsoleColor.muted)
                            .lineLimit(2)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .commandCard()
                }
                Text("CONTACTS")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(1.2)
                    .foregroundColor(ConsoleColor.muted)
                Text("Fictional contacts for this game. They are not real services and cannot be called.")
                    .font(.system(size: 12))
                    .foregroundColor(ConsoleColor.muted)
                ForEach(game.contacts()) { contact in
                    VStack(alignment: .leading, spacing: 2) {
                        Text(contact.name).font(.system(size: 15, weight: .semibold, design: .rounded))
                        Text("\(contact.role) · \(contact.line)")
                            .font(.system(size: 12))
                            .foregroundColor(ConsoleColor.muted)
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .commandCard()
                }
                Button(game.alertsOn ? "Local alerts on" : "Enable local alerts") { game.enableAlerts() }
                    .buttonStyle(.bordered)
                    .tint(ConsoleColor.accent)
                Text("Local alerts are the only notifications this build can raise. Remote push is not connected.")
                    .font(.system(size: 12))
                    .foregroundColor(ConsoleColor.muted)
            }
            .padding(12)
        }
    }
}

struct SettingsDesk: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("SETTINGS")
                .font(.system(size: 12, weight: .heavy))
                .tracking(1.2)
                .foregroundColor(ConsoleColor.accent)
                .padding(.horizontal, 12)
                .padding(.top, 12)
            FleetPanel()
                .padding(.horizontal, 12)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
    }
}
