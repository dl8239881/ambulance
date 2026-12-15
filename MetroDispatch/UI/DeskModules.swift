import SwiftUI

struct StaffScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Staff").font(.system(size: 28, weight: .bold))
                Text("Dispatchers on shift")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(ConsoleColor.muted)
                ForEach(game.state.dispatchers) { person in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(person.name).font(.system(size: 16, weight: .semibold))
                            Text("Skill \(Int(person.skill)) · fatigue \(Int(person.fatigue)) · \(person.trait)")
                                .font(.system(size: 12))
                                .foregroundColor(ConsoleColor.muted)
                        }
                        Spacer()
                        Button("Release") { game.releaseDispatcher(person.id) }
                            .font(.system(size: 12, weight: .bold))
                    }
                    .padding(12)
                    .commandCard()
                }
                Text("Applicants")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(ConsoleColor.muted)
                ForEach(game.state.dispatcherApplicants) { person in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(person.name).font(.system(size: 16, weight: .semibold))
                            Text("\(person.trait) · \(GameClock.money(person.salary))/hr")
                                .font(.system(size: 12))
                                .foregroundColor(ConsoleColor.muted)
                        }
                        Spacer()
                        Button("Hire") { game.hireDispatcher(person.id) }
                            .font(.system(size: 12, weight: .bold))
                    }
                    .padding(12)
                    .commandCard()
                }
            }
            .padding(16)
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
        .navigationTitle("Staff")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct CallQueueStrip: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let queue = game.state.queue.reversed()
        if queue.isEmpty {
            EmptyView()
        } else {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(queue)) { call in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(call.type).font(.system(size: 13, weight: .bold)).lineLimit(1)
                            Text(call.address).font(.system(size: 11)).foregroundColor(ConsoleColor.muted).lineLimit(1)
                            Button("Answer") {
                                game.answerCall(id: call.id, type: call.type, priority: call.priority, emergency: ClinicalRules.needsPolice(type: call.type), address: call.address)
                            }
                            .font(.system(size: 12, weight: .bold))
                        }
                        .padding(10)
                        .frame(width: 180, alignment: .leading)
                        .keyGlass()
                    }
                }
                .padding(.horizontal, 12)
                .padding(.bottom, 8)
            }
        }
    }
}

struct FundingReportSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if let report = game.latestReport {
                        Text(report.note).foregroundColor(ConsoleColor.muted)
                        ForEach(report.lines, id: \.label) { line in
                            HStack {
                                Text(line.label)
                                Spacer()
                                Text(GameClock.money(line.amount)).foregroundColor(line.amount < 0 ? ConsoleColor.danger : ConsoleColor.ok)
                            }
                        }
                        Text("Total \(GameClock.money(report.total))").font(.system(size: 18, weight: .bold))
                    } else {
                        Text("The next WA Health grant is \(game.fundingCountdown).").foregroundColor(ConsoleColor.muted)
                    }
                }
                .padding(16)
            }
            .background(ConsoleColor.bg)
            .navigationTitle("Funding")
            .toolbar { Button("Done") { dismiss() } }
        }
    }
}

struct HandoverSheet: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let items = game.handoverItems()
        NavigationStack {
            VStack(alignment: .leading, spacing: 12) {
                Text("Shift handover").font(.system(size: 28, weight: .bold))
                if items.isEmpty {
                    Text("The board is clear.").foregroundColor(ConsoleColor.muted)
                }
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    Text(item.title).padding(12).commandCard()
                }
                Button("Complete handover") { game.completeHandover() }
                    .buttonStyle(.borderedProminent)
                    .tint(ConsoleColor.amber)
                Spacer()
            }
            .padding(16)
            .background(ConsoleColor.bg)
        }
    }
}

struct ManagerScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Operations manager").font(.system(size: 28, weight: .bold))
                if let manager = game.state.manager, manager.hired {
                    Text("\(manager.name) · \(manager.style) · \(GameClock.money(manager.salary))/fortnight · fatigue \(Int(manager.fatigue))")
                    if game.state.managerMode {
                        Button("Take control") { game.takeControl() }.buttonStyle(.borderedProminent).tint(ConsoleColor.amber)
                    } else {
                        Button("Manager mode") { game.enableManagerMode() }.buttonStyle(.bordered)
                    }
                } else {
                    ForEach(["Conservative", "Balanced", "Aggressive"], id: \.self) { style in
                        Button("Hire \(style)") { game.hireManager(style: style) }.buttonStyle(.bordered)
                    }
                }
                Text("Approvals").font(.system(size: 16, weight: .bold))
                if game.state.approvals.isEmpty { Text("None waiting.").foregroundColor(ConsoleColor.muted) }
                ForEach(game.state.approvals) { item in
                    VStack(alignment: .leading) {
                        Text(item.title).font(.system(size: 15, weight: .semibold))
                        Text(item.detail).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                        HStack {
                            Button("Approve") { game.decideApproval(item.id, allow: true) }
                            Button("Decline") { game.decideApproval(item.id, allow: false) }
                        }
                    }
                    .padding(12)
                    .commandCard()
                }
                Text("Decisions").font(.system(size: 16, weight: .bold))
                ForEach(game.state.managerFeed) { note in
                    Text(note.text).font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                }
            }
            .padding(16)
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
        .navigationTitle("Manager")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct RosterScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Roster").font(.system(size: 28, weight: .bold))
                Text("Cover order: \(RosterRules.coverOrder().joined(separator: " → "))")
                    .font(.system(size: 13))
                    .foregroundColor(ConsoleColor.muted)
                ForEach(game.state.crew.filter(\.hired)) { person in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(person.name).font(.system(size: 16, weight: .semibold))
                        Text("\(person.role.rawValue) · fatigue \(Int(person.fatigue))\(person.sick ? " · sick" : "")\(person.onLeave ? " · leave" : "")\(person.overtime ? " · overtime" : "")\(person.onDuty ? " · on duty" : " · off")")
                            .font(.system(size: 12))
                            .foregroundColor(ConsoleColor.muted)
                        Text("Leave annual \(Int(person.leaveAnnual)) · sick \(Int(person.leaveSick))")
                            .font(.system(size: 12))
                            .foregroundColor(ConsoleColor.muted)
                        HStack {
                            Button("Approve leave") { game.setLeave(person.id, approve: true) }
                            Button("Deny") { game.setLeave(person.id, approve: false) }
                        }
                        .font(.system(size: 12, weight: .bold))
                    }
                    .padding(12)
                    .commandCard()
                }
                Text("Applicants").font(.system(size: 16, weight: .bold))
                ForEach(game.state.applicants) { person in
                    HStack {
                        Text("\(person.name) · \(person.role.rawValue)")
                        Spacer()
                        Button("Hire") { game.hire(person.id) }.font(.system(size: 12, weight: .bold))
                    }
                    .padding(12)
                    .commandCard()
                }
                Text("Nurses").font(.system(size: 16, weight: .bold))
                ForEach(game.state.nurses) { nurse in
                    Text("\(nurse.name) · \(nurse.role) · fatigue \(Int(nurse.fatigue))").font(.system(size: 14))
                }
                ForEach(game.state.nurseApplicants) { nurse in
                    HStack {
                        Text("\(nurse.name) · \(nurse.role)")
                        Spacer()
                        Button("Hire") { game.hireNurse(nurse.id) }
                    }
                }
                Text("Travel").font(.system(size: 16, weight: .bold))
                ForEach(game.state.secondments) { trip in
                    Text("\(trip.personName) · \(trip.phase) · \(trip.destination)").font(.system(size: 13))
                }
                SecondmentForm()
            }
            .padding(16)
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
        .navigationTitle("Roster")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct MonitorScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var patientId = ""
    @State private var consent = false
    @State private var legal = false
    @State private var note = ""

    var body: some View {
        let patients = Dictionary(grouping: game.state.incidents, by: { $0.patientId.isEmpty ? $0.id : $0.patientId })
            .compactMap { $0.value.first }
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 12) {
                Text("Post-discharge monitoring").font(.system(size: 28, weight: .bold))
                Picker("Patient", selection: $patientId) {
                    Text("Choose a patient").tag("")
                    ForEach(patients) { call in
                        Text("\(call.patientName) · \(call.number)").tag(call.patientId.isEmpty ? call.id : call.patientId)
                    }
                }
                Toggle("Consent", isOn: $consent)
                Toggle("Legal order", isOn: $legal)
                Button("Start monitoring") {
                    guard !patientId.isEmpty, let call = patients.first(where: { ($0.patientId.isEmpty ? $0.id : $0.patientId) == patientId }) else {
                        note = "Choose a patient from the board."
                        return
                    }
                    note = game.startMonitor(patientId: patientId, name: call.patientName, consent: consent, legalOrder: legal) ?? "Monitoring started."
                }
                .buttonStyle(.borderedProminent)
                .tint(ConsoleColor.amber)
                if !note.isEmpty { Text(note).foregroundColor(ConsoleColor.amber) }
                ForEach(game.state.monitors) { item in
                    VStack(alignment: .leading) {
                        Text("\(item.patientName) · \(item.patientId) · \(item.active ? "Active" : "Ended")").font(.system(size: 16, weight: .semibold))
                        Text(item.note).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                        if item.active {
                            Button("Withdraw consent") { game.withdrawMonitor(item.id) }
                        }
                    }
                    .padding(12)
                    .commandCard()
                }
            }
            .padding(16)
            .glassGroup()
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
        .navigationTitle("Monitoring")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct SecondmentForm: View {
    @EnvironmentObject private var game: GameStore
    @State private var personId = ""
    @State private var hospital = "Geraldton Hospital"

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Send someone").font(.system(size: 16, weight: .bold))
            Picker("Staff", selection: $personId) {
                Text("Choose").tag("")
                ForEach(game.state.crew.filter(\.hired)) { person in
                    Text(person.name).tag(person.id)
                }
                ForEach(game.state.nurses.filter(\.hired)) { nurse in
                    Text(nurse.name).tag(nurse.id)
                }
            }
            Picker("Hospital", selection: $hospital) {
                ForEach(game.state.hospitals) { site in
                    Text(site.name).tag(site.name)
                }
                Text("Geraldton Hospital").tag("Geraldton Hospital")
            }
            Button("Depart") {
                guard !personId.isEmpty else { return }
                game.startSecondment(personId: personId, destination: hospital)
            }
            .buttonStyle(.bordered)
            .disabled(personId.isEmpty)
        }
    }
}

struct BudgetScreen: View {
    @EnvironmentObject private var game: GameStore
    @State private var kind: VehicleClass = .bls
    @State private var chassis: ChassisMake = .sprinter
    @State private var fit: FitTier = .standard
    @State private var used = false
    @State private var finance = false
    @State private var building: BuildingKind = .station
    @State private var buildingFit: FitTier = .standard
    @State private var remote = false
    @State private var lease = false
    @State private var note = ""

    private var quote: VehicleQuote {
        EconomyRules.quote(kind: kind, chassis: chassis, fit: fit, used: used)
    }

    private var buildingQuote: BuildingQuote {
        EconomyRules.building(kind: building, fit: buildingFit, remote: remote, lease: lease)
    }

    private var profile: ServiceProfile {
        ServiceProfile(
            crews: game.state.crew.filter(\.hired).count,
            dispatchers: game.state.dispatchers.filter(\.hired).count,
            nurses: game.state.nurses.filter(\.hired).count,
            ambulances: game.state.vehicles.count,
            stations: max(1, game.state.stations.count)
        )
    }

    private var plannedFortnight: Double {
        EconomyRules.payroll(
            profile,
            coroners: game.state.coronerStaff.filter(\.hired).count,
            manager: game.state.manager?.hired == true,
            overtimeCrews: game.state.crew.filter { $0.hired && $0.overtime }.count
        ) + EconomyRules.runningCosts(profile, rent: game.state.fortnightRent)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Fleet & buildings").font(.system(size: 28, weight: .bold))
                Text("Balance \(GameClock.money(game.state.money))")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(ConsoleColor.ok)
                Text("Fortnight grant \(GameClock.money(EconomyRules.fortnightGrant)). Salaries and running costs about \(GameClock.money(plannedFortnight)).")
                    .font(.system(size: 13))
                    .foregroundColor(ConsoleColor.muted)
                vehicleShop
                buildingShop
                if !note.isEmpty {
                    Text(note).font(.system(size: 13, weight: .semibold)).foregroundColor(ConsoleColor.amber)
                }
            }
            .padding(16)
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
        .navigationTitle("Budget")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var vehicleShop: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Vehicles").font(.system(size: 16, weight: .bold))
            picker("Class", VehicleClass.allCases, title: \.title, selection: $kind)
            picker("Chassis", ChassisMake.allCases, title: \.title, selection: $chassis)
            picker("Fit-out", FitTier.allCases, title: \.title, selection: $fit)
            Toggle("Used", isOn: $used).tint(ConsoleColor.amber)
            Toggle("Finance over 8 fortnights", isOn: $finance).tint(ConsoleColor.amber)
            Text("\(GameClock.money(quote.price)) · reliability \(Int(quote.reliability * 100))% · \(String(format: "%.1f", quote.litresPer100)) L/100 · \(Int(quote.topKmh)) km/h · outcome +\(Int(quote.outcomeBonus))")
                .font(.system(size: 12))
                .foregroundColor(ConsoleColor.muted)
            if finance {
                Text("Repayment \(GameClock.money(EconomyRules.repayment(principal: quote.price))) each fortnight.")
                    .font(.system(size: 12))
                    .foregroundColor(ConsoleColor.muted)
            }
            Button(quote.price <= game.state.money || finance ? "Buy \(kind.title)" : "Short \(GameClock.money(quote.price - game.state.money))") {
                note = game.buyQuotedVehicle(kind: kind, chassis: chassis, fit: fit, used: used, finance: finance) ?? "\(kind.title) added to the fleet."
            }
            .buttonStyle(.borderedProminent)
            .tint(ConsoleColor.amber)
        }
        .padding(12)
        .commandCard()
    }

    private var buildingShop: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Buildings").font(.system(size: 16, weight: .bold))
            picker("Building", BuildingKind.allCases, title: \.title, selection: $building)
            picker("Fit-out", FitTier.allCases, title: \.title, selection: $buildingFit)
            Toggle("Remote site", isOn: $remote).tint(ConsoleColor.amber)
            Toggle("Lease", isOn: $lease).tint(ConsoleColor.amber)
            Text("Upfront \(GameClock.money(buildingQuote.upfront)) · rent \(GameClock.money(buildingQuote.fortnightRent))/fortnight · \(buildingQuote.bays) bays")
                .font(.system(size: 12))
                .foregroundColor(ConsoleColor.muted)
            Button(buildingQuote.upfront <= game.state.money ? "Buy \(building.title)" : "Short \(GameClock.money(buildingQuote.upfront - game.state.money))") {
                note = game.buyQuotedBuilding(kind: building, fit: buildingFit, remote: remote, lease: lease) ?? "\(building.title) is open."
            }
            .buttonStyle(.borderedProminent)
            .tint(ConsoleColor.ok)
        }
        .padding(12)
        .commandCard()
    }

    private func picker<T: Identifiable & Hashable>(_ label: String, _ options: [T], title: KeyPath<T, String>, selection: Binding<T>) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.system(size: 12, weight: .semibold)).foregroundColor(ConsoleColor.muted)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack {
                    ForEach(options) { option in
                        Button(option[keyPath: title]) { selection.wrappedValue = option }
                            .font(.system(size: 12, weight: .bold))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(selection.wrappedValue == option ? ConsoleColor.amber.opacity(0.35) : Color.white.opacity(0.06)))
                    }
                }
            }
        }
    }
}

struct CoronerScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Coroner").font(.system(size: 28, weight: .bold))
                if game.state.coronerCases.isEmpty {
                    Text("No open coronial cases.")
                        .foregroundColor(ConsoleColor.muted)
                }
                ForEach(game.state.coronerCases) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(item.number) · \(item.status)").font(.system(size: 16, weight: .semibold))
                        Text(item.circumstances).font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                        ForEach(item.timeline) { event in
                            Text("\(event.step) · \(event.actor)")
                                .font(.system(size: 12))
                                .foregroundColor(ConsoleColor.muted)
                        }
                        HStack {
                            if !item.manual {
                                Button("Take over") { game.takeOverCoronerCase(item.id) }
                                    .font(.system(size: 12, weight: .bold))
                            }
                            Button("Advance") { game.advanceCoroner(item.id) }
                                .font(.system(size: 12, weight: .bold))
                        }
                    }
                    .padding(12)
                    .commandCard()
                }
                Text("Applicants")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(ConsoleColor.muted)
                ForEach(game.state.coronerApplicants) { person in
                    HStack {
                        VStack(alignment: .leading) {
                            Text(person.name).font(.system(size: 16, weight: .semibold))
                            Text(person.role).font(.system(size: 12)).foregroundColor(ConsoleColor.muted)
                        }
                        Spacer()
                        Button("Hire") { game.hireCoroner(person.id) }
                            .font(.system(size: 12, weight: .bold))
                    }
                    .padding(12)
                    .commandCard()
                }
            }
            .padding(16)
        }
        .background(ConsoleColor.bg.ignoresSafeArea())
        .navigationTitle("Coroner")
        .navigationBarTitleDisplayMode(.inline)
    }
}
