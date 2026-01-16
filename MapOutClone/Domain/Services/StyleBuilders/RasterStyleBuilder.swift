import Foundation
import os

/// Utility for creating MapLibre raster style JSON configurations.
///
/// Centralizes the creation of raster tile style definitions used across
/// the app for map views and offline downloads.
enum RasterStyleBuilder {
    /// Creates a MapLibre-compatible style JSON string for raster tiles with contour support.
    ///
    /// - Note: This method delegates to `StyleJSONBuilder.buildRasterStyle` for consistency.
    ///
    /// - Parameters:
    ///   - tileURLTemplate: The URL template for raster tiles (e.g., "https://tile.opentopomap.org/{z}/{x}/{y}.png")
    ///   - styleName: Optional name for the style (default: "RasterStyle")
    ///   - includeContours: Whether to include the contour source (default: true for terrain styles)
    ///   - contourProvider: Optional contour provider used when contours are included
    /// - Returns: A JSON string containing the MapLibre style definition
    static func buildStyleJSON(
        tileURLTemplate: String,
        styleName: String = "RasterStyle",
        includeContours: Bool = true,
        contourProvider: ContourTileProviding? = nil
    ) -> String {
        guard let data = try? StyleJSONBuilder.buildRasterStyle(
            tileURL: tileURLTemplate,
            name: styleName,
            includeContours: includeContours,
            contourProvider: contourProvider
        ),
            let string = String(data: data, encoding: .utf8)
        else {
            AppLogger.style.error("Failed to build raster style JSON")
            return "{}"
        }
        return string
    }

    /// Saves a style JSON string to a temporary file and returns the URL.
    ///
    /// - Parameters:
    ///   - styleJSON: The style JSON string to save
    ///   - filename: The filename for the temporary file (default: "raster_style.json")
    /// - Returns: The URL to the temporary file, or nil if saving failed
    static func saveToTemporaryFile(_ styleJSON: String, filename: String = "raster_style.json") -> URL? {
        let tempDir = FileManager.default.temporaryDirectory
        let styleURL = tempDir.appendingPathComponent(filename)
        do {
            try styleJSON.write(to: styleURL, atomically: true, encoding: .utf8)
            return styleURL
        } catch {
            AppLogger.style.error("Failed to save style to temporary file: \(error.localizedDescription)")
            return nil
        }
    }

    /// Creates a style URL for a raster tile template.
    ///
    /// Convenience method that creates the JSON and saves it in one step.
    ///
    /// - Parameters:
    ///   - tileURLTemplate: The URL template for raster tiles
    ///   - styleName: Optional name for the style
    ///   - filename: The filename for the temporary file
    ///   - contourProvider: Optional contour provider used when contours are included
    /// - Returns: The URL to the temporary style file, or nil if creation failed
    static func createStyleURL(
        tileURLTemplate: String,
        styleName: String = "RasterStyle",
        filename: String = "raster_style.json",
        contourProvider: ContourTileProviding? = nil
    ) -> URL? {
        let json = buildStyleJSON(
            tileURLTemplate: tileURLTemplate,
            styleName: styleName,
            contourProvider: contourProvider
        )
        return saveToTemporaryFile(json, filename: filename)
    }

    /// Creates a style URL for a raster tile template, throwing on failure.
    ///
    /// - Parameters:
    ///   - tileURLTemplate: The URL template for raster tiles
    ///   - styleName: Optional name for the style
    ///   - filename: The filename for the temporary file
    ///   - contourProvider: Optional contour provider used when contours are included
    /// - Returns: The URL to the temporary style file
    /// - Throws: `RasterStyleError.failedToSaveStyle` if the file cannot be written
    static func createStyleURLThrowing(
        tileURLTemplate: String,
        styleName: String = "RasterStyle",
        filename: String = "raster_style.json",
        contourProvider: ContourTileProviding? = nil
    ) throws -> URL {
        let json = buildStyleJSON(
            tileURLTemplate: tileURLTemplate,
            styleName: styleName,
            contourProvider: contourProvider
        )
        let tempDir = FileManager.default.temporaryDirectory
        let styleURL = tempDir.appendingPathComponent(filename)
        try json.write(to: styleURL, atomically: true, encoding: .utf8)
        return styleURL
    }
}

/// Errors that can occur when building raster styles.
enum RasterStyleError: Error {
    case failedToSaveStyle
}
