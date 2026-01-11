import Foundation
import Testing

@testable import MapOutClone

@Suite("OfflineRegion Tests")
struct OfflineRegionTests {
    // MARK: - Initialization Tests

    @Test("Region initializes with default values")
    func regionInitializesWithDefaultValues() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let region = OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: bounds
        )

        #expect(region.name == "Test Region")
        #expect(region.style == .terrain)
        #expect(region.minZoom == 10)
        #expect(region.maxZoom == 17)
        #expect(region.downloadProgress == 0)
        #expect(region.sizeBytes == 0)
        #expect(region.state == .pending)
    }

    @Test("Region initializes with custom values")
    func regionInitializesWithCustomValues() {
        let bounds = CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )

        let region = OfflineRegion(
            name: "Custom Region",
            style: .standard,
            bounds: bounds,
            minZoom: 8,
            maxZoom: 15,
            downloadProgress: 0.5,
            sizeBytes: 1024 * 1024,
            state: .downloading
        )

        #expect(region.minZoom == 8)
        #expect(region.maxZoom == 15)
        #expect(region.downloadProgress == 0.5)
        #expect(region.sizeBytes == 1024 * 1024)
        #expect(region.state == .downloading)
    }

    // MARK: - State Tests

    @Test("isComplete returns true when state is complete")
    func isCompleteReturnsTrueWhenStateIsComplete() {
        var region = makeTestRegion()
        region.state = .complete

        #expect(region.isComplete)
    }

    @Test("isComplete returns false when state is not complete")
    func isCompleteReturnsFalseWhenStateIsNotComplete() {
        var region = makeTestRegion()
        region.state = .downloading

        #expect(!region.isComplete)
    }

    @Test("isDownloading returns true when state is downloading")
    func isDownloadingReturnsTrueWhenStateIsDownloading() {
        var region = makeTestRegion()
        region.state = .downloading

        #expect(region.isDownloading)
    }

    @Test("isDownloading returns false when state is not downloading")
    func isDownloadingReturnsFalseWhenStateIsNotDownloading() {
        var region = makeTestRegion()
        region.state = .complete

        #expect(!region.isDownloading)
    }

    // MARK: - Formatted Size Tests

    @Test("formattedSize returns human-readable string")
    func formattedSizeReturnsHumanReadableString() {
        var region = makeTestRegion()
        region.sizeBytes = 1024 * 1024 // 1 MB

        let formatted = region.formattedSize
        #expect(formatted.contains("MB") || formatted.contains("KB"))
    }

    @Test("formattedSize handles zero bytes")
    func formattedSizeHandlesZeroBytes() {
        let region = makeTestRegion()

        let formatted = region.formattedSize
        #expect(formatted.contains("0") || formatted.contains("Zero"))
    }

    // MARK: - Codable Tests

    @Test("Region can be encoded and decoded")
    func regionCanBeEncodedAndDecoded() throws {
        let region = makeTestRegion()

        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        let data = try encoder.encode(region)
        let decoded = try decoder.decode(OfflineRegion.self, from: data)

        #expect(decoded.id == region.id)
        #expect(decoded.name == region.name)
        #expect(decoded.style == region.style)
        #expect(decoded.bounds == region.bounds)
        #expect(decoded.state == region.state)
    }

    // MARK: - Equatable Tests

    @Test("Regions with same properties are equal")
    func regionsWithSamePropertiesAreEqual() {
        let id = UUID()
        let bounds = makeBounds()
        let date = Date()

        let region1 = OfflineRegion(id: id, name: "Region 1", style: .terrain, bounds: bounds, createdAt: date)
        let region2 = OfflineRegion(id: id, name: "Region 1", style: .terrain, bounds: bounds, createdAt: date)

        #expect(region1 == region2)
    }

    @Test("Regions with different IDs are not equal")
    func regionsWithDifferentIDsAreNotEqual() {
        let bounds = makeBounds()

        let region1 = OfflineRegion(name: "Region 1", style: .terrain, bounds: bounds)
        let region2 = OfflineRegion(name: "Region 1", style: .terrain, bounds: bounds)

        #expect(region1 != region2)
    }

    // MARK: - Helpers

    private func makeTestRegion() -> OfflineRegion {
        OfflineRegion(
            name: "Test Region",
            style: .terrain,
            bounds: makeBounds()
        )
    }

    private func makeBounds() -> CoordinateBounds {
        CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
            northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
        )
    }
}

@Suite("DownloadState Tests")
struct DownloadStateTests {
    @Test("All states have display names")
    func allStatesHaveDisplayNames() {
        let states: [DownloadState] = [.pending, .downloading, .complete, .failed]

        for state in states {
            #expect(!state.displayName.isEmpty)
        }
    }

    @Test("Pending display name is Pending")
    func pendingDisplayNameIsPending() {
        #expect(DownloadState.pending.displayName == "Pending")
    }

    @Test("Downloading display name is Downloading")
    func downloadingDisplayNameIsDownloading() {
        #expect(DownloadState.downloading.displayName == "Downloading")
    }

    @Test("Complete display name is Complete")
    func completeDisplayNameIsComplete() {
        #expect(DownloadState.complete.displayName == "Complete")
    }

    @Test("Failed display name is Failed")
    func failedDisplayNameIsFailed() {
        #expect(DownloadState.failed.displayName == "Failed")
    }

    @Test("States can be encoded and decoded")
    func statesCanBeEncodedAndDecoded() throws {
        let encoder = JSONEncoder()
        let decoder = JSONDecoder()

        for state in [DownloadState.pending, .downloading, .complete, .failed] {
            let data = try encoder.encode(state)
            let decoded = try decoder.decode(DownloadState.self, from: data)
            #expect(decoded == state)
        }
    }
}
