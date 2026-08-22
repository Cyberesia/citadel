import Foundation
import Combine
import UniformTypeIdentifiers
import AppKit

struct ForgeGenerationDraft {
    var modality: ForgeModality = .image
    var prompt: String = ""
    var negativePrompt: String = ""
    var modelID: String?
    var seed: Int = Int.random(in: 1...99_999)
    var reuseSeed: Bool = false
    var parameters: [String: ForgeParameterValue] = [:]
    var referenceURLs: [URL] = []
    var enhancedPrompt: String?
    var showEnhanced: Bool = false
    var preset: ForgeResourcePreset = .balanced
}

struct ForgeInstallFailure: Identifiable, Equatable {
    let id = UUID()
    var modelName: String
    var repoID: String?
    var descriptorID: String?
    var message: String
    var asksForToken: Bool
}

@MainActor
final class ForgeState: ObservableObject {
    @Published var mode: ForgeShellMode = .studio
    @Published var projects: [ForgeProject] = []
    @Published var selectedProjectID: UUID?
    @Published var selectedAssetID: UUID?
    @Published var selectedShotID: UUID?
    @Published var selectedModelID: String?
    @Published var inspectorVisible: Bool = true
    @Published var draft = ForgeGenerationDraft()
    @Published var jobs: [ForgeJobRecord] = []
    @Published var alertMessage: String?
    @Published var memoryWarning: Bool = false
    @Published var showHelp: Bool = false
    @Published var helpTopicID: String?
    @Published var modelQuery: String = ""
    @Published var libraryQuery: String = ""
    @Published var libraryKind: ForgeAssetKind?
    @Published var isBusy: Bool = false
    @Published var lastError: String?
    @Published var hardware = ForgeHardwareProfile.current()
    @Published var workspace = ForgeWorkspace()
    @Published var diagnostics: [String: String] = [:]
    @Published var availability: [String: ForgeProviderAvailability] = [:]
    @Published var installFailure: ForgeInstallFailure?

    let store: ForgeProjectStore
    let workspaceStore: ForgeWorkspaceStore
    let jobsQueue: ForgeJobQueue
    let resources: ForgeResourceCoordinator
    let runtime: ForgeRuntimeManager
    let thumbnails = ForgeThumbnailService()
    let installer = ForgeModelInstallationManager()
    let loras = ForgeLoRAManager()

    private var didStart = false
    var persistTask: Task<Void, Never>?
    var jobRunner: Task<Void, Never>?
    var cancellables: [UUID: Task<Void, Never>] = [:]
    var libraryObservations = Set<AnyCancellable>()
    var pendingCompanionRepoID: String?
    var pendingCompanionExpectedBytes: Int64 = 0

    var registry: ForgeModelRegistry {
        ForgeModelRegistry(includeDemo: ForgeRuntimeFlags.allowDemoProviders)
    }

    var selectedProject: ForgeProject? {
        projects.first { $0.id == selectedProjectID }
    }

    var selectedAsset: ForgeAsset? {
        guard let id = selectedAssetID else { return nil }
        return selectedProject?.asset(id: id)
    }

    init(
        store: ForgeProjectStore = ForgeProjectStore(),
        workspaceStore: ForgeWorkspaceStore = ForgeWorkspaceStore(),
        jobsQueue: ForgeJobQueue = ForgeJobQueue(storeURL: ForgeStorage.jobsFile()),
        resources: ForgeResourceCoordinator = ForgeResourceCoordinator(),
        runtime: ForgeRuntimeManager = ForgeRuntimeManager()
    ) {
        self.store = store
        self.workspaceStore = workspaceStore
        self.jobsQueue = jobsQueue
        self.resources = resources
        self.runtime = runtime
    }

    func start() async {
        guard !didStart else {
            observeInstaller()
            await refreshAvailability()
            await refreshJobs()
            return
        }
        didStart = true
        observeInstaller()
        do {
            try ForgeStorage.ensureDirectory(ForgeStorage.rootDirectory())
            workspace = await workspaceStore.load()
            projects = try await store.loadAll()
            try await jobsQueue.restore()
            jobs = await jobsQueue.snapshot()
            await ForgeProviderFactory.bootstrap(runtime: runtime)
            if let preferred = workspace.preferredPlannerModelID {
                await runtime.setPlanning(ForgeCitadelLLMProvider(modelID: preferred))
            } else if let firstLLM = installedPlannerModelID() {
                await runtime.setPlanning(ForgeCitadelLLMProvider(modelID: firstLLM))
            }
            if selectedProjectID == nil {
                selectedProjectID = projects.first?.id
            }
            await refreshAvailability()
            refreshDiagnostics()
            if selectedProject == nil {
                createProject(name: L10n.forge, type: .freeform)
            }
            selectDefaultModel()
        } catch {
            lastError = error.localizedDescription
            ForgeLog.error(ForgeLog.forge, error.localizedDescription)
        }
    }

    func persistCurrentProject() {
        guard var project = selectedProject else { return }
        persistTask?.cancel()
        persistTask = Task { [store] in
            do {
                try await store.save(project)
            } catch {
                await MainActor.run { self.lastError = error.localizedDescription }
            }
        }
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            project.modifiedAt = Date()
            projects[index] = project
        }
    }

    func shutdown() async {
        persistCurrentProject()
        if let project = selectedProject {
            try? await store.save(project)
        }
        let snapshot = await jobsQueue.snapshot()
        for job in snapshot where !job.status.isTerminal {
            _ = try? await jobsQueue.transition(id: job.id, to: .interrupted)
        }
        await runtime.unloadAll()
        jobs = await jobsQueue.snapshot()
    }

    func createProject(name: String, type: ForgeProjectType) {
        var project = ForgeProject(name: name, projectType: type)
        project.auteur.targetDuration = ForgeRationalTime(seconds: type == .shortFilm ? 60 : 30)
        project.render.audioDisposition = type.defaultAudioDisposition
        projects.insert(project, at: 0)
        selectedProjectID = project.id
        Task {
            do {
                try await store.save(project)
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func renameProject(_ id: UUID, to name: String) {
        guard let index = projects.firstIndex(where: { $0.id == id }) else { return }
        projects[index].name = name
        persist(projects[index])
    }

    func duplicateProject(_ id: UUID) {
        guard let project = projects.first(where: { $0.id == id }) else { return }
        Task {
            do {
                let copy = try await store.duplicate(project, name: project.name + " copy")
                projects.insert(copy, at: 0)
                selectedProjectID = copy.id
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func deleteProject(_ id: UUID) {
        Task {
            do {
                try await store.delete(id: id)
                projects.removeAll { $0.id == id }
                if selectedProjectID == id {
                    selectedProjectID = projects.first?.id
                }
            } catch {
                lastError = error.localizedDescription
            }
        }
    }

    func persist(_ project: ForgeProject) {
        if let index = projects.firstIndex(where: { $0.id == project.id }) {
            projects[index] = project
        }
        Task {
            do { try await store.save(project) }
            catch { lastError = error.localizedDescription }
        }
    }

    func mutateProject(_ body: (inout ForgeProject) -> Void) {
        guard var project = selectedProject else { return }
        body(&project)
        persist(project)
    }

    func installedPlannerModelID() -> String? {
        let installed = CoworkMLXModelLibrary.shared.installedModels()
        if let preferred = workspace.preferredPlannerModelID,
           installed.contains(where: { $0.id == preferred }) {
            return preferred
        }
        let ram = hardware.physicalMemoryGigabytes
        return installed
            .filter { $0.minRAMGB <= ram }
            .sorted { $0.minRAMGB < $1.minRAMGB }
            .first?.id
            ?? installed.first?.id
    }

    func selectModel(_ descriptor: ForgeModelDescriptor) {
        draft.modelID = descriptor.id
        selectedModelID = descriptor.id
        if descriptor.modality == .voice || descriptor.modality == .soundEffect {
            draft.modality = .voice
        } else if descriptor.modality == .language || descriptor.modality == .understanding {
            // Planner models stay on the current Studio modality.
        } else {
            draft.modality = descriptor.modality
        }
        applyDefaultParameters()
    }

    func installationState(for descriptor: ForgeModelDescriptor) -> ForgeModelInstallationState {
        if let repo = descriptor.huggingFaceRepoID,
           CoworkMLXModelLibrary.shared.activeDownloadRepoID == repo {
            return .downloading
        }
        return availability[descriptor.id]?.installationState ?? .unavailable
    }

    func cancelInstall() {
        pendingCompanionRepoID = nil
        pendingCompanionExpectedBytes = 0
        installer.cancelLLM()
    }

    private func observeInstaller() {
        guard libraryObservations.isEmpty else { return }
        let library = CoworkMLXModelLibrary.shared
        library.$activeDownloadState
            .receive(on: RunLoop.main)
            .sink { [weak self] state in
                guard let self else { return }
                self.objectWillChange.send()
                if state == .idle {
                    self.startPendingCompanionInstallIfNeeded()
                    Task { await self.refreshAvailability() }
                }
            }
            .store(in: &libraryObservations)
        library.$downloadError
            .receive(on: RunLoop.main)
            .sink { [weak self] error in
                guard let self, let error, !error.isEmpty else { return }
                self.presentInstallFailure(error, repoID: library.lastFailedRepoID)
            }
            .store(in: &libraryObservations)
    }

    func presentInstallFailure(_ error: String, repoID: String?) {
        let descriptor = registry.descriptors.first { $0.huggingFaceRepoID == repoID }
        let modelName = repoID?.split(separator: "/").last.map(String.init)
            ?? descriptor?.displayName
            ?? L10n.huggingFace
        let auth = CoworkMLXDownloadUserFacing.isHuggingFaceAuthFailure(error)
            || error.contains("Review model license")
            || error.contains("Consulter la licence")
        let message: String
        if auth {
            message = L10n.huggingFaceAuthInstallHelp(modelName, hasToken: CoworkHuggingFaceTokenStore.hasToken)
        } else {
            message = L10n.forgeErrorDownloadFailed(error)
        }
        installFailure = ForgeInstallFailure(
            modelName: modelName,
            repoID: repoID ?? descriptor?.huggingFaceRepoID,
            descriptorID: descriptor?.id,
            message: message,
            asksForToken: auth
        )
    }

    func openFailedInstallLicense() {
        if let id = installFailure?.descriptorID, let descriptor = registry.descriptor(id: id) {
            ForgeModelInstallationManager.openLicense(descriptor.license)
            return
        }
        let repo = installFailure?.repoID ?? CoworkMLXModelLibrary.shared.lastFailedRepoID
        if let repo {
            ForgeModelInstallationManager.openHuggingFace(repoID: repo)
        }
    }

    func retryFailedInstall() {
        if let id = installFailure?.descriptorID, let descriptor = registry.descriptor(id: id) {
            installModel(descriptor)
            return
        }
        if let repo = installFailure?.repoID ?? CoworkMLXModelLibrary.shared.lastFailedRepoID {
            installFailure = nil
            installer.installLLM(repoID: repo)
        }
    }

    func saveHuggingFaceTokenAndRetry(_ raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            do {
                try CoworkHuggingFaceTokenStore.saveUserToken(trimmed)
            } catch {
                alertMessage = error.localizedDescription
                return
            }
        }
        retryFailedInstall()
    }

    func openHuggingFaceTokenSettings() {
        if let url = URL(string: L10n.huggingFaceTokenSettingsURL) {
            NSWorkspace.shared.open(url)
        }
    }

    func selectDefaultModel() {
        let models = visibleModels(for: draft.modality)
        if let current = draft.modelID, models.contains(where: { $0.id == current }) {
            selectedModelID = current
            return
        }
        if let ready = models.first(where: { availability[$0.id]?.installationState == .ready }) {
            draft.modelID = ready.id
            selectedModelID = ready.id
        } else {
            draft.modelID = models.first?.id
            selectedModelID = draft.modelID
        }
        applyDefaultParameters()
    }

    func visibleModels(for modality: ForgeModality) -> [ForgeModelDescriptor] {
        let mapped: ForgeModality = modality == .voice || modality == .soundEffect ? modality : modality
        return registry.descriptors.filter { descriptor in
            guard descriptor.isStudioGenerator else { return false }
            if mapped == .voice {
                return descriptor.modality == .voice || descriptor.modality == .soundEffect || descriptor.id == "forge.demo.audio"
            }
            return descriptor.modality == mapped || (mapped == .music && descriptor.id == "forge.demo.audio")
        }
    }

    func applyDefaultParameters() {
        guard let model = registry.descriptor(id: draft.modelID ?? "") else { return }
        var next: [String: ForgeParameterValue] = [:]
        for spec in model.parameters {
            if let value = spec.default {
                next[spec.id] = translated(value, preset: draft.preset, spec: spec)
            }
        }
        draft.parameters = next
    }

    func translated(_ value: ForgeParameterValue, preset: ForgeResourcePreset, spec: ForgeParameterSpec) -> ForgeParameterValue {
        guard spec.id == "steps" || spec.id == "duration" else { return value }
        switch (spec.id, value, preset) {
        case ("steps", .integer(let steps), .economy): return .integer(max(Int(spec.minimum ?? 1), steps / 2))
        case ("steps", .integer(let steps), .quality): return .integer(min(Int(spec.maximum ?? 50), steps + 8))
        case ("duration", .decimal(let seconds), .economy): return .decimal(max(spec.minimum ?? 1, seconds * 0.75))
        case ("duration", .decimal(let seconds), .quality): return .decimal(min(spec.maximum ?? 16, seconds * 1.25))
        default: return value
        }
    }

    func refreshAvailability() async {
        hardware = ForgeHardwareProfile.current()
        var map: [String: ForgeProviderAvailability] = [:]
        for descriptor in registry.descriptors {
            map[descriptor.id] = await runtime.availability(for: descriptor)
        }
        availability = map
        refreshDiagnostics()
    }

    func refreshDiagnostics() {
        Task {
            let loaded = await resources.loadedProviders()
            diagnostics = ForgeDiagnosticsSnapshot.capture(
                profile: hardware,
                jobs: jobs,
                loadedProviders: loaded,
                lastError: lastError
            )
        }
    }

    func refreshJobs() async {
        jobs = await jobsQueue.snapshot()
    }

    var selectedDescriptor: ForgeModelDescriptor? {
        registry.descriptor(id: draft.modelID ?? selectedModelID ?? "")
    }

    var activeGenerationJobs: [ForgeJobRecord] {
        jobs.filter { job in
            guard !job.status.isTerminal else { return false }
            switch job.kind {
            case .imageGeneration, .videoGeneration, .audioGeneration:
                return job.projectID == selectedProjectID || job.projectID == nil
            default:
                return false
            }
        }
    }

    var isGenerating: Bool { !activeGenerationJobs.isEmpty }

    func surfaceError(_ message: String) {
        lastError = message
        alertMessage = message
    }
}
