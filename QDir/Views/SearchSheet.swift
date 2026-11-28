import QuickLookUI
import SwiftUI

struct SearchSheet: View {
    let root: URL, hidden: Bool, navigate: (URL) -> Void
    @StateObject private var search = SpotlightSearch()
    @State private var term = ""
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading) {
            Text("Find in " + root.path).font(.headline).lineLimit(1)
            HStack {
                TextField("Filename contains", text: $term).onSubmit {
                    search.search(term, under: root, hidden: hidden)
                }
                Button("Search") { search.search(term, under: root, hidden: hidden) }.disabled(term.isEmpty)
                if search.running { Button("Stop") { search.stop() } }
            }
            List(search.results, id: \.self) { url in
                Button(url.path) {
                    navigate(url)
                    dismiss()
                }.buttonStyle(.plain)
            }
            HStack {
                Text(search.message).font(.caption)
                Spacer()
                Button("Done") { dismiss() }
            }
        }.padding().frame(minWidth: 520, minHeight: 350).onDisappear { search.stop() }
    }
}
struct EmbeddedPreview: NSViewRepresentable {
    var url: URL?
    func makeNSView(context: Context) -> QLPreviewView { QLPreviewView(frame: .zero, style: .compact)! }
    func updateNSView(_ view: QLPreviewView, context: Context) { view.previewItem = url as NSURL? }
    static func dismantleNSView(_ view: QLPreviewView, coordinator: ()) { view.close() }
}
