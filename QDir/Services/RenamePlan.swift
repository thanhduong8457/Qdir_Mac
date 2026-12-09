import Foundation

struct RenamePlan {
    struct Item { let source: URL, destination: URL }
    let items: [Item]
    init(source: URL, to name: String) throws {
        let destination = try FileOperationService.child(name, in: source.deletingLastPathComponent())
        guard !FileOperationService.exists(destination) else {
            throw Failure("Conflicting destination: " + destination.path)
        }
        items = [Item(source: source, destination: destination)]
    }
    init(urls: [URL], find: String, replacement: String) throws {
        guard !find.isEmpty else { throw Failure("Enter text to replace.") }
        var planned = [Item]()
        var names = Set<String>()
        for source in urls {
            let old = source.lastPathComponent
            let new = old.replacingOccurrences(of: find, with: replacement)
            guard new != old else { continue }
            let dest = try FileOperationService.child(new, in: source.deletingLastPathComponent())
            guard names.insert(dest.path.precomposedStringWithCanonicalMapping.lowercased()).inserted,
                !FileOperationService.exists(dest)
            else { throw Failure("Conflicting destination: " + dest.path) }
            planned.append(Item(source: source, destination: dest))
        }
        guard !planned.isEmpty else { throw Failure("No selected filenames match.") }
        items = planned
    }
}
