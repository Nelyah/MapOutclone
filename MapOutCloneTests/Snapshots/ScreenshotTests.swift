import CoreLocation
@testable import MapOutClone
import SnapshotTesting
import SwiftUI
import Testing

/// Screenshot tests using swift-snapshot-testing with Swift Testing framework.
///
/// Run specific scenarios:
/// ```
/// xcodebuild test -project MapOutClone.xcodeproj \
///   -scheme MapOutClone \
///   -destination 'platform=iOS Simulator,name=iPhone 17' \
///   -only-testing:MapOutCloneTests/ScreenshotTests
/// ```
///
/// Record new snapshots:
/// Set environment variable `SNAPSHOT_TESTING_RECORD=all`
///
/// NOTE: Using Swift Testing framework instead of XCTest resolves actor isolation
/// crashes that occur with SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor.
@MainActor
@Suite("Screenshot Tests", .snapshots(record: .missing))
struct ScreenshotTests {
    /// Whether to record all reference snapshots (set via environment variable).
    var isRecording: Bool {
        ProcessInfo.processInfo.environment["SNAPSHOT_TESTING_RECORD"] == "all"
    }

    // MARK: - Simple Tests

    @Test("Basic sanity check passes")
    func simpleCheck() {
        #expect(true, "Basic test should pass")
    }

    @Test("Simple SwiftUI view snapshot")
    func simpleViewSnapshot() {
        let view = Text("Hello World")
            .padding()
            .background(Color.blue)

        assertSnapshot(
            of: view,
            as: .image(layout: .fixed(width: 200, height: 100)),
            named: "simple_text_view"
        )
    }

    @Test("Scenario creation produces expected values")
    func scenarioCreation() {
        let scenario = ScreenshotScenarios.regionsListEmpty()
        #expect(scenario.id == "regions_list_empty")
        #expect(scenario.viewType == .offlineRegionsList)
    }

    @Test("Empty region array can be created")
    func mockCreation() {
        let regions: [OfflineRegion] = []
        #expect(regions.count == 0)
    }

    @Test("ScreenshotOfflineManager can be instantiated")
    func screenshotMockCreation() {
        let manager = ScreenshotOfflineManager()
        #expect(manager.regions.count == 0)
    }

    @Test("OfflineRegionsListView can be created with mock manager")
    func offlineRegionsListViewCreation() {
        let manager = ScreenshotOfflineManager()
        let view = OfflineRegionsListView(
            offlineManager: manager,
            onRegionSelected: nil
        )
        #expect(view != nil)
    }

    // MARK: - Scenario Snapshot Tests

    @Test("Default map screenshot")
    func defaultMap() {
        let scenario = ScreenshotScenarios.defaultMap()
        assertScenarioSnapshot(scenario)
    }

    @Test("Paris download mode screenshot")
    func parisDownloadMode() {
        let scenario = ScreenshotScenarios.parisDownloadMode()
        assertScenarioSnapshot(scenario)
    }

    @Test("Populated regions list screenshot")
    func regionsListPopulated() {
        let scenario = ScreenshotScenarios.regionsListPopulated()
        assertScenarioSnapshot(scenario)
    }

    @Test("Empty regions list screenshot")
    func regionsListEmpty() {
        let scenario = ScreenshotScenarios.regionsListEmpty()
        assertScenarioSnapshot(scenario)
    }

    @Test("Download in progress screenshot")
    func downloadInProgress() {
        let scenario = ScreenshotScenarios.downloadInProgress()
        assertScenarioSnapshot(scenario)
    }

    @Test("Grayscale overlay with cutout for completed download")
    func grayscaleWithCutout() {
        let scenario = ScreenshotScenarios.grayscaleWithCutout()
        assertScenarioSnapshot(scenario)
    }

    // MARK: - Custom Scenario

    @Test("Custom scenario from environment variable")
    func customScenario() {
        guard let scenarioJSON = ProcessInfo.processInfo.environment["SCREENSHOT_SCENARIO"] else {
            // Skip if no custom scenario provided
            return
        }

        guard let data = scenarioJSON.data(using: .utf8),
              let config = try? JSONDecoder().decode(ScenarioConfig.self, from: data)
        else {
            Issue.record("Failed to parse SCREENSHOT_SCENARIO JSON")
            return
        }

        let scenario = config.toScenario()
        assertScenarioSnapshot(scenario)
    }

    // MARK: - Snapshot Helper

    /// Records or verifies a snapshot for a specific scenario.
    /// Uses the suite's `.snapshots(record: .missing)` trait to auto-record missing snapshots.
    private func assertScenarioSnapshot(_ scenario: ScreenshotScenario) {
        let view = createView(for: scenario)
        let size = scenario.deviceConfig.size

        assertSnapshot(
            of: view,
            as: .image(
                layout: .fixed(width: size.width, height: size.height)
            ),
            named: scenario.id
        )
    }

    // MARK: - View Factory

    /// Creates the appropriate view for a scenario with injected dependencies.
    private func createView(for scenario: ScreenshotScenario) -> AnyView {
        let styleManager = MapStyleManager()
        styleManager.setStyle(scenario.mapStyle)

        let offlineManager = ScreenshotOfflineManager(regions: scenario.offlineRegions)

        switch scenario.viewType {
        case .contentView:
            // ContentView uses @State internally, so we show a simplified map view
            // with the same appearance for screenshots
            return AnyView(
                ScreenshotMapView(
                    styleManager: styleManager,
                    offlineManager: offlineManager,
                    initialCenter: scenario.mapCenter,
                    initialZoom: scenario.mapZoom
                )
            )

        case .gridDownloadView:
            return AnyView(
                GridDownloadView(
                    styleManager: styleManager,
                    offlineManager: offlineManager,
                    styleProviderFactory: TestStyleProviderFactory.make(),
                    initialCenter: scenario.mapCenter,
                    initialZoom: scenario.mapZoom,
                    preSelectedCell: nil
                )
            )

        case .offlineRegionsList:
            return AnyView(
                OfflineRegionsListView(
                    offlineManager: offlineManager,
                    onRegionSelected: nil
                )
            )
        }
    }
}

// MARK: - Screenshot Map View

/// A simplified map view for screenshots that mimics ContentView's appearance.
/// Uses the same layout but accepts injected dependencies for testing.
private struct ScreenshotMapView: View {
    let styleManager: MapStyleManager
    let offlineManager: ScreenshotOfflineManager
    let initialCenter: CLLocationCoordinate2D
    let initialZoom: Double

    var body: some View {
        ZStack {
            // Map background
            MapView(
                styleManager: styleManager,
                offlineManager: offlineManager,
                styleProviderFactory: TestStyleProviderFactory.make()
            )
            .edgesIgnoringSafeArea(.all)

            // Floating buttons (matching ContentView layout)
            VStack {
                HStack {
                    Spacer()
                    VStack(spacing: 12) {
                        floatingButton(systemName: "square.3.layers.3d")
                        floatingButton(systemName: "arrow.down.circle")
                        if !offlineManager.regions.isEmpty {
                            floatingButton(systemName: "map")
                        }
                    }
                    .padding(.top, 60)
                    .padding(.trailing, 16)
                }
                Spacer()
            }

            // Download progress bar if active
            if offlineManager.activeDownloadCount > 0 {
                VStack {
                    Spacer()
                    CombinedDownloadProgressView(
                        progress: offlineManager.combinedProgress,
                        downloadedBytes: offlineManager.totalDownloadedBytes
                    )
                    .padding()
                }
            }
        }
    }

    private func floatingButton(systemName: String) -> some View {
        Image(systemName: systemName)
            .font(.title2)
            .foregroundStyle(.primary)
            .padding(12)
            .background(.ultraThinMaterial, in: RoundedRectangle(cornerRadius: 8))
    }
}
