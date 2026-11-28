import AppKit
import SwiftUI

struct ContentView: View {
    @StateObject private var desk = Desk()
    private static let store = WorkspaceStore()
    @SceneStorage("workspace") private var session: Data?
    @AppStorage("restore") private var restore = true
    @AppStorage("theme") private var theme = "System"
    @State private var editingFavorites = false
    @State private var initialized = false
    var body: some View {
        VStack(spacing: 0) {
            HSplitView {
                if desk.state.tree == .shared {
                    FolderTree(desk: desk, pane: desk.state.active).frame(minWidth: 110, idealWidth: 170)
                }
                PaneLayout(desk: desk)
            }
            if !desk.progress.isEmpty {
                HStack {
                    ProgressView().controlSize(.small)
                    Text(desk.progress)
                    if desk.waitingCount > 0 { Text("\(desk.waitingCount) queued") }
                    Spacer()
                    Button("Cancel Queue") { desk.cancelPending() }
                }.padding(6)
            }
        }
        .frame(minWidth: 660, minHeight: 420)
        .toolbar {
            Menu("Layout", systemImage: "rectangle.split.2x2") {
                ForEach(Layout.allCases, id: \.self) { l in Button(l.rawValue) { desk.layout(l) } }
                Divider()
                Button(desk.maximized ? "Restore Layout" : "Maximize Active Pane") { desk.maximized.toggle() }
            }.accessibilityIdentifier("layout-menu")
            Menu("Locations", systemImage: "star") {
                ForEach(locations, id: \.self) { u in
                    Button(u.lastPathComponent.isEmpty ? "/" : u.path) {
                        desk.navigate(u.path, pane: desk.state.active)
                    }
                }
                Divider()
                Button("Connect to Server…") {
                    guard let text = prompt("SMB server address", value: "smb://"),
                        let url = URL(string: text),
                        url.scheme?.lowercased() == "smb", let host = url.host, !host.isEmpty,
                        url.user == nil, url.password == nil
                    else {
                        return
                    }
                    if !NSWorkspace.shared.open(url) {
                        desk.notice = "Finder could not open the server address."
                    }
                }
                Button("Volume Information") {
                    let u = URL(fileURLWithPath: desk.state.panes[desk.state.active].tab.path)
                    Task {
                        do {
                            desk.notice = try await Task.detached {
                                let values = try u.resourceValues(forKeys: [
                                    .volumeNameKey, .volumeAvailableCapacityKey, .volumeTotalCapacityKey,
                                ])
                                let bytes = ByteCountFormatter()
                                return (values.volumeName ?? "Volume") + "\n"
                                    + bytes.string(fromByteCount: Int64(values.volumeAvailableCapacity ?? 0))
                                    + " available of "
                                    + bytes.string(fromByteCount: Int64(values.volumeTotalCapacity ?? 0))
                            }.value
                        } catch { desk.notice = error.localizedDescription }
                    }
                }
                Button("Eject Current Removable Volume…") {
                    let u = URL(fileURLWithPath: desk.state.panes[desk.state.active].tab.path)
                    do {
                        let v = try u.resourceValues(forKeys: [.volumeURLKey, .volumeIsEjectableKey])
                        guard let volume = v.volume, v.volumeIsEjectable == true else {
                            desk.notice = "This volume cannot be ejected."
                            return
                        }
                        let alert = NSAlert()
                        alert.messageText = "Eject " + volume.lastPathComponent + "?"
                        alert.addButton(withTitle: "Cancel")
                        alert.addButton(withTitle: "Eject")
                        if alert.runModal() == .alertSecondButtonReturn {
                            try NSWorkspace.shared.unmountAndEjectDevice(at: volume)
                        }
                    } catch { desk.notice = error.localizedDescription }
                }
                Button("Add Current Folder to Favorites") {
                    let path = desk.state.panes[desk.state.active].tab.path
                    if !desk.state.favorites.contains(path) { desk.state.favorites.append(path) }
                }
                Menu("Recent Folders") {
                    let history = desk.state.panes[desk.state.active].tab.history.reversed()
                    ForEach(
                        Array(NSOrderedSet(array: Array(history)).array.prefix(20)).compactMap {
                            $0 as? String
                        }, id: \.self
                    ) { path in
                        Button(path) { desk.navigate(path, pane: desk.state.active) }
                    }
                }
                Button("Manage Favorites…") { editingFavorites = true }
                let groups = Dictionary(
                    grouping: desk.state.favorites, by: { desk.state.favoriteGroups?[$0] ?? "" })
                ForEach(groups.keys.sorted(), id: \.self) { group in
                    Section(group.isEmpty ? "Favorites" : group) {
                        ForEach(groups[group] ?? [], id: \.self) { p in
                            Button(p) { desk.navigate(p, pane: desk.state.active) }
                        }
                    }
                }
            }
            Menu("Workspace", systemImage: "square.stack.3d.up") {
                Button("Save Workspace…") { desk.saveWorkspace() }
                Button("Open Workspace…") { desk.chooseWorkspace() }
                Picker("Directory Tree", selection: $desk.state.tree) {
                    ForEach(TreeMode.allCases, id: \.self) { Text($0.rawValue.capitalized) }
                }
                Button("Undo Last Move or Trash") { desk.reverseMove(redo: false) }.disabled(
                    desk.undoMoves.isEmpty)
                Button("Redo Move") { desk.reverseMove(redo: true) }.disabled(desk.redoMoves.isEmpty)
                Button("Operation History") {
                    desk.notice =
                        desk.events.isEmpty
                        ? "No completed operations in this window." : desk.events.joined(separator: "\n")
                }
            }
        }
        .preferredColorScheme(theme == "Dark" ? .dark : theme == "Light" ? .light : nil)
        .task {
            guard !initialized else { return }
            defer { initialized = true }
            guard restore else { return }
            do {
                let startup: Data?
                if let session {
                    startup = session
                } else if let saved = try await Self.store.read() {
                    startup = saved
                } else {
                    startup = UserDefaults.standard.data(forKey: "lastWorkspace")
                }
                if let startup { desk.state = try Workspace.load(startup) }
            } catch { desk.notice = error.localizedDescription }
        }
        .onChange(of: desk.state) { _, w in
            guard initialized, restore, let data = try? JSONEncoder().encode(w) else { return }
            session = data
            Task {
                do { try await Self.store.write(data) } catch { desk.notice = error.localizedDescription }
            }
        }
        .sheet(isPresented: $editingFavorites) { FavoritesEditor(desk: desk) }
        .onOpenURL { desk.loadWorkspace($0) }
        .alert(
            "QDir", isPresented: Binding(get: { !desk.notice.isEmpty }, set: { if !$0 { desk.notice = "" } })
        ) {
            Button("OK") {}
        } message: {
            Text(desk.notice)
        }
        .focusedSceneValue(\.desk, desk)
    }
    private var locations: [URL] {
        let home = FileManager.default.homeDirectoryForCurrentUser
        return [home, URL(fileURLWithPath: "/"), URL(fileURLWithPath: "/Applications")]
            + [
                "Desktop", "Documents", "Downloads", "Pictures", "Music", "Movies", ".Trash",
                "Library/Mobile Documents/com~apple~CloudDocs",
            ].map { home.appendingPathComponent($0) }
            + (FileManager.default.mountedVolumeURLs(
                includingResourceValuesForKeys: nil, options: .skipHiddenVolumes) ?? []).filter {
                $0.path != "/"
            }
    }

}
private struct DeskKey: FocusedValueKey { typealias Value = Desk }
extension FocusedValues {
    var desk: Desk? {
        get { self[DeskKey.self] }
        set { self[DeskKey.self] = newValue }
    }
}
