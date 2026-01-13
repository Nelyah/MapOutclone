import Foundation

extension Int64 {
    /// Formats the byte count as a human-readable file size string.
    ///
    /// Uses `ByteCountFormatter` with `.file` count style to produce
    /// localized size strings like "1.5 MB" or "256 KB".
    var formattedFileSize: String {
        ByteCountFormatter.string(fromByteCount: self, countStyle: .file)
    }
}
