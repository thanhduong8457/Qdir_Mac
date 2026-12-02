import QuickLook
import SwiftUI
import UniformTypeIdentifiers

struct Explorer: View {
    @ObservedObject var desk: Desk
    let index: Int
    @State var raw = [Entry]()
    @State var items = [Entry]()
    @State var selection = Set<URL>()
    @State var searching = false
    @State var editingRules = false
    @State var embedded = false
    @State var editBreadcrumb = false
    @State var address = ""
    @State var error = ""
    @State var recursive = false
    @State var preview: URL?
    @State var previewItems = [URL]()
    @State var watcher: DirectoryWatcher?
    @State var change = 0
    @State var listRevision = 0
    @State var generation = 0
    @State var loadedPath = ""
    @State var pathFocusRequest = 0
    @State var pathEditing = false
    @AppStorage("iconScale") var iconScale = 1.0
    @AppStorage("monitor") var monitor = true
    @AppStorage("hidden") var hidden = false
    @AppStorage("breadcrumbs") var breadcrumbs = false
    @AppStorage("foldersFirst") var foldersFirst = true
    @AppStorage("fontSize") var fontSize = 12.0
    @AppStorage("rowHeight") var rowHeight = 22.0
    @AppStorage("status") var showStatus = true
    @AppStorage("accent") var accent = "Blue"
    var pane: Pane { desk.state.panes[index] }
    var tab: Tab { pane.tab }
    var folder: URL { URL(fileURLWithPath: tab.path) }
    func activate() { if desk.state.active != index { desk.state.active = index } }
    func labelButton(_ label: String, _ icon: String, _ run: @escaping () -> Void) -> some View {
        Button {
            activate()
            run()
        } label: {
            Image(systemName: icon)
        }.buttonStyle(.borderless).help(label).accessibilityLabel(label)
    }
    var body: some View {
        VStack(spacing: 0) {
            tabs
            Divider()
            HStack(spacing: 6) {
                labelButton("Back", "chevron.left") { history(-1) }.disabled(tab.index == 0 || tab.locked)
                    .contextMenu { historyMenu }
                labelButton("Forward", "chevron.right") { history(1) }.disabled(
                    tab.index + 1 >= tab.history.count || tab.locked
                ).contextMenu { historyMenu }
                labelButton("Parent", "arrow.up") {
                    desk.navigate(folder.deletingLastPathComponent().path, pane: index)
                }
                if breadcrumbs && !editBreadcrumb {
                    ScrollView(.horizontal) {
                        HStack(spacing: 2) {
                            ForEach(Array(folder.pathComponents.enumerated()), id: \.offset) { i, part in
                                Button(part) {
                                    desk.navigate(
                                        NSString.path(
                                            withComponents: Array(folder.pathComponents.prefix(i + 1))),
                                        pane: index)
                                }.buttonStyle(.borderless)
                            }
                        }
                    }
                    labelButton("Edit Path", "pencil") { editAddress() }
                } else {
                    PathField(
                        text: $address, focusRequest: pathFocusRequest,
                        onFocus: {
                            activate()
                            pathEditing = true
                        },
                        onBlur: { pathEditing = false },
                        onSubmit: { entered in
                            if desk.submitAddress(entered, pane: index) { address = tab.path }
                            editBreadcrumb = false
                        },
                        onTab: { partial in
                            Task {
                                let result = await Task.detached { () -> String? in
                                    let path = (partial as NSString).expandingTildeInPath
                                    guard path.hasPrefix("/") else { return nil }
                                    var completion: NSString?
                                    _ = (path as NSString).completePath(
                                        into: &completion, caseSensitive: false, matchesInto: nil,
                                        filterTypes: nil)
                                    return completion as String?
                                }.value
                                if address == partial, let result { address = result }
                            }
                        }
                    ).frame(height: 24).accessibilityIdentifier("path-\(index)")
                }
                labelButton("Refresh Pane", "arrow.clockwise") { change += 1 }
                    .accessibilityIdentifier("refresh-\(index)")
                options
            }.padding(.horizontal, 7).padding(.vertical, 4)
            Divider()
            HSplitView {
                if desk.state.tree == .locations { quickLocations }
                if desk.state.tree == .individual {
                    FolderTree(desk: desk, pane: index).frame(minWidth: 80, idealWidth: 130)
                }
                browser.frame(minWidth: 80, maxWidth: .infinity, maxHeight: .infinity)
                if embedded { EmbeddedPreview(url: selectedURLs.first).frame(minWidth: 90, idealWidth: 180) }
            }
            if showStatus {
                Divider()
                HStack {
                    Text(items.count == 1 ? "1 item" : "\(items.count) items")
                    if !selection.isEmpty { Text("· \(selection.count) selected") }
                    Spacer()
                    if !tab.filter.isEmpty {
                        Image(systemName: "line.3.horizontal.decrease").help(tab.filter)
                    }
                }.font(.caption).foregroundStyle(.secondary).padding(.horizontal, 8).frame(height: 22)
                    .background(Color(nsColor: .windowBackgroundColor))
                    .accessibilityElement(children: .combine).accessibilityIdentifier("count-\(index)")
                    .accessibilityValue("\(selection.count)/\(items.count)")
            }
        }
        .background(Color(nsColor: .textBackgroundColor))
        .clipShape(RoundedRectangle(cornerRadius: 5))
        .overlay(
            RoundedRectangle(cornerRadius: 5).strokeBorder(
                desk.state.active == index
                    ? Color(nsColor: palette[accent] ?? .controlAccentColor) : Color.secondary.opacity(0.35),
                lineWidth: desk.state.active == index ? 2 : 1
            ).allowsHitTesting(false)
        )
        .accessibilityElement(children: .contain).accessibilityIdentifier("pane-\(index)")
        .task(
            id: LoadKey(
                path: tab.path, id: tab.id, hidden: hidden, recursive: recursive,
                change: change, monitor: monitor, columns: Set(tab.columns))
        ) { await load() }
        .task(id: FilterKey(tab: tab, version: generation, foldersFirst: foldersFirst)) { await filter() }
        .onReceive(desk.commands) { name in if desk.state.active == index { action(name) } }
        .onReceive(desk.changedFolders) { changed in
            if changed.standardizedFileURL == folder.standardizedFileURL { change += 1 }
        }
        .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) {
            _ in
            change += 1
        }
        .sheet(isPresented: $editingRules) { ColorRules(desk: desk) }
        .sheet(isPresented: $searching) {
            SearchSheet(root: folder, hidden: hidden) { u in
                desk.navigate(u.deletingLastPathComponent().path, pane: index)
                desk.selections[tab.id] = [u]
            }
        }
        .quickLookPreview($preview, in: previewItems)
    }
    @ViewBuilder var browser: some View {
        if !error.isEmpty {
            ScrollView { Text(error).foregroundStyle(.secondary).padding() }.frame(
                maxWidth: .infinity, maxHeight: .infinity)
        } else if tab.display == .details || tab.display == .compact {
            FileTable(
                items: items, columns: ["Name"] + (tab.display == .details ? tab.columns : []),
                chosen: selection, rowHeight: tab.display == .compact ? 17 : rowHeight, fontSize: fontSize,
                colors: desk.state.colors, rules: desk.state.rules ?? [], folder: folder,
                revision: listRevision, tabID: tab.id, widths: tab.widths ?? [:],
                columnChange: { order, widths in
                    if tab.display == .details {
                        desk.state.panes[index].tab.columns = order
                        desk.state.panes[index].tab.widths = widths
                    }
                }, position: { desk.scrollOffsets[tab.id] ?? 0 },
                savePosition: { desk.scrollOffsets[tab.id] = $0 }, selection: setSelection,
                activate: activate, action: action, menuAction: performMenuAction,
                trash: { desk.transfer(.trash, $0, into: folder) },
                dropped: { urls, target, move in desk.transfer(move ? .move : .copy, urls, into: target) },
                sort: { column in
                    if let order = Order(rawValue: column.lowercased()) {
                        if tab.order == order { desk.state.panes[index].tab.descending.toggle() }
                        desk.state.panes[index].tab.order = order
                    }
                })
        } else {
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: tab.display.width * iconScale))]) {
                    ForEach(items) { item in
                        VStack {
                            Thumbnail(item: item, size: tab.display.width * iconScale * 0.55)
                            Text(item.name).lineLimit(2).font(.system(size: fontSize))
                        }.padding(4).background(
                            selection.contains(item.url) ? Color.accentColor.opacity(0.3) : .clear
                        )
                        .onTapGesture(count: 2) { open(item.url) }.onTapGesture {
                            activate()
                            var next = NSEvent.modifierFlags.contains(.command) ? selection : []
                            if next.contains(item.url) {
                                next.remove(item.url)
                            } else {
                                next.insert(item.url)
                            }
                            setSelection(next)
                        }.onDrag { NSItemProvider(object: item.url as NSURL) }
                        .contextMenu {
                            fileContextMenu(item)
                        }
                    }
                }
            }.accessibilityIdentifier("browser-\(index)-\(tab.display.rawValue)")
                .contextMenu { fileContextMenu(nil) }.dropDestination(for: URL.self) { urls, _ in
                    desk.transfer(.copy, urls.filter(\.isFileURL), into: folder)
                    return !urls.isEmpty
                }
        }
    }
    @ViewBuilder private func fileContextMenu(_ item: Entry?) -> some View {
        let target: ExplorerMenuTarget =
            item.map { $0.directory && !$0.package ? .folder : .file } ?? .background
        ForEach(target.groups, id: \.self) { group in
            Section {
                ForEach(group, id: \.self) { title in
                    Button(title) {
                        activate()
                        if let item, !selection.contains(item.url) { setSelection([item.url]) }
                        performMenuAction(title, item?.url ?? folder)
                    }
                }
            }
        }
    }
    private func performMenuAction(_ title: String, _ target: URL?) {
        switch title {
        case Desk.terminalMenuTitle: desk.openInTerminal(folder)
        case Desk.codeMenuTitle: if let target { desk.openInCode(target) }
        case "Open in New Tab": if let target { desk.newTab(index, path: target.path) }
        default: action(title)
        }
    }
    private func codeButton(_ url: URL) -> some View {
        Button(Desk.codeMenuTitle) {
            activate()
            desk.openInCode(url)
        }
    }
    private var quickLocations: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 2) {
                ForEach(["Home", "Desktop", "Documents", "Downloads", "Volumes"], id: \.self) { name in
                    let home = FileManager.default.homeDirectoryForCurrentUser
                    let url =
                        name == "Home"
                        ? home
                        : name == "Volumes"
                            ? URL(fileURLWithPath: "/Volumes") : home.appendingPathComponent(name)
                    Button {
                        activate()
                        desk.navigate(url.path, pane: index)
                    } label: {
                        Text(name).font(.caption).lineLimit(1).frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.horizontal, 8).padding(.vertical, 3).contentShape(Rectangle())
                    }.buttonStyle(.plain).background(
                        tab.path == url.path ? Color.accentColor.opacity(0.12) : .clear
                    ).contextMenu { codeButton(url) }
                }
            }.padding(.vertical, 4)
        }.frame(minWidth: 72, idealWidth: 96, maxWidth: 126).background(
            Color(nsColor: .windowBackgroundColor))
    }
    var tabs: some View {
        HStack(spacing: 4) {

            ScrollView(.horizontal) {
                HStack(spacing: 3) {
                    ForEach(Array(pane.tabs.enumerated()), id: \.element.id) { i, t in
                        HStack(spacing: 3) {
                            Button {
                                activate()
                                desk.state.panes[index].active = i
                            } label: {
                                HStack(spacing: 2) {
                                    if t.pinned || t.locked { Image(systemName: t.locked ? "lock" : "pin") }
                                    Text(
                                        t.title.isEmpty
                                            ? URL(fileURLWithPath: t.path).lastPathComponent : t.title
                                    ).lineLimit(1)
                                }.padding(.leading, 6).padding(.vertical, 3)
                            }.buttonStyle(.plain)
                            if !t.pinned {
                                labelButton("Close Tab", "xmark") { desk.state.panes[index].close(t.id) }
                                    .font(.system(size: 9))
                            }
                        }.padding(.trailing, 6).background(
                            i == pane.active ? Color(nsColor: .textBackgroundColor) : .clear,
                            in: RoundedRectangle(cornerRadius: 3)
                        )
                        .contextMenu { tabMenu(t) }
                        .dropDestination(for: URL.self) { urls, _ in
                            let dest = URL(fileURLWithPath: t.path)
                            desk.transfer(
                                DropIntent.move(
                                    urls, into: dest, option: NSEvent.modifierFlags.contains(.option))
                                    ? .move : .copy, urls, into: dest)
                            return !urls.isEmpty
                        }
                        .draggable(t.id.uuidString).dropDestination(for: String.self) { ids, _ in
                            guard let s = ids.first, let id = UUID(uuidString: s) else { return false }
                            desk.moveTab(id, to: index, before: t.id)
                            return true
                        }
                    }
                }
            }
            labelButton("New Tab", "plus") { desk.newTab(index) }
                .dropDestination(for: String.self) { ids, _ in
                    guard let s = ids.first, let id = UUID(uuidString: s) else { return false }
                    desk.moveTab(id, to: index, before: nil)
                    return true
                }
            labelButton("Maximize or Restore", "arrow.up.left.and.arrow.down.right") {
                desk.maximized.toggle()
            }
        }.font(.caption).padding(.horizontal, 6).frame(height: 27).background(
            Color(nsColor: .windowBackgroundColor))
    }
    @ViewBuilder func tabMenu(_ t: Tab) -> some View {
        if let i = pane.tabs.firstIndex(where: { $0.id == t.id }) {
            Button("Duplicate Tab") { desk.state.panes[index].add(t) }
            Button("Rename Tab…") {
                if let s = prompt("Tab name", value: t.title) { desk.state.panes[index].tabs[i].title = s }
            }
            Button(t.pinned ? "Unpin" : "Pin") { desk.state.panes[index].tabs[i].pinned.toggle() }
            Button(t.locked ? "Unlock" : "Lock Location") { desk.state.panes[index].tabs[i].locked.toggle() }
            Divider()
            Button("Close Tab") { desk.state.panes[index].close(t.id) }.disabled(t.pinned)
            ForEach(["Other Tabs", "Tabs to Left", "Tabs to Right"], id: \.self) { mode in
                Button("Close " + mode) {
                    let closing = pane.tabs.enumerated().filter { j, _ in
                        mode == "Other Tabs" ? j != i : mode == "Tabs to Left" ? j < i : j > i
                    }
                    for (_, v) in closing { desk.state.panes[index].close(v.id) }
                }
            }
            Button("Reopen Closed Tab") { desk.reopen(index) }.disabled(pane.closed.isEmpty)
        }
    }
    var options: some View {
        Menu {
            Menu("View") {
                ForEach(Display.allCases, id: \.self) { mode in
                    Button {
                        desk.state.panes[index].tab.display = mode
                    } label: {
                        if tab.display == mode {
                            Label(mode.rawValue.capitalized, systemImage: "checkmark")
                        } else {
                            Text(mode.rawValue.capitalized)
                        }
                    }
                }
            }
            Picker("Sort By", selection: $desk.state.panes[index].tab.order) {
                ForEach(Order.allCases, id: \.self) { Text($0.rawValue.capitalized) }
            }
            Toggle("Descending", isOn: $desk.state.panes[index].tab.descending)
            Menu("Columns") {
                ForEach(Reports.optionalColumns, id: \.self) { c in
                    Toggle(
                        c,
                        isOn: Binding(
                            get: { tab.columns.contains(c) },
                            set: { on in
                                if on {
                                    desk.state.panes[index].tab.columns.append(c)
                                } else {
                                    desk.state.panes[index].tab.columns.removeAll { $0 == c }
                                }
                            }))
                }
            }
            Button("Find with Spotlight…") { searching = true }
            Toggle("Embedded Preview", isOn: $embedded)
            Toggle("Search Subfolders", isOn: $recursive)
            Button("Refresh") { change += 1 }
            Button("New Folder…") { desk.create(true, in: folder) }
            Button("New File…") { desk.create(false, in: folder) }
            Button(Desk.terminalMenuTitle) { desk.openInTerminal(folder) }
            Button(Desk.codeMenuTitle) { desk.openInCode(folder) }
            Menu("More File Actions") {
                ForEach(
                    [
                        "Set QDir Default App…", "Quick Look", "Show Package Contents", "Information",
                        "Folder Size", "Rename", "Batch Rename…", "List ZIP Contents", "Edit Finder Tags…",
                        "Copy Relative Path", "Create Symbolic Link", "Create Alias",
                    ], id: \.self
                ) { title in
                    Button(title) {
                        activate()
                        action(title)
                    }
                }
            }.disabled(selection.isEmpty)
            Menu("Selection") {
                ForEach(
                    [
                        "Select All", "Select by Pattern…", "Invert Selection", "Mark Selection",
                        "Recall Marks", "Clear Marks",
                    ], id: \.self
                ) { key in Button(key) { action(key) } }
            }
            ForEach(
                ["Copy to Pane", "Move to Pane", "Compare with Pane", "Compare File Contents with Pane"],
                id: \.self
            ) { cmd in
                Menu(cmd) {
                    ForEach(0..<desk.state.layout.count, id: \.self) { i in
                        if i != index {
                            Button(cmd + " " + String(i + 1)) {
                                let target = URL(fileURLWithPath: desk.state.panes[i].tab.path)
                                if cmd.hasPrefix("Compare") {
                                    compare(target, hash: cmd.contains("Contents"))
                                } else {
                                    desk.transfer(
                                        cmd.hasPrefix("Move") ? .move : .copy, selectedURLs, into: target)
                                }
                            }.accessibilityIdentifier("destination-\(cmd)-\(index)-\(i)")
                        }
                    }
                }
            }
            Menu("Export Listing") {
                ForEach(
                    ReportFormat.allCases.filter { $0 != .xls || Spreadsheet.legacyConverter != nil },
                    id: \.self
                ) { f in Button(f.rawValue.uppercased()) { export(f) } }
            }
            Button("Print Listing…") { printListing() }
            Button("Edit Color Rules…") { editingRules = true }
            Button("Color Files by Extension…") {
                if let ext = prompt("Filename extension", value: selection.first?.pathExtension ?? ""),
                    let color = prompt("Color: Red, Blue, Green, Orange or Purple", value: "Blue"),
                    palette[color] != nil
                {
                    desk.state.colors[ext.lowercased()] = color
                }
            }
        } label: {
            Image(systemName: "ellipsis.circle")
        }.menuStyle(.borderlessButton).fixedSize().help("Pane Options").accessibilityIdentifier(
            "options-\(index)")
    }
    func editAddress() {
        activate()
        editBreadcrumb = true
        pathFocusRequest += 1
    }
    func setSelection(_ next: Set<URL>) {
        selection = next
        desk.selections[tab.id] = next
    }
    @ViewBuilder var historyMenu: some View {
        ForEach(Array(tab.history.enumerated()), id: \.offset) { i, path in
            Button(path) { if !tab.locked { desk.state.panes[index].tab.index = i } }
        }
    }
    func history(_ delta: Int) {
        let n = tab.index + delta
        if !tab.locked && tab.history.indices.contains(n) { desk.state.panes[index].tab.index = n }
    }
    func load() async {
        let path = folder
        let includeHidden = hidden
        let deep = recursive
        let columns = Set(tab.columns).intersection(["Created", "Accessed", "Owner", "Permissions", "Tags"])
        watcher = nil
        if !pathEditing { address = path.path }
        error = ""
        if loadedPath != path.path {
            items = []
            raw = []
            listRevision += 1
        }
        generation += 1
        selection = desk.selections[tab.id] ?? []
        let work = Task.detached(priority: .userInitiated) {
            try Browser().entries(path, hidden: includeHidden, recursive: deep, columns: columns)
        }
        do {
            let result = try await withTaskCancellationHandler(
                operation: { try await work.value }, onCancel: { work.cancel() })
            try Task.checkCancellation()
            raw = result
            loadedPath = path.path
            generation += 1
            if monitor { watcher = DirectoryWatcher(path) { change += 1 } }
        } catch {
            if !Task.isCancelled {
                raw = []
                items = []
                setSelection([])
                listRevision += 1
                loadedPath = ""
                self.error = error.localizedDescription
            }
        }
    }
    func filter() async {
        let source = raw
        let query = tab
        let first = foldersFirst
        do {
            if !query.filter.isEmpty { try await Task.sleep(for: .milliseconds(160)) }
            let result = try await Task.detached {
                try Browser.visible(source, tab: query, foldersFirst: first)
            }.value
            try Task.checkCancellation()
            items = result
            listRevision += 1
            if !raw.isEmpty { error = "" }
        } catch { if !Task.isCancelled { self.error = error.localizedDescription } }
    }
}
private struct LoadKey: Equatable {
    var path: String, id: UUID, hidden: Bool, recursive: Bool, change: Int, monitor: Bool,
        columns: Set<String>
}
private struct FilterKey: Equatable { var tab: Tab, version: Int, foldersFirst: Bool }
