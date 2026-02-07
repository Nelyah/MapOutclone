import CoreLocation
import Foundation
import MapLibre
import Testing
import UIKit

@testable import MapOutClone

/// Visual probe tests for offline hillshade rendering after download.
@Suite("Hillshade Offline Visual Probe Tests")
struct HillshadeOfflineVisualProbeTests {
    /// Downloads a fresh standard-style region and captures an offline render snapshot.
    ///
    /// This is a simulator-backed probe to verify that hillshade can render from
    /// offline tiles for regions downloaded with the current download-style schema.
    @Test("Standard offline download renders hillshade in snapshot")
    @MainActor
    func standardOfflineDownloadRendersHillshadeInSnapshot() async throws {
        guard isVisualProbeEnabled() else { return }

        OfflineNetworkBlocker.configure()

        let styleManager = MapStyleManager()
        styleManager.setStyle(.standard)
        await styleManager.prepareInitialStyle()

        let offlineManager = makeIsolatedOfflineManager(styleManager: styleManager)
        offlineManager.isDownloadModeEnabled = true

        let canonicalCell = GridCell(tileX: 133, tileY: 90, zoom: 10)
        let region = OfflineRegion(
            name: "Hillshade Probe",
            style: .standard,
            bounds: canonicalCell.bounds,
            minZoom: 10,
            maxZoom: 14,
            state: .pending
        )

        try await offlineManager.downloadRegion(region)
        try await waitForRegionCompletion(regionID: region.id, manager: offlineManager, timeoutSeconds: 180)

        OfflineNetworkBlocker.shared.isBlockingEnabled = true

        guard let styleURL = styleManager.currentRenderStyleURL else {
            Issue.record("Expected render style URL for standard style")
            return
        }

        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 900, height: 900), styleURL: styleURL)
        try await waitForStyleToLoad(on: mapView, timeoutSeconds: 20)

        guard let style = mapView.style else {
            Issue.record("Style failed to load for offline probe")
            return
        }

        MapLayerConfigurator.applyPostLoadModifications(
            to: style,
            configuration: styleManager.layerConfiguration,
            contourProvider: ThunderforestContourProvider()
        )

        mapView.setCenter(canonicalCell.bounds.center, zoomLevel: 13, animated: false)
        try await Task.sleep(for: .seconds(8))

        let hillshadeLayer = style.layer(withIdentifier: LayerID.hillshade.identifier)
        #expect(hillshadeLayer != nil)

        let image = renderImage(from: mapView)
        guard let pngData = image.pngData() else {
            Issue.record("Failed to produce PNG data from rendered map")
            return
        }

        let outputURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("hillshade-offline-probe.png")
        try pngData.write(to: outputURL, options: .atomic)
        print("PROBE_IMAGE_PATH=\(outputURL.path)")
    }

    /// Returns whether the expensive visual probe is explicitly enabled.
    ///
    /// Enable by setting `RUN_HILLSHADE_OFFLINE_PROBE=1` in the test environment.
    /// Default behavior keeps this simulator/network-heavy probe out of normal runs.
    private func isVisualProbeEnabled() -> Bool {
        ProcessInfo.processInfo.environment["RUN_HILLSHADE_OFFLINE_PROBE"] == "1"
    }

    /// Waits for a region to transition into `.complete`.
    ///
    /// - Parameters:
    ///   - regionID: Region identifier to observe.
    ///   - manager: Offline manager tracking the region.
    ///   - timeoutSeconds: Maximum wait duration.
    @MainActor
    private func waitForRegionCompletion(
        regionID: UUID,
        manager: OfflineManager,
        timeoutSeconds: TimeInterval
    ) async throws {
        let start = Date()
        while Date().timeIntervalSince(start) < timeoutSeconds {
            if let current = manager.regions.first(where: { $0.id == regionID }),
               current.state == .complete
            {
                return
            }
            try await Task.sleep(for: .milliseconds(500))
        }
        Issue.record("Region did not complete within \(timeoutSeconds)s")
    }

    /// Waits until map style is loaded.
    ///
    /// - Parameters:
    ///   - mapView: Map view to observe.
    ///   - timeoutSeconds: Maximum wait duration.
    @MainActor
    private func waitForStyleToLoad(
        on mapView: MLNMapView,
        timeoutSeconds: TimeInterval
    ) async throws {
        let start = Date()
        while mapView.style == nil, Date().timeIntervalSince(start) < timeoutSeconds {
            try await Task.sleep(for: .milliseconds(100))
        }
    }

    /// Renders a static image from a map view's current layer tree.
    ///
    /// - Parameter mapView: Map view to capture.
    /// - Returns: Rendered image.
    @MainActor
    private func renderImage(from mapView: MLNMapView) -> UIImage {
        let renderer = UIGraphicsImageRenderer(size: mapView.bounds.size)
        return renderer.image { context in
            mapView.layer.render(in: context.cgContext)
        }
    }
}
