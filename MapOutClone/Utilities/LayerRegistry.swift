import Foundation

/// Central registry for layer tracking and verification.
///
/// Provides utilities to verify that expected layers exist in an MLNStyle
/// and track the origin of each layer (JSON vs programmatic).
enum LayerRegistry {
    /// Origin of a layer definition.
    enum LayerOrigin: CustomStringConvertible {
        /// Layer is defined in the style JSON file.
        case styleJSON

        /// Layer is added programmatically after style loads.
        /// The associated string explains why this is necessary.
        case programmatic(reason: String)

        var description: String {
            switch self {
            case .styleJSON:
                return "Style JSON"
            case let .programmatic(reason):
                return "Programmatic: \(reason)"
            }
        }
    }

    /// An expected layer entry in the registry.
    struct LayerEntry {
        let layerID: LayerID
        let origin: LayerOrigin
        let sourceID: String?

        init(layerID: LayerID, origin: LayerOrigin, sourceID: String? = nil) {
            self.layerID = layerID
            self.origin = origin
            self.sourceID = sourceID
        }
    }

    /// Result of verifying a layer's existence.
    enum VerificationResult {
        case found(layerID: LayerID, position: Int)
        case missing(layerID: LayerID, origin: LayerOrigin)
    }

    // MARK: - Expected Layers

    /// All layers expected in the current style configuration.
    static var expectedLayers: [LayerEntry] {
        [
            LayerEntry(
                layerID: .contour,
                origin: .styleJSON,
                sourceID: "contours"
            ),
            LayerEntry(
                layerID: .contourIndex,
                origin: .styleJSON,
                sourceID: "contours"
            ),
            LayerEntry(
                layerID: .contourLabel,
                origin: .styleJSON,
                sourceID: "contours"
            ),
            LayerEntry(
                layerID: .hillshade,
                origin: .programmatic(reason: "Requires MLNRasterDEMSource creation"),
                sourceID: "terrain-dem"
            ),
        ]
    }
}

// MARK: - MLNStyle Verification (requires MapLibre)

#if !UNIT_TESTS
    import MapLibre
    import os

    extension LayerRegistry {
        /// Verifies that expected layers exist in the style.
        ///
        /// - Parameter style: The MLNStyle to verify.
        /// - Returns: Array of verification results for each expected layer.
        static func verify(in style: MLNStyle) -> [VerificationResult] {
            let layerIdentifiers = style.layers.map(\.identifier)
            let layerPositions = Dictionary(
                uniqueKeysWithValues: layerIdentifiers.enumerated().map { ($1, $0) }
            )

            return expectedLayers.map { entry in
                let identifier = entry.layerID.identifier
                if let position = layerPositions[identifier] {
                    return .found(layerID: entry.layerID, position: position)
                } else {
                    return .missing(layerID: entry.layerID, origin: entry.origin)
                }
            }
        }

        /// Checks if all contour layers exist in the style.
        ///
        /// - Parameter style: The MLNStyle to check.
        /// - Returns: True if all three contour layers exist.
        static func hasAllContourLayers(in style: MLNStyle) -> Bool {
            LayerID.contourLayers.allSatisfy { layerID in
                style.layer(withIdentifier: layerID.identifier) != nil
            }
        }

        /// Gets positions of contour layers in the style's layer array.
        ///
        /// - Parameter style: The MLNStyle to inspect.
        /// - Returns: Dictionary mapping layer IDs to their positions.
        static func contourLayerPositions(in style: MLNStyle) -> [LayerID: Int] {
            let allLayers = style.layers.enumerated()
            var positions: [LayerID: Int] = [:]

            for layerID in LayerID.contourLayers {
                if let position = allLayers.first(where: { $0.element.identifier == layerID.identifier })?.offset {
                    positions[layerID] = position
                }
            }

            return positions
        }

        /// Logs verification results using AppLogger.
        ///
        /// - Parameters:
        ///   - results: The verification results to log.
        ///   - style: The MLNStyle being verified (for context).
        static func logVerification(_ results: [VerificationResult], for style: MLNStyle) {
            let totalLayers = style.layers.count

            for result in results {
                switch result {
                case let .found(layerID, position):
                    AppLogger.map.debug(
                        "✅ Layer '\(layerID.identifier)' found at position \(position)/\(totalLayers)"
                    )
                case let .missing(layerID, origin):
                    AppLogger.map.warning(
                        "❌ Layer '\(layerID.identifier)' MISSING (expected from: \(origin))"
                    )
                }
            }
        }
    }
#endif
