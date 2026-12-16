import SwiftUI

struct RootView: View {
    @EnvironmentObject private var game: GameStore
    @State private var tab = Desk.dispatch

    private var pending: Int {
        game.state.incidents.filter { $0.status == .pending }.count
    }

    var body: some View {
        let _ = game.revision
        Group {
            if game.carMode, game.state.place != nil {
                NavigationStack {
                    VehicleDisplay()
                        .navigationTitle("Vehicle")
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Close") { game.toggleCar() }
                            }
                        }
                }
            } else if #available(iOS 18, *) {
                AppleTabBar(tab: $tab, pending: pending)
            } else {
                LegacyTabBar(tab: $tab, pending: pending)
            }
        }
        .onAppear { ThemeStore.index = game.themeIndex }
        .onChange(of: game.themeIndex) { value in
            ThemeStore.index = value
        }
        .sheet(item: sheetBinding) { sheet in
            NavigationStack {
                sheetView(sheet)
            }
            .environmentObject(game)
            .tint(ConsoleColor.readableAccent)
            .presentationDragIndicator(.visible)
            .presentationDetents(sheet == .detail || sheet == .create ? [.medium, .large] : [.large])
            .onAppear {
                if sheet == .funding || sheet == .handover { game.pauseForOverlay(true) }
            }
            .onDisappear {
                if sheet == .handover && game.state.handoverDue { game.skipHandover() }
                game.pauseForOverlay(false)
            }
        }
        .tint(ConsoleColor.readableAccent)
        .dynamicTypeSize(textSize)
    }

    private var textSize: DynamicTypeSize {
        switch game.state.textStep {
        case 0: return .xSmall
        case 1: return .small
        case 2: return .medium
        case 3: return .large
        case 4: return .xLarge
        default: return .xxLarge
        }
    }

    private var sheetBinding: Binding<DeskSheet?> {
        Binding(
            get: {
                if game.state.handoverDue { return .handover }
                if game.fundingOpen { return .funding }
                if game.detailOpen { return .detail }
                if game.createOpen { return .create }
                return nil
            },
            set: { next in
                game.fundingOpen = next == .funding
                game.detailOpen = next == .detail
                game.createOpen = next == .create
                if next != .handover && game.state.handoverDue { game.skipHandover() }
            }
        )
    }

    @ViewBuilder
    private func sheetView(_ sheet: DeskSheet) -> some View {
        switch sheet {
        case .create: CreateIncidentSheet()
        case .detail: IncidentDetailSheet(callId: game.selectedCallId ?? "")
        case .funding: FundingReportSheet()
        case .handover: HandoverSheet()
        }
    }
}

@available(iOS 18, *)
private struct AppleTabBar: View {
    @Binding var tab: Desk
    var pending: Int

    var body: some View {
        TabView(selection: $tab) {
            Tab("Dispatch", systemImage: "map", value: Desk.dispatch) {
                DispatchHome()
            }
            .badge(pending)
            Tab("Radio", systemImage: "antenna.radiowaves.left.and.right", value: Desk.radio) {
                RadioLogScreen()
            }
            Tab("Search", systemImage: "magnifyingglass", value: Desk.search) {
                SearchScreen()
            }
            Tab("Reports", systemImage: "doc.text", value: Desk.reports) {
                ReportsScreen()
            }
            Tab("Tools", systemImage: "square.grid.2x2", value: Desk.tools) {
                ToolsScreen()
            }
        }
    }
}

private struct LegacyTabBar: View {
    @Binding var tab: Desk
    var pending: Int

    var body: some View {
        TabView(selection: $tab) {
            DispatchHome().tabItem { Label("Dispatch", systemImage: "map") }.tag(Desk.dispatch).badge(pending)
            RadioLogScreen().tabItem { Label("Radio", systemImage: "antenna.radiowaves.left.and.right") }.tag(Desk.radio)
            SearchScreen().tabItem { Label("Search", systemImage: "magnifyingglass") }.tag(Desk.search)
            ReportsScreen().tabItem { Label("Reports", systemImage: "doc.text") }.tag(Desk.reports)
            ToolsScreen().tabItem { Label("Tools", systemImage: "square.grid.2x2") }.tag(Desk.tools)
        }
    }
}

enum DeskSheet: String, Identifiable {
    case create, detail, funding, handover
    var id: String { rawValue }
}
