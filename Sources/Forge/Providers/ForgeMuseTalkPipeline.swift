import AVFoundation
import CoreImage
import CoreMedia
import Foundation
import ImageIO
import UniformTypeIdentifiers
import Vision

protocol ForgeRelipsyncProvider: ForgeInferenceProvider {
    func relipsync(request: ForgeRelipsyncRequest) async throws -> URL
}

struct ForgeRelipsyncRequest: Sendable {
    var videoURL: URL
    var audioURL: URL
    var outputDirectory: URL
    var keepSourceAudio: Bool
}

/// Native Citadel MuseTalk path: AVAssetReader → Vision face ROI → crop →
/// MLX core (when the helper is ready) → Core Image paste-back → AVAssetWriter.
final class ForgeMuseTalkRelipsyncProvider: ForgeRelipsyncProvider, @unchecked Sendable {
    let modelID = ForgeModelCatalog.museTalk.id

    var descriptor: ForgeProviderDescriptor {
        ForgeProviderDescriptor(
            id: modelID,
            displayName: ForgeModelCatalog.museTalk.displayName,
            privacy: .local,
            runtimeKind: .managedExternalMLX
        )
    }

    func availability() async -> ForgeProviderAvailability {
        let installed = ForgeModelCatalog.museTalk.isInstalledOnDisk
        let apple = ForgeHardwareProfile.current().isAppleSilicon
        return ForgeProviderAvailability(
            installed: installed,
            runtimeSupported: apple,
            hardwareCompatible: apple,
            reason: installed ? nil : L10n.forgeErrorModelNotInstalled(descriptor.displayName)
        )
    }

    func prepare() async throws {
        guard ForgeModelCatalog.museTalk.isInstalledOnDisk else {
            throw ForgeError.modelNotInstalled(descriptor.displayName)
        }
    }

    func unload() async {}

    func relipsync(request: ForgeRelipsyncRequest) async throws -> URL {
        try await prepare()
        let weights = ForgeModelCatalog.museTalk.installedHuggingFaceRepoID.flatMap {
            CoworkMLXHubCache.localModelPath(forRepoID: $0)
        }
        return try await ForgeMuseTalkPipeline.run(
            videoURL: request.videoURL,
            audioURL: request.audioURL,
            weightsDirectory: weights.map { URL(fileURLWithPath: $0) },
            outputDirectory: request.outputDirectory,
            keepSourceAudio: request.keepSourceAudio
        )
    }
}

enum ForgeMuseTalkPipeline {
    static let cropSize = 256

    static func run(
        videoURL: URL,
        audioURL: URL,
        weightsDirectory: URL?,
        outputDirectory: URL,
        keepSourceAudio: Bool
    ) async throws -> URL {
        let frames = try await readVideoFrames(url: videoURL)
        guard !frames.isEmpty else { throw ForgeError.mediaDecodeFailed(videoURL.lastPathComponent) }
        var crops: [CGImage] = []
        var boxes: [CGRect] = []
        var sizes: [CGSize] = []
        for frame in frames {
            let box = try detectFace(in: frame.image) ?? centeredFaceBox(size: frame.size)
            let crop = try cropFace(frame.image, box: box, outputSize: cropSize)
            crops.append(crop)
            boxes.append(box)
            sizes.append(frame.size)
        }
        let synced = try await inferFaces(crops: crops, audioURL: audioURL, weightsDirectory: weightsDirectory, fps: frames.first?.fps ?? 25)
        let output = outputDirectory.appendingPathComponent("relipsync-\(UUID().uuidString).mp4")
        try await writeVideo(
            original: frames,
            faces: synced,
            boxes: boxes,
            sizes: sizes,
            audioURL: keepSourceAudio ? videoURL : audioURL,
            fps: frames.first?.fps ?? 25,
            to: output
        )
        return output
    }

    private struct VideoFrame {
        var image: CGImage
        var time: CMTime
        var size: CGSize
        var fps: Double
    }

    private static func readVideoFrames(url: URL) async throws -> [VideoFrame] {
        let asset = AVURLAsset(url: url)
        guard let track = try await asset.loadTracks(withMediaType: .video).first else {
            throw ForgeError.mediaDecodeFailed(url.lastPathComponent)
        }
        let fps = Double(try await track.load(.nominalFrameRate))
        let reader = try AVAssetReader(asset: asset)
        let output = AVAssetReaderTrackOutput(
            track: track,
            outputSettings: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA)
            ]
        )
        output.alwaysCopiesSampleData = false
        guard reader.canAdd(output) else { throw ForgeError.mediaDecodeFailed("reader output") }
        reader.add(output)
        guard reader.startReading() else { throw ForgeError.mediaDecodeFailed("startReading") }
        var frames: [VideoFrame] = []
        while let sample = output.copyNextSampleBuffer() {
            try Task.checkCancellation()
            guard let image = imageFromSample(sample) else { continue }
            frames.append(
                VideoFrame(
                    image: image,
                    time: CMSampleBufferGetPresentationTimeStamp(sample),
                    size: CGSize(width: image.width, height: image.height),
                    fps: max(1, fps)
                )
            )
        }
        return frames
    }

    private static func imageFromSample(_ sample: CMSampleBuffer) -> CGImage? {
        guard let buffer = CMSampleBufferGetImageBuffer(sample) else { return nil }
        let ci = CIImage(cvPixelBuffer: buffer)
        let context = CIContext(options: [.useSoftwareRenderer: false])
        return context.createCGImage(ci, from: ci.extent)
    }

    private static func detectFace(in image: CGImage) throws -> CGRect? {
        let request = VNDetectFaceRectanglesRequest()
        let handler = VNImageRequestHandler(cgImage: image, options: [:])
        try handler.perform([request])
        guard let face = request.results?.max(by: { $0.boundingBox.width * $0.boundingBox.height < $1.boundingBox.width * $1.boundingBox.height }) else {
            return nil
        }
        let box = face.boundingBox
        let width = CGFloat(image.width)
        let height = CGFloat(image.height)
        let pad: CGFloat = 0.18
        var x = (box.origin.x - pad) * width
        var y = (1 - box.origin.y - box.height - pad) * height
        var w = (box.width + pad * 2) * width
        var h = (box.height + pad * 2) * height
        let side = max(w, h)
        x -= (side - w) / 2
        y -= (side - h) / 2
        w = side
        h = side
        return CGRect(x: x, y: y, width: w, height: h).intersection(CGRect(x: 0, y: 0, width: width, height: height))
    }

    private static func centeredFaceBox(size: CGSize) -> CGRect {
        let side = min(size.width, size.height) * 0.55
        return CGRect(x: (size.width - side) / 2, y: (size.height - side) / 2, width: side, height: side)
    }

    private static func cropFace(_ image: CGImage, box: CGRect, outputSize: Int) throws -> CGImage {
        let clamped = box.integral
        guard let cropped = image.cropping(to: clamped) else {
            throw ForgeError.mediaDecodeFailed("face crop")
        }
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: outputSize,
            height: outputSize,
            bitsPerComponent: 8,
            bytesPerRow: outputSize * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ForgeError.mediaEncodeFailed("crop context")
        }
        ctx.interpolationQuality = .high
        ctx.draw(cropped, in: CGRect(x: 0, y: 0, width: outputSize, height: outputSize))
        guard let out = ctx.makeImage() else { throw ForgeError.mediaEncodeFailed("crop image") }
        return out
    }

    private static func inferFaces(crops: [CGImage], audioURL: URL, weightsDirectory: URL?, fps: Double) async throws -> [CGImage] {
        guard let weightsDirectory else {
            throw ForgeError.modelNotInstalled(ForgeModelCatalog.museTalk.displayName)
        }
        try await Task.detached {
            try ForgeMLXPythonRuntime.ensureMuseTalkRuntime()
        }.value
        let work = FileManager.default.temporaryDirectory.appendingPathComponent("ForgeMuseTalk-\(UUID().uuidString)", isDirectory: true)
        let cropsDir = work.appendingPathComponent("crops", isDirectory: true)
        let facesDir = work.appendingPathComponent("faces", isDirectory: true)
        try FileManager.default.createDirectory(at: cropsDir, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: facesDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: work) }
        for (index, crop) in crops.enumerated() {
            try writePNG(crop, to: cropsDir.appendingPathComponent(String(format: "%05d.png", index)))
        }
        let helper = try ForgeMLXPythonRuntime.museTalkHelperURL()
        _ = try ForgeMLXPythonRuntime.runCapturing(
            executable: ForgeMLXPythonRuntime.venvPython(),
            arguments: [
                helper.path,
                weightsDirectory.path,
                cropsDir.path,
                audioURL.path,
                facesDir.path,
                String(fps)
            ]
        )
        var faces: [CGImage] = []
        for index in 0..<crops.count {
            let url = facesDir.appendingPathComponent(String(format: "%05d.png", index))
            guard let image = loadPNG(url) else {
                throw ForgeError.inferenceFailed(L10n.forgeRuntimeUnavailable)
            }
            faces.append(image)
        }
        return faces
    }

    private static func writePNG(_ image: CGImage, to url: URL) throws {
        guard let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw ForgeError.mediaEncodeFailed("png")
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw ForgeError.mediaEncodeFailed("png")
        }
    }

    private static func loadPNG(_ url: URL) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        return CGImageSourceCreateImageAtIndex(source, 0, nil)
    }

    private static func writeVideo(
        original: [VideoFrame],
        faces: [CGImage],
        boxes: [CGRect],
        sizes: [CGSize],
        audioURL: URL,
        fps: Double,
        to output: URL
    ) async throws {
        try ForgeStorage.ensureDirectory(output.deletingLastPathComponent())
        if FileManager.default.fileExists(atPath: output.path) {
            try FileManager.default.removeItem(at: output)
        }
        let width = max(16, (Int(sizes.first?.width ?? 640) / 16) * 16)
        let height = max(16, (Int(sizes.first?.height ?? 360) / 16) * 16)
        let temp = output.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: temp, fileType: .mp4)
        let videoInput = AVAssetWriterInput(
            mediaType: .video,
            outputSettings: [
                AVVideoCodecKey: AVVideoCodecType.h264,
                AVVideoWidthKey: width,
                AVVideoHeightKey: height
            ]
        )
        videoInput.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: videoInput,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32ARGB),
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height
            ]
        )
        guard writer.canAdd(videoInput) else { throw ForgeError.mediaEncodeFailed("writer video") }
        writer.add(videoInput)
        guard writer.startWriting() else {
            throw ForgeError.mediaEncodeFailed(writer.error?.localizedDescription ?? "startWriting")
        }
        writer.startSession(atSourceTime: .zero)
        let ci = CIContext(options: [.useSoftwareRenderer: false])
        for (index, frame) in original.enumerated() {
            while !videoInput.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            try Task.checkCancellation()
            let face = faces[min(index, faces.count - 1)]
            let composed = try pasteBack(base: frame.image, face: face, box: boxes[index], canvas: CGSize(width: width, height: height), context: ci)
            guard let buffer = pixelBuffer(from: composed, width: width, height: height, context: ci) else {
                throw ForgeError.mediaEncodeFailed("pixel buffer")
            }
            let time = CMTime(value: CMTimeValue(index), timescale: CMTimeScale(max(1, fps.rounded())))
            if !adaptor.append(buffer, withPresentationTime: time) {
                throw ForgeError.mediaEncodeFailed("append frame")
            }
        }
        videoInput.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed {
            throw ForgeError.mediaEncodeFailed(writer.error?.localizedDescription ?? "finishWriting")
        }
        try await muxAudio(video: temp, audio: audioURL, destination: output)
    }

    private static func pasteBack(base: CGImage, face: CGImage, box: CGRect, canvas: CGSize, context: CIContext) throws -> CGImage {
        let baseCI = CIImage(cgImage: base).oriented(.up)
        var faceCI = CIImage(cgImage: face)
        let scaleX = box.width / CGFloat(face.width)
        let scaleY = box.height / CGFloat(face.height)
        faceCI = faceCI.transformed(by: CGAffineTransform(scaleX: scaleX, y: scaleY))
        faceCI = faceCI.transformed(by: CGAffineTransform(translationX: box.minX, y: canvas.height - box.minY - box.height))
        let radius = max(8, min(box.width, box.height) * 0.12)
        let maskImage = CIImage(color: .white)
            .cropped(to: faceCI.extent)
            .clampedToExtent()
            .applyingGaussianBlur(sigma: Double(radius))
            .cropped(to: faceCI.extent)
        let blended = faceCI.applyingFilter("CIBlendWithMask", parameters: [
            kCIInputBackgroundImageKey: baseCI,
            kCIInputMaskImageKey: maskImage
        ])
        let extent = CGRect(x: 0, y: 0, width: canvas.width, height: canvas.height)
        guard let out = context.createCGImage(blended.composited(over: baseCI), from: extent) else {
            throw ForgeError.mediaEncodeFailed("paste-back")
        }
        return out
    }

    private static func pixelBuffer(from image: CGImage, width: Int, height: Int, context: CIContext) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32ARGB, attrs as CFDictionary, &buffer)
        guard let buffer else { return nil }
        context.render(CIImage(cgImage: image), to: buffer)
        return buffer
    }

    private static func muxAudio(video: URL, audio: URL, destination: URL) async throws {
        let composition = AVMutableComposition()
        let videoAsset = AVURLAsset(url: video)
        let audioAsset = AVURLAsset(url: audio)
        let duration = try await videoAsset.load(.duration)
        if let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
           let sourceVideo = try await videoAsset.loadTracks(withMediaType: .video).first {
            try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: sourceVideo, at: .zero)
        }
        if let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
           let sourceAudio = try await audioAsset.loadTracks(withMediaType: .audio).first {
            let audioDuration = min(duration, try await audioAsset.load(.duration))
            try audioTrack.insertTimeRange(CMTimeRange(start: .zero, duration: audioDuration), of: sourceAudio, at: .zero)
        }
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            try FileManager.default.moveItem(at: video, to: destination)
            return
        }
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        session.outputURL = destination
        session.outputFileType = .mp4
        await session.export()
        if session.status != .completed {
            try FileManager.default.moveItem(at: video, to: destination)
        }
        try? FileManager.default.removeItem(at: video)
    }
}
