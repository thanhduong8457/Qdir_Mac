import Foundation

enum ReportFormat: String, CaseIterable { case csv, txt, html, xlsx, xls }
struct Reports {
    static func value(_ item: Entry, _ column: String) -> String {
        switch column {
        case "Name": return item.name
        case "Size": return String(item.size)
        case "Kind": return item.kind
        case "Extension": return item.url.pathExtension
        case "Modified": return item.modified.formatted()
        case "Owner", "Created", "Accessed", "Permissions", "Tags", "Folder Size", "Item Count":
            return item.extra[column] ?? "—"
        case "Hidden": return item.name.hasPrefix(".") ? "Yes" : "No"
        default: return item.url.path
        }
    }
    static let optionalColumns = [
        "Size", "Kind", "Extension", "Modified", "Hidden", "Path", "Created", "Accessed", "Owner",
        "Permissions", "Tags", "Folder Size", "Item Count",
    ]
    static func render(_ items: [Entry], columns: [String], format: ReportFormat) -> String {
        let rows = [columns] + items.map { item in columns.map { value(item, $0) } }
        switch format {
        case .xlsx, .xls: preconditionFailure("Use Spreadsheet.write for binary exports")
        case .csv:
            return rows.map { row in
                row.map { value in
                    let first = value.trimmingCharacters(in: .whitespacesAndNewlines).first
                    let risky =
                        first.map { "=+-@".contains($0) } == true
                        || value.first.map { "\t\r\n".contains($0) } == true
                    return "\"" + (risky ? "'" : "") + value.replacingOccurrences(of: "\"", with: "\"\"")
                        + "\""
                }.joined(separator: ",")
            }.joined(separator: "\r\n") + "\r\n"
        case .txt: return rows.map { $0.joined(separator: "\t") }.joined(separator: "\n")
        case .html:
            let table = rows.map { row in
                "<tr>"
                    + row.map { cell in
                        let safe = cell.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(
                            of: "<", with: "&lt;"
                        ).replacingOccurrences(of: ">", with: "&gt;")
                        return "<td>" + safe + "</td>"
                    }.joined() + "</tr>"
            }.joined()
            return "<!doctype html><html><meta charset=\"utf-8\"><title>Directory listing</title><table>"
                + table + "</table></html>"
        }
    }
    struct FolderTotals {
        let files: Int, directories: Int, logical: Int, allocated: Int
        var summary: String {
            "\(files) files · \(directories) subfolders\n\(logical) logical bytes · \(allocated) allocated bytes"
        }
    }
    static func size(_ root: URL) throws -> String { try totals(root).summary }
    static func totals(_ root: URL) throws -> FolderTotals {
        guard !(try root.resourceValues(forKeys: [.isSymbolicLinkKey]).isSymbolicLink ?? false) else {
            throw Failure("Choose a directory, not a symbolic link.")
        }
        var logical = 0
        var allocated = 0
        var files = 0
        var dirs = 0
        var failure: Error?
        guard
            let iterator = FileManager.default.enumerator(
                at: root,
                includingPropertiesForKeys: [
                    .isDirectoryKey, .fileSizeKey, .fileAllocatedSizeKey, .isSymbolicLinkKey,
                ],
                errorHandler: { _, e in
                    failure = e
                    return false
                })
        else { throw Failure("Cannot enumerate folder.") }
        for case let url as URL in iterator {
            try Task.checkCancellation()
            let v = try url.resourceValues(forKeys: [
                .isDirectoryKey, .fileSizeKey, .fileAllocatedSizeKey, .isSymbolicLinkKey,
            ])
            if v.isSymbolicLink == true { iterator.skipDescendants() }
            if v.isDirectory == true && v.isSymbolicLink != true {
                dirs += 1
            } else {
                files += 1
                logical += v.fileSize ?? 0
                allocated += v.fileAllocatedSize ?? 0
            }
        }
        if let failure { throw failure }
        return FolderTotals(files: files, directories: dirs, logical: logical, allocated: allocated)
    }
}
