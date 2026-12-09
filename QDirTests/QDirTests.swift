import AppKit
import CoreGraphics
import XCTest

@testable import QDir

final class QDirTests: XCTestCase {
    var root: URL!
    let fm = FileManager.default
    let service = FileOperationService()
    override func setUpWithError() throws {
        root = fm.temporaryDirectory.appendingPathComponent("QDirTests-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
    }
    override func tearDownWithError() throws { try fm.removeItem(at: root) }
    func file(_ name: String, _ value: String = "sample") throws -> URL {
        let url = root.appendingPathComponent(name)
        try Data(value.utf8).write(to: url, options: .withoutOverwriting)
        return url
    }
    func testDropOntoCurrentFolderIsIgnored() throws {
        let local = try file("source.txt")
        let other = root.appendingPathComponent("other", isDirectory: true)
        try fm.createDirectory(at: other, withIntermediateDirectories: false)
        let external = other.appendingPathComponent("external.txt")
        try Data().write(to: external)
        XCTAssertTrue(DropIntent.isSameFolderDrop([local], into: root))
        XCTAssertTrue(DropIntent.isSameFolderDrop([other], into: root))
        XCTAssertTrue(DropIntent.isSameFolderDrop([external, local], into: root))
        XCTAssertFalse(DropIntent.isSameFolderDrop([external], into: root))
        XCTAssertFalse(DropIntent.isSameFolderDrop([local], into: other))
    }
    func testSingleRenamePlanRejectsExistingDestination() throws {
        let source = try file("source.txt")
        let occupied = try file("occupied.txt")
        XCTAssertThrowsError(try RenamePlan(source: source, to: occupied.lastPathComponent))
        let plan = try RenamePlan(source: source, to: "renamed.txt")
        XCTAssertEqual(plan.items.first?.destination.lastPathComponent, "renamed.txt")
        XCTAssertEqual(try Data(contentsOf: source), Data("sample".utf8))
        XCTAssertEqual(try Data(contentsOf: occupied), Data("sample".utf8))
    }
    @MainActor func testLongPathRevealsEndWhileTyping() {
        let scroll = NSScrollView(frame: NSRect(x: 0, y: 0, width: 180, height: 24))
        let view = PathTextView(frame: NSRect(x: 0, y: 0, width: 180, height: 24))
        view.isHorizontallyResizable = true
        view.isVerticallyResizable = false
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: 24)
        view.textContainer?.widthTracksTextView = false
        view.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: 24)
        scroll.documentView = view
        view.string = "/tmp/" + String(repeating: "long-folder/", count: 12)
        view.reveal((view.string as NSString).length)
        let firstOffset = scroll.contentView.bounds.origin.x
        XCTAssertGreaterThan(firstOffset, 0)
        XCTAssertGreaterThan(view.frame.width, scroll.contentSize.width)
        view.string += "new-file.txt"
        view.reveal((view.string as NSString).length)
        XCTAssertGreaterThan(scroll.contentView.bounds.origin.x, firstOffset)
        view.string = "/tmp"
        view.reveal((view.string as NSString).length)
        XCTAssertEqual(scroll.contentView.bounds.origin.x, 0)
    }
    func testPathsAndLeafValidation() throws {
        XCTAssertEqual(try Browser.path("~").path, NSHomeDirectory())
        XCTAssertThrowsError(try Browser.path("relative"))
        for s in [".", "..", "", "../escape", "a/b"] {
            XCTAssertThrowsError(try FileOperationService.child(s, in: root))
        }
        XCTAssertEqual(try FileOperationService.child("한글 😺", in: root).lastPathComponent, "한글 😺")
    }
    func testIndependentWorkspacesAndHistory() throws {
        var w = Workspace()
        for p in 0..<4 {
            for i in 1..<16 {
                var t = Tab()
                t.visit("/tab/\(p)/\(i)")
                w.panes[p].add(t)
            }
        }
        XCTAssertEqual(w.panes.flatMap(\.tabs).count, 64)
        w.panes[1].tab.index = 0
        w.panes[1].tab.visit("/alternate")
        XCTAssertEqual(w.panes[0].tab.path, "/tab/0/15")
        w.panes[2].tab.pinned = true
        w.panes[2].close(w.panes[2].tab.id)
        XCTAssertEqual(w.panes[2].tabs.count, 16)
        w.colors["swift"] = "Blue"
        for layout in Layout.allCases {
            w.layout = layout
            XCTAssertEqual(try Workspace.load(JSONEncoder().encode(w)), w)
        }
        w.panes[0].active = 99
        XCTAssertThrowsError(try Workspace.load(JSONEncoder().encode(w)))
    }
    func testDetailsColumnsMigrateAndKeepExtras() throws {
        var workspace = Workspace()
        workspace.panes[0].tab.columns = ["Owner"]
        workspace.panes[1].tab.columns = ["Size", "Kind", "Path"]
        var closed = Tab()
        closed.columns = ["Tags"]
        workspace.panes[2].closed = [closed]
        let restored = try Workspace.load(JSONEncoder().encode(workspace))
        XCTAssertEqual(restored.panes[0].tab.columns, ["Modified", "Size", "Kind", "Owner"])
        XCTAssertEqual(restored.panes[1].tab.columns, ["Modified", "Size", "Kind", "Path"])
        XCTAssertEqual(restored.panes[2].closed[0].columns, ["Modified", "Size", "Kind", "Tags"])
        XCTAssertEqual(Tab().columns, ["Modified", "Size", "Kind"])
    }
    @MainActor func testReorderTabsPreservesActiveTab() {
        let desk = Desk()
        let tabs = (0..<3).map { i -> Tab in
            var tab = Tab()
            tab.title = String(i)
            return tab
        }
        desk.state.panes[0].tabs = tabs
        desk.state.panes[0].active = 2
        desk.moveTab(tabs[0].id, to: 0, before: tabs[2].id)
        XCTAssertEqual(desk.state.panes[0].tabs.map(\.id), [tabs[1].id, tabs[0].id, tabs[2].id])
        XCTAssertEqual(desk.state.panes[0].tab.id, tabs[2].id)
        desk.moveTab(tabs[1].id, to: 0, before: nil)
        XCTAssertEqual(desk.state.panes[0].tabs.map(\.id), [tabs[0].id, tabs[2].id, tabs[1].id])
        XCTAssertEqual(desk.state.panes[0].tab.id, tabs[2].id)
        desk.moveTab(tabs[1].id, to: 1, before: desk.state.panes[1].tab.id)
        XCTAssertEqual(desk.state.panes[0].tab.id, tabs[2].id)
        XCTAssertEqual(desk.state.panes[1].tab.id, tabs[1].id)
    }
    func testHiddenUnicodeSortingFiltersAndCycles() throws {
        for name in [".secret", "10.log", "2.log", "자료.txt"] { _ = try file(name) }
        try fm.createSymbolicLink(at: root.appendingPathComponent("loop"), withDestinationURL: root)
        let reader = Browser()
        let entries = try reader.entries(root, hidden: false, recursive: true)
        XCTAssertEqual(entries.count, 4)
        XCTAssertEqual(try reader.entries(root, hidden: true, recursive: false).count, 5)
        var tab = Tab()
        for q in ["*.log", "ext:LOG", "re:^[0-9]"] {
            tab.filter = q
            XCTAssertEqual(try Browser.visible(entries, tab: tab).map(\.name), ["2.log", "10.log"])
        }
        tab.filter = "re:["
        XCTAssertThrowsError(try Browser.visible(entries, tab: tab))
        XCTAssertTrue(try Reports.size(root).contains("5 files"))
    }
    func testCreateCopyMoveDuplicateAndSafeCollision() async throws {
        try await service.create("to", in: root, directory: true)
        let destination = root.appendingPathComponent("to")
        try await service.create("empty", in: destination, directory: false)
        let original = try file("자료.txt", "original")
        let copied = try await service.perform(.copy, source: original, destination: destination)!
        try Data("newer".utf8).write(to: copied)
        for act in [Action.copy, .move] {
            do {
                _ = try await service.perform(act, source: original, destination: destination)
                XCTFail("overwrote existing destination")
            } catch {}
            XCTAssertEqual(try String(contentsOf: copied), "newer")
            XCTAssertEqual(try String(contentsOf: original), "original")
        }
        let duplicate = try await service.perform(.duplicate, source: original, destination: root)!
        XCTAssertEqual(duplicate.lastPathComponent, "자료 2.txt")
        let moved = try await service.perform(
            .move, source: duplicate, destination: destination, name: "renamed")!
        XCTAssertFalse(fm.fileExists(atPath: duplicate.path))
        XCTAssertEqual(try Data(contentsOf: moved), try Data(contentsOf: original))
    }
    func testLinkSafetyAndDescendantRejection() async throws {
        try await service.create("folder", in: root, directory: true)
        let folder = root.appendingPathComponent("folder")
        let alias = root.appendingPathComponent("indirect")
        try fm.createSymbolicLink(at: alias, withDestinationURL: folder)
        for op in [Action.copy, .move] {
            do {
                _ = try await service.perform(op, source: folder, destination: alias)
                XCTFail("Accepted recursive destination")
            } catch {}
        }
        let copied = try await service.perform(.copy, source: alias, destination: folder)!
        XCTAssertEqual(try fm.destinationOfSymbolicLink(atPath: copied.path), folder.path)
        let missing = root.appendingPathComponent("missing")
        try fm.createSymbolicLink(at: folder.appendingPathComponent("broken"), withDestinationURL: missing)
        let file = try self.file("broken")
        do {
            _ = try await service.perform(.move, source: file, destination: folder)
            XCTFail("Replaced dangling link")
        } catch {}
        XCTAssertTrue(fm.fileExists(atPath: file.path))
    }
    func testExportEscapesNames() throws {
        let items = [try Entry(file("=1+1")), try Entry(file("x,\"<&"))]
        let csv = Reports.render(items, columns: ["Name"], format: .csv)
        XCTAssertTrue(csv.contains("\"'=1+1\""))
        XCTAssertTrue(csv.contains("\"x,\"\"<&\""))
        let html = Reports.render(items, columns: ["Name"], format: .html)
        XCTAssertTrue(html.contains("&lt;&amp;"))
        XCTAssertFalse(html.contains("<&"))
    }
    func testEnumerationScale() throws {
        var created = 0
        for count in [100, 1_000, 10_000, 100_000] {
            for i in created..<count {
                let path = root.appendingPathComponent("row-\(i)").path
                let fd = Darwin.open(path, O_CREAT | O_EXCL | O_WRONLY, 0o600)
                guard fd >= 0 else { throw Failure("Fixture creation failed") }
                Darwin.close(fd)
            }
            created = count
            let start = ProcessInfo.processInfo.systemUptime
            let result = try Browser().entries(root, hidden: false, recursive: false)
            let listed = ProcessInfo.processInfo.systemUptime
            let sorted = try Browser.visible(result, tab: Tab())
            XCTAssertEqual(sorted.count, count)
            var usage = rusage()
            getrusage(RUSAGE_SELF, &usage)
            print(
                "QDIR_BENCH entries=\(count) list_s=\(listed-start) sort_s=\(ProcessInfo.processInfo.systemUptime-listed) process_peak_bytes=\(usage.ru_maxrss)"
            )
        }
    }
}

extension QDirTests {
    func testUndoRefusesCollisionsAndChangedItems() async throws {
        let original = try file("first")
        let moved = try await service.perform(.move, source: original, destination: root, name: "second")!
        let record = try Relocation(current: moved, previous: original)
        _ = try file("first", "other")
        XCTAssertThrowsError(try record.reverse())
        XCTAssertEqual(try String(contentsOf: original), "other")
        try fm.removeItem(at: original)
        let redo = try record.reverse()
        try Data("edited after undo".utf8).write(to: original)
        XCTAssertThrowsError(try redo.reverse())
        XCTAssertFalse(fm.fileExists(atPath: moved.path))
    }

    func testAdvancedFiltersAndWorkbook() throws {
        let item = try Entry(file("=SUM(1,2).txt", "12345"))
        var t = Tab()
        for q in ["size:5..5", "type:file", "date:2000-01-01..", "hidden:false"] {
            t.filter = q
            XCTAssertEqual(try Browser.visible([item], tab: t), [item])
        }
        t.filter = "size:8..2"
        XCTAssertThrowsError(try Browser.visible([item], tab: t))
        let result = root.appendingPathComponent("report.xlsx")
        try Spreadsheet.write([item], columns: ["Name", "Size"], to: result)
        let extract = Process()
        let pipe = Pipe()
        extract.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        extract.arguments = ["-p", result.path, "xl/worksheets/sheet1.xml"]
        extract.standardOutput = pipe
        try extract.run()
        let xml = try XMLDocument(data: pipe.fileHandleForReading.readDataToEndOfFile())
        extract.waitUntilExit()
        XCTAssertEqual(extract.terminationStatus, 0)
        let strings = try xml.nodes(forXPath: "//*[local-name()='t']").compactMap(\.stringValue)
        XCTAssertEqual(strings, ["Name", "Size", item.name, "5"])
        XCTAssertTrue(try xml.nodes(forXPath: "//*[local-name()='f']").isEmpty)
    }
}

extension QDirTests {
    func testBatchPlanAndSignatureIntegrity() async throws {
        let source = try file("old-자료.txt")
        let plan = try RenamePlan(urls: [source], find: "old-", replacement: "new-")
        XCTAssertEqual(plan.items[0].destination.lastPathComponent, "new-자료.txt")
        let copy = try await service.perform(.copy, source: source, destination: root, name: "new-자료.txt")!
        XCTAssertThrowsError(try RenamePlan(urls: [source], find: "old-", replacement: "new-"))
        XCTAssertEqual(try FileSignature.read(source), try FileSignature.read(copy))
        try Data("altered".utf8).write(to: copy)
        XCTAssertNotEqual(try FileSignature.read(source), try FileSignature.read(copy))
        XCTAssertEqual(try String(contentsOf: source), "sample")
    }
}

extension QDirTests {
    func testReplacementRetainsOriginalAndRejectsSelf() async throws {
        let a = try file("a", "new")
        let b = try file("b", "original")
        _ = try await service.replace(.copy, source: a, destination: root, existing: b)
        XCTAssertEqual(try String(contentsOf: b), "new")
        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("b (previous)")), "original")
        do {
            _ = try await service.replace(.move, source: a, destination: root, existing: a)
            XCTFail("Replaced source")
        } catch {}
        XCTAssertEqual(try String(contentsOf: a), "new")
    }
}

extension QDirTests {
    func testProfileRoundTripAndPortableMetadata() throws {
        let suite = "QDir-fixture-" + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        var profile = SettingsProfile(defaults)
        profile.theme = "Dark"
        profile.rowHeight = 32
        try JSONDecoder().decode(SettingsProfile.self, from: JSONEncoder().encode(profile)).apply(defaults)
        XCTAssertEqual(defaults.string(forKey: "theme"), "Dark")
        profile.theme = "Light"
        profile.fontSize = -1
        XCTAssertThrowsError(try profile.apply(defaults))
        XCTAssertEqual(defaults.string(forKey: "theme"), "Dark")
        let f = try file("metadata")
        let entry = try XCTUnwrap(
            Browser().entries(
                root, hidden: false, recursive: false, columns: ["Owner", "Permissions", "Created"]
            ).first)
        XCTAssertEqual(entry.url.lastPathComponent, f.lastPathComponent)
        XCTAssertFalse(try XCTUnwrap(entry.extra["Permissions"]).isEmpty)
        XCTAssertNotNil(entry.extra["Created"])
    }
}

extension QDirTests {
    func testColorRulesAndWorkspaceValidation() throws {
        let item = try Entry(file("Project-SUMMARY.TXT"))
        var rule = ColorRule(field: .name, pattern: "project-*.txt", foreground: "Green", background: "Blue")
        XCTAssertTrue(rule.matches(item))
        rule.field = .extensionName
        rule.pattern = "txt"
        XCTAssertTrue(rule.matches(item))
        var w = Workspace()
        w.rules = [rule]
        w.ratios = ["Quad grid": 0.65]
        XCTAssertEqual(try Workspace.load(JSONEncoder().encode(w)), w)
        w.panes[0].tab.columns = ["Size", "Size"]
        XCTAssertThrowsError(try Workspace.load(JSONEncoder().encode(w)))
    }

    func testCrossVolumeRegularFile() async throws {
        guard let temp = ProcessInfo.processInfo.environment["QDIR_TEST_VOLUME"] else {
            throw XCTSkip("Run scripts/test-volume.sh to mount the disposable filesystem fixture.")
        }
        let volume = URL(fileURLWithPath: temp, isDirectory: true)
        guard volume.lastPathComponent == "mount",
            volume.deletingLastPathComponent().lastPathComponent.hasPrefix("qdir-volume."),
            fm.fileExists(atPath: volume.appendingPathComponent(".qdir-test-fixture").path)
        else { throw Failure("Invalid disposable volume.") }
        let source = volume.appendingPathComponent("fixture-" + UUID().uuidString)
        try Data("cross-volume 자료".utf8).write(to: source, options: .withoutOverwriting)
        var a = stat()
        var b = stat()
        XCTAssertEqual(stat(source.path, &a), 0)
        XCTAssertEqual(stat(root.path, &b), 0)
        XCTAssertNotEqual(a.st_dev, b.st_dev)
        let target = try await service.perform(.move, source: source, destination: root)!
        XCTAssertEqual(try String(contentsOf: target), "cross-volume 자료")
        XCTAssertFalse(fm.fileExists(atPath: source.path))
        let tree = volume.appendingPathComponent("tree-" + UUID().uuidString)
        try fm.createDirectory(at: tree.appendingPathComponent("empty"), withIntermediateDirectories: true)
        try Data("nested".utf8).write(to: tree.appendingPathComponent("file"))
        try fm.createSymbolicLink(atPath: tree.appendingPathComponent("link").path, withDestinationPath: ".")
        let signature = try TreeSignature.read(tree)
        let moved = try await service.perform(.move, source: tree, destination: root)!
        XCTAssertEqual(try TreeSignature.read(moved), signature)
        XCTAssertFalse(fm.fileExists(atPath: tree.path))
    }
}

extension QDirTests {
    func testPermissionFailureAndCancellationPreserveOriginal() async throws {
        let original = try file("readable")
        let folder = root.appendingPathComponent("locked")
        try fm.createDirectory(at: folder, withIntermediateDirectories: false)
        try fm.setAttributes([.posixPermissions: 0o555], ofItemAtPath: folder.path)
        defer { try? fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.path) }
        if getuid() != 0 {
            do {
                _ = try await service.perform(.move, source: original, destination: folder)
                XCTFail("Moved into read-only directory")
            } catch {}
            XCTAssertEqual(try String(contentsOf: original), "sample")
        }
        let task = Task {
            try await Task.sleep(for: .milliseconds(100))
            return try await service.perform(.move, source: original, destination: root, name: "cancelled")
        }
        task.cancel()
        do {
            _ = try await task.value
            XCTFail("Cancelled operation ran")
        } catch {}
        XCTAssertTrue(fm.fileExists(atPath: original.path))
    }
}

extension QDirTests {
    func testWorkspacePersistsAcrossStoreInstances() async throws {
        let first = WorkspaceStore(directory: root)
        let initial = try await first.read()
        XCTAssertNil(initial)
        var w = Workspace()
        w.favorites = [root.path]
        w.favoriteGroups = [root.path: "Research"]
        w.ratios = ["Quad grid": 0.38]
        for i in 0..<4 {
            for n in 1..<16 {
                var t = Tab()
                t.visit("/saved/\(i)/\(n)")
                w.panes[i].add(t)
            }
        }
        try await first.write(JSONEncoder().encode(w))
        let restored = try await WorkspaceStore(directory: root).read()
        XCTAssertEqual(try Workspace.load(XCTUnwrap(restored)), w)
        try Data("corrupt".utf8).write(to: root.appendingPathComponent("Last.qdirworkspace"))
        do {
            _ = try await first.read()
            XCTFail("Accepted corrupt session")
        } catch {}
    }
}

extension QDirTests {
    func testRelativeManifestKeysAcrossVarAliases() throws {
        let dir = root.appendingPathComponent("nested")
        try fm.createDirectory(at: dir, withIntermediateDirectories: false)
        try Data("payload".utf8).write(to: dir.appendingPathComponent("text"))
        guard case .directory(let nodes) = try TreeSignature.read(root) else {
            return XCTFail("Expected directory signature")
        }
        XCTAssertEqual(
            Set(nodes.keys.map { String(decoding: $0, as: UTF8.self) }), ["", "nested", "nested/text"])
    }
}

extension QDirTests {
    @MainActor func testPrintMultipageListingToPDF() throws {
        let url = root.appendingPathComponent("Listing.pdf")
        let lines = (1...160).map { "Item \($0) · 자료" }.joined(separator: "\n")
        XCTAssertTrue(ListingPrinter.operation(lines, savingTo: url).run())
        let data = try Data(contentsOf: url)
        XCTAssertTrue(data.starts(with: Data("%PDF".utf8)))
        let pdf = try XCTUnwrap(CGPDFDocument(url as CFURL))
        XCTAssertGreaterThan(pdf.numberOfPages, 1)
    }
}

extension QDirTests {
    @MainActor func testCodeMenuTargetsClickedFolderOrPaneBackground() throws {
        let child = root.appendingPathComponent("Project 자료", isDirectory: true)
        try fm.createDirectory(at: child, withIntermediateDirectories: false)
        let rows = [try Entry(file("notes.txt")), try Entry(child)]
        XCTAssertEqual(FileTable.codeFolder(for: -1, items: rows, folder: root), root)
        XCTAssertEqual(FileTable.codeFolder(for: 1, items: rows, folder: root), child)
        XCTAssertNil(FileTable.codeFolder(for: 0, items: rows, folder: root))
    }
}
