import XCTest

final class AppearanceShots: XCTestCase {
    func testTabsAndSheets() {
        let dir = "/tmp/pscore-shots"
        try? FileManager.default.createDirectory(atPath: dir, withIntermediateDirectories: true)

        for mode in [XCUIDevice.Appearance.light, XCUIDevice.Appearance.dark] {
            XCUIDevice.shared.appearance = mode
            let suffix = mode == .dark ? "dark" : "light"
            let app = XCUIApplication()
            app.launchArguments = ["-ui-preview", "-ui-appearance", suffix]
            app.launch()
            sleep(2)
            save(app, "dispatch-\(suffix)", dir)
            for tab in ["Radio", "Search", "Reports", "Tools"] {
                let button = app.tabBars.buttons[tab]
                if button.waitForExistence(timeout: 4) { button.tap() }
                save(app, "\(tab.lowercased())-\(suffix)", dir)
            }
            if app.tabBars.buttons["Radio"].waitForExistence(timeout: 3) {
                app.tabBars.buttons["Radio"].tap()
            }
            if app.buttons["Channels"].waitForExistence(timeout: 3) {
                app.buttons["Channels"].tap()
                save(app, "radio-desk-\(suffix)", dir)
                let back = app.navigationBars.buttons["Radio"]
                if back.waitForExistence(timeout: 2) { back.tap() }
            }
            open(app, "Advancements", shot: "advancements-\(suffix)", dir: dir)
            open(app, "Themes", shot: "themes-\(suffix)", dir: dir)
            open(app, "Service", shot: "service-\(suffix)", dir: dir)
            open(app, "Settings", shot: "settings-\(suffix)", dir: dir)
            open(app, "Staff", shot: "staff-\(suffix)", dir: dir)
            open(app, "Roster", shot: "roster-\(suffix)", dir: dir)
            open(app, "Fleet & buildings", shot: "fleet-buildings-\(suffix)", dir: dir)
            open(app, "Coroner", shot: "coroner-\(suffix)", dir: dir)
            app.tabBars.buttons["Dispatch"].tap()
            let row = app.staticTexts["Chest pain"]
            if row.waitForExistence(timeout: 4) {
                row.tap()
                _ = app.buttons["Done"].waitForExistence(timeout: 3)
                save(app, "incident-detail-\(suffix)", dir)
                if app.buttons["Done"].exists { app.buttons["Done"].tap() }
            }
            let create = app.buttons["New incident"]
            if create.waitForExistence(timeout: 3) { create.tap() }
            _ = app.staticTexts["Call type"].waitForExistence(timeout: 3)
            save(app, "new-incident-\(suffix)", dir)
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
