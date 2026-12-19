import SwiftUI
import UIKit
import Vision

/// On-device text recognition. Nothing leaves the phone.
enum PageOCR {
    static func recognize(_ image: UIImage) async -> String? {
        guard let cgImage = image.cgImage else { return nil }
        return await withCheckedContinuation { continuation in
            let request = VNRecognizeTextRequest { request, _ in
                let observations = (request.results as? [VNRecognizedTextObservation]) ?? []
                let lines = observations.compactMap { $0.topCandidates(1).first?.string }
                let text = lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
                continuation.resume(returning: text.isEmpty ? nil : text)
            }
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: .up, options: [:])
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    try handler.perform([request])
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

            HStack {
                Button(Copy.Write.cancel, action: onCancel)
                    .font(Theme.action)
                    .foregroundStyle(.white)
                    .frame(minHeight: Theme.minTarget)
                Spacer()
                Button {
                    working = PageOCR.rotateClockwise(working)
                } label: {
                    Label(Copy.Write.scanRotate, systemImage: "rotate.right")
                        .font(Theme.action)
                        .foregroundStyle(.white)
                        .frame(minHeight: Theme.minTarget)
                }
                Spacer()
                Button(Copy.Write.scanRead) {
                    onRead(PageOCR.crop(working, normalized: crop))
                }
                .font(Theme.action)
                .foregroundStyle(Theme.ink)
                .padding(.horizontal, 16)
                .frame(minHeight: Theme.minTarget)
                .background(Theme.paper, in: Capsule())
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
        }
        .background(Color.black.ignoresSafeArea())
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
                Circle()
                    .fill(Color.white)
                    .frame(width: 22, height: 22)
                    .overlay(Circle().stroke(Theme.accent, lineWidth: 2))
                    .position(handle.point(in: rect))
                    .gesture(drag(handle))
                    .accessibilityLabel(handle.label)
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

    enum Handle: CaseIterable {
        case topLeft, top, topRight, right, bottomRight, bottom, bottomLeft, left

        var label: String {
            switch self {
            case .topLeft: return "Top left corner"
            case .top: return "Top edge"
            case .topRight: return "Top right corner"
            case .right: return "Right edge"
            case .bottomRight: return "Bottom right corner"
            case .bottom: return "Bottom edge"
            case .bottomLeft: return "Bottom left corner"
            case .left: return "Left edge"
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
