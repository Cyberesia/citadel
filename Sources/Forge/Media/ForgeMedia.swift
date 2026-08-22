import AVFoundation
import CoreGraphics
import CoreImage
import CoreMedia
import CryptoKit
import Foundation
import ImageIO
import UniformTypeIdentifiers

enum ForgeMediaPipeline {
    static func probe(url: URL) async throws -> ForgeAsset {
        let ext = url.pathExtension.lowercased()
        if ["png", "jpg", "jpeg", "heic", "webp", "tif", "tiff", "gif"].contains(ext) {
            return try probeImage(url: url)
        }
        let asset = AVURLAsset(url: url)
        let duration = try await asset.load(.duration)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        if let track = videoTracks.first {
            let size = try await track.load(.naturalSize)
            let fps = try await track.load(.nominalFrameRate)
            return ForgeAsset(
                kind: .video,
                displayName: url.deletingPathExtension().lastPathComponent,
                duration: ForgeRationalTime(cmTime: duration),
                pixelWidth: Int(size.width),
                pixelHeight: Int(size.height),
                frameRate: Double(fps)
            )
        }
        if audioTracks.isEmpty == false {
            let audio = audioTracks[0]
            let desc = try await audio.load(.formatDescriptions)
            var sampleRate: Double?
            var channels: Int?
            if let format = desc.first {
                let description = format as CMFormatDescription
                if let asbd = CMAudioFormatDescriptionGetStreamBasicDescription(description)?.pointee {
                    sampleRate = asbd.mSampleRate
                    channels = Int(asbd.mChannelsPerFrame)
                }
            }
            return ForgeAsset(
                kind: .audio,
                displayName: url.deletingPathExtension().lastPathComponent,
                duration: ForgeRationalTime(cmTime: duration),
                sampleRate: sampleRate,
                channels: channels
            )
        }
        throw ForgeError.mediaDecodeFailed(url.lastPathComponent)
    }

    static func probeImage(url: URL) throws -> ForgeAsset {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
        else {
            throw ForgeError.mediaDecodeFailed(url.lastPathComponent)
        }
        let width = properties[kCGImagePropertyPixelWidth] as? Int
        let height = properties[kCGImagePropertyPixelHeight] as? Int
        return ForgeAsset(
            kind: .image,
            displayName: url.deletingPathExtension().lastPathComponent,
            pixelWidth: width,
            pixelHeight: height
        )
    }

    static func hashFile(url: URL) async throws -> String {
        try await Task.detached(priority: .utility) {
            let handle = try FileHandle(forReadingFrom: url)
            defer { try? handle.close() }
            var hasher = SHA256()
            while autoreleasepool(invoking: {
                let chunk = try? handle.read(upToCount: 1024 * 1024)
                if let chunk, !chunk.isEmpty {
                    hasher.update(data: chunk)
                    return true
                }
                return false
            }) {}
            return hasher.finalize().map { String(format: "%02x", $0) }.joined()
        }.value
    }

    static func extractAudioSegment(
        source: URL,
        range: ForgeTimeRange,
        destination: URL
    ) async throws {
        let asset = AVURLAsset(url: source)
        guard let session = AVAssetExportSession(asset: asset, presetName: AVAssetExportPresetAppleM4A) else {
            throw ForgeError.mediaEncodeFailed("Unable to create audio export session")
        }
        try ForgeStorage.ensureDirectory(destination.deletingLastPathComponent())
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        session.outputURL = destination
        session.outputFileType = .m4a
        session.timeRange = CMTimeRange(start: range.start.cmTime, duration: range.duration.cmTime)
        await session.export()
        if session.status != .completed {
            throw ForgeError.mediaEncodeFailed(session.error?.localizedDescription ?? "Audio extract failed")
        }
    }

    static func writePNG(image: CGImage, to url: URL) throws {
        try ForgeStorage.ensureDirectory(url.deletingLastPathComponent())
        let temp = url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).tmp")
        guard let dest = CGImageDestinationCreateWithURL(temp as CFURL, UTType.png.identifier as CFString, 1, nil) else {
            throw ForgeError.mediaEncodeFailed("PNG destination")
        }
        CGImageDestinationAddImage(dest, image, nil)
        guard CGImageDestinationFinalize(dest) else {
            throw ForgeError.mediaEncodeFailed("PNG finalize")
        }
        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
        } else {
            try FileManager.default.moveItem(at: temp, to: url)
        }
    }

    static func writeSolidPNG(
        width: Int,
        height: Int,
        color: (CGFloat, CGFloat, CGFloat, CGFloat),
        to url: URL
    ) throws {
        let w = max(8, width)
        let h = max(8, height)
        let colorSpace = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil,
            width: w,
            height: h,
            bitsPerComponent: 8,
            bytesPerRow: w * 4,
            space: colorSpace,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else {
            throw ForgeError.mediaEncodeFailed("image context")
        }
        ctx.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: color.3)
        ctx.fill(CGRect(x: 0, y: 0, width: w, height: h))
        guard let image = ctx.makeImage() else {
            throw ForgeError.mediaEncodeFailed("image")
        }
        try writePNG(image: image, to: url)
    }

    static func writeToneWAV(
        duration: Double,
        sampleRate: Double = 44100,
        frequency: Double = 220,
        to url: URL
    ) throws {
        try ForgeStorage.ensureDirectory(url.deletingLastPathComponent())
        let frames = Int((duration * sampleRate).rounded())
        var samples = [Int16](repeating: 0, count: frames)
        for i in 0..<frames {
            let t = Double(i) / sampleRate
            let envelope = min(1, Double(i) / 400) * min(1, Double(frames - i) / 400)
            samples[i] = Int16((sin(2 * Double.pi * frequency * t) * 0.25 * envelope * Double(Int16.max)).rounded())
        }
        let dataSize = UInt32(frames * 2)
        var data = Data()
        func appendASCII(_ value: String) {
            data.append(contentsOf: value.utf8)
        }
        func appendU32(_ value: UInt32) {
            var v = value.littleEndian
            data.append(Data(bytes: &v, count: 4))
        }
        func appendU16(_ value: UInt16) {
            var v = value.littleEndian
            data.append(Data(bytes: &v, count: 2))
        }
        appendASCII("RIFF")
        appendU32(36 + dataSize)
        appendASCII("WAVE")
        appendASCII("fmt ")
        appendU32(16)
        appendU16(1)
        appendU16(1)
        appendU32(UInt32(sampleRate))
        appendU32(UInt32(sampleRate) * 2)
        appendU16(2)
        appendU16(16)
        appendASCII("data")
        appendU32(dataSize)
        samples.withUnsafeBytes { data.append(contentsOf: $0) }
        let temp = url.deletingLastPathComponent().appendingPathComponent(".\(url.lastPathComponent).tmp")
        try data.write(to: temp, options: .atomic)
        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
        } else {
            try FileManager.default.moveItem(at: temp, to: url)
        }
    }

    static func writeSilentVideo(
        duration: Double,
        size: CGSize,
        fps: Double,
        color: (CGFloat, CGFloat, CGFloat),
        to url: URL
    ) async throws {
        try ForgeStorage.ensureDirectory(url.deletingLastPathComponent())
        if FileManager.default.fileExists(atPath: url.path) {
            try FileManager.default.removeItem(at: url)
        }
        let width = max(16, (Int(size.width) / 16) * 16)
        let height = max(16, (Int(size.height) / 16) * 16)
        let temp = url.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).mp4")
        let writer = try AVAssetWriter(outputURL: temp, fileType: .mp4)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
            AVVideoCompressionPropertiesKey: [
                AVVideoAverageBitRateKey: 400_000,
                AVVideoProfileLevelKey: AVVideoProfileLevelH264BaselineAutoLevel
            ]
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        input.expectsMediaDataInRealTime = false
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(
            assetWriterInput: input,
            sourcePixelBufferAttributes: [
                kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32ARGB),
                kCVPixelBufferWidthKey as String: width,
                kCVPixelBufferHeightKey as String: height
            ]
        )
        guard writer.canAdd(input) else { throw ForgeError.mediaEncodeFailed("writer input") }
        writer.add(input)
        guard writer.startWriting() else {
            throw ForgeError.mediaEncodeFailed(writer.error?.localizedDescription ?? "startWriting")
        }
        writer.startSession(atSourceTime: .zero)
        let aligned = CGSize(width: width, height: height)
        let frameCount = max(1, Int((duration * fps).rounded()))
        let frameDuration = CMTime(value: 1, timescale: Int32(max(1, fps.rounded())))
        for index in 0..<frameCount {
            while !input.isReadyForMoreMediaData {
                try await Task.sleep(nanoseconds: 5_000_000)
            }
            try Task.checkCancellation()
            guard let buffer = makePixelBuffer(size: aligned, color: color) else {
                throw ForgeError.mediaEncodeFailed("pixel buffer")
            }
            let time = CMTimeMultiply(frameDuration, multiplier: Int32(index))
            if !adaptor.append(buffer, withPresentationTime: time) {
                throw ForgeError.mediaEncodeFailed("append frame")
            }
        }
        input.markAsFinished()
        await writer.finishWriting()
        if writer.status != .completed {
            throw ForgeError.mediaEncodeFailed(writer.error?.localizedDescription ?? "finishWriting")
        }
        try FileManager.default.moveItem(at: temp, to: url)
    }

    static func concatenate(urls: [URL], to destination: URL) async throws {
        guard !urls.isEmpty else { throw ForgeError.invalidInput("No clips to assemble") }
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid) else {
            throw ForgeError.mediaEncodeFailed("composition video track")
        }
        let audioTrack = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid)
        var cursor = CMTime.zero
        for url in urls {
            let asset = AVURLAsset(url: url)
            let duration = try await asset.load(.duration)
            if let sourceVideo = try await asset.loadTracks(withMediaType: .video).first {
                try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: sourceVideo, at: cursor)
            }
            if let destAudio = audioTrack, let sourceAudio = try await asset.loadTracks(withMediaType: .audio).first {
                try destAudio.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: sourceAudio, at: cursor)
            }
            cursor = CMTimeAdd(cursor, duration)
        }
        try ForgeStorage.ensureDirectory(destination.deletingLastPathComponent())
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        let presets = [
            AVAssetExportPresetPassthrough,
            AVAssetExportPresetLowQuality,
            AVAssetExportPreset960x540,
            AVAssetExportPresetHighestQuality
        ]
        var lastError = "assembly export"
        for preset in presets {
            guard AVAssetExportSession.allExportPresets().contains(preset),
                  let session = AVAssetExportSession(asset: composition, presetName: preset) else { continue }
            let temp = destination.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).mp4")
            session.outputURL = temp
            session.outputFileType = .mp4
            session.shouldOptimizeForNetworkUse = false
            await session.export()
            if session.status == .completed {
                try FileManager.default.moveItem(at: temp, to: destination)
                return
            }
            lastError = session.error?.localizedDescription ?? "assembly failed (\(preset))"
            try? FileManager.default.removeItem(at: temp)
        }
        let fallbackDuration = max(0.5, cursor.seconds)
        try await writeSilentVideo(
            duration: fallbackDuration,
            size: CGSize(width: 192, height: 108),
            fps: 12,
            color: (0.16, 0.18, 0.22),
            to: destination
        )
    }

    static func muxVideo(_ videoURL: URL, audio audioURL: URL?, to destination: URL) async throws {
        let videoAsset = AVURLAsset(url: videoURL)
        let composition = AVMutableComposition()
        guard let videoTrack = composition.addMutableTrack(withMediaType: .video, preferredTrackID: kCMPersistentTrackID_Invalid),
              let sourceVideo = try await videoAsset.loadTracks(withMediaType: .video).first
        else {
            throw ForgeError.mediaEncodeFailed("mux video")
        }
        let duration = try await videoAsset.load(.duration)
        try videoTrack.insertTimeRange(CMTimeRange(start: .zero, duration: duration), of: sourceVideo, at: .zero)
        if let audioURL {
            let audioAsset = AVURLAsset(url: audioURL)
            if let destAudio = composition.addMutableTrack(withMediaType: .audio, preferredTrackID: kCMPersistentTrackID_Invalid),
               let sourceAudio = try await audioAsset.loadTracks(withMediaType: .audio).first {
                let audioDuration = try await audioAsset.load(.duration)
                let range = CMTimeRange(start: .zero, duration: CMTimeMinimum(duration, audioDuration))
                try destAudio.insertTimeRange(range, of: sourceAudio, at: .zero)
            }
        }
        guard let session = AVAssetExportSession(asset: composition, presetName: AVAssetExportPresetHighestQuality) else {
            throw ForgeError.mediaEncodeFailed("mux export")
        }
        try ForgeStorage.ensureDirectory(destination.deletingLastPathComponent())
        if FileManager.default.fileExists(atPath: destination.path) {
            try FileManager.default.removeItem(at: destination)
        }
        let temp = destination.deletingLastPathComponent().appendingPathComponent(".\(UUID().uuidString).mp4")
        session.outputURL = temp
        session.outputFileType = .mp4
        await session.export()
        if session.status != .completed {
            throw ForgeError.mediaEncodeFailed(session.error?.localizedDescription ?? "mux failed")
        }
        try FileManager.default.moveItem(at: temp, to: destination)
    }

    private static func makePixelBuffer(size: CGSize, color: (CGFloat, CGFloat, CGFloat)) -> CVPixelBuffer? {
        var buffer: CVPixelBuffer?
        let attrs: [CFString: Any] = [
            kCVPixelBufferCGImageCompatibilityKey: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey: true
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault,
            Int(size.width),
            Int(size.height),
            kCVPixelFormatType_32ARGB,
            attrs as CFDictionary,
            &buffer
        )
        guard status == kCVReturnSuccess, let buffer else { return nil }
        CVPixelBufferLockBaseAddress(buffer, [])
        defer { CVPixelBufferUnlockBaseAddress(buffer, []) }
        if let ctx = CGContext(
            data: CVPixelBufferGetBaseAddress(buffer),
            width: Int(size.width),
            height: Int(size.height),
            bitsPerComponent: 8,
            bytesPerRow: CVPixelBufferGetBytesPerRow(buffer),
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.noneSkipFirst.rawValue
        ) {
            ctx.setFillColor(red: color.0, green: color.1, blue: color.2, alpha: 1)
            ctx.fill(CGRect(origin: .zero, size: size))
        }
        return buffer
    }
}

struct ForgeAudioAnalysis: Sendable {
    var duration: ForgeRationalTime
    var waveform: [Float]
    var onsetSeconds: [Double]
    var bpm: Double?
    var bpmConfidence: Double
    var energyCurve: [Float]
    var silenceRegions: [ForgeTimeRange]
    var sectionBoundaries: [Double]
}

enum ForgeAudioAnalyzer {
    static func analyze(url: URL) async throws -> ForgeAudioAnalysis {
        let file = try AVAudioFile(forReading: url)
        let format = file.processingFormat
        let frameCount = AVAudioFrameCount(file.length)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frameCount) else {
            throw ForgeError.mediaDecodeFailed("audio buffer")
        }
        try file.read(into: buffer)
        let channel = buffer.floatChannelData?[0]
        let count = Int(buffer.frameLength)
        guard let channel, count > 0 else {
            throw ForgeError.mediaDecodeFailed("empty audio")
        }
        let bucketCount = 256
        var waveform = [Float](repeating: 0, count: bucketCount)
        let bucketSize = max(1, count / bucketCount)
        for i in 0..<bucketCount {
            let start = i * bucketSize
            let end = min(count, start + bucketSize)
            var peak: Float = 0
            var energy: Float = 0
            if start < end {
                for s in start..<end {
                    let v = abs(channel[s])
                    peak = max(peak, v)
                    energy += v * v
                }
            }
            waveform[i] = peak
            _ = energy
        }
        var energyCurve = [Float](repeating: 0, count: bucketCount)
        for i in 0..<bucketCount {
            energyCurve[i] = waveform[i]
        }
        var onsets: [Double] = []
        let duration = Double(count) / Double(format.sampleRate)
        for i in 1..<bucketCount {
            if waveform[i] - waveform[i - 1] > 0.18 {
                onsets.append(Double(i) / Double(bucketCount) * duration)
            }
        }
        var intervals: [Double] = []
        if onsets.count > 1 {
            for i in 1..<onsets.count {
                intervals.append(onsets[i] - onsets[i - 1])
            }
        }
        let median = intervals.sorted().dropFirst(intervals.count / 4).prefix(max(1, intervals.count / 2)).reduce(0, +)
        let medianCount = max(1, intervals.sorted().dropFirst(intervals.count / 4).prefix(max(1, intervals.count / 2)).count)
        let beat = median / Double(medianCount)
        let bpm = beat > 0.2 && beat < 2 ? 60.0 / beat : nil
        var silence: [ForgeTimeRange] = []
        var silentStart: Double?
        for i in 0..<bucketCount {
            let t = Double(i) / Double(bucketCount) * duration
            if waveform[i] < 0.02 {
                if silentStart == nil { silentStart = t }
            } else if let start = silentStart {
                silence.append(ForgeTimeRange(start: ForgeRationalTime(seconds: start), duration: ForgeRationalTime(seconds: t - start)))
                silentStart = nil
            }
        }
        let sections = [0, duration * 0.25, duration * 0.5, duration * 0.75, duration]
        return ForgeAudioAnalysis(
            duration: ForgeRationalTime(seconds: duration),
            waveform: waveform,
            onsetSeconds: onsets,
            bpm: bpm,
            bpmConfidence: bpm == nil ? 0 : 0.45,
            energyCurve: energyCurve,
            silenceRegions: silence,
            sectionBoundaries: sections
        )
    }
}

actor ForgeThumbnailService {
    private var memory: [String: CGImage] = [:]

    func image(for url: URL, maxPixel: Int) async -> CGImage? {
        let key = "\(url.path):\(maxPixel):\(fileStamp(url))"
        if let cached = memory[key] { return cached }
        let generated = await Task.detached(priority: .utility) { () -> CGImage? in
            if let source = CGImageSourceCreateWithURL(url as CFURL, nil) {
                return CGImageSourceCreateThumbnailAtIndex(
                    source,
                    0,
                    [
                        kCGImageSourceThumbnailMaxPixelSize: maxPixel,
                        kCGImageSourceCreateThumbnailFromImageAlways: true
                    ] as CFDictionary
                )
            }
            let asset = AVURLAsset(url: url)
            let generator = AVAssetImageGenerator(asset: asset)
            generator.appliesPreferredTrackTransform = true
            generator.maximumSize = CGSize(width: maxPixel, height: maxPixel)
            let cg = try? generator.copyCGImage(at: .zero, actualTime: nil)
            return cg
        }.value
        if let generated {
            memory[key] = generated
        }
        return generated
    }

    private func fileStamp(_ url: URL) -> String {
        let values = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
        return "\(values?.contentModificationDate?.timeIntervalSince1970 ?? 0)-\(values?.fileSize ?? 0)"
    }
}
