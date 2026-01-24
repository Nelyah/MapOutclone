# ADR-001: Offline-First Architecture

## Status
Accepted

## Context
This is a hiking/outdoor map app. Users need maps in areas without cellular coverage.

## Decision
The app operates in offline-first mode:
1. `OfflineNetworkBlocker` blocks all tile requests by default
2. Users explicitly download regions they want
3. Only downloaded tiles are available for rendering
4. Contour tiles follow the same rule (no on-demand loading)

## Consequences

### Positive
- Predictable behavior: if it's not downloaded, it won't appear
- No surprise data usage in the field
- Clear user mental model

### Negative
- Users must plan ahead and download regions
- No "peek" at areas outside downloaded regions
- Contours require full region download even for quick look

## Related
- `MapOutClone/Utilities/OfflineNetworkBlocker.swift`
- `MapOutClone/ViewModels/OfflineManager.swift`
- CLAUDE.md section on "Contour Offline-Only"
