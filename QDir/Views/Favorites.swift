import SwiftUI

struct FavoritesEditor: View {
    @ObservedObject var desk: Desk
    @Environment(\.dismiss) var dismiss
    @State private var selected: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Favorites").font(.title2)
            List(desk.state.favorites, id: \.self, selection: $selected) { path in
                VStack(alignment: .leading) {
                    Text(path)
                    if let group = desk.state.favoriteGroups?[path], !group.isEmpty {
                        Text(group).font(.caption).foregroundStyle(.secondary)
                    }
                }.tag(path).draggable(path)
                    .dropDestination(for: String.self) { paths, _ in
                        guard let source = paths.first,
                            let from = desk.state.favorites.firstIndex(of: source),
                            let to = desk.state.favorites.firstIndex(of: path), from != to
                        else { return false }
                        desk.state.favorites.move(
                            fromOffsets: IndexSet(integer: from), toOffset: to + (from < to ? 1 : 0))
                        return true
                    }
            }
            HStack {
                Button("Category…") {
                    guard let selected,
                        let name = prompt(
                            "Favorite category", value: desk.state.favoriteGroups?[selected] ?? "")
                    else { return }
                    var groups = desk.state.favoriteGroups ?? [:]
                    groups[selected] = name
                    desk.state.favoriteGroups = groups
                }.disabled(selected == nil)
                Button("Remove") {
                    if let selected {
                        desk.state.favorites.removeAll { $0 == selected }
                        desk.state.favoriteGroups?[selected] = nil
                        self.selected = nil
                    }
                }.disabled(selected == nil)
                Spacer()
                Button("Done") { dismiss() }.keyboardShortcut(.defaultAction)
            }
        }.padding().frame(minWidth: 430, minHeight: 300)
    }
}
