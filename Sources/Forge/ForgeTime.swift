import CoreMedia
import Foundation

/// Codable rational time used for Forge persistence. Convert to `CMTime` at runtime.
struct ForgeRationalTime: Codable, Hashable, Sendable, Comparable {
    var value: Int64
    var timescale: Int32

    static let zero = ForgeRationalTime(value: 0, timescale: 600)

    init(value: Int64, timescale: Int32) {
        self.value = value
        self.timescale = max(1, timescale)
    }

    init(seconds: Double, timescale: Int32 = 600) {
        let scale = max(1, timescale)
        self.value = Int64((seconds * Double(scale)).rounded())
        self.timescale = scale
    }

    init(cmTime: CMTime) {
        if cmTime.isValid && !cmTime.isIndefinite {
            self.value = cmTime.value
            self.timescale = cmTime.timescale == 0 ? 600 : cmTime.timescale
        } else {
            self.value = 0
            self.timescale = 600
        }
    }

    var seconds: Double {
        Double(value) / Double(timescale)
    }

    var cmTime: CMTime {
        CMTime(value: value, timescale: timescale)
    }

    static func < (lhs: ForgeRationalTime, rhs: ForgeRationalTime) -> Bool {
        lhs.seconds < rhs.seconds
    }

    func adding(_ other: ForgeRationalTime) -> ForgeRationalTime {
        ForgeRationalTime(cmTime: CMTimeAdd(cmTime, other.cmTime))
    }

    func subtracting(_ other: ForgeRationalTime) -> ForgeRationalTime {
        ForgeRationalTime(cmTime: CMTimeSubtract(cmTime, other.cmTime))
    }

    func clamped(to range: ForgeTimeRange) -> ForgeRationalTime {
        if self < range.start { return range.start }
        if self > range.end { return range.end }
        return self
    }
}

struct ForgeTimeRange: Codable, Hashable, Sendable {
    var start: ForgeRationalTime
    var duration: ForgeRationalTime

    var end: ForgeRationalTime { start.adding(duration) }

    var seconds: Double { duration.seconds }

    func contains(_ time: ForgeRationalTime) -> Bool {
        time >= start && time <= end
    }

    func overlaps(_ other: ForgeTimeRange) -> Bool {
        start < other.end && other.start < end
    }
}

enum ForgeFrameMath {
    static func time(forFrame frame: Int, fps: Double) -> ForgeRationalTime {
        let safeFPS = fps > 0 ? fps : 24
        let timescale = Self.timescale(forFPS: safeFPS)
        let value = Int64((Double(frame) * Double(timescale) / safeFPS).rounded())
        return ForgeRationalTime(value: value, timescale: timescale)
    }

    static func frame(for time: ForgeRationalTime, fps: Double) -> Int {
        let safeFPS = fps > 0 ? fps : 24
        return max(0, Int((time.seconds * safeFPS).rounded()))
    }

    static func duration(frames: Int, fps: Double) -> ForgeRationalTime {
        time(forFrame: frames, fps: fps)
    }

    static func timescale(forFPS fps: Double) -> Int32 {
        if abs(fps - 23.976) < 0.01 || abs(fps - 24000.0 / 1001.0) < 0.01 {
            return 24000
        }
        if abs(fps - 29.97) < 0.01 || abs(fps - 30000.0 / 1001.0) < 0.01 {
            return 30000
        }
        if fps == fps.rounded() {
            return Int32(fps.rounded())
        }
        return 600
    }
}

/// LTX / mlx-serve video length: `num_frames % 8 == 1`.
enum ForgeVideoTiming {
    static let mlxServeFPS = ["24", "25"]
    static let mlxServeMinFrames = 9
    static let mlxServeMaxFrames = 97
    static let ltx23MaxFrames = 49

    static func validFrames(min: Int = mlxServeMinFrames, max: Int = mlxServeMaxFrames) -> [Int] {
        var frames: [Int] = []
        var n = min
        while n % 8 != 1 { n += 1 }
        while n <= max {
            frames.append(n)
            n += 8
        }
        return frames
    }

    static func durationSeconds(frames: Int, fps: Double) -> Double {
        Double(frames) / max(1, fps)
    }

    static func maxDurationSeconds(maxFrames: Int, fps: Double = 24) -> Double {
        durationSeconds(frames: maxFrames, fps: fps)
    }

    static func durationChoices(maxFrames: Int, fps: Double = 24) -> [String] {
        let maxSeconds = max(1, Int(maxDurationSeconds(maxFrames: maxFrames, fps: fps).rounded(.down)))
        return (1...maxSeconds).map(String.init)
    }

    static func frameCount(duration: Double, fps: Double, minFrames: Int, maxFrames: Int) -> Int {
        let raw = max(1, Int((duration * max(1, fps)).rounded()))
        var frames = ((raw + 7) / 8) * 8 + 1
        if frames < minFrames { frames = minFrames }
        if frames > maxFrames { frames = maxFrames }
        while frames % 8 != 1, frames > minFrames { frames -= 1 }
        return frames
    }
}
