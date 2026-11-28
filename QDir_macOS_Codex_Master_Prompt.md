# QDir for macOS — Codex Master Prompt

## Project overview

Build **QDir (Quad Directory Explorer)**, an independently developed, native macOS file manager inspired by Windows Q-Dir. Aim for maximum practical functional parity, including the quad-pane experience, independent tabs, fast file operations, customization and workspace restoration. Windows-specific features must be adapted to macOS rather than claimed to be identical without verification.

**Reference documentation:**
- [Q-Dir official website](https://www.q-dir.com/)
- [Q-Dir help](https://www.softwareok.com/?seite=Freeware/Q-Dir/Help+file)
- [Apple Developer Documentation](https://developer.apple.com/documentation/)

The requirements below are targets, not statements that any implementation already exists. Verify the current Windows feature inventory from the official documentation during development.

---

# Master prompt for Codex

## 1. Role and objective

Act as a senior macOS software architect, Swift developer, UI/UX designer, QA engineer and release engineer. Build a complete native application named **QDir** from scratch. Deliver working source code, a reproducible build, tests, user documentation and a distributable application. Do not stop at a prototype, mockup, or MVP. Work toward maximum practical feature parity with Windows Q-Dir. Use original code and assets; do not copy proprietary source, branding, or resources, and do not present the project as an official port. Verify name and branding rights before public distribution.

## 2. Technical requirements

| Component | Requirement |
|---|---|
| Platform | macOS 14 Sonoma or later |
| Language | Swift |
| UI | SwiftUI + AppKit; use native controls for complex file browsing |
| IDE | Xcode |
| Architecture | MVVM + modular service layer, dependency injection |
| File management | Foundation FileManager and public macOS filesystem APIs |
| Monitoring | FSEvents or appropriate public APIs |
| Preview | Quick Look and QuickLookThumbnailing |
| Search | Spotlight / NSMetadataQuery with traversal fallback |
| Clipboard | NSPasteboard |
| App integration | NSWorkspace |
| Configuration | Codable, JSON, UserDefaults and Application Support |
| Concurrency | Swift concurrency, actors and cancellation |
| Tests | XCTest and XCUITest |
| CPU | ARM64 and x86_64, where supported by the toolchain |
| Distribution | Native `.app` and `.dmg` |

Core functionality must work offline. Do not use Electron, embedded Chromium or browser-based UI. Prefer native frameworks and minimize dependencies. Document the rationale for any third-party dependency, including its license.

## 3. Environment inspection

Before writing code:
1. Inspect the current workspace and preserve unrelated files.
2. Detect macOS, CPU architecture, Xcode, Swift, installed SDKs and available command-line tools.
3. Identify missing dependencies or environmental blockers.
4. Review the official Q-Dir feature list and create a feature-parity matrix.
5. Initialize Git only if no repository exists. Do not overwrite existing work.
6. Create a valid, buildable Xcode project, shared scheme and test targets.
7. Create project documentation and a phased task list.
8. Proceed directly to implementation; do not stop after planning.

If running outside macOS, create source and tests as far as possible, but report that native compilation, execution and packaging need a Mac. Never claim unperformed verification.

## 4. Quad-pane file explorer

Provide up to four independently navigable file-browser panes with the following layouts:
- One pane.
- Two side-by-side panes or two stacked panes.
- Three panes with two stacked on the left or right.
- Three panes with two side by side above or below.
- Three equal vertical columns or horizontal rows.
- Four panes in a 2 × 2 grid.
- Four vertical columns or horizontal rows.

Each pane has its own tabs, browsing history, directory, sorting, filters, selection, view mode, directory tree, address bar and scroll state. Provide draggable splitters, an active-pane indicator, toolbar layout switching, temporary pane maximization and restoration. Preserve hidden pane states and tabs when switching layouts. Support configurable split ratios and sensible minimum pane sizes.

### Proposed main-window layout

```text
┌────────────────────────────────────────────────────────────────────┐
│ QDir    [Back] [Forward] [Home] [Layouts] [Favorites]      [Search] │
├─────────────────────────────────┬──────────────────────────────────┤
│ Documents             [Tab] [+] │ Downloads              [Tab] [+]│
│ [←] [→] [↑] /Users/.../Documents│ [←] [→] [↑] /Users/.../Downloads │
│ Tree │ Name         Size   Kind │ Tree │ Name         Size    Kind │
│      │ Projects                │      │ Archives                  │
│      │ Notes.md                 │      │ Dataset.csv               │
│ Status / selected items         │ Status / selected items          │
├─────────────────────────────────┼──────────────────────────────────┤
│ Projects              [Tab] [+] │ External Drive         [Tab] [+] │
│ [←] [→] [↑] /Users/.../Projects │ [←] [→] [↑] /Volumes/Data       │
│ Tree │ Name         Size   Kind │ Tree │ Name         Size    Kind │
│      │ QDir                     │      │ Backups                   │
│      │ README.md                │      │ Media                     │
│ Status / selected items         │ Status / selected items          │
├─────────────────────────────────┴──────────────────────────────────┤
│ Global file operation progress / status                             │
└────────────────────────────────────────────────────────────────────┘
```

This is a conceptual layout, not an existing screenshot. Refine it using native macOS controls and accessibility conventions.

## 5. Tabs

Support at least 16 tabs per pane (64 across four panes). Create, close, duplicate, rename, pin, lock and reorder tabs. Drag tabs between panes. Reopen closed tabs, close other tabs, close tabs to the left/right, and open folders in new tabs. Provide tab context menus, keyboard navigation, configurable initial locations, independent navigation histories and session persistence. Ensure changes in one tab do not alter other tabs' state.

## 6. Directory navigation

Support back, forward, parent, home, Desktop, Documents, Downloads, Pictures, Music, Movies, Applications, filesystem root, mounted external/network volumes, locally available iCloud files, supported Trash locations, Finder aliases, symbolic links, application bundles, recent and favorite locations.

Implement editable absolute path and interactive breadcrumb modes, path completion, pasted paths, tilde expansion, Unicode names and clear navigation errors. Provide navigation history menus. Handle missing, unmounted and inaccessible directories gracefully.

## 7. Directory trees

Support one shared tree, independent per-pane trees, and hidden trees. Use lazy expansion and avoid enumerating the entire filesystem at startup. Provide synchronized navigation, auto-expansion, favorites, mounted volumes, context menus, keyboard navigation and native drag-and-drop. Handle symbolic link cycles and inaccessible branches.

## 8. File display modes

Implement details, compact list, small/medium/large/extra-large icons, tile view and thumbnail gallery. Add native macOS column browsing where practical.

Details view columns: filename, extension, file size, calculated folder size, type, creation/modification/access dates when available, owner, permissions, tags, full path, hidden status and item count. Columns are sortable, reorderable, resizable and hideable. Support natural sorting, ascending/descending order, folders first, grouping, saved column configurations, font/icon sizing and row density. Prefer AppKit table/outline/collection views when performance requires them. Avoid triggering expensive recursive calculations simply by rendering a row.

## 9. File and folder operations

Implement real filesystem operations:
- Create files and folders; open and open with selected apps.
- Copy, move, cut/paste within QDir, paste copied files, rename and duplicate.
- Batch rename with preview, collision detection and confirmation.
- Move to Trash, restore supported trashed items and permanently delete only after explicit confirmation.
- Create symbolic links and supported Finder aliases.
- Copy full/relative paths and filenames.
- View file information and edit permitted metadata.
- Show package contents and reveal items in Finder.

Support single and multiple selection, Shift-click, Command-click, Select All, selection inversion and context-sensitive menus. Allow another visible pane to be selected as a copy/move destination.

## 10. File operation engine and data integrity

Build an asynchronous `FileOperationService` with controlled concurrency, queue, progress by items/bytes where measurable, speed, ETA where meaningful, cancellation, detailed errors, operation history, and safe undo/redo where supported.

Collision choices: Replace, Skip, Keep Both, Rename, Apply to All and Cancel. Preflight transfers and check destination type, available space, access permissions and self/descendant moves. Requirements:
- Never silently overwrite files or delete originals before cross-volume copies are successfully verified.
- Use temporary destination paths and safe commit behavior when appropriate; verify transfers before source removal.
- Preserve supported permissions, timestamps, extended attributes, resource forks and Finder metadata.
- Treat symbolic links explicitly; do not accidentally traverse link loops.
- Handle interruption, disconnection, locked files, insufficient space and read-only volumes.
- Prevent accidental modification of protected system files; do not automatically elevate privileges.
- Do not bypass TCC, SIP, Gatekeeper, permissions or other macOS protections.
- Only perform destructive automated tests in disposable temporary directories.
- Ensure undo never silently overwrites newer user data; disclose non-reversible operations.

## 11. Drag-and-drop and clipboard

Native drag-and-drop between panes, tabs, directory tree and file list, Finder and other compatible apps. Use native pasteboard file URL formats and standard macOS modifier behavior. Support Finder copy/paste interoperability and Finder-style move-after-copy where supported. Display operation intent and target feedback. Handle invalid targets and permission failures.

## 12. Favorites and workspaces

Provide categorized folder bookmarks, reordering, quick access menus, keyboard shortcuts, named workspaces, automatic session restoration and import/export. A workspace preserves layout, split ratios, directories, tabs, active pane/tab, sorting, columns, view modes, tree visibility and color rules. Support at least 64 tab locations. Define a versioned, documented `.qdirworkspace` format and register it with Finder. Validate imported files and handle missing volumes without losing other workspace state.

## 13. Search, filters and highlighting

Independent quick filters per pane: filename, extension, type, size/date ranges, wildcards, regular expressions, hidden status and Finder tags. Implement recursive search with progress/cancellation. Integrate Spotlight when available; fall back to bounded asynchronous traversal on non-indexed locations. Add configurable foreground/background color rules by name, extension, type or pattern; temporary marking, select by pattern and clear marks. Debounce queries, validate invalid regexes and avoid blocking the main thread.

## 14. File preview and thumbnails

Integrate native Quick Look using Space, optionally with an embedded preview pane and multiple-item preview where supported. Handle images, PDFs, audio/video, text, source code and Office files supported by the system. Generate thumbnails asynchronously with QuickLookThumbnailing, bounded caching and cancellation of offscreen requests. Respect system limitations and do not execute untrusted files or active content.

## 15. Volumes, networks and archives

Support internal APFS volumes, external SSD/HDD/USB storage, mounted SMB/network volumes, removable media, read-only storage and locally available cloud files. Detect volume mount/unmount, show free space, refresh and safely eject through public APIs. Provide Connect to Server using supported system facilities. Evaluate ZIP archive browsing, FTP and CAB support against the reference inventory; implement practical equivalents with maintained, license-compatible libraries as appropriate. Treat cloud placeholders and unavailable network locations carefully; do not force downloads or access without user intent. Secure archive extraction against path traversal and resource exhaustion. Document Windows namespace features without a safe macOS equivalent.

## 16. Folder sizes and comparison

Calculate logical size, allocated size where available, file and subfolder counts and free space asynchronously. Support cancellation, caching and link-cycle protection. Optional directory comparison identifies left/right-only items, differing size/date and identical contents via opt-in hashing. Default to read-only comparison; never automatically synchronize or delete files.

## 17. Export and printing

Export selected or all displayed directory items, configured columns, full paths and optional recursive reports to CSV, TXT, HTML, XLS and XLSX. Use actual standards-compliant spreadsheet formats, never mislabeled CSV/HTML. Preserve Unicode, escape CSV/HTML correctly and protect against spreadsheet formula injection. Print through native macOS print dialog and support PDF via system printing. Use vetted dependencies where required and document unsupported legacy formats if necessary.

## 18. Keyboard shortcuts

| Shortcut | Action |
|---|---|
| Cmd+N | New window |
| Cmd+T | New tab |
| Cmd+W | Close tab |
| Cmd+Shift+T | Reopen closed tab |
| Cmd+1–4 | Focus pane |
| Cmd+L | Edit path |
| Cmd+C / Cmd+V | Copy / paste |
| Cmd+X | Cut within QDir |
| Cmd+Option+V | Move copied items |
| Cmd+A | Select all |
| Cmd+D | Duplicate |
| Cmd+Delete | Move to Trash |
| Cmd+Z / Cmd+Shift+Z | Undo / redo |
| Cmd+F | Search |
| Cmd+R | Refresh |
| Cmd+I | Get Info |
| Cmd+Shift+N | New folder |
| Cmd+Shift+G | Go to folder |
| Space | Quick Look |
| Return | Rename |
| Cmd+Down / Cmd+Up | Open selection / parent |
| Cmd+[ / Cmd+] | Back / forward |

Support customization and optional Windows-style preset. Resolve conflicts with native menus and text editing focus; file actions must not fire while typing in an input.

## 19. UI/UX and accessibility

Professional, compact, productivity-focused design: native title bar/window controls, configurable toolbar, layout switcher, favorites, search, pane tabs, navigation controls, address bars, optional trees, file lists/gallery, pane status bars and global progress. Support system/light/dark appearance, configurable active-pane colors, comfortable/compact density, font/icon size, full screen, multiple windows, Retina, VoiceOver, keyboard-only navigation and localization-ready strings. Use original icons and SF Symbols within licensing terms. Minimize wasted space and excessive animations.

## 20. Preferences

Create native Settings window with sections:
- **General:** startup, default folder/layout, session restore, hidden files, confirmations, language.
- **Appearance:** theme, font/icon sizes, row height, pane highlight, color rules, status bars.
- **Navigation:** tree and breadcrumb behavior, tabs, history, file opening and grouping.
- **File operations:** collision defaults, queue concurrency, undo, metadata, notifications.
- **Advanced:** thumbnail cache, search, monitoring, internal associations, settings profiles, import/export, optional portable configuration, reset.

Persist with Codable, UserDefaults and Application Support. Version settings schemas and recover from corrupt settings. Store necessary credentials in Keychain, never plaintext.

## 21. Additional Q-Dir parity features

Audit and implement practical equivalents for desktop/computer popup menus, common-location quick links, file-list zoom, multiple settings profiles, auto-refresh and sorting, internal associations, localization, portable configuration, folder sizes, preview filters, configurable number/date formatting and optional menu bar access. Offer supported Services, Shortcuts and document-type integrations. Do not replace Finder through unsupported changes or modify OS settings automatically. Reconcile the final feature list with the current official Q-Dir documentation.

## 22. Architecture and suggested directory structure

```text
QDir/
├── QDir.xcodeproj/
├── QDir/
│   ├── App/
│   │   ├── QDirApp.swift
│   │   ├── AppDelegate.swift
│   │   └── AppCommands.swift
│   ├── Models/
│   │   ├── FileItem.swift
│   │   ├── PaneState.swift
│   │   ├── TabState.swift
│   │   ├── Workspace.swift
│   │   ├── FileOperation.swift
│   │   └── ColorRule.swift
│   ├── ViewModels/
│   │   ├── WorkspaceViewModel.swift
│   │   ├── PaneViewModel.swift
│   │   ├── TabViewModel.swift
│   │   └── SettingsViewModel.swift
│   ├── Views/
│   │   ├── MainWindow/
│   │   ├── Layout/
│   │   ├── ExplorerPane/
│   │   ├── FileList/
│   │   ├── DirectoryTree/
│   │   ├── TabBar/
│   │   ├── Toolbar/
│   │   ├── AddressBar/
│   │   ├── Preview/
│   │   ├── Dialogs/
│   │   └── Settings/
│   ├── Services/
│   │   ├── FileSystemService.swift
│   │   ├── FileOperationService.swift
│   │   ├── DirectoryWatcher.swift
│   │   ├── SearchService.swift
│   │   ├── ClipboardService.swift
│   │   ├── ThumbnailService.swift
│   │   ├── PreviewService.swift
│   │   ├── WorkspaceService.swift
│   │   ├── VolumeService.swift
│   │   ├── ArchiveService.swift
│   │   └── ExportService.swift
│   ├── Utilities/
│   └── Resources/
├── QDirTests/
├── QDirUITests/
├── scripts/
│   ├── build.sh
│   ├── test.sh
│   └── package.sh
├── docs/
│   ├── PROJECT_PLAN.md
│   ├── REQUIREMENTS.md
│   ├── FEATURE_PARITY.md
│   ├── ARCHITECTURE.md
│   ├── TASKS.md
│   ├── USER_GUIDE.md
│   ├── TEST_REPORT.md
│   └── KNOWN_LIMITATIONS.md
├── README.md
├── AGENTS.md
├── CHANGELOG.md
├── LICENSE
├── THIRD_PARTY_NOTICES.md
└── .gitignore
```

Use protocol-based services, dependency injection and actors for shared mutable state. Keep UI state separate from long-running filesystem operations. Avoid unnecessary singletons. Main-actor UI models must not perform blocking filesystem work. Define clear task ownership and cancellation rules for each tab and pane.

## 23. Performance

Asynchronous enumeration, lazy metadata loading, virtualized views, incremental directory updates, debounced search, bounded metadata/thumbnail caches, limited concurrency, cancellation and automatic resource cleanup. Monitor directories with FSEvents or suitable APIs. Test fixtures with 100, 1,000, 10,000 and 100,000 entries; measure startup, listing time, memory and UI responsiveness. Establish realistic budgets from actual test machine measurements. Never invent benchmark results. Keep browsing responsive during transfers and recursive searches.

## 24. Privacy and security

Local-first; no telemetry, advertising, mandatory accounts, cloud backend, unauthorized uploads, hidden network requests, private filesystem APIs or automatic security-setting changes. Respect filesystem ownership, access permissions, sandbox rules and TCC. Document sandbox and entitlement decisions for direct distribution; use security-scoped bookmarks if required. Provide understandable access-denied errors. Use safe temporary fixtures, validate inputs and imported configurations, and avoid logging sensitive paths unnecessarily. Request only the permissions necessary for the chosen workflow.

## 25. Automated tests

**Unit:** path normalization, natural sorting, filters, workspace serialization, tab state, color rules, collision resolution, exports, size calculation, undo eligibility.

**Integration:** disposable filesystem fixtures for creation, copying/moving, rename/batch rename, Unicode and hidden names, symlinks/cycles, conflicts, cancellation/interruption, read-only/permission errors, large listings, metadata and external volumes when available. Verify original file integrity after failed transfers.

**UI:** launch, four panes, layout switches, tabs, independent navigation, copying test files between panes, filtering, workspace restore, appearance, previews, keyboard shortcuts, accessibility and relaunch persistence.

Run relevant tests after each phase; fix compile failures, test failures, crashes, concurrency errors and significant usability problems. Distinguish tests passed, failed, skipped and unexecuted. For Finder interoperability, external devices, network shares and notarization, record manual verification steps when automated coverage is impractical.

## 26. Development roadmap

| Phase | Scope | Exit criteria |
|---|---|---|
| 0 — Research | Environment, official feature audit, requirements, architecture, tasks | Documented parity matrix and build plan |
| 1 — Foundation | Xcode project, lifecycle, services, window, browser | Compiling native app with basic directory listing |
| 2 — Quad explorer | Layouts, splitters, tabs, address bars, trees | Independent four-pane browsing and persistent tab states |
| 3 — File management | Copy/move/rename/Trash/create, drag/drop, clipboard, progress and conflicts | Verified safe operations on disposable fixtures |
| 4 — Advanced browsing | Search, filters, colors, views, columns, previews, thumbnails, sizes | Working advanced features and performance checks |
| 5 — Workspaces/integration | Favorites, sessions, volumes, network, archives, exports, printing | Persisted workspaces and verified integrations where available |
| 6 — Customization | Settings, shortcuts, associations, themes, accessibility, localization | Settings persist and native interaction checks pass |
| 7 — QA | Tests, profiling, data integrity, accessibility, defect fixes | Test report with measured results and known limitations |
| 8 — Release | App bundle, DMG, signing as authorized, docs | Reproducible release artifacts and accurate parity report |

Do not stop after Phase 1 or an MVP. Continue through independently achievable requirements; document actual platform or environment blockers.

## 27. Build, test and package

Provide executable, reproducible scripts. A representative build command (adapt to the actual project):

```bash
xcodebuild -project QDir.xcodeproj \
  -scheme QDir \
  -configuration Release \
  -derivedDataPath build \
  build
```

Required scripts:

```bash
./scripts/build.sh
./scripts/test.sh
./scripts/package.sh
```

Expected release paths:

```text
dist/QDir.app
dist/QDir.dmg
dist/SHA256SUMS.txt
```

Build a universal binary when supported and verify architecture using `lipo` or `file`. Support local ad-hoc signing where appropriate. Developer ID signing and notarization require valid, explicitly authorized credentials. Never fabricate credentials, notarization, test success or build outputs. Generate checksums from actual artifacts. Avoid requiring elevated privileges to build or run.

## 28. Feature-parity matrix

Maintain `docs/FEATURE_PARITY.md` with columns: feature ID, official Windows reference, macOS equivalent, priority, status, implementation files, test evidence and limitations. Statuses: Not started, In progress, Implemented, Verified, Partial, Platform limitation. Mark Verified only after relevant testing; distinguish automated/manual verification. Do not claim complete parity while unresolved features remain.

Initial target inventory (verify against reference):

| Feature | macOS target |
|---|---|
| Four independent panes | Native resizable quad-pane explorer |
| 16 tabs per pane | At least 64 total |
| Multiple layouts | Native split layouts |
| Directory trees | Shared/per-pane lazy trees |
| Favorites/folder combinations | Named persistent workspaces |
| Drag-and-drop | Native file URLs and pasteboard |
| Color filters | Configurable rules |
| Preview | Quick Look |
| Folder size | Asynchronous calculation |
| Directory export/printing | Real export formats, native print dialog |
| Network volumes | Native mounted shares |
| Windows Shell integration | Supported Finder/Services equivalents |
| Portable settings | Import/export and optional portable profile |
| Windows-specific namespaces | Document platform limits |
| macOS enhancements | Spotlight, native appearance, Apple Silicon |

## 29. Final acceptance criteria

- [ ] QDir launches as a native macOS application.
- [ ] Four independent panes and all specified layouts work.
- [ ] At least 16 tabs per pane work with independent state.
- [ ] File operations preserve data integrity and handle conflicts safely.
- [ ] Drag/drop and clipboard work across panes and compatible native apps.
- [ ] Favorites and complete workspaces survive relaunch.
- [ ] Search, filters, color rules, previews, views and columns work.
- [ ] Supported external/network volumes can be browsed.
- [ ] Directory exports and printing function correctly.
- [ ] Settings persist; dark/light appearance and keyboard navigation work.
- [ ] Automated tests pass or actual failures/skips are documented.
- [ ] Release build succeeds on a supported Mac.
- [ ] `dist/QDir.app` exists and has been verified.
- [ ] `dist/QDir.dmg` and checksums exist when packaging is supported.
- [ ] Feature-parity matrix accurately records all remaining differences.
- [ ] User/developer docs and known limitations are complete.

## 30. Deliverables

Complete Swift source, buildable Xcode project, native `.app`, `.dmg`, checksums, automated tests, build/test/package scripts, original app icon, README, AGENTS.md, user guide, architecture, requirements, plan, task tracker, parity matrix, test/benchmark report, known limitations, changelog, license and third-party notices. Include exact paths to actual generated artifacts and instructions to launch/rebuild.

## 31. Autonomous development instructions

Work directly in the current project directory. Actually create, modify, compile, test and package the application rather than just explaining how to do so. Use this loop:

1. Read the next requirement and existing code.
2. Implement the functionality.
3. Compile the project.
4. Run relevant tests and inspect actual results.
5. Fix defects and re-run tests.
6. Update `docs/TASKS.md` and `docs/FEATURE_PARITY.md`.
7. Continue to the next requirement.

Do not leave fake implementations, nonfunctional buttons, placeholder screens or mock filesystem operations in the release build. Make reasonable routine engineering decisions and document them. Obtain explicit approval before modifying files outside the workspace, installing system-wide dependencies, performing destructive operations on real user files, or changing system settings. Do not request unnecessary privileges. If blocked, record the actual reason and continue independent work. Preserve continuity through AGENTS.md, task tracking and small reviewable changes. Do not reset or overwrite existing user work.

At completion report implemented features, project structure, actual build/test results, verified coverage, benchmark results, limitations, exact artifact paths and launch/rebuild instructions. Begin now with environment inspection and project planning, then proceed to implementation.

---

# How to use this prompt on a Mac

Create a dedicated directory:

```bash
mkdir -p ~/Developer/QDir
cd ~/Developer/QDir
```

Check the local environment:

```bash
xcodebuild -version
swift --version
xcode-select -p
uname -m
```

Open the project directory in Codex and provide the master prompt above, or copy this Markdown file into the workspace and instruct Codex to read it and execute the master prompt. After Codex has created the corresponding scripts and artifacts:

```bash
./scripts/build.sh
./scripts/test.sh
./scripts/package.sh
open dist/QDir.app
```

These commands are intended for the resulting project, not a claim that a QDir build already exists.

# Continuation prompt for subsequent Codex sessions

Continue developing the QDir macOS application in the current workspace.

Read AGENTS.md, README.md, docs/TASKS.md, docs/PROJECT_PLAN.md, docs/REQUIREMENTS.md, docs/ARCHITECTURE.md and docs/FEATURE_PARITY.md (or their equivalents). Inspect existing code, Git changes, build results and test results. Identify the highest-priority incomplete requirement and verify any relevant prior assumptions.

Do not recreate the project or overwrite working implementations. Implement the next incomplete feature, compile, run relevant tests, fix defects and update the development documentation. Continue toward the acceptance criteria or until a genuine platform/environment blocker prevents further progress. Prioritize data integrity, functional completeness, native behavior, performance, accessibility and maintainability. Perform the implementation directly rather than stopping at recommendations. Report actual verification and unresolved limitations.

---

**Scope note:** Exact Windows-to-macOS parity cannot be guaranteed because Windows Shell functionality, filesystem semantics, integration points, archive support and security models differ. macOS 14+, SwiftUI/AppKit, universal builds and the proposed interface are engineering defaults selected for this specification. Confirm the actual supported operating systems, official feature inventory and packaging constraints during Phase 0. This document contains a development prompt and roadmap; it does not contain a built application.
