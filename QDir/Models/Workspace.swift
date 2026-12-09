import Foundation

enum Layout: String, Codable, CaseIterable {
    case single = "Single"
    case pair = "Two columns"
    case stacked = "Two rows"
    case left = "Pair on left"
    case right = "Pair on right"
    case above = "Pair above"
    case below = "Pair below"
    case columns = "Three columns"
    case rows = "Three rows"
    case quad = "Quad grid"
    case fourColumns = "Four columns"
    case fourRows = "Four rows"
    var count: Int {
        switch self {
        case .single: return 1
        case .pair, .stacked: return 2
        case .quad, .fourColumns, .fourRows: return 4
        default: return 3
        }
    }
}
enum Display: String, Codable, CaseIterable {
    case details, compact, small, medium, large, extraLarge, tiles, gallery
    var width: CGFloat {
        switch self {
        case .small: return 48
        case .medium: return 72
        case .large: return 100
        case .extraLarge, .gallery: return 140
        default: return 112
        }
    }
}
enum Order: String, Codable, CaseIterable {
    case name, size, modified, kind, path, created, accessed, owner, permissions, tags, hidden
    case folderSize = "folder size"
    case itemCount = "item count"
    case suffix = "extension"
}
enum TreeMode: String, Codable, CaseIterable { case hidden, shared, individual, locations }
struct Tab: Identifiable, Codable, Equatable {
    static let requiredColumns = ["Modified", "Size", "Kind"]
    var id = UUID()
    var history = [NSHomeDirectory()]
    var index = 0
    var path: String { history[index] }
    var title = "", pinned = false, locked = false, filter = "", descending = false
    var display = Display.details, order = Order.name
    var widths: [String: Double]?
    var columns = Self.requiredColumns
    mutating func requireDetailColumns() {
        let missing = Self.requiredColumns.filter { !columns.contains($0) }
        columns.insert(contentsOf: missing, at: 0)
    }
    mutating func visit(_ value: String) {
        guard !locked, path != value else { return }
        history = Array(history.prefix(index + 1)) + [value]
        index += 1
    }
}
struct Pane: Codable, Equatable {
    var tabs = [Tab()], active = 0, closed = [Tab]()
    var tab: Tab {
        get { tabs[active] }
        set { tabs[active] = newValue }
    }
    mutating func add(_ source: Tab) {
        var next = source
        next.id = UUID()
        tabs.append(next)
        active = tabs.count - 1
    }
    mutating func close(_ id: UUID) {
        guard let i = tabs.firstIndex(where: { $0.id == id }), !tabs[i].pinned else { return }
        let current = tab.id
        closed.append(tabs.remove(at: i))
        if tabs.isEmpty { tabs = [Tab()] }
        active = tabs.firstIndex { $0.id == current } ?? min(i, tabs.count - 1)
    }
}
struct Workspace: Codable, Equatable {
    var version = 1, layout = Layout.quad, active = 0
    var panes = (0..<4).map { _ in Pane() }
    var tree = TreeMode.locations, favorites = [String]()
    var rules: [ColorRule]?
    var favoriteGroups: [String: String]?
    var ratios: [String: Double]?
    var colors = [String: String]()
    static func load(_ data: Data) throws -> Self {
        guard data.count <= 8_000_000 else { throw Failure("Workspace exceeds 8 MB.") }
        var w = try JSONDecoder().decode(Self.self, from: data)
        guard w.version == 1, (w.ratios ?? [:]).values.allSatisfy({ $0 > 0 && $0 < 1 }), w.panes.count == 4,
            (0..<w.layout.count).contains(w.active),
            w.panes.allSatisfy({ $0.tabs.indices.contains($0.active) }),
            Set(w.panes.flatMap { $0.tabs.map(\.id) }).count == w.panes.flatMap(\.tabs).count,
            w.panes.flatMap({ $0.tabs + $0.closed }).allSatisfy({
                $0.history.indices.contains($0.index)
                    && $0.history.allSatisfy { $0.hasPrefix("/") && !$0.utf8.contains(0) }
                    && ($0.widths ?? [:]).values.allSatisfy({ (1...10000).contains($0) })
                    && Set($0.columns).count == $0.columns.count
                    && Set($0.columns).isSubset(of: Set(Reports.optionalColumns))
            })
        else { throw Failure("Unsupported or invalid workspace.") }
        for p in w.panes.indices {
            for t in w.panes[p].tabs.indices { w.panes[p].tabs[t].requireDetailColumns() }
            for t in w.panes[p].closed.indices { w.panes[p].closed[t].requireDetailColumns() }
        }
        return w
    }
}
struct Failure: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}
