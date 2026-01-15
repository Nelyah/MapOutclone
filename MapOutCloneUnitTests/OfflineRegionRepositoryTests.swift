import Foundation
import Testing

// MARK: - InMemoryOfflineRegionRepository Tests

/// Tests for InMemoryOfflineRegionRepository - used for testing.
@Suite("InMemoryOfflineRegionRepository Tests")
struct InMemoryOfflineRegionRepositoryTests {
    // MARK: - Initial State

    @Test("Empty repository returns empty array")
    func emptyRepositoryReturnsEmptyArray() throws {
        let repo = InMemoryOfflineRegionRepository()
        let regions = try repo.loadRegions()
        #expect(regions.isEmpty)
    }

    @Test("Repository with initial regions returns them")
    func repositoryWithInitialRegionsReturnsThem() throws {
        let region = makeTestRegion(name: "Test")
        let repo = InMemoryOfflineRegionRepository(initialRegions: [region])

        let loaded = try repo.loadRegions()
        #expect(loaded.count == 1)
        #expect(loaded[0].name == "Test")
    }

    // MARK: - Save and Load

    @Test("Save and load round trip preserves regions")
    func saveAndLoadRoundTripPreservesRegions() throws {
        let repo = InMemoryOfflineRegionRepository()
        let region = makeTestRegion(name: "Region 1")

        try repo.saveRegions([region])
        let loaded = try repo.loadRegions()

        #expect(loaded.count == 1)
        #expect(loaded[0].name == "Region 1")
    }

    @Test("Save replaces existing regions")
    func saveReplacesExistingRegions() throws {
        let repo = InMemoryOfflineRegionRepository()

        try repo.saveRegions([makeTestRegion(name: "First")])
        try repo.saveRegions([makeTestRegion(name: "Second")])

        let loaded = try repo.loadRegions()
        #expect(loaded.count == 1)
        #expect(loaded[0].name == "Second")
    }

    @Test("Can save multiple regions")
    func canSaveMultipleRegions() throws {
        let repo = InMemoryOfflineRegionRepository()
        let regions = [
            makeTestRegion(name: "One"),
            makeTestRegion(name: "Two"),
            makeTestRegion(name: "Three"),
        ]

        try repo.saveRegions(regions)
        let loaded = try repo.loadRegions()

        #expect(loaded.count == 3)
    }

    // MARK: - Clear

    @Test("Clear removes all regions")
    func clearRemovesAllRegions() throws {
        let repo = InMemoryOfflineRegionRepository(initialRegions: [
            makeTestRegion(name: "One"),
            makeTestRegion(name: "Two"),
        ])

        try repo.clearAll()
        let loaded = try repo.loadRegions()

        #expect(loaded.isEmpty)
    }

    @Test("Clear on empty repository does not throw")
    func clearOnEmptyRepositoryDoesNotThrow() throws {
        let repo = InMemoryOfflineRegionRepository()
        try repo.clearAll()
        // No exception = pass
    }

    // MARK: - Helper

    private func makeTestRegion(name: String) -> OfflineRegion {
        OfflineRegion(
            name: name,
            style: .standard,
            bounds: CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
                northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
            ),
            minZoom: 10,
            maxZoom: 17
        )
    }
}

// MARK: - FileOfflineRegionRepository Tests

/// Tests for FileOfflineRegionRepository - production file-based storage.
@Suite("FileOfflineRegionRepository Tests")
struct FileOfflineRegionRepositoryTests {
    // MARK: - Helper

    /// Creates a unique temp directory and returns cleanup closure.
    private func withTempDirectory(_ body: (URL) throws -> Void) throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("OfflineRegionRepositoryTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try body(tempDir)
    }

    // MARK: - Initial State

    @Test("Non-existent file returns empty array")
    func nonExistentFileReturnsEmptyArray() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("nonexistent.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            let regions = try repo.loadRegions()
            #expect(regions.isEmpty)
        }
    }

    // MARK: - Save and Load

    @Test("Save creates file and load reads it back")
    func saveCreatesFileAndLoadReadsItBack() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("test_regions.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            let region = makeTestRegion(name: "Test Region")
            try repo.saveRegions([region])

            // Verify file exists
            #expect(FileManager.default.fileExists(atPath: fileURL.path))

            // Verify content can be read back
            let loaded = try repo.loadRegions()
            #expect(loaded.count == 1)
            #expect(loaded[0].name == "Test Region")
        }
    }

    @Test("Multiple regions round trip correctly")
    func multipleRegionsRoundTripCorrectly() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("multi_regions.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            let regions = [
                makeTestRegion(name: "Region A"),
                makeTestRegion(name: "Region B"),
                makeTestRegion(name: "Region C"),
            ]
            try repo.saveRegions(regions)

            let loaded = try repo.loadRegions()
            #expect(loaded.count == 3)
            #expect(loaded.map(\.name).sorted() == ["Region A", "Region B", "Region C"])
        }
    }

    @Test("Save replaces existing file content")
    func saveReplacesExistingFileContent() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("replace_test.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            try repo.saveRegions([makeTestRegion(name: "First")])
            try repo.saveRegions([makeTestRegion(name: "Second")])

            let loaded = try repo.loadRegions()
            #expect(loaded.count == 1)
            #expect(loaded[0].name == "Second")
        }
    }

    // MARK: - Clear

    @Test("Clear removes the file")
    func clearRemovesTheFile() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("clear_test.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            try repo.saveRegions([makeTestRegion(name: "Test")])
            #expect(FileManager.default.fileExists(atPath: fileURL.path))

            try repo.clearAll()
            #expect(!FileManager.default.fileExists(atPath: fileURL.path))
        }
    }

    @Test("Clear on non-existent file does not throw")
    func clearOnNonExistentFileDoesNotThrow() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("nonexistent_clear.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            try repo.clearAll()
            // No exception = pass
        }
    }

    // MARK: - File Format

    @Test("Saved file is valid JSON")
    func savedFileIsValidJSON() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("json_test.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            try repo.saveRegions([makeTestRegion(name: "Test")])

            let data = try Data(contentsOf: fileURL)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

            #expect(json != nil)
            #expect(json?["schemaVersion"] as? Int == 1)
            #expect(json?["regions"] is [[String: Any]])
        }
    }

    @Test("Schema version is included in saved file")
    func schemaVersionIsIncludedInSavedFile() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("schema_test.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            try repo.saveRegions([makeTestRegion(name: "Test")])

            let data = try Data(contentsOf: fileURL)
            let json = try JSONSerialization.jsonObject(with: data) as? [String: Any]

            #expect(json?["schemaVersion"] as? Int == 1)
        }
    }

    // MARK: - Region Properties Preservation

    @Test("Region properties are preserved through round trip")
    func regionPropertiesArePreservedThroughRoundTrip() throws {
        try withTempDirectory { tempDir in
            let fileURL = tempDir.appendingPathComponent("properties_test.json")
            let repo = FileOfflineRegionRepository(fileURL: fileURL)

            let original = OfflineRegion(
                name: "Detailed Region",
                style: .terrain,
                bounds: CoordinateBounds(
                    southwest: CoordinateBounds.Coordinate(latitude: 45.5, longitude: 6.5),
                    northeast: CoordinateBounds.Coordinate(latitude: 46.5, longitude: 7.5)
                ),
                minZoom: 8,
                maxZoom: 15,
                downloadProgress: 0.75,
                sizeBytes: 12_345_678,
                state: .downloading,
                parentCellID: "z8_132_89"
            )

            try repo.saveRegions([original])
            let loaded = try repo.loadRegions()

            #expect(loaded.count == 1)
            let region = loaded[0]
            #expect(region.name == "Detailed Region")
            #expect(region.style == .terrain)
            #expect(region.bounds.southwest.latitude == 45.5)
            #expect(region.bounds.northeast.longitude == 7.5)
            #expect(region.minZoom == 8)
            #expect(region.maxZoom == 15)
            #expect(region.downloadProgress == 0.75)
            #expect(region.sizeBytes == 12_345_678)
            #expect(region.state == .downloading)
            #expect(region.parentCellID == "z8_132_89")
        }
    }

    // MARK: - Helper

    private func makeTestRegion(name: String) -> OfflineRegion {
        OfflineRegion(
            name: name,
            style: .standard,
            bounds: CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
                northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
            ),
            minZoom: 10,
            maxZoom: 17
        )
    }
}

// MARK: - Protocol Conformance Tests

/// Tests verifying both implementations conform correctly to the protocol.
@Suite("OfflineRegionRepository Protocol Tests")
struct OfflineRegionRepositoryProtocolTests {
    @Test("InMemoryOfflineRegionRepository conforms to protocol")
    func inMemoryConformsToProtocol() {
        let repo: OfflineRegionRepository = InMemoryOfflineRegionRepository()
        // Compiles = conforms
        #expect(true)
        _ = repo // Silence unused warning
    }

    @Test("FileOfflineRegionRepository conforms to protocol")
    func fileRepositoryConformsToProtocol() {
        let repo: OfflineRegionRepository = FileOfflineRegionRepository()
        // Compiles = conforms
        #expect(true)
        _ = repo // Silence unused warning
    }

    @Test("Protocol methods work through protocol type")
    func protocolMethodsWorkThroughProtocolType() throws {
        let repo: OfflineRegionRepository = InMemoryOfflineRegionRepository()

        // All operations through protocol type
        var regions = try repo.loadRegions()
        #expect(regions.isEmpty)

        let testRegion = OfflineRegion(
            name: "Protocol Test",
            style: .standard,
            bounds: CoordinateBounds(
                southwest: CoordinateBounds.Coordinate(latitude: 46.0, longitude: 7.0),
                northeast: CoordinateBounds.Coordinate(latitude: 47.0, longitude: 8.0)
            ),
            minZoom: 10,
            maxZoom: 17
        )

        try repo.saveRegions([testRegion])
        regions = try repo.loadRegions()
        #expect(regions.count == 1)

        try repo.clearAll()
        regions = try repo.loadRegions()
        #expect(regions.isEmpty)
    }
}
