# ADR-006: OfflineManager State Mutation Patterns

## Status
Accepted

## Context
The `OfflineManager` handles offline map downloads using MapLibre's `MLNOfflinePack`. Downloads involve:
1. Starting a pack download (async callback registration)
2. Receiving progress notifications via NotificationCenter
3. Parallel trail downloads via Overpass API
4. Persisting state changes to disk

`OfflineRegion` is a **struct** (value type), and the manager maintains a `regions: [OfflineRegion]` array. Multiple async operations can complete in any order, creating race conditions.

### Bug Pattern Discovered
```swift
func downloadRegion(_ region: OfflineRegion) async throws {
    var mutableRegion = region
    mutableRegion.state = .downloading  // Captured at function start

    async let trailResult = fetchTrails(bounds: mutableRegion.bounds)

    // ... pack starts downloading ...
    // ... pack progress observer marks region COMPLETE in array ...

    if let trails = await trailResult {
        mutableRegion.hasTrailData = true
        updateRegion(mutableRegion)  // BUG: Overwrites .complete with .downloading!
    }
}
```

## Decision

### Rule 1: Never hold stale struct copies across await boundaries
When modifying a struct after an `await`, always re-read from the authoritative source (the array):

```swift
if let trails = await trailResult {
    // Re-read current state from array
    if let index = regions.firstIndex(where: { $0.id == region.id }) {
        regions[index].hasTrailData = true  // Modify in place
        saveRegionsToStorage()
    }
}
```

### Rule 2: Update array before persisting
Struct mutations only affect the local copy. The array must be updated BEFORE saving:

```swift
// WRONG ORDER (persists stale state):
region.state = .complete
saveRegionsToStorage()  // Saves old array!
updateRegion(region)

// CORRECT ORDER:
region.state = .complete
updateRegion(region)    // Updates array first
saveRegionsToStorage()  // Persists updated array
```

### Rule 3: Use synchronous derived state for UI binding
Prefer computed properties based on synchronous state over tracking async operations:

```swift
// WRONG (race condition):
var activeDownloadCount: Int {
    activePacks.count  // Populated asynchronously via callbacks
}

// CORRECT (synchronous):
var activeDownloadCount: Int {
    regions.filter { $0.state == .downloading }.count
}
```

### Rule 4: Call `pack.requestProgress()` after observing
MapLibre computes pack state lazily. Without this call, no progress notifications fire:

```swift
func observePackProgress(_ pack: MLNOfflinePack, for regionID: UUID) {
    let observer = NotificationCenter.default.addObserver(...)
    storePackObserver(observer, for: regionID)
    pack.requestProgress()  // REQUIRED: Triggers first notification
}
```

## Consequences

### Positive
- Downloads correctly transition to "complete" state
- UI shows accurate progress and counts
- State persists correctly across app restarts

### Negative
- Must be careful about struct mutation patterns in async code
- Code is slightly more verbose (re-reading from array)

## Related
- `MapOutClone/ViewModels/OfflineManager.swift`
- `MapOutClone/ViewModels/OfflineManager+DownloadTracking.swift`
- `MapOutClone/ViewModels/OfflineManager+Sync.swift`
