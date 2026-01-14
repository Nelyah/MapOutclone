import XCTest

/// UI tests for visual debugging - captures screenshots with actual map tiles loaded.
/// These tests launch the real app and wait for content to render.
///
/// Run with:
/// ```
/// xcodebuild test -project MapOutClone.xcodeproj \
///   -scheme MapOutClone \
///   -destination 'platform=iOS Simulator,name=iPhone 17 Pro' \
///   -only-testing:MapOutCloneUITests/VisualDebugTests
/// ```
final class VisualDebugTests: XCTestCase {
    var app: XCUIApplication!

    /// Directory where screenshots are saved.
    static let screenshotDirectory = "/tmp/MapOutClone_Screenshots"

    override func setUpWithError() throws {
        continueAfterFailure = true
        app = XCUIApplication()
        app.launch()

        // Create screenshot directory
        try? FileManager.default.createDirectory(
            atPath: Self.screenshotDirectory,
            withIntermediateDirectories: true
        )
    }

    override func tearDownWithError() throws {
        app = nil
    }

    // MARK: - Screenshot Helpers

    /// Waits for map tiles to load by checking for MapLibre attribution.
    func waitForMapToLoad(timeout: TimeInterval = 10) {
        // Wait for the MapLibre attribution to appear (indicates map is ready)
        let mapLibreAttribution = app.staticTexts["MapLibre"]
        _ = mapLibreAttribution.waitForExistence(timeout: timeout)

        // Additional wait for tiles to actually render
        Thread.sleep(forTimeInterval: 3)
    }

    /// Takes a screenshot and saves it to the screenshot directory.
    func captureScreenshot(named name: String) {
        let screenshot = app.screenshot()
        let attachment = XCTAttachment(screenshot: screenshot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)

        // Also save to disk for easy access
        let filePath = "\(Self.screenshotDirectory)/\(name).png"
        do {
            try screenshot.pngRepresentation.write(to: URL(fileURLWithPath: filePath))
            print("Screenshot saved: \(filePath)")
        } catch {
            print("Failed to save screenshot: \(error)")
        }
    }

    /// Performs a pinch gesture to zoom in or out.
    func pinchToZoom(scale: CGFloat, velocity: CGFloat = 1.0) {
        let mapArea = app.otherElements.firstMatch
        mapArea.pinch(withScale: scale, velocity: velocity)
        Thread.sleep(forTimeInterval: 1)
    }

    /// Performs a pan gesture to move the map.
    func panMap(deltaX: CGFloat, deltaY: CGFloat) {
        let mapArea = app.otherElements.firstMatch
        let start = mapArea.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        let end = mapArea.coordinate(withNormalizedOffset: CGVector(dx: 0.5 + deltaX, dy: 0.5 + deltaY))
        start.press(forDuration: 0.1, thenDragTo: end)
        Thread.sleep(forTimeInterval: 1)
    }

    // MARK: - Visual Debug Tests

    /// Captures the default map view after tiles load.
    func testCaptureDefaultMap() throws {
        waitForMapToLoad()
        captureScreenshot(named: "01_default_map")
    }

    /// Captures the map at various zoom levels to debug grayscale overlay.
    func testCaptureZoomLevels() throws {
        waitForMapToLoad()
        captureScreenshot(named: "02_initial_zoom")

        // Zoom in progressively and capture at each level
        for zoomStep in 1 ... 5 {
            pinchToZoom(scale: 1.5)
            waitForMapToLoad(timeout: 5)
            captureScreenshot(named: "02_zoom_level_\(zoomStep)")
        }
    }

    /// Opens download mode and captures the grid overlay.
    func testCaptureDownloadMode() throws {
        waitForMapToLoad()

        // Tap the download button (arrow.down.circle icon)
        let downloadButton = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'download' OR label CONTAINS 'arrow.down'")
        ).firstMatch

        if downloadButton.waitForExistence(timeout: 5) {
            downloadButton.tap()
            Thread.sleep(forTimeInterval: 2)
            captureScreenshot(named: "03_download_mode_grid")

            // Zoom in while in download mode
            pinchToZoom(scale: 2.0)
            waitForMapToLoad(timeout: 5)
            captureScreenshot(named: "03_download_mode_zoomed")
        } else {
            XCTFail("Download button not found")
        }
    }

    /// Tests the grayscale overlay bug - zooms into an area and checks overlay behavior.
    func testGrayscaleOverlayDebug() throws {
        waitForMapToLoad()
        captureScreenshot(named: "04_grayscale_initial")

        // Zoom to level where grayscale should appear (zoom > 10)
        for zoomStep in 1 ... 6 {
            pinchToZoom(scale: 1.8)
            Thread.sleep(forTimeInterval: 2)
            waitForMapToLoad(timeout: 5)
            captureScreenshot(named: "04_grayscale_zoom_\(zoomStep)")
        }
    }

    /// Opens the downloaded regions list.
    func testCaptureRegionsList() throws {
        waitForMapToLoad()

        // Look for the map button that shows downloaded regions
        let mapButton = app.buttons.matching(
            NSPredicate(format: "label CONTAINS 'map'")
        ).firstMatch

        if mapButton.waitForExistence(timeout: 5) {
            mapButton.tap()
            Thread.sleep(forTimeInterval: 1)
            captureScreenshot(named: "05_regions_list")
        } else {
            // If no map button, there might be no downloaded regions
            captureScreenshot(named: "05_no_regions_button")
        }
    }

    /// Comprehensive debug session - captures multiple states.
    func testFullDebugSession() throws {
        // 1. Initial state
        waitForMapToLoad()
        captureScreenshot(named: "debug_01_initial")

        // 2. Zoom in to trigger grayscale (zoom > 10)
        for _ in 1 ... 4 {
            pinchToZoom(scale: 2.0)
            Thread.sleep(forTimeInterval: 2)
        }
        waitForMapToLoad(timeout: 8)
        captureScreenshot(named: "debug_02_zoomed_in")

        // 3. Pan around to see different areas
        panMap(deltaX: 0.2, deltaY: 0)
        waitForMapToLoad(timeout: 5)
        captureScreenshot(named: "debug_03_panned_right")

        panMap(deltaX: -0.4, deltaY: 0)
        waitForMapToLoad(timeout: 5)
        captureScreenshot(named: "debug_04_panned_left")

        // 4. Zoom out
        pinchToZoom(scale: 0.3)
        waitForMapToLoad(timeout: 5)
        captureScreenshot(named: "debug_05_zoomed_out")
    }
}
