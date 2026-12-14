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
                            Text("Skill \(Int(person.skill)) · \(person.trait)")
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
            crews: game.state.crew.filter { $0.hired && $0.onDuty }.count,
            dispatchers: game.state.dispatchers.filter { $0.hired && $0.onDuty }.count,
            nurses: game.state.nurses.filter { $0.hired && $0.onDuty }.count,
            ambulances: game.state.vehicles.count,
            stations: max(1, game.state.stations.count)
        )
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                Text("Fleet & buildings").font(.system(size: 28, weight: .bold))
                Text("Balance \(GameClock.money(game.state.money))")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundColor(ConsoleColor.ok)
                Text("Fortnight grant \(GameClock.money(EconomyRules.fortnightGrant)). Running costs about \(GameClock.money(EconomyRules.fortnightRecurring(profile, rent: game.state.fortnightRent))).")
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
                        if !item.manual {
                            Button("Take over") { game.takeOverCoronerCase(item.id) }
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
