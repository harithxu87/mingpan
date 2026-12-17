# MingDisk (明盘)

<img src="Resources/AppIcon-1024.png" width="96" alt="MingDisk icon">

**A free, local macOS disk toolkit for cleanup, recovery, Docker analysis, and disk inspection.**

English | [简体中文](README.zh-CN.md)

## Download

Prebuilt packages are published on [GitHub Releases](https://github.com/harithxu87/mingpan/releases):

- **Apple Silicon (M1/M2/M3/M4 and later)**: [MingDisk 0.1.1 arm64](https://github.com/harithxu87/mingpan/releases/download/v0.1.1/MingDisk-0.1.1-arm64.zip)
- **Intel (non-Apple-Silicon Macs)**: [MingDisk 0.1.1 x86_64](https://github.com/harithxu87/mingpan/releases/download/v0.1.1/MingDisk-0.1.1-x86_64.zip)
- Checksums: [SHA256SUMS.txt](https://github.com/harithxu87/mingpan/releases/download/v0.1.1/SHA256SUMS.txt)

The packages are ad-hoc signed. On first launch, right-click the app and choose Open; if macOS still blocks it, run `xattr -dr com.apple.quarantine /Applications/明盘.app`. Requires macOS 12 or later.

**macOS 12 says “cannot be installed”?** First confirm the file is `MingDisk-0.1.1-x86_64.zip`: 0.1.0 requires macOS 14 and cannot run on macOS 12. If 0.1.1 is still blocked, this command downloads the latest release from Terminal, verifies its SHA-256, and installs it to Applications:

```bash
curl -fsSL https://github.com/harithxu87/mingpan/releases/download/v0.1.1/install_release.sh | bash
```

Terminal downloads do not carry Safari's quarantine attribute. For a read-only check, run the diagnostic and send its output with the system alert:

```bash
curl -fsSL https://github.com/harithxu87/mingpan/releases/download/v0.1.1/diagnose_macos_install.sh | bash
```

To build release packages locally, run `./scripts/build_release.sh`; it produces both architectures under `dist/release/`. A tag push like `v0.1.1` runs the release workflow.

MingDisk is a local macOS disk toolkit that refuses to treat "large" as "safe to delete". Its routine cleanup catalog explains every path; separate Recovery and Disks modes add file recovery and read-only disk information. Pro tooling adds a largest-files scan, System Data leftovers, Docker image/container analysis, dynamic wallpapers, a Disk Utility shortcut, and a Pro Tools Hub with app uninstall, folder map, developer cleanup, APFS snapshots, process disk usage, startup items, and iOS backups. The Chinese name is 明盘.

- macOS 12+
- Native SwiftUI app with no third-party runtime dependencies
- English and Simplified Chinese interfaces, plus an English/Chinese path catalog
- Current version: 0.1.1

## Features

- Three clearly separated modes: **Cleanup**, **Recovery**, and **Disks**, plus **Novice** and **Pro** experience levels.
- A reviewed path catalog covering caches, logs, developer tools, backups, and system paths.
- Each path explains its purpose, why it can be deleted, its impact, and practical advice. Read-only paths explain why they should not be deleted.
- Every app or cache row and app-specific path card has a clickable **i** button. It opens an app profile with the developer, what the software does, why this folder belongs to it, installed versions read from the app bundle, bundle identifiers, and official website.
- **Move to Trash** by default; permanent deletion requires an extra confirmation checkbox.
- **Explicit responsibility acknowledgement** before every cleanup: you must confirm that you reviewed the items, accept the Disclaimer, and take responsibility for the cleanup. The primary button stays disabled until it is checked.
- **Pro full-disk largest-files scan**: read-only, clearly warned, and requires a separate acknowledgement before a new scan starts. The last completed scan is cached locally; reopening the sheet shows that result, revalidates every cached path (removing missing files and refreshing sizes), and keeps a Rescan button. Moving any result to the Trash requires a second warning and checkbox; results are never permanently deleted.
- **Pro dynamic wallpaper & screen saver analysis**: previews downloaded Apple aerial assets, shows the current wallpaper and shuffle state, recommends keeping the current asset, lets you choose what to keep, and can remove unkept videos or disable the idleassetsd auto-download service with administrator privileges.
- **Pro System Data & app-leftover cleanup**: shows known System Data contributors, splits uninstalled-app leftovers into **safe to clean** and **needs confirmation**, and moves the selected leftovers to the Trash after confirmation. The known System Data sources link to the main cleanup, Docker analysis, or the dynamic wallpaper tool.
- **Pro Docker analysis**: inspect the Docker.raw disk image size, Docker space usage, local images (tags, IDs, sizes, age, and referencing containers), and containers (state, image, size). Image and container removal runs through Docker only after an item-specific warning and checkbox; images still used by containers must be freed first. Docker.raw itself is never deleted.
- **Recovery mode**: manage the Trash with put-back to the original location (using Finder put-back metadata), copy restore, permanent delete of selected items, and explicit empty Trash; open Time Machine and inspect local snapshots in Pro mode.
- **Disks mode**: volume and physical-disk details, capacity, SMART/media-error counters, read-only `diskutil verifyVolume` checks in Pro mode, and a shortcut to Disk Utility for partitioning, repair, and First Aid.
- Safe items can be selected with one click; items marked **Needs review** must be selected individually.
- Search, category filters, and clickable **Safe / Needs review / Reference** summary cards for risk filtering; click the same card again to clear the risk filter. Disk usage summary, permission guidance, and post-cleanup feedback remain available.
- A read-only command-line companion, `mingpan-cli`, which never deletes files.
- In-app globe language switch with Follow System, Simplified Chinese, and English.
- Fully offline: no network requests, analytics SDK, account system, or subscription.

## Modes and experience levels

Choose a mode in the sidebar:

- **Cleanup** — a guided, step-by-step flow by default: review, confirm safe items, review needs-confirmation items, review reference items, then open the final cleanup confirmation. The advanced rule list is still available from the sidebar; it keeps bulk selection, search, category filters, and the reviewed cache/log catalog.
- **Recovery** — manage the Trash with put-back, copy restore, permanent delete of selected items, or explicit empty Trash; also open Time Machine and inspect local snapshots. The Trash is no longer a read-only cleanup-catalog reference; it has its own management actions.
- **Disks** — read-only volume and physical-disk information, SMART health, media-error counters, and a read-only file-system check. Partitioning, repair, and First Aid are performed in Disk Utility.

**Novice** is the conservative default. It hides the full-disk scan, Docker analysis, the Pro tools menu, volume checks, snapshot details, and deep-recovery notes. Cleanup still uses the guided flow by default. **Pro** shows those advanced tools — including Docker analysis, System Data/app-leftover analysis, dynamic wallpaper analysis, and the Pro tools menu — while keeping the same warnings and separate confirmations. Pro users also default to guided cleanup and can switch to the advanced list. You can switch at any time in the sidebar; the choice is remembered.

## How to use

1. Open **MingDisk** (shown as **明盘** in Chinese) and wait for the scan to finish. Cleanup opens in **Guided** mode by default. The overview shows safe, needs-review, and reference-only totals and starts the five-step flow.
2. **Step 2 — safe to clean**: these items are selected by default; uncheck any you want to skip. **Steps 3 and 4** show needs-confirmation and reference-only items. Only items you explicitly check in the needs-confirmation step can be cleaned; reference-only cards have no checkbox and explain why.
3. **Step 5 — final confirmation** lists the selected items. Choose **Clean selected**, then pick a cleanup method in the separate confirmation sheet:
   - **Move to Trash**: recoverable. Space is freed only after the Trash is emptied.
   - **Delete permanently**: frees space immediately, cannot be undone, and needs an additional confirmation.
   Before the action button is enabled, you must also confirm that you reviewed the items, accept the Disclaimer, and take responsibility for the cleanup. The link in the confirmation sheet opens the full text.
4. The flow reports the result and the app rescans automatically. Classic list controls (search, categories, summary-card filters, bulk selection) remain available through **Cleanup method → Advanced list** in the sidebar. Guided and advanced mode share the same selection, scan results, and final confirmation; neither cleans automatically.

To use **Recovery**, switch to it in the sidebar. The Trash section now supports selection, **Put Back** to the original location recorded by Finder in `.DS_Store`, **Restore to…** (checks the files, copies to a folder you choose, and leaves the original in the Trash), **Delete permanently** for selected items, and **Empty Trash**. Permanent delete and emptying the Trash are irreversible and require a separate confirmation checkbox. Finder's own Put Back remains available. **Time Machine & snapshots** opens Time Machine; Pro also lists local snapshots. Files already removed from the Trash are a different case: stop writing to the disk and use Time Machine or a dedicated recovery tool from a separate disk. PhotoRec is not bundled.

To use **Disks**, switch to it in the sidebar. The view is read-only. **Check** (Pro) runs `diskutil verifyVolume` and shows its output. **Open Disk Utility** is used for partitioning, repair, and First Aid. macOS does not provide a general SSD bad-block surface scan through these views; SMART status and media-error counters are shown instead.

### Advanced: full-disk largest files

In **Pro** mode, **Largest files** opens a read-only scan of the startup disk's writable data volume. The first screen explains that the scan is outside the reviewed catalog and requires an acknowledgement before starting. Results are sorted by size and are not assessed for deletion safety. Moving selected files requires a second warning and checkbox, only uses the system Trash, and never permanently deletes. Unreadable folders are skipped; Full Disk Access may be required.

The last completed scan is stored at `~/Library/Application Support/MingDisk/largest-files-last-scan.json`. Reopening the sheet displays it immediately instead of requiring another acknowledgement. Every cached path is revalidated before it is shown as current: files that no longer exist are removed from the list, surviving files get refreshed sizes/modification dates, and the UI reports missing and size-changed counts. Cancelled scans do not overwrite the last completed cache. **Rescan** always remains available.

### Advanced: System Data and app leftovers

The **Pro tools** menu opens **System Data & app leftovers**. The system’s “System Data” category is not one folder, so this view decomposes known large contributors: user Library caches, Application Support, Containers, Group Containers, Logs, Developer data, `/Library/Application Support/com.apple.idleassetsd` (dynamic wallpaper/screen-saver assets), system caches/logs, and Docker.raw. It also compares bundle-ID-shaped entries in user Library locations with installed apps to surface possible leftovers.

Leftover candidates are split into **safe to clean** (caches, saved state, HTTP/WebKit data, selected by default) and **needs confirmation** (containers, shared containers, app support, preferences, app scripts; unselected by default). The selected leftovers are moved to the **Trash** after a summary and understanding checkbox; this flow never offers permanent delete. Removing a container may remove offline videos, documents, or account data, so the confirmation form states that risk. The large System Data sources stay read-only and link to the main cleanup page for caches/logs, Docker analysis for Docker.raw, and the dynamic wallpaper tool for `idleassetsd`.

Candidate detection is heuristic. A candidate only means no installed app bundle ID matched; helpers, plug-ins, CLI tools, and shared components can be false positives. The flow re-checks the user Library roots, symlinks, and current installed bundle IDs before moving anything, and does not claim to reproduce macOS Storage categories exactly.

The analysis screen shows an estimated percentage based on elapsed time; it is not a per-file progress counter. Opening Full Disk Access from the app and returning triggers an automatic recheck of both the main scan and the System Data report; the old permission banner is hidden while that recheck runs. If macOS App Data/Full Disk Access protection blocks a selected leftover, the successful moves still complete and the failed candidates stay selected. The page then offers **Full Disk Access** or an explicit **Move to Trash as administrator** fallback. The fallback only accepts the permission-failed paths that passed the same roots/symlinks checks and moves them to the user's Trash with new unique names; it never permanently deletes them.

### Advanced: Dynamic wallpapers and screen savers

The **Pro tools** menu opens **Dynamic wallpapers & screen savers**. It reads `entries.json`, the localized `TVIdleScreenStrings.bundle`, local preview JPGs, downloaded UUID `.mov` files, the current wallpaper URL, and shuffle state. Each downloaded asset shows its preview, localized name, category, size, and current/removable state.

The current wallpaper is always kept and excluded from removal. The default selection keeps all downloaded assets; **Use recommendation** keeps only the current wallpaper, and you can toggle individual assets. Removing unkept videos permanently deletes only UUID-named `.mov` files from the system dynamic wallpaper directory, does not use the Trash, and requires an administrator password. These videos are Apple-served assets; macOS may download them again unless auto-download is disabled, and macOS updates may re-enable the service.

**Disable auto-download** installs a local LaunchDaemon guard (`io.github.harithxu87.mingpan.aerialguard`) and stops the system `com.apple.idleassetsd` service. The guard re-applies disable/bootout at boot and periodically, because macOS was observed to clear a one-shot `launchctl disable` across reboots and re-download deleted assets. It requires administrator privileges and may affect downloading new aerial assets in System Settings; existing videos continue to work. **Restore auto-download** removes the guard and restarts the service. The interface never removes the current wallpaper, and only accepts existing UUID-named video files under the known dynamic wallpaper directory.

### Advanced: Docker image analysis

In **Pro** mode, the **Pro tools** menu (and the Docker card in the reviewed catalog) opens **Docker image analysis**. It shows the Docker.raw disk image's logical and allocated size, `docker system df` usage, local images with tags, IDs, sizes, age, and containers referencing them, plus containers with state, image, and size. It reads through the installed Docker CLI. If Docker Desktop is not running, the sheet explains that and offers to open Docker Desktop before retrying.

Image and container removal uses `docker image rm` or `docker container stop` followed by `docker container rm`, never a forced removal. Each target requires its own warning and acknowledgement, and images still referenced by containers are disabled. Volumes and build cache are shown as usage only. The app never deletes Docker.raw directly, and Docker may not shrink Docker.raw immediately after internal cleanup.

### Where does the space go?

**Move to Trash** is the default for safety: the files simply move to another location, so disk usage does not drop until the Trash is emptied. Review the contents in Finder, then empty the Trash to free the space. Choose **Delete permanently** in the confirmation sheet if you want space freed immediately.

### Optional: Full Disk Access

Some folders are protected by macOS: Mail, Messages, iOS backups, and caches belonging to some Apple apps. Without access you can still clean ordinary caches, but protected folders are reported as unreadable.

To grant access:

1. Click **Grant access** in the app, or open **System Settings → Privacy & Security → Full Disk Access**.
2. Click `+`, choose **MingDisk** from Applications, and turn its switch on. You can also drag the app into the list.
3. Return to MingDisk and click **Rescan**.

On the first scan macOS may also ask for access to your Downloads folder and the Apple Music/media library. These permissions are used only to report folder sizes and metadata; the app never modifies or deletes files there. The media-library prompt is caused by macOS while inspecting system folders and is not required for cleanup.

The app is ad-hoc signed. Rebuilding, moving, or replacing it can make macOS ask for access again. Cache cleanup still works without Full Disk Access.

## Safety model

- **Routine cleanup uses reviewed catalog paths.** Neither the app nor the CLI accepts arbitrary paths for routine cleanup. The Pro full-disk largest-files flow and the System Data leftover flow are separate advanced paths; both require extra confirmation and can only move selected files to the Trash. The System Data flow revalidates that every target is a direct child of a known user Library root and rejects symlinks and currently installed apps.
- **Trash by default.** Permanent deletion needs an additional confirmation.
- **User responsibility is enforced in the UI.** Every cleanup, including Move to Trash, requires the explicit responsibility acknowledgement described above.
- **Needs-review items are never included in bulk selection.**
- **Second validation before deletion.** `PathGuard` checks that the rule is cleanable, the target is still inside the allowed path, and an expanded child is a direct child of its rule root.
- **Symbolic links are not followed.** Scans skip links, and deleting a folder never follows links to files outside it.
- **No cleanup option for read-only catalog paths.** Mail, Messages, local backups, Docker.raw, simulator devices, Steam game data, and `~/Downloads` are explained and recommended against deletion. The separate Pro Docker analysis can remove Docker-managed images and containers through Docker's CLI after explicit confirmation; it never deletes Docker.raw directly.
- **Routine cleanup leaves system paths untouched.** `/Library/Caches`, `/System/Library/Caches`, and `/private/var/vm` are reference-only there. The Pro full-disk scan excludes `/private/var/vm` and the separate system volume, but it can still list files under `/Library` and other system data; every move still needs the second confirmation.
- **Dynamic wallpaper removal is a separate, explicit exception.** The Pro dynamic wallpaper tool can permanently remove selected aerial `.mov` files after an additional understanding checkbox and administrator prompt. It never removes the current wallpaper, never removes previews or system databases, and cannot guarantee macOS will not download the assets again.
- **Docker removal is Docker-managed.** Docker.raw remains reference-only. Only images and containers you explicitly confirm are passed to Docker for removal; this is not a Trash operation and MingDisk cannot undo it.
- **Trash management is explicit.** Put Back moves a selected item to the location recorded in `.DS_Store`; same-name items are never overwritten. Restore to… copies to a folder you choose and leaves the original in the Trash. Permanent delete and Empty Trash bypass the Trash, are irreversible, and require a separate confirmation checkbox. Disk checks are read-only, and nothing is emptied automatically.
- **Fully offline.** No network requests, analytics SDK, account, or auto-update page. The app may open official websites or the PhotoRec guide in your browser when you click those links.

## Path catalog (excerpt)

The complete catalog is built into the app. You can print every entry with `mingpan-cli` (`--short` omits the explanations). Each entry contains **what it is / why it is safe / after cleaning / tip**. Read-only entries use **why not delete / if deleted / better option** instead.

| Path | Purpose | Handling |
| --- | --- | --- |
| `~/Library/Caches` | Temporary data apps keep for faster loading: web assets, thumbnails, indexes, download fragments | Safe to clean; split into concrete items, with dedicated caches excluded |
| `~/Library/Logs` | Runtime logs and crash reports from apps, installers, and components | Safe to clean; split into concrete items |
| `~/Library/Caches/pip` | Python package cache used by pip | Safe to clean; installed packages are untouched |
| `~/Library/Caches/Homebrew` | Download cache for Homebrew | Safe to clean; installed software is untouched |
| `~/Library/Caches/JetBrains` | Indexes, compilation caches, and plugin caches used by JetBrains IDEs | Safe to clean; indexes are rebuilt on demand |
| `~/Library/Caches/Google` | Web cache used by Chrome and other Google apps | Safe to clean; bookmarks, passwords, and sign-in state are elsewhere |
| `~/Library/Caches/ms-playwright` | Browser binaries downloaded by Playwright | Needs review; reinstall browsers before running tests |
| `~/Library/Caches/CocoaPods` | Pod source and spec cache | Safe to clean; re-downloaded on install |
| `~/Library/Caches/Yarn` | Package cache used by Yarn | Safe to clean; project `node_modules` is untouched |
| `~/.npm/_cacache` | npm package metadata and tarball cache | Safe to clean; installed `node_modules` is untouched |
| `~/.gradle/caches` | Gradle dependency and build cache | Needs review; offline builds may fail |
| `~/Library/Developer/Xcode/DerivedData` | Xcode build intermediates and indexes | Safe to clean; the first rebuild is slower |
| `~/Library/Developer/Xcode/iOS DeviceSupport` | System symbols cached for debugging an iOS device | Safe to clean; the first debug session needs to prepare symbols again |
| `~/Library/Developer/CoreSimulator/Caches` | Simulator runtime cache | Safe to clean; simulator app data is not removed |
| `~/Library/Developer/Xcode/Archives` | Historical build archives and symbol files | Needs review; old builds and crash symbols will be lost |
| `~/Library/Developer/CoreSimulator/Devices` | Simulator devices, apps, and local files | Reference only; manage them in Xcode |
| `~/Library/Containers/com.docker.docker/.../Docker.raw` | Docker Desktop Linux VM disk image | Reference only; use Docker's cleanup tools or the Pro Docker analysis for images/containers |
| `~/Library/Application Support/MobileSync/Backup` | Local iPhone/iPad backups | Reference only; this may be the only complete backup |
| `~/Library/Mail`, `~/Library/Messages` | Local mail/message databases and attachments | Reference only; clean within those apps |
| `~/Downloads` | Your downloaded files | Reference only; review them yourself |
| `/Library/Caches`, `/System/Library/Caches`, `/private/var/vm` | System caches and swap/sleep image | Reference only; do not clean manually |

Why is the largest-files scan Pro-only and Trash-only? A size-first view turns documents, photos, and project files into deletion candidates; size alone does not prove safety. The Pro scan is read-only until a second acknowledgement and can only move selected files to the Trash. Routine cleanup remains limited to paths that can be explained and regenerated.

Why not delete Docker.raw? It holds every local Docker image, container, volume, and build cache. The Pro Docker analysis lets Docker remove individual images and containers after confirmation; it never deletes Docker.raw itself.

### How sizes are calculated

- Sizes use the **allocated size** on disk as an approximation and are summed into cards and categories.
- The sidebar's disk used/available figures and the Disks startup card use the same available-capacity definition as Finder and System Settings (`volumeAvailableCapacityForImportantUsage`), which includes purgeable space. Per-volume cards still show each APFS volume's actual used bytes.
- APFS clones, hard links, and compression can make the totals differ from Finder or Disk Utility; the system's figure is authoritative.
- Unreadable content is reported as a read issue, and the reported size may be too small.

## Language

MingDisk follows the macOS app language by default. The English interface and app name are **MingDisk**; the Chinese interface and app name are **明盘**.

You can also switch language inside the app: click the **globe button** at the bottom of the sidebar and choose **Follow System**, **简体中文**, or **English**. The choice is saved in the same per-app language preference that macOS uses and restarts MingDisk; **Follow System** removes that per-app override and falls back to the system language. Switching restarts the app and interrupts active scans, recovery, or cleanup, so wait for those operations to finish.

To switch only this app:

1. Open **System Settings → General → Language & Region**.
2. Under **Applications**, click `+` and choose **MingDisk** (or **明盘** in Chinese).
3. Choose **English** or **简体中文**, then relaunch the app.

For testing, you can also launch with `-AppleLanguages '(en)'`. The in-app choice and **System Settings → Language & Region → Applications** edit the same per-app preference; **Follow System** removes it. The CLI accepts `--lang en` or `--lang zh-Hans`; without it, it follows the system language.

## Development and build

Prebuilt packages are available on GitHub Releases. Building from source requires macOS 14+ with Swift 6 / Xcode 16 (or the Xcode Command Line Tools). Tests use the Swift Testing framework bundled with the toolchain; full Xcode is not required.

```bash
git clone https://github.com/harithxu87/mingpan.git
cd mingpan

# Run 82 tests
swift test

# Check English/Chinese UI string coverage and format placeholders
python3 scripts/check_localizations.py

# Read-only scan of the current home directory; nothing is deleted
swift run mingpan-cli --short
swift run mingpan-cli --all

# Force a language
swift run mingpan-cli --lang en --short
swift run mingpan-cli --lang zh-Hans --short

# Build, ad-hoc sign, and package into dist/
./scripts/build_app.sh

# Install to /Applications and open
./scripts/install_app.sh

# Open the installed app
open /Applications/明盘.app
```

Regenerate the icon (requires Python 3, Pillow, and numpy; the icon is included in the repository):

```bash
REGENERATE_ICON=1 ./scripts/build_app.sh
```

### Project layout

```
Sources/MingPanCore/        scanning, cleanup, path catalog, guards (no UI dependency)
Sources/MingPan/            SwiftUI views, state, localization, confirmation flow
Sources/MingPanCLI/         read-only scan CLI
Tests/MingPanCoreTests/     82 Swift Testing tests
Resources/                  Info.plist, icons, en.lproj, zh-Hans.lproj
scripts/                    build, install, icon generation
docs/design.md              design and safety decisions
DISCLAIMER.md               user responsibility and liability disclaimer (English + Chinese)
```

The repository, bundle identifier, and executable target retain the original `mingpan` / `MingPan` naming for compatibility. The user-facing English product name is MingDisk and the Chinese name is 明盘.

### Safety-related tests

- Catalog fields are complete; IDs and paths are unique; every cleanable path stays inside the user's home directory.
- Scan deduplication (an app-cache parent skips children with dedicated rules), symlink skipping, and empty-directory handling.
- `PathGuard` rejects out-of-scope paths, nested paths, read-only rules, symlinks, the home directory itself, and absolute paths outside the home.
- The cleaner distinguishes Trash from permanent deletion; permanent deletion never calls the Trash handler; crafted items are rejected; deleting a folder does not follow inner symlinks.
- English and Chinese catalogs have the same rules. UI key coverage and placeholder counts are checked by `scripts/check_localizations.py` (also run by `build_app.sh` when Python 3 is available).
- App profiles resolve LarkShell, Cursor/Trae ShipIt caches, WorkBuddy BundleMigration, Qoder, Codex, JetBrains and other common names to the right developer. Versions are taken from installed app metadata; unknown cache folders are marked as unverified instead of inventing a publisher or version.
- Largest-file scanner sorts by size, skips symlinks, honors excluded directories and cancellation, and never deletes. Recovery tests cover Trash scanning, Finder put-back metadata, copy restoration with conflict names, invalid destinations, put back, permanent delete, and empty Trash. Disk tests read the real `diskutil` inventory and verify the read-only verify command shape.
- Docker tests cover size parsing, sample Docker JSON output, image/container reference mapping, the CLI override, Docker.raw size reading, daemon-unavailable errors, and exact image/container removal command shapes.
- System Data tests cover leftover aggregation by bundle ID, helper/system exclusion, safe/confirm classification, user-Library-root and installed-app guards, permission-failure classification, Trash moves, and the administrator fallback command.
- Dynamic wallpaper tests cover localized names/categories, current/shuffle detection, preview and video mapping, allocated-size accounting, UUID-only removal paths, and admin command generation.

### Known limitations

- Routine cleanup covers only the reviewed built-in catalog. The Pro full-disk scan is read-only, covers the startup disk's writable data volume only, and does not identify app leftovers or browser history.
- System Data analysis is heuristic and measures known paths, not every byte of the macOS Storage category. It cannot prove a leftover is safe to delete and can produce false positives. Leftover removal is Trash-only; the System Data breakdown itself remains read-only and links to dedicated cleanup tools.
- Dynamic wallpaper removal only deletes selected video files, not entries, previews, or the SQLite database. macOS may re-download them; disabling `idleassetsd` requires administrator privileges and may affect downloading new aerial assets. A macOS update can re-enable the service.
- Docker analysis requires Docker Desktop and a running Docker daemon. It reads Docker.raw from the standard path and can show the file size even when Docker is stopped; a custom disk-image location is detected only if it matches a known path. Volume and build-cache data is summarized but not removed. Docker controls internal reclamation, so Docker.raw may not shrink immediately.
- Raw recovery of files already removed from the Trash is not implemented. Recovery mode restores from Trash, Time Machine, and local snapshots; PhotoRec/testdisk is not bundled and is only offered as guidance.
- No automatic, background, or scheduled cleanup.
- The app never empties the Trash automatically. Empty Trash, permanent delete, put back, and copy restore all require explicit actions and confirmations.
- Disk management is read-only. Partitioning, repair, and First Aid are opened in Disk Utility. SMART status and media-error counters are shown, but macOS does not provide a general SSD surface bad-block scan through this app.
- App profiles are a curated local catalog plus metadata from installed apps. Long-tail apps may only show the "unverified" metadata; versions are the installed app's version, not a version stored in the cache folder; profile text can become outdated after an app update.
- The project is built and verified on Apple Silicon; Intel Macs need their own build.
- The local build is ad-hoc signed, not notarized. When sending a built app to another Mac, the first launch may require allowing it in **System Settings → Privacy & Security**, or right-clicking and choosing Open.

## Disclaimer and responsibility

MingDisk only acts after you review and confirm the operation. You are responsible for cleanup, full-disk scan selections, and Docker image/container removal choices, for verifying paths, for confirming you have the right to delete files, and for keeping backups. Recovery copies and disk checks do not guarantee success. The software is provided "as is", without warranties. To the maximum extent permitted by applicable law, the developer is not liable for data loss or other damages; liability that cannot be excluded by law is preserved. This is not legal advice. Read the full English and Chinese text in [DISCLAIMER.md](DISCLAIMER.md).

By using MingDisk, you acknowledge and accept the disclaimer and the MIT license.

## License

MIT License for MingDisk. See [LICENSE](LICENSE). Third-party notices, including the Apache-2.0 licensed `.DS_Store` put-back parser adaptation, are in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).

MingDisk (明盘) is not affiliated with Apple.
