import CoreLocation
import Foundation

/// Represents a single tile in the hierarchical selection grid.
/// Uses standard Web Mercator tile coordinates (XYZ scheme).
///
/// Grid cells form a hierarchy where each zoom level N tile contains 4 tiles at zoom level N+1.
/// The grid system uses zoom levels 8 through 13 for download selection.
struct GridCell: Identifiable, Hashable, Codable, Sendable {
    // MARK: - Constants

    /// Minimum zoom level for grid display (largest cells, ~150km, ~9GB).
    static let minimumDisplayZoom = 8

    /// Maximum zoom level for grid display (smallest cells, ~4.5km, ~9MB).
    static let maximumDisplayZoom = 13

    // MARK: - Properties

    /// X coordinate of the tile (column index, 0 from west).
    let tileX: Int

    /// Y coordinate of the tile (row index, 0 from north).
    let tileY: Int

    /// Zoom level of the tile (higher = smaller area, more tiles).
    let zoom: Int

    /// Unique identifier for the cell in "zoom/x/y" format.
    var id: String { "\(zoom)/\(tileX)/\(tileY)" }

    // MARK: - Initialization

    /// Creates a grid cell from tile coordinates.
    /// - Parameters:
    ///   - tileX: X coordinate (column)
    ///   - tileY: Y coordinate (row)
    ///   - zoom: Zoom level
    init(tileX: Int, tileY: Int, zoom: Int) {
        self.tileX = tileX
        self.tileY = tileY
        self.zoom = zoom
    }

    /// Creates a grid cell from a geographic coordinate at a specific zoom level.
    ///
    /// Clamps latitude to Mercator bounds (approximately +/-85.051129 degrees)
    /// to avoid division by zero at the poles where the Mercator projection
    /// is undefined.
    ///
    /// - Parameters:
    ///   - coordinate: Geographic coordinate (latitude/longitude)
    ///   - zoom: Zoom level for the tile
    /// - Returns: The grid cell containing the coordinate
    static func from(coordinate: CLLocationCoordinate2D, zoom: Int) -> GridCell {
        let tileCount = Double(1 << zoom) // 2^zoom
        let maxTile = Int(tileCount) - 1

        // Clamp latitude to Mercator bounds to avoid division by zero at poles
        let clampedLat = min(max(coordinate.latitude, -85.051129), 85.051129)
        let clampedLon = min(max(coordinate.longitude, -180.0), 180.0)

        // Longitude to tile X (simple linear mapping)
        let rawTileX = Int(floor((clampedLon + 180) / 360 * tileCount))
        let tileX = min(max(rawTileX, 0), maxTile)

        // Latitude to tile Y (Mercator projection)
        let latRad = clampedLat * .pi / 180
        let rawTileY = Int(floor((1 - log(tan(latRad) + 1 / cos(latRad)) / .pi) / 2 * tileCount))
        let tileY = min(max(rawTileY, 0), maxTile)

        return GridCell(tileX: tileX, tileY: tileY, zoom: zoom)
    }

    // MARK: - Bounds Calculation

    /// Geographic bounds of this tile.
    var bounds: CoordinateBounds {
        let tileCount = Double(1 << zoom) // 2^zoom

        // Tile edges in tile coordinates
        let west = Double(tileX) / tileCount * 360.0 - 180.0
        let east = Double(tileX + 1) / tileCount * 360.0 - 180.0

        // Mercator projection for latitude
        let north = tileYToLatitude(tileY: tileY, zoom: zoom)
        let south = tileYToLatitude(tileY: tileY + 1, zoom: zoom)

        return CoordinateBounds(
            southwest: CoordinateBounds.Coordinate(latitude: south, longitude: west),
            northeast: CoordinateBounds.Coordinate(latitude: north, longitude: east)
        )
    }

    /// Converts a tile Y coordinate to latitude using inverse Mercator projection.
    private func tileYToLatitude(tileY: Int, zoom: Int) -> Double {
        let tileCount = Double(1 << zoom)
        let yNormalized = 1 - 2 * Double(tileY) / tileCount
        return atan(sinh(.pi * yNormalized)) * 180.0 / .pi
    }

    // MARK: - Hierarchy Navigation

    /// Parent cell at zoom level - 1.
    /// Returns `nil` if this cell is at the minimum display zoom (zoom 8).
    var parent: GridCell? {
        guard zoom > Self.minimumDisplayZoom else { return nil }

        // Parent tile coordinates are half of child coordinates (integer division)
        return GridCell(
            tileX: tileX / 2,
            tileY: tileY / 2,
            zoom: zoom - 1
        )
    }

    /// Child cells at zoom level + 1 (4 children forming a 2x2 grid).
    /// Returns empty array if this cell is at the maximum display zoom (zoom 10).
    var children: [GridCell] {
        guard zoom < Self.maximumDisplayZoom else { return [] }

        let childZoom = zoom + 1
        let baseX = tileX * 2
        let baseY = tileY * 2

        return [
            GridCell(tileX: baseX, tileY: baseY, zoom: childZoom),
            GridCell(tileX: baseX + 1, tileY: baseY, zoom: childZoom),
            GridCell(tileX: baseX, tileY: baseY + 1, zoom: childZoom),
            GridCell(tileX: baseX + 1, tileY: baseY + 1, zoom: childZoom),
        ]
    }

    /// All descendant cells from this cell down to the maximum display zoom.
    /// Includes children, grandchildren, etc. but not this cell itself.
    var allDescendants: [GridCell] {
        guard zoom < Self.maximumDisplayZoom else { return [] }

        var descendants: [GridCell] = []
        var currentLevel = children

        while !currentLevel.isEmpty {
            descendants.append(contentsOf: currentLevel)
            currentLevel = currentLevel.flatMap(\.children)
        }

        return descendants
    }

    /// The ancestor cell at the minimum display zoom (used for grouping downloads).
    var minimumZoomAncestor: GridCell {
        guard zoom > Self.minimumDisplayZoom else { return self }

        var current = self
        while current.zoom > Self.minimumDisplayZoom {
            guard let parentCell = current.parent else { break }
            current = parentCell
        }
        return current
    }

    // MARK: - Display Name

    /// Human-readable name for the cell based on its approximate location.
    ///
    /// Uses correct hemisphere suffixes: N/S for latitude, E/W for longitude.
    var displayName: String {
        let center = bounds.center
        let latDir = center.latitude >= 0 ? "N" : "S"
        let lonDir = center.longitude >= 0 ? "E" : "W"
        return String(
            format: "%.1f\u{00B0}%@, %.1f\u{00B0}%@",
            abs(center.latitude), latDir,
            abs(center.longitude), lonDir
        )
    }
}

// MARK: - Grid Zoom Level Selection

extension GridCell {
    /// Determines which grid zoom level to display for a given map zoom level.
    /// - Parameter mapZoom: The current map zoom level
    /// - Returns: The grid zoom level (8 through 13)
    static func displayGridZoom(forMapZoom mapZoom: Double) -> Int {
        switch mapZoom {
        case ..<7:
            8 // Extra large cells (~150km) - XL
        case 7 ..< 7.5:
            9 // Very large cells (~75km) - L
        case 7.5 ..< 8.5:
            10 // Large cells (~35km) - M
        case 8.5 ..< 10:
            11 // Medium cells (~17km) - S
        case 10 ..< 11.5:
            12 // Small cells (~9km) - XS
        default:
            maximumDisplayZoom // Extra small cells (~4.5km) - XXS
        }
    }
}
