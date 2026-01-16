import Foundation
import MapLibre

extension OfflineManager {
    /// Syncs stored regions with MLNOfflineStorage on launch.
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

    /// Logs a summary of the provided offline pack.
    private func logPackSummary(_ pack: MLNOfflinePack, index: Int) {
        let progress = pack.progress
        let stateStr = packStateString(pack)
        let isContour = isContourPack(pack)

        AppLogger.offline.notice(
            "🗄️ Pack[\(index)]: state=\(stateStr), resources=\(progress.countOfResourcesCompleted)/" +
                "\(progress.countOfResourcesExpected), bytes=\(progress.countOfBytesCompleted), " +
                "isContour=\(isContour)"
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

    /// Determines whether the pack appears to represent contour tiles.
    private func isContourPack(_ pack: MLNOfflinePack) -> Bool {
        if pack.region.description.contains("contour") {
            return true
        }
        let styleURL = (pack.region as? MLNTilePyramidOfflineRegion)?.styleURL.absoluteString ?? ""
        return styleURL.contains("contour")
    }

    /// Syncs a single pack into the manager's tracking state.
    private func syncPack(_ pack: MLNOfflinePack) {
        let context = pack.context
        guard var storedRegion = try? JSONDecoder().decode(OfflineRegion.self, from: context) else {
            return
        }

        activePacks[storedRegion.id] = pack

        if pack.state == .complete && storedRegion.state != .complete {
            storedRegion.state = .complete
            storedRegion.downloadProgress = 1.0
            storedRegion.sizeBytes = Int64(pack.progress.countOfBytesCompleted)
            updateRegion(storedRegion)
            activePacks.removeValue(forKey: storedRegion.id)
        } else if pack.state == .active || storedRegion.state == .downloading {
            observePackProgress(pack, for: storedRegion.id)
        }
    }
}
