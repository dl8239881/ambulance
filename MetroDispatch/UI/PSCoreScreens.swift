import SwiftUI

struct DispatchHome: View {
    @EnvironmentObject private var game: GameStore
    @State private var expanded = false

    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        NavigationStack {
            ZStack(alignment: .bottom) {
                MapBoard()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .ignoresSafeArea(edges: .bottom)
                VStack(spacing: 8) {
                    Picker("Map", selection: Binding(get: { game.mapFocus }, set: { game.mapFocus = $0; game.poke() })) {
                        ForEach(MapFocus.allCases) { focus in
                            Text(focus.label).tag(focus)
                        }
                    }
                    .pickerStyle(.segmented)
                    .padding(.horizontal, 12)
                    HStack(alignment: .top) {
                        VStack(alignment: .leading, spacing: 6) {
                            Text(game.state.field.weather)
                                .font(.subheadline.weight(.semibold))
                            Text(GameClock.text(game.state.simSeconds))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                            if game.state.field.roadUntil > game.state.simSeconds {
                                Text(game.state.field.roadNote)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                        .padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                        Spacer(minLength: 8)
                        VStack(spacing: 8) {
                            Button { game.zoom(by: 0.55) } label: { Image(systemName: "plus.magnifyingglass") }
                            Button { game.zoom(by: 1.7) } label: { Image(systemName: "minus.magnifyingglass") }
                            Button {
                                game.zoom(by: 1)
                                game.cameraCenter = game.state.place?.coordinate ?? Geraldton.coordinate
                                game.cameraMeters = 9000
                                game.cameraToken += 1
                                game.poke()
                            } label: { Image(systemName: "location.fill") }
                        }
                        .buttonStyle(.bordered)
                    }
                    .padding(.horizontal, 12)
                    .padding(.top, 8)
                    Spacer()
                }
                callPanel(open: open)
                    .padding(.horizontal, 8)
                    .padding(.bottom, 8)
            }
            .navigationTitle("Dispatch")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("New incident", systemImage: "plus") { game.createOpen = true }
                }
            }
        }
    }

    private func callPanel(open: [Incident]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                expanded.toggle()
            } label: {
                HStack {
                    Capsule()
                        .fill(Color.secondary.opacity(0.45))
                        .frame(width: 36, height: 5)
                        .frame(maxWidth: .infinity)
                }
                .padding(.top, 6)
                .accessibilityLabel(expanded ? "Collapse calls" : "Expand calls")
            }
            .buttonStyle(.plain)
            HStack {
                Text(expanded ? "Calls" : "\(open.count) open")
                    .font(.headline)
                Spacer()
                Text("MOTOSOL · St John WA · AES-256")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            if !game.state.queue.isEmpty {
                ForEach(Array(game.state.queue.reversed().prefix(expanded ? 8 : 2))) { call in
                    Button("Answer \(call.type)") {
                        game.answerCall(id: call.id, type: call.type, priority: call.priority, emergency: ClinicalRules.needsPolice(type: call.type), address: call.address)
                    }
                }
            }
            ForEach(expanded ? open : Array(open.prefix(2))) { call in
                Button {
                    game.selectCall(call.id)
                    game.detailOpen = true
                } label: {
                    IncidentRow(call: call, assigned: game.state.vehicles.filter { $0.incidentId == call.id }.count, clock: game.state.simSeconds)
                }
                .buttonStyle(.plain)
            }
            if open.isEmpty && game.state.queue.isEmpty {
                Text("The board is clear.")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.horizontal, 14)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 22, style: .continuous))
    }
}
struct IncidentRow: View {
    var call: Incident
    var assigned: Int
    var clock: Double = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack {
                Text(call.number).font(.caption).foregroundStyle(.secondary)
                Spacer()
                Text(call.fatal ? "FATAL" : EMSCopy.priorityName(call.priority, emergency: call.emergency == true))
                    .font(.caption.weight(.bold))
                    .foregroundStyle(call.fatal ? Color.red : EMSCopy.priorityTint(call.priority, emergency: call.emergency == true))
            }
            Text(call.type).font(.headline).foregroundStyle(.primary)
            Text(call.address).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            Text("\(max(assigned, call.unitId == nil ? 0 : 1)) assigned · \(GameClock.meridian(call.openedAt))")
                .font(.caption)
                .foregroundStyle(.secondary)
            if clock > call.openedAt {
                Text("\(Int((clock - call.openedAt) / 60)) min · target \(Int(call.priority.targetMinutes)) min")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 4)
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
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink("Channels") { RadioDeskScreen() }
                }
            }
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
                            LabeledContent(call.fatal ? "FATAL · \(call.type)" : call.type, value: call.status.label)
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
    case settings, protocols, staff, budget, coroner, manager, roster, monitor, crew, fleet, watch, service, themes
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
                    NavigationLink("Service", value: ToolRoute.service)
                    NavigationLink("Themes", value: ToolRoute.themes)
                    NavigationLink("Staff", value: ToolRoute.staff)
                    NavigationLink("Fleet & buildings", value: ToolRoute.budget)
                    NavigationLink("Fleet board", value: ToolRoute.fleet)
                    NavigationLink("Roster", value: ToolRoute.roster)
                    NavigationLink("Operations manager", value: ToolRoute.manager)
                    NavigationLink("Monitoring", value: ToolRoute.monitor)
                    NavigationLink("Coroner", value: ToolRoute.coroner)
                    NavigationLink("Crew", value: ToolRoute.crew)
                    NavigationLink("Protocols", value: ToolRoute.protocols)
                    NavigationLink("Watch", value: ToolRoute.watch)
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
                case .watch: WatchScreen()
                case .service: ServiceScreen()
                case .themes: ThemeScreen()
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
                    ForEach(0..<EMSCopy.themes.count, id: \.self) { index in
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
        List {
            Picker("Category", selection: $filter) {
                ForEach(filters, id: \.self) { Text($0) }
            }
            Section("Protocols") {
                ForEach(rows) { item in
                    VStack(alignment: .leading, spacing: 4) {
                        Label(item.name, systemImage: item.symbol)
                        Text(item.summary).font(.subheadline).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .navigationTitle("Protocols")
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
        Form {
            Section("Location") {
                TextField("Title", text: $title)
                TextField("Street or landmark", text: $address)
                LabeledContent("Near", value: String(format: "%.4f, %.4f", game.cameraCenter?.latitude ?? Geraldton.coordinate.latitude, game.cameraCenter?.longitude ?? Geraldton.coordinate.longitude))
            }
            Section("Type") {
                Picker("Call type", selection: $type) {
                    ForEach(types, id: \.self) { Text($0) }
                }
                Picker("Priority", selection: $priority) {
                    Text("Critical").tag(Priority.p1)
                    Text("Priority 1").tag(Priority.p2)
                    Text("Priority 2").tag(Priority.p3)
                    Text("Non-critical").tag(Priority.p4)
                }
                Toggle("Emergency", isOn: $emergency)
            }
            Section("Details") {
                TextField("Optional description", text: $details, axis: .vertical)
                    .lineLimit(3...6)
            }
            Section {
                Text("Nearest available crew will be offered this incident.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .navigationTitle("New incident")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
            ToolbarItem(placement: .confirmationAction) { Button("Create") { submit() } }
        }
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
                let available = game.state.vehicles.filter { $0.status == .available && $0.id != call.unitId }
                let waited = max(0, game.state.simSeconds - call.openedAt)
                Form {
                    Section(call.number) {
                        if call.fatal {
                            Text("FATAL")
                                .font(.headline)
                                .foregroundStyle(.red)
                        }
                        LabeledContent("Call type", value: call.type)
                        LabeledContent("Protocol", value: EMSCopy.pathway(call.type))
                        LabeledContent("Patients", value: "\(call.patientCount)")
                        LabeledContent("Complaint", value: call.complaint ?? call.transcript)
                        LabeledContent("Triage", value: EMSCopy.priorityName(call.priority, emergency: call.emergency == true))
                        LabeledContent("Hospital", value: call.hospitalName ?? "Not chosen")
                        LabeledContent("Crews", value: assigned.map(\.callsign).joined(separator: ", ").isEmpty ? "None" : assigned.map(\.callsign).joined(separator: ", "))
                        LabeledContent("Coroner", value: call.reportableDeath == true ? "Reportable" : (call.deceased ? "Doctor to certify" : "—"))
                        LabeledContent("Address", value: call.address)
                        LabeledContent("Time", value: GameClock.meridian(call.openedAt))
                        LabeledContent("Status", value: call.status.label)
                        LabeledContent("Conditions", value: game.state.field.weather)
                        if let hospital = game.state.hospitals.first(where: { $0.id == call.hospitalId }) ?? game.state.hospitals.first {
                            LabeledContent("Beds", value: "\(hospital.occupied) of \(hospital.beds)\(hospital.diversion ? " · diversion" : "")")
                        }
                        LabeledContent("Elapsed", value: "\(Int(waited / 60)) min · target \(Int(call.priority.targetMinutes))")
                    }
                    Section("Care") {
                        ForEach(ServiceCatalog.treatments) { item in
                            let stock = game.state.cupboard[item.key, default: 0]
                            let given = call.careGiven.contains(item.id)
                            Button(given ? "\(item.title) given" : "\(item.title) · \(stock) in cupboard") {
                                game.giveCare(call.id, item.id)
                            }
                            .disabled(given || stock == 0)
                        }
                    }
                    if FieldRules.dfesEligible(call.type) || call.fatal {
                        Section("DFES") {
                            Button(game.state.field.dfesCalls.contains(call.id) ? "DFES requested" : "Request DFES") {
                                game.requestDFES(call.id)
                            }
                            .disabled(game.state.field.dfesCalls.contains(call.id))
                        }
                    }
                    if call.status == .pending {
                        Section("Assign") {
                            ForEach(available) { unit in
                                Button("Assign \(unit.callsign)") {
                                    game.assign(call: call.id, unit: unit.id, code: call.priority.rawValue <= 2 ? 1 : 2)
                                }
                            }
                            if available.isEmpty { Text("No unit available").foregroundStyle(.secondary) }
                        }
                    }
                    if call.status.isOpen && call.status != .pending {
                        Section("Support") {
                            ForEach(available) { unit in
                                Button("Support \(unit.callsign)") { game.assignSupport(call: call.id, unit: unit.id) }
                            }
                        }
                    }
                    if ClinicalRules.needsPolice(type: call.type) || call.suicidal || call.violent || call.fatal {
                        Section("Scene safety") {
                            Button("Request Police Assist") { game.requestPoliceAssist(call.id) }
                            Button("Stage Nearby") { game.stageNearby(call.id) }
                            Button("Authorise Sedation") { game.authoriseSedation(call.id) }
                        }
                    }
                    if call.deathSuspected || call.deceased {
                        Section("Death") {
                            if call.lifeExtinctAt == nil {
                                Button("Confirm life extinct") { game.confirmLifeExtinct(call.id) }
                            }
                            if call.reportableDeath == true {
                                Button("Notify coroner") { game.notifyCoroner(call.id) }
                            }
                            if let extinct = call.lifeExtinctAt {
                                LabeledContent("Life extinct", value: GameClock.text(extinct))
                            }
                        }
                    }
                    if call.status == .onscene {
                        Section("Outcome") {
                            Button("Transport") { game.chooseTransport(call: call.id, yes: true) }
                            Button("Treat and release") { game.chooseTransport(call: call.id, yes: false) }
                        }
                    }
                    if call.status == .onscene || call.status == .enroute || call.status == .transporting {
                        Section("Response") {
                            if let unitId = call.unitId {
                                Button("Code 1") { game.setCode(unit: unitId, code: 1) }
                                Button("Code 2") { game.setCode(unit: unitId, code: 2) }
                            }
                            Button("Stand down", role: .destructive) { game.standDown(call: call.id) }
                        }
                    }
                }
                .navigationTitle(call.number)
                .navigationBarTitleDisplayMode(.inline)
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            } else {
                VStack(spacing: 12) {
                    Image(systemName: "checkmark.circle")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                    Text("That incident is no longer on the board.")
                        .foregroundStyle(.secondary)
                }
                .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            }
        }
    }
}

struct FleetBoard: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        List {
            Section("Units") { UnitList() }
            if let id = game.selectedUnitId {
                UnitCard(unitId: id)
            }
        }
        .navigationTitle("Fleet")
    }
}

