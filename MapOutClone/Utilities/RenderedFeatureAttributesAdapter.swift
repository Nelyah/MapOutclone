import Foundation
#if canImport(MapLibre)
    import MapLibre
#endif

/// Converts MapLibre rendered-feature attributes into a domain DTO.
enum RenderedFeatureAttributesAdapter {
    #if canImport(MapLibre)
        /// Converts a rendered MapLibre feature into normalized attribute DTO form.
        ///
        /// - Parameter feature: MapLibre feature returned by rendered-feature queries.
        /// - Returns: MapLibre-free attribute DTO for domain services.
        static func adapt(feature: MLNFeature) -> RenderedFeatureAttributes {
            adapt(rawAttributes: feature.attributes)
        }
    #endif

    /// Converts a raw attributes dictionary into normalized attribute DTO form.
    ///
    /// - Parameter rawAttributes: Raw key/value attributes.
    /// - Returns: MapLibre-free attribute DTO for domain services.
    static func adapt(rawAttributes: [AnyHashable: Any]) -> RenderedFeatureAttributes {
        var values: [String: String] = [:]

        for (key, value) in rawAttributes {
            let normalizedKey = String(describing: key)

            if let stringValue = value as? String {
                values[normalizedKey] = stringValue
            } else if let boolValue = value as? Bool {
                values[normalizedKey] = boolValue ? "true" : "false"
            } else if let numberValue = value as? NSNumber {
                values[normalizedKey] = numberValue.stringValue
            } else {
                values[normalizedKey] = String(describing: value)
            }
        }

        return RenderedFeatureAttributes(values: values)
    }
}
