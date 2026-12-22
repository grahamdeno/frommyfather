import CoreText
import NotebookCore
import UIKit

/// A New York–serif booklet of For them notes, made on the phone. Private notes never enter it.
enum BookPDF {
    static func make(notebook: Notebook) -> Data {
        let booklet = Booklet.document(for: notebook)
        let page = CGRect(x: 0, y: 0, width: 612, height: 792)
        let inset: CGFloat = 64
        let renderer = UIGraphicsPDFRenderer(bounds: page)
        return renderer.pdfData { context in
            var cursor: CGFloat = 0
            func newPage() {
                context.beginPage()
                cursor = inset
            }
            func ensure(_ height: CGFloat) {
                if cursor + height > page.height - inset { newPage() }
            }
            /// Draws text from the cursor, continuing on new pages for as long as it runs, so no note is ever cut off.
            func draw(_ text: String, font: UIFont, color: UIColor = .black, indent: CGFloat = 0, spacing: CGFloat = 10) {
                let width = page.width - inset * 2 - indent
                let attributed = NSAttributedString(string: text, attributes: [.font: font, .foregroundColor: color])
                let framesetter = CTFramesetterCreateWithAttributedString(attributed)
                let total = attributed.length
                var start = 0
                while start < total {
                    var available = page.height - inset - cursor
                    if available < font.lineHeight * 2 {
                        newPage()
                        available = page.height - inset - cursor
                    }
                    var fit = CFRange(location: 0, length: 0)
                    let size = CTFramesetterSuggestFrameSizeWithConstraints(
                        framesetter, CFRange(location: start, length: 0), nil,
                        CGSize(width: width, height: available), &fit
                    )
                    // A fresh page that still fits nothing would loop forever: take the rest on this page.
                    let length = fit.length > 0 ? fit.length : total - start
                    let piece = attributed.attributedSubstring(from: NSRange(location: start, length: length))
                    // Two spare lines of height, so if UIKit breaks a line differently from Core Text the extra line
                    // lands in the bottom margin instead of being dropped.
                    piece.draw(
                        with: CGRect(x: inset + indent, y: cursor, width: width, height: available + font.lineHeight * 2),
                        options: [.usesLineFragmentOrigin, .usesFontLeading],
                        context: nil
                    )
                    cursor += min(size.height, available)
                    start += length
                    if start < total { newPage() }
                }
                cursor += spacing
            }

            let serif = Self.serif(size: 12)
            let serifTitle = Self.serif(size: 22, weight: .semibold)
            let serifHead = Self.serif(size: 16, weight: .medium)
            let italic = Self.serif(size: 11, italic: true)

            newPage()
            draw(Copy.Family.readThisFirst, font: serifTitle, spacing: 16)
            for paragraph in booklet.preface.components(separatedBy: "\n\n") {
                let trimmed = paragraph.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { draw(trimmed, font: serif, spacing: 12) }
            }

            for year in booklet.years {
                newPage()
                draw(year.heading, font: serifTitle, spacing: 18)
                for entry in year.entries {
                    draw(entry.dateLine, font: italic, color: .darkGray, spacing: 6)
                    if let title = entry.title { draw(title, font: serifHead, spacing: 8) }
                    draw(entry.body, font: serif, spacing: 10)
                    for answer in entry.answers {
                        draw("Answered \(answer.dateLine)", font: italic, color: .darkGray, indent: 18, spacing: 4)
                        draw(answer.text, font: serif, indent: 18, spacing: 10)
                    }
                    cursor += 8
                }
            }
        }
    }

    private static func serif(size: CGFloat, weight: UIFont.Weight = .regular, italic: Bool = false) -> UIFont {
        let base = UIFont.systemFont(ofSize: size, weight: weight)
        var descriptor = base.fontDescriptor.withDesign(.serif) ?? base.fontDescriptor
        if italic, let italicDescriptor = descriptor.withSymbolicTraits(.traitItalic) {
            descriptor = italicDescriptor
        }
        return UIFont(descriptor: descriptor, size: size)
    }

    static func writeTemporary(notebook: Notebook) -> URL? {
        ExportFiles.write(make(notebook: notebook), named: Copy.Family.bookFileName)
    }
}

/// The booklet PDF and the backup ZIP are written to one temporary folder, protected while the phone is locked,
/// and removed as soon as the print or share sheet closes, when the app lock comes up, and at every launch.
enum ExportFiles {
    static var folder: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
    }

    static func write(_ data: Data, named name: String) -> URL? {
        do {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
            let url = folder.appendingPathComponent(name)
            try data.write(to: url, options: [.atomic, .completeFileProtection])
            return url
        } catch {
            return nil
        }
    }

    static func sweep() {
        try? FileManager.default.removeItem(at: folder)
    }
}

/// Opens the system print sheet or share sheet for a file in `ExportFiles`. Both close when the app lock comes up.
@MainActor
enum BookPrint {
    private static weak var shareSheet: UIViewController?

    static func print(url: URL) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.jobName = Copy.appName
        info.outputType = .general
        controller.printInfo = info
        controller.printingItem = url
        controller.present(animated: true) { _, _, _ in
            ExportFiles.sweep()
        }
    }

    static func share(_ url: URL) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: \.isKeyWindow)?.rootViewController else {
            ExportFiles.sweep()
            return
        }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        activity.completionWithItemsHandler = { _, _, _, _ in ExportFiles.sweep() }
        var presenter = root
        while let next = presenter.presentedViewController { presenter = next }
        // Anchored so the sheet can also show as a popover on a large screen.
        if let popover = activity.popoverPresentationController {
            popover.sourceView = presenter.view
            popover.sourceRect = CGRect(x: presenter.view.bounds.midX, y: presenter.view.bounds.midY, width: 0, height: 0)
            popover.permittedArrowDirections = []
        }
        presenter.present(activity, animated: true)
        shareSheet = activity
    }

    /// Closes any print or share sheet and removes the files, for the app lock and for leaving the app with it on.
    static func closeAll() {
        UIPrintInteractionController.shared.dismiss(animated: false)
        shareSheet?.dismiss(animated: false)
        shareSheet = nil
        ExportFiles.sweep()
    }
}
