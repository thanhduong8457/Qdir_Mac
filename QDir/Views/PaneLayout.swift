import SwiftUI

private indirect enum Branch {
    case pane(Int)
    case split(Axis, Double, Branch, Branch)
    static func line(_ axis: Axis, _ ids: [Int]) -> Branch {
        guard ids.count > 1 else { return .pane(ids[0]) }
        return .split(axis, 1 / Double(ids.count), .pane(ids[0]), line(axis, Array(ids.dropFirst())))
    }
    static func layout(_ mode: Layout) -> Branch {
        let h = Axis.horizontal
        let v = Axis.vertical
        switch mode {
        case .single: return .pane(0)
        case .pair, .columns, .fourColumns: return .line(h, Array(0..<mode.count))
        case .stacked, .rows, .fourRows: return .line(v, Array(0..<mode.count))
        case .left: return .split(h, 0.5, .line(v, [0, 1]), .pane(2))
        case .right: return .split(h, 0.5, .pane(0), .line(v, [1, 2]))
        case .above: return .split(v, 0.5, .line(h, [0, 1]), .pane(2))
        case .below: return .split(v, 0.5, .pane(0), .line(h, [1, 2]))
        case .quad: return .split(v, 0.5, .line(h, [0, 1]), .line(h, [2, 3]))
        }
    }
}

struct PaneLayout: View {
    @ObservedObject var desk: Desk
    var body: some View {
        if desk.maximized {
            Explorer(desk: desk, index: desk.state.active).id(desk.state.active)
        } else {
            branch(.layout(desk.state.layout), key: desk.state.layout.rawValue)
        }
    }
    private func branch(_ node: Branch, key: String) -> AnyView {
        switch node {
        case .pane(let i): return AnyView(Explorer(desk: desk, index: i).id(i))
        case .split(let axis, let fraction, let left, let right):
            let ratio = Binding<Double>(
                get: { desk.state.ratios?[key] ?? fraction },
                set: { next in
                    var saved = desk.state.ratios ?? [:]
                    saved[key] = next
                    desk.state.ratios = saved
                })
            return AnyView(
                PaneSplit(
                    axis: axis, ratio: ratio, first: branch(left, key: key + "0"),
                    second: branch(right, key: key + "1")))
        }
    }
}
private struct PaneSplit: View {
    let axis: Axis
    @Binding var ratio: Double
    let first: AnyView, second: AnyView
    @State private var initial: Double?
    var body: some View {
        GeometryReader { geo in
            let horizontal = axis == .horizontal
            let total = max(1, (horizontal ? geo.size.width : geo.size.height) - 5)
            let limit = min(0.4, (horizontal ? 110.0 : 75.0) / total)
            let effective = min(1 - limit, max(limit, ratio))
            let size = total * effective
            let handle = Rectangle().fill(Color(nsColor: .separatorColor))
                .frame(width: horizontal ? 5 : nil, height: horizontal ? nil : 5)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0, coordinateSpace: .global)
                        .onChanged { drag in
                            if initial == nil { initial = effective }
                            let delta = horizontal ? drag.translation.width : drag.translation.height
                            ratio = min(1 - limit, max(limit, (initial ?? effective) + delta / total))
                        }.onEnded { _ in initial = nil }
                )
                .accessibilityLabel("Pane divider").accessibilityValue("\(Int(effective * 100)) percent")
                .accessibilityAdjustableAction { dir in
                    ratio = min(1 - limit, max(limit, effective + (dir == .increment ? 0.05 : -0.05)))
                }
            if horizontal {
                HStack(spacing: 0) {
                    first.frame(width: size).clipped()
                    handle
                    second.frame(width: max(0, total - size)).clipped()
                }
            } else {
                VStack(spacing: 0) {
                    first.frame(height: size).clipped()
                    handle
                    second.frame(height: max(0, total - size)).clipped()
                }
            }
        }
    }
}
