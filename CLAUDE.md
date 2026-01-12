# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## VERY IMPORTANT NOTES - ALWAYS RESPECT

- ALL functions MUST have docstrings describing them
- Keep changes minimal and focused. Prefer existing conventions and keep instructions actionable.
- Never remove TODO comments unless the TODO has been fully addressed.
- If you think that what you are being asked is a bad idea, stop and say so. Explain why.
- If you think the user is missing something, let them know.
- NEVER EVER EVER commit with `--no-verify`. If there are issues, you need to fix them before commiting
- NEVER disable swiftlint warnings without asking first

- When you encounter flaky tests (=sometimes working, sometimes not), do the following:
    - Look at the flaky test, and fix it. It may require being run multiple times
- Always use Context7 when you need code generation, setup/configuration steps, or library/API documentation.
- Prefer unit tests over UI tests
    - When designing a solution, make sure it is unit testable
- Initialise Serena and figure out what it can do
- When fixing bugs, start with a test that reproduces the bug (and fails) BEFORE you fix the bug.
  Then you can fix the bug and verify it's fixed with the test that should now pass. (Test Driven Development)

## Build Commands

```bash
# Build the app
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutClone -destination 'platform=iOS Simulator,name=iPhone 17' build

# Run tests
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test

# Run a single test file (build-for-testing then test-without-building with filter)
xcodebuild -project MapOutClone.xcodeproj -scheme MapOutCloneTests -destination 'platform=iOS Simulator,name=iPhone 17' test -only-testing:MapOutCloneTests/MapViewTests
```

## Pre-commit Hooks (lefthook)

Commits trigger automatic checks via lefthook:
- **swiftformat** - Code formatting (Swift 5.9)
- **swiftlint --strict** - Strict linting
- **yamllint** - YAML validation
- **taplo check** - TOML validation

Run manually: `lefthook run pre-commit --all-files`

## Architecture

**Current State:** Minimal MVP with MapLibre map display.

**Target Architecture (Clean Architecture + MVVM):**
- **Presentation Layer:** SwiftUI views + ViewModels (`@MainActor ObservableObject`)
- **Domain Layer:** Business logic, repository protocols, domain models
- **Data Layer:** Repository implementations, SwiftData entities (use `Entity` suffix)

**Key Patterns:**
- Dependency injection via DIContainer singleton
- Repository pattern for data access
- SwiftData for persistence (Tour/Route entities)
- File-based JSON for Fog of War cell storage

**Map Integration:**
- MapLibre Native (v6.22.1) via SPM
- UIViewRepresentable wrapper for SwiftUI (`MapView.swift`)
- Demo tiles: `https://demotiles.maplibre.org/style.json`

## Testing

Uses Apple's modern `Testing` framework (not XCTest):

```swift
import Testing
@testable import MapOutClone

@Suite("Feature Tests")
struct FeatureTests {
    @Test("Description")
    func testSomething() {
        #expect(condition)
    }
}
```

**Test Categories:**
- Unit tests: Pure logic (ViewModels, Services)
- Integration tests: SwiftData with in-memory container
- SwiftUI tests: User flows and view behavior

## Project Vision

A hiking/mapping app cloning MapOut with additions:
- Full 3D terrain rendering (not just tilt effects)
- Multiple map layers (satellite, terrain, etc.)
- Fog of War exploration tracking with statistics
- GPS coordinate import
- Terrain type classification (mountains, cities, woods)
