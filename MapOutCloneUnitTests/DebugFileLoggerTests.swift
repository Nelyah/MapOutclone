import Foundation
import Testing

@Suite("DebugFileLogger Tests")
struct DebugFileLoggerTests {
    /// Creates a unique temporary file URL for testing.
    private func makeTempFileURL() -> URL {
        FileManager.default.temporaryDirectory
            .appendingPathComponent("test-debug-\(UUID().uuidString).log")
    }

    @Test("writes timestamped message to file")
    func writesTimestampedMessage() throws {
        let tempURL = makeTempFileURL()
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let logger = DebugFileLogger(fileURL: tempURL)
        logger.log("Test message")
        logger.flush()

        let contents = try String(contentsOf: tempURL, encoding: .utf8)
        #expect(contents.contains("Test message"))
        #expect(contents.contains("[")) // Has timestamp brackets
    }

    @Test("appends multiple messages")
    func appendsMultipleMessages() throws {
        let tempURL = makeTempFileURL()
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let logger = DebugFileLogger(fileURL: tempURL)
        logger.log("First")
        logger.log("Second")
        logger.flush()

        let contents = try String(contentsOf: tempURL, encoding: .utf8)
        #expect(contents.contains("First"))
        #expect(contents.contains("Second"))
    }

    @Test("creates file if it does not exist")
    func createsFileIfNotExists() throws {
        let tempURL = makeTempFileURL()
        defer { try? FileManager.default.removeItem(at: tempURL) }

        #expect(!FileManager.default.fileExists(atPath: tempURL.path))

        let logger = DebugFileLogger(fileURL: tempURL)
        logger.log("Creating file")
        logger.flush()

        #expect(FileManager.default.fileExists(atPath: tempURL.path))
    }

    @Test("logs contain ISO8601 timestamp format")
    func logsContainISO8601Timestamp() throws {
        let tempURL = makeTempFileURL()
        defer { try? FileManager.default.removeItem(at: tempURL) }

        let logger = DebugFileLogger(fileURL: tempURL)
        logger.log("Timestamp test")
        logger.flush()

        let contents = try String(contentsOf: tempURL, encoding: .utf8)
        // ISO8601 format includes 'T' between date and time
        #expect(contents.contains("T"))
        // Should have year-month-day format
        let datePattern = try Regex(#"\d{4}-\d{2}-\d{2}T"#)
        #expect(contents.contains(datePattern))
    }
}
