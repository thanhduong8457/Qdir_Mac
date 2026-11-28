import SwiftUI

struct ColorRules: View {
    @ObservedObject var desk: Desk
    @Environment(\.dismiss) var dismiss
    @State private var rule = ColorRule()
    var body: some View {
        VStack(alignment: .leading) {
            Text("File Color Rules").font(.headline)
            List(desk.state.rules ?? []) { existing in
                HStack {
                    Text(existing.field.rawValue + " · " + existing.pattern)
                    Spacer()
                    Text(
                        [existing.foreground, existing.background].filter { !$0.isEmpty }.joined(
                            separator: " / "))
                    Button("Remove") { desk.state.rules?.removeAll { $0.id == existing.id } }
                }
            }
            Picker("Match", selection: $rule.field) {
                ForEach(ColorRule.Field.allCases, id: \.self) {
                    Text($0 == .extensionName ? "Extension" : $0.rawValue.capitalized)
                }
            }
            TextField("Filename, extension or type pattern", text: $rule.pattern)
            Picker("Text", selection: $rule.foreground) { colors }
            Picker("Background", selection: $rule.background) { colors }
            HStack {
                Button("Add Rule") {
                    desk.state.rules = (desk.state.rules ?? []) + [rule]
                    rule = ColorRule()
                }.disabled(rule.pattern.isEmpty || (rule.foreground.isEmpty && rule.background.isEmpty))
                Spacer()
                Button("Done") { dismiss() }
            }
        }.padding().frame(width: 460, height: 370)
    }
    @ViewBuilder var colors: some View {
        Text("System").tag("")
        ForEach(palette.keys.sorted(), id: \.self) { Text($0) }
    }
}
