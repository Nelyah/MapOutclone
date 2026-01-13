import OSLog

/// Centralized logging for the MapOutClone app.
///
/// Provides categorized loggers for different subsystems to enable
/// filtering and analysis in Console.app.
enum AppLogger {
    /// Logger for map-related operations.
    static let map = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MapOutClone", category: "Map")

    /// Logger for offline download operations.
    static let offline = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MapOutClone", category: "Offline")

    /// Logger for style-related operations.
    static let style = Logger(subsystem: Bundle.main.bundleIdentifier ?? "MapOutClone", category: "Style")
}
