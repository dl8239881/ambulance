import SwiftUI

struct StaffScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        List {
            Section("On shift") {
                ForEach(game.state.dispatchers) { person in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(person.name).font(.headline)
                        Text("Skill \(Int(person.skill)) · fatigue \(Int(person.fatigue)) · \(person.trait)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Button("Release", role: .destructive) { game.releaseDispatcher(person.id) }
                    }
                }
            }
            Section("Applicants") {
                ForEach(game.state.dispatcherApplicants) { person in
                    Button("Hire \(person.name)") { game.hireDispatcher(person.id) }
                    Text("\(person.trait) · \(GameClock.money(person.salary))/hr")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Staff")
    }
}

struct FundingReportSheet: View {
    @EnvironmentObject private var game: GameStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        List {
            if let report = game.latestReport {
                Section {
                    Text(report.note).foregroundStyle(.secondary)
                    ForEach(report.lines, id: \.label) { line in
                        LabeledContent(line.label, value: GameClock.money(line.amount))
                    }
                    LabeledContent("Total", value: GameClock.money(report.total))
                }
            } else {
                Section {
                    Text("The next WA Health grant is \(game.fundingCountdown).")
                }
            }
        }
        .navigationTitle("Funding")
        .toolbar { Button("Done") { dismiss() } }
    }
}

struct HandoverSheet: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        let items = game.handoverItems()
        List {
            Section("Checklist") {
                if items.isEmpty {
                    Text("The board is clear.")
                } else {
                    ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                        Text(item.title)
                    }
                }
            }
            Section {
                Button("Complete handover") { game.completeHandover() }
            }
        }
        .navigationTitle("Handover")
    }
}

struct ManagerScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        List {
            Section("Manager") {
                if let manager = game.state.manager, manager.hired {
                    LabeledContent("Name", value: manager.name)
                    LabeledContent("Style", value: manager.style)
                    LabeledContent("Salary", value: "\(GameClock.money(manager.salary))/fortnight")
                    LabeledContent("Fatigue", value: "\(Int(manager.fatigue))")
                    if game.state.managerMode {
                        Button("Take control") { game.takeControl() }
                    } else {
                        Button("Manager mode") { game.enableManagerMode() }
                    }
                } else {
                    ForEach(["Conservative", "Balanced", "Aggressive"], id: \.self) { style in
                        Button("Hire \(style)") { game.hireManager(style: style) }
                    }
                }
            }
            Section("Approvals") {
                if game.state.approvals.isEmpty {
                    Text("None waiting.")
                }
                ForEach(game.state.approvals) { item in
                    VStack(alignment: .leading) {
                        Text(item.title).font(.headline)
                        Text(item.detail).font(.subheadline).foregroundStyle(.secondary)
                        HStack {
                            Button("Approve") { game.decideApproval(item.id, allow: true) }
                            Button("Decline", role: .destructive) { game.decideApproval(item.id, allow: false) }
                        }
                    }
                }
            }
            Section("Decisions") {
                ForEach(game.state.managerFeed) { note in
                    Text(note.text)
                }
            }
        }
        .navigationTitle("Manager")
    }
}

struct RosterScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        List {
            Section {
                Text("Cover order: \(RosterRules.coverOrder().joined(separator: " → "))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
            Section("Crew") {
                ForEach(game.state.crew.filter(\.hired)) { person in
                    VStack(alignment: .leading, spacing: 4) {
                        Text(person.name).font(.headline)
                        Text("\(person.role.rawValue) · fatigue \(Int(person.fatigue))\(person.sick ? " · sick" : "")\(person.onLeave ? " · leave" : "")\(person.overtime ? " · overtime" : "")\(person.onDuty ? " · on duty" : " · off")")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        Text("Leave annual \(Int(person.leaveAnnual)) · sick \(Int(person.leaveSick))")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                        HStack {
                            Button("Approve leave") { game.setLeave(person.id, approve: true) }
                            Button("Deny") { game.setLeave(person.id, approve: false) }
                        }
                    }
                }
            }
            Section("Applicants") {
                ForEach(game.state.applicants) { person in
                    Button("Hire \(person.name)") { game.hire(person.id) }
                    Text("\(person.role.rawValue)").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Section("Nurses") {
                ForEach(game.state.nurses) { nurse in
                    Text("\(nurse.name) · \(nurse.role) · fatigue \(Int(nurse.fatigue))")
                }
                ForEach(game.state.nurseApplicants) { nurse in
                    Button("Hire \(nurse.name)") { game.hireNurse(nurse.id) }
                }
            }
            Section("Travel") {
                ForEach(game.state.secondments) { trip in
                    Text("\(trip.personName) · \(trip.phase) · \(trip.destination)")
                }
                SecondmentForm()
            }
        }
        .navigationTitle("Roster")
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
            .compactMap(\.value.first)
        Form {
            Section("Patient") {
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
                if !note.isEmpty { Text(note).foregroundStyle(.secondary) }
            }
            Section("Active") {
                ForEach(game.state.monitors) { item in
                    VStack(alignment: .leading) {
                        Text(item.patientName).font(.headline)
                        Text("\(item.patientId) · \(item.active ? "Active" : "Ended") · \(item.note)")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                        if item.active {
                            Button("Withdraw consent") { game.withdrawMonitor(item.id) }
                        }
                    }
                }
            }
        }
        .navigationTitle("Monitoring")
    }
}

struct SecondmentForm: View {
    @EnvironmentObject private var game: GameStore
    @State private var personId = ""
    @State private var hospital = "Geraldton Hospital"

    var body: some View {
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
        .disabled(personId.isEmpty)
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
        Form {
            Section("Budget") {
                LabeledContent("Balance", value: GameClock.money(game.state.money))
                LabeledContent("Fortnight grant", value: GameClock.money(EconomyRules.fortnightGrant))
                LabeledContent("Planned costs", value: GameClock.money(plannedFortnight))
                if !note.isEmpty { Text(note).foregroundStyle(.secondary) }
            }
            Section("Vehicle") {
                Picker("Class", selection: $kind) {
                    ForEach(VehicleClass.allCases) { Text($0.title).tag($0) }
                }
                Picker("Chassis", selection: $chassis) {
                    ForEach(ChassisMake.allCases) { Text($0.title).tag($0) }
                }
                Picker("Fit-out", selection: $fit) {
                    ForEach(FitTier.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Used", isOn: $used)
                Toggle("Finance over 8 fortnights", isOn: $finance)
                LabeledContent("Price", value: GameClock.money(quote.price))
                Text("Reliability \(Int(quote.reliability * 100))% · \(String(format: "%.1f", quote.litresPer100)) L/100 · \(Int(quote.topKmh)) km/h · outcome +\(Int(quote.outcomeBonus))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                if finance {
                    LabeledContent("Repayment", value: "\(GameClock.money(EconomyRules.repayment(principal: quote.price))) / fortnight")
                }
                Button(quote.price <= game.state.money || finance ? "Buy \(kind.title)" : "Short \(GameClock.money(quote.price - game.state.money))") {
                    note = game.buyQuotedVehicle(kind: kind, chassis: chassis, fit: fit, used: used, finance: finance) ?? "\(kind.title) added to the fleet."
                }
            }
            Section("Building") {
                Picker("Building", selection: $building) {
                    ForEach(BuildingKind.allCases) { Text($0.title).tag($0) }
                }
                Picker("Fit-out", selection: $buildingFit) {
                    ForEach(FitTier.allCases) { Text($0.title).tag($0) }
                }
                Toggle("Remote site", isOn: $remote)
                Toggle("Lease", isOn: $lease)
                LabeledContent("Upfront", value: GameClock.money(buildingQuote.upfront))
                LabeledContent("Rent", value: "\(GameClock.money(buildingQuote.fortnightRent)) / fortnight")
                LabeledContent("Bays", value: "\(buildingQuote.bays)")
                Button(buildingQuote.upfront <= game.state.money ? "Buy \(building.title)" : "Short \(GameClock.money(buildingQuote.upfront - game.state.money))") {
                    note = game.buyQuotedBuilding(kind: building, fit: buildingFit, remote: remote, lease: lease) ?? "\(building.title) is open."
                }
            }
        }
        .navigationTitle("Fleet & buildings")
    }
}

struct CoronerScreen: View {
    @EnvironmentObject private var game: GameStore

    var body: some View {
        List {
            Section("Cases") {
                if game.state.coronerCases.isEmpty {
                    Text("No open coronial cases.")
                }
                ForEach(game.state.coronerCases) { item in
                    VStack(alignment: .leading, spacing: 6) {
                        Text("\(item.number) · \(item.status)").font(.headline)
                        Text(item.circumstances).font(.subheadline).foregroundStyle(.secondary)
                        ForEach(item.timeline) { event in
                            Text("\(event.step) · \(event.actor)")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        if !item.manual {
                            Button("Take over") { game.takeOverCoronerCase(item.id) }
                        }
                        Button("Advance") { game.advanceCoroner(item.id) }
                    }
                }
            }
            Section("Applicants") {
                ForEach(game.state.coronerApplicants) { person in
                    Button("Hire \(person.name)") { game.hireCoroner(person.id) }
                    Text(person.role).font(.subheadline).foregroundStyle(.secondary)
                }
            }
        }
        .navigationTitle("Coroner")
    }
}
