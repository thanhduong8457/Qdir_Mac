import Foundation

actor WorkspaceStore {
    private let url: URL
    init(directory: URL? = nil) {
        let fm = FileManager.default
        let base =
            directory
            ?? fm.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0].appendingPathComponent(
                "QDir", isDirectory: true)
        url = base.appendingPathComponent("Last.qdirworkspace")
    }
    func read() throws -> Data? {
        guard FileManager.default.fileExists(atPath: url.path) else { return nil }
        guard (try url.resourceValues(forKeys: [.fileSizeKey]).fileSize ?? Int.max) <= 8_000_000 else {
            throw Failure("Saved session exceeds 8 MB.")
        }
        let data = try Data(contentsOf: url)
        _ = try Workspace.load(data)
        return data
    }
    func write(_ data: Data) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true,
            attributes: [.posixPermissions: 0o700])
        try data.write(to: url, options: .atomic)
    }
}
