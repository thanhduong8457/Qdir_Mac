import AppKit
import SwiftUI
import UniformTypeIdentifiers

extension Explorer {
    var selectedURLs: [URL] { items.lazy.map(\.url).filter(selection.contains) }
    private var cutType: NSPasteboard.PasteboardType { .init("org.quaddir.cut-files") }
    func open(_ url: URL) {
        do {
            var target = url
            if try url.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile == true {
                target = try URL(resolvingAliasFileAt: url, options: .withoutUI)
            }
            let v = try target.resolvingSymlinksInPath().resourceValues(forKeys: [
                .isDirectoryKey, .isPackageKey,
            ])
            if v.isDirectory == true && v.isPackage != true {
                desk.navigate(target.path, pane: index)
            } else if let associations = UserDefaults.standard.dictionary(forKey: "associations")
                as? [String: String],
                let bundle = associations[target.pathExtension.lowercased()],
                let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundle)
            {
                NSWorkspace.shared.open([target], withApplicationAt: app, configuration: .init()) {
                    _, error in
                    if let error { Task { @MainActor in desk.notice = error.localizedDescription } }
                }
            } else if !NSWorkspace.shared.open(target) {
                throw Failure("No application could open this item.")
            }
        } catch { desk.notice = error.localizedDescription }
    }
    func action(_ name: String) {
        let urls = selectedURLs
        let pb = NSPasteboard.general
        switch name {
        case "Undo", "Redo": desk.reverseMove(redo: name == "Redo")
        case "Edit Path": editAddress()
        case "Search": break  // The shared search field takes focus in ContentView.
        case "Refresh": change += 1
        case "Parent": desk.navigate(folder.deletingLastPathComponent().path, pane: index)
        case "Back": history(-1)
        case "Forward": history(1)
        case "New Folder", "New Folder…": desk.create(true, in: folder)
        case "New File…": desk.create(false, in: folder)
        case "Select by Pattern…":
            guard let pattern = prompt("Select matching displayed filenames", value: "*") else { return }
            var query = Tab()
            query.filter = pattern
            let candidates = items
            let id = tab.id
            Task {
                do {
                    let urls = try await Task.detached {
                        try Browser.visible(candidates, tab: query).map(\.url)
                    }.value
                    if tab.id == id { setSelection(Set(urls)) }
                } catch { desk.notice = error.localizedDescription }
            }
        case "Select All": setSelection(Set(items.map(\.url)))
        case "Invert Selection": setSelection(Set(items.map(\.url)).subtracting(selection))
        case "Mark Selection": desk.marks[tab.id, default: []].formUnion(selection)
        case "Recall Marks": setSelection(desk.marks[tab.id] ?? [])
        case "Clear Marks": desk.marks[tab.id] = []
        case "Cut", "Copy":
            guard !urls.isEmpty else { return }
            pb.clearContents()
            pb.writeObjects(urls as [NSURL])
            if name == "Cut" { pb.setString("move", forType: cutType) }
        case "Paste", "Move Here":
            let files =
                pb.readObjects(forClasses: [NSURL.self], options: [.urlReadingFileURLsOnly: true]) as? [URL]
                ?? []
            if !files.isEmpty {
                desk.transfer(
                    name == "Move Here" || pb.string(forType: cutType) != nil ? .move : .copy, files,
                    into: folder)
            }
        case "Copy Path", "Copy Relative Path", "Copy Filename":
            let prefix = folder.path == "/" ? "/" : folder.path + "/"
            let strings = urls.map { url in
                name == "Copy Filename"
                    ? url.lastPathComponent
                    : name == "Copy Relative Path" && url.path.hasPrefix(prefix)
                        ? String(url.path.dropFirst(prefix.count)) : url.path
            }
            pb.clearContents()
            pb.setString(strings.joined(separator: "\n"), forType: .string)
        case "Duplicate": forSameFolder(.duplicate, urls)
        case "Trash": desk.transfer(.trash, urls, into: folder)
        case "Delete Permanently…":
            guard !urls.isEmpty else { return }
            let alert = NSAlert()
            alert.alertStyle = .critical
            alert.messageText = "Permanently delete \(urls.count) selected items?"
            alert.informativeText =
                "This also removes the contents of selected directories. This action cannot be undone."
            alert.addButton(withTitle: "Cancel")
            alert.addButton(withTitle: "Delete Permanently")
            if alert.runModal() == .alertSecondButtonReturn { desk.transfer(.delete, urls, into: folder) }
        default:
            guard let url = urls.first else { return }
            switch name {
            case "Open": open(url)
            case "Quick Look":
                previewItems = urls
                preview = url
            case "Reveal in Finder": NSWorkspace.shared.activateFileViewerSelecting(urls)
            case "Open in New Tab", "Show Package Contents":
                if (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true {
                    desk.newTab(index, path: url.path)
                }
            case "Create Symbolic Link", "Create Alias":
                desk.transfer(
                    name == "Create Alias" ? .alias : .link, [url], into: folder,
                    name: url.lastPathComponent + (name == "Create Alias" ? " alias" : " link"))
            case "List ZIP Contents": runReport { try Archive.listing(url) }
            case "Edit Finder Tags…":
                do {
                    let metadata = try url.resourceValues(forKeys: [.tagNamesKey])
                    guard
                        let text = prompt(
                            "Finder tags, separated by commas",
                            value: (metadata.tagNames ?? []).joined(separator: ", "))
                    else { return }
                    let tags = text.split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
                        .filter { !$0.isEmpty }
                    try (url as NSURL).setResourceValue(tags, forKey: .tagNamesKey)
                    change += 1
                } catch { desk.notice = error.localizedDescription }
            case "Batch Rename…":
                guard let find = prompt("Find text in selected filenames"),
                    let replacement = prompt("Replacement text")
                else { return }
                Task {
                    do {
                        let plan = try await Task.detached {
                            try RenamePlan(urls: urls, find: find, replacement: replacement)
                        }.value
                        let alert = NSAlert()
                        alert.messageText = "Rename \(plan.items.count) items?"
                        alert.informativeText = plan.items.prefix(30).map {
                            $0.source.lastPathComponent + " → " + $0.destination.lastPathComponent
                        }.joined(separator: "\n")
                        if plan.items.count > 30 {
                            alert.informativeText += "\n… and \(plan.items.count - 30) more"
                        }
                        alert.addButton(withTitle: "Cancel")
                        alert.addButton(withTitle: "Rename")
                        if alert.runModal() == .alertSecondButtonReturn { desk.rename(plan) }
                    } catch { desk.notice = error.localizedDescription }
                }
            case "Rename":
                if let next = prompt("Rename “\(url.lastPathComponent)”", value: url.lastPathComponent),
                    next != url.lastPathComponent
                {
                    desk.transfer(.move, [url], into: url.deletingLastPathComponent(), name: next)
                }
            case "Information":
                do {
                    let a = try FileManager.default.attributesOfItem(atPath: url.path)
                    desk.notice = [
                        url.path, "Size: \(a[.size] ?? "—") bytes", "Owner: \(a[.ownerAccountName] ?? "—")",
                        "Permissions: "
                            + String((a[.posixPermissions] as? NSNumber)?.intValue ?? 0, radix: 8),
                        "Modified: \(a[.modificationDate] ?? "—")",
                    ].joined(separator: "\n")
                } catch { desk.notice = error.localizedDescription }
            case "Folder Size":
                guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
                    desk.notice = "Select a folder."
                    return
                }
                Task {
                    do {
                        let totals = try await Task.detached { try Reports.totals(url) }.value
                        if let i = raw.firstIndex(where: { $0.url == url }) {
                            raw[i].extra["Folder Size"] = String(totals.logical)
                            raw[i].extra["Item Count"] = String(totals.files + totals.directories)
                            generation += 1
                        }
                        desk.notice = totals.summary
                    } catch { desk.notice = error.localizedDescription }
                }
            case "Set QDir Default App…":
                let ext = url.pathExtension.lowercased()
                guard !ext.isEmpty else {
                    desk.notice = "Choose a file with an extension."
                    return
                }
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.applicationBundle]
                panel.directoryURL = URL(fileURLWithPath: "/Applications")
                panel.message = "Open ." + ext + " files in QDir with this app."
                if panel.runModal() == .OK, let app = panel.url, let id = Bundle(url: app)?.bundleIdentifier {
                    var associations =
                        UserDefaults.standard.dictionary(forKey: "associations") as? [String: String] ?? [:]
                    associations[ext] = id
                    UserDefaults.standard.set(associations, forKey: "associations")
                }
            case "Open With…":
                let panel = NSOpenPanel()
                panel.allowedContentTypes = [.applicationBundle]
                panel.directoryURL = URL(fileURLWithPath: "/Applications")
                if panel.runModal() == .OK, let app = panel.url {
                    NSWorkspace.shared.open(urls, withApplicationAt: app, configuration: .init()) {
                        _, error in
                        if let error { Task { @MainActor in desk.notice = error.localizedDescription } }
                    }
                }
            default: break
            }
        }
    }
    private func forSameFolder(_ action: Action, _ urls: [URL]) {
        guard let parent = urls.first?.deletingLastPathComponent(),
            urls.allSatisfy({ $0.deletingLastPathComponent() == parent })
        else {
            desk.notice = "Select items in the same folder."
            return
        }
        desk.transfer(action, urls, into: parent)
    }
    func runReport(_ work: @escaping @Sendable () throws -> String) {
        Task {
            do { desk.notice = try await Task.detached(operation: work).value } catch {
                desk.notice = error.localizedDescription
            }
        }
    }
    func compare(_ target: URL, hash: Bool) {
        let root = folder
        let includeHidden = hidden
        runReport {
            let reader = Browser()
            func byName(_ url: URL) throws -> [Data: Entry] {
                Dictionary(
                    uniqueKeysWithValues: try reader.entries(url, hidden: includeHidden, recursive: false).map
                    { (Data($0.name.utf8), $0) })
            }
            let l = try byName(root)
            let r = try byName(target)
            let differences = try Set(l.keys).union(r.keys).sorted(by: { $0.lexicographicallyPrecedes($1) })
                .compactMap { key -> String? in
                    let name = String(decoding: key, as: UTF8.self)
                    guard let left = l[key] else { return "Destination only: " + name }
                    guard let right = r[key] else { return "Source only: " + name }
                    if hash && !left.directory && !right.directory && !left.link && !right.link
                        && left.size == right.size
                    {
                        if try FileSignature.read(left.url).digest != FileSignature.read(right.url).digest {
                            return "Different contents: " + name
                        }
                    }
                    return left.size != right.size || left.modified != right.modified
                        || left.directory != right.directory ? "Different: " + name : nil
                }
            return differences.isEmpty
                ? "No differences in immediate names, sizes, types or modification dates."
                : differences.joined(separator: "\n")
        }
    }
    var reportItems: [Entry] { selection.isEmpty ? items : items.filter { selection.contains($0.url) } }
    func export(_ format: ReportFormat) {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Listing." + format.rawValue
        panel.allowedContentTypes = [UTType(filenameExtension: format.rawValue) ?? .plainText]
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let rows = reportItems
        let columns = ["Name"] + tab.columns
        Task {
            do {
                try await Task.detached {
                    if format == .xls {
                        try Spreadsheet.writeLegacy(rows, columns: columns, to: url)
                        return
                    }
                    if format == .xlsx {
                        try Spreadsheet.write(rows, columns: columns, to: url)
                        return
                    }
                    try Reports.render(rows, columns: columns, format: format).write(
                        to: url, atomically: true, encoding: .utf8)
                }.value
            } catch { desk.notice = error.localizedDescription }
        }
    }
    func printListing() {
        _ = ListingPrinter.operation(
            Reports.render(reportItems, columns: ["Name"] + tab.columns, format: .txt)
        ).run()
    }
}
