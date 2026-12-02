import AppKit
import SwiftUI

final class PathTextView: NSTextView {
    var submit: (String) -> Void = { _ in }
    var complete: (String) -> Void = { _ in }
    func reveal(_ location: Int) {
        guard let scroll = enclosingScrollView, let container = textContainer,
            let layout = layoutManager
        else { return }
        layout.ensureLayout(for: container)
        let width = ceil(layout.usedRect(for: container).maxX + textContainerInset.width * 2)
        setFrameSize(NSSize(width: max(scroll.contentSize.width, width), height: 24))
        scrollRangeToVisible(NSRange(location: location, length: 0))
    }
    override func mouseDown(with event: NSEvent) {
        window?.makeFirstResponder(self)
        selectAll(nil)
        reveal((string as NSString).length)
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
    let identifier: String
    let focusRequest: Int
    let onFocus: () -> Void
    let onBlur: () -> Void
    let onSubmit: (String) -> Void
    let onTab: (String) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(self) }
    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSScrollView()
        scroll.hasHorizontalScroller = false
        scroll.hasVerticalScroller = false
        scroll.drawsBackground = false
        scroll.wantsLayer = true
        scroll.layer?.cornerRadius = 5
        scroll.layer?.borderWidth = 1
        scroll.layer?.borderColor = NSColor.separatorColor.cgColor
        let view = PathTextView()
        view.frame = NSRect(x: 0, y: 0, width: scroll.contentSize.width, height: 24)
        view.string = text
        view.isRichText = false
        view.isHorizontallyResizable = true
        view.isVerticallyResizable = false
        view.maxSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: 24)
        view.textContainer?.widthTracksTextView = false
        view.textContainer?.containerSize = NSSize(width: CGFloat.greatestFiniteMagnitude, height: 24)
        view.textContainerInset = NSSize(width: 5, height: 3)
        view.font = .systemFont(ofSize: 13)
        view.delegate = context.coordinator
        view.setAccessibilityRole(.textField)
        view.setAccessibilityIdentifier(identifier)
        scroll.documentView = view
        DispatchQueue.main.async {
            view.reveal((view.string as NSString).length)
        }
        return scroll
    }
    func updateNSView(_ scroll: NSScrollView, context: Context) {
        guard let view = scroll.documentView as? PathTextView else { return }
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
            view.reveal((text as NSString).length)
        }
        if coordinator.focusRequest != focusRequest {
            coordinator.focusRequest = focusRequest
            DispatchQueue.main.async {
                view.window?.makeFirstResponder(view)
                view.selectAll(nil)
                view.reveal((view.string as NSString).length)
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
            guard let view = notification.object as? PathTextView else { return }
            lastText = view.string
            parent.text = view.string
            let selection = view.selectedRange()
            view.reveal(selection.location + selection.length)
        }
    }
}
