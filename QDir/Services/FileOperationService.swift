import Darwin
import Foundation

enum Action { case copy, move, duplicate, trash, delete, link, alias }
struct Relocation {
    let current: URL, previous: URL
    private let device: dev_t, inode: ino_t, size: off_t, modified: timespec

    init(current: URL, previous: URL) throws {
        var info = stat()
        guard lstat(current.path, &info) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        self.current = current
        self.previous = previous
        device = info.st_dev
        inode = info.st_ino
        size = info.st_size
        modified = info.st_mtimespec
    }

    func reverse() throws -> Self {
        let actual = try Self(current: current, previous: previous)
        guard device == actual.device, inode == actual.inode, size == actual.size,
            modified.tv_sec == actual.modified.tv_sec, modified.tv_nsec == actual.modified.tv_nsec
        else {
            throw Failure("The item changed since the move. Its current location was preserved.")
        }
        try FileOperationService.commit(current, to: previous)
        return try Self(current: previous, previous: current)
    }
}
protocol Operating: Sendable {
    func perform(_ action: Action, source: URL, destination: URL, name: String?) async throws -> URL?
}
actor FileOperationService: Operating {
    private let fm = FileManager.default
    static func child(_ name: String, in parent: URL) throws -> URL {
        guard !name.isEmpty, name != ".", name != "..", !name.contains("/"), !name.utf8.contains(0) else {
            throw Failure("Enter a single filename.")
        }
        return parent.appendingPathComponent(name)
    }
    static func exists(_ url: URL) -> Bool {
        var info = stat()
        return lstat(url.path, &info) == 0
    }
    static func available(_ url: URL) -> URL {
        var count = 2
        var candidate = url
        while exists(candidate) {
            let ext = url.pathExtension
            let stem = ext.isEmpty ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
            candidate = url.deletingLastPathComponent().appendingPathComponent(
                "\(stem) \(count)" + (ext.isEmpty ? "" : "." + ext))
            count += 1
        }
        return candidate
    }
    static func commit(_ from: URL, to: URL) throws {
        guard renamex_np(from.path, to.path, UInt32(RENAME_EXCL)) == 0 else {
            let code = errno
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(code))
        }
    }
    private static func preserveLinkModes(from source: URL, to copy: URL, mode: mode_t) throws {
        func link(_ input: URL, _ output: URL) throws {
            var s = stat()
            var d = stat()
            guard lstat(input.path, &s) == 0, lstat(output.path, &d) == 0, (d.st_mode & S_IFMT) == S_IFLNK
            else {
                throw Failure("A copied symbolic link is unavailable.")
            }
            if s.st_mode != d.st_mode && lchmod(output.path, s.st_mode & 0o7777) != 0 {
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
            }
        }
        if (mode & S_IFMT) == S_IFLNK {
            try link(source, copy)
            return
        }
        guard (mode & S_IFMT) == S_IFDIR else { return }
        let root = source.resolvingSymlinksInPath().standardizedFileURL
        var failure: Error?
        guard
            let walk = FileManager.default.enumerator(
                at: root, includingPropertiesForKeys: [.isSymbolicLinkKey],
                errorHandler: { _, e in
                    failure = e
                    return false
                })
        else {
            throw Failure("Cannot verify copied symbolic links.")
        }
        for case let child as URL in walk {
            try Task.checkCancellation()
            if try child.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink == true {
                walk.skipDescendants()
                let suffix = child.pathComponents.suffix(walk.level).joined(separator: "/")
                try link(child, copy.appendingPathComponent(suffix))
            }
        }
        if let failure { throw failure }
    }
    func replace(_ action: Action, source: URL, destination: URL, existing: URL) async throws -> URL? {
        guard source.standardizedFileURL != existing.standardizedFileURL else {
            throw Failure("The source and destination are the same item.")
        }
        var a = stat()
        var b = stat()
        guard lstat(source.path, &a) == 0, lstat(existing.path, &b) == 0 else {
            throw Failure("The source or destination changed.")
        }
        guard a.st_dev != b.st_dev || a.st_ino != b.st_ino else {
            throw Failure("Both paths identify the same item.")
        }
        let backup = Self.available(
            try Self.child(existing.lastPathComponent + " (previous)", in: destination))
        try Self.commit(existing, to: backup)
        do {
            return try await perform(
                action, source: source, destination: destination, name: existing.lastPathComponent)
        } catch {
            let message = error.localizedDescription
            do { try Self.commit(backup, to: existing) } catch {
                throw Failure(message + " Previous destination preserved at " + backup.path)
            }
            throw Failure(message)
        }
    }
    func create(_ name: String, in folder: URL, directory: Bool) throws {
        let url = try Self.child(name, in: folder)
        if directory {
            try fm.createDirectory(at: url, withIntermediateDirectories: false)
        } else {
            try Data().write(to: url, options: .withoutOverwriting)
        }
    }
    func perform(_ action: Action, source: URL, destination: URL, name: String? = nil) async throws -> URL? {
        try await perform(action, source: source, destination: destination, name: name, report: { _ in })
    }
    func perform(
        _ action: Action, source: URL, destination: URL, name: String?,
        report: @escaping @Sendable (TransferUpdate) -> Void
    ) async throws -> URL? {
        try Task.checkCancellation()
        guard source.isFileURL, destination.isFileURL else { throw Failure("Use local file URLs.") }
        var info = stat()
        guard lstat(source.path, &info) == 0 else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
        if action == .delete {
            try fm.removeItem(at: source)
            return nil
        }
        if action == .trash {
            var result: NSURL?
            try fm.trashItem(at: source, resultingItemURL: &result)
            return result as URL?
        }
        var target = try Self.child(name ?? source.lastPathComponent, in: destination)
        if action == .duplicate { target = Self.available(target) }
        if (info.st_mode & S_IFMT) == S_IFDIR {
            let origin = source.resolvingSymlinksInPath().standardizedFileURL.pathComponents
            let dest = destination.resolvingSymlinksInPath().standardizedFileURL.pathComponents
            guard !dest.starts(with: origin) else {
                throw Failure("A folder cannot be transferred into itself.")
            }
            // Physical identity also catches case-insensitive spellings and alternate mount paths.
            var ancestor = destination.resolvingSymlinksInPath().standardizedFileURL
            while true {
                var a = stat()
                if stat(ancestor.path, &a) == 0, a.st_ino == info.st_ino, a.st_dev == info.st_dev {
                    throw Failure("Destination is inside the source.")
                }
                let parent = ancestor.deletingLastPathComponent()
                if parent.path == ancestor.path || ancestor.path == "/" { break }
                ancestor = parent
            }
        }
        switch action {
        case .move:
            do { try Self.commit(source, to: target) } catch let error as NSError
                where error.domain == NSPOSIXErrorDomain && error.code == Int(EXDEV)
            {
                let before = try TreeSignature.read(source)
                _ = try await perform(
                    .copy, source: source, destination: destination, name: target.lastPathComponent,
                    report: report)
                do {
                    try before.verify(target)
                    try Task.checkCancellation()
                    let holding = source.deletingLastPathComponent().appendingPathComponent(
                        ".qdir-move-" + UUID().uuidString)
                    try Self.commit(source, to: holding)
                    do {
                        try before.verify(holding)
                        try before.verify(target)
                        try Task.checkCancellation()
                    } catch {
                        let reason = error.localizedDescription
                        do { try Self.commit(holding, to: source) } catch {
                            throw Failure(reason + " Recover the original from " + holding.path)
                        }
                        throw Failure(reason)
                    }
                    do { try fm.removeItem(at: holding) } catch {
                        throw Failure(
                            "Verified destination committed. Remaining source data is at " + holding.path
                                + ": " + error.localizedDescription)
                    }
                } catch { throw Failure("Destination copy exists. " + error.localizedDescription) }
            }
        case .link: try fm.createSymbolicLink(at: target, withDestinationURL: source)
        case .alias:
            let bookmark = try source.bookmarkData(
                options: .suitableForBookmarkFile, includingResourceValuesForKeys: nil, relativeTo: nil)
            let temp = destination.appendingPathComponent(".qdir-" + UUID().uuidString)
            try URL.writeBookmarkData(bookmark, to: temp)
            defer { try? fm.removeItem(at: temp) }
            try Self.commit(temp, to: target)
        case .copy, .duplicate:
            let staging = destination.appendingPathComponent(".qdir-" + UUID().uuidString)
            try fm.createDirectory(
                at: staging, withIntermediateDirectories: false, attributes: [.posixPermissions: 0o700])
            defer { try? fm.removeItem(at: staging) }
            let payload = staging.appendingPathComponent("item")
            if (info.st_mode & S_IFMT) == S_IFREG {
                try LocalCopy.regular(from: source, to: payload, size: info.st_size, report: report)
            } else {
                try fm.copyItem(at: source, to: payload)
                try Self.preserveLinkModes(from: source, to: payload, mode: info.st_mode)
            }
            try Task.checkCancellation()
            try Self.commit(payload, to: target)
        default: break
        }
        return target
    }
}
