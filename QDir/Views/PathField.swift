import AppKit
import SwiftUI

final class PathTextView: NSTextView {
    var submit: (String) -> Void = { _ in }
    var complete: (String) -> Void = { _ in }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        selectAll(nil)
    }
    override func keyDown(with event: NSEvent) {
        switch event.keyCode {
        case 36, 76: submit(string)
        case 48: complete(string)
        default: super.keyDown(with: event)
        }
    }
}

struct PathField: NSViewRepresentable {
    @Binding var text: String
    let focusRequest: Int
    let onFocus: () -> Void
    let onBlur: () -> Void
    let onSubmit: (String) -> Void
    let onTab: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> PathTextView {
        let view = PathTextView()
        view.string = text
        view.isRichText = false
        view.isHorizontallyResizable = false
        view.isVerticallyResizable = true
        view.textContainer?.widthTracksTextView = true
        view.textContainerInset = NSSize(width: 5, height: 3)
        view.font = .systemFont(ofSize: 13)
        view.delegate = context.coordinator
        view.setAccessibilityRole(.textField)
        view.wantsLayer = true
        view.layer?.cornerRadius = 5
        view.layer?.borderWidth = 1
        view.layer?.borderColor = NSColor.separatorColor.cgColor
        return view
    }
    func updateNSView(_ view: PathTextView, context: Context) {
        let coordinator = context.coordinator
        coordinator.parent = self
        view.submit = { [weak view] value in
            onSubmit(value)
            if let window = view?.window { window.makeFirstResponder(window.contentView) }
        }
        view.complete = onTab
        if coordinator.lastText != text {
            view.string = text
            coordinator.lastText = text
        }
        if coordinator.focusRequest != focusRequest {
            coordinator.focusRequest = focusRequest
            DispatchQueue.main.async {
                view.window?.makeFirstResponder(view)
                view.selectAll(nil)
            }
        }
    }
    final class Coordinator: NSObject, NSTextViewDelegate {
        var parent: PathField
        var focusRequest: Int
        var lastText: String
        init(_ parent: PathField) {
            self.parent = parent
            focusRequest = parent.focusRequest
            lastText = parent.text
        }
        func textDidBeginEditing(_ notification: Notification) { parent.onFocus() }
        func textDidEndEditing(_ notification: Notification) { parent.onBlur() }
        func textDidChange(_ notification: Notification) {
            guard let view = notification.object as? NSTextView else { return }
            lastText = view.string
            parent.text = view.string
        }
    }
}
