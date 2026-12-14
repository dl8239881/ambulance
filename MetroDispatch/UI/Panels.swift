import SwiftUI

struct CallList: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        if open.isEmpty {
            Text("The board is clear. Calls drop in at real addresses as the shift runs, or open one from the desk. Game time is faster than the clock on the wall.")
                .foregroundColor(ConsoleColor.muted)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            ScrollView {
                VStack(spacing: 8) {
                    ForEach(open) { call in
                        Button { game.selectCall(call.id) } label: {
                            HStack {
                                Text(call.priority.short).foregroundColor(ConsoleColor.priority(call.priority)).frame(width: 32)
                                VStack(alignment: .leading) {
                                    Text("\(call.number) · \(call.type)").font(.custom("AvenirNext-DemiBold", size: 15))
                                    Text("\(call.address) · \(call.status.label)").font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(2)
                                }
                                Spacer()
                            }
                            .padding(10)
                            .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                            .commandCard()
                        }
                        .buttonStyle(.plain)
                    }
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
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Button("Queue") { game.clearSelection() }.foregroundColor(ConsoleColor.gold)
                    Text("\(call.priority.short) \(call.type)").font(.custom("AvenirNext-DemiBold", size: 22))
                    Text(call.address).foregroundColor(ConsoleColor.muted)
                    Text("Patient \(call.patientName), \(call.patientAge)\(call.patientSex == "child" ? "" : ", \(call.patientSex)")")
                    Text("Caller \(call.caller)")
                    Text("Status \(call.status.label)\(call.priority == .p1 ? " · Critical" : "")")
                    WorkflowRail(status: call.status)
                    if let linked = call.linkedId, let other = game.state.incidents.first(where: { $0.id == linked }) {
                        Text("Related \(other.number) · \(other.type)").foregroundColor(ConsoleColor.gloss)
                    }
                    if let minutes = call.responseMinutes {
                        Text(String(format: "Response %.1f min / target %.0f:00", minutes, call.priority.targetMinutes))
                    } else {
                        Text("Target \(Int(call.priority.targetMinutes)):00")
                    }
                    Text(call.transcript)
                        .padding(10)
                        .background(Color.black.opacity(0.3))
                        .overlay(Rectangle().frame(width: 3).foregroundColor(ConsoleColor.accent), alignment: .leading)
                    if call.status.isOpen {
                        Text("Triage").font(.system(size: 12, weight: .bold)).foregroundColor(ConsoleColor.muted)
                        HStack {
                            ForEach(Priority.allCases, id: \.self) { priority in
                                Button(priority.short) { game.setPriority(call.id, priority) }
                                    .buttonStyle(.bordered)
                                    .tint(call.priority == priority ? ConsoleColor.accent : ConsoleColor.muted)
                            }
                        }
                        let others = game.state.incidents.filter { $0.id != call.id && $0.status.isOpen }
                        if !others.isEmpty {
                            Menu("Link related") {
                                ForEach(others) { other in
                                    Button("\(other.number) · \(other.type)") { game.linkCalls(call.id, other.id) }
                                }
                            }
                        }
                    }
                    if call.status == .pending {
                        if let chosen {
                            Button("Assign \(chosen.callsign) · code \(call.priority.rawValue <= 2 ? 1 : 2)") {
                                game.assign(call: call.id, unit: chosen.id, code: call.priority.rawValue <= 2 ? 1 : 2)
                            }
                            .buttonStyle(.borderedProminent)
                            .frame(minHeight: 44)
                            Button(call.priority.rawValue <= 2 ? "Send code 2" : "Upgrade to code 1") {
                                game.assign(call: call.id, unit: chosen.id, code: call.priority.rawValue <= 2 ? 2 : 1)
                            }
                            .buttonStyle(.bordered)
                        } else {
                            Text("No unit available").foregroundColor(ConsoleColor.muted)
                        }
                        let available = game.state.vehicles.filter { $0.status == .available }
                        if available.count > 1 {
                            HStack {
                                ForEach(available) { unit in
                                    Button(unit.callsign) { game.selectUnit(unit.id) }.buttonStyle(.bordered)
                                }
                            }
                        }
                    }
                    if call.status == .onscene {
                        Button("Transport to hospital") { game.chooseTransport(call: call.id, yes: true) }.buttonStyle(.borderedProminent)
                        Button("Treat and release") { game.chooseTransport(call: call.id, yes: false) }.buttonStyle(.bordered)
                    }
                    if call.status.isOpen && call.status != .pending && call.status != .returning {
                        Button("Stand down") { game.standDown(call: call.id) }.foregroundColor(ConsoleColor.danger)
                    }
                    if call.status == .closed {
                        Button("Archive") { game.archiveCall(call.id) }
                            .buttonStyle(.bordered)
                            .tint(ConsoleColor.accent)
                    }
                    if let hospital = call.hospitalName { Text("Destination: \(hospital)").foregroundColor(ConsoleColor.muted) }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
    }
}

struct UnitList: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        ScrollView {
            VStack(spacing: 8) {
                ForEach(game.state.vehicles) { unit in
                    Button { game.selectUnit(unit.id) } label: {
                        HStack {
                            Circle().fill(ConsoleColor.status(unit.status)).frame(width: 10, height: 10)
                            VStack(alignment: .leading) {
                                Text("\(unit.callsign) · \(unit.kind.label)").font(.custom("AvenirNext-DemiBold", size: 15))
                                Text(detail(unit)).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                            }
                            Spacer()
                        }
                        .padding(10)
                        .frame(maxWidth: .infinity, minHeight: 52, alignment: .leading)
                        .commandCard()
                    }
                    .buttonStyle(.plain)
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
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Button("Units") { game.clearSelection() }.foregroundColor(ConsoleColor.gold)
                    Text("\(unit.callsign)  MDT").font(.custom("AvenirNext-DemiBold", size: 22))
                    Text(statusLine(unit)).foregroundColor(ConsoleColor.status(unit.status))
                    labeledMeter("Fuel \(Int(unit.fuel.rounded()))%", unit.fuel)
                    labeledMeter("Condition \(Int(unit.condition.rounded()))%", unit.condition)
                    labeledMeter("Crew fatigue \(Int(fatigue.rounded()))%", fatigue)
                    Text("\(unit.kind.label) · fit-out \(unit.upgrade) · \(String(format: "%.1f", unit.odometerKm)) km · code \(unit.code)")
                        .foregroundColor(ConsoleColor.muted)
                    if unit.status == .enroute || unit.status == .transporting {
                        HStack {
                            Button("Code 1 lights") { game.setCode(unit: unit.id, code: 1) }.buttonStyle(.bordered).tint(unit.code == 1 ? ConsoleColor.gold : nil)
                            Button("Code 2 normal") { game.setCode(unit: unit.id, code: 2) }.buttonStyle(.bordered).tint(unit.code == 2 ? ConsoleColor.gold : nil)
                        }
                    }
                    HStack {
                        Button("Meal break") { game.sendMeal(unit.id) }.buttonStyle(.bordered)
                        Button("Refuel") { game.refuel(unit.id) }.buttonStyle(.bordered)
                    }
                    HStack {
                        Button("Workshop $\(Prices.repair)") { game.repair(unit.id) }.buttonStyle(.bordered)
                        if unit.upgrade < 3 {
                            Button("Upgrade $\(Prices.upgrade[unit.upgrade + 1])") { game.upgrade(unit.id) }.buttonStyle(.bordered)
                        }
                    }
                    Text("Crew on this vehicle").font(.custom("AvenirNext-DemiBold", size: 16))
                    ForEach(crew) { member in
                        Button { game.toggleStaff(unit: unit.id, crew: member.id) } label: {
                            VStack(alignment: .leading) {
                                Text(member.name)
                                Text("\(member.role.rawValue)\(member.unitId == unit.id ? " · aboard" : member.unitId == nil ? " · pool" : " · on another unit")\(member.onDuty ? "" : " · off duty")")
                                    .font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(member.unitId == unit.id ? ConsoleColor.line : Color.black.opacity(0.2))
                            .clipShape(RoundedRectangle(cornerRadius: 10))
                        }
                        .buttonStyle(.plain)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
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

    private func labeledMeter(_ title: String, _ value: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
            ProgressView(value: min(100, max(0, value)), total: 100).tint(ConsoleColor.teal)
        }
    }

    private func average(_ values: [Double]) -> Double {
        guard !values.isEmpty else { return 0 }
        return values.reduce(0, +) / Double(values.count)
    }
}

struct CrewPanel: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("On the roster").font(.custom("AvenirNext-DemiBold", size: 16))
                ForEach(game.state.crew) { crew in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(crew.name).font(.custom("AvenirNext-DemiBold", size: 15))
                        Text("\(crew.role.rawValue) · \(GameClock.money(crew.hourly))/h · fatigue \(Int(crew.fatigue.rounded()))\(crew.overtime ? " · overtime" : "")\(crew.onDuty ? "" : " · off duty")")
                            .font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                        ProgressView(value: crew.fatigue, total: 100).tint(ConsoleColor.gold)
                        HStack {
                            Button("OT") { game.toggleOvertime(crew.id) }.buttonStyle(.bordered)
                            if !crew.onDuty { Button("Shift") { game.startShift(crew.id) }.buttonStyle(.bordered) }
                            Button("Fire") { game.fire(crew.id) }.foregroundColor(ConsoleColor.danger)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 4)
                }
                Text("Hire · $\(Prices.hire) sign-on").font(.custom("AvenirNext-DemiBold", size: 16))
                ForEach(game.state.applicants) { crew in
                    Button { game.hire(crew.id) } label: {
                        VStack(alignment: .leading) {
                            Text(crew.name)
                            Text("\(crew.role.rawValue) · \(GameClock.money(crew.hourly))/h").font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                        }
                        .frame(maxWidth: .infinity, minHeight: 44, alignment: .leading)
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }
}

struct FleetPanel: View {
    @EnvironmentObject private var game: GameStore
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 8) {
                Text("Map style")
                    .font(.system(size: 12, weight: .bold))
                    .foregroundColor(ConsoleColor.muted)
                Picker("Map style", selection: Binding(get: { game.mapStyle }, set: { game.setMapStyle($0) })) {
                    ForEach(BoardMapStyle.allCases) { style in
                        Text(style.label).tag(style)
                    }
                }
                .pickerStyle(.segmented)
                Button(game.showUserLocation ? "My location on" : "Show my location") { game.toggleUserLocation() }
                    .buttonStyle(.bordered)
                    .tint(ConsoleColor.accent)
                Text("Siri shortcut: “Create an incident in PSCore EMS.” A free sideload often cannot register Siri. New incident on the Incidents tab does the same thing inside the game.")
                    .font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                Text("Jobs pay when a crew clears. Wages tick with game time. Code 2 follows the router's expected travel time. Code 1 is faster and shows lights.")
                    .font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                ForEach(UnitKind.allCases, id: \.self) { kind in
                    Button { game.buy(kind) } label: {
                        HStack {
                            Text("Buy \(kind.label)")
                            Spacer()
                            Text(GameClock.money(Double(kind.price))).foregroundColor(ConsoleColor.gold)
                        }
                        .frame(minHeight: 44)
                    }
                    .buttonStyle(.bordered)
                }
                Button { game.beginStation() } label: {
                    HStack {
                        Text("Build station")
                        Spacer()
                        Text(GameClock.money(Double(Prices.station))).foregroundColor(ConsoleColor.gold)
                    }
                    .frame(minHeight: 44)
                }
                .buttonStyle(.bordered)
                ForEach(game.state.stations) { station in
                    Button("Move \(station.name)") { game.beginMove(station: station.id) }.buttonStyle(.bordered)
                }
                if game.placingStation { Text("Tap the map, then confirm.").foregroundColor(ConsoleColor.muted) }
                if game.draftStation != nil {
                    Button("Confirm station · \(GameClock.money(Double(Prices.station)))") { game.confirmStation() }.buttonStyle(.borderedProminent)
                    Button("Cancel") { game.cancelPlace() }.buttonStyle(.bordered)
                }
                HStack {
                    Button(game.soundOn ? "Sound on" : "Sound off") { game.toggleSound() }.buttonStyle(.bordered)
                    Button(game.hapticsOn ? "Haptics on" : "Haptics off") { game.toggleHaptics() }.buttonStyle(.bordered)
                }
                HStack {
                    Button(game.alertsOn ? "Alerts on" : "Enable alerts") { game.enableAlerts() }.buttonStyle(.bordered)
                    Button("Vehicle display") { game.toggleCar() }.buttonStyle(.bordered)
                }
                HStack {
                    Button("Save") { game.save() }.buttonStyle(.bordered)
                    Button("Load") { _ = game.load() }.buttonStyle(.bordered)
                }
                let kpis = game.state.kpis
                let onTarget = kpis.responses == 0 ? 0 : Int((100.0 * Double(kpis.onTarget) / Double(kpis.responses)).rounded())
                Text("On target \(onTarget)% · jobs \(kpis.jobs) · payroll \(GameClock.money(kpis.payroll)) · fuel \(GameClock.money(kpis.fuelCost)) · workshop \(GameClock.money(kpis.maintenance)) · revenue \(GameClock.money(kpis.revenue))")
                    .font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                Text("PSCore EMS is a game. It is not a real emergency service and is not affiliated with any ambulance service, government agency, or equipment manufacturer. CarPlay, the home-screen widget, Live Activities, and remote push need signing this unsigned build does not have. They stay quiet instead of crashing.")
                    .font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                if let error = game.loadError { Text(error).foregroundColor(ConsoleColor.danger) }
            }
        }
    }
}

struct VehicleDisplay: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let open = game.state.incidents.filter { $0.status.isOpen }
        let call = open.first { $0.id == game.selectedCallId } ?? open.first
        let unit = game.state.vehicles.first { $0.id == game.selectedUnitId } ?? call.flatMap { game.recommendUnit(for: $0.id) }
        let top = game.summary()
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                PSWordmark(mark: 40)
                VStack(alignment: .leading) {
                    Text("PSCore EMS").font(.system(size: 22, weight: .heavy, design: .rounded))
                    Text("\(game.state.place?.name ?? "") · \(GameClock.text(game.state.simSeconds)) · \(GameClock.money(game.state.money))")
                        .foregroundColor(ConsoleColor.muted)
                }
                Spacer()
                Button("Exit") { game.toggleCar() }.buttonStyle(.bordered)
            }
            Text("\(top.priority) · \(top.title) · \(top.body)").foregroundColor(ConsoleColor.teal).lineLimit(2)
            HStack(alignment: .top) {
                VStack(alignment: .leading) {
                    Text("CALLS").font(.system(size: 12, weight: .bold)).foregroundColor(ConsoleColor.muted)
                    ForEach(open) { item in
                        Button { game.selectCall(item.id) } label: {
                            HStack {
                                Text(item.priority.short).foregroundColor(ConsoleColor.priority(item.priority))
                                VStack(alignment: .leading) {
                                    Text(item.type).font(.system(size: 18, weight: .semibold))
                                    Text(item.address).font(.system(size: 13)).foregroundColor(ConsoleColor.muted).lineLimit(1)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                            .padding(8)
                            .background(call?.id == item.id ? ConsoleColor.accent.opacity(0.35) : Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                }
                VStack(alignment: .leading) {
                    Text("UNITS").font(.system(size: 12, weight: .bold)).foregroundColor(ConsoleColor.muted)
                    ForEach(game.state.vehicles) { item in
                        Button { game.selectUnit(item.id) } label: {
                            HStack {
                                Circle().fill(ConsoleColor.status(item.status)).frame(width: 12, height: 12)
                                VStack(alignment: .leading) {
                                    Text(item.callsign).font(.system(size: 18, weight: .semibold))
                                    Text(item.status.label).font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                                }
                            }
                            .frame(maxWidth: .infinity, minHeight: 64, alignment: .leading)
                            .padding(8)
                            .background(unit?.id == item.id ? ConsoleColor.accent.opacity(0.35) : Color.white.opacity(0.04))
                            .clipShape(RoundedRectangle(cornerRadius: 14, style: .continuous))
                            .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Color.white.opacity(0.12)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Button(dispatchTitle(call: call, unit: unit)) {
                    if let call, let unit, call.status == .pending, unit.status == .available {
                        game.assign(call: call.id, unit: unit.id, code: call.priority.rawValue <= 2 ? 1 : 2)
                    }
                }
                .buttonStyle(.borderedProminent)
                .frame(maxWidth: .infinity, minHeight: 56)
                .disabled(call == nil || call?.status != .pending || unit == nil || unit?.status != .available)
                PTTButton()
                PanicButton()
            }
            if let call, call.status == .pending {
                HStack {
                    ForEach(Priority.allCases, id: \.self) { priority in
                        Button(priority.short) { game.setPriority(call.id, priority) }.buttonStyle(.bordered)
                    }
                }
            }
            Text("Vehicle display for the phone. CarPlay gets the same board only after Apple grants that entitlement. Game only — not a real service.")
                .font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
        }
        .padding()
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ConsoleColor.bg)
    }

    private func dispatchTitle(call: Incident?, unit: Vehicle?) -> String {
        if let call, let unit, call.status == .pending { return "Dispatch \(unit.callsign)" }
        return "Select a waiting call"
    }
}
