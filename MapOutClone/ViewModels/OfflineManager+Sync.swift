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
        ///
        /// When resuming, registers each pack with the network blocker so its
        /// tile requests are allowed, and updates the region state to `.downloading`.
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

                if var storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: pack.context) {
                    // Register with network blocker so tile requests are allowed
                    registerActiveDownload(for: storedRegion)

                    // Defense-in-depth: clean up any existing observer to avoid double-firing,
                    // then set up a fresh observer and track the pack before resuming.
                    if let existingObserver = removePackObserver(for: storedRegion.id) {
                        NotificationCenter.default.removeObserver(existingObserver)
                    }
                    observePackProgress(pack, for: storedRegion.id)
                    trackActivePack(pack, for: storedRegion.id)

                    // Update region state to downloading
                    if storedRegion.state != .downloading {
                        storedRegion.state = .downloading
                        updateRegion(storedRegion)
                    }

                    pack.resume()
                    AppLogger.offline.notice("🔄 Resumed: \(storedRegion.name)")
                } else {
                    pack.resume()
                }
                resumedCount += 1
            }

            if resumedCount > 0 {
                saveRegionsToStorage()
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

            // Active packs: register for network access and observe progress
            if pack.state == .active {
                registerActiveDownload(for: storedRegion)
                observePackProgress(pack, for: storedRegion.id)
                if storedRegion.state != .downloading {
                    storedRegion.state = .downloading
                    updateRegion(storedRegion)
                }
                AppLogger.offline.notice("🗄️ Observing active pack: \(storedRegion.name)")
            }

            // Inactive (paused) packs: observe only, do NOT register as active download.
            // No tile requests are needed for paused packs. They will be resumed
            // (and registered) by resumeIncompleteDownloads() when download mode is enabled.
            if pack.state == .inactive {
                observePackProgress(pack, for: storedRegion.id)
                if storedRegion.state != .pending {
                    storedRegion.state = .pending
                    updateRegion(storedRegion)
                }
                AppLogger.offline.notice("🗄️ Observing inactive (paused) pack: \(storedRegion.name)")
            }
        }
    }
#endif
