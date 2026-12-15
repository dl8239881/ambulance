import XCTest

final class AppearanceShots: XCTestCase {
    func testTabsAndSheets() {
        let app = XCUIApplication()
        app.launchArguments = ["-ui-preview"]
        let dir = "/tmp/pscore-shots"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        for mode in [XCUIDevice.Appearance.light, XCUIDevice.Appearance.dark] {
            XCUIDevice.shared.appearance = mode
            app.launch()
            let suffix = mode == .dark ? "dark" : "light"
            sleep(2)
            save(app, "dispatch-\(suffix)", dir)
            for tab in ["Radio", "Search", "Reports", "Tools"] {
                let button = app.tabBars.buttons[tab]
                if button.waitForExistence(timeout: 4) { button.tap() }
                save(app, "\(tab.lowercased())-\(suffix)", dir)
            }
            open(app, "Settings", shot: "settings-\(suffix)", dir: dir)
            open(app, "Staff", shot: "staff-\(suffix)", dir: dir)
            open(app, "Roster", shot: "roster-\(suffix)", dir: dir)
            open(app, "Fleet & buildings", shot: "fleet-buildings-\(suffix)", dir: dir)
            open(app, "Coroner", shot: "coroner-\(suffix)", dir: dir)
            if mode == .light {
                app.tabBars.buttons["Dispatch"].tap()
                let row = app.staticTexts["Chest pain"]
                if row.waitForExistence(timeout: 3) { row.tap() }
                save(app, "incident-detail-light", dir)
                if app.buttons["New incident"].waitForExistence(timeout: 2) {
                    app.buttons["New incident"].tap()
                    save(app, "new-incident-light", dir)
                }
            } else {
                app.tabBars.buttons["Dispatch"].tap()
                let row = app.staticTexts["Chest pain"]
                if row.waitForExistence(timeout: 3) { row.tap() }
                save(app, "incident-detail-dark", dir)
                if app.buttons["New incident"].waitForExistence(timeout: 2) {
                    app.buttons["New incident"].tap()
                    save(app, "new-incident-dark", dir)
                }
            }
            app.terminate()
        }
    }

    private func open(_ app: XCUIApplication, _ title: String, shot: String, dir: String) {
        if app.tabBars.buttons["Tools"].waitForExistence(timeout: 2) { app.tabBars.buttons["Tools"].tap() }
        let link = app.buttons[title]
        if link.waitForExistence(timeout: 3) { link.tap() }
        save(app, shot, dir)
        let back = app.navigationBars.buttons["Tools"]
        if back.waitForExistence(timeout: 2) { back.tap() }
    }

    private func save(_ app: XCUIApplication, _ name: String, _ dir: String) {
        let url = URL(fileURLWithPath: dir).appendingPathComponent("PSCoreEMS-\(name).png")
        try? app.screenshot().pngRepresentation.write(to: url)
    }
}
