import CoreLocation
import Foundation
import Testing

/// Tests for FileTrailRepository - file-based trail data persistence.
@Suite("FileTrailRepository Tests")
struct FileTrailRepositoryTests {
    // MARK: - Helper

    /// Creates a unique temp directory and returns cleanup closure.
    private func withTempDirectory(_ body: (URL) throws -> Void) throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("TrailRepositoryTests-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try body(tempDir)
    }

    /// Creates a test trail with sensible defaults.
    private func makeTestTrail(
        id: Int64 = 123,
        name: String? = "Test Trail"
    ) -> CachedTrail {
        CachedTrail(
            id: id,
            isRelation: false,
            name: name,
            geometry: [Coordinate(lat: 47.0, lon: 8.0)],
            bounds: CoordinateBounds(
                southwest: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0),
                northeast: CLLocationCoordinate2D(latitude: 47.0, longitude: 8.0)
            ),
            supportsHiking: true,
            supportsCycling: false,
            supportsHorse: false,
            supportsSki: false,
            tags: nil
        )
    }

    // MARK: - Save and Load

    @Test("Save and load trails round-trip")
    func saveAndLoad() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            let trails = [makeTestTrail(id: 123, name: "Test Trail")]

            try repository.saveTrails(trails, for: regionId)
            let loaded = try repository.loadTrails(for: regionId)

            #expect(loaded.count == 1)
            #expect(loaded[0].id == 123)
            #expect(loaded[0].name == "Test Trail")
        }
    }

    @Test("Load returns empty array for missing region")
    func loadMissing() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            let trails = try repository.loadTrails(for: regionId)
            #expect(trails.isEmpty)
        }
    }

    @Test("Delete removes trail data")
    func deleteTrails() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            let trails = [makeTestTrail(id: 456, name: nil)]

            try repository.saveTrails(trails, for: regionId)
            try repository.deleteTrails(for: regionId)

            let loaded = try repository.loadTrails(for: regionId)
            #expect(loaded.isEmpty)
        }
    }

    // MARK: - Multiple Regions

    @Test("Trails are isolated by region ID")
    func trailsIsolatedByRegion() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionA = UUID()
            let regionB = UUID()

            try repository.saveTrails([makeTestTrail(id: 1, name: "Trail A")], for: regionA)
            try repository.saveTrails([makeTestTrail(id: 2, name: "Trail B")], for: regionB)

            let loadedA = try repository.loadTrails(for: regionA)
            let loadedB = try repository.loadTrails(for: regionB)

            #expect(loadedA.count == 1)
            #expect(loadedA[0].name == "Trail A")
            #expect(loadedB.count == 1)
            #expect(loadedB[0].name == "Trail B")
        }
    }

    @Test("Delete only removes specified region")
    func deleteOnlySpecifiedRegion() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionA = UUID()
            let regionB = UUID()

            try repository.saveTrails([makeTestTrail(id: 1, name: "Trail A")], for: regionA)
            try repository.saveTrails([makeTestTrail(id: 2, name: "Trail B")], for: regionB)

            try repository.deleteTrails(for: regionA)

            let loadedA = try repository.loadTrails(for: regionA)
            let loadedB = try repository.loadTrails(for: regionB)

            #expect(loadedA.isEmpty)
            #expect(loadedB.count == 1)
        }
    }

    // MARK: - Edge Cases

    @Test("Delete on non-existent region does not throw")
    func deleteNonExistentRegion() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            // Should not throw
            try repository.deleteTrails(for: regionId)
        }
    }

    @Test("Save overwrites existing trails for region")
    func saveOverwritesExisting() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            try repository.saveTrails([makeTestTrail(id: 1, name: "First")], for: regionId)
            try repository.saveTrails([makeTestTrail(id: 2, name: "Second")], for: regionId)

            let loaded = try repository.loadTrails(for: regionId)
            #expect(loaded.count == 1)
            #expect(loaded[0].name == "Second")
        }
    }

    @Test("Can save multiple trails")
    func saveMultipleTrails() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            let trails = [
                makeTestTrail(id: 1, name: "Trail 1"),
                makeTestTrail(id: 2, name: "Trail 2"),
                makeTestTrail(id: 3, name: "Trail 3"),
            ]

            try repository.saveTrails(trails, for: regionId)
            let loaded = try repository.loadTrails(for: regionId)

            #expect(loaded.count == 3)
        }
    }

    @Test("Empty trails array can be saved and loaded")
    func saveEmptyArray() throws {
        try withTempDirectory { tempDir in
            let repository = FileTrailRepository(baseURL: tempDir)
            let regionId = UUID()

            try repository.saveTrails([], for: regionId)
            let loaded = try repository.loadTrails(for: regionId)

            #expect(loaded.isEmpty)
        }
    }
}

// MARK: - Protocol Conformance Tests

@Suite("TrailRepository Protocol Tests")
struct TrailRepositoryProtocolTests {
    @Test("FileTrailRepository conforms to protocol")
    func fileRepositoryConformsToProtocol() {
        let repo: TrailRepository = FileTrailRepository()
        // Compiles = conforms
        #expect(true)
        _ = repo // Silence unused warning
    }
}
