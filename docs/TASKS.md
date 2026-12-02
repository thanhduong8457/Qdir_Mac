# Phase tracker

Address-bar follow-up on 2026-12-02 passed the focused replacement and command UI test. A long-path test verified the field stayed one line high; a new AppKit unit test verified that typing at the end moves the horizontal scroll offset. The earlier unit suite passed 19 tests with one mounted-volume skip. External app folder verification, a rendered right-edge check, and the background Terminal action still need coverage.

| Phase | Evidence and next acceptance check |
|---|---|
| 0 Research | Complete. Environment and Windows inventory are recorded in PROJECT_PLAN and FEATURE_PARITY. |
| 1 Foundation | Complete. Native app and three Xcode targets compile. XCUITest launched the app. |
| 2 Quad explorer | Four address fields, independent navigation and tab creation exercised through XCUITest. Each pane has a Refresh button. A focused UI test confirmed that a removed folder clears its stale listing and loads new contents after recreation. Split layout and workspace models implemented. All twelve layouts passed a toolbar UI test on an earlier build. A later run missed a menu item; final exhaustive UI revalidation is deferred. |
| 3 File management | Temporary fixtures exercise safe copy, same-volume move, conflict refusal, symlinks and undo. Pane-to-pane copy passed a focused UI test. File and folder creation are available from pane context menus. Replacement, batch preflight, changed-item undo and cross-volume file/tree verification passed fixtures. Dock Trash drag handling and directory-scoped refresh compile and pass the unit suite; interactive Dock verification remains. |
| 4 Advanced browsing | Filter, sorting, size and cycle tests pass. Small, Medium and Large displayed noncollapsed icon grids with fixture content in focused XCUITest. The current-folder Visual Studio Code command is available in pane options. Quick Look, icon-scale appearance and thumbnail presentation need interactive coverage. |
| 5 Integration | 64-tab persistence across store instances, CSV/HTML escaping, literal-string XLSX and multipage PDF printing passed. Mounted SMB, eject and Finder drag interoperability require separate checks. |
| 6 Customization | Native settings, profiles and colors exist. Verify preferences, keyboard focus and restoration across windows. |
| 7 QA | Measured 100 to 100,000 files. See TEST_REPORT for scope. Continue regression coverage and hardware checks. |
| 8 Release | Universal Release binary built. Current app launch, DMG integrity, mounted signature and checksums verified. |
