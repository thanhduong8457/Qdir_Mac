import AppKit
import Combine
import SwiftUI
import UniformTypeIdentifiers

@MainActor
final class Desk: ObservableObject {
    var tabStripFrames = [Int: CGRect]()
    var tabFrames = [Int: [UUID: CGRect]]()
    @Published var state = Workspace()
    @Published var maximized = false
    @Published var notice = ""
    @Published var progress = ""
    let changedFolders = PassthroughSubject<URL, Never>()
    let commands = PassthroughSubject<String, Never>()
    var selections = [UUID: Set<URL>]()
    var scrollOffsets = [UUID: CGFloat]()
    private var transferID: UUID?
    var marks = [UUID: Set<URL>]()
    @Published var events = [String]()
    private var waiting: [(Action, [URL], URL, String?)] = []
    @Published private(set) var waitingCount = 0
    func cancelPending() {
        waiting.removeAll()
        waitingCount = 0
        job?.cancel()
    }
    private func finishJob() {
        job = nil
        transferID = nil
        progress = ""
        guard !waiting.isEmpty else { return }
        let next = waiting.removeFirst()
        waitingCount = waiting.count
        transfer(next.0, next.1, into: next.2, name: next.3)
    }
    private(set) var job: Task<Void, Never>?
    @Published private(set) var undoMoves = [Relocation]()
    @Published private(set) var redoMoves = [Relocation]()
    func reverseMove(redo: Bool) {
        guard job == nil, let move = (redo ? redoMoves : undoMoves).last else { return }
        job = Task {
            defer { finishJob() }
            do {
                let reverse = try await Task.detached { try move.reverse() }.value
                changedFolders.send(move.current.deletingLastPathComponent())
                changedFolders.send(move.previous.deletingLastPathComponent())
                if redo {
                    redoMoves.removeLast()
                    undoMoves.append(reverse)
                } else {
                    undoMoves.removeLast()
                    redoMoves.append(reverse)
                }
            } catch { notice = error.localizedDescription }
        }
    }
    let operations: FileOperationService
    init(operations: FileOperationService = FileOperationService()) {
        self.operations = operations
        state.layout = Layout(rawValue: UserDefaults.standard.string(forKey: "defaultLayout") ?? "") ?? .quad
        if let initial = UserDefaults.standard.string(forKey: "defaultFolder"), initial.hasPrefix("/") {
            for i in state.panes.indices { state.panes[i].tab.history = [initial] }
        }
    }
    static let codeMenuTitle = "Open in Visual Studio Code"
    static let terminalMenuTitle = "Open in Terminal"

    func openInTerminal(_ folder: URL) {
        if let window = NSApp.keyWindow { window.makeFirstResponder(window.contentView) }
        let workspace = NSWorkspace.shared
        guard let terminal = workspace.urlForApplication(withBundleIdentifier: "com.apple.Terminal") else {
            notice = "Terminal is unavailable. Check that Terminal.app is installed."
            return
        }
        workspace.open([folder], withApplicationAt: terminal, configuration: .init()) { _, error in
            if let error {
                Task { @MainActor in self.notice = "Could not open Terminal: \(error.localizedDescription)" }
            }
        }
    }

    func openInCode(_ folder: URL) {
        if let window = NSApp.keyWindow { window.makeFirstResponder(window.contentView) }
        let workspace = NSWorkspace.shared
        guard let editor = workspace.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") else {
            notice = "Install Visual Studio Code to open this folder."
            return
        }
        workspace.open([folder], withApplicationAt: editor, configuration: .init()) { _, error in
            if let error { Task { @MainActor in self.notice = error.localizedDescription } }
        }
    }

    func layout(_ layout: Layout) {
        maximized = false
        state.layout = layout
        state.active = min(state.active, layout.count - 1)
    }
    func newTab(_ pane: Int, path: String? = nil) {
        var tab = Tab()
        let preferred = UserDefaults.standard.string(forKey: "defaultFolder") ?? ""
        tab.history = [path ?? (preferred.hasPrefix("/") ? preferred : state.panes[pane].tab.path)]
        state.panes[pane].add(tab)
    }
    func navigate(_ path: String, pane: Int) {
        do {
            let url = try Browser.path(path)
            if state.panes[pane].tab.locked {
                newTab(pane, path: url.path)
            } else {
                state.panes[pane].tab.visit(url.path)
            }
        } catch { notice = error.localizedDescription }
    }
    func submitAddress(_ input: String, pane: Int) -> Bool {
        let folder = URL(fileURLWithPath: state.panes[pane].tab.path)
        switch input.trimmingCharacters(in: .whitespacesAndNewlines) {
        case "terminal":
            openInTerminal(folder)
        case "code .":
            openInCode(folder)
        default:
            navigate(input, pane: pane)
            return false
        }
        return true
    }
    func reopen(_ p: Int) {
        guard let tab = state.panes[p].closed.popLast() else { return }
        state.panes[p].tabs.append(tab)
        state.panes[p].active = state.panes[p].tabs.count - 1
    }
    func tabAnchor(in pane: Int, at x: CGFloat, excluding id: UUID) -> UUID? {
        state.panes[pane].tabs.first { tab in
            guard tab.id != id, let frame = tabFrames[pane]?[tab.id] else { return false }
            return x < frame.midX
        }?.id
    }
    func moveTab(_ id: UUID, to pane: Int, before anchor: UUID?) {
        guard let from = state.panes.firstIndex(where: { $0.tabs.contains { $0.id == id } }),
            let i = state.panes[from].tabs.firstIndex(where: { $0.id == id }), id != anchor
        else { return }
        if from == pane {
            let destination = anchor.flatMap { anchorID in
                state.panes[pane].tabs.firstIndex { $0.id == anchorID }
            }
            if destination == i + 1 || (anchor == nil && i == state.panes[pane].tabs.count - 1) {
                return
            }
        }
        let activeID = state.panes[from].tab.id
        let tab = state.panes[from].tabs.remove(at: i)
        if state.panes[from].tabs.isEmpty && from != pane { state.panes[from].tabs = [Tab()] }
        let pos = state.panes[pane].tabs.firstIndex { $0.id == anchor } ?? state.panes[pane].tabs.count
        state.panes[pane].tabs.insert(tab, at: pos)
        if from == pane {
            state.panes[pane].active = state.panes[pane].tabs.firstIndex { $0.id == activeID } ?? pos
        } else {
            state.panes[from].active =
                state.panes[from].tabs.firstIndex { $0.id == activeID }
                ?? min(i, state.panes[from].tabs.count - 1)
            state.panes[pane].active = pos
            state.active = pane
        }
    }
    func transfer(_ action: Action, _ urls: [URL], into folder: URL, name: String? = nil) {
        guard !urls.isEmpty else { return }
        if job != nil {
            waiting.append((action, urls, folder, name))
            waitingCount = waiting.count
            return
        }
        job = Task {
            defer { finishJob() }
            var failures = [String]()
            var allChoice: NSApplication.ModalResponse?
            for (i, url) in urls.enumerated() {
                if Task.isCancelled { break }
                progress = "\(i + 1) of \(urls.count) · \(url.lastPathComponent)"
                let token = UUID()
                transferID = token
                let itemLabel = progress
                var targetName = name
                var replaced: URL?
                do {
                    if [.copy, .move, .link, .alias].contains(action) {
                        let target = try FileOperationService.child(name ?? url.lastPathComponent, in: folder)
                        if FileOperationService.exists(target) {
                            let dialog = NSAlert()
                            dialog.messageText = "“\(target.lastPathComponent)” already exists."
                            for label in [
                                "Keep Both", "Skip", "Rename…", "Replace and Keep Backup", "Cancel",
                            ] { dialog.addButton(withTitle: label) }
                            dialog.showsSuppressionButton = urls.count > 1
                            dialog.suppressionButton?.title = "Apply to remaining conflicts"
                            let choice = allChoice ?? dialog.runModal()
                            if dialog.suppressionButton?.state == .on && choice != .alertThirdButtonReturn {
                                allChoice = choice
                            }
                            switch choice {
                            case .alertFirstButtonReturn:
                                targetName = FileOperationService.available(target).lastPathComponent
                            case .alertSecondButtonReturn: continue
                            case .alertThirdButtonReturn:
                                guard
                                    let entered = prompt("Destination name", value: target.lastPathComponent)
                                else { continue }
                                targetName = entered
                            case NSApplication.ModalResponse(rawValue: 1003): replaced = target
                            default: return
                            }
                        }
                    }
                    let result: URL?
                    if let replaced {
                        result = try await operations.replace(
                            action, source: url, destination: folder, existing: replaced)
                    } else {
                        result = try await operations.perform(
                            action, source: url, destination: folder, name: targetName
                        ) { [weak self] update in
                            Task { @MainActor in
                                if self?.transferID == token {
                                    self?.progress = itemLabel + " · " + update.description
                                }
                            }
                        }
                    }
                    if action == .move || action == .trash, let result,
                        let reverse = try? Relocation(current: result, previous: url)
                    {
                        undoMoves.append(reverse)
                        redoMoves.removeAll()
                    }
                    events.append("\(action) · \(url.lastPathComponent)")
                    changedFolders.send(url.deletingLastPathComponent())
                    if action != .trash && action != .delete { changedFolders.send(folder) }
                } catch { failures.append("\(url.lastPathComponent): \(error.localizedDescription)") }
            }
            if !failures.isEmpty { notice = failures.joined(separator: "\n") }
        }
    }
    func rename(_ plan: RenamePlan) {
        guard job == nil else {
            notice = "Wait for the current operation."
            return
        }
        job = Task {
            defer { finishJob() }
            var completed = 0
            do {
                for item in plan.items {
                    try Task.checkCancellation()
                    progress = "Renaming \(completed + 1) of \(plan.items.count)"
                    _ = try await operations.perform(
                        .move, source: item.source, destination: item.destination.deletingLastPathComponent(),
                        name: item.destination.lastPathComponent)
                    completed += 1
                    if let record = try? Relocation(current: item.destination, previous: item.source) {
                        undoMoves.append(record)
                        redoMoves.removeAll()
                    }
                    events.append("Rename · " + item.destination.lastPathComponent)
                    changedFolders.send(item.source.deletingLastPathComponent())
                    changedFolders.send(item.destination.deletingLastPathComponent())
                }
            } catch { notice = "Renamed \(completed) of \(plan.items.count). " + error.localizedDescription }
        }
    }
    func create(_ name: String, directory: Bool, in folder: URL, onCreated: @escaping () -> Void) {
        Task {
            do {
                try await operations.create(name, in: folder, directory: directory)
                onCreated()
                changedFolders.send(folder)
            } catch { notice = error.localizedDescription }
        }
    }
    func saveWorkspace() {
        let panel = NSSavePanel()
        panel.allowedContentTypes = [.qdirWorkspace]
        panel.nameFieldStringValue = "Workspace.qdirworkspace"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do { try JSONEncoder().encode(state).write(to: url, options: .atomic) } catch {
            notice = error.localizedDescription
        }
    }
    func loadWorkspace(_ url: URL) {
        do {
            guard url.isFileURL,
                (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max) <= 8_000_000
            else { throw Failure("Invalid workspace file.") }
            state = try Workspace.load(Data(contentsOf: url))
            maximized = false
        } catch { notice = error.localizedDescription }
    }
    func chooseWorkspace() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.qdirWorkspace]
        if panel.runModal() == .OK, let url = panel.url { loadWorkspace(url) }
    }
}
extension UTType { static let qdirWorkspace = UTType(exportedAs: "org.qdir.workspace", conformingTo: .json) }
@MainActor func prompt(_ title: String, value: String = "") -> String? {
    let alert = NSAlert()
    alert.messageText = title
    let input = NSTextField(string: value)
    input.frame.size = NSSize(width: 320, height: 24)
    alert.accessoryView = input
    alert.addButton(withTitle: "OK")
    alert.addButton(withTitle: "Cancel")
    alert.window.initialFirstResponder = input
    return alert.runModal() == .alertFirstButtonReturn ? input.stringValue : nil
}
