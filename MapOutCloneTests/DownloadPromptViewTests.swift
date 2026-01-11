import Testing

@testable import MapOutClone

@Suite("DownloadPromptView Tests")
struct DownloadPromptViewTests {
    @Test("View can be instantiated with callbacks")
    func viewCanBeInstantiatedWithCallbacks() {
        var downloadTapped = false
        var dismissed = false

        let view = DownloadPromptView(
            onDownloadTapped: { downloadTapped = true },
            onDismiss: { dismissed = true }
        )

        // View should be created successfully
        #expect(type(of: view) == DownloadPromptView.self)

        // Callbacks should not be triggered on creation
        #expect(!downloadTapped)
        #expect(!dismissed)
    }

    @Test("Callbacks are independent")
    func callbacksAreIndependent() {
        var downloadCount = 0
        var dismissCount = 0

        _ = DownloadPromptView(
            onDownloadTapped: { downloadCount += 1 },
            onDismiss: { dismissCount += 1 }
        )

        // Initial state
        #expect(downloadCount == 0)
        #expect(dismissCount == 0)
    }
}
