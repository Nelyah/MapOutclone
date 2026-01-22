import Foundation

/// Writes timestamped debug messages to a file.
///
/// Thread-safe for concurrent logging. Messages are written asynchronously
/// to avoid blocking the caller.
///
/// Example usage:
/// ```swift
/// let logger = DebugFileLogger(
///     fileURL: FileManager.default.temporaryDirectory
///         .appendingPathComponent("my-debug.log")
/// )
/// logger.log("Something happened")
/// ```
final class DebugFileLogger: Sendable {
    /// The file URL where logs are written.
    let fileURL: URL

    /// Serial queue for thread-safe file writes.
    private let queue = DispatchQueue(label: "com.mapoutclone.debuglogger")

    /// Creates a logger that writes to the specified file.
    ///
    /// - Parameter fileURL: The file URL to write logs to.
    init(fileURL: URL) {
        self.fileURL = fileURL
    }

    /// Logs a timestamped message to the file.
    ///
    /// The message is written asynchronously with an ISO8601 timestamp prefix.
    /// If the file doesn't exist, it will be created.
    ///
    /// - Parameter message: The message to log.
    func log(_ message: String) {
        queue.async { [fileURL] in
            Self.writeLogLine(message, to: fileURL)
        }
    }

    /// Synchronously flushes any pending writes.
    ///
    /// Call this method to ensure all queued log messages have been written
    /// to disk before reading the file contents. Primarily useful for testing.
    func flush() {
        queue.sync {}
    }

    /// Writes a timestamped log line to the specified file URL.
    private static func writeLogLine(_ message: String, to fileURL: URL) {
        let timestamp = ISO8601DateFormatter().string(from: Date())
        let line = "[\(timestamp)] \(message)\n"
        guard let data = line.data(using: .utf8) else { return }

        if FileManager.default.fileExists(atPath: fileURL.path) {
            if let handle = try? FileHandle(forWritingTo: fileURL) {
                handle.seekToEndOfFile()
                handle.write(data)
                try? handle.close()
            }
        } else {
            try? data.write(to: fileURL)
        }
    }
}
