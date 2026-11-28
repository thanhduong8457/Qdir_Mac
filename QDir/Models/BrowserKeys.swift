import Foundation

enum BrowserKeys {
    static let functions = [120: 2, 99: 3, 118: 4, 96: 5, 97: 6, 98: 7, 100: 8, 101: 9]
    static let actions = [
        "Rename", "Search", "Quick Look", "Refresh", "Information", "New Folder", "Duplicate", "Trash",
    ]
    static func action(keyCode: Int, defaults: UserDefaults = .standard) -> String? {
        guard let number = functions[keyCode] else { return nil }
        if let override = defaults.string(forKey: "functionKey" + String(number)) {
            return actions.contains(override) ? override : nil
        }
        if defaults.bool(forKey: "windowsKeys") { return [2: "Rename", 3: "Search", 5: "Refresh"][number] }
        return nil
    }
}
