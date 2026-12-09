# Using QDir

Click the address bar to select the entire address. Typing replaces that selection. The address stays in the bar without an expanded display below it. Enter `terminal` or `code .` to open the displayed folder in Terminal or Visual Studio Code. The pane options menu and empty-background context menu also offer Open in Terminal.

## Browse and arrange folders

Click a pane to activate it. Use the three toolbar buttons for a quad grid, two columns, or two rows. Open View for all twelve arrangements. Drag a divider to resize panes. Use the diagonal arrows next to a pane’s tabs to maximize and restore it. Use Favorites for Home, common folders, locally available iCloud Drive, Trash and mounted volumes. macOS may request access to a protected location.

Enter an absolute path or a path starting with ~ and press Return. Double-click a folder to enter it or a document to open its associated app. In Settings, enable breadcrumbs to navigate by path component. New workspaces show a compact locations list in each pane. Use Workspace → Directory Tree to switch to a shared tree, individual trees, or hidden sidebars.

Click the circular-arrow button beside a pane's path to refresh that pane. If its folder has been removed or its volume is unavailable, QDir clears the old listing and shows the directory error. Refresh again after the location returns.

Use the plus button or Command-T for a tab. The active tab has an accent highlight. Control-click a tab to duplicate, pin, lock, rename or close it. Drag a tab across another tab to change its order; nearby tabs slide while you drag. Drop on a pane’s plus button to place it last. A locked tab opens a new tab when you navigate. Control-Tab cycles tabs.

Control-click a folder and choose **Open in Visual Studio Code** to open that folder as a workspace. Control-click empty space in the file list or icon grid to open the pane’s current folder. This uses the installed VS Code app and works without the `code` terminal command.

## Work with a selection

In Details or Compact view, use Command-click or Shift-click for multiple items. Right-click an item or empty space and choose **New Folder…** or **New File…** to create it in that pane’s current directory. Enter the name in the temporary row; Return creates the item and Escape cancels. Select a file or folder and press Return, or choose Rename in the pane’s More File Actions menu, to edit its name in place. A conflicting name is rejected without replacing the existing item. Right-click a folder for Open in New Tab, or a file for Open With. Item menus also provide Finder, clipboard, duplicate, and deletion actions. The pane’s ellipsis menu offers **Open in Visual Studio Code** for the current folder even when its file list fills the pane. Its **View** menu selects Details, Compact, or an icon size; Preferences adjusts icon scale. Permanent deletion asks for confirmation. Use the pane’s ellipsis menu to create a file or folder, invert selection, or copy/move selected items to another pane. With the file list focused, Command-C, Command-X, Command-V and Command-Option-V work on file URLs. Option-drag requests a copy between QDir lists. Dropping an item onto open space in its own folder does nothing. Dragging from a Details or Compact list to the Dock Trash uses QDir’s Trash operation.

The Workspace menu shows the operation history and can reverse eligible moves or Trash actions in the current window. If the original name is occupied or the moved item has changed, reversal reports an error. Cancellation takes effect between items and before a staged copy is committed.

## Find, display and export

Type a name fragment, wildcard, or regular expression in Search files. The toolbar shows the active pane’s filter and restores each tab’s query when you switch. Examples include `*.swift`, `ext:txt`, `re:^IMG_[0-9]+`, `size:100..2048`, `type:folder`, `date:2026-01-01..` and `tag:Work`. Enable hidden files in Settings before using `hidden:true`. Enable Search Subfolders for recursive traversal. Turn it off to cancel the search.

Use the ellipsis menu for display modes, visible columns, sorting, extension colors, marking, comparison, exports and printing. Space in the file table opens Quick Look. An export includes the selected visible items, or all displayed items if the selection is empty. To include paths, enable the Path column. The system print dialog offers Save as PDF.

## Save your setup

Add a folder to Favorites from Favorites. Save Workspace writes a versioned JSON document with the .qdirworkspace extension. Open it from Finder or the Workspace menu. Enable Restore workspace in Settings to reopen the last configuration. Saved paths and favorites may disclose folder names when you share a workspace.

Find with Spotlight searches indexed filenames and falls back to cancellable folder traversal when the index returns no matches. Enable Embedded Preview for a preview beside the file list. The grid caches generated thumbnails and drops offscreen requests. Edit Color Rules can match names, extensions and kinds with wildcard patterns and set both text and background colors.

Manage Favorites assigns categories and lets you drag entries to reorder them. Choose Settings → Advanced to save and load portable JSON settings profiles. Use Favorites for SMB connection, capacity information and ejecting supported removable volumes. Control-click a ZIP to list its members, or choose Batch Rename to preview replacing text in selected filenames.

For an existing destination, Replace and Keep Backup preserves the previous item under a sibling name. Undo or redo covers eligible same-volume relocations. Cross-volume moves verify the copy before source removal. A mismatch reports an error and retains the data. Details shows folder size and item count after you request Folder Size.
