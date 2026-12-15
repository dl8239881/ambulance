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
        .glassGroup()
        .commandCard()
    }
}

struct DispatchHome: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        NavigationStack {
            List {
                Section {
                    MapBoard()
                        .frame(height: 280)
                        .listRowInsets(EdgeInsets())
                        .overlay(alignment: .topLeading) {
                            Picker("Map", selection: Binding(get: { game.mapFocus }, set: { game.mapFocus = $0; game.poke() })) {
                                ForEach(MapFocus.allCases) { focus in
                                    Text(focus.label).tag(focus)
                                }
                            }
                            .pickerStyle(.segmented)
                            .padding(8)
                        }
                        .overlay(alignment: .bottomTrailing) {
                            VStack(spacing: 8) {
                                Button { game.zoom(by: 0.55) } label: { Image(systemName: "plus.magnifyingglass") }
                                Button { game.zoom(by: 1.7) } label: { Image(systemName: "minus.magnifyingglass") }
                                Button {
                                    game.zoom(by: 1)
                                    game.cameraCenter = game.state.place?.coordinate ?? Geraldton.coordinate
                                    game.cameraToken += 1
                                    game.poke()
                                } label: { Image(systemName: "location.fill") }
                            }
                            .buttonStyle(.bordered)
                            .padding(12)
                        }
                }
                if !game.state.queue.isEmpty {
                    Section("Waiting calls") {
                        ForEach(Array(game.state.queue.reversed())) { call in
                            Button("Answer \(call.type)") {
                                game.answerCall(id: call.id, type: call.type, priority: call.priority, emergency: ClinicalRules.needsPolice(type: call.type), address: call.address)
                            }
                        }
                    }
                }
                Section {
                    ForEach(open) { call in
                        Button {
                            game.selectCall(call.id)
                            game.detailOpen = true
                        } label: {
                            IncidentRow(call: call, assigned: game.state.vehicles.filter { $0.incidentId == call.id }.count)
                        }
                    }
                } header: {
                    Text("Incidents")
                } footer: {
                    Text("MOTOSOL · St John WA · AES-256")
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Dispatch")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New incident", systemImage: "plus") { game.createOpen = true }
                }
            }
        }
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
    @State private var phrase = ""

    var body: some View {
        NavigationStack {
            List(game.state.radio) { line in
                let parts = RadioVoice.split(line.text)
                VStack(alignment: .leading, spacing: 2) {
                    HStack {
                        Text(parts.sender).font(.headline)
                        Spacer()
                        Text(GameClock.text(line.time)).font(.caption).foregroundStyle(.secondary)
                    }
                    Text(parts.body).font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Radio")
            .safeAreaInset(edge: .bottom) {
                VStack(spacing: 8) {
                    TextField("Transmission", text: $phrase)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        PTTButton()
                        Button("Send") {
                            game.ptt(phrase)
                            phrase = ""
                        }
                        .buttonStyle(.borderedProminent)
                        .disabled(phrase.trimmingCharacters(in: .whitespaces).isEmpty)
                        Spacer()
                        PanicButton()
                    }
                }
                .padding()
                .background(.ultraThinMaterial)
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
        return ("DISPATCH", trimmed)
    }
}

struct SearchScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var query = ""
    @State private var filter = "All"
    private let filters = ["All", "Patients", "Hospitals", "Fleet"]

    var body: some View {
        NavigationStack {
            List(Array(filtered.prefix(80))) { row in
                VStack(alignment: .leading, spacing: 2) {
                    Text(row.name).font(.headline)
                    Text(row.detail).font(.subheadline).foregroundStyle(.secondary).lineLimit(2)
                }
            }
            .navigationTitle("Search")
            .searchable(text: $query, prompt: "Patient, hospital, or fleet")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Picker("Kind", selection: $filter) {
                        ForEach(filters, id: \.self) { Text($0) }
                    }
                }
            }
        }
        .onAppear { game.loadRegistryIfNeeded() }
    }

    private var filtered: [RegistryRecord] {
        game.registry.filter { row in
            let kindOK: Bool
            switch filter {
            case "Patients": kindOK = row.kind == "Patient" || row.kind == "Person"
            case "Hospitals": kindOK = row.kind == "Hospital"
            case "Fleet": kindOK = row.kind == "Fleet" || row.kind == "Vehicle"
            default: kindOK = true
            }
            let text = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            return kindOK && (text.isEmpty || row.name.lowercased().contains(text) || row.detail.lowercased().contains(text))
        }
    }
}

struct ReportsScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        NavigationStack {
            List {
                Section("Actions") {
                    Button("New incident", systemImage: "staroflife.fill") { game.createOpen = true }
                    Button("Open current incident", systemImage: "waveform.path.ecg") { openFirst() }
                    Button("Transport", systemImage: "cross.case.fill") { transportFirst() }
                }
                Section("Recent") {
                    ForEach(game.state.incidents.prefix(40)) { call in
                        Button {
                            game.selectCall(call.id)
                            game.detailOpen = true
                        } label: {
                            LabeledContent(call.type, value: call.status.label)
                        }
                    }
                }
            }
            .navigationTitle("Reports")
        }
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
        }
    }
}

enum ToolRoute: Hashable {
    case settings, protocols, staff, budget, coroner, manager, roster, monitor, crew, fleet
}

struct ToolsScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        NavigationStack {
            List {
                Section("Role") {
                    Picker("Desk role", selection: Binding(get: { game.deskRole }, set: { game.deskRole = $0; game.poke() })) {
                        ForEach(DeskRole.allCases) { role in
                            Text(role.title).tag(role)
                        }
                    }
                }
                Section("Modules") {
                    NavigationLink("Staff", value: ToolRoute.staff)
                    NavigationLink("Fleet & buildings", value: ToolRoute.budget)
                    NavigationLink("Fleet board", value: ToolRoute.fleet)
                    NavigationLink("Roster", value: ToolRoute.roster)
                    NavigationLink("Operations manager", value: ToolRoute.manager)
                    NavigationLink("Monitoring", value: ToolRoute.monitor)
                    NavigationLink("Coroner", value: ToolRoute.coroner)
                    NavigationLink("Crew", value: ToolRoute.crew)
                    NavigationLink("Protocols", value: ToolRoute.protocols)
                    NavigationLink("Settings", value: ToolRoute.settings)
                }
                Section("Board") {
                    LabeledContent("Balance", value: GameClock.money(game.state.money))
                    LabeledContent("Next grant", value: game.fundingCountdown)
                    Button("New incident", systemImage: "plus") { game.createOpen = true }
                }
                Section {
                    Text("MOTOSOL · St John WA · AES-256")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Tools")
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
                case .fleet: FleetBoard()
                }
            }
        }
    }
}

struct SettingsScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var confirmNewShift = false

    var body: some View {
        Form {
            Section("Service area") {
                LabeledContent("Service", value: "St John WA")
                LabeledContent("Region", value: "Western Australia")
                Picker("Desk", selection: Binding(get: { game.region }, set: { game.setRegion($0) })) {
                    ForEach(ServiceRegion.allCases) { region in
                        Text(region.label).tag(region)
                    }
                }
                Button("Centre on Geraldton") {
                    game.cameraCenter = Geraldton.coordinate
                    game.cameraMeters = 9000
                    game.cameraToken += 1
                    if !game.state.started { game.quick("Geraldton, Western Australia") }
                    game.poke()
                }
            }
            Section("Audio") {
                Toggle("Enable Sounds", isOn: Binding(get: { game.soundOn }, set: { _ in game.toggleSound() }))
                Toggle("Incident alert sounds", isOn: Binding(get: { game.alertSounds }, set: { game.alertSounds = $0; game.poke() }))
            }
            Section("Notifications") {
                Toggle("Notifications", isOn: Binding(
                    get: { game.alertsOn },
                    set: { on in if on { game.enableAlerts() } else { game.alertsOn = false; game.poke() } }
                ))
                Toggle("Auto-archive resolved incidents", isOn: Binding(get: { game.autoArchive }, set: { game.autoArchive = $0; game.poke() }))
            }
            Section("OPERATIONS") {
                LabeledContent("Balance", value: GameClock.money(game.state.money))
                LabeledContent("Next grant", value: game.fundingCountdown)
                LabeledContent("Consoles", value: "\(game.state.consoleSeats)")
                Picker("Speed", selection: Binding(get: { game.state.speed }, set: { game.setSpeed($0) })) {
                    Text("Pause").tag(0)
                    Text("1×").tag(1)
                    Text("2×").tag(2)
                    Text("4×").tag(4)
                }
                Stepper("Call pace \(Int(game.generateSeconds))s", value: Binding(get: { game.generateSeconds }, set: { game.generateSeconds = $0; game.poke() }), in: 1...15, step: 1)
                Picker("Map", selection: Binding(get: { game.mapStyle }, set: { game.setMapStyle($0) })) {
                    ForEach(BoardMapStyle.allCases) { style in Text(style.label).tag(style) }
                }
                Picker("Accent", selection: Binding(get: { game.themeIndex }, set: { game.setTheme($0) })) {
                    ForEach(0..<75, id: \.self) { index in
                        Text(ThemeCatalog.palette(for: index).name).tag(index)
                    }
                }
                Button("Save") { game.save() }
                Button("Load") { _ = game.load() }
                Button("New shift", role: .destructive) { confirmNewShift = true }
                Button(game.carMode ? "Close vehicle display" : "Vehicle display") { game.toggleCar() }
            }
            Section {
                Text("MOTOSOL · St John WA · AES-256")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.large)
        .confirmationDialog("Start a new shift? The saved shift on this device is replaced.", isPresented: $confirmNewShift, titleVisibility: .visible) {
            Button("New shift", role: .destructive) { game.newGame() }
            Button("Cancel", role: .cancel) {}
        }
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
        .glassGroup()
        .commandCard()
        .padding(.horizontal, 16)
        .padding(.bottom, 6)
    }
}
