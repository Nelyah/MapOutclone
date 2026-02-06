import Foundation
import os

/// File-based trail repository following FileOfflineRegionRepository pattern.
///
/// Stores trails as JSON at: Documents/trails/{regionId}/trails.json
/// Each region has its own directory to allow atomic deletion.
final class FileTrailRepository: TrailRepository, Sendable {
    /// Logger for repository operations.
    private static let logger = Logger(subsystem: "com.nelyah.MapOutClone", category: "trailRepository")

    /// Base URL for trail storage (typically Documents directory).
    private let baseURL: URL

    /// JSON encoder created locally in each method to maintain Sendable conformance.
    /// JSONEncoder is not Sendable, so we avoid storing it as a property.

    /// JSON decoder created locally in each method to maintain Sendable conformance.
    /// JSONDecoder is not Sendable, so we avoid storing it as a property.

    /// Creates a file-based trail repository.
    ///
    /// - Parameter baseURL: Optional custom base URL. If nil, uses default Documents directory.
    init(baseURL: URL? = nil) {
        if let url = baseURL {
            self.baseURL = url.appendingPathComponent("trails")
        } else {
            let documentsDir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            self.baseURL = documentsDir.appendingPathComponent("trails")
        }
    }

    // MARK: - TrailRepository

    func loadTrails(for regionId: UUID) throws -> [CachedTrail] {
        let fileURL = trailsURL(for: regionId)
        guard FileManager.default.fileExists(atPath: fileURL.path) else {
            Self.logger.debug("No trails file found for region \(regionId.uuidString)")
            return []
        }

        let data = try Data(contentsOf: fileURL)
        let decoder = JSONDecoder()
        let trails = try decoder.decode([CachedTrail].self, from: data)

        Self.logger.debug("Loaded \(trails.count) trails for region \(regionId.uuidString)")
        return trails
    }

    func saveTrails(_ trails: [CachedTrail], for regionId: UUID) throws {
        let dirURL = regionDirectory(for: regionId)
        try FileManager.default.createDirectory(at: dirURL, withIntermediateDirectories: true)

        let encoder = JSONEncoder()
        let data = try encoder.encode(trails)
        try data.write(to: trailsURL(for: regionId), options: .atomic)

        Self.logger.debug("Saved \(trails.count) trails for region \(regionId.uuidString)")
    }

    func deleteTrails(for regionId: UUID) throws {
        let dirURL = regionDirectory(for: regionId)
        guard FileManager.default.fileExists(atPath: dirURL.path) else {
            Self.logger.debug("No trails directory to delete for region \(regionId.uuidString)")
            return
        }

        try FileManager.default.removeItem(at: dirURL)
        Self.logger.debug("Deleted trails for region \(regionId.uuidString)")
    }

    // MARK: - Private Helpers

    /// Returns the directory for a specific region's trail data.
    private func regionDirectory(for regionId: UUID) -> URL {
        baseURL.appendingPathComponent(regionId.uuidString)
    }

    /// Returns the trails.json file URL for a specific region.
    private func trailsURL(for regionId: UUID) -> URL {
        regionDirectory(for: regionId).appendingPathComponent("trails.json")
    }
}
