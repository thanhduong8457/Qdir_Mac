# Workspace format v1

A .qdirworkspace document is a UTF-8 JSON object. The Finder type identifier is org.qdir.workspace and conforms to public.json. Workspace.load validates the version, size, layout, indices, tab identifiers, absolute history paths, column identifiers and split ratio bounds before replacing window state.

- version is 1. layout is the display name of a Layout case. active is the zero-based index of a visible pane.
- panes contains exactly four records even when fewer panes are visible. Each pane stores tabs, its active tab index, and closed tabs.
- A tab stores its UUID, ordered path history, history index, custom title, pinned and locked flags, query, display mode, sort key, direction and visible detail columns.
- tree selects hidden, shared or individual trees. favorites is an ordered array of paths. Optional favoriteGroups maps paths to category labels.
- colors maps filename extensions to system color names. Optional ratios maps a layout and binary branch path to its fractional division.
- Workspace documents store ordinary paths. Missing or unmounted directories produce pane-local errors. Opening a workspace does not execute file operations.
