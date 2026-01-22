import Foundation

/// Type-safe layer identifier with consistent naming conventions.
///
/// Provides centralized layer ID definitions to avoid string literal duplication
/// and ensure consistent naming across the codebase.
///
/// ## Naming Conventions
/// - Contour layers: `contour`, `contour_index`, `contour_label` (underscore pattern)
/// - Base layers: `{original}-base` suffix (dash pattern)
/// - Hillshade: `hillshade`
struct LayerID: Hashable, Equatable, CustomStringConvertible {
    /// Namespace for grouping related layers.
    enum Namespace: String {
        case contour
        case hillshade
        case base
        case trails
    }

    let namespace: Namespace
    let name: String
    let variant: String?

    /// The string identifier used by MapLibre.
    ///
    /// Format depends on namespace:
    /// - `.base`: `"{name}-base"`
    /// - `.contour`: `"contour"` or `"contour_{variant}"`
    /// - `.hillshade`: `"hillshade"`
    var identifier: String {
        switch namespace {
        case .base:
            return "\(name)-base"
        case .contour:
            if let variant {
                return "contour_\(variant)"
            }
            return "contour"
        case .hillshade:
            return "hillshade"
        case .trails:
            return "trails"
        }
    }

    var description: String { identifier }

    // MARK: - Predefined Layer IDs

    /// Main contour lines layer (all contours).
    static let contour = LayerID(namespace: .contour, name: "line", variant: nil)

    /// Index contour lines (every 50m/100m depending on zoom).
    static let contourIndex = LayerID(namespace: .contour, name: "line", variant: "index")

    /// Contour elevation labels.
    static let contourLabel = LayerID(namespace: .contour, name: "label", variant: "label")

    /// Hillshade layer from terrain DEM.
    static let hillshade = LayerID(namespace: .hillshade, name: "layer", variant: nil)

    // MARK: - Trail Layer ID

    /// Single trail overlay layer (combined filter, no duplicate rendering).
    /// User toggles control which filters are applied, not separate layers.
    static let trails = LayerID(namespace: .trails, name: "all", variant: nil)

    /// Creates a base layer ID from an original layer ID.
    ///
    /// Base layers are duplicates of online layers that reference the bundled
    /// MBTiles source for zoom levels 0-6.
    ///
    /// - Parameter originalID: The original layer's identifier.
    /// - Returns: A new LayerID with `-base` suffix.
    static func base(for originalID: String) -> LayerID {
        LayerID(namespace: .base, name: originalID, variant: nil)
    }

    /// All contour-related layer IDs.
    static var contourLayers: [LayerID] {
        [.contour, .contourIndex, .contourLabel]
    }
}

// MARK: - SourceID

/// Type-safe source identifier with consistent naming.
///
/// Provides centralized source ID definitions to avoid string literal duplication
/// and ensure consistent naming across the codebase.
struct SourceID: Hashable, Equatable, CustomStringConvertible {
    /// The string identifier used by MapLibre.
    let identifier: String

    var description: String { identifier }

    // MARK: - Predefined Source IDs

    /// OpenMapTiles vector tile source (online, zoom 7+).
    static let openmaptiles = SourceID(identifier: "openmaptiles")

    /// OpenMapTiles base source from bundled MBTiles (offline, zoom 0-6).
    static let openmaptilesBase = SourceID(identifier: "openmaptiles-base")

    /// Contour vector tiles from MapTiler.
    static let contours = SourceID(identifier: "contours")

    /// Terrain DEM tiles from AWS (for hillshade).
    static let terrainDEM = SourceID(identifier: "terrain-dem")

    /// Raster tiles source (for terrain/satellite styles).
    static let rasterTiles = SourceID(identifier: "raster-tiles")

    /// Natural Earth 2 shaded relief (bundled raster).
    static let ne2Shaded = SourceID(identifier: "ne2_shaded")

    /// MapLibre annotations source.
    static let annotations = SourceID(identifier: "org.maplibre.annotations")

    /// Trail overlay tiles from OpenFreeMap (or future DIY source).
    static let trails = SourceID(identifier: "trails")
}
