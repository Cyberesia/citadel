import Foundation
import Metal
import Darwin

struct ForgeHardwareProfile: Sendable, Equatable {
    var architecture: String
    var physicalMemoryBytes: UInt64
    var metalDeviceName: String?
    var gpuFamily: String?
    var recommendedWorkingSetBytes: UInt64?
    var osVersion: String
    var mlxAvailable: Bool
    var thermalState: ProcessInfo.ThermalState
    var memoryPressure: ForgeMemoryPressure

    var physicalMemoryGigabytes: Int {
        Int(physicalMemoryBytes / 1_073_741_824)
    }

    static func current() -> ForgeHardwareProfile {
        let process = ProcessInfo.processInfo
        var metalName: String?
        var gpuFamily: String?
        var recommended: UInt64?
        if let device = MTLCreateSystemDefaultDevice() {
            metalName = device.name
            gpuFamily = device.supportsFamily(.apple8) ? "Apple8+"
                : device.supportsFamily(.apple7) ? "Apple7"
                : device.supportsFamily(.apple6) ? "Apple6"
                : "Apple"
            recommended = device.recommendedMaxWorkingSetSize
        }
        #if CITADEL_MLX_NATIVE
        let mlx = true
        #else
        let mlx = false
        #endif
        return ForgeHardwareProfile(
            architecture: process.machineHardwareName ?? "unknown",
            physicalMemoryBytes: process.physicalMemory,
            metalDeviceName: metalName,
            gpuFamily: gpuFamily,
            recommendedWorkingSetBytes: recommended,
            osVersion: process.operatingSystemVersionString,
            mlxAvailable: mlx,
            thermalState: process.thermalState,
            memoryPressure: ForgeMemoryPressure.current()
        )
    }

    var isAppleSilicon: Bool {
        architecture.lowercased().contains("arm")
    }

    func compatibility(for estimate: ForgeModelResourceEstimate) -> ForgeCompatibilityClass {
        // Size never makes a model unsupported. Only a non-Apple-Silicon Mac is.
        guard isAppleSilicon else { return .unsupported }
        let ram = physicalMemoryBytes
        if ram < estimate.unifiedMemoryBytes { return .constrained }
        if ram >= estimate.unifiedMemoryBytes * 2 { return .excellent }
        return .compatible
    }
}

enum ForgeMemoryPressure: String, Sendable {
    case normal
    case warning
    case critical
    case unknown

    static func current() -> ForgeMemoryPressure {
        var stats = vm_statistics64()
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64>.size / MemoryLayout<integer_t>.size)
        let result = withUnsafeMutablePointer(to: &stats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return .unknown }
        let free = UInt64(stats.free_count) * UInt64(vm_page_size)
        let speculative = UInt64(stats.speculative_count) * UInt64(vm_page_size)
        let available = free + speculative
        let total = ProcessInfo.processInfo.physicalMemory
        guard total > 0 else { return .unknown }
        let ratio = Double(available) / Double(total)
        if ratio < 0.05 { return .critical }
        if ratio < 0.12 { return .warning }
        return .normal
    }
}

private extension ProcessInfo {
    var machineHardwareName: String? {
        var size = 0
        sysctlbyname("hw.machine", nil, &size, nil, 0)
        var machine = [CChar](repeating: 0, count: size)
        let result = sysctlbyname("hw.machine", &machine, &size, nil, 0)
        guard result == 0 else { return nil }
        return String(cString: machine)
    }
}

struct ForgeProviderAvailability: Sendable {
    var installed: Bool
    var runtimeSupported: Bool
    var hardwareCompatible: Bool
    var reason: String?

    var installationState: ForgeModelInstallationState {
        if !hardwareCompatible { return .unsupportedHardware }
        if !installed { return .notInstalled }
        if !runtimeSupported { return .runtimeUnavailable }
        return .ready
    }
}

protocol ForgeInferenceProvider: Sendable {
    var descriptor: ForgeProviderDescriptor { get }
    func availability() async -> ForgeProviderAvailability
    func prepare() async throws
    func unload() async
}

protocol ForgeImageProvider: ForgeInferenceProvider {
    func generate(request: ForgeImageGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error>
}

protocol ForgeVideoProvider: ForgeInferenceProvider {
    func generate(request: ForgeVideoGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error>
}

protocol ForgeAudioProvider: ForgeInferenceProvider {
    func generate(request: ForgeAudioGenerationRequest) -> AsyncThrowingStream<ForgeGenerationEvent, Error>
}

protocol ForgePlanningBackend: Sendable {
    var modelID: String { get }
    func complete(system: String, user: String) async throws -> String
}

struct ForgeImageGenerationRequest: Sendable {
    var prompt: String
    var negativePrompt: String?
    var seed: Int?
    var width: Int
    var height: Int
    var parameters: [String: ForgeParameterValue]
    var referenceURLs: [URL]
    var maskURL: URL?
    var outputDirectory: URL
}

struct ForgeVideoGenerationRequest: Sendable {
    var prompt: String
    var negativePrompt: String?
    var seed: Int?
    var width: Int
    var height: Int
    var duration: ForgeRationalTime
    var frameRate: Double
    var parameters: [String: ForgeParameterValue]
    var startFrameURL: URL?
    var endFrameURL: URL?
    var audioConditionURL: URL?
    var outputDirectory: URL
}

struct ForgeAudioGenerationRequest: Sendable {
    var prompt: String
    var lyrics: String?
    var instrumental: Bool
    var duration: ForgeRationalTime
    var seed: Int?
    var parameters: [String: ForgeParameterValue]
    var outputDirectory: URL
}

actor ForgeResourceCoordinator {
    private var loadedProviderIDs: Set<String> = []
    private var estimatedBytes: UInt64 = 0
    private var heavyJobID: UUID?
    private var profile: ForgeHardwareProfile

    init(profile: ForgeHardwareProfile = .current()) {
        self.profile = profile
    }

    func refreshProfile(_ profile: ForgeHardwareProfile) {
        self.profile = profile
    }

    func currentProfile() -> ForgeHardwareProfile { profile }

    func admit(jobID: UUID, kind: ForgeJobKind, requiredBytes: UInt64) async throws {
        let live = ForgeHardwareProfile.current()
        profile.thermalState = live.thermalState
        profile.memoryPressure = live.memoryPressure
        if profile.memoryPressure == .critical && requiredBytes > 8 * 1_048_576 {
            throw ForgeError.insufficientMemory(requiredBytes: requiredBytes, availableBytes: 0)
        }
        if kind.isHeavyweight {
            if let existing = heavyJobID, existing != jobID {
                throw ForgeError.invalidInput(L10n.forgeWaitingForResources)
            }
            let available = profile.physicalMemoryBytes
            if requiredBytes > 0 && requiredBytes > available {
                throw ForgeError.insufficientMemory(requiredBytes: requiredBytes, availableBytes: available)
            }
            heavyJobID = jobID
        }
    }

    func shouldWarn(requiredBytes: UInt64) -> Bool {
        requiredBytes > profile.physicalMemoryBytes / 2
    }

    func release(jobID: UUID) {
        if heavyJobID == jobID {
            heavyJobID = nil
        }
    }

    func noteLoaded(providerID: String, bytes: UInt64) {
        loadedProviderIDs.insert(providerID)
        estimatedBytes += bytes
    }

    func noteUnloaded(providerID: String, bytes: UInt64) {
        loadedProviderIDs.remove(providerID)
        if estimatedBytes >= bytes {
            estimatedBytes -= bytes
        } else {
            estimatedBytes = 0
        }
    }

    func loadedProviders() -> Set<String> { loadedProviderIDs }

    func estimatedMemoryUse() -> UInt64 { estimatedBytes }
}

actor ForgeRuntimeManager {
    private var imageProviders: [String: any ForgeImageProvider] = [:]
    private var videoProviders: [String: any ForgeVideoProvider] = [:]
    private var audioProviders: [String: any ForgeAudioProvider] = [:]
    private var relipsyncProviders: [String: any ForgeRelipsyncProvider] = [:]
    private var planning: (any ForgePlanningBackend)?
    private var lastUsed: [String: Date] = [:]

    func register(image provider: any ForgeImageProvider) {
        imageProviders[provider.descriptor.id] = provider
    }

    func register(video provider: any ForgeVideoProvider) {
        videoProviders[provider.descriptor.id] = provider
    }

    func register(audio provider: any ForgeAudioProvider) {
        audioProviders[provider.descriptor.id] = provider
    }

    func register(relipsync provider: any ForgeRelipsyncProvider) {
        relipsyncProviders[provider.descriptor.id] = provider
    }

    func setPlanning(_ backend: (any ForgePlanningBackend)?) {
        planning = backend
    }

    func planningBackend() -> (any ForgePlanningBackend)? { planning }

    func imageProvider(id: String) -> (any ForgeImageProvider)? { imageProviders[id] }
    func videoProvider(id: String) -> (any ForgeVideoProvider)? { videoProviders[id] }
    func audioProvider(id: String) -> (any ForgeAudioProvider)? { audioProviders[id] }
    func relipsyncProvider(id: String) -> (any ForgeRelipsyncProvider)? { relipsyncProviders[id] }

    func availability(for descriptor: ForgeModelDescriptor) async -> ForgeProviderAvailability {
        if let image = imageProviders[descriptor.id] {
            return await image.availability()
        }
        if let video = videoProviders[descriptor.id] {
            return await video.availability()
        }
        if let audio = audioProviders[descriptor.id] {
            return await audio.availability()
        }
        if let relipsync = relipsyncProviders[descriptor.id] {
            return await relipsync.availability()
        }
        switch descriptor.runtimeKind {
        case .demo:
            return ForgeProviderAvailability(
                installed: ForgeRuntimeFlags.allowDemoProviders,
                runtimeSupported: ForgeRuntimeFlags.allowDemoProviders,
                hardwareCompatible: true,
                reason: nil
            )
        case .citadelMLXLLM:
            let repo = descriptor.huggingFaceRepoID ?? ""
            let installed = CoworkMLXHubCache.isRepoComplete(repo)
            return ForgeProviderAvailability(
                installed: installed,
                runtimeSupported: true,
                hardwareCompatible: true,
                reason: installed ? nil : L10n.forgeErrorModelNotInstalled(descriptor.displayName)
            )
        case .nativeMLXMedia, .nativeSwiftMLX, .managedExternalMLX:
            let installed = descriptor.isInstalledOnDisk
            let profile = ForgeHardwareProfile.current()
            let estimate = descriptor.variants.first?.estimate ?? ForgeModelResourceEstimate(unifiedMemoryBytes: 0, downloadBytes: 0, isEstimate: true)
            let apple = profile.isAppleSilicon
            let compat = profile.compatibility(for: estimate)
            #if CITADEL_MLX_NATIVE
            let supported = apple
            #else
            let supported = false
            #endif
            let warning = compat == .constrained
                ? L10n.forgeHeavyWorkloadWarning(descriptor.displayName, descriptor.variants.first?.resourceSummary ?? "")
                : nil
            return ForgeProviderAvailability(
                installed: installed,
                runtimeSupported: supported,
                hardwareCompatible: apple,
                reason: supported
                    ? (installed ? warning : L10n.forgeErrorModelNotInstalled(descriptor.displayName))
                    : L10n.forgeRuntimePendingAdapter
            )
        case .unavailable, .externalProcess:
            let installed = descriptor.huggingFaceRepoID.map { CoworkMLXHubCache.isRepoComplete($0) } ?? false
            return ForgeProviderAvailability(
                installed: installed,
                runtimeSupported: false,
                hardwareCompatible: true,
                reason: L10n.forgeRuntimePendingAdapter
            )
        }
    }

    func unloadIdle(olderThan interval: TimeInterval) async {
        let cutoff = Date().addingTimeInterval(-interval)
        for (id, date) in lastUsed {
            if date < cutoff {
                await imageProviders[id]?.unload()
                await videoProviders[id]?.unload()
                await audioProviders[id]?.unload()
                await relipsyncProviders[id]?.unload()
                lastUsed.removeValue(forKey: id)
            }
        }
    }

    func markUsed(providerID: String) {
        lastUsed[providerID] = Date()
    }

    func unloadAll() async {
        for provider in imageProviders.values { await provider.unload() }
        for provider in videoProviders.values { await provider.unload() }
        for provider in audioProviders.values { await provider.unload() }
        for provider in relipsyncProviders.values { await provider.unload() }
        lastUsed.removeAll()
    }
}

enum ForgeDiskPreflight {
    static func availableBytes(at url: URL) -> UInt64? {
        let values = try? url.resourceValues(forKeys: [.volumeAvailableCapacityForImportantUsageKey])
        if let capacity = values?.volumeAvailableCapacityForImportantUsage {
            return UInt64(capacity)
        }
        return nil
    }

    static func ensureSpace(required: UInt64, at url: URL) throws {
        guard let available = availableBytes(at: url) else { return }
        if available < required {
            throw ForgeError.insufficientDiskSpace(requiredBytes: required, availableBytes: available)
        }
    }
}
