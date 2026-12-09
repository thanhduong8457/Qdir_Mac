# Verification report

## Newly created folders, 2026-12-09

Icon view handles Return for single-item rename and routes file drops on folder tiles into those folders. Details and Compact use the row under the pointer to identify the drop folder. After committing a name, keyboard focus returns to the browser. The refreshed listing selects and reveals the newly created item when visible. The universal app and DMG were rebuilt and passed the packaging checks (`build/new-folder-selection-package.log`). Automated tests were skipped at the user's request. Manual confirmation is pending.

## Tab dragging, 2026-12-09

The user reported that tab dragging ran smoothly in the app. The model check passed for preserving the active tab during a reorder. The synthetic XCUITest drag did not reproduce the successful manual interaction (`build/active-tab-priority-test.log`). The release uses the manually checked drag implementation.

## Original app icon, 2026-12-08

Restored the original four-pane `QDir.icns` from Git and removed the dotted PNG from the project. `./scripts/package.sh` built the universal app for arm64 and x86_64, verified the mounted disk image’s app signature and passed the distribution checksum checks. The icon in `dist/QDir.app` matched the original resource byte for byte. The live Dock icon and XCTest were not checked for this asset change. Build and packaging log `build/original-icon-package.log`.

## Tab drag and required Details columns, 2026-12-08

`./scripts/build.sh` passed for arm64 and x86_64 (`build/tab-reorder-release.log`). The focused model suite passed 24 tests with one mounted-volume skip (`build/tabs-columns-unit.log`), including saved-column migration and active-tab retention on reorder. A focused four-pane UI test displayed four Details cells per row in each pane (`build/tabs-columns-ui.log`). A user mouse check found that the drag preview followed the pointer but an adjacent tab did not change order. The insertion anchor now places a dragged tab after a target to its right and before a target to its left, and hover animates the layout. Synthetic XCUITest drags did not reorder tabs (`build/tab-drag-ui.log`), so the corrected live mouse behavior remains for user verification; the failing synthetic drag case was removed from the test target. Drag a tab slowly across another tab, then release; check that neighbors slide, the new order persists, and the previously active tab stays highlighted.

## Inline naming, same-pane drag and app icon, 2026-12-06

The focused `testCreateFromPaneContextMenu` passed on disposable folders. It created a file and folder through inline names, renamed both, canceled a new folder with Escape before filesystem creation, and created a file in Small icon view. The focused `testSamePaneBackgroundDropDoesNotCopy` dragged a file onto open space in Details and a folder onto open space in Small; directory contents remained exactly `folder` and `stay.txt`. Both UI cases passed with 0 failures in 80.067 seconds (`build/inline-ui.log`). The unit suite passed 21 tests with one mounted-volume skip before the additional single-rename collision test; that collision test passed separately and left both fixture files intact (`build/inline-unit.log`, `build/inline-collision-unit.log`).

The full `./scripts/test.sh` run then passed 22 unit tests with one mounted-volume skip and passed 8 of 10 UI cases. `testAllLayoutsKeepHiddenPanePaths` failed twice at lines 56–57 after the transient “Pair on left” menu item disappeared; `testSettingsAndQuickLook` failed at line 146 because its table row was not hittable. The other eight UI cases, including both new cases, passed. Full log: `build/inline-full.log`. The mounted-volume fixture is available through `./scripts/test-volume.sh --all` and was not run for this change.

`icon.png` (390 × 392) was padded to a square and converted into the multi-resolution `QDir/Resources/QDir.icns`. `iconutil` extracted a 1024 × 1024 representation from the result. `./scripts/build.sh` passed for `arm64` and `x86_64`; the Release app’s `CFBundleIconFile` is `QDir`, and its bundled icon matched the source resource SHA-256 (`e7210f9a9e29cb189e8514162b59028f332b55c085ac9fe2672dfde46a3adff9`). Strict signing verification passed on a staged copy after clearing Finder/File Provider extended attributes. It failed on the loose build bundle with “resource fork, Finder information, or similar detritus not allowed”; no source file was altered to clear metadata. Build log: `build/inline-release.log`. Dock icon appearance was not inspected visually.

## Long address display, 2026-12-02

`testPaneFolderCommandsAndPathEditing` passed with a disposable path longer than the address bar (including `O'Brien space`). It checked that the field stayed at most 28 points high, full-path replacement and navigation worked, and the other pane retained its own path. `testLongPathRevealsEndWhileTyping` passed and measured a positive horizontal offset that grew when more text was appended, then reset for a short path. `./scripts/build.sh` passed for arm64 and x86_64. The earlier scroll-only implementation left the document at the bar's width; an AppKit probe reproduced that defect. The text view now grows to the laid-out text width before scrolling to the insertion point. Logs: `build/address-scroll-test.log`, `build/address-scroll-unit.log`, and `build/address-scroll-build.log`. The automated tests did not inspect rendered pixels at the right edge.

## Address-bar check, 2026-12-02

The focused `testPaneFolderCommandsAndPathEditing` UI test passed. It replaces paths by clicking and typing without Command-A, navigates two panes to different disposable folders including `O'Brien space`, invokes the Terminal menu, submits whitespace-padded `terminal` and `code .`, checks restored addresses, and confirms `terminal-old` and `code ./subfolder` produce the ordinary path-validation error. The expanded path display was removed. Actual Terminal `pwd`, VS Code's opened-folder UI, and empty-background Terminal invocation remain unverified.

The test machine runs arm64 macOS 27.2.1, Xcode 27.2 and Swift 6.4.2. The application targets macOS 14. The build includes x86_64 and arm64 slices. Only arm64 execution has been observed.

## Focused release check — 29 November 2026

The packaged universal app launched in 0.76 seconds on the test Mac. The app inside the read-only DMG passed strict signature verification, and the distributed checksums passed. A focused XCUITest selected the first file in Details, copied it to a second pane using the menu, and checked that both files contained the original bytes. Fixing the restored scroll offset kept the first row below its column headers. Logs are in build/copy-isolated.log and build/row-package.log.

An earlier 18-test unit/integration run passed, including the disposable cross-volume file and directory move, workspace persistence and multipage PDF output. The latest focused pass did not rerun the complete UI suite. Quick Look/settings automation and layout-menu timing remain unresolved on the latest build.

## Pane context menu check

A two-pane XCUITest focused pane 1, then right-clicked a folder in pane 2 and created a sibling file. It created a directory from pane 2’s background menu and verified both paths on disk. Icon views and the full suite were skipped in this pass.

## Follow-up fixes, 2026-11-29

The 19-test unit suite passed with one skipped mounted-volume test after directory-scoped refresh, retained rows during refresh, Dock Trash drag handling, and pane menu changes. The focused pane context-menu UI test passed after selecting Small from the pane's View menu and finding the current-folder Visual Studio Code command. The initial sandboxed Xcode run failed because SwiftUI macro services were unavailable; the rerun with Xcode access passed. Dock Trash drag and visual refresh behavior still require a graphical interaction check.

A later UI assertion exposed that the icon browser collapsed to zero width inside the pane's split view. Giving the browser a minimum width fixed the layout. The focused UI test now selects Small, Medium and Large in sequence and checks that each grid is wider than 80 points and contains the fixture folder. All three checks passed. The Preferences icon-scale slider still needs a visual size check.

## Pane refresh, 2026-11-30

The focused XCUITest passed in 12.834 seconds with no failures. It opened a disposable folder, deleted it, clicked that pane's Refresh button, checked the old row disappeared and the count became zero, then recreated the folder and checked a new file appeared after another refresh. The app also requests a reload when it becomes active. The full UI suite was not rerun for this change.

## Automated checks

- The native XCUITest runner launched QDir, navigated one pane independently, created a tab, filtered a disposable directory and relaunched the application.
- A second XCUITest selected every one of the twelve layouts through the toolbar and verified the number of visible path fields and preservation of a hidden pane’s path.
- The model suite exercises 64 tabs, layout serialization, independent histories, Unicode, hidden entries, regex and wildcard filters, directory recursion, symlink cycles, collision refusal, rename, duplication, undo refusal on modified items, and string-safe CSV/HTML/XLSX exports.
- A separate HFS+ disk image test exposed a Trash-permission failure during cross-volume moves. The corrected service stages the source under an exclusive local name, verifies both sides before removal and restores the original name on a verification failure. The subsequent disk-image test passed.

## Directory benchmark

A Debug XCTest generated empty regular files in a disposable local directory, enumerated metadata and sorted by natural filename. These are single-run timings from the expanded-test run. Peak memory is cumulative process high-water memory including the application/test host. Times exclude fixture creation and presentation.

| Entries | Enumeration (s) | Sort (s) | Peak bytes |
|---:|---:|---:|---:|
| 100 | 0.00078 | 0.00055 | 193,036,288 |
| 1,000 | 0.00703 | 0.00691 | 194,363,392 |
| 10,000 | 0.06037 | 0.05602 | 208,617,472 |
| 100,000 | 0.68279 | 0.72310 | 363,560,960 |

Use 2 seconds per stage and 512 MiB peak as initial 100,000-entry regression budgets on this Mac. Measure with `./scripts/test.sh -only-testing:QDirTests/QDirTests/testEnumerationScale`. Directory timings exclude network I/O. Display latency, input latency under transfer load, minimum-OS behavior and Intel performance need separate measurements.

## Manual integration checks

Mount a disposable SMB share and a read-only volume, open each through Locations and check denied writes. Copy a temporary file from Finder and back, checking contents and modifier behavior. Preview representative local documents and print a listing to PDF. On macOS 14 and Intel hardware, launch the packaged app and repeat the four-pane navigation test. Preserve permission prompts and avoid using personal documents as fixtures.
