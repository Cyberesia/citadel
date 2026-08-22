import Foundation

/// Isolated Apple Silicon MLX helper: a versioned Python runtime that Forge
/// provisions itself (python-build-standalone + venv). Used for PocketAI LTX-2.3
/// and MuseTalk's neural core. Not a user Homebrew install, and not Citadel mlx-swift.
enum ForgeMLXPythonRuntime {
    static let ltxRepoID = "PocketAiHub/LTX-2.3-Distilled-MLX"
    /// LTX-2.3 prompt encoder — not the Auteur planning LLM.
    static let ltxTextEncoderRepoID = "mlx-community/gemma-3-12b-it-4bit"
    static let ltxTextEncoderFallbackRepoIDs = [
        "mlx-community/gemma-3-12b-it-qat-4bit",
        "mlx-community/gemma-3-12b-it-4bit"
    ]
    static let ltxTextEncoderDownloadBytes: Int64 = 8_000_000_000
    static let pythonStandaloneTag = "20260408"
    static let pythonStandaloneURL = URL(string: "https://github.com/astral-sh/python-build-standalone/releases/download/20260408/cpython-3.12.13+20260408-aarch64-apple-darwin-install_only.tar.gz")!
    static let museTalkPackage = "git+https://github.com/xocialize/musetalk-mlx.git"

    static func supportRoot() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("Citadel/ForgeMLX", isDirectory: true)
    }

    static func venvDirectory() -> URL {
        supportRoot().appendingPathComponent("venv", isDirectory: true)
    }

    static func venvPython() -> URL {
        venvDirectory().appendingPathComponent("bin/python3")
    }

    static func pythonStandaloneRoot() -> URL {
        supportRoot().appendingPathComponent("python-standalone", isDirectory: true)
    }

    static func managedPython() -> URL {
        pythonStandaloneRoot().appendingPathComponent("python/bin/python3")
    }

    static func python311OrNewer() throws -> URL {
        if FileManager.default.isExecutableFile(atPath: managedPython().path) {
            return managedPython()
        }
        let names = [
            "python3.13", "python3.12", "python3.11",
            "/usr/bin/python3",
            "python3"
        ]
        var lastError: String?
        for name in names {
            guard let url = resolveExecutable(name) else { continue }
            do {
                let output = try runCapturing(
                    executable: url,
                    arguments: ["-c", "import sys; v=sys.version_info; print(f'{v.major}.{v.minor}')"]
                )
                let parts = output.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: ".")
                guard let major = parts.first.flatMap({ Int($0) }),
                      let minor = parts.dropFirst().first.flatMap({ Int($0) }) else { continue }
                if major > 3 || (major == 3 && minor >= 11) {
                    return url
                }
                lastError = "\(url.path) is Python \(major).\(minor)"
            } catch {
                lastError = error.localizedDescription
            }
        }
        throw ForgeError.inferenceFailed(L10n.forgeManagedRuntimeMissing + (lastError.map { " (\($0))" } ?? ""))
    }

    static func ensurePython() throws -> URL {
        if let existing = try? python311OrNewer() {
            return existing
        }
        try installStandalonePython()
        guard FileManager.default.isExecutableFile(atPath: managedPython().path) else {
            throw ForgeError.inferenceFailed(L10n.forgeManagedRuntimeMissing)
        }
        return managedPython()
    }

    static func ffmpegAvailable() -> Bool {
        resolveExecutable("ffmpeg") != nil
            || FileManager.default.isExecutableFile(atPath: "/opt/homebrew/bin/ffmpeg")
            || FileManager.default.isExecutableFile(atPath: "/usr/local/bin/ffmpeg")
    }

    static func localLTXTextEncoderPath() -> String? {
        for repo in ltxTextEncoderFallbackRepoIDs {
            if let path = CoworkMLXHubCache.localModelPath(forRepoID: repo) {
                return path
            }
        }
        return nil
    }

    static func huggingfaceEnvironment() -> [String: String] {
        var env = ProcessInfo.processInfo.environment
        extraPathDirectories().forEach { directory in
            let current = env["PATH"] ?? "/usr/bin:/bin"
            if !current.split(separator: ":").contains(where: { String($0) == directory }) {
                env["PATH"] = directory + ":" + current
            }
        }
        if let token = CoworkHuggingFaceTokenStore.resolvedToken(), !token.isEmpty {
            env["HF_TOKEN"] = token
            env["HUGGING_FACE_HUB_TOKEN"] = token
        }
        let hub = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".cache/huggingface/hub", isDirectory: true)
        env["HF_HUB_CACHE"] = hub.path
        env["HF_HUB_ENABLE_HF_TRANSFER"] = "0"
        env["PYTHONUNBUFFERED"] = "1"
        return env
    }

    static func ensureLTXRuntime(modelDirectory: URL) async throws {
        try Task.checkCancellation()
        let python = try ensurePython()
        let venv = venvDirectory()
        let venvPy = venvPython()
        let fm = FileManager.default
        try fm.createDirectory(at: supportRoot(), withIntermediateDirectories: true)
        if !fm.isExecutableFile(atPath: venvPy.path) {
            _ = try runCapturing(
                executable: python,
                arguments: ["-m", "venv", venv.path]
            )
        }
        let marker = venv.appendingPathComponent(".citadel-pocketai-ltx")
        let markerValue = modelDirectory.path + "\n"
        if let existing = try? String(contentsOf: marker, encoding: .utf8), existing == markerValue {
            return
        }
        try Task.checkCancellation()
        _ = try runCapturing(
            executable: venvPy,
            arguments: ["-m", "pip", "install", "--upgrade", "pip"]
        )
        try Task.checkCancellation()
        _ = try runCapturing(
            executable: venvPy,
            arguments: ["-m", "pip", "install", "--upgrade", "-e", modelDirectory.path]
        )
        try markerValue.write(to: marker, atomically: true, encoding: .utf8)
    }

    static func ensureMuseTalkRuntime() throws {
        let python = try ensurePython()
        let venvPy = venvPython()
        let fm = FileManager.default
        try fm.createDirectory(at: supportRoot(), withIntermediateDirectories: true)
        if !fm.isExecutableFile(atPath: venvPy.path) {
            _ = try runCapturing(executable: python, arguments: ["-m", "venv", venvDirectory().path])
        }
        let marker = venvDirectory().appendingPathComponent(".citadel-musetalk-mlx")
        if fm.fileExists(atPath: marker.path) {
            return
        }
        _ = try runCapturing(executable: venvPy, arguments: ["-m", "pip", "install", "--upgrade", "pip"])
        _ = try runCapturing(
            executable: venvPy,
            arguments: ["-m", "pip", "install", "--upgrade", museTalkPackage]
        )
        try "ok\n".write(to: marker, atomically: true, encoding: .utf8)
    }

    static func museTalkHelperURL() throws -> URL {
        let url = supportRoot().appendingPathComponent("musetalk_infer.py")
        try museTalkHelperSource.write(to: url, atomically: true, encoding: .utf8)
        return url
    }

    private static func installStandalonePython() throws {
        let root = pythonStandaloneRoot()
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let archive = root.appendingPathComponent("cpython-install_only.tar.gz")
        let data = try Data(contentsOf: pythonStandaloneURL)
        try data.write(to: archive, options: .atomic)
        let extract = Process()
        extract.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
        extract.arguments = ["-xzf", archive.path, "-C", root.path]
        try extract.run()
        extract.waitUntilExit()
        guard extract.terminationStatus == 0 else {
            throw ForgeError.downloadFailed("python-standalone")
        }
        try? fm.removeItem(at: archive)
        guard fm.isExecutableFile(atPath: managedPython().path) else {
            throw ForgeError.downloadFailed("python-standalone binary missing")
        }
    }

    static func pocketaiCLI() throws -> URL {
        let url = venvDirectory().appendingPathComponent("bin/pocketai-ltx-video")
        guard FileManager.default.isExecutableFile(atPath: url.path) else {
            throw ForgeError.inferenceFailed(L10n.forgeManagedRuntimeMissing)
        }
        return url
    }

    @discardableResult
    static func runCapturing(
        executable: URL,
        arguments: [String],
        currentDirectory: URL? = nil,
        environment: [String: String]? = nil
    ) throws -> String {
        let session = ForgeProcessBox()
        let process = Process()
        process.executableURL = executable
        process.arguments = arguments
        process.currentDirectoryURL = currentDirectory
        process.environment = environment ?? huggingfaceEnvironment()
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        session.process = process

        try process.run()
        while process.isRunning {
            if Task.isCancelled {
                process.terminate()
                throw CancellationError()
            }
            Thread.sleep(forTimeInterval: 0.2)
        }
        let outData = stdout.fileHandleForReading.readDataToEndOfFile()
        let errData = stderr.fileHandleForReading.readDataToEndOfFile()
        let out = String(data: outData, encoding: .utf8) ?? ""
        let err = String(data: errData, encoding: .utf8) ?? ""
        if process.terminationStatus != 0 {
            let combined = (err.isEmpty ? out : err).trimmingCharacters(in: .whitespacesAndNewlines)
            throw ForgeError.inferenceFailed(combined.isEmpty ? "exit \(process.terminationStatus)" : combined)
        }
        return out
    }

    private static func extraPathDirectories() -> [String] {
        [pythonStandaloneRoot().appendingPathComponent("python/bin").path]
    }

    private static func resolveExecutable(_ name: String) -> URL? {
        if name.hasPrefix("/") {
            return FileManager.default.isExecutableFile(atPath: name) ? URL(fileURLWithPath: name) : nil
        }
        if let found = findOnPath(name) {
            return URL(fileURLWithPath: found)
        }
        return nil
    }

    private static func findOnPath(_ name: String) -> String? {
        var search = extraPathDirectories()
        if let path = ProcessInfo.processInfo.environment["PATH"] {
            search.append(contentsOf: path.split(separator: ":").map(String.init))
        }
        for directory in search {
            let candidate = (directory as NSString).appendingPathComponent(name)
            if FileManager.default.isExecutableFile(atPath: candidate) {
                return candidate
            }
        }
        return nil
    }

    private static let museTalkHelperSource = #"""
import sys
from pathlib import Path

import cv2
import mlx.core as mx
import numpy as np
from musetalk_mlx.pipeline_mlx import MuseTalkPipeline

def main():
    weights, crops_dir, audio, out_dir, fps = sys.argv[1], Path(sys.argv[2]), sys.argv[3], Path(sys.argv[4]), float(sys.argv[5])
    out_dir.mkdir(parents=True, exist_ok=True)
    pipe = MuseTalkPipeline.from_pretrained_mlx(weights)
    crops = []
    for path in sorted(crops_dir.glob("*.png")):
        img = cv2.imread(str(path))
        if img is None:
            raise SystemExit(f"unreadable crop {path}")
        if img.shape[0] != 256 or img.shape[1] != 256:
            img = cv2.resize(img, (256, 256), interpolation=cv2.INTER_AREA)
        crops.append(img)
    if not crops:
        raise SystemExit("no crops")
    chunks = pipe.encode_audio_from_wav(audio, fps=fps)
    latents = [pipe.get_latents_for_unet(crop) for crop in crops]
    latent_stack = mx.concatenate(latents, axis=0)
    n = latent_stack.shape[0]
    if chunks.shape[0] < n:
        pad = mx.repeat(chunks[-1:], n - chunks.shape[0], axis=0)
        chunks = mx.concatenate([chunks, pad], axis=0)
    elif chunks.shape[0] > n:
        chunks = chunks[:n]
    faces = pipe.run_batched(latent_stack, chunks, batch_size=8)
    for index, face in enumerate(faces):
        cv2.imwrite(str(out_dir / f"{index:05d}.png"), face)

if __name__ == "__main__":
    main()
"""#
}

private final class ForgeProcessBox: @unchecked Sendable {
    var process: Process?
}
