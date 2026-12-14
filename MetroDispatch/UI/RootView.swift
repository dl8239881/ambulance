import SwiftUI

enum ConsoleColor {
    static let bg = Color(red: 0.027, green: 0.043, blue: 0.071)
    static let panel = Color(red: 0.07, green: 0.09, blue: 0.14)
    static let line = Color(red: 0.16, green: 0.22, blue: 0.32)
    static let gold = Color(red: 0.878, green: 0.757, blue: 0.478)
    static let teal = Color(red: 0.494, green: 0.878, blue: 0.776)
    static let muted = Color(red: 0.604, green: 0.686, blue: 0.776)
    static let danger = Color(red: 1, green: 0.42, blue: 0.42)

    static func priority(_ priority: Priority) -> Color {
        switch priority {
        case .p1: return Color(red: 1, green: 0.35, blue: 0.35)
        case .p2: return Color(red: 1, green: 0.62, blue: 0.11)
        case .p3: return Color(red: 1, green: 0.82, blue: 0.4)
        case .p4: return Color(red: 0.49, green: 0.78, blue: 1)
        }
    }

    static func status(_ status: UnitStatus) -> Color {
        switch status {
        case .available: return Color(red: 0.24, green: 0.84, blue: 0.55)
        case .enroute: return Color(red: 0.3, green: 0.64, blue: 1)
        case .onscene: return Color(red: 1, green: 0.69, blue: 0.13)
        case .transporting: return Color(red: 0.75, green: 0.52, blue: 0.99)
        case .athospital: return Color(red: 0.4, green: 0.91, blue: 0.98)
        case .returning: return Color(red: 0.58, green: 0.64, blue: 0.72)
        case .meal: return Color(red: 0.96, green: 0.73, blue: 0.26)
        case .maintenance, .outfuel: return danger
        case .offduty: return Color(red: 0.39, green: 0.45, blue: 0.55)
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var game: GameStore
    @State private var query = ""
    @State private var tab = ConsoleTab.calls
    @State private var tall = false

    private let quick = [
        ("Perth, Western Australia", "Perth"),
        ("London, United Kingdom", "London"),
        ("Singapore", "Singapore"),
        ("Toronto, Canada", "Toronto"),
        ("Nairobi, Kenya", "Nairobi")
    ]

    var body: some View {
        let _ = game.revision
        Group {
            if game.carMode, game.state.place != nil {
                VehicleDisplay()
            } else {
                console
            }
        }
        .preferredColorScheme(.dark)
    }

    private var console: some View {
        GeometryReader { geo in
            let landscape = geo.size.width > geo.size.height && geo.size.height < 520
            ZStack {
                ConsoleColor.bg.ignoresSafeArea()
                if landscape {
                    HStack(spacing: 0) {
                        mapStack
                        if game.state.place != nil {
                            sheet.frame(width: min(400, geo.size.width * 0.46))
                        }
                    }
                } else {
                    ZStack(alignment: .bottom) {
                        mapStack
                        if game.state.place != nil {
                            sheet.frame(height: geo.size.height * (tall ? 0.76 : 0.48))
                        }
                    }
                }
                if game.state.place == nil { startCard }
                if let alert = game.alert, alert.until > Date() { liveAlert(alert) }
            }
        }
        .preferredColorScheme(.dark)
    }

    private var mapStack: some View {
        ZStack(alignment: .top) {
            MapBoard().ignoresSafeArea()
            VStack(alignment: .leading, spacing: 8) {
                topBar
                livePill
            }
            .padding(.horizontal, 12)
            .padding(.top, 8)
        }
    }

    private var topBar: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                BadgeMark(size: 36)
                VStack(alignment: .leading, spacing: 0) {
                    Text("Metro Ambulance Dispatch").font(.custom("AvenirNext-DemiBold", size: 15))
                    Text(game.state.place?.name ?? "Choose a city").font(.custom("AvenirNext-Medium", size: 12)).foregroundColor(ConsoleColor.muted)
                }
                Spacer(minLength: 4)
                VStack(alignment: .trailing, spacing: 0) {
                    Text(GameClock.text(game.state.simSeconds)).font(.system(.body, design: .monospaced)).foregroundColor(ConsoleColor.gold)
                    Text(GameClock.money(game.state.money)).font(.custom("AvenirNext-DemiBold", size: 14))
                }
            }
            HStack(spacing: 6) {
                speedButton(0, "Pause")
                speedButton(1, "1×")
                speedButton(2, "2×")
                speedButton(4, "4×")
            }
            Text("Game — not a real service, and not affiliated with any provider or manufacturer.")
                .font(.system(size: 11))
                .foregroundColor(ConsoleColor.muted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .background(ConsoleColor.bg.opacity(0.88))
        .clipShape(RoundedRectangle(cornerRadius: 14))
    }

    private var livePill: some View {
        let top = game.summary()
        return HStack(spacing: 8) {
            Circle().fill(ConsoleColor.teal).frame(width: 8, height: 8)
            Text(top.priority).font(.custom("AvenirNext-DemiBold", size: 12)).foregroundColor(ConsoleColor.gold)
            Text(top.title).font(.system(size: 12)).lineLimit(1)
            Text(top.body).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(1)
        }
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, minHeight: 36, alignment: .leading)
        .background(ConsoleColor.panel.opacity(0.92))
        .clipShape(Capsule())
        .overlay(Capsule().stroke(ConsoleColor.line))
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(top.priority). \(top.title). \(top.body)")
    }

    private var sheet: some View {
        VStack(spacing: 8) {
            Button { tall.toggle() } label: {
                Capsule().fill(ConsoleColor.line).frame(width: 48, height: 4)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Resize panel")
            if let callId = game.selectedCallId, game.state.incidents.contains(where: { $0.id == callId }) {
                CallCard(callId: callId)
            } else if let unitId = game.selectedUnitId, game.state.vehicles.contains(where: { $0.id == unitId }) {
                UnitCard(unitId: unitId)
            } else {
                Picker("Section", selection: $tab) {
                    Text("Calls").tag(ConsoleTab.calls)
                    Text("Units").tag(ConsoleTab.units)
                    Text("Radio").tag(ConsoleTab.radio)
                    Text("Crew").tag(ConsoleTab.crew)
                    Text("Fleet").tag(ConsoleTab.fleet)
                }
                .pickerStyle(.segmented)
                Group {
                    switch tab {
                    case .calls: CallList()
                    case .units: UnitList()
                    case .radio: RadioPanel()
                    case .crew: CrewPanel()
                    case .fleet: FleetPanel()
                    }
                }
            }
            Text("Game only. Not a real ambulance service and not affiliated with any provider. Maps and roads by Apple.")
                .font(.system(size: 10))
                .foregroundColor(ConsoleColor.muted)
        }
        .padding(.horizontal, 10)
        .padding(.bottom, 8)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background(ConsoleColor.panel.opacity(0.96))
    }

    private var startCard: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                BadgeMark(size: 84)
                Text("Metro Ambulance Dispatch").font(.custom("AvenirNext-DemiBold", size: 28))
                Text("Run a fictional ambulance control room on a real map. Search any town, place stations, and send crews along real roads.")
                    .foregroundColor(ConsoleColor.muted)
                Text("Metro Ambulance Dispatch is a game. It is not a real emergency service and is not affiliated with any ambulance service, government agency, or equipment manufacturer. Do not use it for an emergency.")
                    .font(.system(size: 13))
                    .foregroundColor(ConsoleColor.muted)
                HStack {
                    TextField("Search a city or town", text: $query)
                        .textInputAutocapitalization(.words)
                        .submitLabel(.search)
                        .padding(12)
                        .background(Color.black.opacity(0.35))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                        .onSubmit { game.search(query) }
                    Button(game.searching || game.loadingPlace ? "Loading…" : "Search") { game.search(query) }
                        .buttonStyle(.borderedProminent)
                        .disabled(game.loadingPlace)
                }
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack {
                        ForEach(quick, id: \.1) { item in
                            Button(item.1) { game.quick(item.0) }
                                .buttonStyle(.bordered)
                                .disabled(game.loadingPlace)
                        }
                    }
                }
                ForEach(game.searchHits) { hit in
                    Button { game.choose(hit) } label: {
                        VStack(alignment: .leading) {
                            Text(hit.name).font(.custom("AvenirNext-DemiBold", size: 16))
                            Text(hit.label).font(.system(size: 12)).foregroundColor(ConsoleColor.muted).lineLimit(2)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(10)
                        .background(Color.black.opacity(0.25))
                        .clipShape(RoundedRectangle(cornerRadius: 12))
                    }
                    .buttonStyle(.plain)
                }
                if let error = game.loadError {
                    Text(error).foregroundColor(ConsoleColor.danger)
                }
                if let resume = game.bootResume {
                    Button("Resume \(resume.place) · \(resume.clock)") { _ = game.load() }
                        .buttonStyle(.bordered)
                }
            }
            .padding(16)
        }
        .background(ConsoleColor.bg.opacity(0.94))
        .clipShape(RoundedRectangle(cornerRadius: 18))
        .padding(.horizontal, 12)
        .padding(.top, 150)
        .padding(.bottom, 12)
    }

    private func liveAlert(_ alert: LiveAlert) -> some View {
        Button {
            if let open = game.state.incidents.first(where: { $0.status != .closed }) { game.selectCall(open.id) }
        } label: {
            HStack {
                Circle().fill(ConsoleColor.priority(alert.priority)).frame(width: 10, height: 10)
                VStack(alignment: .leading) {
                    Text(alert.title).font(.custom("AvenirNext-DemiBold", size: 16))
                    Text(alert.body).font(.system(size: 13)).foregroundColor(ConsoleColor.muted)
                }
                Spacer()
            }
            .padding(12)
            .background(Color(red: 0.1, green: 0.06, blue: 0.08))
            .clipShape(RoundedRectangle(cornerRadius: 14))
            .overlay(RoundedRectangle(cornerRadius: 14).stroke(ConsoleColor.priority(alert.priority)))
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 16)
        .padding(.top, 210)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private func speedButton(_ speed: Int, _ title: String) -> some View {
        Button(title) { game.setSpeed(speed) }
            .font(.custom("AvenirNext-DemiBold", size: 14))
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(game.state.speed == speed ? ConsoleColor.line : Color.black.opacity(0.25))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(RoundedRectangle(cornerRadius: 10).stroke(game.state.speed == speed ? ConsoleColor.gold : ConsoleColor.line))
    }
}

enum ConsoleTab: Hashable {
    case calls, units, radio, crew, fleet
}

struct BadgeMark: View {
    var size: CGFloat = 36
    var body: some View {
        ZStack {
            ShieldShape().fill(LinearGradient(colors: [Color(red: 0.11, green: 0.31, blue: 0.45), Color(red: 0.05, green: 0.11, blue: 0.19)], startPoint: .top, endPoint: .bottom))
            ShieldShape().stroke(ConsoleColor.gold, lineWidth: max(1.5, size / 24))
            HeartLine().stroke(Color.white, style: StrokeStyle(lineWidth: max(1.6, size / 20), lineCap: .round, lineJoin: .round))
                .padding(size * 0.22)
        }
        .frame(width: size, height: size)
        .accessibilityLabel("Metro Ambulance Dispatch badge")
    }
}

struct ShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.04))
        path.addLine(to: CGPoint(x: rect.maxX * 0.88, y: rect.height * 0.18))
        path.addLine(to: CGPoint(x: rect.maxX * 0.88, y: rect.height * 0.58))
        path.addQuadCurve(to: CGPoint(x: rect.midX, y: rect.maxY * 0.96), control: CGPoint(x: rect.maxX * 0.88, y: rect.maxY * 0.88))
        path.addQuadCurve(to: CGPoint(x: rect.maxX * 0.12, y: rect.height * 0.58), control: CGPoint(x: rect.maxX * 0.12, y: rect.maxY * 0.88))
        path.addLine(to: CGPoint(x: rect.maxX * 0.12, y: rect.height * 0.18))
        path.closeSubpath()
        return path
    }
}

struct HeartLine: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.width * 0.28, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.width * 0.4, y: rect.height * 0.15))
        path.addLine(to: CGPoint(x: rect.width * 0.55, y: rect.height * 0.85))
        path.addLine(to: CGPoint(x: rect.width * 0.68, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}
