import Foundation
import Testing

@Suite("StyleProvider status handling")
struct StyleProviderStatusTests {
    /// Verifies the style provider prefers the available offline URL.
    @Test("Uses offline URL when status is available")
    func usesOfflineURLWhenAvailable() throws {
        let stub = StubOfflineStyleStatusProvider(
            status: .available(URL(fileURLWithPath: "/tmp/offline-style.json"))
        )
        let provider = StyleProvider(
            style: .standard,
            contourEnabled: false,
            offlineStatusProvider: stub,
            contourProvider: nil,
            onlineStyleURLProvider: { URL(string: "https://example.com/style.json")! }
        )
        #expect(try provider.currentStyleURL().path == "/tmp/offline-style.json")
    }

    /// Verifies invalid cached styles are regenerated before use.
    @Test("Invalid offline style triggers regeneration and returns new URL")
    func invalidOfflineStyleTriggersRegeneration() throws {
        let stub = StubOfflineStyleStatusProvider(
            status: .invalid(URL(fileURLWithPath: "/tmp/old.json"), StubError())
        )
        let provider = StyleProvider(
            style: .standard,
            contourEnabled: true,
            offlineStatusProvider: stub,
            contourProvider: nil,
            onlineStyleURLProvider: { URL(string: "https://example.com/online.json")! }
        )
        #expect(try provider.currentStyleURL().path == "/tmp/regenerated.json")
        #expect(stub.regenerateCalled)
    }

    /// Verifies missing offline styles fall back to the online provider.
    @Test("Missing offline style uses online URL")
    func missingOfflineStyleUsesOnlineURL() throws {
        let stub = StubOfflineStyleStatusProvider(
            status: .missing(URL(fileURLWithPath: "/tmp/missing.json"))
        )
        let provider = StyleProvider(
            style: .standard,
            contourEnabled: false,
            offlineStatusProvider: stub,
            contourProvider: nil,
            onlineStyleURLProvider: { URL(string: "https://example.com/online.json")! }
        )

        #expect(try provider.currentStyleURL().absoluteString == "https://example.com/online.json")
    }

    /// Verifies errors from the online provider are surfaced.
    @Test("Online provider error is propagated")
    func onlineProviderErrorIsPropagated() {
        let stub = StubOfflineStyleStatusProvider(
            status: .missing(URL(fileURLWithPath: "/tmp/missing.json"))
        )
        let provider = StyleProvider(
            style: .standard,
            contourEnabled: false,
            offlineStatusProvider: stub,
            contourProvider: nil,
            onlineStyleURLProvider: { throw OnlineError() }
        )

        #expect(throws: OnlineError.self) {
            _ = try provider.currentStyleURL()
        }
    }
}

final class StubOfflineStyleStatusProvider: OfflineStyleStatusProviding {
    private let status: OfflineStyleStatus
    private(set) var regenerateCalled = false
    private let regeneratedURL: URL

    /// Creates a stub provider with the given status and regeneration URL.
    init(status: OfflineStyleStatus, regeneratedURL: URL = URL(fileURLWithPath: "/tmp/regenerated.json")) {
        self.status = status
        self.regeneratedURL = regeneratedURL
    }

    /// Returns the stubbed offline style status.
    func offlineStyleStatus() -> OfflineStyleStatus {
        status
    }

    /// Marks regeneration as called and returns the stubbed URL.
    func regenerateOfflineStyle() throws -> URL {
        regenerateCalled = true
        return regeneratedURL
    }
}

struct StubError: Error {}

/// Error used to test online provider failures.
struct OnlineError: Error {}
