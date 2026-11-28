import Foundation

struct SettingsProfile: Codable {
    var version = 1
    var theme: String, accent: String, defaultFolder: String, defaultLayout: String
    var restore: Bool, hidden: Bool, breadcrumbs: Bool, foldersFirst: Bool, status: Bool, monitor: Bool
    var fontSize: Double, rowHeight: Double, iconScale: Double

    init(_ defaults: UserDefaults) {
        theme = defaults.string(forKey: "theme") ?? "System"
        accent = defaults.string(forKey: "accent") ?? "Blue"
        defaultFolder = defaults.string(forKey: "defaultFolder") ?? ""
        defaultLayout = defaults.string(forKey: "defaultLayout") ?? Layout.quad.rawValue
        func flag(_ key: String, _ fallback: Bool) -> Bool {
            defaults.object(forKey: key) as? Bool ?? fallback
        }
        func number(_ key: String, _ fallback: Double) -> Double {
            defaults.object(forKey: key) as? Double ?? fallback
        }
        restore = flag("restore", true)
        hidden = flag("hidden", false)
        breadcrumbs = flag("breadcrumbs", false)
        foldersFirst = flag("foldersFirst", true)
        status = flag("status", true)
        monitor = flag("monitor", true)
        fontSize = number("fontSize", 12)
        rowHeight = number("rowHeight", 22)
        iconScale = number("iconScale", 1)
    }
    func apply(_ defaults: UserDefaults) throws {
        guard version == 1, ["System", "Light", "Dark"].contains(theme),
            ["Red", "Blue", "Green", "Orange", "Purple"].contains(accent),
            Layout(rawValue: defaultLayout) != nil, defaultFolder.isEmpty || defaultFolder.hasPrefix("/"),
            !defaultFolder.utf8.contains(0),
            (10...22).contains(fontSize), (17...42).contains(rowHeight), (0.5...2).contains(iconScale)
        else { throw Failure("Invalid settings profile.") }
        for (key, value) in [
            "theme": theme, "accent": accent, "defaultFolder": defaultFolder, "defaultLayout": defaultLayout,
        ] { defaults.set(value, forKey: key) }
        for (key, value) in [
            "restore": restore, "hidden": hidden, "breadcrumbs": breadcrumbs, "foldersFirst": foldersFirst,
            "status": status, "monitor": monitor,
        ] { defaults.set(value, forKey: key) }
        for (key, value) in ["fontSize": fontSize, "rowHeight": rowHeight, "iconScale": iconScale] {
            defaults.set(value, forKey: key)
        }
    }
}
