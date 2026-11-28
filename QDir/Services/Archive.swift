import Foundation

enum Archive {
    static func listing(_ url: URL) throws -> String {
        let info = try url.resourceValues(forKeys: [.isRegularFileKey, .fileSizeKey])
        guard url.isFileURL, info.isRegularFile == true, url.pathExtension.lowercased() == "zip",
            let size = info.fileSize, size <= 512 * 1024 * 1024
        else { throw Failure("Choose a ZIP file of 512 MB or less.") }
        let process = Process()
        let output = Pipe()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        process.arguments = ["-Z1", url.path]
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        defer { try? output.fileHandleForReading.close() }
        var bytes = Data()
        while let part = try output.fileHandleForReading.read(upToCount: 8192), !part.isEmpty {
            if bytes.count + part.count > 1_000_000 || Task.isCancelled {
                process.terminate()
                try? output.fileHandleForReading.close()
                process.waitUntilExit()
                throw Failure("ZIP listing cancelled or larger than 1 MB.")
            }
            bytes.append(part)
        }
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw Failure("The system archive reader could not list this ZIP.")
        }
        return String(decoding: bytes, as: UTF8.self)
    }
}
