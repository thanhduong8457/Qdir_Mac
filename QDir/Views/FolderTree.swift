import SwiftUI

struct FolderTree: View {
    @ObservedObject var desk: Desk
    let pane: Int
    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            VStack(alignment: .leading) {
                ForEach(
                    Array(
                        Set(
                            [NSHomeDirectory(), "/"] + desk.state.favorites
                                + (FileManager.default.mountedVolumeURLs(
                                    includingResourceValuesForKeys: nil, options: .skipHiddenVolumes) ?? [])
                                .map(\.path))
                    ).sorted(), id: \.self
                ) { path in
                    FolderBranch(
                        url: URL(fileURLWithPath: path), desk: desk,
                        location: desk.state.panes[pane].tab.path, navigate: { desk.navigate($0, pane: pane) }
                    )
                }
            }.padding(4)
        }
    }
}
private struct FolderBranch: View {
    let url: URL, desk: Desk, location: String, navigate: (String) -> Void
    @State private var expanded = false
    @State private var children = [Entry]()
    @State private var failure = ""
    var body: some View {
        DisclosureGroup(isExpanded: $expanded) {
            if expanded {
                ForEach(children) { child in
                    FolderBranch(url: child.url, desk: desk, location: location, navigate: navigate)
                }
                if !failure.isEmpty { Text(failure).font(.caption) }
            }
        } label: {
            Button {
                navigate(url.path)
            } label: {
                Label(url.lastPathComponent, systemImage: "folder")
            }.buttonStyle(.plain).foregroundStyle(location == url.path ? Color.accentColor : Color.primary)
                .onDrag { NSItemProvider(object: url as NSURL) }
                .dropDestination(for: URL.self) { files, _ in
                    desk.transfer(
                        DropIntent.move(files, into: url, option: NSEvent.modifierFlags.contains(.option))
                            ? .move : .copy, files, into: url)
                    return !files.isEmpty
                }.contextMenu {
                    Button(Desk.codeMenuTitle) { desk.openInCode(url) }
                    Button("Open Folder") { navigate(url.path) }
                    Button("Reveal in Finder") { NSWorkspace.shared.activateFileViewerSelecting([url]) }
                }
        }.onChange(of: location, initial: true) { _, path in
            let prefix = url.path == "/" ? "/" : url.path + "/"
            if path != url.path && path.hasPrefix(prefix) { expanded = true }
        }.task(id: expanded) {
            guard expanded else { return }
            let task = Task.detached {
                try Browser().entries(url, hidden: false, recursive: false).filter {
                    $0.directory && !$0.link && !$0.package
                }.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
            }
            do {
                children = try await withTaskCancellationHandler(
                    operation: { try await task.value }, onCancel: { task.cancel() })
                failure = ""
            } catch { if !Task.isCancelled { failure = error.localizedDescription } }
        }
    }
}
