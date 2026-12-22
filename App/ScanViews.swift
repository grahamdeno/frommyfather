import SwiftUI
import UIKit
import Vision

/// Holds the text Vision found. Written by the request's handler and read after `perform` returns, on the same
/// background queue.
private final class RecognizedText: @unchecked Sendable {
    var text: String?
}

/// On-device text recognition. Nothing leaves the phone.
enum PageOCR {
    static func recognize(_ image: UIImage) async -> String? {
        guard let cgImage = image.cgImage else { return nil }
        return await withCheckedContinuation { continuation in
            // The continuation is resumed in exactly one place: after `perform` returns or throws. The request's
            // completion handler only collects the text.
            let result = RecognizedText()
            let request = VNRecognizeTextRequest { request, _ in
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                result.text = text.isEmpty ? nil : text
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
                    continuation.resume(returning: result.text)
                } catch {
                    continuation.resume(returning: nil)
                }
            }
        }
    }

    /// Crops `image` to `normalized` (0...1 in image space) after applying orientation.
    static func crop(_ image: UIImage, normalized: CGRect) -> UIImage {
        let upright = image.normalizedUp()
        guard let cg = upright.cgImage else { return upright }
        let rect = CGRect(
            x: normalized.origin.x * CGFloat(cg.width),
            y: normalized.origin.y * CGFloat(cg.height),
            width: normalized.size.width * CGFloat(cg.width),
            height: normalized.size.height * CGFloat(cg.height)
        ).integral
        guard let cut = cg.cropping(to: rect) else { return upright }
        return UIImage(cgImage: cut, scale: upright.scale, orientation: .up)
    }

    static func rotateClockwise(_ image: UIImage) -> UIImage {
        let upright = image.normalizedUp()
        let size = CGSize(width: upright.size.height, height: upright.size.width)
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { context in
            context.cgContext.translateBy(x: size.width / 2, y: size.height / 2)
            context.cgContext.rotate(by: .pi / 2)
            upright.draw(in: CGRect(x: -upright.size.width / 2, y: -upright.size.height / 2, width: upright.size.width, height: upright.size.height))
        }
    }
}

extension UIImage {
    func normalizedUp() -> UIImage {
        guard imageOrientation != .up else { return self }
        let renderer = UIGraphicsImageRenderer(size: size)
        return renderer.image { _ in draw(in: CGRect(origin: .zero, size: size)) }
    }
}

/// Camera capture. Photos uses the system picker from WriteView.
struct CameraPicker: UIViewControllerRepresentable {
    var onImage: (UIImage) -> Void
    var onCancel: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onImage: onImage, onCancel: onCancel) }

    func makeUIViewController(context: Context) -> UIImagePickerController {
        let picker = UIImagePickerController()
        picker.sourceType = UIImagePickerController.isSourceTypeAvailable(.camera) ? .camera : .photoLibrary
        picker.delegate = context.coordinator
        picker.allowsEditing = false
        return picker
    }

    func updateUIViewController(_ uiViewController: UIImagePickerController, context: Context) {}

    final class Coordinator: NSObject, UIImagePickerControllerDelegate, UINavigationControllerDelegate {
        let onImage: (UIImage) -> Void
        let onCancel: () -> Void
        init(onImage: @escaping (UIImage) -> Void, onCancel: @escaping () -> Void) {
            self.onImage = onImage
            self.onCancel = onCancel
        }

        func imagePickerControllerDidCancel(_ picker: UIImagePickerController) { onCancel() }

        func imagePickerController(_ picker: UIImagePickerController, didFinishPickingMediaWithInfo info: [UIImagePickerController.InfoKey: Any]) {
            if let image = info[.originalImage] as? UIImage {
                onImage(image)
            } else {
                onCancel()
            }
        }
    }
}

/// Step 1: drag a rectangle around one journal entry, then Read text.
struct CropScanView: View {
    let image: UIImage
    var onCancel: () -> Void
    var onRead: (UIImage) -> Void

    @State private var working: UIImage
    @State private var crop = CGRect(x: 0.08, y: 0.18, width: 0.84, height: 0.64)

    init(image: UIImage, onCancel: @escaping () -> Void, onRead: @escaping (UIImage) -> Void) {
        self.image = image
        self.onCancel = onCancel
        self.onRead = onRead
        _working = State(initialValue: image.normalizedUp())
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(spacing: 6) {
                Text(Copy.Write.scanCropTitle)
                    .font(Theme.action)
                    .foregroundStyle(.white)
                Text(Copy.Write.scanCropHint)
                    .font(Theme.label)
                    .foregroundStyle(.white.opacity(0.8))
            }
            .padding(.top, 16)
            .padding(.bottom, 8)

            GeometryReader { geo in
                let fitted = fittedRect(imageSize: working.size, in: geo.size)
                ZStack {
                    Color.black
                    Image(uiImage: working)
                        .resizable()
                        .scaledToFit()
                        .frame(width: fitted.width, height: fitted.height)
                        .position(x: fitted.midX, y: fitted.midY)
                    CropOverlay(crop: $crop, imageFrame: fitted)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack {
                    cancelButton
                    Spacer()
                    wholePageButton
                    Spacer()
                    rotateButton
                    Spacer()
                    readButton
                }
                VStack(alignment: .leading, spacing: 4) {
                    readButton
                    wholePageButton
                    rotateButton
                    cancelButton
                }
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color.black.ignoresSafeArea())
        // A photographed journal page is private until it is read: never in the app switcher or behind the lock.
        .privacyCover(showsPrivate: true)
    }

    private var cancelButton: some View {
        Button(Copy.Write.cancel, action: onCancel)
            .font(Theme.action)
            .foregroundStyle(.white)
            .frame(minHeight: Theme.minTarget)
    }

    private var wholePageButton: some View {
        Button(Copy.Write.scanWholePage) { crop = CGRect(x: 0, y: 0, width: 1, height: 1) }
            .font(Theme.action)
            .foregroundStyle(.white)
            .frame(minHeight: Theme.minTarget)
    }

    private var rotateButton: some View {
        Button(Copy.Write.scanRotate) { working = PageOCR.rotateClockwise(working) }
            .font(Theme.action)
            .foregroundStyle(.white)
            .frame(minHeight: Theme.minTarget)
    }

    private var readButton: some View {
        Button(Copy.Write.scanRead) {
            onRead(PageOCR.crop(working, normalized: crop))
        }
        .font(Theme.action)
        .foregroundStyle(Theme.ink)
        .padding(.horizontal, 16)
        .frame(minHeight: Theme.minTarget)
        .background(Theme.paper, in: Capsule())
    }

    private func fittedRect(imageSize: CGSize, in bounds: CGSize) -> CGRect {
        guard imageSize.width > 0, imageSize.height > 0 else { return .zero }
        let scale = min(bounds.width / imageSize.width, bounds.height / imageSize.height)
        let size = CGSize(width: imageSize.width * scale, height: imageSize.height * scale)
        return CGRect(x: (bounds.width - size.width) / 2, y: (bounds.height - size.height) / 2, width: size.width, height: size.height)
    }
}

/// Dims everything outside the crop and draws corner and edge handles.
struct CropOverlay: View {
    @Binding var crop: CGRect
    let imageFrame: CGRect

    var body: some View {
        let rect = viewRect
        ZStack {
            Color.black.opacity(0.45)
                .mask(
                    Rectangle()
                        .overlay(
                            Rectangle()
                                .frame(width: rect.width, height: rect.height)
                                .position(x: rect.midX, y: rect.midY)
                                .blendMode(.destinationOut)
                        )
                        .compositingGroup()
                )
                .allowsHitTesting(false)
            Rectangle()
                .stroke(Color.white, lineWidth: 2)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
            ForEach(Handle.allCases, id: \.self) { handle in
                // A 22 pt dot inside a 44 pt touch area. VoiceOver moves each handle with swipe up and down.
                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(Theme.accent, lineWidth: 2))
                    .frame(width: Theme.minTarget, height: Theme.minTarget)
                    .contentShape(Rectangle())
                    .position(handle.point(in: rect))
                    .gesture(drag(handle))
                    .accessibilityElement()
                    .accessibilityLabel(handle.label)
                    .accessibilityHint(Copy.Write.scanHandleHint)
                    .accessibilityAdjustableAction { direction in
                        nudge(handle, outward: direction == .increment)
                    }
            }
        }
    }

    private var viewRect: CGRect {
        CGRect(
            x: imageFrame.minX + crop.minX * imageFrame.width,
            y: imageFrame.minY + crop.minY * imageFrame.height,
            width: crop.width * imageFrame.width,
            height: crop.height * imageFrame.height
        )
    }

    private func drag(_ handle: Handle) -> some Gesture {
        DragGesture()
            .onChanged { value in
                var next = crop
                let nx = min(max((value.location.x - imageFrame.minX) / imageFrame.width, 0), 1)
                let ny = min(max((value.location.y - imageFrame.minY) / imageFrame.height, 0), 1)
                handle.apply(nx: nx, ny: ny, to: &next)
                if next.width >= 0.12, next.height >= 0.12 { crop = next }
            }
    }

    /// Moves a handle 5% of the page outward (bigger crop) or inward, for VoiceOver.
    private func nudge(_ handle: Handle, outward: Bool) {
        let step: CGFloat = outward ? 0.05 : -0.05
        var minX = crop.minX, maxX = crop.maxX, minY = crop.minY, maxY = crop.maxY
        switch handle {
        case .topLeft: minX -= step; minY -= step
        case .top: minY -= step
        case .topRight: maxX += step; minY -= step
        case .right: maxX += step
        case .bottomRight: maxX += step; maxY += step
        case .bottom: maxY += step
        case .bottomLeft: minX -= step; maxY += step
        case .left: minX -= step
        }
        minX = max(0, minX); minY = max(0, minY); maxX = min(1, maxX); maxY = min(1, maxY)
        let next = CGRect(x: minX, y: minY, width: maxX - minX, height: maxY - minY)
        if next.width >= 0.12, next.height >= 0.12 { crop = next }
    }

    enum Handle: CaseIterable {
        case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

        var label: String {
            switch self {
            case .topLeft: return Copy.Write.handleTopLeft
            case .top: return Copy.Write.handleTop
            case .topRight: return Copy.Write.handleTopRight
            case .right: return Copy.Write.handleRight
            case .bottomRight: return Copy.Write.handleBottomRight
            case .bottom: return Copy.Write.handleBottom
            case .bottomLeft: return Copy.Write.handleBottomLeft
            case .left: return Copy.Write.handleLeft
            }
        }

        func point(in rect: CGRect) -> CGPoint {
            switch self {
            case .topLeft: return CGPoint(x: rect.minX, y: rect.minY)
            case .top: return CGPoint(x: rect.midX, y: rect.minY)
            case .topRight: return CGPoint(x: rect.maxX, y: rect.minY)
            case .right: return CGPoint(x: rect.maxX, y: rect.midY)
            case .bottomRight: return CGPoint(x: rect.maxX, y: rect.maxY)
            case .bottom: return CGPoint(x: rect.midX, y: rect.maxY)
            case .bottomLeft: return CGPoint(x: rect.minX, y: rect.maxY)
            case .left: return CGPoint(x: rect.minX, y: rect.midY)
            }
        }

        func apply(nx: CGFloat, ny: CGFloat, to crop: inout CGRect) {
            var minX = crop.minX, maxX = crop.maxX, minY = crop.minY, maxY = crop.maxY
            switch self {
            case .topLeft: minX = nx; minY = ny
            case .top: minY = ny
            case .topRight: maxX = nx; minY = ny
            case .right: maxX = nx
            case .bottomRight: maxX = nx; maxY = ny
            case .bottom: maxY = ny
            case .bottomLeft: minX = nx; maxY = ny
            case .left: minX = nx
            }
            crop = CGRect(x: min(minX, maxX), y: min(minY, maxY), width: abs(maxX - minX), height: abs(maxY - minY))
        }
    }
}
