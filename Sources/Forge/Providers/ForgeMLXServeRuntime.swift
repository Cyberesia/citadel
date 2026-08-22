import Foundation

/// Managed mlx-serve (Zig + MLX) helper. Isolated, versioned, no Homebrew.
/// Binary: GitHub release `mlx-serve-bin-macos-arm64.tar.gz`.
actor ForgeMLXServeRuntime {
    static let shared = ForgeMLXServeRuntime()

    static let releaseTag = "v26.8.8"
    static let downloadURL = URL(string: "https://github.com/ddalcu/mlx-serve/releases/download/v26.8.8/mlx-serve-bin-macos-arm64.tar.gz")!
    static let preferredPort = 11_234

    private var process: Process?
    private var servingModelPath: String?
    private var servingPort: Int = preferredPort

    static func supportRoot() -> URL {
        ForgeMLXPythonRuntime.supportRoot().appendingPathComponent("mlx-serve", isDirectory: true)
    }

    static func binaryURL() -> URL {
        supportRoot().appendingPathComponent("mlx-serve")
    }

    func isBinaryInstalled() -> Bool {
        FileManager.default.isExecutableFile(atPath: Self.binaryURL().path)
    }

    func isHealthy(port: Int? = nil) async -> Bool {
        let port = port ?? servingPort
        guard let url = URL(string: "http://127.0.0.1:\(port)/v1/models") else { return false }
        var request = URLRequest(url: url)
        request.timeoutInterval = 1.5
        request.httpMethod = "GET"
        do {
            let (_, response) = try await URLSession.shared.data(for: request)
            return (response as? HTTPURLResponse)?.statusCode == 200
        } catch {
            return false
        }
    }

    func ensureBinary() async throws {
        if isBinaryInstalled() { return }
        try await Task.detached { try Self.downloadAndExtract() }.value
    }

    func ensureServing(modelPath: String) async throws {
        try await ensureBinary()
        if await isHealthy(port: Self.preferredPort), process == nil {
            servingPort = Self.preferredPort
            servingModelPath = modelPath
            return
        }
        if process?.isRunning == true, servingModelPath == modelPath, await isHealthy() {
            return
        }
        await stop()
        let port = Self.preferredPort
        let binary = Self.binaryURL()
        let proc = Process()
        proc.executableURL = binary
        proc.arguments = ["--model", modelPath, "--serve"]
        proc.currentDirectoryURL = binary.deletingLastPathComponent()
        var env = ProcessInfo.processInfo.environment
        env["MLX_SERVE_PORT"] = String(port)
        proc.environment = env
        proc.standardOutput = FileHandle.nullDevice
        proc.standardError = FileHandle.nullDevice
        try proc.run()
        process = proc
        servingModelPath = modelPath
        servingPort = port
        for _ in 0..<40 {
            if Task.isCancelled {
                proc.terminate()
                throw CancellationError()
            }
            if await isHealthy(port: port) { return }
            try await Task.sleep(nanoseconds: 250_000_000)
        }
        throw ForgeError.inferenceFailed(L10n.forgeManagedRuntimeMissing)
    }

    func stop() {
        process?.terminate()
        process = nil
        servingModelPath = nil
    }

    func generateVideo(
        prompt: String,
        width: Int,
        height: Int,
        frames: Int,
        steps: Int,
        seed: Int?,
        turbo: Bool,
        output: URL
    ) async throws {
        let payload: [String: Any] = {
            var body: [String: Any] = [
                "prompt": prompt,
                "width": width,
                "height": height,
                "num_frames": frames,
                "steps": steps
            ]
            if let seed { body["seed"] = seed }
            if turbo { body["turbo"] = true }
            return body
        }()
        try await postBinary(path: "/v1/video/generations", payload: payload, to: output)
    }

    func generateMusic(
        prompt: String,
        lyrics: String,
        durationSeconds: Int,
        output: URL
    ) async throws {
        let payload: [String: Any] = [
            "prompt": prompt,
            "lyrics": lyrics,
            "duration_seconds": max(1, min(360, durationSeconds))
        ]
        try await postBinary(path: "/v1/audio/music-generations", payload: payload, to: output)
    }

    private func postBinary(path: String, payload: [String: Any], to output: URL) async throws {
        guard let url = URL(string: "http://127.0.0.1:\(servingPort)\(path)") else {
            throw ForgeError.inferenceFailed(L10n.forgeManagedRuntimeMissing)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.timeoutInterval = 60 * 60
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)
        let (data, response) = try await URLSession.shared.data(for: request)
        let status = (response as? HTTPURLResponse)?.statusCode ?? 0
        if status < 200 || status >= 300 {
            let message = String(data: data, encoding: .utf8) ?? "HTTP \(status)"
            throw ForgeError.inferenceFailed(message)
        }
        try ForgeStorage.ensureDirectory(output.deletingLastPathComponent())
        try data.write(to: output, options: .atomic)
        guard FileManager.default.fileExists(atPath: output.path), !data.isEmpty else {
            throw ForgeError.inferenceFailed("empty mlx-serve payload")
        }
    }

    private static func downloadAndExtract() throws {
        let root = supportRoot()
        let fm = FileManager.default
        try fm.createDirectory(at: root, withIntermediateDirectories: true)
        let archive = root.appendingPathComponent("mlx-serve-bin-macos-arm64.tar.gz")
        let data = try Data(contentsOf: downloadURL)
        try data.write(to: archive, options: .atomic)
        let extract = Process()
        extract.executableURL = URL(fileURLWithPath: "/usr/bin/tar")
        extract.arguments = ["-xzf", archive.path, "-C", root.path]
        try extract.run()
        extract.waitUntilExit()
        guard extract.terminationStatus == 0 else {
            throw ForgeError.downloadFailed("mlx-serve archive")
        }
        let dest = binaryURL()
        let enumerator = fm.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey])
        var found: URL?
        while let url = enumerator?.nextObject() as? URL {
            if url.lastPathComponent == "mlx-serve", url.pathExtension.isEmpty {
                found = url
                break
            }
        }
        guard let found else { throw ForgeError.downloadFailed("mlx-serve binary missing") }
        if found.standardizedFileURL != dest.standardizedFileURL {
            if fm.fileExists(atPath: dest.path) { try fm.removeItem(at: dest) }
            try fm.copyItem(at: found, to: dest)
        }
        try fm.setAttributes([.posixPermissions: 0o755], ofItemAtPath: dest.path)
        try? fm.removeItem(at: archive)
    }
}
