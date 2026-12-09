import XCTest

final class ExplorerUITests: XCTestCase {
    func testLaunchTabsNavigationFilterAndRelaunch() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirUI-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try Data().write(to: root.appendingPathComponent("needle.txt"))
        let app = XCUIApplication()
        app.launchArguments = ["-QDirUITest", "YES", "-restore", "NO", "-breadcrumbs", "NO"]
        app.launch()
        let paths = (0..<4).map { app.textFields["path-\($0)"] }
        for field in paths { XCTAssertTrue(field.waitForExistence(timeout: 10)) }
        let firstPath = paths[1].value as? String
        paths[0].click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(root.path)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["needle.txt"].waitForExistence(timeout: 8))
        XCTAssertEqual(paths[1].value as? String, firstPath)
        app.typeKey("t", modifierFlags: .command)
        XCTAssertEqual(paths[0].value as? String, root.path)
        let filter = app.textFields["filter-0"]
        filter.click()
        filter.typeText("no-match")
        XCTAssertTrue(app.staticTexts["needle.txt"].waitForNonExistence(timeout: 5))
        app.terminate()
        app.launch()
        XCTAssertTrue(paths[3].waitForExistence(timeout: 8))
    }
}

extension ExplorerUITests {
    func testAllLayoutsKeepHiddenPanePaths() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Quad grid"]
        app.launch()
        let fourth = app.textFields["path-3"]
        XCTAssertTrue(fourth.waitForExistence(timeout: 8))
        fourth.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText("/Applications")
        app.typeKey(.return, modifierFlags: [])
        let modes: [(String, Int)] = [
            ("Single", 1), ("Two columns", 2), ("Two rows", 2), ("Pair on left", 3), ("Pair on right", 3),
            ("Pair above", 3), ("Pair below", 3), ("Three columns", 3), ("Three rows", 3),
            ("Four columns", 4), ("Four rows", 4), ("Quad grid", 4),
        ]
        for (label, count) in modes {
            let menu = app.descendants(matching: .any).matching(identifier: "layout-menu").firstMatch
            XCTAssertTrue(menu.exists)
            menu.click()
            let choice = app.menuItems[label]
            if !choice.waitForExistence(timeout: 2) { menu.click() }
            XCTAssertTrue(choice.waitForExistence(timeout: 3))
            choice.click()
            XCTAssertTrue(app.textFields["path-\(count-1)"].waitForExistence(timeout: 4))
            if count < 4 { XCTAssertFalse(app.textFields["path-\(count)"].exists) }
        }
        XCTAssertEqual(fourth.value as? String, "/Applications")
    }
}

extension ExplorerUITests {
    func testDetailsRequiredColumnsInFourPanes() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirColumns-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try Data("sample".utf8).write(to: root.appendingPathComponent("sample.txt"))
        let app = XCUIApplication()
        app.launchArguments = [
            "-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Quad grid",
            "-defaultFolder", root.path,
        ]
        app.launch()
        for index in 0..<4 {
            let pane = app.descendants(matching: .any).matching(identifier: "pane-\(index)").firstMatch
            XCTAssertTrue(pane.waitForExistence(timeout: 8))
            let table = pane.tables.firstMatch
            XCTAssertTrue(table.waitForExistence(timeout: 8))
            let row = table.tableRows.firstMatch
            XCTAssertTrue(row.waitForExistence(timeout: 8))
            XCTAssertEqual(row.cells.count, 4)
            XCTAssertTrue(row.cells.element(boundBy: 0).staticTexts["sample.txt"].exists)
        }
    }

}

extension ExplorerUITests {
    func testCopyToAnotherPaneUsingMenu() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirUICopy-" + UUID().uuidString)
        let source = root.appendingPathComponent("source")
        let target = root.appendingPathComponent("target")
        try fm.createDirectory(at: source, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }
        try fm.createDirectory(at: target, withIntermediateDirectories: false)
        let bytes = Data("copy between panes".utf8)
        let filename = "copy-fixture.txt"
        try bytes.write(to: source.appendingPathComponent(filename))
        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Two columns"]
        app.launch()
        for (i, url) in [source, target].enumerated() {
            let field = app.textFields["path-\(i)"]
            XCTAssertTrue(field.waitForExistence(timeout: 8))
            field.click()
            app.typeKey("a", modifierFlags: .command)
            app.typeText(url.path)
            app.typeKey(.return, modifierFlags: [])
        }
        let entry = app.descendants(matching: .tableRow).containing(.staticText, identifier: filename)
            .firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5))
        entry.click()
        let count = app.staticTexts["count-0"]
        XCTAssertEqual(
            count.value as? String ?? count.label, "1/1", String(app.debugDescription.prefix(9000)))
        app.descendants(matching: .any).matching(identifier: "options-0").firstMatch.click()
        app.menuItems["Copy to Pane"].hover()
        let dest = app.menuItems["Copy to Pane 2"]
        XCTAssertTrue(dest.waitForExistence(timeout: 4))
        dest.click()
        let copy = target.appendingPathComponent(filename)
        let ready = expectation(
            for: NSPredicate { _, _ in fm.fileExists(atPath: copy.path) }, evaluatedWith: nil)
        wait(for: [ready], timeout: 8)
        XCTAssertEqual(try Data(contentsOf: copy), bytes)
        XCTAssertEqual(try Data(contentsOf: source.appendingPathComponent(filename)), bytes)
    }
}

extension ExplorerUITests {
    func testLargeFolderInteractiveFilter() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirUILoad-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        for i in 0..<10000 { try Data().write(to: root.appendingPathComponent("entry-\(i)")) }
        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-defaultLayout", "Single", "-defaultFolder", root.path]
        let start = ProcessInfo.processInfo.systemUptime
        app.launch()
        let field = app.textFields["filter-0"]
        XCTAssertTrue(field.waitForExistence(timeout: 10))
        let ready = ProcessInfo.processInfo.systemUptime
        field.click()
        field.typeText("entry-9999")
        XCTAssertTrue(app.staticTexts["entry-9999"].waitForExistence(timeout: 8))
        print(
            "QDIR_UI launch_to_field_s=\(ready-start) interaction_to_row_s=\(ProcessInfo.processInfo.systemUptime-ready) entries=10000"
        )
    }
}

extension ExplorerUITests {
    func testSettingsAndQuickLook() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirPreview-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try Data("Quick Look fixture".utf8).write(to: root.appendingPathComponent("Preview-fixture.txt"))
        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-defaultLayout", "Single", "-defaultFolder", root.path]
        app.launch()
        let item = app.descendants(matching: .tableRow).containing(
            .staticText, identifier: "Preview-fixture.txt"
        ).firstMatch
        XCTAssertTrue(item.waitForExistence(timeout: 8))
        item.click()
        app.typeKey(.space, modifierFlags: [])
        let panel = app.windows.matching(
            NSPredicate(
                format: "title CONTAINS[c] %@ OR title CONTAINS[c] %@", "Preview-fixture", "Quick Look")
        )
        .firstMatch
        XCTAssertTrue(panel.waitForExistence(timeout: 8), String(app.debugDescription.prefix(9000)))
        app.typeKey(.escape, modifierFlags: [])
        app.typeKey(",", modifierFlags: .command)
        XCTAssertTrue(
            app.descendants(matching: .any).matching(identifier: "settings-hidden").firstMatch
                .waitForExistence(timeout: 8))
    }
}

extension ExplorerUITests {
    func testReferenceToolbarAndPaneSearch() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDir-UI-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        for folder in ["Projects", "Reports"] {
            try fm.createDirectory(
                at: root.appendingPathComponent(folder), withIntermediateDirectories: false)
        }
        try Data("Notes".utf8).write(to: root.appendingPathComponent("Notes.md"))
        let app = XCUIApplication()
        app.launchArguments = [
            "-theme", "Light", "-restore", "NO", "-defaultLayout", "Quad grid", "-defaultFolder", root.path,
        ]
        app.launch()
        XCTAssertTrue(app.textFields["path-3"].waitForExistence(timeout: 8))
        let search = app.textFields["filter-0"]
        search.click()
        search.typeText("Reports")
        app.typeKey("2", modifierFlags: .command)
        XCTAssertEqual(app.textFields["filter-1"].value as? String, "")
        app.typeKey("1", modifierFlags: .command)
        XCTAssertEqual(app.textFields["filter-0"].value as? String, "Reports")
        let shot = XCTAttachment(screenshot: app.windows.firstMatch.screenshot())
        shot.name = "QDir reference layout"
        shot.lifetime = .keepAlways
        add(shot)
        app.buttons["Two columns"].click()
        XCTAssertTrue(app.textFields["path-3"].waitForNonExistence(timeout: 5))
    }
}

extension ExplorerUITests {
    func testPaneFolderCommandsAndPathEditing() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirCommands-" + UUID().uuidString)
        let first = root.appendingPathComponent(String(repeating: "long-", count: 25))
            .appendingPathComponent("O'Brien space")
        let second = root.appendingPathComponent("other pane")
        try fm.createDirectory(at: first, withIntermediateDirectories: true)
        try fm.createDirectory(at: second, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try Data().write(to: first.appendingPathComponent("first.txt"))

        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Two columns"]
        app.launch()
        let firstPath = app.textFields["path-0"]
        let secondPath = app.textFields["path-1"]
        XCTAssertTrue(firstPath.waitForExistence(timeout: 8))
        app.buttons["refresh-0"].click()
        firstPath.click()
        app.typeText(first.path)
        XCTAssertEqual(firstPath.value as? String, first.path)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["first.txt"].waitForExistence(timeout: 8))
        XCTAssertLessThanOrEqual(firstPath.frame.height, 28)
        secondPath.click()
        app.typeText(second.path)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertEqual(secondPath.value as? String, second.path)

        app.descendants(matching: .any).matching(identifier: "options-1").firstMatch.click()
        XCTAssertTrue(app.menuItems["Open in Terminal"].exists)
        XCTAssertTrue(app.menuItems["Open in Visual Studio Code"].exists)
        app.menuItems["Open in Terminal"].click()
        XCTAssertEqual(secondPath.value as? String, second.path)

        firstPath.click()
        app.typeText(" terminal ")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertEqual(firstPath.value as? String, first.path)
        secondPath.click()
        app.typeText(" code . ")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertEqual(secondPath.value as? String, second.path)

        firstPath.click()
        app.typeText("terminal-old")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["Enter an absolute path or start with ~."].waitForExistence(timeout: 5))
        app.buttons["OK"].click()
        secondPath.click()
        app.typeText("code ./subfolder")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["Enter an absolute path or start with ~."].waitForExistence(timeout: 5))
        app.buttons["OK"].click()
    }

    func testRefreshMissingFolderClearsPaneAndRecovers() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirRefresh-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try Data().write(to: root.appendingPathComponent("before.txt"))

        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Two columns"]
        app.launch()
        let field = app.textFields["path-0"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(root.path)
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["before.txt"].waitForExistence(timeout: 8))

        try fm.removeItem(at: root)
        app.buttons["refresh-0"].click()
        XCTAssertTrue(app.staticTexts["before.txt"].waitForNonExistence(timeout: 8))
        XCTAssertEqual(app.staticTexts["count-0"].value as? String, "0/0")

        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        try Data().write(to: root.appendingPathComponent("after.txt"))
        app.buttons["refresh-0"].click()
        XCTAssertTrue(app.staticTexts["after.txt"].waitForExistence(timeout: 8))
    }

    func testCreateFromPaneContextMenu() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        let child = root.appendingPathComponent("clicked-folder")
        try fm.createDirectory(at: child, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: root) }

        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Two columns"]
        app.launch()
        let field = app.textFields["path-1"]
        XCTAssertTrue(field.waitForExistence(timeout: 8))
        field.click()
        app.typeKey("a", modifierFlags: .command)
        app.typeText(root.path)
        app.typeKey(.return, modifierFlags: [])
        let row = app.staticTexts["clicked-folder"].firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 8))
        app.textFields["path-0"].click()
        row.rightClick()
        XCTAssertTrue(app.menuItems["Open in New Tab"].exists)
        XCTAssertFalse(app.menuItems["Rename"].exists)
        app.menuItems["New File…"].click()
        let editor = app.textFields["inline-name"]
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("Untitled.txt").path))
        app.typeKey("a", modifierFlags: .command)
        app.typeText("created.txt")
        app.typeKey(.return, modifierFlags: [])
        let created = root.appendingPathComponent("created.txt")
        XCTAssertTrue(app.staticTexts["created.txt"].waitForExistence(timeout: 8))
        XCTAssertTrue(fm.fileExists(atPath: created.path))

        app.staticTexts["created.txt"].click()
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.typeKey("a", modifierFlags: .command)
        app.typeText("renamed.txt")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["renamed.txt"].waitForExistence(timeout: 8))
        XCTAssertFalse(fm.fileExists(atPath: created.path))

        let table = app.tables.containing(.staticText, identifier: "clicked-folder").firstMatch
        table.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).rightClick()
        XCTAssertTrue(table.menuItems["Paste"].exists)
        XCTAssertEqual(table.menuItems.firstMatch.title, "New Folder…")
        app.typeKey(.downArrow, modifierFlags: [])
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.typeKey(.escape, modifierFlags: [])
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("Untitled Folder").path))
        table.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).rightClick()
        table.menuItems["New Folder…"].click()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["Untitled Folder"].waitForExistence(timeout: 8))
        var directory: ObjCBool = false
        XCTAssertTrue(
            fm.fileExists(
                atPath: root.appendingPathComponent("Untitled Folder").path, isDirectory: &directory))
        XCTAssertTrue(directory.boolValue)
        app.staticTexts["Untitled Folder"].click()
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.typeKey("a", modifierFlags: .command)
        app.typeText("Renamed Folder")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["Renamed Folder"].waitForExistence(timeout: 8))
        XCTAssertFalse(fm.fileExists(atPath: root.appendingPathComponent("Untitled Folder").path))

        app.descendants(matching: .any).matching(identifier: "options-1").firstMatch.click()
        XCTAssertTrue(app.menuItems["Open in Visual Studio Code"].exists)
        app.menuItems["View"].click()
        app.menuItems["Small"].click()
        app.descendants(matching: .any).matching(identifier: "options-1").firstMatch.click()
        app.menuItems["New File…"].click()
        XCTAssertTrue(editor.waitForExistence(timeout: 5))
        app.typeKey("a", modifierFlags: .command)
        app.typeText("grid.txt")
        app.typeKey(.return, modifierFlags: [])
        XCTAssertTrue(app.staticTexts["grid.txt"].waitForExistence(timeout: 8))
        for mode in ["small", "medium", "large"] {
            let grid = app.descendants(matching: .any).matching(identifier: "browser-1-\(mode)").firstMatch
            XCTAssertTrue(grid.waitForExistence(timeout: 8))
            XCTAssertGreaterThan(grid.frame.width, 80)
            XCTAssertTrue(app.staticTexts["clicked-folder"].exists)
            if mode != "large" {
                app.descendants(matching: .any).matching(identifier: "options-1").firstMatch.click()
                app.menuItems["View"].click()
                app.menuItems[mode == "small" ? "Medium" : "Large"].click()
            }
        }
    }

    func testSamePaneBackgroundDropDoesNotCopy() throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent("QDirDrop-" + UUID().uuidString)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try Data("original".utf8).write(to: root.appendingPathComponent("stay.txt"))
        try fm.createDirectory(at: root.appendingPathComponent("folder"), withIntermediateDirectories: false)
        let expected = ["folder", "stay.txt"]

        let app = XCUIApplication()
        app.launchArguments = ["-restore", "NO", "-breadcrumbs", "NO", "-defaultLayout", "Two columns"]
        app.launch()
        let path = app.textFields["path-1"]
        XCTAssertTrue(path.waitForExistence(timeout: 8))
        path.click()
        app.typeText(root.path)
        app.typeKey(.return, modifierFlags: [])
        let table = app.tables.containing(.staticText, identifier: "stay.txt").firstMatch
        XCTAssertTrue(table.waitForExistence(timeout: 8))
        app.staticTexts["stay.txt"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.8,
            thenDragTo: table.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.8)))
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: root.path).sorted(), expected)

        app.descendants(matching: .any).matching(identifier: "options-1").firstMatch.click()
        app.menuItems["View"].click()
        app.menuItems["Small"].click()
        let grid = app.descendants(matching: .any).matching(identifier: "browser-1-small").firstMatch
        XCTAssertTrue(grid.waitForExistence(timeout: 8))
        app.staticTexts["folder"].coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).press(
            forDuration: 0.8,
            thenDragTo: grid.coordinate(withNormalizedOffset: CGVector(dx: 0.8, dy: 0.8)))
        XCTAssertEqual(try fm.contentsOfDirectory(atPath: root.path).sorted(), expected)
    }
}
