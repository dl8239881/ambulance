import SwiftUI

struct CallList: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        if open.isEmpty {
            Text("The board is clear.")
                .foregroundStyle(.secondary)
        } else {
            ForEach(open) { call in
                Button { game.selectCall(call.id) } label: {
                    LabeledContent("\(call.number) · \(call.type)", value: call.status.label)
                }
            }
        }
    }
}

struct CallCard: View {
    @EnvironmentObject private var game: GameStore
    let callId: String

    var body: some View {
        if let call = game.state.incidents.first(where: { $0.id == callId }) {
            let suggested = game.recommendUnit(for: call.id)
            let chosen = game.state.vehicles.first { $0.id == game.selectedUnitId && $0.status == .available } ?? suggested
            Section(call.type) {
                LabeledContent("Address", value: call.address)
                LabeledContent("Patient", value: "\(call.patientName), \(call.patientAge)")
                LabeledContent("Caller", value: call.caller)
                LabeledContent("Status", value: call.status.label)
                Text(call.transcript).font(.subheadline).foregroundStyle(.secondary)
                if call.status.isOpen {
                    Picker("Triage", selection: Binding(get: { call.priority }, set: { game.setPriority(call.id, $0) })) {
                        ForEach(Priority.allCases, id: \.self) { priority in
                            Text(priority.short).tag(priority)
                        }
                    }
                }
                if call.status == .pending {
                    if let chosen {
                        Button("Assign \(chosen.callsign)") {
                            game.assign(call: call.id, unit: chosen.id, code: call.priority.rawValue <= 2 ? 1 : 2)
                        }
                    } else {
                        Text("No unit available").foregroundStyle(.secondary)
                    }
                }
                if call.status == .onscene {
                    Button("Transport to hospital") { game.chooseTransport(call: call.id, yes: true) }
                    Button("Treat and release") { game.chooseTransport(call: call.id, yes: false) }
                }
                if call.status.isOpen && call.status != .pending && call.status != .returning {
                    Button("Stand down", role: .destructive) { game.standDown(call: call.id) }
                }
                if call.status == .closed {
                    Button("Archive") { game.archiveCall(call.id) }
                }
            }
        }
    }
}

struct UnitList: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        ForEach(game.state.vehicles) { unit in
            Button { game.selectUnit(unit.id) } label: {
                LabeledContent {
                    Text(detail(unit)).foregroundStyle(.secondary)
                } label: {
                    Label("\(unit.callsign) · \(unit.kind.label)", systemImage: "cross.case")
                }
            }
        }
    }

    private func detail(_ unit: Vehicle) -> String {
        var text = unit.status.label
        if unit.speedKmh > 1 { text += " · \(Int(unit.speedKmh.rounded())) km/h" }
        if unit.code == 1 && (unit.status == .enroute || unit.status == .transporting) { text += " · lights" }
        let eta = game.etaLabel(unit)
        if !eta.isEmpty { text += " · ETA \(eta)" }
        return text
    }
}

struct UnitCard: View {
    @EnvironmentObject private var game: GameStore
    let unitId: String

    var body: some View {
        if let unit = game.state.vehicles.first(where: { $0.id == unitId }) {
            let crew = game.state.crew.filter { $0.hired }
            let fatigue = average(crew.filter { $0.unitId == unit.id }.map(\.fatigue))
            Section(unit.callsign) {
                LabeledContent("Status", value: statusLine(unit))
                LabeledContent("Fuel", value: "\(Int(unit.fuel.rounded()))%")
                LabeledContent("Condition", value: "\(Int(unit.condition.rounded()))%")
                LabeledContent("Crew fatigue", value: "\(Int(fatigue.rounded()))%")
                if unit.status == .enroute || unit.status == .transporting {
                    Button("Code 1") { game.setCode(unit: unit.id, code: 1) }
                    Button("Code 2") { game.setCode(unit: unit.id, code: 2) }
                }
                Button("Meal break") { game.sendMeal(unit.id) }
                Button("Refuel") { game.refuel(unit.id) }
                Button("Repair") { game.repair(unit.id) }
                if unit.upgrade < 3 {
                    Button("Upgrade") { game.upgrade(unit.id) }
                }
                Button("Back to units") { game.clearSelection() }
            }
            Section("Crew") {
                ForEach(crew) { member in
                    Button {
                        game.toggleStaff(unit: unit.id, crew: member.id)
                    } label: {
                        LabeledContent(member.name, value: member.unitId == unit.id ? "Aboard" : "Pool")
                    }
                }
            }
        }
    }

    private func statusLine(_ unit: Vehicle) -> String {
        var text = unit.status.label
        if unit.speedKmh > 1 { text += " · \(Int(unit.speedKmh.rounded())) km/h" }
        let eta = game.etaLabel(unit)
        if !eta.isEmpty { text += " · ETA \(eta)" }
        return text
    }

    private func average(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }
}

struct CrewPanel: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        List {
            Section("Roster") {
                ForEach(game.state.crew) { crew in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(crew.name).font(.headline)
                        Text("\(crew.role.rawValue) · \(GameClock.money(crew.hourly))/h · fatigue \(Int(crew.fatigue.rounded()))\(crew.overtime ? " · overtime" : "")\(crew.onDuty ? "" : " · off duty")")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Overtime") { game.toggleOvertime(crew.id) }
                            if !crew.onDuty { Button("Start shift") { game.startShift(crew.id) } }
                            Button("Release", role: .destructive) { game.fire(crew.id) }
                        }
                    }
                }
            }
            Section("Hire") {
                ForEach(game.state.applicants) { crew in
                    Button("Hire \(crew.name) · \(crew.role.rawValue)") { game.hire(crew.id) }
                }
            }
        }
        .navigationTitle("Crew")
    }
}

struct FleetPanel: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        Form {
            Section("Map") {
                Picker("Style", selection: Binding(get: { game.mapStyle }, set: { game.setMapStyle($0) })) {
                    ForEach(BoardMapStyle.allCases) { style in
                        Text(style.label).tag(style)
                    }
                }
                Button(game.showUserLocation ? "My location on" : "Show my location") { game.toggleUserLocation() }
            }
            Section("Buy") {
                ForEach(UnitKind.allCases, id: \.self) { kind in
                    Button("Buy \(kind.label) · \(GameClock.money(Double(kind.price)))") { game.buy(kind) }
                }
                Button("Build station · \(GameClock.money(Double(Prices.station)))") { game.beginStation() }
                ForEach(game.state.stations) { station in
                    Button("Move \(station.name)") { game.beginMove(station: station.id) }
                }
                if game.draftStation != nil {
                    Button("Confirm station") { game.confirmStation() }
                    Button("Cancel") { game.cancelPlace() }
                }
            }
            Section("Desk") {
                Button(game.soundOn ? "Sound on" : "Sound off") { game.toggleSound() }
                Button(game.hapticsOn ? "Haptics on" : "Haptics off") { game.toggleHaptics() }
                Button(game.alertsOn ? "Alerts on" : "Enable alerts") { game.enableAlerts() }
                Button("Vehicle display") { game.toggleCar() }
                Button("Save") { game.save() }
                Button("Load") { _ = game.load() }
            }
            Section("Figures") {
                let kpis = game.state.kpis
                let onTarget = kpis.responses == 0 ? 0 : Int((100.0 * Double(kpis.onTarget) / Double(kpis.responses)).rounded())
                LabeledContent("On target", value: "\(onTarget)%")
                LabeledContent("Jobs", value: "\(kpis.jobs)")
                LabeledContent("Payroll", value: GameClock.money(kpis.payroll))
                LabeledContent("Fuel", value: GameClock.money(kpis.fuelCost))
                LabeledContent("Workshop", value: GameClock.money(kpis.maintenance))
                LabeledContent("Revenue", value: GameClock.money(kpis.revenue))
                if let error = game.loadError { Text(error).foregroundStyle(.red) }
            }
        }
        .navigationTitle("Logistics")
    }
}

struct VehicleDisplay: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        List {
            Section("St John WA") {
                LabeledContent("Place", value: game.state.place?.name ?? "Geraldton")
                LabeledContent("Time", value: GameClock.text(game.state.simSeconds))
                LabeledContent("Balance", value: GameClock.money(game.state.money))
                Text("MOTOSOL · AES-256").font(.footnote).foregroundStyle(.secondary)
            }
            Section("Calls") {
                ForEach(open) { item in
                    Button {
                        game.selectCall(item.id)
                    } label: {
                        LabeledContent(item.type, value: item.priority.short)
                    }
                }
            }
            Section("Units") {
                ForEach(game.state.vehicles) { item in
                    Button { game.selectUnit(item.id) } label: {
                        LabeledContent(item.callsign, value: item.status.label)
                    }
                }
            }
        }
        .navigationTitle("Vehicle")
    }
}
