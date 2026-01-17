import Foundation
import os

/// File-based storage for offline region metadata with versioning support.
///
/// This repository persists region metadata to a JSON file in the app's
/// Documents directory. It includes schema versioning to support future
/// data migrations.
final class FileOfflineRegionRepository: OfflineRegionRepository {
    /// Current schema version. Increment when making breaking changes to storage format.
    private static let currentSchemaVersion = 1

    /// Logger for repository operations.
    private static let logger = Logger(subsystem: "com.nelyah.MapOutClone", category: "repository")

    /// URL of the storage file.
    private let fileURL: URL

    /// Container that wraps region data with schema version.
    private struct StorageContainer: Codable {
        let schemaVersion: Int
        let regions: [OfflineRegion]
    }

    /// Creates a file-based repository.
    ///
    /// - Parameter fileURL: Optional custom file URL. If nil, uses default location in Documents.
    init(fileURL: URL? = nil) {
        if let url = fileURL {
            self.fileURL = url
        } else {
            let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            self.fileURL = documentsDir.appendingPathComponent("offline_regions.json")
        }
    }

    // MARK: - OfflineRegionRepository

    func loadRegions() throws -> [OfflineRegion] {
        guard FileManager.default.fileExists(atPath: self.fileURL.path) else {
            Self.logger.debug("No stored regions file found at \(self.fileURL.path)")
            return []
        }

        let data = try Data(contentsOf: fileURL)
        let container = try JSONDecoder().decode(StorageContainer.self, from: data)

        Self.logger.debug("Loaded \(container.regions.count) regions (schema v\(container.schemaVersion))")

        // Handle migrations for older schema versions
        if container.schemaVersion < Self.currentSchemaVersion {
            return try migrate(from: container)
        }

        return container.regions
    }

    func saveRegions(_ regions: [OfflineRegion]) throws {
        let container = StorageContainer(
            schemaVersion: Self.currentSchemaVersion,
            regions: regions
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(container)
        try data.write(to: fileURL, options: .atomic)

        Self.logger.debug("Saved \(regions.count) regions to \(self.fileURL.path)")
    }

    func clearAll() throws {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            try FileManager.default.removeItem(at: fileURL)
            Self.logger.debug("Cleared all stored regions")
        }
    }

    // MARK: - Migration

    /// Migrates data from an older schema version to current.
    ///
    /// Migration path should be chained: v1 -> v2 -> v3 -> current.
    /// Each version migration should only handle one step.
    private func migrate(from container: StorageContainer) throws -> [OfflineRegion] {
        Self.logger.info("Migrating from schema v\(container.schemaVersion) to v\(Self.currentSchemaVersion)")

        // Future migrations go here:
        // switch container.schemaVersion {
        // case 1:
        //     let migratedRegions = migrateV1ToV2(container.regions)
        //     return try migrate(from: StorageContainer(schemaVersion: 2, regions: migratedRegions))
        // default:
        //     return container.regions
        // }

        // Currently no migrations needed
        return container.regions
    }

    // MARK: - UserDefaults Migration

    /// Migrates data from legacy UserDefaults storage.
    ///
    /// This should be called once during app initialization, before creating
    /// the OfflineManager. If migration succeeds, the UserDefaults key is removed.
    ///
    /// - Parameter repository: The repository to migrate data to.
    static func migrateFromUserDefaults(to repository: OfflineRegionRepository) {
        let key = "offline_regions"
        guard let data = UserDefaults.standard.data(forKey: key),
              let regions = try? JSONDecoder().decode([OfflineRegion].self, from: data)
        else {
            logger.debug("No UserDefaults data to migrate")
            return
        }

        do {
            try repository.saveRegions(regions)
            UserDefaults.standard.removeObject(forKey: key)
            logger.info("Migrated \(regions.count) regions from UserDefaults")
        } catch {
            // Log but don't crash - old data remains in UserDefaults for next attempt
            logger.error("Migration from UserDefaults failed: \(error.localizedDescription)")
        }
    }
}
