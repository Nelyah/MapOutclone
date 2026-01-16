import Foundation

/// Bridges OfflineStyleLoader into the OfflineStyleStatusProviding protocol.
struct OfflineStyleStatusProvider: OfflineStyleStatusProviding {
    private let contourProvider: ContourTileProviding?
    private let includeContours: Bool

    /// Creates a status provider with contour configuration.
    init(contourProvider: ContourTileProviding?, includeContours: Bool) {
        self.contourProvider = contourProvider
        self.includeContours = includeContours
    }

    /// Returns the current offline style status.
    func offlineStyleStatus() -> OfflineStyleStatus {
        OfflineStyleLoader.offlineStyleStatus()
    }

    /// Regenerates the offline style with the configured contour settings.
    func regenerateOfflineStyle() throws -> URL {
        try OfflineStyleLoader.regenerateOfflineStyle(
            contourProvider: contourProvider,
            includeContours: includeContours
        )
    }
}
