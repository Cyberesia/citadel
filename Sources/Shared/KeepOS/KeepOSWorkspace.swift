import Foundation

enum KeepOSRunWorkspace {
    static func root(for runID: UUID) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("Citadel/KeepOS/runs/\(runID.uuidString)", isDirectory: true)
    }

    @discardableResult
    static func prepare(runID: UUID) throws -> URL {
        let url = root(for: runID)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: url.appendingPathComponent("artifacts", isDirectory: true), withIntermediateDirectories: true)
        return url
    }

    static func writeOutput(_ text: String, runID: UUID) {
        let url = root(for: runID).appendingPathComponent("output.md")
        try? text.write(to: url, atomically: true, encoding: .utf8)
    }

    static func writeMetadata(_ run: KeepOSRun) {
        let url = root(for: run.id).appendingPathComponent("metadata.json")
        if let data = try? KeepOSJSON.encoder.encode(run) {
            try? data.write(to: url, options: .atomic)
        }
    }

    static func listFiles(runID: UUID) -> [URL] {
        let root = root(for: runID)
        guard let enumerator = FileManager.default.enumerator(at: root, includingPropertiesForKeys: [.isRegularFileKey]) else {
            return []
        }
        return enumerator.compactMap { $0 as? URL }.filter { url in
            (try? url.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }
    }
}
