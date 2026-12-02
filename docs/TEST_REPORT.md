# Verification report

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
