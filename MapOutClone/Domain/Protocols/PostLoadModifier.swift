import Foundation

/// Protocol for modifications that must be applied after a MapLibre style loads.
///
/// Use this protocol to document and formalize programmatic layer/source additions
/// that cannot be included in the style JSON file. Each implementation must document
/// the reason why programmatic addition is necessary.
///
/// ## Usage
/// Implementations should be used via `MapLayerConfigurator.applyPostLoadModifications(to:)`
/// which applies all registered modifiers in order.
///
/// ## Example
/// ```swift
/// struct MyModifier: PostLoadModifier {
///     var reason: String { "Custom tiles require runtime URL construction" }
///     var affectedLayers: [LayerID] { [.myCustomLayer] }
///
///     func applyAfterLoad(to style: MLNStyle) {
///         // Add source and/or layers
///     }
/// }
/// ```
protocol PostLoadModifier {
    /// Explains why this modification cannot be included in the style JSON file.
    ///
    /// This should be a clear, technical explanation that helps future developers
    /// understand the constraint. Examples:
    /// - "mbtiles:// URLs cannot be fetched during offline pack downloads"
    /// - "Requires programmatic creation of MLNRasterDEMSource with encoding type"
    var reason: String { get }

    /// The layer IDs that this modifier will add or modify.
    ///
    /// Used for verification and documentation. Return an empty array if the
    /// modifier only adds sources without layers.
    var affectedLayers: [LayerID] { get }

    #if !UNIT_TESTS
        /// Applies the modification to the loaded style.
        ///
        /// This method is called after the style has fully loaded and is safe to modify.
        /// Implementations should:
        /// - Check if the modification has already been applied (idempotent)
        /// - Add sources before layers that reference them
        /// - Log the modification for debugging
        ///
        /// - Parameter style: The fully-loaded MLNStyle to modify.
        func applyAfterLoad(to style: MLNStyle)
    #endif
}

#if !UNIT_TESTS
    import MapLibre
#endif
