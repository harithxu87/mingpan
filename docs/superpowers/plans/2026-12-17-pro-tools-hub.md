# Pro Tools Hub Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Add the seven approved professional analysis/cleanup tools behind one “Pro Tools” hub without making the menu longer.

**Architecture:** Keep destructive operations out of Core. Core exposes pure parsers and read-only collectors (process list, startup plist reader, iOS backup metadata reader, app-related path computation, folder size browser). SwiftUI store/views own selection and Trash actions with explicit confirmation. The hub is one sheet with a sidebar for the seven tools.

**Tech Stack:** Swift 6 / SwiftPM / SwiftUI / Swift Testing, macOS 14+; system tools (`lsof`, `tmutil`, `diskutil`) through `CommandRunner`; no network.

## Global Constraints

- Only Trash, never permanent delete; high-risk tools are read-only or require explicit confirmation.
- No background scanning and no network; all data stays local.
- All new UI strings use `L10n`; every key exists in en and zh-Hans.
- Core tests use Swift Testing; parsers take injected fixtures/URLs for testability.
- Existing 75 tests and localization checks must stay green.
- The Pro Tools menu gains only one item: “Pro Tools Hub / 专业工具箱”.

---

### Task 1: Core parsers and models

**Files:**
- Create: `Sources/MingPanCore/ProToolsServices.swift`
- Create: `Tests/MingPanCoreTests/ProToolsServicesTests.swift`

**Interfaces:**
- `ProToolApp`, `ProToolRelatedPath`, `ProToolFolder`, `ProToolSnapshot`, `ProToolDeletedOpenFile`, `ProToolStartupItem`, `ProToolIOSBackup`
- `ProToolsInventory.relatedPaths(bundleID:name:home:fileManager:)`
- `ProToolsInventory.parseLsofDeleted(_:)`
- `ProToolsInventory.parseLaunchPlist(_:scope:path:)`
- `ProToolsInventory.parseIOSBackupInfo(_:directoryName:size:)`
- `ProToolsInventory.folderChildren(of:fileManager:)`

- [ ] Write failing tests for: related-path ordering (bundle exact before fuzzy); lsof parser with spaces in names and multiple PIDs; launch plist parser ProgramArguments; iOS Info.plist device/date mapping; folder children sort and symlink exclusion.
- [ ] Run `swift test` and confirm tests fail to compile due to missing types.
- [ ] Implement minimal models/parsers, run `swift test`, confirm all pass.
- [ ] Commit.

### Task 2: Core collectors

**Files:**
- Modify: `Sources/MingPanCore/ProToolsServices.swift`
- Modify: `Tests/MingPanCoreTests/ProToolsServicesTests.swift`

**Interfaces:**
- `ProToolsInventory.installedApps(home:) -> [ProToolApp]`
- `ProToolsInventory.folderChildren(of:)` usable by UI
- `ProToolsInventory.snapshots() async -> [ProToolSnapshot]`
- `ProToolsInventory.deletedOpenFiles() -> [ProToolDeletedOpenFile]`
- `ProToolsInventory.startupItems(home:) -> [ProToolStartupItem]`
- `ProToolsInventory.iosBackups(home:) -> [ProToolIOSBackup]`

- [ ] Test the command/arguments and pure collectors using temporary homes; do not run expensive scans in unit tests.
- [ ] Implement collectors with `SizeCalculator`, `InstalledAppsIndex`, `RecoveryEngine`, `CommandRunner`.
- [ ] Run tests.

### Task 3: Pro Tools hub UI

**Files:**
- Create: `Sources/MingPan/ProToolsHubView.swift`
- Create: `Sources/MingPan/ProToolsHubStore.swift`
- Modify: `Sources/MingPan/AppModel.swift` (new `ActiveSheet.proToolsHub`)
- Modify: `Sources/MingPan/ContentView.swift` (sheet routing)
- Modify: `Sources/MingPan/DashboardViews.swift` (one menu item)
- Modify: localizations.

**UI:**
- Sidebar: App Uninstall, Folder Map, Developer Cleanup, Snapshots, Process Disk, Startup Items, iOS Backups.
- App Uninstall: app list with bundle size, related paths with sizes; move app + related to Trash after confirmation; exclude MingDisk and system apps.
- Folder Map: top-level roots/breadcrumb, children sorted with size bars, click into folders; read-only.
- Developer Cleanup: developer rules from `model.results`, totals, link to cleanup page; no duplicate scanning.
- Snapshots: `tmutil listlocalsnapshots` list and purgeable/free summary; read-only.
- Process Disk: deleted-open-file list from lsof; read-only, reveal.
- Startup: user/local LaunchAgents and LaunchDaemons; read-only, reveal.
- iOS Backups: backup list with device/date/size; reveal in Finder.

- [ ] Add failing UI/store tests where pure (app filtering, selection totals).
- [ ] Implement store and views.
- [ ] Add en/zh-Hans keys; run checker.
- [ ] Build app, manually open hub, capture screenshots.
- [ ] Commit.

### Task 4: Integration and docs

- [ ] Add the hub menu item and help copy; run full test suite.
- [ ] Update README.md, README.zh-CN.md, docs/design.md.
- [ ] Build, install `/Applications/明盘.app`, push main.
- [ ] Verify no background data writes and no permanent delete command.
