import SwiftUI
import UniformTypeIdentifiers

@main
struct QDirApp: App {
    var body: some Scene {
        WindowGroup("QDir — Quad Directory Explorer") { ContentView() }.defaultSize(width: 1150, height: 780)
            .commands { BrowserCommands() }
        Settings { Preferences() }
    }
}
struct BrowserCommands: Commands {
    @FocusedValue(\.desk) var desk
    var body: some Commands {
        CommandGroup(after: .newItem) {
            Button("New Tab") { if let desk { desk.newTab(desk.state.active) } }.keyboardShortcut("t")
            Button("Close Tab") {
                if let desk {
                    let i = desk.state.active
                    desk.state.panes[i].close(desk.state.panes[i].tab.id)
                }
            }.keyboardShortcut("w")
            Button("Reopen Closed Tab") { if let desk { desk.reopen(desk.state.active) } }.keyboardShortcut(
                "t", modifiers: [.command, .shift])
            Button("New Folder…") { desk?.commands.send("New Folder") }.keyboardShortcut(
                "n", modifiers: [.command, .shift])
        }
        CommandMenu("Navigate") {
            ForEach(0..<4, id: \.self) { i in
                Button("Focus Pane \(i+1)") { desk?.state.active = i }.keyboardShortcut(
                    KeyEquivalent(Character(String(i + 1)))
                ).disabled(i >= (desk?.state.layout.count ?? 0))
            }
            Divider()
            Button("Edit Path") { desk?.commands.send("Edit Path") }.keyboardShortcut("l")
            Button("Go to Folder…") { desk?.commands.send("Edit Path") }.keyboardShortcut(
                "g", modifiers: [.command, .shift])
            Button("Back") { desk?.commands.send("Back") }.keyboardShortcut("[")
            Button("Forward") { desk?.commands.send("Forward") }.keyboardShortcut("]")
            Button("Filter") { desk?.commands.send("Search") }.keyboardShortcut("f")
            Button("Refresh") { desk?.commands.send("Refresh") }.keyboardShortcut("r")
            Menu("Favorite Shortcuts") {
                ForEach(0..<min(9, desk?.state.favorites.count ?? 0), id: \.self) { i in
                    Button(desk?.state.favorites[i] ?? "") {
                        if let desk { desk.navigate(desk.state.favorites[i], pane: desk.state.active) }
                    }.keyboardShortcut(
                        KeyEquivalent(Character(String(i + 1))), modifiers: [.control, .option])
                }
            }
            Button("Next Tab") { cycle(1) }.keyboardShortcut(.tab, modifiers: .control)
            Button("Previous Tab") { cycle(-1) }.keyboardShortcut(.tab, modifiers: [.control, .shift])
        }
    }
    func cycle(_ delta: Int) {
        guard let desk else { return }
        let i = desk.state.active
        let p = desk.state.panes[i]
        desk.state.panes[i].active = (p.active + delta + p.tabs.count) % p.tabs.count
    }
}
struct Preferences: View {
    @AppStorage("windowsKeys") var windowsKeys = false
    @State private var functionNumber = 2
    @State private var keyRevision = 0
    @State private var problem = ""
    @AppStorage("defaultLayout") var defaultLayout = Layout.quad.rawValue
    @AppStorage("monitor") var monitor = true
    @AppStorage("iconScale") var iconScale = 1.0
    @AppStorage("theme") var theme = "System"
    @AppStorage("restore") var restore = true
    @AppStorage("defaultFolder") var folder = ""
    @AppStorage("hidden") var hidden = false
    @AppStorage("breadcrumbs") var breadcrumbs = false
    @AppStorage("foldersFirst") var first = true
    @AppStorage("fontSize") var fontSize = 12.0
    @AppStorage("rowHeight") var height = 22.0
    @AppStorage("status") var status = true
    @AppStorage("accent") var accent = "Blue"
    var body: some View {
        Form {
            Section("General") {
                Picker("Startup layout", selection: $defaultLayout) {
                    ForEach(Layout.allCases, id: \.self) { Text($0.rawValue).tag($0.rawValue) }
                }
                Toggle("Restore workspace on launch", isOn: $restore)
                TextField("Default tab folder", text: $folder, prompt: Text("Current folder"))
                Toggle("Show hidden files", isOn: $hidden).accessibilityIdentifier("settings-hidden")
            }
            Section("Appearance") {
                Picker("Appearance", selection: $theme) {
                    ForEach(["System", "Light", "Dark"], id: \.self) { Text($0) }
                }
                Picker("Active pane", selection: $accent) {
                    ForEach(palette.keys.sorted(), id: \.self) { Text($0) }
                }
                Slider(value: $fontSize, in: 10...22, step: 1) { Text("Font size") }
                Slider(value: $iconScale, in: 0.5...2, step: 0.25) { Text("Icon scale") }
                Slider(value: $height, in: 17...42, step: 1) { Text("Row height") }
                Toggle("Show selection and item counts", isOn: $status)
            }
            Section("Navigation") {
                Toggle("Show breadcrumbs", isOn: $breadcrumbs)
                Toggle("Sort folders first", isOn: $first)
            }
            Section("Keyboard") {
                Toggle("Windows-style function keys", isOn: $windowsKeys)
                HStack {
                    Picker("Key", selection: $functionNumber) {
                        ForEach(2...9, id: \.self) { Text("F" + String($0)) }
                    }
                    let storage = "functionKey" + String(functionNumber)
                    Picker(
                        "Action",
                        selection: Binding(
                            get: { UserDefaults.standard.string(forKey: storage) ?? "Preset" },
                            set: { value in
                                if value == "Preset" {
                                    UserDefaults.standard.removeObject(forKey: storage)
                                } else {
                                    UserDefaults.standard.set(value, forKey: storage)
                                }
                                keyRevision += 1
                            })
                    ) {
                        ForEach(["Preset", "Disabled"] + BrowserKeys.actions, id: \.self) { Text($0) }
                    }.id(keyRevision)
                }
            }
            Section("Advanced") {
                Button("Clear QDir File Associations") {
                    UserDefaults.standard.removeObject(forKey: "associations")
                }
                Toggle("Monitor directories for changes", isOn: $monitor)
                HStack {
                    Button("Export Profile…") {
                        let panel = NSSavePanel()
                        panel.nameFieldStringValue = "QDir Settings.json"
                        if panel.runModal() == .OK, let url = panel.url {
                            do {
                                try JSONEncoder().encode(SettingsProfile(.standard)).write(
                                    to: url, options: .atomic)
                            } catch { problem = error.localizedDescription }
                        }
                    }
                    Button("Import Profile…") {
                        let panel = NSOpenPanel()
                        panel.allowedContentTypes = [.json]
                        if panel.runModal() == .OK, let url = panel.url {
                            do {
                                guard
                                    (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max)
                                        <= 64_000
                                else { throw Failure("Profile exceeds 64 KB.") }
                                try JSONDecoder().decode(SettingsProfile.self, from: Data(contentsOf: url))
                                    .apply(.standard)
                            } catch { problem = error.localizedDescription }
                        }
                    }
                }
            }
        }.formStyle(.grouped).frame(width: 470, height: 590)
            .alert(
                "Settings", isPresented: Binding(get: { !problem.isEmpty }, set: { if !$0 { problem = "" } })
            ) {
                Button("OK") {}
            } message: {
                Text(problem)
            }
    }
}
