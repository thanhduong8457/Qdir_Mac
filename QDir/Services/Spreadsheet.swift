import Foundation

enum Spreadsheet {
    static func write(_ items: [Entry], columns: [String], to url: URL) throws {
        guard items.count < 1_048_576 else {
            throw Failure("A worksheet supports at most 1,048,576 rows including the header.")
        }
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent("QDir-XLSX-" + UUID().uuidString)
        try fm.createDirectory(at: temp, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: temp) }
        func part(_ name: String, _ xml: String) throws {
            let file = temp.appendingPathComponent(name)
            try fm.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
            try xml.write(to: file, atomically: false, encoding: .utf8)
        }
        let rel = "http://schemas.openxmlformats.org/package/2006/relationships"
        let office = "http://schemas.openxmlformats.org/officeDocument/2006/relationships"
        let sheet = "http://schemas.openxmlformats.org/spreadsheetml/2006/main"
        try part(
            "[Content_Types].xml",
            "<Types xmlns=\"http://schemas.openxmlformats.org/package/2006/content-types\"><Default Extension=\"rels\" ContentType=\"application/vnd.openxmlformats-package.relationships+xml\"/><Override PartName=\"/xl/workbook.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml\"/><Override PartName=\"/xl/worksheets/sheet1.xml\" ContentType=\"application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml\"/></Types>"
        )
        try part(
            "_rels/.rels",
            "<Relationships xmlns=\"\(rel)\"><Relationship Id=\"r1\" Type=\"\(office)/officeDocument\" Target=\"xl/workbook.xml\"/></Relationships>"
        )
        try part(
            "xl/workbook.xml",
            "<workbook xmlns=\"\(sheet)\" xmlns:r=\"\(office)\"><sheets><sheet name=\"Listing\" sheetId=\"1\" r:id=\"r1\"/></sheets></workbook>"
        )
        try part(
            "xl/_rels/workbook.xml.rels",
            "<Relationships xmlns=\"\(rel)\"><Relationship Id=\"r1\" Type=\"\(office)/worksheet\" Target=\"worksheets/sheet1.xml\"/></Relationships>"
        )
        func row(_ values: [String]) throws -> String {
            try "<row>"
                + values.map { value in
                    guard value.utf16.count <= 32767 else {
                        throw Failure("A worksheet cell exceeds 32,767 characters.")
                    }
                    let escaped = String(
                        value.unicodeScalars.filter { $0.value >= 32 || [9, 10, 13].contains($0.value) }
                    ).replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;")
                        .replacingOccurrences(of: ">", with: "&gt;")
                    return "<c t=\"inlineStr\"><is><t xml:space=\"preserve\">" + escaped + "</t></is></c>"
                }.joined() + "</row>"
        }
        var xml = try "<worksheet xmlns=\"\(sheet)\"><sheetData>" + row(columns)
        for item in items {
            try Task.checkCancellation()
            xml += try row(columns.map { Reports.value(item, $0) })
        }
        try part("xl/worksheets/sheet1.xml", xml + "</sheetData></worksheet>")
        let zip = Process()
        zip.executableURL = URL(fileURLWithPath: "/usr/bin/zip")
        zip.currentDirectoryURL = temp
        zip.arguments = ["-q", "-r", "listing.xlsx", "[Content_Types].xml", "_rels", "xl"]
        try zip.run()
        zip.waitUntilExit()
        guard zip.terminationStatus == 0 else {
            throw Failure("The system ZIP utility could not assemble the workbook.")
        }
        try Data(contentsOf: temp.appendingPathComponent("listing.xlsx"), options: .mappedIfSafe).write(
            to: url, options: .atomic)
    }
}

extension Spreadsheet {
    static var legacyConverter: URL? {
        let path = "/Applications/LibreOffice.app/Contents/MacOS/soffice"
        return FileManager.default.isExecutableFile(atPath: path) ? URL(fileURLWithPath: path) : nil
    }

    static func writeLegacy(_ items: [Entry], columns: [String], to destination: URL) throws {
        guard let converter = legacyConverter else {
            throw Failure("Legacy XLS export requires LibreOffice in Applications.")
        }
        guard items.count < 65536 else {
            throw Failure("Excel 97–2003 supports 65,536 rows including the header.")
        }
        let fm = FileManager.default
        let temp = fm.temporaryDirectory.appendingPathComponent("QDir-XLS-" + UUID().uuidString)
        try fm.createDirectory(at: temp, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: temp) }
        let input = temp.appendingPathComponent("listing.xlsx")
        try write(items, columns: columns, to: input)
        let process = Process()
        process.executableURL = converter
        process.arguments = [
            "-env:UserInstallation=" + temp.appendingPathComponent("profile").absoluteString, "--headless",
            "--convert-to", "xls:MS Excel 97", "--outdir", temp.path, input.path,
        ]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice
        try process.run()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw Failure("LibreOffice could not convert the workbook.")
        }
        let result = try Data(contentsOf: temp.appendingPathComponent("listing.xls"), options: .mappedIfSafe)
        guard result.starts(with: [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]) else {
            throw Failure("Converter returned an invalid compound workbook.")
        }
        try result.write(to: destination, options: .atomic)
    }
}
