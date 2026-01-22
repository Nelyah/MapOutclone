// MapOutClone/Domain/Protocols/StyleOverlay.swift
import Foundation

#if !UNIT_TESTS
    import MapLibre
#endif

/// Represents an optional overlay that can be added to a map style.
///
/// Overlays can contribute JSON to the style file, apply modifications
/// programmatically after style load, or both. Use this protocol to add
/// new layer types (contours, hillshade, slope shading, etc.) without
/// modifying StyleJSONBuilder's core logic.
protocol StyleOverlay {
    /// Unique identifier for this overlay type (e.g., "contours", "hillshade").
    var overlayID: String { get }

    /// The source this overlay uses.
    var sourceID: SourceID { get }

    /// Layer IDs this overlay contributes.
    var layerIDs: [LayerID] { get }

    /// Whether this overlay's source requires programmatic creation.
    ///
    /// If true, `sourceJSON()` should return nil. Sources that require
    /// programmatic creation include `MLNRasterDEMSource` with specific
    /// encoding types or sources with runtime-determined URLs.
    var requiresProgrammaticSource: Bool { get }

    /// Source definition for style JSON.
    ///
    /// Return nil if source must be created programmatically (e.g., `MLNRasterDEMSource`).
    /// The returned dictionary should be a valid MapLibre source definition.
    func sourceJSON() -> [String: Any]?

    /// Layer definitions for style JSON.
    ///
    /// Return an empty array if layers must be added programmatically.
    /// Each dictionary should be a valid MapLibre layer definition.
    func layersJSON() -> [[String: Any]]

    #if !UNIT_TESTS
        /// Applies programmatic modifications after the style loads.
        ///
        /// Implement this method for overlays that require programmatic source
        /// or layer creation (when `requiresProgrammaticSource` is true).
        /// Default implementation does nothing.
        ///
        /// - Parameter style: The MapLibre style to modify.
        func applyAfterLoad(to style: MLNStyle)
    #endif
}

#if !UNIT_TESTS
    extension StyleOverlay {
        /// Default implementation does nothing.
        func applyAfterLoad(to _: MLNStyle) {
            // Default: no programmatic modifications needed
        }
    }
#endif
