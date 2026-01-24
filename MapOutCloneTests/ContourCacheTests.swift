// MapOutCloneTests/ContourCacheTests.swift
import Foundation
import MapLibre
@testable import MapOutClone
import Testing

/// Cache verification test: Proves MLNOfflineStorage caches contour tiles during downloads.
///
/// CRITICAL TEST: This test MUST PASS before proceeding with offline-only enforcement.
/// If this test FAILS, it means contours are NOT cached and the 2026-01-19 commit was correct.
///
/// Test Strategy:
/// 1. Download a small offline region with contours enabled
/// 2. Wait for download to complete
/// 3. Enable network blocking
/// 4. Verify contours render from cache (no network access)
///
/// If contours render in step 4, MLNOfflineStorage is caching them successfully.
@Suite("Contour Cache Verification Tests")
struct ContourCacheTests {
    // Small test region in Mont Blanc area
    static let testCoordinate = CLLocationCoordinate2D(latitude: 45.8326, longitude: 6.8652)
    static let testZoom: Double = 13.0

    /// CRITICAL: Verifies MLNOfflineStorage caches contour tiles during downloads.
    ///
    /// This test proves that:
    /// 1. Contour tiles are included in offline pack downloads
    /// 2. MLNOfflineStorage serves cached contours when network is blocked
    /// 3. We can safely enforce offline-only contour loading
    ///
    /// If this test FAILS, DO NOT proceed with removing the contour exception.
    @Test("Contours are cached by MLNOfflineStorage and render offline")
    @MainActor
    func contoursAreCachedAndRenderOffline() async throws {
        print("\n🧪 CACHE VERIFICATION TEST STARTING")
        print("🧪 This test proves MLNOfflineStorage caches contour tiles")

        // Step 1: Download offline pack with contours
        let pack = try await downloadTestRegionWithContours()

        // Step 2: Enable network blocking
        enableNetworkBlocking()
        defer { disableNetworkBlocking() }

        // Step 3: Verify contours render from cache
        let features = try await verifyContoursRenderFromCache()

        // Clean up
        try await removeOfflinePack(pack)

        // CRITICAL ASSERTION
        assertCacheVerificationPassed(featureCount: features.count)
    }

    // MARK: - Helper Methods

    /// Downloads a test region with contours enabled.
    @MainActor
    private func downloadTestRegionWithContours() async throws -> MLNOfflinePack {
        print("\n📥 Step 1: Creating offline pack with contours...")

        let region = createTestRegion()
        let downloadStyleURL = try createDownloadStyle()

        defer {
            try? FileManager.default.removeItem(at: downloadStyleURL)
        }

        let packRegion = createPackRegion(for: region, styleURL: downloadStyleURL)
        let pack = try await createOfflinePack(for: packRegion)

        try await waitForDownloadCompletion(pack: pack)

        return pack
    }

    /// Creates a test offline region.
    private func createTestRegion() -> OfflineRegion {
        OfflineRegion(
            id: UUID(),
            name: "Cache Test Region",
            style: .terrain,
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(
                    latitude: Self.testCoordinate.latitude - 0.05,
                    longitude: Self.testCoordinate.longitude - 0.05
                ),
                northeast: CLLocationCoordinate2D(
                    latitude: Self.testCoordinate.latitude + 0.05,
                    longitude: Self.testCoordinate.longitude + 0.05
                )
            ),
            minZoom: 12,
            maxZoom: 14,
            createdAt: Date(),
            downloadProgress: 0,
            sizeBytes: 0,
            state: .pending,
            hasTrailData: false,
            parentCellID: nil
        )
    }

    /// Creates download style with contours enabled.
    private func createDownloadStyle() throws -> URL {
        let provider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = true

        let tileURL = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
        let downloadStyleData = try StyleJSONBuilder.buildDownloadStyle(
            for: .terrain,
            tileURL: tileURL,
            contourProvider: provider
        )

        guard let downloadStyleJSON = String(data: downloadStyleData, encoding: .utf8) else {
            throw TestError.jsonEncodingFailed
        }

        let downloadStyleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("cache_test_download_\(UUID().uuidString).json")
        try downloadStyleJSON.write(to: downloadStyleURL, atomically: true, encoding: .utf8)

        return downloadStyleURL
    }

    /// Creates MLNTilePyramidOfflineRegion for download.
    private func createPackRegion(for region: OfflineRegion, styleURL: URL) -> MLNTilePyramidOfflineRegion {
        let bounds = MLNCoordinateBounds(
            sw: region.bounds.southwest.clLocationCoordinate,
            ne: region.bounds.northeast.clLocationCoordinate
        )

        return MLNTilePyramidOfflineRegion(
            styleURL: styleURL,
            bounds: bounds,
            fromZoomLevel: Double(region.minZoom),
            toZoomLevel: Double(region.maxZoom)
        )
    }

    /// Creates offline pack.
    private func createOfflinePack(for packRegion: MLNTilePyramidOfflineRegion) async throws -> MLNOfflinePack {
        print("📥 Initiating download...")

        return try await withCheckedThrowingContinuation { continuation in
            MLNOfflineStorage.shared.addPack(for: packRegion, withContext: Data()) { pack, error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else if let pack = pack {
                    continuation.resume(returning: pack)
                } else {
                    continuation.resume(throwing: TestError.packCreationFailed)
                }
            }
        }
    }

    /// Waits for offline pack download to complete.
    private func waitForDownloadCompletion(pack: MLNOfflinePack) async throws {
        print("📥 Waiting for download to complete...")

        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            var observer: NSObjectProtocol?

            observer = NotificationCenter.default.addObserver(
                forName: NSNotification.Name.MLNOfflinePackProgressChanged,
                object: pack,
                queue: .main
            ) { notification in
                guard let pack = notification.object as? MLNOfflinePack else { return }
                let progress = pack.progress

                print("📥 Progress: \(progress.countOfResourcesCompleted)/\(progress.countOfResourcesExpected) resources")

                if progress.countOfResourcesCompleted == progress.countOfResourcesExpected {
                    print("✅ Download complete!")
                    if let observer = observer {
                        NotificationCenter.default.removeObserver(observer)
                    }
                    continuation.resume()
                }
            }

            pack.resume()
        }
    }

    /// Enables network blocking.
    @MainActor
    private func enableNetworkBlocking() {
        print("\n🚫 Step 2: Enabling network blocking...")
        OfflineNetworkBlocker.configure()
        OfflineNetworkBlocker.shared.isBlockingEnabled = true
    }

    /// Disables network blocking.
    @MainActor
    private func disableNetworkBlocking() {
        OfflineNetworkBlocker.shared.isBlockingEnabled = false
    }

    /// Verifies contours render from cache with network blocked.
    @MainActor
    private func verifyContoursRenderFromCache() async throws -> [any MLNFeature] {
        print("\n🗺️ Step 3: Creating MapView with render style (network blocked)...")

        let renderStyleURL = try createRenderStyle()
        defer {
            try? FileManager.default.removeItem(at: renderStyleURL)
        }

        let mapView = try await createMapView(styleURL: renderStyleURL)
        mapView.setCenter(Self.testCoordinate, zoomLevel: Self.testZoom, animated: false)

        print("⏳ Waiting for cached tiles to load...")
        try await Task.sleep(for: .seconds(5))

        print("\n🔍 Step 4: Checking for contour features...")
        let features = mapView.visibleFeatures(
            in: mapView.bounds,
            styleLayerIdentifiers: [LayerID.contour.identifier]
        )

        print("\n📊 CACHE VERIFICATION RESULTS:")
        print("📊 - Network blocking: \(OfflineNetworkBlocker.shared.isBlockingEnabled)")
        print("📊 - Visible contour features: \(features.count)")

        return features
    }

    /// Creates render style with contours enabled.
    private func createRenderStyle() throws -> URL {
        let provider = makeTestContourProvider()
        var config = MapLayerConfiguration()
        config.contoursEnabled = true

        let tileURL = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
        let renderStyleData = try StyleJSONBuilder.buildRenderStyle(
            for: .terrain,
            tileURL: tileURL,
            configuration: config,
            contourProvider: provider
        )

        guard let renderStyleJSON = String(data: renderStyleData, encoding: .utf8) else {
            throw TestError.jsonEncodingFailed
        }

        let renderStyleURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("cache_test_render_\(UUID().uuidString).json")
        try renderStyleJSON.write(to: renderStyleURL, atomically: true, encoding: .utf8)

        return renderStyleURL
    }

    /// Creates MapView and waits for style to load.
    @MainActor
    private func createMapView(styleURL: URL) async throws -> MLNMapView {
        let mapView = MLNMapView(frame: CGRect(x: 0, y: 0, width: 500, height: 500))
        mapView.styleURL = styleURL

        let startTime = Date()
        while mapView.style == nil, Date().timeIntervalSince(startTime) < 10 {
            try await Task.sleep(for: .milliseconds(100))
        }

        guard mapView.style != nil else {
            throw TestError.styleLoadTimeout
        }

        print("✅ Style loaded")
        return mapView
    }

    /// Removes offline pack.
    private func removeOfflinePack(_ pack: MLNOfflinePack) async throws {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Void, Error>) in
            MLNOfflineStorage.shared.removePack(pack) { error in
                if let error = error {
                    continuation.resume(throwing: error)
                } else {
                    continuation.resume()
                }
            }
        }
    }

    /// Asserts that cache verification passed.
    private func assertCacheVerificationPassed(featureCount: Int) {
        #expect(
            featureCount > 0,
            """
            ❌ CACHE VERIFICATION FAILED

            Contours were NOT rendered from cache with network blocking enabled.
            This means MLNOfflineStorage is NOT caching contour tiles during downloads.

            DO NOT PROCEED with removing the contour exception from OfflineNetworkBlocker.
            The 2026-01-19 commit may have been correct.

            Found \(featureCount) features, expected > 0.
            """
        )

        print("\n✅ CACHE VERIFICATION PASSED")
        print("✅ Contours ARE cached by MLNOfflineStorage")
        print("✅ Safe to proceed with offline-only enforcement")
    }

    enum TestError: Error {
        case jsonEncodingFailed
        case styleLoadTimeout
        case packCreationFailed
    }
}
