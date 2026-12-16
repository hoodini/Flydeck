import XCTest

/// Walks through the app against Tools/Screenshots/demo_mac.py and saves one PNG per scene.
/// SHOTS is the output folder and SHOT_PREFIX starts every file name; capture.sh sets both.
final class ScreenshotTests: XCTestCase {
    private var app: XCUIApplication!
    private let environment = ProcessInfo.processInfo.environment

    override func setUp() {
        continueAfterFailure = false
        let macs = [
            ["id": "11111111-1111-1111-1111-111111111111", "name": "Studio Mac", "host": "127.0.0.1",
             "port": 5999, "username": "demo"],
            ["id": "7C2B9A52-30D1-4E58-9D16-5B0F7E64A2C8", "name": "Mac mini", "host": "mini.example",
             "port": 5900, "username": "demo"]
        ] as [[String: Any]]
        let data = try! JSONSerialization.data(withJSONObject: macs)
        let hex = data.map { String(format: "%02x", $0) }.joined()
        app = XCUIApplication()
        app.launchArguments = ["-savedMacs.v1", "<\(hex)>", "-demoNearbyMacs", "Studio Mac|127.0.0.1,MacBook Air|air.example",
                               "-trackpadHintSeen", "1"]
        XCUIDevice.shared.orientation = environment["SHOT_LANDSCAPE"] == "1" ? .landscapeLeft : .portrait
        app.launch()
    }

    func testScenes() throws {
        sleep(3)
        save("home")
        if environment["SHOT_ONLY"] == "home" { return }

        app.buttons["Connect to Studio Mac"].tap()
        let keyboard = app.buttons["Mac keyboard"]
        XCTAssertTrue(app.buttons["Disconnect"].waitForExistence(timeout: 15))
        // The app remembers this switch, so a launch argument would block it: set it by hand.
        func setKeyboard(_ isOn: Bool) {
            guard keyboard.exists, keyboard.isSelected != isOn else { return }
            keyboard.tap()
            sleep(2)
        }
        setKeyboard(true)
        sleep(5)
        save("session")

        setKeyboard(false)
        save("trackpad")

        choose("Zoom 2×", from: "Picture and layout")
        save("zoom")
        choose("Fit whole screen", from: "Picture and layout")
        setKeyboard(true)

        choose("Show the Mac screen", from: "Picture and layout")
        save("controls")
        choose("Show the Mac screen", from: "Picture and layout")

        app.buttons["Mac actions"].tap()
        sleep(2)
        save("actions")
        app.buttons["Write or dictate text"].tap()
        sleep(2)
        app.typeText("Good morning! The new page is ready, can you take a look before ten?")
        sleep(1)
        save("compose")
    }

    private func choose(_ item: String, from menu: String) {
        app.buttons[menu].tap()
        let button = app.buttons[item]
        XCTAssertTrue(button.waitForExistence(timeout: 5), "\(item) is missing from \(menu)")
        button.tap()
        sleep(3)
    }

    private func save(_ scene: String) {
        let shot = XCUIScreen.main.screenshot()
        guard let folder = environment["SHOTS"] else { return }
        let name = "\(environment["SHOT_PREFIX"] ?? "shot")-\(scene).png"
        try! shot.pngRepresentation.write(to: URL(fileURLWithPath: folder).appendingPathComponent(name))
    }
}
