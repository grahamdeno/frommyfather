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
            func draw(_ text: String, font: UIFont, color: UIColor = .black, indent: CGFloat = 0, spacing: CGFloat = 10) {
                let width = page.width - inset * 2 - indent
                let attrs: [NSAttributedString.Key: Any] = [
                    .font: font,
                    .foregroundColor: color
                ]
                let bound = (text as NSString).boundingRect(
                    with: CGSize(width: width, height: .greatestFiniteMagnitude),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs,
                    context: nil
                )
                ensure(bound.height + spacing)
                (text as NSString).draw(
                    with: CGRect(x: inset + indent, y: cursor, width: width, height: bound.height + 4),
                    options: [.usesLineFragmentOrigin, .usesFontLeading],
                    attributes: attrs,
                    context: nil
                )
                cursor += bound.height + spacing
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
        let data = make(notebook: notebook)
        let url = FileManager.default.temporaryDirectory.appendingPathComponent(Copy.Family.bookFileName)
        do {
            try data.write(to: url, options: .atomic)
            return url
        } catch {
            return nil
        }
    }
}

/// Opens the system print sheet for a PDF already on disk.
enum BookPrint {
    @MainActor
    static func printOrShare(url: URL) {
        let controller = UIPrintInteractionController.shared
        let info = UIPrintInfo.printInfo()
        info.jobName = Copy.appName
        info.outputType = .general
        controller.printInfo = info
        controller.printingItem = url
        controller.present(animated: true) { _, completed, _ in
            if !completed {
                share(url)
            }
        }
    }

    @MainActor
    static func share(_ url: URL) {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let root = scene.windows.first(where: \.isKeyWindow)?.rootViewController else { return }
        let activity = UIActivityViewController(activityItems: [url], applicationActivities: nil)
        var presenter = root
        while let next = presenter.presentedViewController { presenter = next }
        presenter.present(activity, animated: true)
    }
}
