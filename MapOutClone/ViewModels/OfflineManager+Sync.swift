#if !UNIT_TESTS
    import Foundation
    import MapLibre
    import os

    extension OfflineManager {
        /// Syncs stored regions with MLNOfflineStorage on launch.
        ///
        /// This method handles recovery from various states:
        /// - `.complete` packs: Mark region as complete
        /// - `.active` packs: Re-attach progress observers
        /// - `.inactive` packs: Resume download if download mode enabled
        /// - `.invalid` packs: Mark region as failed for retry
        func syncWithOfflineStorage() {
            guard let packs = MLNOfflineStorage.shared.packs else {
                AppLogger.offline.warning("🗄️ No offline packs found in MLNOfflineStorage")
                return
            }

            AppLogger.offline.notice("🗄️ Found \(packs.count) offline packs in MLNOfflineStorage")

            for (index, pack) in packs.enumerated() {
                logPackSummary(pack, index: index)
            }

            for pack in packs {
                syncPack(pack)
            }

            saveRegionsToStorage()
        }

        /// Resumes any incomplete downloads. Call this when download mode is enabled.
        func resumeIncompleteDownloads() {
            guard isDownloadModeEnabled else {
                AppLogger.offline.info("🔄 Cannot resume downloads - download mode not enabled")
                return
            }

            guard let packs = MLNOfflineStorage.shared.packs else { return }

            var resumedCount = 0
            for pack in packs {
                // Only resume inactive packs (not active or complete)
                guard pack.state == .inactive else { continue }

                pack.resume()
                resumedCount += 1

                if let storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: pack.context) {
                    AppLogger.offline.notice("🔄 Resumed: \(storedRegion.name)")
                }
            }

            if resumedCount > 0 {
                AppLogger.offline.notice("🔄 Resumed \(resumedCount) download(s)")
            }
        }

        /// Logs a summary of the provided offline pack.
        private func logPackSummary(_ pack: MLNOfflinePack, index: Int) {
            let progress = pack.progress
            let stateStr = packStateString(pack)
            AppLogger.offline.notice(
                "🗄️ Pack[\(index)]: state=\(stateStr)"
            )
            AppLogger.offline.notice(
                "🗄️ Pack[\(index)]: resources=\(progress.countOfResourcesCompleted)/\(progress.countOfResourcesExpected)"
            )
            AppLogger.offline.notice(
                "🗄️ Pack[\(index)]: bytes=\(progress.countOfBytesCompleted)"
            )

            if let pyramidRegion = pack.region as? MLNTilePyramidOfflineRegion {
                let zoomRange = "\(pyramidRegion.minimumZoomLevel)-\(pyramidRegion.maximumZoomLevel)"
                AppLogger.offline.notice(
                    "🗄️ Pack[\(index)] bounds: styleURL=\(pyramidRegion.styleURL.lastPathComponent), zoom=\(zoomRange)"
                )
            }
        }

        /// Returns a readable state string for a pack.
        private func packStateString(_ pack: MLNOfflinePack) -> String {
            switch pack.state {
            case .unknown: return "unknown"
            case .inactive: return "inactive"
            case .active: return "active"
            case .complete: return "complete"
            case .invalid: return "invalid"
            @unknown default: return "unknown(\(pack.state.rawValue))"
            }
        }

        /// Syncs a single pack into the manager's tracking state.
        private func syncPack(_ pack: MLNOfflinePack) {
            let context = pack.context
            guard var storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: context) else {
                return
            }

            trackActivePack(pack, for: storedRegion.id)

            // If pack is complete, ensure region is marked complete
            if pack.state == .complete {
                if storedRegion.state != .complete {
                    storedRegion.state = .complete
                    storedRegion.downloadProgress = 1.0
                    storedRegion.sizeBytes = Int64(pack.progress.countOfBytesCompleted)
                    updateRegion(storedRegion)
                    AppLogger.offline.notice("🗄️ Synced complete pack: \(storedRegion.name)")
                }
                clearActivePack(for: storedRegion.id)
                return
            }

            // If pack is invalid, mark region as failed
            if pack.state == .invalid {
                storedRegion.state = .failed
                updateRegion(storedRegion)
                clearActivePack(for: storedRegion.id)
                AppLogger.offline.error("🗄️ Pack invalid: \(storedRegion.name)")
                return
            }

            // For active or inactive packs, observe progress
            // (inactive packs will resume when download mode is enabled)
            if pack.state == .active || pack.state == .inactive {
                // Register with network blocker for per-region filtering
                OfflineNetworkBlocker.shared.addActiveDownload(
                    regionID: storedRegion.id,
                    bounds: storedRegion.bounds,
                    minZoom: storedRegion.minZoom,
                    maxZoom: storedRegion.maxZoom
                )
                observePackProgress(pack, for: storedRegion.id)
                if storedRegion.state != .downloading {
                    storedRegion.state = .downloading
                    updateRegion(storedRegion)
                }
                AppLogger.offline.notice("🗄️ Observing pack: \(storedRegion.name) (state: \(pack.state.rawValue))")
            }
        }
    }
#endif
