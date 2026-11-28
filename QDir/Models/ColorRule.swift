import Darwin
import Foundation

struct ColorRule: Identifiable, Codable, Equatable {
    enum Field: String, Codable, CaseIterable { case name, kind, extensionName }
    var id = UUID()
    var field = Field.name, pattern = "*", foreground = "", background = ""
    func matches(_ item: Entry) -> Bool {
        let text: String
        switch field {
        case .name: text = item.name
        case .kind: text = item.kind
        case .extensionName: text = item.url.pathExtension
        }
        return !pattern.isEmpty && fnmatch(pattern.lowercased(), text.lowercased(), 0) == 0
    }
}
