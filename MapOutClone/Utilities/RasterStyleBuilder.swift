import Foundation
import os

/// Utility for creating MapLibre raster style JSON configurations.
///
/// Centralizes the creation of raster tile style definitions used across
/// the app for map views and offline downloads.
enum RasterStyleBuilder {
    /// Creates a MapLibre-compatible style JSON string for raster tiles with contour support.
    ///
    /// - Parameters:
    ///   - tileURLTemplate: The URL template for raster tiles (e.g., "https://tile.opentopomap.org/{z}/{x}/{y}.png")
    ///   - styleName: Optional name for the style (default: "RasterStyle")
    ///   - includeContours: Whether to include the contour source (default: true for terrain styles)
    /// - Returns: A JSON string containing the MapLibre style definition
    static func buildStyleJSON(
        tileURLTemplate: String,
        styleName: String = "RasterStyle",
        includeContours: Bool = true
    ) -> String {
        let contourProvider = MapTilerContourProvider()

        // Build contour source JSON if enabled
        let contourSourceJSON = includeContours ? """
            ,
                "contours": {
                    "type": "vector",
                    "tiles": ["\(contourProvider.tileURLTemplate)"],
                    "minzoom": \(contourProvider.minZoom),
                    "maxzoom": \(contourProvider.maxZoom)
                }
        """ : ""

        return """
        {
            "version": 8,
            "name": "\(styleName)",
            "sources": {
                "raster-tiles": {
                    "type": "raster",
                    "tiles": ["\(tileURLTemplate)"],
                    "tileSize": 256,
                    "minzoom": 0,
                    "maxzoom": 17
                }\(contourSourceJSON)
            },
            "layers": [
                {
                    "id": "raster-layer",
                    "type": "raster",
                    "source": "raster-tiles",
                    "minzoom": 0,
                    "maxzoom": 22
                }
            ]
        }
        """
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
    /// - Returns: The URL to the temporary style file, or nil if creation failed
    static func createStyleURL(
        tileURLTemplate: String,
        styleName: String = "RasterStyle",
        filename: String = "raster_style.json"
    ) -> URL? {
        let json = buildStyleJSON(tileURLTemplate: tileURLTemplate, styleName: styleName)
        return saveToTemporaryFile(json, filename: filename)
    }

    /// Creates a style URL for a raster tile template, throwing on failure.
    ///
    /// - Parameters:
    ///   - tileURLTemplate: The URL template for raster tiles
    ///   - styleName: Optional name for the style
    ///   - filename: The filename for the temporary file
    /// - Returns: The URL to the temporary style file
    /// - Throws: `RasterStyleError.failedToSaveStyle` if the file cannot be written
    static func createStyleURLThrowing(
        tileURLTemplate: String,
        styleName: String = "RasterStyle",
        filename: String = "raster_style.json"
    ) throws -> URL {
        let json = buildStyleJSON(tileURLTemplate: tileURLTemplate, styleName: styleName)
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
