import Foundation

/// MapLibre-free adapter DTO for rendered-feature attributes.
///
/// Keys are normalized to lowercase to support provider-defined key fallbacks.
struct RenderedFeatureAttributes: Equatable, Sendable {
    /// Normalized attribute values keyed by lowercase key.
    private let normalizedValues: [String: String]

    /// Creates a normalized attribute snapshot.
    ///
    /// - Parameter values: Raw stringified values keyed by original attribute key.
    init(values: [String: String]) {
        normalizedValues = values.reduce(into: [:]) { result, entry in
            result[entry.key.lowercased()] = entry.value
        }
    }

    /// Returns the first available string value for the given candidate keys.
    ///
    /// - Parameter keys: Candidate keys in preference order.
    /// - Returns: First matching value if found.
    func firstStringValue(for keys: [String]) -> String? {
        for key in keys {
            if let value = normalizedValues[key.lowercased()], !value.isEmpty {
                return value
            }
        }
        return nil
    }

    /// Returns the first parseable `Int64` value for the given candidate keys.
    ///
    /// - Parameter keys: Candidate keys in preference order.
    /// - Returns: Parsed integer value when available.
    func firstInt64Value(for keys: [String]) -> Int64? {
        for key in keys {
            guard let rawValue = normalizedValues[key.lowercased()], !rawValue.isEmpty else {
                continue
            }

            if let intValue = Int64(rawValue) {
                return intValue
            }

            if let doubleValue = Double(rawValue) {
                return Int64(doubleValue)
            }
        }
        return nil
    }
}
