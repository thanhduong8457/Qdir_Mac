# Architecture
Each window owns a workspace model. Four pane records contain tab histories and display preferences. Layouts select which records to display. Foundation services enumerate directories and perform mutations outside the main actor. The UI commits results only to the tab that requested them. Native AppKit panels provide file selection and printing. The direct-distribution build runs with the current user’s privileges under normal macOS privacy controls.

## Data boundaries

Workspace.load validates imported JSON before the window replaces its current model. PaneLayout renders a binary split tree and stores each divider fraction under its layout and branch path. Explorer owns cancellable enumeration, live directory observation and view selection. FileTable supplies a reusable native table, file pasteboard support and native multiple selection. QuickLookThumbnailing supplies images as grid cells appear.

FileOperationService serializes filesystem work. Staged copies commit with renamex_np and RENAME_EXCL. An explicit replacement first preserves the previous destination as a sibling backup. Relocation tracks identity, size and modification time for exclusive undo or redo. Cross-volume moves verify the committed copy, park the source under a temporary sibling name, reverify both trees, and then remove the parked item. A verification failure restores the source name when available. Reports encodes directory listings. Spreadsheet writes an OOXML package with literal string cells. No telemetry, credentials, auxiliary service or administration helper is used.

The local build is ad-hoc signed for direct distribution and has no App Sandbox entitlement. Normal process permissions, TCC and SIP apply. Security-scoped bookmarks would be required for a separately sandboxed distribution. [Workspace schema](WORKSPACE_FORMAT.md)
