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
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                CommandTabBar(tab: $tab, badge: game.state.incidents.filter { $0.status == .pending }.count)
            }
        }
        .preferredColorScheme(.dark)
        .sheet(isPresented: Binding(get: { game.createOpen }, set: { game.createOpen = $0 })) {
            CreateIncidentSheet().environmentObject(game)
        }
        .sheet(isPresented: Binding(get: { game.detailOpen }, set: { game.detailOpen = $0 })) {
            IncidentDetailSheet(callId: game.selectedCallId ?? "").environmentObject(game)
        }
    }
}
