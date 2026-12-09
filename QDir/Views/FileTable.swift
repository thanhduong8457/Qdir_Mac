import AppKit
import SwiftUI

enum ExplorerMenuTarget {
    case background, folder, file

    @MainActor var groups: [[String]] {
        let create = ["New Folder…", "New File…"]
        if self == .background {
            return [create, [Desk.terminalMenuTitle, Desk.codeMenuTitle], ["Paste"]]
        }
        let open = self == .folder ? [Desk.codeMenuTitle, "Open in New Tab"] : ["Open With…"]
        return [
            create, open + ["Reveal in Finder"], ["Copy", "Cut", "Paste", "Duplicate"],
            ["Copy Path", "Copy Filename"], ["Trash", "Delete Permanently…"],
        ]
    }
}

final class BrowserTable: NSTableView {
    var dispatchAction: (String) -> Void = { _ in }
    var activate: () -> Void = {}
    var codeFolderForRow: (Int) -> URL? = { _ in nil }
    var menuAction: (String, URL?) -> Void = { _, _ in }
    override func mouseDown(with event: NSEvent) {
        super.mouseDown(with: event)
        activate()
    }
    override func menu(for event: NSEvent) -> NSMenu? {
        activate()
        let i = row(at: convert(event.locationInWindow, from: nil))
        if i >= 0 && !selectedRowIndexes.contains(i) {
            selectRowIndexes(IndexSet(integer: i), byExtendingSelection: false)
        }
        let result = NSMenu()
        let folder = codeFolderForRow(i)
        let target: ExplorerMenuTarget = i < 0 ? .background : (folder == nil ? .file : .folder)
        for group in target.groups {
            if !result.items.isEmpty { result.addItem(.separator()) }
            for title in group {
                let item = result.addItem(withTitle: title, action: #selector(invoke(_:)), keyEquivalent: "")
                item.target = self
                item.representedObject = folder
            }
        }
        return result
    }
    override func keyDown(with event: NSEvent) {
        let flags = event.modifierFlags.intersection(.deviceIndependentFlagsMask)
        if flags.contains(.command) {
            switch event.charactersIgnoringModifiers?.lowercased() {
            case "c":
                dispatchAction("Copy")
                return
            case "v":
                dispatchAction(flags.contains(.option) ? "Move Here" : "Paste")
                return
            case "x":
                dispatchAction("Cut")
                return
            case "a":
                selectAll(nil)
                return
            case "d":
                dispatchAction("Duplicate")
                return
            case "z":
                dispatchAction(flags.contains(.shift) ? "Redo" : "Undo")
                return
            case "i":
                dispatchAction("Information")
                return
            default: break
            }
            switch event.keyCode {
            case 51:
                dispatchAction("Trash")
                return
            case 125:
                dispatchAction("Open")
                return
            case 126:
                dispatchAction("Parent")
                return
            default: break
            }
        } else {
            if let shortcut = BrowserKeys.action(keyCode: Int(event.keyCode)) {
                dispatchAction(shortcut)
                return
            }
            switch event.keyCode {
            case 49:
                dispatchAction("Quick Look")
                return
            case 36:
                dispatchAction("Rename")
                return
            default: break
            }
        }
        super.keyDown(with: event)
    }
    @objc func invoke(_ sender: NSMenuItem) { menuAction(sender.title, sender.representedObject as? URL) }
    @objc func openItem() { dispatchAction("Open") }
}
struct FileTable: NSViewRepresentable {
    var items: [Entry], columns: [String], chosen: Set<URL>, rowHeight: Double, fontSize: Double,
        colors: [String: String]
    var rules: [ColorRule], folder: URL, revision: Int, tabID: UUID, widths: [String: Double]
    var inlineEdit: InlineNameEdit?, editName: String
    var editChanged: (UUID, String) -> Void, commitEdit: (UUID, String) -> Bool
    var cancelEdit: (UUID) -> Void
    var columnChange: ([String], [String: Double]) -> Void
    var position: () -> CGFloat, savePosition: (CGFloat) -> Void
    var selection: (Set<URL>) -> Void, activate: () -> Void, action: (String) -> Void
    var menuAction: (String, URL?) -> Void
    var trash: ([URL]) -> Void
    var dropped: ([URL], URL, Bool) -> Void, sort: (String) -> Void
    static func codeFolder(for row: Int, items: [Entry], folder: URL) -> URL? {
        if row == -1 { return folder }
        guard items.indices.contains(row), items[row].directory, !items[row].package else { return nil }
        return items[row].url
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasVerticalScroller = true
        scroll.hasHorizontalScroller = true
        scroll.autohidesScrollers = true
        let table = BrowserTable()
        table.style = .plain
        table.allowsMultipleSelection = true
        table.usesAlternatingRowBackgroundColors = true
        table.columnAutoresizingStyle = .lastColumnOnlyAutoresizingStyle
        table.delegate = context.coordinator
        table.dataSource = context.coordinator
        context.coordinator.table = table
        table.target = table
        table.doubleAction = #selector(BrowserTable.openItem)
        table.registerForDraggedTypes([.fileURL])
        table.setDraggingSourceOperationMask([.copy, .move], forLocal: true)
        table.setDraggingSourceOperationMask([.copy, .move, .delete], forLocal: false)
        scroll.documentView = table
        scroll.contentView.postsBoundsChangedNotifications = true
        NotificationCenter.default.addObserver(
            context.coordinator, selector: #selector(Coordinator.scrolled(_:)),
            name: NSView.boundsDidChangeNotification, object: scroll.contentView)
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let table = scroll.documentView as? BrowserTable else { return }
        let c = context.coordinator
        let reload =
            c.parent.revision != revision || c.parent.tabID != tabID || c.parent.colors != colors
            || c.parent.rules != rules || c.parent.fontSize != fontSize
            || c.parent.inlineEdit?.id != inlineEdit?.id
            || table.tableColumns.map(\.identifier.rawValue) != columns
        c.parent = self
        c.updating = true
        defer { c.updating = false }
        table.dispatchAction = action
        table.activate = activate
        table.menuAction = menuAction
        table.codeFolderForRow = { Self.codeFolder(for: $0, items: items, folder: folder) }
        table.rowHeight = rowHeight
        if table.tableColumns.map(\.identifier.rawValue) != columns {
            for col in table.tableColumns { table.removeTableColumn(col) }
            for name in columns {
                let col = NSTableColumn(identifier: .init(name))
                col.title = name == "Modified" ? "Date Modified" : name
                col.width = widths[name] ?? (name == "Name" ? 200 : 100)
                table.addTableColumn(col)
            }
        }
        if reload { table.reloadData() }
        let indexes =
            chosen.isEmpty ? IndexSet() : IndexSet(items.indices.filter { chosen.contains(items[$0].url) })
        if table.selectedRowIndexes != indexes {
            table.selectRowIndexes(indexes, byExtendingSelection: false)
            if c.restored == tabID, indexes.count == 1, let row = indexes.first {
                table.scrollRowToVisible(row)
            }
        }
        if !items.isEmpty && c.restored != tabID {
            let top = -(table.headerView?.frame.height ?? 0)
            scroll.contentView.scroll(to: NSPoint(x: 0, y: top + position()))
            scroll.reflectScrolledClipView(scroll.contentView)
            c.restored = tabID
        }
        if items.isEmpty { c.restored = nil }
        if c.editID != inlineEdit?.id {
            c.editID = inlineEdit?.id
            if let edit = inlineEdit {
                let row =
                    edit.source.flatMap { source in items.firstIndex { $0.url == source } }
                    ?? items.count
                DispatchQueue.main.async {
                    guard c.parent.inlineEdit?.id == edit.id, row < table.numberOfRows else { return }
                    table.scrollRowToVisible(row)
                    let cell =
                        table.view(atColumn: 0, row: row, makeIfNecessary: true)
                        as? NSTableCellView
                    if let field = cell?.textField {
                        table.window?.makeFirstResponder(field)
                        field.selectText(nil)
                    }
                }
            }
        }
    }
    final class Coordinator: NSObject, NSTableViewDelegate, NSTableViewDataSource, NSTextFieldDelegate {
        var parent: FileTable, updating = false
        weak var table: BrowserTable?
        var restored: UUID?
        var editID: UUID?
        @objc func scrolled(_ notification: Notification) {
            guard !updating, restored == parent.tabID, let clip = notification.object as? NSClipView else {
                return
            }
            let header = (clip.documentView as? NSTableView)?.headerView?.frame.height ?? 0
            parent.savePosition(max(0, clip.bounds.origin.y + header))
        }
        func tableViewColumnDidMove(_ notification: Notification) { saveColumns(notification) }
        func tableViewColumnDidResize(_ notification: Notification) { saveColumns(notification) }
        func tableView(
            _ tableView: NSTableView, shouldReorderColumn columnIndex: Int, toColumn newColumnIndex: Int
        ) -> Bool {
            columnIndex > 0 && newColumnIndex > 0
        }
        func saveColumns(_ notification: Notification) {
            guard !updating, let table = notification.object as? NSTableView else { return }
            let columns = table.tableColumns
            let names = columns.map(\.identifier.rawValue)
            guard names.first == "Name" else { return }
            var widths = [String: Double]()
            for column in columns { widths[column.identifier.rawValue] = Double(column.width) }
            guard let event = NSApp.currentEvent, [.leftMouseDragged, .leftMouseUp].contains(event.type)
            else { return }
            let id = parent.tabID
            DispatchQueue.main.async { [weak self] in
                guard let self, self.parent.tabID == id,
                    self.parent.widths != widths || self.parent.columns != names
                else { return }
                self.parent.columnChange(Array(names.dropFirst()), widths)
            }
        }
        init(_ parent: FileTable) { self.parent = parent }
        func numberOfRows(in tableView: NSTableView) -> Int {
            parent.items.count + (parent.inlineEdit?.source == nil && parent.inlineEdit != nil ? 1 : 0)
        }
        func tableView(_ tableView: NSTableView, viewFor column: NSTableColumn?, row: Int) -> NSView? {
            guard let column else { return nil }
            let name = column.identifier.rawValue
            let item = parent.items.indices.contains(row) ? parent.items[row] : nil
            guard item != nil || (row == parent.items.count && parent.inlineEdit?.source == nil)
            else { return nil }
            let container =
                tableView.makeView(withIdentifier: column.identifier, owner: nil) as? NSTableCellView
                ?? NSTableCellView()
            let cell = container.textField ?? NSTextField(labelWithString: "")
            if container.textField == nil {
                container.identifier = column.identifier
                cell.translatesAutoresizingMaskIntoConstraints = false
                container.addSubview(cell)
                container.textField = cell
                var leading = container.leadingAnchor
                if name == "Name" {
                    let icon = NSImageView()
                    icon.translatesAutoresizingMaskIntoConstraints = false
                    container.addSubview(icon)
                    container.imageView = icon
                    NSLayoutConstraint.activate([
                        icon.leadingAnchor.constraint(equalTo: leading),
                        icon.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                        icon.widthAnchor.constraint(equalToConstant: 16),
                        icon.heightAnchor.constraint(equalToConstant: 16),
                    ])
                    leading = icon.trailingAnchor
                }
                NSLayoutConstraint.activate([
                    cell.leadingAnchor.constraint(equalTo: leading, constant: name == "Name" ? 5 : 0),
                    cell.trailingAnchor.constraint(equalTo: container.trailingAnchor),
                    cell.centerYAnchor.constraint(equalTo: container.centerYAnchor),
                ])
            }
            if let icon = container.imageView {
                icon.image = NSImage(
                    systemSymbolName: (item?.directory ?? parent.inlineEdit?.directory ?? false)
                        ? "folder.fill" : "doc", accessibilityDescription: nil)
                icon.contentTintColor =
                    (item?.directory ?? parent.inlineEdit?.directory ?? false)
                    ? .systemYellow : .secondaryLabelColor
            }
            cell.lineBreakMode = .byTruncatingMiddle
            cell.font = .systemFont(ofSize: parent.fontSize)
            let editing =
                name == "Name" && parent.inlineEdit != nil
                && (item?.url == parent.inlineEdit?.source || item == nil)
            cell.isEditable = editing
            cell.isSelectable = editing
            cell.delegate = editing ? self : nil
            cell.identifier = editing ? .init("inline-name") : nil
            if editing {
                cell.stringValue = parent.editName
            } else if name == "Size", let item {
                cell.stringValue =
                    item.directory
                    ? "—" : ByteCountFormatter.string(fromByteCount: Int64(item.size), countStyle: .file)
            } else if let item {
                cell.stringValue = Reports.value(item, name)
            } else {
                cell.stringValue = ""
            }
            let rule = item.flatMap { item in parent.rules.first { $0.matches(item) } }
            cell.textColor =
                palette[rule?.foreground ?? ""] ?? palette[
                    parent.colors[item?.url.pathExtension.lowercased() ?? ""] ?? ""] ?? .labelColor
            cell.backgroundColor = palette[rule?.background ?? ""]?.withAlphaComponent(0.22)
            cell.drawsBackground = cell.backgroundColor != nil
            return container
        }
        func controlTextDidChange(_ notification: Notification) {
            guard let edit = parent.inlineEdit,
                let field = notification.object as? NSTextField
            else { return }
            parent.editChanged(edit.id, field.stringValue)
        }
        func control(_ control: NSControl, textView: NSTextView, doCommandBy command: Selector) -> Bool {
            guard let edit = parent.inlineEdit else { return false }
            if command == #selector(NSResponder.insertNewline(_:)) {
                if parent.commitEdit(edit.id, textView.string) {
                    table?.window?.makeFirstResponder(table)
                }
                return true
            }
            if command == #selector(NSResponder.cancelOperation(_:)) {
                parent.cancelEdit(edit.id)
                table?.window?.makeFirstResponder(table)
                return true
            }
            return false
        }
        func tableViewSelectionDidChange(_ notification: Notification) {
            guard !updating, let table = notification.object as? NSTableView else { return }
            parent.selection(
                Set(
                    table.selectedRowIndexes.compactMap {
                        parent.items.indices.contains($0) ? parent.items[$0].url : nil
                    }))
        }
        func tableView(_ tableView: NSTableView, didClick tableColumn: NSTableColumn) {
            parent.sort(tableColumn.identifier.rawValue)
        }
        func tableView(_ tableView: NSTableView, pasteboardWriterForRow row: Int) -> NSPasteboardWriting? {
            guard parent.items.indices.contains(row) else { return nil }
            return parent.items[row].url as NSURL
        }
        func tableView(
            _ tableView: NSTableView, draggingSession session: NSDraggingSession,
            endedAt screenPoint: NSPoint, operation: NSDragOperation
        ) {
            if operation == .delete {
                let urls =
                    session.draggingPasteboard.readObjects(
                        forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
                parent.trash(urls)
            }
        }
        func tableView(
            _ tableView: NSTableView, validateDrop info: NSDraggingInfo, proposedRow row: Int,
            proposedDropOperation op: NSTableView.DropOperation
        ) -> NSDragOperation {
            let hoveredRow = tableView.row(at: tableView.convert(info.draggingLocation, from: nil))
            let target = dropFolder(at: hoveredRow)
            let folder = target ?? parent.folder
            let urls = fileURLs(info)
            guard !urls.isEmpty, !DropIntent.isSameFolderDrop(urls, into: folder) else { return [] }
            tableView.setDropRow(target == nil ? -1 : hoveredRow, dropOperation: .on)
            return DropIntent.move(
                urls, into: folder, option: NSEvent.modifierFlags.contains(.option),
                allowed: info.draggingSourceOperationMask) ? .move : .copy
        }
        func fileURLs(_ info: NSDraggingInfo) -> [URL] {
            info.draggingPasteboard.readObjects(
                forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL] ?? []
        }
        func dropFolder(at row: Int) -> URL? {
            guard row >= 0 else { return nil }
            return FileTable.codeFolder(for: row, items: parent.items, folder: parent.folder)
        }
        func tableView(
            _ tableView: NSTableView, acceptDrop info: NSDraggingInfo, row: Int,
            dropOperation: NSTableView.DropOperation
        ) -> Bool {
            let urls = fileURLs(info)
            let folder = dropOperation == .on ? dropFolder(at: row) ?? parent.folder : parent.folder
            guard !DropIntent.isSameFolderDrop(urls, into: folder) else { return false }
            parent.dropped(
                urls, folder,
                DropIntent.move(
                    urls, into: folder, option: NSEvent.modifierFlags.contains(.option),
                    allowed: info.draggingSourceOperationMask))
            return !urls.isEmpty
        }
    }
}
let palette: [String: NSColor] = [
    "Red": .systemRed, "Blue": .systemBlue, "Green": .systemGreen, "Orange": .systemOrange,
    "Purple": .systemPurple,
]
