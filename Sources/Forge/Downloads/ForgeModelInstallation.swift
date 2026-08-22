import Foundation
import AppKit

@MainActor
final class ForgeModelInstallationManager {
    func snapshot() -> [String: ForgeModelInstallationState] { [:] }

    func resolvedState(
        descriptor: ForgeModelDescriptor,
        availability: ForgeProviderAvailability
    ) -> ForgeModelInstallationState {
        availability.installationState
    }

    func installLLM(repoID: String, expectedBytes: Int64 = 0) {
        CoworkMLXModelLibrary.shared.startDownload(repoID: repoID, expectedBytes: expectedBytes)
    }

    func cancelLLM() {
        CoworkMLXModelLibrary.shared.cancelDownload()
    }

    func removeLLM(repoID: String) throws {
        try CoworkMLXModelLibrary.shared.deleteCache(repoID: repoID)
    }

    func reveal(repoID: String) {
        if let path = CoworkMLXHubCache.localModelPath(forRepoID: repoID) {
            NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: path)])
        } else {
            let url = CoworkMLXHubCache.citadelCacheDirectory(forRepoID: repoID)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        }
    }

    static func openLicense(_ license: ForgeModelLicense) {
        open(license.licenseURL ?? license.sourceURL)
    }

    static func openSource(_ descriptor: ForgeModelDescriptor) {
        if let url = descriptor.license.sourceURL {
            open(url)
            return
        }
        if let repo = descriptor.huggingFaceRepoID {
            open("https://huggingface.co/\(repo)")
        }
    }

    static func openHuggingFace(repoID: String) {
        open("https://huggingface.co/\(repoID)")
    }

    private static func open(_ raw: String?) {
        guard let raw, let url = URL(string: raw) else { return }
        NSWorkspace.shared.open(url)
    }
}

struct ForgeLoRA: Codable, Identifiable, Hashable, Sendable {
    var id: UUID
    var name: String
    var source: String
    var compatibleFamilies: [ForgeModelFamily]
    var relativePath: String?
    var triggerWords: [String]
    var recommendedWeight: Double
    var license: ForgeModelLicense
    var version: String
    var active: Bool
}

actor ForgeLoRAManager {
    private var items: [ForgeLoRA] = []

    func all() -> [ForgeLoRA] { items }

    func install(_ lora: ForgeLoRA) {
        if let index = items.firstIndex(where: { $0.id == lora.id }) {
            items[index] = lora
        } else {
            items.append(lora)
        }
    }

    func remove(id: UUID) {
        items.removeAll { $0.id == id }
    }

    func setActive(id: UUID, active: Bool) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        items[index].active = active
    }
}

enum ForgeDiagnosticsSnapshot {
    static func capture(
        profile: ForgeHardwareProfile,
        jobs: [ForgeJobRecord],
        loadedProviders: Set<String>,
        lastError: String?
    ) -> [String: String] {
        [
            "mlx": profile.mlxAvailable ? "available" : "unavailable",
            "modelDirectory": ForgeStorage.rootDirectory().path,
            "loadedProviders": loadedProviders.sorted().joined(separator: ","),
            "queue": String(jobs.filter { !$0.status.isTerminal }.count),
            "memoryGB": String(profile.physicalMemoryGigabytes),
            "thermal": String(describing: profile.thermalState),
            "pressure": profile.memoryPressure.rawValue,
            "lastError": lastError ?? ""
        ]
    }
}
