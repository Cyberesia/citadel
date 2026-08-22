import Foundation
import Combine

@MainActor
final class KeepOSState: ObservableObject {
    @Published private(set) var store: KeepOSStore?
    @Published var projects: [KeepOSProject] = []
    @Published var goals: [KeepOSGoal] = []
    @Published var tasks: [KeepOSTask] = []
    @Published var runs: [KeepOSRun] = []
    @Published var memories: [KeepOSMemory] = []
    @Published var artifacts: [KeepOSArtifact] = []
    @Published var attentionItems: [KeepOSAttentionItem] = []
    @Published var events: [KeepOSEvent] = []
    @Published var agentPerformance: [KeepOSAgentPerformanceRecord] = []
    @Published var workflows: [KeepOSWorkflow] = []
    @Published var workflowSteps: [UUID: [KeepOSWorkflowStep]] = [:]
    @Published var threads: [KeepOSThread] = []
    @Published var profiles: [KeepOSAgentProfile] = []
    @Published var ensembles: [KeepOSEnsemble] = []
    @Published var pipelines: [KeepOSPipelineRun] = []
    @Published var memoryQuery = ""
    @Published var selectedWorkflowID: UUID?
    @Published var selectedRunID: UUID?
    @Published var inspectingRunID: UUID?
    @Published var selectedProfileID: UUID?
    @Published var routingProfile: KeepOSRoutingProfile = .balanced
    @Published var pendingWorkflowReview: KeepOSWorkflowDefinition?
    @Published var doctorReport: KeepOSDoctorReport?
    @Published var selectedProjectID: UUID? {
        didSet { persistSelectedProject() }
    }
    @Published var selectedGoalID: UUID?
    @Published var showCommandBar = false
    @Published var presentCreateGoal = false
    @Published var presentCreateTask = false
    @Published var lastError: String?

    private static let selectedProjectKey = "citadel.keepos.selectedProjectID"
    private let planner = KeepOSPlanner()
    private let router = KeepOSRouter()
    private let modelRouter = KeepOSModelRouter()
    private let contextEngine = KeepOSContextEngine()
    private let verifier = KeepOSVerifier()
    private let policy = KeepOSPolicy()
    private let workflowEngine = KeepOSWorkflowEngine()
    private let gateEngine = KeepOSQualityGateEngine()
    private let contractCompiler = KeepOSContractCompiler()
    private let autonomousLoop = KeepOSAutonomousLoop()
    private let doctor = KeepOSDoctor()
    private let eventBus = KeepOSEventBus.shared
    private var cancellables = Set<AnyCancellable>()
    private var pendingEvents: [KeepOSEvent] = []
    private var eventFlushTask: Task<Void, Never>?
    private weak var cowork: CoworkState?
    private weak var appState: AppState?
    private var activeExecutionTaskID: UUID?
    private var awaitingRunCompletion = false
    private var sawExecutionActivity = false
    private var didResumePersistedRuns = false

    var selectedProject: KeepOSProject? {
        selectedProjectID.flatMap { id in projects.first { $0.id == id } }
    }

    var scopedGoals: [KeepOSGoal] {
        guard let pid = selectedProjectID else { return goals }
        return goals.filter { $0.projectID == pid }
    }

    var scopedTasks: [KeepOSTask] {
        guard let pid = selectedProjectID else { return tasks }
        return tasks.filter { $0.projectID == pid }
    }

    func projectName(for id: UUID?) -> String? {
        guard let id else { return nil }
        return projects.first { $0.id == id }?.name
    }

    init() {
        if let raw = UserDefaults.standard.string(forKey: Self.selectedProjectKey),
           let id = UUID(uuidString: raw) {
            selectedProjectID = id
        }
        openStore()
        eventBus.publisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] event in
                guard let self else { return }
                self.enqueueEvent(event)
            }
            .store(in: &cancellables)
    }

    private func enqueueEvent(_ event: KeepOSEvent) {
        pendingEvents.append(event)
        guard eventFlushTask == nil else { return }
        eventFlushTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 400_000_000)
            guard !Task.isCancelled else { return }
            eventFlushTask = nil
            flushPendingEvents()
        }
    }

    private func flushPendingEvents() {
        guard !pendingEvents.isEmpty else { return }
        let batch = pendingEvents
        pendingEvents.removeAll()
        for event in batch.reversed() {
            events.insert(event, at: 0)
        }
        if events.count > 300 {
            events.removeLast(events.count - 300)
        }
    }

    func bind(cowork: CoworkState, appState: AppState? = nil) {
        self.cowork = cowork
        self.appState = appState
        syncAttentionFromCowork()
        observeCowork()
        Task { await resumePersistedAutonomousRuns() }
    }

    // MARK: - Store

    private func openStore() {
        do {
            let store = try KeepOSStore()
            self.store = store
            eventBus.attach(store: store)
            reloadAll()
            eventBus.emit(category: .system, name: "keepos.started", detail: store.path)
        } catch {
            lastError = error.localizedDescription
        }
    }

    func reloadAll() {
        guard let store else { return }
        projects = store.allProjects()
        goals = store.allGoals()
        tasks = store.allTasks()
        runs = store.allRuns(limit: 100)
        memories = store.allMemories()
        artifacts = store.allArtifacts()
        attentionItems = store.unresolvedAttention()
        events = store.recentEvents(limit: 200)
        agentPerformance = store.allPerformance()
        workflows = store.allWorkflows()
        threads = store.allThreads()
        profiles = store.allProfiles()
        ensembles = store.allEnsembles()
        pipelines = store.allPipelines()
        var steps: [UUID: [KeepOSWorkflowStep]] = [:]
        for workflow in workflows {
            steps[workflow.id] = store.workflowSteps(workflowID: workflow.id)
        }
        workflowSteps = steps
        if let id = selectedProjectID, !projects.contains(where: { $0.id == id }) {
            selectedProjectID = nil
        }
    }

    private func persistSelectedProject() {
        if let id = selectedProjectID {
            UserDefaults.standard.set(id.uuidString, forKey: Self.selectedProjectKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.selectedProjectKey)
        }
    }

    // MARK: - Projects

    @discardableResult
    func createProject(
        name: String,
        objective: String = "",
        workspacePath: String? = nil
    ) throws -> KeepOSProject {
        guard let store else { throw KeepOSError.storeUnavailable }
        var project = KeepOSProject(name: name, objective: objective, workspacePath: workspacePath)
        try store.upsertProject(project)
        projects.insert(project, at: 0)
        selectedProjectID = project.id
        eventBus.emit(category: .project, name: "project.created", detail: name, projectID: project.id)
        return project
    }

    func updateProject(_ project: KeepOSProject) throws {
        guard let store else { throw KeepOSError.storeUnavailable }
        var updated = project
        updated.updatedAt = Date()
        try store.upsertProject(updated)
        if let idx = projects.firstIndex(where: { $0.id == updated.id }) {
            projects[idx] = updated
        }
    }

    func archiveProject(id: UUID) throws {
        guard var project = projects.first(where: { $0.id == id }) else { return }
        project.archived = true
        project.updatedAt = Date()
        try updateProject(project)
    }

    // MARK: - Goals

    @discardableResult
    func createGoal(
        objective: String,
        projectID: UUID? = nil,
        context: String = "",
        autonomy: KeepOSAutonomyLevel = .supervised,
        priority: KeepOSPriority = .normal,
        desiredOutputs: String = ""
    ) throws -> KeepOSGoal {
        guard let store else { throw KeepOSError.storeUnavailable }
        var goal = KeepOSGoal(
            projectID: projectID ?? selectedProjectID,
            objective: objective,
            context: context,
            desiredOutputs: desiredOutputs,
            priority: priority,
            autonomy: autonomy,
            status: .draft
        )
        try store.upsertGoal(goal)
        goals.insert(goal, at: 0)
        eventBus.emit(category: .goal, name: "goal.created", detail: objective, projectID: goal.projectID, goalID: goal.id)
        return goal
    }

    @discardableResult
    func createTask(
        title: String,
        projectID: UUID? = nil,
        goalID: UUID? = nil
    ) throws -> KeepOSTask {
        guard let store else { throw KeepOSError.storeUnavailable }
        var task = KeepOSTask(
            goalID: goalID ?? selectedGoalID,
            projectID: projectID ?? selectedProjectID,
            title: title.trimmingCharacters(in: .whitespacesAndNewlines),
            status: .ready
        )
        try store.upsertTask(task)
        tasks.append(task)
        eventBus.emit(
            category: .task,
            name: "task.created",
            detail: task.title,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id
        )
        return task
    }

    func planGoal(id: UUID) throws -> [KeepOSTask] {
        guard let store else { throw KeepOSError.storeUnavailable }
        guard var goal = goals.first(where: { $0.id == id }) ?? store.goal(id: id) else {
            throw KeepOSError.notFound("goal")
        }
        let project = goal.projectID.flatMap { store.project(id: $0) }
        let planned = planner.plan(for: goal, project: project)

        for task in planned {
            try store.upsertTask(task)
        }

        let previous = goal.status
        goal.status = .planning
        goal.updatedAt = Date()
        try store.upsertGoal(goal)
        if let idx = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[idx] = goal
        }
        eventBus.fromGoalTransition(goal, previous: previous)

        tasks.removeAll { $0.goalID == goal.id }
        tasks.append(contentsOf: planned)
        tasks.sort { $0.sortOrder < $1.sortOrder }
        return planned
    }

    func activateGoal(id: UUID) throws {
        guard let store else { throw KeepOSError.storeUnavailable }
        guard var goal = goals.first(where: { $0.id == id }) else { return }
        let previous = goal.status
        goal.status = .active
        goal.updatedAt = Date()
        try store.upsertGoal(goal)
        if let idx = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[idx] = goal
        }
        eventBus.fromGoalTransition(goal, previous: previous)

        let goalTasks = tasks.filter { $0.goalID == goal.id }
        for var task in goalTasks where task.status == .backlog && dependenciesMet(task, in: goalTasks) {
            task.status = .ready
            task.updatedAt = Date()
            try store.upsertTask(task)
            if let idx = tasks.firstIndex(where: { $0.id == task.id }) {
                tasks[idx] = task
            }
        }
    }

    // MARK: - Tasks

    func updateTask(_ task: KeepOSTask) throws {
        guard let store else { throw KeepOSError.storeUnavailable }
        var updated = task
        updated.updatedAt = Date()
        try store.upsertTask(updated)
        if let idx = tasks.firstIndex(where: { $0.id == updated.id }) {
            tasks[idx] = updated
        }
    }

    func moveTask(id: UUID, to status: KeepOSTaskStatus) throws {
        guard var task = tasks.first(where: { $0.id == id }) else { return }
        let previous = task.status
        task.status = status
        task.updatedAt = Date()
        if status == .running { task.startedAt = Date() }
        if status == .done { task.completedAt = Date() }
        try updateTask(task)
        eventBus.fromTaskTransition(task, previous: previous)
    }

    func routeTask(id: UUID) throws -> KeepOSRoutingDecision? {
        guard let task = tasks.first(where: { $0.id == id }) else { return nil }
        let project = task.projectID.flatMap { pid in projects.first(where: { $0.id == pid }) }
        let agents = cowork?.managedAgents ?? []
        guard let decision = router.route(
            task: task,
            project: project,
            availableAgents: agents,
            performance: agentPerformance
        ) else { return nil }

        var updated = task
        updated.recommendedAgentID = decision.agentID
        updated.assignedAgentID = decision.agentID
        updated.routingExplanation = decision.explanation
        try updateTask(updated)
        eventBus.fromRouting(updated, decision: decision)
        return decision
    }

    func executeTask(id: UUID) async throws {
        guard let store else { throw KeepOSError.storeUnavailable }
        guard let cowork else { throw KeepOSError.coworkUnavailable }
        guard var task = tasks.first(where: { $0.id == id }) else { throw KeepOSError.notFound("task") }

        if task.assignedAgentID == nil {
            _ = try routeTask(id: id)
            task = tasks.first(where: { $0.id == id }) ?? task
        }

        guard dependenciesMet(task, in: tasks.filter { $0.goalID == task.goalID }) else {
            throw KeepOSError.dependenciesNotMet
        }

        let project = task.projectID.flatMap { pid in projects.first { $0.id == pid } }
        let goal = task.goalID.flatMap { gid in goals.first { $0.id == gid } }
        let localAvailable = cowork.ollamaChatModels.contains {
            $0.supportsTools || CoworkModelToolSupport.heuristicForModelName($0.name)
        } || cowork.providers.contains { provider in
            let base = provider.baseURL.lowercased()
            return (base.contains("11434") || provider.platform.lowercased() == "ollama")
                && provider.models.contains { CoworkModelToolSupport.heuristicForModelName($0) }
        }
        let cloudAvailable = cowork.cloudProviders.contains {
            ($0.enabled ?? true) && !$0.models.isEmpty
        }
        let decision = policy.evaluate(
            task: task,
            project: project,
            autonomy: goal?.autonomy ?? .supervised,
            localAvailable: localAvailable,
            cloudAvailable: cloudAvailable,
            selectedIsCloud: cowork.isCloudModelSelection
        )
        if !decision.allowed {
            let attention = KeepOSAttentionItem(
                kind: .securityWarning,
                title: L10n.keepOSPolicyBlocked,
                detail: decision.reason,
                consequence: L10n.keepOSHighRiskConsequence,
                recommendedAction: L10n.keepOSReviewAndRespond,
                projectID: task.projectID,
                goalID: task.goalID,
                taskID: task.id
            )
            try store.upsertAttention(attention)
            attentionItems.insert(attention, at: 0)
            throw KeepOSError.policyBlocked(decision.reason)
        }

        let snapshot = policy.fortressSnapshot(
            protectionLabel: appState?.protectionStatusLabel ?? "",
            deniedCount: appState?.deniedCount ?? 0,
            netExtActive: appState?.netExtStatus == .active
        )

        let autonomous = task.executionMode == .autonomous || goal?.autonomy == .autonomous
        var run = KeepOSRun(
            taskID: task.id,
            goalID: task.goalID,
            projectID: task.projectID,
            agentID: task.assignedAgentID,
            status: autonomous ? .autonomous : .working,
            modelID: cowork.selectedModelID,
            fortressSnapshotJSON: snapshot,
            privacyRoute: decision.privacyRoute
        )
        if let prepared = try? KeepOSRunWorkspace.prepare(runID: run.id) {
            run.autonomous.workspacePath = prepared.path
        }
        run.autonomous.executionMode = autonomous ? .autonomous : task.executionMode
        run.autonomous.objective = task.title
        run.autonomous.completionContract = task.completionContract
        run.autonomous.qualityGates = contractCompiler.compile(task: task)
        run.autonomous.profileID = selectedProfileID
        run.autonomous.routingExplanation = task.routingExplanation ?? decision.reason
        if let usage = cowork.lastTokenUsage {
            run.autonomous.tokenUsage = KeepOSTokenUsage(
                inputTokens: usage.inputTokens,
                outputTokens: usage.outputTokens
            )
        }
        run.appendStep("routed", detail: task.routingExplanation ?? decision.reason)
        run.appendStep("policy", detail: decision.reason)
        if autonomous {
            run.appendStep("autonomous", detail: "Persistent execution until quality gates pass")
        }
        try store.upsertRun(run)
        runs.insert(run, at: 0)

        task.status = .running
        task.runID = run.id
        task.startedAt = Date()
        try updateTask(task)

        let prompt = taskExecutionPrompt(task)
        cowork.promptText = prompt
        cowork.pendingTaskRequiresTools = true
        if let workspace = project?.workspacePath, !workspace.isEmpty {
            cowork.workspacePath = workspace
        }

        await cowork.startCoreIfNeeded()
        await cowork.waitForBootstrapIfNeeded()
        await cowork.refreshManagedAgents()
        await cowork.enableDefaultToolsForTaskAndApply()

        eventBus.emit(
            category: .task,
            name: "task.execution.started",
            detail: task.title,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            runID: run.id,
            agentID: task.assignedAgentID
        )

        if decision.requiresSupervision, let attention = makeExecutionAttention(for: task, run: run) {
            try store.upsertAttention(attention)
            attentionItems.insert(attention, at: 0)
        }

        let stealUI = cowork.activeConversationID == nil
        if stealUI {
            await cowork.sendFromHome()
            if let conversationID = cowork.activeConversationID {
                try attachConversation(conversationID, to: task.id, runID: run.id)
            }
            await cowork.waitUntilTurnIdle()
            let text: String
            if let conversationID = cowork.activeConversationID {
                text = await cowork.fetchAssistantText(for: conversationID)
            } else {
                text = ""
            }
            try await finishExecution(
                taskID: task.id,
                output: text,
                failed: cowork.statusMessage != nil,
                summary: cowork.statusMessage,
                usage: cowork.lastTokenUsage
            )
        } else if let turn = await cowork.sendAutonomousInBackground(text: prompt, workspace: project?.workspacePath) {
            if !turn.conversationID.isEmpty {
                try attachConversation(turn.conversationID, to: task.id, runID: run.id)
            }
            try await finishExecution(
                taskID: task.id,
                output: turn.assistantText,
                failed: turn.failed,
                summary: turn.summary,
                usage: turn.usage
            )
        } else {
            try await finishExecution(taskID: task.id, output: "", failed: true, summary: cowork.statusMessage)
        }
    }

    func forkTask(id: UUID) throws -> KeepOSTask {
        guard let original = tasks.first(where: { $0.id == id }) else {
            throw KeepOSError.notFound("task")
        }
        var copy = original
        copy.id = UUID()
        copy.parentTaskID = original.id
        copy.status = .ready
        copy.conversationID = nil
        copy.runID = nil
        copy.startedAt = nil
        copy.completedAt = nil
        copy.createdAt = Date()
        copy.updatedAt = Date()
        copy.title = original.title
        try updateTask(copy)
        if !tasks.contains(where: { $0.id == copy.id }) {
            tasks.append(copy)
        }
        eventBus.emit(
            category: .task,
            name: "task.forked",
            detail: copy.title,
            projectID: copy.projectID,
            goalID: copy.goalID,
            taskID: copy.id
        )
        return copy
    }

    func replayRun(id: UUID) async {
        guard let run = runs.first(where: { $0.id == id }) ?? store?.run(id: id),
              let conversationID = run.conversationID,
              let cowork else { return }
        selectedRunID = id
        await cowork.openConversation(conversationID)
    }

    func runsForTask(_ taskID: UUID) -> [KeepOSRun] {
        let cached = runs.filter { $0.taskID == taskID }
        if cached.count >= 2 { return cached }
        return store?.runs(taskID: taskID) ?? cached
    }

    func completeTask(id: UUID, success: Bool) throws {
        guard let store else { throw KeepOSError.storeUnavailable }
        guard var task = tasks.first(where: { $0.id == id }) else { return }
        let previous = task.status
        task.status = success ? .done : .failed
        task.completedAt = Date()
        try updateTask(task)
        eventBus.fromTaskTransition(task, previous: previous)

        if let runID = task.runID, var run = runs.first(where: { $0.id == runID }) {
            run.status = success ? .completed : .failed
            run.endedAt = Date()
            try store.upsertRun(run)
            if let idx = runs.firstIndex(where: { $0.id == run.id }) {
                runs[idx] = run
            }
        }

        if let agentID = task.assignedAgentID {
            recordPerformance(agentID: agentID, success: success, task: task)
        }

        if success, let goalID = task.goalID {
            try maybeCompleteGoal(goalID: goalID)
            try extractMemoryFromCompletedTask(task)
        }
    }

    // MARK: - Attention

    func resolveAttention(id: UUID) throws {
        guard let store else { return }
        try store.resolveAttention(id: id)
        attentionItems.removeAll { $0.id == id }
    }

    func syncAttentionFromCowork() {
        guard let store, let cowork else { return }
        for confirmation in cowork.pendingConfirmations {
            let callID = confirmation.callID
            if attentionItems.contains(where: { $0.confirmationCallID == callID }) { continue }
            let item = KeepOSAttentionItem(
                kind: .approval,
                title: confirmation.title ?? L10n.keepOSApprovalRequired,
                detail: confirmation.description ?? "",
                consequence: L10n.keepOSApprovalConsequence,
                recommendedAction: L10n.keepOSReviewAndRespond,
                conversationID: confirmation.conversationID,
                confirmationCallID: callID
            )
            try? store.upsertAttention(item)
            attentionItems.insert(item, at: 0)
        }
    }

    // MARK: - Operations aggregates

    var openGoals: [KeepOSGoal] {
        goals.filter { $0.status != .completed && $0.status != .cancelled && $0.status != .failed }
    }

    var activeGoals: [KeepOSGoal] {
        goals.filter { $0.status == .active || $0.status == .planning || $0.status == .draft }
    }

    var runningTasks: [KeepOSTask] {
        tasks.filter { $0.status == .running }
    }

    var readyTasks: [KeepOSTask] {
        tasks.filter { $0.status == .ready }
    }

    var tasksCompletedToday: [KeepOSTask] {
        let start = Calendar.current.startOfDay(for: Date())
        return tasks.filter {
            $0.status == .done && ($0.completedAt ?? .distantPast) >= start
        }
    }

    var needsYouCount: Int {
        attentionItems.filter { !$0.resolved }.count
    }

    // MARK: - Private

    private func observeCowork() {
        guard let cowork else { return }
        cowork.$pendingConfirmations
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in self?.syncAttentionFromCowork() }
            .store(in: &cancellables)

        cowork.$isStreaming
            .combineLatest(cowork.$isSending)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] streaming, sending in
                self?.handleExecutionActivity(streaming: streaming, sending: sending)
            }
            .store(in: &cancellables)
    }

    private func handleExecutionActivity(streaming: Bool, sending: Bool) {
        guard awaitingRunCompletion else { return }
        if streaming || sending { sawExecutionActivity = true }
        guard sawExecutionActivity, !streaming, !sending else { return }
        Task { @MainActor in
            try? self.finishActiveExecution(failed: false, summary: nil)
        }
    }

    private func attachConversation(_ conversationID: String, to taskID: UUID, runID: UUID) throws {
        guard let store else { return }
        if var task = tasks.first(where: { $0.id == taskID }) {
            task.conversationID = conversationID
            try updateTask(task)
        }
        if let idx = runs.firstIndex(where: { $0.id == runID }) {
            runs[idx].conversationID = conversationID
            runs[idx].appendStep("conversation", detail: conversationID)
            try store.upsertRun(runs[idx])
        }
        attachThread(conversationID: conversationID, taskID: taskID)
    }

    private func attachThread(conversationID: String, taskID: UUID) {
        guard let store, let task = tasks.first(where: { $0.id == taskID }) else { return }
        if var existing = threads.first(where: { $0.goalID == task.goalID && task.goalID != nil }) {
            if !existing.conversationIDs.contains(conversationID) {
                existing.conversationIDs.append(conversationID)
                existing.updatedAt = Date()
                try? store.upsertThread(existing)
                if let idx = threads.firstIndex(where: { $0.id == existing.id }) {
                    threads[idx] = existing
                }
            }
            return
        }
        let thread = KeepOSThread(
            title: task.title,
            projectID: task.projectID,
            goalID: task.goalID,
            conversationIDs: [conversationID]
        )
        try? store.upsertThread(thread)
        threads.insert(thread, at: 0)
    }

    func finishActiveExecution(failed: Bool, summary: String?) throws {
        guard awaitingRunCompletion, let taskID = activeExecutionTaskID else { return }
        awaitingRunCompletion = false
        activeExecutionTaskID = nil
        sawExecutionActivity = false
        Task { @MainActor [weak self] in
            let text = self?.cowork?.messages
                .filter { !$0.isUser && !$0.isThinking && !$0.isToolMessage }
                .map(\.textBody)
                .joined(separator: "\n") ?? ""
            try? await self?.finishExecution(taskID: taskID, output: text, failed: failed, summary: summary)
        }
    }

    func finishExecution(
        taskID: UUID,
        output: String,
        failed: Bool,
        summary: String? = nil,
        usage: CoworkTokenUsage? = nil
    ) async throws {
        guard let store, var task = tasks.first(where: { $0.id == taskID }) else { return }
        if task.conversationID == nil, let conversationID = cowork?.activeConversationID {
            task.conversationID = conversationID
            try updateTask(task)
            attachThread(conversationID: conversationID, taskID: taskID)
        }
        var assistantText = output
        var hadError = failed

        if let runID = task.runID, var run = runs.first(where: { $0.id == runID }),
           run.autonomous.executionMode == .autonomous || !run.autonomous.qualityGates.isEmpty {
            while true {
                if let usage {
                    run.autonomous.tokenUsage.mergeReported(KeepOSTokenUsage(
                        inputTokens: usage.inputTokens,
                        outputTokens: usage.outputTokens
                    ))
                }
                KeepOSRunWorkspace.writeOutput(assistantText, runID: run.id)
                let artifacts = KeepOSRunWorkspace.listFiles(runID: run.id).map(\.path)
                let (next, decision) = autonomousLoop.decide(
                    run: run,
                    task: task,
                    output: assistantText,
                    hadError: hadError,
                    artifactPaths: artifacts
                )
                run = next
                run.summary = summary ?? run.summary
                KeepOSRunWorkspace.writeMetadata(run)
                try persistRun(run)

                switch decision {
                case .continueWith(let prompt):
                    eventBus.emit(
                        category: .verification,
                        name: "run.gate.failed",
                        detail: prompt,
                        taskID: task.id,
                        runID: run.id
                    )
                    guard let conversationID = run.conversationID, let cowork else { return }
                    let turn = await cowork.sendToConversation(conversationID, text: prompt)
                    assistantText = turn.assistantText
                    hadError = turn.failed
                    if let turnUsage = turn.usage {
                        run.autonomous.tokenUsage.mergeReported(KeepOSTokenUsage(
                            inputTokens: turnUsage.inputTokens,
                            outputTokens: turnUsage.outputTokens
                        ))
                    }
                case .needsUser(let reason):
                    task.status = .waiting
                    try updateTask(task)
                    let attention = KeepOSAttentionItem(
                        kind: .failedVerification,
                        title: L10n.keepOSNeedsYou,
                        detail: reason,
                        recommendedAction: L10n.keepOSReviewAndRespond,
                        projectID: task.projectID,
                        goalID: task.goalID,
                        taskID: task.id
                    )
                    try store.upsertAttention(attention)
                    attentionItems.insert(attention, at: 0)
                    return
                case .failed(let reason):
                    try completeTask(id: taskID, success: false)
                    eventBus.emit(category: .verification, name: "task.verified", detail: reason, taskID: task.id)
                    return
                case .complete(let completeSummary):
                    promoteRunArtifact(run: run, task: task, text: assistantText)
                    extractVerifiedRunMemory(task: task, text: assistantText)
                    task.status = .review
                    try updateTask(task)
                    eventBus.emit(category: .verification, name: "task.verified", detail: completeSummary, taskID: task.id)
                    return
                }
            }
        }

        let verification = verifier.verify(task: task, assistantText: assistantText, hadError: hadError)
        if let runID = task.runID, var run = runs.first(where: { $0.id == runID }) {
            run.appendStep("verified", detail: verification.summary)
            run.verificationStatus = verification.status
            run.summary = summary ?? verification.summary
            run.endedAt = Date()
            run.status = verification.status == .failed || hadError ? .failed : .completed
            try persistRun(run)
        }
        if verification.status == .failed || hadError {
            try completeTask(id: taskID, success: false)
        } else {
            task.status = .review
            try updateTask(task)
        }
        if let memory = contextEngine.extractFromAssistantReply(
            assistantText,
            task: task,
            conversationID: task.conversationID ?? cowork?.activeConversationID
        ) {
            try store.upsertMemory(memory)
            memories.insert(memory, at: 0)
            eventBus.emit(category: .memory, name: "memory.extracted", detail: memory.content, taskID: task.id)
        }
        eventBus.emit(
            category: .verification,
            name: "task.verified",
            detail: verification.summary,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id
        )
    }

    private func dependenciesMet(_ task: KeepOSTask, in scope: [KeepOSTask]) -> Bool {
        guard !task.dependencyIDs.isEmpty else { return true }
        let byID = Dictionary(uniqueKeysWithValues: scope.map { ($0.id, $0) })
        return task.dependencyIDs.allSatisfy { depID in
            byID[depID]?.status == .done
        }
    }

    private func taskExecutionPrompt(_ task: KeepOSTask) -> String {
        var parts: [String] = ["# Task: \(task.title)"]
        if !task.requirements.isEmpty { parts.append("\n## Requirements\n\(task.requirements)") }
        if !task.expectedOutput.isEmpty { parts.append("\n## Expected output\n\(task.expectedOutput)") }
        if let explanation = task.routingExplanation {
            parts.append("\n## Routing\n\(explanation)")
        }
        if !task.verificationMethod.isEmpty {
            parts.append("\n## Verification\n\(task.verificationMethod)")
        }
        let project = task.projectID.flatMap { pid in projects.first { $0.id == pid } }
        let recalled = contextEngine.relevantMemories(for: task, project: project, memories: memories)
        let block = contextEngine.promptBlock(memories: recalled)
        if !block.isEmpty { parts.append(block) }
        return parts.joined(separator: "\n")
    }

    private func makeExecutionAttention(for task: KeepOSTask, run: KeepOSRun) -> KeepOSAttentionItem? {
        guard task.riskLevel == .high || task.riskLevel == .critical else { return nil }
        return KeepOSAttentionItem(
            kind: .review,
            title: L10n.keepOSHighRiskTask(task.title),
            detail: task.routingExplanation ?? "",
            consequence: L10n.keepOSHighRiskConsequence,
            recommendedAction: L10n.keepOSMonitorExecution,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id
        )
    }

    private func recordPerformance(agentID: String, success: Bool, task: KeepOSTask) {
        guard let store else { return }
        let taskType = task.requiredCapabilities.map(\.rawValue).joined(separator: ",")
        var record = store.performance(for: agentID).first(where: { $0.taskType == taskType })
            ?? KeepOSAgentPerformanceRecord(agentID: agentID, taskType: taskType.isEmpty ? "general" : taskType)

        if success { record.successCount += 1 } else { record.failureCount += 1 }
        if let started = task.startedAt {
            record.totalDuration += Date().timeIntervalSince(started)
        }
        record.updatedAt = Date()
        try? store.upsertPerformance(record)
        if let idx = agentPerformance.firstIndex(where: { $0.agentID == agentID && $0.taskType == record.taskType }) {
            agentPerformance[idx] = record
        } else {
            agentPerformance.append(record)
        }
    }

    private func maybeCompleteGoal(goalID: UUID) throws {
        guard let store else { return }
        let goalTasks = tasks.filter { $0.goalID == goalID }
        guard !goalTasks.isEmpty, goalTasks.allSatisfy({ $0.status == .done || $0.status == .cancelled }) else { return }
        guard var goal = goals.first(where: { $0.id == goalID }) else { return }
        let previous = goal.status
        goal.status = .completed
        goal.completedAt = Date()
        goal.updatedAt = Date()
        try store.upsertGoal(goal)
        if let idx = goals.firstIndex(where: { $0.id == goal.id }) {
            goals[idx] = goal
        }
        eventBus.fromGoalTransition(goal, previous: previous)
        try extractMemoryFromCompletedGoal(goal)
    }

    private func extractMemoryFromCompletedTask(_ task: KeepOSTask) throws {
        guard let store else { return }
        guard !task.title.isEmpty else { return }
        let memory = KeepOSMemory(
            type: .task,
            tier: .episodic,
            content: "Completed task: \(task.title)",
            source: "task_completion",
            provenanceJSON: KeepOSJSON.encode(["taskID": task.id.uuidString]),
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            agentID: task.assignedAgentID
        )
        try store.upsertMemory(memory)
        memories.insert(memory, at: 0)
        eventBus.emit(category: .memory, name: "memory.extracted", detail: memory.content, taskID: task.id)
    }

    // MARK: - Memory

    var filteredMemories: [KeepOSMemory] {
        contextEngine.search(query: memoryQuery, memories: memories)
    }

    func pinMemory(id: UUID, pinned: Bool) throws {
        guard var memory = memories.first(where: { $0.id == id }) else { return }
        memory.pinned = pinned
        memory.updatedAt = Date()
        try store?.upsertMemory(memory)
        if let idx = memories.firstIndex(where: { $0.id == id }) {
            memories[idx] = memory
        }
    }

    func forgetMemory(id: UUID) throws {
        guard var memory = memories.first(where: { $0.id == id }) else { return }
        memory.forgotten = true
        memory.updatedAt = Date()
        try store?.upsertMemory(memory)
        memories.removeAll { $0.id == id }
    }

    // MARK: - Workflows

    @discardableResult
    func createWorkflowFromGoal(id: UUID) throws -> KeepOSWorkflow {
        guard let store else { throw KeepOSError.storeUnavailable }
        guard let goal = goals.first(where: { $0.id == id }) else { throw KeepOSError.notFound("goal") }
        let goalTasks = tasks.filter { $0.goalID == goal.id }.sorted { $0.sortOrder < $1.sortOrder }
        let (workflow, steps) = workflowEngine.makeWorkflow(from: goal, tasks: goalTasks)
        try store.upsertWorkflow(workflow)
        for step in steps { try store.upsertWorkflowStep(step) }
        workflows.insert(workflow, at: 0)
        workflowSteps[workflow.id] = steps
        selectedWorkflowID = workflow.id
        eventBus.emit(category: .workflow, name: "workflow.created", detail: workflow.name, goalID: goal.id)
        return workflow
    }

    func runWorkflow(id: UUID) throws {
        guard let workflow = workflows.first(where: { $0.id == id }) else { return }
        if let goalID = workflow.goalID {
            try activateGoal(id: goalID)
        }
        let steps = workflowEngine.syncSteps(workflowSteps[id] ?? [], tasks: tasks)
        workflowSteps[id] = steps
        if let store {
            for step in steps { try store.upsertWorkflowStep(step) }
        }
        eventBus.emit(category: .workflow, name: "workflow.started", detail: workflow.name, goalID: workflow.goalID)
    }

    func refreshWorkflowSteps(id: UUID) {
        let steps = workflowEngine.syncSteps(workflowSteps[id] ?? [], tasks: tasks)
        workflowSteps[id] = steps
    }

    @discardableResult
    func generateWorkflow(from prompt: String) throws -> KeepOSWorkflow {
        guard let store else { throw KeepOSError.storeUnavailable }
        let (workflow, steps, definition) = workflowEngine.generate(from: prompt, projectID: selectedProjectID)
        pendingWorkflowReview = definition
        try store.upsertWorkflow(workflow)
        for step in steps { try store.upsertWorkflowStep(step) }
        workflows.insert(workflow, at: 0)
        workflowSteps[workflow.id] = steps
        selectedWorkflowID = workflow.id
        eventBus.emit(category: .workflow, name: "workflow.generated", detail: workflow.name)
        return workflow
    }

    func applyWorkflowEdit(_ prompt: String) throws {
        guard let store, let id = selectedWorkflowID,
              var workflow = workflows.first(where: { $0.id == id }) else { return }
        let current = KeepOSJSON.decode(KeepOSWorkflowDefinition.self, from: workflow.definitionJSON)
            ?? workflowEngine.parse(workflow.sourcePrompt)
        let updated = workflowEngine.applyEdit(prompt, to: current)
        workflow.definitionJSON = KeepOSJSON.encode(updated)
        workflow.version += 1
        workflow.updatedAt = Date()
        workflow.sourcePrompt = prompt
        try store.upsertWorkflow(workflow)
        if let idx = workflows.firstIndex(where: { $0.id == id }) {
            workflows[idx] = workflow
        }
        pendingWorkflowReview = updated
        let steps = updated.steps.enumerated().map { index, title in
            KeepOSWorkflowStep(workflowID: id, title: title, sortOrder: index)
        }
        for step in steps { try store.upsertWorkflowStep(step) }
        workflowSteps[id] = steps
    }

    func exportSelectedWorkflow(yaml: Bool) -> String? {
        guard let id = selectedWorkflowID,
              let workflow = workflows.first(where: { $0.id == id }),
              let definition = KeepOSJSON.decode(KeepOSWorkflowDefinition.self, from: workflow.definitionJSON)
                ?? (workflow.sourcePrompt.isEmpty ? nil : workflowEngine.parse(workflow.sourcePrompt))
        else { return nil }
        return yaml ? workflowEngine.exportYAML(definition) : workflowEngine.exportJSON(definition)
    }

    // MARK: - Autonomous runs

    var activeAutonomousRuns: [KeepOSRun] {
        runs.filter { $0.status.isActive && ($0.autonomous.executionMode == .autonomous || $0.status == .autonomous || $0.status == .gateFailed || $0.status == .verifying) }
    }

    func isConversationDetached(_ conversationID: String) -> Bool {
        runs.contains { $0.conversationID == conversationID && $0.autonomous.detached && $0.status.isActive }
    }

    func persistRun(_ run: KeepOSRun) throws {
        guard let store else { return }
        try store.upsertRun(run)
        if let idx = runs.firstIndex(where: { $0.id == run.id }) {
            runs[idx] = run
        } else {
            runs.insert(run, at: 0)
        }
    }

    func detachRun(id: UUID) throws {
        guard var run = runs.first(where: { $0.id == id }) else { return }
        run.autonomous.detached = true
        run.autonomous.lastActivity = Date()
        run.appendStep("detached", detail: "UI detached — execution continues")
        try persistRun(run)
        if cowork?.activeConversationID == run.conversationID {
            cowork?.closeConversation()
        }
        eventBus.emit(category: .task, name: "run.detached", detail: run.autonomous.objective, runID: run.id)
    }

    func attachRun(id: UUID) async {
        guard var run = runs.first(where: { $0.id == id }) else { return }
        run.autonomous.detached = false
        run.autonomous.lastActivity = Date()
        run.appendStep("attached", detail: run.conversationID ?? "")
        try? persistRun(run)
        inspectingRunID = id
        selectedRunID = id
        if let conversationID = run.conversationID {
            await cowork?.openConversation(conversationID)
        }
        eventBus.emit(category: .task, name: "run.attached", detail: run.autonomous.objective, runID: run.id)
    }

    func pauseRun(id: UUID) throws {
        guard var run = runs.first(where: { $0.id == id }) else { return }
        run.autonomous.paused = true
        run.status = .paused
        run.appendStep("paused", detail: "")
        try persistRun(run)
        if activeExecutionTaskID == run.taskID {
            awaitingRunCompletion = false
        }
    }

    func resumeRun(id: UUID) async {
        guard var run = runs.first(where: { $0.id == id }), let taskID = run.taskID else { return }
        run.autonomous.paused = false
        run.status = .autonomous
        run.appendStep("resumed", detail: "")
        try? persistRun(run)
        if let conversationID = run.conversationID {
            let prompt = run.autonomous.failedGates.isEmpty
                ? "The session was interrupted. Continue the objective until the completion contract is satisfied.\n\nObjective:\n\(run.autonomous.objective)"
                : gateEngine.continuationPrompt(
                    objective: run.autonomous.objective,
                    gates: run.autonomous.qualityGates,
                    steer: run.autonomous.steerInstruction
                )
            if let turn = await cowork?.sendToConversation(conversationID, text: prompt) {
                try? await finishExecution(
                    taskID: taskID,
                    output: turn.assistantText,
                    failed: turn.failed,
                    summary: turn.summary,
                    usage: turn.usage
                )
            }
        }
    }

    func stopRun(id: UUID) throws {
        guard var run = runs.first(where: { $0.id == id }) else { return }
        run.status = .cancelled
        run.endedAt = Date()
        run.appendStep("stopped", detail: "")
        try persistRun(run)
        if let taskID = run.taskID {
            try completeTask(id: taskID, success: false)
        }
        if activeExecutionTaskID == run.taskID {
            awaitingRunCompletion = false
            activeExecutionTaskID = nil
        }
        if let conversationID = run.conversationID {
            Task { await cowork?.stopGeneration(in: conversationID) }
        } else {
            Task { await cowork?.stopGeneration() }
        }
    }

    func steerRun(id: UUID, instruction: String) throws {
        guard var run = runs.first(where: { $0.id == id }) else { return }
        run.autonomous.steerInstruction = instruction
        run.appendStep("steered", detail: instruction)
        try persistRun(run)
    }

    func leaveConversation() {
        guard let conversationID = cowork?.activeConversationID else {
            cowork?.closeConversation()
            return
        }
        if let run = runs.first(where: { $0.conversationID == conversationID && $0.status.isActive && $0.autonomous.executionMode == .autonomous }) {
            try? detachRun(id: run.id)
            return
        }
        cowork?.closeConversation()
    }

    func resumePersistedAutonomousRuns() async {
        guard !didResumePersistedRuns else { return }
        didResumePersistedRuns = true
        let recoverable = runs.filter {
            $0.autonomous.executionMode == .autonomous
                && $0.status.isActive
                && !$0.autonomous.paused
                && $0.status != .needsUser
        }
        for run in recoverable {
            var recovered = run
            recovered.appendStep("recovered", detail: "Resumed after launch")
            try? persistRun(recovered)
            guard let taskID = run.taskID else { continue }
            var output = run.autonomous.lastOutput
            if output.isEmpty, let conversationID = run.conversationID {
                output = await cowork?.fetchAssistantText(for: conversationID) ?? ""
            }
            try? await finishExecution(taskID: taskID, output: output, failed: false)
        }
    }

    var reportedUsageToday: KeepOSTokenUsage {
        let start = Calendar.current.startOfDay(for: Date())
        var total = KeepOSTokenUsage()
        for run in runs where run.startedAt >= start {
            total.mergeReported(run.autonomous.tokenUsage)
        }
        return total
    }

    func runDoctor() {
        let local = cowork?.ollamaChatModels.count ?? 0
        let cloud = cowork?.cloudProviders.filter { $0.enabled ?? true }.count ?? 0
        doctorReport = doctor.diagnose(
            coreRunning: cowork?.coreStatus == .running,
            localModels: local,
            cloudProviders: cloud,
            workspacePath: selectedProject?.workspacePath,
            mcpEnabled: cowork?.selectedEnabledMcpCount ?? 0
        )
    }

    func routeModel(for task: KeepOSTask) -> KeepOSModelRoute? {
        guard let cowork else { return nil }
        let project = task.projectID.flatMap { pid in projects.first { $0.id == pid } }
        let sensitive = (project?.policyNotes ?? "").lowercased().contains("local")
            || task.riskLevel == .high || task.riskLevel == .critical
        var candidates: [KeepOSModelCandidate] = []
        for model in cowork.ollamaChatModels {
            candidates.append(KeepOSModelCandidate(
                modelID: model.name,
                providerID: "ollama",
                title: model.name,
                isLocal: true,
                supportsTools: model.supportsTools || CoworkModelToolSupport.heuristicForModelName(model.name)
            ))
        }
        for provider in cowork.cloudProviders where provider.enabled ?? true {
            for model in provider.models {
                candidates.append(KeepOSModelCandidate(
                    modelID: model,
                    providerID: provider.id,
                    title: model,
                    isLocal: false,
                    supportsTools: true
                ))
            }
        }
        return modelRouter.route(
            task: task,
            project: project,
            profile: routingProfile,
            candidates: candidates,
            sensitive: sensitive
        )
    }

    @discardableResult
    func createProfile(agentID: String, name: String) throws -> KeepOSAgentProfile {
        guard let store else { throw KeepOSError.storeUnavailable }
        var profile = KeepOSAgentProfile(
            agentID: agentID,
            name: name,
            modelID: cowork?.selectedModelID,
            providerID: cowork?.selectedProviderID
        )
        try store.upsertProfile(profile)
        profiles.append(profile)
        selectedProfileID = profile.id
        return profile
    }

    func duplicateProfile(id: UUID) throws {
        guard let original = profiles.first(where: { $0.id == id }) else { return }
        var copy = original
        copy.id = UUID()
        copy.name = original.name + " copy"
        copy.createdAt = Date()
        copy.updatedAt = Date()
        try store?.upsertProfile(copy)
        profiles.append(copy)
    }

    func deleteProfile(id: UUID) throws {
        try store?.deleteProfile(id: id)
        profiles.removeAll { $0.id == id }
        if selectedProfileID == id { selectedProfileID = nil }
    }

    func selectProfile(_ profile: KeepOSAgentProfile) {
        selectedProfileID = profile.id
        if let model = profile.modelID {
            cowork?.selectedModelID = model
        }
        if let workspace = profile.workspacePath, !workspace.isEmpty {
            cowork?.workspacePath = workspace
        }
    }

    func createPipeline(verticalID: String, templateID: String, title: String) throws -> KeepOSPipelineRun {
        guard let store else { throw KeepOSError.storeUnavailable }
        let template = KeepOSVerticalRegistry.all
            .first { $0.id == verticalID }?
            .pipelines.first { $0.id == templateID }
        let stages = (template?.stages ?? []).map { KeepOSPipelineStage(id: $0.lowercased(), title: $0) }
        let pipeline = KeepOSPipelineRun(
            verticalID: verticalID,
            templateID: templateID,
            title: title,
            stages: stages
        )
        try store.upsertPipeline(pipeline)
        pipelines.insert(pipeline, at: 0)
        return pipeline
    }

    func updatePipeline(_ pipeline: KeepOSPipelineRun) throws {
        guard let store else { return }
        var updated = pipeline
        updated.updatedAt = Date()
        try store.upsertPipeline(updated)
        if let idx = pipelines.firstIndex(where: { $0.id == updated.id }) {
            pipelines[idx] = updated
        }
    }

    private func promoteRunArtifact(run: KeepOSRun, task: KeepOSTask, text: String) {
        guard let store, !text.isEmpty else { return }
        let artifact = KeepOSArtifact(
            type: .markdown,
            title: run.autonomous.objective.isEmpty ? task.title : run.autonomous.objective,
            path: KeepOSRunWorkspace.root(for: run.id).appendingPathComponent("output.md").path,
            content: String(text.prefix(8000)),
            creatorAgentID: run.agentID,
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            runID: run.id,
            verificationStatus: .passed
        )
        try? store.upsertArtifact(artifact)
        artifacts.insert(artifact, at: 0)
    }

    private func extractVerifiedRunMemory(task: KeepOSTask, text: String) {
        guard let store else { return }
        let snippet = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard snippet.count > 40 else { return }
        let memory = KeepOSMemory(
            type: .procedure,
            tier: .longTerm,
            content: String(snippet.prefix(400)),
            source: "verified_run",
            provenanceJSON: KeepOSJSON.encode(["taskID": task.id.uuidString]),
            projectID: task.projectID,
            goalID: task.goalID,
            taskID: task.id,
            agentID: task.assignedAgentID
        )
        try? store.upsertMemory(memory)
        memories.insert(memory, at: 0)
    }

    private func extractMemoryFromCompletedGoal(_ goal: KeepOSGoal) throws {
        guard let store else { return }
        let memory = KeepOSMemory(
            type: .insight,
            tier: .longTerm,
            content: "Goal completed: \(goal.objective)",
            source: "goal_completion",
            provenanceJSON: KeepOSJSON.encode(["goalID": goal.id.uuidString]),
            projectID: goal.projectID,
            goalID: goal.id
        )
        try store.upsertMemory(memory)
        memories.insert(memory, at: 0)
    }
}

enum KeepOSError: LocalizedError {
    case storeUnavailable
    case coworkUnavailable
    case notFound(String)
    case dependenciesNotMet
    case policyBlocked(String)

    var errorDescription: String? {
        switch self {
        case .storeUnavailable: return "KeepOS store unavailable"
        case .coworkUnavailable: return "Keep runtime unavailable"
        case .notFound(let what): return "\(what) not found"
        case .dependenciesNotMet: return "Task dependencies are not complete"
        case .policyBlocked(let reason): return reason
        }
    }
}
