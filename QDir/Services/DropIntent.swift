import AppKit

enum DropIntent {
    static func isSameFolderDrop(_ urls: [URL], into folder: URL) -> Bool {
        urls.contains {
            $0.isFileURL
                && $0.deletingLastPathComponent().standardizedFileURL == folder.standardizedFileURL
        }
    }
    static func move(
        _ urls: [URL], into folder: URL, option: Bool, allowed: NSDragOperation = [.copy, .move]
    ) -> Bool {
        guard !option, allowed.contains(.move), !urls.isEmpty else { return false }
        var volume = stat()
        guard stat(folder.path, &volume) == 0 else { return false }
        return urls.allSatisfy { url in
            var source = stat()
            return url.isFileURL && lstat(url.path, &source) == 0 && source.st_dev == volume.st_dev
        }
    }
}
