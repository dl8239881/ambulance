import CarPlay
import UIKit

final class CarPlaySceneDelegate: UIResponder, CPTemplateApplicationSceneDelegate {
    private var interfaceController: CPInterfaceController?
    private var lastHash = ""

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didConnect interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        NotificationCenter.default.addObserver(self, selector: #selector(reload), name: .metroSnapshot, object: nil)
        reload()
    }

    func templateApplicationScene(_ templateApplicationScene: CPTemplateApplicationScene, didDisconnectInterfaceController interfaceController: CPInterfaceController) {
        self.interfaceController = nil
        NotificationCenter.default.removeObserver(self)
    }

    @objc private func reload() {
        guard let interfaceController else { return }
        let board = BoardStore.load()
        let hash = "\(board.pending.count)|\(board.top.title)|\(board.units.map(\.status).joined(separator: ","))"
        guard hash != lastHash || lastHash.isEmpty else { return }
        lastHash = hash
        let mapTemplate = CPMapTemplate()
        mapTemplate.tabTitle = "Map"
        mapTemplate.tabImage = UIImage(systemName: "map.fill")
        let styleButton = CPMapButton { _ in
            GameStore.shared.cycleMapStyle()
        }
        styleButton.image = UIImage(systemName: "square.stack.3d.up.fill")
        mapTemplate.mapButtons = [styleButton]
        let calls = CPListTemplate(title: "Incidents", sections: [CPListSection(items: callItems(board))])
        calls.tabTitle = "Incidents"
        calls.tabImage = UIImage(systemName: "staroflife.fill")
        let units = CPListTemplate(title: "Units", sections: [CPListSection(items: unitItems(board))])
        units.tabTitle = "Units"
        units.tabImage = UIImage(systemName: "cross.case.fill")
        let radio = CPListTemplate(title: "Radio", sections: [CPListSection(items: radioItems())])
        radio.tabTitle = "Radio"
        radio.tabImage = UIImage(systemName: "antenna.radiowaves.left.and.right")
        let tabs = CPTabBarTemplate(templates: [mapTemplate, calls, units, radio])
        interfaceController.setRootTemplate(tabs, animated: true, completion: nil)
    }

    private func callItems(_ board: BoardSnapshot) -> [CPListItem] {
        if board.pending.isEmpty {
            let idle = CPListItem(text: "No calls waiting", detailText: board.place.isEmpty ? "PSCore EMS" : board.place)
            idle.handler = { _, done in done() }
            return [idle]
        }
        return board.pending.map { call in
            let address = call.address.count > 80 ? String(call.address.prefix(80)) : call.address
            let item = CPListItem(text: "P\(call.priority) \(call.type)", detailText: "\(call.number) · \(address)")
            item.handler = { _, done in
                let unit = board.units.first { $0.status == "available" }
                NotificationCenter.default.post(name: .metroCommand, object: nil, userInfo: [
                    "action": "assign",
                    "incidentId": call.id,
                    "unitId": unit?.id ?? "",
                    "code": call.priority <= 2 ? 1 : 2
                ])
                done()
            }
            return item
        }
    }

    private func unitItems(_ board: BoardSnapshot) -> [CPListItem] {
        if board.units.isEmpty {
            let none = CPListItem(text: "No units", detailText: "Open a city on the phone")
            none.handler = { _, done in done() }
            return [none]
        }
        return board.units.map { unit in
            let item = CPListItem(text: unit.callsign, detailText: "\(unit.status) · fuel \(unit.fuel)%")
            item.handler = { _, done in done() }
            return item
        }
    }

    private func radioItems() -> [CPListItem] {
        let item = CPListItem(text: "Status check", detailText: "Key the radio")
        item.handler = { _, done in
            NotificationCenter.default.post(name: .metroCommand, object: nil, userInfo: ["action": "ptt"])
            done()
        }
        return [item]
    }
}
