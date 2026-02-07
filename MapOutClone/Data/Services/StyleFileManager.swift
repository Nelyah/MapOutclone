import Foundation

/// Default implementation of style file management.
///
/// Generates stable filenames based on style, purpose, and configuration.
/// Caches files lazily and validates before returning.
final class DefaultStyleFileManager: StyleFileManaging {
    private let fileManager: FileManaging
    private let cacheDirectory: URL

    /// Current schema version. Bump to invalidate all cached styles.
    /// v2: Removed minzoom/maxzoom from contour layers to allow overzooming.
    /// v3: Local fonts bundled - forces regeneration of cached styles.
    /// v4: Switched contour provider from MapTiler to Thunderforest.
    /// v5: Expanded bundled fonts from 0-1023 to 0-2047 for better international support.
    /// v6: Include hillshade DEM source/layer in vector download styles.
    private static let schemaVersion = 6

    /// Creates a style file manager.
    ///
    /// Falls back to the temporary directory if no caches directory is available.
    ///
    /// - Parameters:
    ///   - fileManager: File manager for file operations.
    ///   - cacheDirectory: Optional custom cache directory.
    init(
        fileManager: FileManaging = FileManager.default,
        cacheDirectory: URL? = nil
    ) {
        self.fileManager = fileManager
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            guard let cachesURL = fileManager.urls(for: .cachesDirectory, in: .userDomainMask).first else {
                // Fall back to temporary directory if caches directory is unavailable
                self.cacheDirectory = fileManager.temporaryDirectory
                    .appendingPathComponent("styles")
                return
            }
            self.cacheDirectory = cachesURL.appendingPathComponent("styles")
        }
    }

    func downloadStyleURL(for style: MapStyle, generator: () throws -> Data) throws -> URL {
        let filename = "\(style.rawValue)_download_v\(Self.schemaVersion).json"
        return try styleURL(filename: filename, generator: generator)
    }

    func renderStyleURL(
        for style: MapStyle,
        configuration: MapLayerConfiguration,
        generator: () throws -> Data
    ) throws -> URL {
        // Include bundle hash to invalidate cache when app is reinstalled
        // (the mbtiles:// URL changes with new bundle UUID)
        let bundleHash = BundledTilesConfig.bundlePathHash
        let filename = "\(style.rawValue)_render_\(configuration.cacheKey)_v\(Self.schemaVersion)_b\(bundleHash).json"
        return try styleURL(filename: filename, generator: generator)
    }

    func invalidateRenderStyle(for style: MapStyle, configuration: MapLayerConfiguration) throws {
        let bundleHash = BundledTilesConfig.bundlePathHash
        let filename = "\(style.rawValue)_render_\(configuration.cacheKey)_v\(Self.schemaVersion)_b\(bundleHash).json"
        let url = cacheDirectory.appendingPathComponent(filename)
        if fileManager.fileExists(atPath: url.path) {
            try fileManager.removeItem(at: url)
        }
    }

    func clearAll() throws {
        if fileManager.fileExists(atPath: cacheDirectory.path) {
            try fileManager.removeItem(at: cacheDirectory)
        }
    }

    // MARK: - Private

    private func styleURL(filename: String, generator: () throws -> Data) throws -> URL {
        let url = cacheDirectory.appendingPathComponent(filename)

        // Return cached if exists
        if fileManager.fileExists(atPath: url.path) {
            return url
        }

        // Ensure directory exists
        try fileManager.createDirectory(
            at: cacheDirectory,
            withIntermediateDirectories: true,
            attributes: nil
        )

        // Generate and write
        let data = try generator()
        try data.write(to: url, options: .atomic)

        return url
    }
}
