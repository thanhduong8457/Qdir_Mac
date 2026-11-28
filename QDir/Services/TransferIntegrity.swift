import CryptoKit
import Darwin
import Foundation

struct MetadataSignature: Equatable {
    let modifiedSeconds: Int, modifiedNanos: Int, permissions: mode_t
    let attributes: [String: Data]
    let acl: String
    init(fd: Int32, info: stat) throws {
        modifiedSeconds = info.st_mtimespec.tv_sec
        modifiedNanos = info.st_mtimespec.tv_nsec
        permissions = info.st_mode
        let length = flistxattr(fd, nil, 0, 0)
        guard length >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        var names = [CChar](repeating: 0, count: length)
        var values = [String: Data]()
        if length > 0 {
            guard flistxattr(fd, &names, length, 0) == length else {
                throw Failure("Extended attributes changed during verification.")
            }
            for bytes in names.split(separator: 0) {
                let name = String(decoding: bytes.map { UInt8(bitPattern: $0) }, as: UTF8.self)
                let count = fgetxattr(fd, name, nil, 0, 0, 0)
                guard count >= 0, count <= 64 * 1024 * 1024 else {
                    throw Failure("Extended attribute could not be safely verified.")
                }
                var data = Data(count: count)
                let received = data.withUnsafeMutableBytes {
                    fgetxattr(fd, name, $0.baseAddress, count, 0, 0)
                }
                guard received == count else {
                    throw Failure("Extended attribute changed during verification.")
                }
                values[name] = Data(SHA256.hash(data: data))
            }
        }
        // macOS manages this access-control attribute independently for each location.
        values.removeValue(forKey: "com.apple.macl")
        attributes = values
        errno = 0
        if let security = acl_get_fd_np(fd, ACL_TYPE_EXTENDED) {
            defer { acl_free(UnsafeMutableRawPointer(security)) }
            var length = 0
            guard let text = acl_to_text(security, &length) else {
                throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
            }
            defer { acl_free(text) }
            acl = String(cString: text)
        } else if [0, ENOENT, ENOTSUP].contains(errno) {
            acl = ""
        } else {
            throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno))
        }
    }
    init(url: URL, info: stat) throws {
        let flags = (info.st_mode & S_IFMT) == S_IFLNK ? O_SYMLINK : O_RDONLY | O_NOFOLLOW
        let fd = open(url.path, flags)
        guard fd >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        defer { close(fd) }
        try self.init(fd: fd, info: info)
    }
}
struct FileSignature: Equatable {
    var mode: mode_t, size: off_t, digest: Data, metadata: MetadataSignature

    static func read(_ url: URL) throws -> Self {
        var s = stat()
        guard lstat(url.path, &s) == 0, (s.st_mode & S_IFMT) == S_IFREG else {
            throw Failure("Verified cross-volume moves require a regular file.")
        }
        let fd = open(url.path, O_RDONLY | O_NOFOLLOW)
        guard fd >= 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        let handle = FileHandle(fileDescriptor: fd, closeOnDealloc: true)
        defer { try? handle.close() }
        var hasher = SHA256()
        while let block = try handle.read(upToCount: 1024 * 1024), !block.isEmpty {
            try Task.checkCancellation()
            hasher.update(data: block)
        }
        let attributes = try MetadataSignature(fd: fd, info: s)
        var after = stat()
        guard lstat(url.path, &after) == 0, after.st_dev == s.st_dev, after.st_ino == s.st_ino,
            after.st_ctimespec.tv_sec == s.st_ctimespec.tv_sec,
            after.st_ctimespec.tv_nsec == s.st_ctimespec.tv_nsec
        else {
            throw Failure("The file changed during verification.")
        }
        return Self(mode: s.st_mode, size: s.st_size, digest: Data(hasher.finalize()), metadata: attributes)
    }
}

enum TreeSignature: Equatable {
    case regular(FileSignature)
    case link(String, MetadataSignature)
    case directory([Data: Node])

    enum Node: Equatable {
        case file(FileSignature)
        case folder(MetadataSignature)
        case link(String, MetadataSignature)
    }

    static func read(_ url: URL) throws -> Self {
        let fm = FileManager.default
        var top = stat()
        guard lstat(url.path, &top) == 0 else { throw NSError(domain: NSPOSIXErrorDomain, code: Int(errno)) }
        switch top.st_mode & S_IFMT {
        case S_IFREG: return .regular(try FileSignature.read(url))
        case S_IFLNK:
            return .link(
                try fm.destinationOfSymbolicLink(atPath: url.path), try MetadataSignature(url: url, info: top)
            )
        case S_IFDIR: break
        default: throw Failure("Special filesystem objects cannot be moved across volumes.")
        }
        var walkError: Error?
        let root = url.resolvingSymlinksInPath().standardizedFileURL
        guard
            let walker = fm.enumerator(
                at: root, includingPropertiesForKeys: nil, options: [],
                errorHandler: { _, e in
                    walkError = e
                    return false
                })
        else { throw Failure("Cannot verify folder.") }
        var nodes: [Data: Node] = [Data(): .folder(try MetadataSignature(url: url, info: top))]
        for case let child as URL in walker {
            try Task.checkCancellation()
            var info = stat()
            guard lstat(child.path, &info) == 0, info.st_dev == top.st_dev else {
                throw Failure("An item vanished or the tree contains another mounted volume.")
            }
            // The enumerator may return /private/var for a root spelled /var.
            let key = Data(child.pathComponents.suffix(walker.level).joined(separator: "/").utf8)
            switch info.st_mode & S_IFMT {
            case S_IFREG: nodes[key] = .file(try FileSignature.read(child))
            case S_IFDIR: nodes[key] = .folder(try MetadataSignature(url: child, info: info))
            case S_IFLNK:
                walker.skipDescendants()
                nodes[key] = .link(
                    try fm.destinationOfSymbolicLink(atPath: child.path),
                    try MetadataSignature(url: child, info: info))
            default: throw Failure("The folder contains an unsupported filesystem object.")
            }
        }
        if let walkError { throw walkError }
        return .directory(nodes)
    }
}

extension TreeSignature {
    func verify(_ copy: URL) throws {
        let other = try Self.read(copy)
        guard self != other else { return }
        if case .directory(let a) = self, case .directory(let b) = other,
            let key = Set(a.keys).union(b.keys).first(where: { a[$0] != b[$0] })
        {
            let path = String(decoding: key, as: UTF8.self)
            if case .link(let sourcePath, let sourceMode)? = a[key],
                case .link(let destPath, let destMode)? = b[key]
            {
                throw Failure(
                    "Symbolic link verification differed at " + path + ": " + sourcePath + " ("
                        + String(sourceMode.permissions, radix: 8) + ") vs " + destPath + " ("
                        + String(destMode.permissions, radix: 8) + ")")
            }
            throw Failure("Verification differed at " + (path.isEmpty ? "(folder root)" : path))
        }
        throw Failure("Verification differed for " + copy.lastPathComponent)
    }
}
