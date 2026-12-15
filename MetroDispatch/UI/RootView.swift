import SwiftUI

struct RootView: View {
    @EnvironmentObject private var game: GameStore
    @State private var tab = Desk.dispatch

    var body: some View {
        let _ = game.revision
        ZStack(alignment: .bottom) {
            ConsoleColor.bg.ignoresSafeArea()
            if game.carMode, game.state.place != nil {
                VehicleDisplay()
            } else {
                Group {
                    switch tab {
                    case .dispatch: DispatchHome()
                    case .radio: RadioLogScreen()
                    case .search: SearchScreen()
                    case .reports: ReportsScreen()
                    case .tools: ToolsScreen()
                    case .fleet: FleetBoard()
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                CommandTabBar(tab: $tab, badge: game.state.incidents.filter { $0.status == .pending }.count)
            }
        }
        .preferredColorScheme(.dark)
        .onAppear { ThemeStore.index = game.themeIndex }
        .onChange(of: game.themeIndex) { value in
            ThemeStore.index = value
        }
        .sheet(item: sheetBinding) { sheet in
            sheetView(sheet)
                .environmentObject(game)
                .glassGroup()
                .commandCard()
                .onAppear {
                    if sheet == .funding || sheet == .handover { game.pauseForOverlay(true) }
                }
                .onDisappear {
                    if sheet == .handover && game.state.handoverDue { game.skipHandover() }
                    game.pauseForOverlay(false)
                }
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

enum DeskSheet: String, Identifiable {
    case create, detail, funding, handover
    var id: String { rawValue }
}
