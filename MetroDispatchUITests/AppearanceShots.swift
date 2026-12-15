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
                if button.waitForExistence(timeout: 3) { button.tap() }
                save(app, "\(tab.lowercased())-\(suffix)", dir)
            }
            if mode == .light {
                app.tabBars.buttons["Dispatch"].tap()
                let row = app.staticTexts["Chest pain"]
                if row.waitForExistence(timeout: 2) { row.tap() }
                save(app, "incident-detail", dir)
                if app.buttons["New incident"].waitForExistence(timeout: 2) {
                    app.buttons["New incident"].tap()
                    save(app, "new-incident-sheet", dir)
                }
            }
            app.terminate()
        }
    }

    private func save(_ app: XCUIApplication, _ name: String, _ dir: String) {
        let url = URL(fileURLWithPath: dir).appendingPathComponent("PSCoreEMS-\(name).png")
        try? app.screenshot().pngRepresentation.write(to: url)
    }
}
