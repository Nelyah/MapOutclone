#if !UNIT_TESTS
    import Foundation
    import MapLibre
    import os

    extension OfflineManager {
        /// Starts observing progress updates for a primary pack.
        func observePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
            if let existingObserver = removePackObserver(for: regionID) {
                NotificationCenter.default.removeObserver(existingObserver)
            }

            let observer = NotificationCenter.default.addObserver(
                forName: NSNotification.Name.MLNOfflinePackProgressChanged,
                object: pack,
                queue: .main
            ) { [weak self] notification in
                guard let pack = notification.object as? MLNOfflinePack else { return }
                self?.handlePackProgress(pack, for: regionID)
            }
            storePackObserver(observer, for: regionID)

            // IMPORTANT: Request initial progress update to trigger first notification.
            // MapLibre computes pack state/progress lazily - this kicks off the update cycle.
            pack.requestProgress()
        }

        /// Handles progress updates for main packs.
        func handlePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
            guard var region = regions.first(where: { $0.id == regionID }) else { return }

            let progress = pack.progress
            let completed = Double(progress.countOfResourcesCompleted)
            let expected = Double(progress.countOfResourcesExpected)

            // DIAGNOSTIC: Log pack state and progress details
            AppLogger.offline.info(
                """
                📦 Pack progress for \(region.name):
                   State: \(pack.state.rawValue)
                   Resources: \(progress.countOfResourcesCompleted)/\(progress.countOfResourcesExpected)
                   Bytes: \(progress.countOfBytesCompleted)
                   Tiles: \(progress.countOfTilesCompleted)
                """
            )

            if expected > 0 {
                region.downloadProgress = min(completed / expected, 0.99)
            } else if region.state == .downloading {
                // Pack hasn't determined resource count yet; show a small non-zero
                // value so the UI indicates "preparing" rather than stuck at 0%.
                region.downloadProgress = max(region.downloadProgress, 0.01)
            }

            region.sizeBytes = Int64(progress.countOfBytesCompleted)

            if pack.state == .complete {
                AppLogger.offline.info("📦 Pack COMPLETE for \(region.name)")
                clearActivePack(for: regionID)
                if let observer = removePackObserver(for: regionID) {
                    NotificationCenter.default.removeObserver(observer)
                }

                // Completed downloads are no longer allowlisted; only active
                // downloads are permitted through the network blocker.
                unregisterActiveDownload(regionID: regionID)

                region.state = .complete
                region.downloadProgress = 1.0
            }

            // Handle failure state
            if pack.state == .invalid {
                AppLogger.offline.error("📦 Pack INVALID/FAILED for \(region.name)")
                clearActivePack(for: regionID)
                if let observer = removePackObserver(for: regionID) {
                    NotificationCenter.default.removeObserver(observer)
                }

                // Remove from active downloads on failure
                unregisterActiveDownload(regionID: regionID)
                region.state = .failed
            }

            // IMPORTANT: Update array FIRST, then persist
            // (region is a struct, so we must update the array before saving)
            updateRegion(region)

            if pack.state == .complete || pack.state == .invalid {
                saveRegionsToStorage()
                disableDownloadModeIfComplete()
            }
        }
    }
#endif
