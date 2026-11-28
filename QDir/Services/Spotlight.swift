import Combine
import Foundation

@MainActor
final class SpotlightSearch: ObservableObject {
    @Published var results = [URL]()
    @Published var running = false
    @Published var message = ""
    private var query: NSMetadataQuery?
    private var observer: NSObjectProtocol?
    private var fallback: Task<Void, Never>?
    func stop() {
        fallback?.cancel()
        fallback = nil
        if let observer {
            NotificationCenter.default.removeObserver(observer)
            self.observer = nil
        }
        query?.stop()
        query = nil
        running = false
    }
    func search(_ name: String, under root: URL, hidden: Bool) {
        stop()
        results = []
        message = ""
        guard !name.isEmpty else { return }
        let q = NSMetadataQuery()
        q.searchScopes = [root.path]
        q.predicate = NSPredicate(format: "%K CONTAINS[cd] %@", NSMetadataItemFSNameKey, name)
        query = q
        running = true
        message = "Searching the Spotlight index…"
        observer = NotificationCenter.default.addObserver(
            forName: .NSMetadataQueryDidFinishGathering, object: q, queue: .main
        ) { [weak self, weak q] _ in
            Task { @MainActor in
                guard let self, let q, self.query === q else { return }
                q.disableUpdates()
                self.results = (0..<min(q.resultCount, 2000)).compactMap { i in
                    guard
                        let path = (q.result(at: i) as? NSMetadataItem)?.value(
                            forAttribute: NSMetadataItemPathKey) as? String,
                        path.hasPrefix(root.path == "/" ? "/" : root.path + "/")
                    else { return nil }
                    let u = URL(fileURLWithPath: path)
                    return !hidden && u.pathComponents.contains(where: { $0.hasPrefix(".") }) ? nil : u
                }
                self.stop()
                if self.results.isEmpty {
                    self.traverse(name, root: root, hidden: hidden)
                } else {
                    self.message = "Spotlight · \(self.results.count) results (limit 2,000)"
                }
            }
        }
        if !q.start() {
            stop()
            traverse(name, root: root, hidden: hidden)
        }
    }
    private func traverse(_ name: String, root: URL, hidden: Bool) {
        running = true
        message = "Searching folders…"
        fallback = Task {
            let walk = Task.detached {
                var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
                if !hidden { options.insert(.skipsHiddenFiles) }
                var failure: Error?
                guard
                    let iterator = FileManager.default.enumerator(
                        at: root, includingPropertiesForKeys: [.isSymbolicLinkKey], options: options,
                        errorHandler: { _, e in
                            failure = e
                            return true
                        })
                else { throw Failure("Cannot read this folder.") }
                var hits = [URL]()
                var scanned = 0
                for case let url as URL in iterator {
                    try Task.checkCancellation()
                    scanned += 1
                    if (try? url.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink) == true {
                        iterator.skipDescendants()
                    }
                    if url.lastPathComponent.localizedCaseInsensitiveContains(name) { hits.append(url) }
                    if hits.count >= 2000 || scanned >= 100_000 { break }
                }
                return (hits, scanned, failure?.localizedDescription)
            }
            do {
                let (urls, count, warning) = try await withTaskCancellationHandler(
                    operation: { try await walk.value }, onCancel: { walk.cancel() })
                try Task.checkCancellation()
                results = urls
                message =
                    "\(urls.count) matches in \(count) items checked. Limit 2,000 matches or 100,000 items."
                    + (warning.map { " " + $0 } ?? "")
            } catch {
                if Task.isCancelled { return }
                message = error.localizedDescription
            }
            running = false
        }
    }
}
