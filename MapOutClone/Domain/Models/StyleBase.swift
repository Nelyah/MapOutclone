import Foundation

/// Represents the foundation of a map style before overlays are applied.
///
/// Abstracts the difference between raster styles (generated from scratch)
/// and vector styles (fetched from remote URL).
enum StyleBase {
    /// Raster style built from scratch with a tile URL.
    /// Used for terrain maps where we control the entire style.
    case raster(tileURL: String, name: String)

    /// Vector style from fetched JSON data.
    /// Used for styles like OpenFreeMap/Liberty where we merge overlays.
    case vector(baseStyleData: Data)
}
