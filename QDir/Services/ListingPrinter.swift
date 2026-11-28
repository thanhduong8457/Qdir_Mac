import AppKit

@MainActor enum ListingPrinter {
    static func operation(_ text: String, savingTo url: URL? = nil) -> NSPrintOperation {
        let info = NSPrintInfo.shared.copy() as! NSPrintInfo
        info.horizontalPagination = .fit
        info.verticalPagination = .automatic
        let width = max(200, info.paperSize.width - info.leftMargin - info.rightMargin)
        let view = NSTextView(frame: NSRect(x: 0, y: 0, width: width, height: 1))
        view.isHorizontallyResizable = false
        view.isVerticallyResizable = true
        view.font = .monospacedSystemFont(ofSize: 10, weight: .regular)
        view.string = text
        if let container = view.textContainer, let manager = view.layoutManager {
            container.containerSize = NSSize(width: width, height: .greatestFiniteMagnitude)
            manager.ensureLayout(for: container)
            view.setFrameSize(
                NSSize(width: width, height: max(1, ceil(manager.usedRect(for: container).height) + 12)))
        }
        if let url {
            info.jobDisposition = .save
            info.dictionary()[NSPrintInfo.AttributeKey.jobSavingURL] = url
        }
        let result = NSPrintOperation(view: view, printInfo: info)
        result.showsPrintPanel = url == nil
        result.showsProgressPanel = url == nil
        return result
    }
}
