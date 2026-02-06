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

    /// Maximum log file size in bytes before rotation (5 MB).
    let maxLogFileSize: UInt64

    /// Serial queue for thread-safe file writes.
    private let queue = DispatchQueue(label: "com.mapoutclone.debuglogger")

    /// Creates a logger that writes to the specified file.
    ///
    /// - Parameters:
    ///   - fileURL: The file URL to write logs to.
    ///   - maxLogFileSize: Maximum file size in bytes before rotation (default 5 MB).
    init(fileURL: URL, maxLogFileSize: UInt64 = 5_000_000) {
        self.fileURL = fileURL
        self.maxLogFileSize = maxLogFileSize
    }

    /// Logs a timestamped message to the file.
    ///
    /// The message is written asynchronously with an ISO8601 timestamp prefix.
    /// If the file doesn't exist, it will be created.
    ///
    /// - Parameter message: The message to log.
    func log(_ message: String) {
        queue.async { [fileURL, maxLogFileSize] in
            Self.writeLogLine(message, to: fileURL, maxSize: maxLogFileSize)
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
    private static func writeLogLine(_ message: String, to fileURL: URL, maxSize: UInt64) {
        rotateIfNeeded(fileURL: fileURL, maxSize: maxSize)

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

    /// Rotates the log file if it exceeds the maximum size.
    ///
    /// Deletes the existing file and starts fresh when the file
    /// grows beyond the configured maximum size.
    ///
    /// - Parameters:
    ///   - fileURL: The log file URL to check.
    ///   - maxSize: Maximum allowed file size in bytes.
    private static func rotateIfNeeded(fileURL: URL, maxSize: UInt64) {
        guard let attrs = try? FileManager.default.attributesOfItem(atPath: fileURL.path),
              let size = attrs[.size] as? UInt64,
              size > maxSize
        else {
            return
        }
        try? FileManager.default.removeItem(at: fileURL)
    }
}
