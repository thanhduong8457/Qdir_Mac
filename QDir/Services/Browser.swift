import Darwin
import Foundation

struct Entry: Identifiable, Hashable {
    let url: URL, directory: Bool, package: Bool, link: Bool, size: Int, modified: Date
    var id: URL { url }
    let name: String
    var extra = [String: String]()
    var kind: String { directory ? "Folder" : url.pathExtension }
    static let keys: Set<URLResourceKey> = [
        .isDirectoryKey, .isPackageKey, .isSymbolicLinkKey, .fileSizeKey, .contentModificationDateKey,
    ]
    init(_ url: URL) throws {
        let v = try url.resourceValues(forKeys: Self.keys)
        self.url = url
        name = url.lastPathComponent
        directory = v.isDirectory == true
        package = v.isPackage == true
        link = v.isSymbolicLink == true
        size = v.fileSize ?? 0
        modified = v.contentModificationDate ?? .distantPast
    }
    mutating func loadMetadata(_ columns: Set<String>) {
        if !columns.isDisjoint(with: ["Created", "Accessed", "Tags"]) {
            var keys = Set<URLResourceKey>()
            if columns.contains("Created") { keys.insert(.creationDateKey) }
            if columns.contains("Accessed") { keys.insert(.contentAccessDateKey) }
            if columns.contains("Tags") { keys.insert(.tagNamesKey) }
            if let v = try? url.resourceValues(forKeys: keys) {
                extra["Created"] = v.creationDate?.formatted()
                extra["Accessed"] = v.contentAccessDate?.formatted()
                extra["Tags"] = v.tagNames?.joined(separator: ", ")
            }
        }
        if !columns.isDisjoint(with: ["Owner", "Permissions"]),
            let a = try? FileManager.default.attributesOfItem(atPath: url.path)
        {
            extra["Owner"] = a[.ownerAccountName] as? String
            if let mask = a[.posixPermissions] as? NSNumber {
                extra["Permissions"] = String(mask.intValue, radix: 8)
            }
        }
    }

}
protocol Browsing { func entries(_ url: URL, hidden: Bool, recursive: Bool) throws -> [Entry] }
struct Browser: Browsing {
    static func path(_ raw: String) throws -> URL {
        let s = (raw as NSString).expandingTildeInPath
        guard s.hasPrefix("/"), !s.utf8.contains(0) else {
            throw Failure("Enter an absolute path or start with ~.")
        }
        return URL(fileURLWithPath: s).standardizedFileURL
    }
    func entries(_ url: URL, hidden: Bool, recursive: Bool) throws -> [Entry] {
        try entries(url, hidden: hidden, recursive: recursive, columns: [])
    }
    func entries(_ url: URL, hidden: Bool, recursive: Bool, columns: Set<String>) throws -> [Entry] {
        var options: FileManager.DirectoryEnumerationOptions = [.skipsPackageDescendants]
        if !hidden { options.insert(.skipsHiddenFiles) }
        if !recursive { options.insert(.skipsSubdirectoryDescendants) }
        var failure: Error?
        guard
            let walk = FileManager.default.enumerator(
                at: url, includingPropertiesForKeys: Array(Entry.keys), options: options,
                errorHandler: { _, error in
                    failure = error
                    return false
                })
        else { throw Failure("Cannot read this folder.") }
        var result = [Entry]()
        for case let u as URL in walk {
            try Task.checkCancellation()
            var entry = try Entry(u)
            if !columns.isEmpty { entry.loadMetadata(columns) }
            if entry.link { walk.skipDescendants() }
            result.append(entry)
        }
        if let failure { throw failure }
        return result
    }
    static func visible(_ items: [Entry], tab: Tab, foldersFirst: Bool = true) throws -> [Entry] {
        let q = tab.filter
        var check: (Entry) -> Bool = { _ in true }
        if q.hasPrefix("re:") {
            let regex = try NSRegularExpression(pattern: String(q.dropFirst(3)), options: [.caseInsensitive])
            check = {
                regex.firstMatch(in: $0.name, range: NSRange($0.name.startIndex..., in: $0.name)) != nil
            }
        } else if q.hasPrefix("ext:") {
            check = { $0.url.pathExtension.caseInsensitiveCompare(String(q.dropFirst(4))) == .orderedSame }
        } else if q.hasPrefix("type:") {
            let type = q.dropFirst(5).lowercased()
            check = {
                type == "file" ? !$0.directory : type == "link" ? $0.link : $0.kind.lowercased() == type
            }
        } else if q.hasPrefix("size:") {
            let bounds = String(q.dropFirst(5)).components(separatedBy: "..")
            guard bounds.count == 2, let min = Int(bounds[0].isEmpty ? "0" : bounds[0]),
                let max = Int(bounds[1].isEmpty ? String(Int.max) : bounds[1]), min >= 0, max >= min
            else {
                throw Failure("Use size:min..max in bytes. Either bound may be empty.")
            }
            check = { !$0.directory && (min...max).contains($0.size) }
        } else if q.hasPrefix("date:") {
            let bounds = String(q.dropFirst(5)).components(separatedBy: "..")
            let formatter = DateFormatter()
            formatter.locale = Locale(identifier: "en_US_POSIX")
            formatter.calendar = Calendar(identifier: .gregorian)
            formatter.dateFormat = "yyyy-MM-dd"
            guard bounds.count == 2,
                let start = bounds[0].isEmpty ? Date.distantPast : formatter.date(from: bounds[0]),
                let end = bounds[1].isEmpty ? Date.distantFuture : formatter.date(from: bounds[1]),
                start <= end
            else { throw Failure("Use date:YYYY-MM-DD..YYYY-MM-DD.") }
            let until = Calendar.current.date(byAdding: .day, value: 1, to: end) ?? end
            check = { $0.modified >= start && $0.modified < until }
        } else if q.hasPrefix("tag:") {
            let tag = String(q.dropFirst(4))
            check = {
                (try? $0.url.resourceValues(forKeys: [.tagNamesKey]).tagNames)?.contains(where: {
                    $0.caseInsensitiveCompare(tag) == .orderedSame
                }) == true
            }
        } else if q == "hidden:true" || q == "hidden:false" {
            let hidden = q == "hidden:true"
            check = { ((try? $0.url.resourceValues(forKeys: [.isHiddenKey]).isHidden) == true) == hidden }
        } else if q.contains("*") || q.contains("?") {
            check = { fnmatch(q.lowercased(), $0.name.lowercased(), 0) == 0 }
        } else if !q.isEmpty {
            check = { $0.name.localizedCaseInsensitiveContains(q) }
        }
        return items.filter(check).sorted { a, b in
            if foldersFirst && a.directory != b.directory { return a.directory }
            let (l, r) = tab.descending ? (b, a) : (a, b)
            switch tab.order {
            case .size where l.size != r.size: return l.size < r.size
            case .modified where l.modified != r.modified: return l.modified < r.modified
            case .kind where l.kind != r.kind:
                return l.kind.localizedStandardCompare(r.kind) == .orderedAscending
            case .path: return l.url.path.localizedStandardCompare(r.url.path) == .orderedAscending
            case .created, .accessed, .owner, .permissions, .tags, .hidden, .folderSize, .itemCount, .suffix:
                let col = tab.order.rawValue.capitalized
                let a = Reports.value(l, col)
                let b = Reports.value(r, col)
                if a != b { return a.localizedStandardCompare(b) == .orderedAscending }
                fallthrough
            default: return l.name.localizedStandardCompare(r.name) == .orderedAscending
            }
        }
    }
}
