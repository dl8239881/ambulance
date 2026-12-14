import SwiftUI

struct BrandBar: View {
    var body: some View {
        HStack(spacing: 8) {
            ZStack {
                Circle().fill(Color.white.opacity(0.08))
                Text("M")
                    .font(.system(size: 14, weight: .heavy, design: .rounded))
            }
            .frame(width: 28, height: 28)
            .overlay(Circle().stroke(Color.white.opacity(0.2), lineWidth: 1))
            Text("MOTOSOL")
                .font(.system(size: 10, weight: .semibold))
                .tracking(1.1)
                .foregroundColor(ConsoleColor.muted)
            Circle().fill(ConsoleColor.muted).frame(width: 3, height: 3)
            Text("PSCORE EMS CAD")
                .font(.system(size: 11, weight: .heavy))
                .tracking(0.8)
            Spacer(minLength: 4)
            Text("STJ GERO")
                .font(.system(size: 10, weight: .bold))
                .padding(.horizontal, 8)
                .padding(.vertical, 5)
                .background(Capsule().fill(ConsoleColor.ok.opacity(0.2)))
                .foregroundColor(ConsoleColor.ok)
            HStack(spacing: 4) {
                Image(systemName: "lock.fill").font(.system(size: 9, weight: .bold))
                Text("AES-256").font(.system(size: 10, weight: .bold))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 5)
            .background(Capsule().fill(ConsoleColor.amber.opacity(0.18)))
            .foregroundColor(ConsoleColor.amber)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }
}

struct DispatchHome: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        let critical = open.filter { $0.priority == .p1 || $0.emergency == true }.count
        let active = open.filter { $0.status != .pending }.count
        let available = game.state.vehicles.filter { $0.status == .available }.count
        VStack(spacing: 0) {
            BrandBar()
            HStack {
                stat("\(critical)", "Incidents", ConsoleColor.danger)
                stat("\(available)", "Available", ConsoleColor.ok)
                stat("\(active)", "Active", ConsoleColor.amber)
                stat("\(open.count)", "Calls", .white)
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 6)
            HStack(spacing: 8) {
                chip("Critical", ConsoleColor.danger)
                chip("Non-critical", ConsoleColor.ok)
                Text("Live")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(ConsoleColor.muted)
                Spacer()
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(open.count) incidents")
                        .font(.system(size: 12, weight: .semibold))
                    Text("Last refreshed: \(GameClock.text(game.state.simSeconds).prefix(5))")
                        .font(.system(size: 10))
                        .foregroundColor(ConsoleColor.muted)
                }
            }
            .padding(.horizontal, 12)
            .padding(.bottom, 8)
            CallQueueStrip()
            ZStack(alignment: .topLeading) {
                MapBoard()
                VStack {
                    HStack(spacing: 6) {
                        ForEach(MapFocus.allCases) { focus in
                            Button(focus.label) { game.mapFocus = focus; game.poke() }
                                .font(.system(size: 12, weight: .semibold))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(game.mapFocus == focus ? ConsoleColor.danger.opacity(0.85) : Color.black.opacity(0.55)))
                                .overlay(Capsule().stroke(Color.white.opacity(0.12)))
                        }
                    }
                    .padding(8)
                    Spacer()
                }
                VStack(spacing: 8) {
                    zoomButton("plus.magnifyingglass") { game.zoom(by: 0.55) }
                    zoomButton("minus.magnifyingglass") { game.zoom(by: 1.7) }
                    zoomButton("location.fill") { game.zoom(by: 1); game.cameraCenter = game.state.place?.coordinate ?? Geraldton.coordinate; game.cameraToken += 1; game.poke() }
                }
                .padding(10)
                .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.black.opacity(0.55)))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                .padding(8)
            }
            .frame(height: 250)
            .clipShape(RoundedRectangle(cornerRadius: 8))
            .padding(.horizontal, 8)
            ScrollView {
                VStack(spacing: 10) {
                    ForEach(open) { call in
                        Button {
                            game.selectCall(call.id)
                            game.detailOpen = true
                        } label: {
                            IncidentRow(call: call, assigned: game.state.vehicles.filter { $0.incidentId == call.id }.count)
                        }
                        .buttonStyle(.plain)
                    }
                    Button("New incident") { game.createOpen = true }
                        .font(.system(size: 15, weight: .bold))
                        .frame(maxWidth: .infinity, minHeight: 44)
                        .background(Capsule().fill(ConsoleColor.amber))
                        .foregroundColor(.black)
                        .padding(.top, 4)
                }
                .padding(12)
                .padding(.bottom, 88)
            }
        }
    }

    private func stat(_ value: String, _ label: String, _ tint: Color) -> some View {
        VStack(spacing: 2) {
            Text(value).font(.system(size: 28, weight: .bold, design: .rounded)).foregroundColor(tint)
            Text(label.uppercased()).font(.system(size: 10, weight: .semibold)).tracking(0.6).foregroundColor(ConsoleColor.muted)
        }
        .frame(maxWidth: .infinity)
    }

    private func chip(_ title: String, _ tint: Color) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .bold))
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .background(Capsule().fill(tint.opacity(0.18)))
            .foregroundColor(tint)
    }

    private func zoomButton(_ symbol: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 16, weight: .semibold))
                .frame(width: 36, height: 36)
                .foregroundColor(.white)
        }
        .buttonStyle(.plain)
    }
}

struct IncidentRow: View {
    var call: Incident
    var assigned: Int

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(call.number)
                    .font(.system(size: 12, weight: .bold, design: .monospaced))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                Spacer()
                Text(EMSCopy.priorityName(call.priority, emergency: call.emergency == true).uppercased())
                    .font(.system(size: 10, weight: .heavy))
                    .padding(.horizontal, 8)
                    .padding(.vertical, 4)
                    .background(Capsule().fill(EMSCopy.priorityTint(call.priority, emergency: call.emergency == true).opacity(0.2)))
                    .foregroundColor(EMSCopy.priorityTint(call.priority, emergency: call.emergency == true))
            }
            Text(call.type).font(.system(size: 18, weight: .bold))
            Text(call.transcript).font(.system(size: 13)).foregroundColor(ConsoleColor.muted).lineLimit(1)
            HStack(spacing: 6) {
                Image(systemName: "mappin").font(.system(size: 11)).foregroundColor(ConsoleColor.amber)
                Text(call.address).font(.system(size: 13)).lineLimit(1)
            }
            HStack {
                Image(systemName: "clock").font(.system(size: 11)).foregroundColor(ConsoleColor.muted)
                Text(GameClock.meridian(call.openedAt)).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                Spacer()
                Text("\(max(assigned, call.unitId == nil ? 0 : 1)) unit(s) assigned")
                    .font(.system(size: 12))
                    .foregroundColor(ConsoleColor.muted)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .commandCard()
    }
}

struct RadioLogScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Radio Log")
                .font(.system(size: 34, weight: .bold))
                .padding(.horizontal, 16)
                .padding(.top, 8)
            Text("Radio Log — \(game.state.radio.count) transmissions · Auto-logged · Permanent record")
                .font(.system(size: 13, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(ConsoleColor.amber)
                .padding(.horizontal, 12)
            HStack(spacing: 12) {
                PTTButton()
                PanicButton()
                Spacer()
            }
            .padding(.horizontal, 16)
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    ForEach(game.state.radio) { line in
                        let parts = RadioVoice.split(line.text)
                        HStack(alignment: .top, spacing: 8) {
                            Text(GameClock.text(line.time))
                                .font(.system(size: 12, weight: .medium, design: .monospaced))
                                .foregroundColor(ConsoleColor.muted)
                                .frame(width: 72, alignment: .leading)
                            Text(parts.sender)
                                .font(.system(size: 13, weight: .heavy, design: .monospaced))
                                .foregroundColor(ConsoleColor.danger)
                                .frame(width: 78, alignment: .leading)
                            Text(parts.body)
                                .font(.system(size: 14))
                                .lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
                .padding(16)
                .padding(.bottom, 88)
            }
        }
    }
}

enum RadioVoice {
    static func split(_ text: String) -> (sender: String, body: String) {
        let trimmed = text.trimmingCharacters(in: .whitespaces)
        let tokens = ["DISPATCH", "STJ"]
        for token in tokens {
            if trimmed.uppercased().hasPrefix(token) {
                let rest = trimmed.dropFirst(token.count).trimmingCharacters(in: .whitespaces)
                let head = rest.split(separator: " ", maxSplits: 1)
                if token != "DISPATCH", let first = head.first, Int(first) != nil {
                    let body = head.count > 1 ? String(head[1]) : ""
                    return ("\(token) \(first)", body.isEmpty ? rest : body)
                }
                return (token, rest.isEmpty ? trimmed : String(rest))
            }
        }
        if let range = trimmed.range(of: "MEDIC ") {
            let after = trimmed[range.upperBound...]
            let number = after.split(separator: " ").first.map(String.init) ?? "31"
            return ("STJ \(number)", trimmed)
        }
        return ("DISPATCH", trimmed)
    }
}

struct SearchScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var query = ""
    @State private var filter = "All"

    private let filters = ["All", "Patients", "Hospitals", "Fleet"]

    var body: some View {
        let rows = filtered
        VStack(alignment: .leading, spacing: 10) {
            Text("Search")
                .font(.system(size: 34, weight: .bold))
                .padding(.horizontal, 16)
                .padding(.top, 8)
            Text("Patient & Hospital Registry")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(ConsoleColor.amber)
                .padding(.horizontal, 12)
            TextField("Search person, vehicle rego, licence, or landmark", text: $query)
                .padding(12)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color.white.opacity(0.06)))
                .padding(.horizontal, 12)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(filters, id: \.self) { item in
                        Button(item) { filter = item }
                            .font(.system(size: 13, weight: .semibold))
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .background(Capsule().fill(filter == item ? ConsoleColor.danger : Color.white.opacity(0.06)))
                    }
                }
                .padding(.horizontal, 12)
            }
            Text("REGISTRY — \(rows.count)")
                .font(.system(size: 12, weight: .heavy))
                .tracking(0.8)
                .foregroundColor(ConsoleColor.muted)
                .padding(.horizontal, 16)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(rows.prefix(80)) { row in
                        HStack(spacing: 10) {
                            Text(String(row.name.prefix(1)))
                                .font(.system(size: 16, weight: .bold))
                                .frame(width: 36, height: 36)
                                .background(Circle().fill(avatar(row.tint)))
                            VStack(alignment: .leading, spacing: 2) {
                                Text(row.name).font(.system(size: 16, weight: .semibold))
                                Text(row.detail).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(1)
                            }
                            Spacer()
                            Text(row.kind)
                                .font(.system(size: 12, weight: .bold))
                                .foregroundColor(avatar(row.tint))
                        }
                        .padding(10)
                        .commandCard()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 88)
            }
        }
        .onAppear { game.loadRegistryIfNeeded() }
    }

    private var filtered: [RegistryRecord] {
        game.registry.filter { row in
            let kindOK: Bool
            switch filter {
            case "Patients": kindOK = row.kind == "Patient"
            case "Hospitals": kindOK = row.kind == "Hospital"
            case "Fleet": kindOK = row.kind == "Fleet"
            default: kindOK = true
            }
            let text = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let textOK = text.isEmpty || row.name.lowercased().contains(text) || row.detail.lowercased().contains(text)
            return kindOK && textOK
        }
    }

    private func avatar(_ index: Int) -> Color {
        let colors: [Color] = [ConsoleColor.amber, ConsoleColor.unitBlue, ConsoleColor.ok, ConsoleColor.danger, Color(red: 0.7, green: 0.45, blue: 1)]
        return colors[abs(index) % colors.count].opacity(0.85)
    }
}

struct ReportsScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let rows = game.state.incidents
        VStack(alignment: .leading, spacing: 10) {
            Text("Reports")
                .font(.system(size: 34, weight: .bold))
                .padding(.horizontal, 16)
                .padding(.top, 8)
            Text("Event Reporting — Create reports and log incidents")
                .font(.system(size: 14, weight: .semibold))
                .foregroundColor(.black)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(12)
                .background(ConsoleColor.amber)
                .padding(.horizontal, 12)
            Text("QUICK ACTIONS")
                .font(.system(size: 12, weight: .heavy))
                .tracking(0.8)
                .foregroundColor(ConsoleColor.muted)
                .padding(.horizontal, 16)
            HStack(spacing: 8) {
                action("staroflife.fill", "Incident") { game.createOpen = true }
                action("waveform.path.ecg", "Care record") { openFirst() }
                action("cross.case.fill", "Transport") { transportFirst() }
                action("exclamationmark.triangle.fill", "Triage") { openFirst() }
            }
            .padding(.horizontal, 12)
            Text("RECENT ACTIVITY")
                .font(.system(size: 12, weight: .heavy))
                .tracking(0.8)
                .foregroundColor(ConsoleColor.muted)
                .padding(.horizontal, 16)
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(rows.prefix(30)) { call in
                        Button {
                            game.selectCall(call.id)
                            game.detailOpen = true
                        } label: {
                            HStack {
                                Circle().fill(EMSCopy.priorityTint(call.priority, emergency: call.emergency == true)).frame(width: 10, height: 10)
                                VStack(alignment: .leading) {
                                    Text(call.type).font(.system(size: 16, weight: .semibold))
                                    Text(GameClock.meridian(call.openedAt)).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                                }
                                Spacer()
                                Text(call.status == .pending ? "Pending" : "Dispatched")
                                    .font(.system(size: 11, weight: .bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Capsule().fill(ConsoleColor.danger.opacity(0.2)))
                                    .foregroundColor(ConsoleColor.danger)
                            }
                            .padding(12)
                            .commandCard()
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 88)
            }
        }
    }

    private func action(_ symbol: String, _ title: String, run: @escaping () -> Void) -> some View {
        Button(action: run) {
            VStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 20, weight: .semibold)).foregroundColor(ConsoleColor.amber)
                Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(1)
            }
            .frame(maxWidth: .infinity, minHeight: 74)
            .commandCard()
        }
        .buttonStyle(.plain)
    }

    private func openFirst() {
        if let call = game.state.incidents.first(where: { $0.status.isOpen }) {
            game.selectCall(call.id)
            game.detailOpen = true
        } else {
            game.createOpen = true
        }
    }

    private func transportFirst() {
        if let call = game.state.incidents.first(where: { $0.status == .onscene }) {
            game.chooseTransport(call: call.id, yes: true)
        } else {
            openFirst()
        }
    }
}

enum ToolRoute: Hashable {
    case settings, protocols, staff, budget, coroner, manager, roster, monitor, crew
}

struct ToolsScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Text("PSCore EMS Tools")
                            .font(.system(size: 32, weight: .bold))
                        Spacer()
                        Image(systemName: "lock.fill").foregroundColor(ConsoleColor.amber)
                    }
                    Text("Your role determines which modules are available on this terminal.")
                        .foregroundColor(ConsoleColor.muted)
                    ForEach(DeskRole.allCases) { role in
                        Button { game.deskRole = role; game.poke() } label: {
                            HStack(spacing: 12) {
                                Image(systemName: role.symbol)
                                    .frame(width: 36, height: 36)
                                    .background(Circle().fill(role.tint.opacity(0.2)))
                                    .foregroundColor(role.tint)
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(role.title).font(.system(size: 16, weight: .bold))
                                    Text(role.detail).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(2)
                                }
                                Spacer()
                                Image(systemName: game.deskRole == role ? "largecircle.fill.circle" : "circle")
                                    .foregroundColor(game.deskRole == role ? ConsoleColor.amber : ConsoleColor.muted)
                            }
                            .padding(12)
                            .commandCard()
                        }
                        .buttonStyle(.plain)
                    }
                    Text("Modules available  21")
                        .font(.system(size: 15, weight: .bold))
                        .foregroundColor(ConsoleColor.danger)
                    Text("SETTINGS")
                        .font(.system(size: 12, weight: .heavy))
                        .tracking(0.8)
                        .foregroundColor(ConsoleColor.muted)
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text("Generate Speed")
                            Spacer()
                            Text("\(Int(game.generateSeconds))s").foregroundColor(ConsoleColor.amber)
                        }
                        Slider(value: Binding(get: { game.generateSeconds }, set: { game.generateSeconds = $0; game.poke() }), in: 1...15, step: 1).tint(ConsoleColor.amber)
                        Toggle("System Notifications", isOn: Binding(
                            get: { game.alertsOn },
                            set: { on in
                                if on { game.enableAlerts() } else { game.alertsOn = false; game.poke() }
                            }
                        )).tint(ConsoleColor.amber)
                        Text("Region").font(.system(size: 13, weight: .semibold)).foregroundColor(ConsoleColor.muted)
                        HStack {
                            ForEach(ServiceRegion.allCases) { region in
                                Button(region.label) { game.setRegion(region) }
                                    .font(.system(size: 11, weight: .bold))
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 6)
                                    .background(Capsule().fill(game.region == region ? region.tint.opacity(0.3) : Color.white.opacity(0.05)))
                            }
                        }
                        NavigationLink(value: ToolRoute.settings) {
                            HStack {
                                Image(systemName: "paintpalette.fill").foregroundColor(ConsoleColor.amber)
                                Text("Appearance")
                                Spacer()
                                Text("\(EMSCopy.themes[game.themeIndex % EMSCopy.themes.count]) · 75 themes")
                                    .font(.system(size: 12))
                                    .foregroundColor(ConsoleColor.muted)
                                    .lineLimit(1)
                            }
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(12)
                    .commandCard()
                    NavigationLink(value: ToolRoute.protocols) {
                        HStack {
                            Image(systemName: "books.vertical.fill").foregroundColor(ConsoleColor.danger)
                            Text("Protocol Library").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.staff) {
                        HStack {
                            Image(systemName: "person.2.fill").foregroundColor(ConsoleColor.amber)
                            Text("Staff").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.budget) {
                        HStack {
                            Image(systemName: "dollarsign.circle.fill").foregroundColor(ConsoleColor.ok)
                            Text("Fleet & buildings").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.manager) {
                        HStack {
                            Image(systemName: "person.crop.circle.badge.checkmark").foregroundColor(ConsoleColor.amber)
                            Text("Operations manager").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.roster) {
                        HStack {
                            Image(systemName: "calendar").foregroundColor(ConsoleColor.amber)
                            Text("Roster").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.monitor) {
                        HStack {
                            Image(systemName: "heart.text.square").foregroundColor(ConsoleColor.ok)
                            Text("Monitoring").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.crew) {
                        HStack {
                            Image(systemName: "person.3.fill").foregroundColor(ConsoleColor.amber)
                            Text("Crew board").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.coroner) {
                        HStack {
                            Image(systemName: "doc.text.fill").foregroundColor(ConsoleColor.muted)
                            Text("Coroner").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                    NavigationLink(value: ToolRoute.settings) {
                        HStack {
                            Image(systemName: "gearshape.fill").foregroundColor(ConsoleColor.amber)
                            Text("Settings").font(.system(size: 16, weight: .semibold))
                            Spacer()
                            Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                        }
                        .padding(12)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
                }
                .padding(16)
                .padding(.bottom, 96)
            }
            .navigationDestination(for: ToolRoute.self) { route in
                switch route {
                case .settings: SettingsScreen()
                case .protocols: ProtocolScreen()
                case .staff: StaffScreen()
                case .budget: BudgetScreen()
                case .coroner: CoronerScreen()
                case .manager: ManagerScreen()
                case .roster: RosterScreen()
                case .monitor: MonitorScreen()
                case .crew: CrewPanel()
                }
            }
        }
    }
}

struct SettingsScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var confirmNewShift = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("SERVICE AREA")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(0.8)
                    .foregroundColor(ConsoleColor.muted)
                VStack(spacing: 0) {
                    regionRow("mappin.and.ellipse", "Service Region", "Western Australia", ConsoleColor.amber) {
                        game.cameraCenter = Geraldton.coordinate
                        game.cameraMeters = 9000
                        game.cameraToken += 1
                        if !game.state.started { game.quick("Geraldton, Western Australia") }
                        game.poke()
                    }
                    regionRow("cross.case.fill", "Ambulance", "St John WA", ConsoleColor.ok) { game.setRegion(.geraldton) }
                    regionRow("mappin.and.ellipse", "Desk", game.region.label, ConsoleColor.amber) { game.setRegion(game.region == .geraldton && game.state.midwestOpen ? .midwest : .geraldton) }
                }
                .commandCard()
                Text("Changing region recenters the map and rebuilds local facilities.")
                    .font(.system(size: 13))
                    .foregroundColor(ConsoleColor.muted)
                section("AUDIO")
                VStack {
                    Toggle("Enable Sounds", isOn: Binding(get: { game.soundOn }, set: { _ in game.toggleSound() })).tint(ConsoleColor.amber)
                    Toggle("Incident alert sounds", isOn: Binding(get: { game.alertSounds }, set: { game.alertSounds = $0; game.poke() })).tint(ConsoleColor.amber)
                }
                .padding(12)
                .commandCard()
                section("NOTIFICATIONS")
                VStack {
                    Toggle("Push notifications", isOn: Binding(
                        get: { game.alertsOn },
                        set: { on in if on { game.enableAlerts() } else { game.alertsOn = false; game.poke() } }
                    )).tint(ConsoleColor.amber)
                    Toggle("Auto-archive resolved incidents", isOn: Binding(get: { game.autoArchive }, set: { game.autoArchive = $0; game.poke() })).tint(ConsoleColor.amber)
                }
                .padding(12)
                .commandCard()
                section("OPERATIONS")
                VStack(alignment: .leading, spacing: 8) {
                    Text("Next grant \(game.fundingCountdown). Consoles \(game.state.consoleSeats). Balance \(GameClock.money(game.state.money)).")
                        .foregroundColor(ConsoleColor.muted)
                    HStack {
                        speed(0, "Pause")
                        speed(1, "1×")
                        speed(2, "2×")
                        speed(4, "4×")
                    }
                    HStack {
                        Button("Save") { game.save() }.buttonStyle(.bordered).tint(ConsoleColor.amber)
                        Button("Load") { _ = game.load() }.buttonStyle(.bordered).tint(ConsoleColor.amber)
                        Button("New shift") { confirmNewShift = true }.buttonStyle(.bordered).tint(ConsoleColor.danger)
                            .confirmationDialog("Start a new shift? The saved shift on this device is replaced.", isPresented: $confirmNewShift, titleVisibility: .visible) {
                                Button("New shift", role: .destructive) { game.newGame() }
                                Button("Cancel", role: .cancel) {}
                            }
                        Button(game.carMode ? "Close board" : "Vehicle display") { game.toggleCar() }.buttonStyle(.bordered).tint(ConsoleColor.amber)
                    }
                    Picker("Map", selection: Binding(get: { game.mapStyle }, set: { game.setMapStyle($0) })) {
                        ForEach(BoardMapStyle.allCases) { style in Text(style.label).tag(style) }
                    }
                    .pickerStyle(.segmented)
                    Button(ThemeCatalog.palette(for: game.themeIndex).name) {
                        game.setTheme((game.themeIndex + 1) % 75)
                    }
                    .buttonStyle(.bordered)
                    .tint(ConsoleColor.amber)
                }
                .padding(12)
                .commandCard()
            }
            .padding(16)
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func section(_ title: String) -> some View {
        Text(title)
            .font(.system(size: 12, weight: .heavy))
            .tracking(0.8)
            .foregroundColor(ConsoleColor.muted)
    }

    private func regionRow(_ symbol: String, _ title: String, _ value: String, _ tint: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack {
                Image(systemName: symbol).foregroundColor(tint).frame(width: 24)
                Text(title)
                Spacer()
                Text(value).foregroundColor(ConsoleColor.amber)
                Image(systemName: "chevron.right").font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 12)
        }
        .buttonStyle(.plain)
    }

    private func speed(_ value: Int, _ title: String) -> some View {
        Button(title) { game.setSpeed(value) }
            .font(.system(size: 13, weight: .bold))
            .frame(maxWidth: .infinity, minHeight: 36)
            .background(Capsule().fill(game.state.speed == value ? ConsoleColor.amber : Color.white.opacity(0.06)))
            .foregroundColor(game.state.speed == value ? .black : .white)
    }
}

struct ProtocolScreen: View {
    @State private var filter = "All"
    private let filters = ["All", "Cardiac", "Respiratory", "Medical", "Trauma", "Obstetric", "Mental health"]

    var body: some View {
        let rows = ProtocolLibrary.entries.filter { filter == "All" || $0.category == filter }
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Protocol Library")
                    .font(.system(size: 34, weight: .bold))
                    .foregroundColor(.white.opacity(0.12))
                Text("PROTOCOL REFERENCE")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(0.8)
                    .foregroundColor(ConsoleColor.danger)
                HStack {
                    tile("\(ProtocolLibrary.entries.count)", "PROTOCOLS")
                    tile("\(ProtocolLibrary.categories)", "CATEGORIES")
                    tile("\(ProtocolLibrary.pathways)", "CARE PATHS")
                }
                Text("FILTER")
                    .font(.system(size: 12, weight: .heavy))
                    .tracking(0.8)
                    .foregroundColor(ConsoleColor.muted)
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(filters, id: \.self) { item in
                            Button(item) { filter = item }
                                .font(.system(size: 13, weight: .semibold))
                                .padding(.horizontal, 12)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(filter == item ? Color(red: 0.95, green: 0.35, blue: 0.5) : Color.white.opacity(0.06)))
                        }
                    }
                }
                ForEach(rows) { item in
                    HStack(spacing: 10) {
                        Image(systemName: item.symbol)
                            .frame(width: 36, height: 36)
                            .background(RoundedRectangle(cornerRadius: 8).fill(item.tint.opacity(0.2)))
                            .foregroundColor(item.tint)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.name).font(.system(size: 16, weight: .bold))
                            Text(item.summary).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(2)
                        }
                        Spacer()
                        Image(systemName: "chevron.right").foregroundColor(ConsoleColor.muted)
                    }
                    .padding(12)
                    .commandCard()
                }
            }
            .padding(16)
        }
        .navigationTitle("Protocol Library")
        .navigationBarTitleDisplayMode(.inline)
    }

    private func tile(_ value: String, _ label: String) -> some View {
        VStack(spacing: 4) {
            Text(value).font(.system(size: 28, weight: .bold)).foregroundColor(ConsoleColor.danger)
            Text(label).font(.system(size: 10, weight: .heavy)).foregroundColor(ConsoleColor.muted)
        }
        .frame(maxWidth: .infinity, minHeight: 72)
        .commandCard()
    }
}

struct CreateIncidentSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    @State private var title = ""
    @State private var address = ""
    @State private var type = "Chest pain"
    @State private var priority = Priority.p2
    @State private var emergency = false
    @State private var details = ""

    private let types = ["Chest pain", "Breathing problem", "Collapse", "Road crash", "Seizure", "Fall with injury", "Welfare check", "Lift assist"]

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Button("Cancel") { dismiss() }
                    .font(.system(size: 16, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                    .foregroundColor(ConsoleColor.amber)
                Spacer()
                Text("New Incident").font(.system(size: 17, weight: .bold))
                Spacer()
                Button("Create") { submit() }
                    .font(.system(size: 16, weight: .semibold))
                    .padding(.horizontal, 14)
                    .padding(.vertical, 8)
                    .background(Capsule().fill(Color.white.opacity(0.08)))
                    .foregroundColor(ConsoleColor.amber)
            }
            .padding()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    HStack {
                        Image(systemName: "mappin.circle.fill").foregroundColor(ConsoleColor.amber)
                        VStack(alignment: .leading) {
                            Text("Create Incident").font(.system(size: 20, weight: .bold))
                            Text(String(format: "%.4f, %.4f", game.cameraCenter?.latitude ?? Geraldton.coordinate.latitude, game.cameraCenter?.longitude ?? Geraldton.coordinate.longitude))
                                .font(.system(size: 12))
                                .foregroundColor(ConsoleColor.muted)
                        }
                    }
                    Rectangle().fill(ConsoleColor.amber).frame(height: 2)
                    VStack(alignment: .leading, spacing: 8) {
                        field("TITLE", "Incident title", $title)
                        field("ADDRESS", "Street / landmark", $address)
                    }
                    .padding(12)
                    .goldRule()
                    .commandCard()
                    Text("INCIDENT TYPE")
                        .font(.system(size: 12, weight: .heavy))
                        .tracking(0.8)
                        .foregroundColor(ConsoleColor.danger)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            ForEach(types, id: \.self) { item in
                                Button(item) { type = item; if title.isEmpty { title = item } }
                                    .font(.system(size: 14, weight: .semibold))
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 8)
                                    .background(Capsule().fill(type == item ? Color.white.opacity(0.14) : Color.white.opacity(0.06)))
                                    .overlay(Capsule().stroke(type == item ? ConsoleColor.amber : Color.clear))
                            }
                        }
                    }
                    Text("PRIORITY")
                        .font(.system(size: 12, weight: .heavy))
                        .tracking(0.8)
                        .foregroundColor(ConsoleColor.danger)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack {
                            priorityChip("Priority 2", .p3, false, filled: false)
                            priorityChip("Priority 1", .p2, false, filled: true)
                            priorityChip("Critical", .p1, false, filled: false)
                            priorityChip("Emergency", .p1, true, filled: false)
                        }
                    }
                    Text("DETAILS")
                        .font(.system(size: 12, weight: .heavy))
                        .foregroundColor(ConsoleColor.muted)
                    TextField("Optional description", text: $details, axis: .vertical)
                        .lineLimit(3...6)
                        .padding(10)
                        .background(RoundedRectangle(cornerRadius: 10).fill(Color.white.opacity(0.05)))
                    Text("Nearest available crew will be offered this incident.")
                        .font(.system(size: 13))
                        .foregroundColor(ConsoleColor.muted)
                }
                .padding(16)
            }
        }
        .background(ConsoleColor.bg)
    }

    private func field(_ label: String, _ prompt: String, _ text: Binding<String>) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label).font(.system(size: 11, weight: .heavy)).tracking(0.8).foregroundColor(ConsoleColor.muted)
            TextField(prompt, text: text)
            Rectangle().fill(Color.white.opacity(0.12)).frame(height: 1)
        }
    }

    private func priorityChip(_ name: String, _ value: Priority, _ isEmergency: Bool, filled: Bool) -> some View {
        let on = emergency == isEmergency && priority == value && (isEmergency || emergency == false)
        return Button(name) {
            priority = value
            emergency = isEmergency
        }
        .font(.system(size: 14, weight: .bold))
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(Capsule().fill(on && (filled || isEmergency || value == .p1) ? (value == .p2 && !isEmergency ? ConsoleColor.amber : ConsoleColor.danger.opacity(0.85)) : Color.white.opacity(0.06)))
        .foregroundColor(on && value == .p2 && !isEmergency ? .black : .white)
        .overlay(Capsule().stroke(on ? ConsoleColor.amber : Color.white.opacity(0.08)))
    }

    private func submit() {
        game.createDeskIncident(title: title.isEmpty ? type : title, address: address, type: type, priority: priority, emergency: emergency, details: details)
        dismiss()
    }
}

struct IncidentDetailSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss
    let callId: String

    var body: some View {
        Group {
            if let call = game.state.incidents.first(where: { $0.id == callId }) {
                let assigned = game.state.vehicles.filter { $0.incidentId == call.id }
                ScrollView {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack {
                            Spacer()
                            Button("Done") { dismiss() }
                                .font(.system(size: 16, weight: .bold))
                                .padding(.horizontal, 16)
                                .padding(.vertical, 8)
                                .background(Capsule().fill(Color.white.opacity(0.08)))
                                .foregroundColor(ConsoleColor.amber)
                        }
                        Text("Incident")
                            .font(.system(size: 40, weight: .bold))
                            .foregroundColor(.white.opacity(0.08))
                        VStack(spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 28))
                                .foregroundColor(ConsoleColor.amber)
                                .frame(width: 54, height: 54)
                                .background(Circle().fill(ConsoleColor.amber.opacity(0.15)))
                            Text(call.type).font(.system(size: 22, weight: .bold)).multilineTextAlignment(.center)
                            Text(call.number)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .padding(.horizontal, 10)
                                .padding(.vertical, 4)
                                .background(Capsule().fill(Color.white.opacity(0.08)))
                            HStack {
                                Text(EMSCopy.priorityName(call.priority, emergency: call.emergency == true))
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(EMSCopy.priorityTint(call.priority, emergency: call.emergency == true).opacity(0.2)))
                                    .foregroundColor(EMSCopy.priorityTint(call.priority, emergency: call.emergency == true))
                                Text(call.status.label)
                                    .font(.system(size: 12, weight: .bold))
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .background(Capsule().fill(ConsoleColor.danger.opacity(0.2)))
                                    .foregroundColor(ConsoleColor.danger)
                            }
                        }
                        .frame(maxWidth: .infinity)
                        .padding(16)
                        .goldRule()
                        .commandCard()
                        VStack(spacing: 0) {
                            row("INCIDENT #", call.number)
                            row("CALL TYPE", call.type)
                            row("PROTOCOL", EMSCopy.pathway(call.type))
                            row("PATIENTS", "\(call.patientCount)")
                            row("COMPLAINT", call.complaint ?? call.transcript)
                            row("TRIAGE", EMSCopy.priorityName(call.priority, emergency: call.emergency == true))
                            row("HOSPITAL", call.hospitalName ?? "Not chosen")
                            row("CREWS", assigned.map(\.callsign).joined(separator: ", ").isEmpty ? "None" : assigned.map(\.callsign).joined(separator: ", "))
                            row("CORONER", call.reportableDeath == true ? "Reportable" : (call.deceased ? "Doctor to certify" : "—"))
                            row("ADDRESS", call.address)
                            row("TIME", GameClock.meridian(call.openedAt))
                            row("STATUS", call.status.label)
                        }
                        .padding(.vertical, 6)
                        .goldRule()
                        .commandCard()
                        if call.status == .pending {
                            let unit = game.state.vehicles.first { $0.id == game.selectedUnitId && $0.status == .available } ?? game.recommendUnit(for: call.id)
                            if let unit {
                                Button("Assign \(unit.callsign)") {
                                    game.assign(call: call.id, unit: unit.id, code: call.priority.rawValue <= 2 ? 1 : 2)
                                }
                                .buttonStyle(.borderedProminent)
                                .tint(ConsoleColor.amber)
                            }
                        }
                        if call.deathSuspected || call.deceased {
                            if call.lifeExtinctAt == nil {
                                Button("Confirm life extinct") { game.confirmLifeExtinct(call.id) }
                                    .buttonStyle(.borderedProminent)
                                    .tint(ConsoleColor.amber)
                            }
                            if call.reportableDeath == true {
                                Button("Notify coroner") { game.notifyCoroner(call.id) }
                                    .buttonStyle(.bordered)
                                    .tint(ConsoleColor.amber)
                            }
                            if let extinct = call.lifeExtinctAt {
                                Text("Life extinct \(GameClock.text(extinct))")
                                    .font(.system(size: 13))
                                    .foregroundColor(ConsoleColor.muted)
                            }
                        }
                        if ClinicalRules.needsPolice(type: call.type) || call.suicidal || call.violent {
                            Button("Request Police Assist") { game.requestPoliceAssist(call.id) }.buttonStyle(.bordered)
                            Button("Stage Nearby") { game.stageNearby(call.id) }.buttonStyle(.bordered)
                            Button("Authorise Sedation") { game.authoriseSedation(call.id) }.buttonStyle(.bordered)
                        }
                        if call.status == .onscene {
                            Button("Transport") { game.chooseTransport(call: call.id, yes: true) }.buttonStyle(.borderedProminent).tint(ConsoleColor.amber)
                            Button("Treat and release") { game.chooseTransport(call: call.id, yes: false) }.buttonStyle(.bordered)
                        }
                        if call.status == .onscene || call.status == .enroute || call.status == .transporting {
                            Button("Stand down") { game.standDown(call: call.id) }
                                .foregroundColor(ConsoleColor.danger)
                            if let unitId = call.unitId {
                                HStack {
                                    Button("Code 1") { game.setCode(unit: unitId, code: 1) }.buttonStyle(.bordered)
                                    Button("Code 2") { game.setCode(unit: unitId, code: 2) }.buttonStyle(.bordered)
                                }
                            }
                        }
                    }
                    .padding(16)
                }
            } else {
                VStack(spacing: 16) {
                    Text("That incident is no longer on the board.")
                        .foregroundColor(ConsoleColor.muted)
                    Button("Done") { dismiss() }
                        .buttonStyle(.borderedProminent)
                        .tint(ConsoleColor.amber)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .background(ConsoleColor.bg)
    }

    private func row(_ label: String, _ value: String) -> some View {
        HStack(alignment: .top) {
            Text(label)
                .font(.system(size: 11, weight: .semibold))
                .foregroundColor(ConsoleColor.muted)
                .frame(width: 120, alignment: .leading)
            Spacer()
            Text(value)
                .font(.system(size: 14, weight: .semibold))
                .multilineTextAlignment(.trailing)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

struct FleetBoard: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        VStack(spacing: 0) {
            UnitList()
            if let id = game.selectedUnitId {
                UnitCard(unitId: id)
            }
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
    }
}

struct CommandTabBar: View {
    @Binding var tab: Desk
    var badge: Int

    private let items: [(Desk, String, String)] = [
        (.dispatch, "Dispatch", "wave.3.right"),
        (.radio, "Radio", "antenna.radiowaves.left.and.right"),
        (.search, "Search", "magnifyingglass"),
        (.reports, "Reports", "doc.text"),
        (.fleet, "Fleet", "cross.case.fill"),
        (.tools, "Tools", "square.grid.2x2.fill")
    ]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items, id: \.0) { item in
                Button {
                    tab = item.0
                    Haptics.selection()
                } label: {
                    VStack(spacing: 2) {
                        ZStack(alignment: .topTrailing) {
                            Image(systemName: item.2).font(.system(size: 16, weight: .semibold))
                            if item.0 == .dispatch && badge > 0 {
                                Text("\(min(badge, 9))")
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundColor(.white)
                                    .padding(3)
                                    .background(Circle().fill(ConsoleColor.danger))
                                    .offset(x: 8, y: -6)
                            }
                        }
                        Text(item.1).font(.system(size: 10, weight: .semibold))
                    }
                    .foregroundColor(tab == item.0 ? .black : ConsoleColor.muted)
                    .frame(maxWidth: .infinity, minHeight: 52)
                    .background(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .fill(tab == item.0 ? ConsoleColor.amber : Color.clear)
                    )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(6)
        .background(
            Capsule().fill(Color(red: 0.07, green: 0.07, blue: 0.08).opacity(0.96))
        )
        .overlay(Capsule().stroke(Color.white.opacity(0.08)))
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }
}
