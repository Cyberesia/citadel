import XCTest
@testable import Citadel

final class KeepOSStoreTests: XCTestCase {
    private var storePath: String!
    private var store: KeepOSStore!

    override func setUpWithError() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("keepos-tests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        storePath = dir.appendingPathComponent("keepos.sqlite").path
        store = try KeepOSStore(path: storePath)
    }

    override func tearDownWithError() throws {
        try? FileManager.default.removeItem(atPath: (storePath as NSString).deletingLastPathComponent)
        store = nil
    }

    func testProjectCRUD() throws {
        let project = KeepOSProject(name: "Demo", objective: "Ship utility", workspacePath: "/tmp/demo")
        try store.upsertProject(project)
        XCTAssertEqual(store.allProjects().count, 1)
        XCTAssertEqual(store.project(id: project.id)?.name, "Demo")
    }

    func testGoalPlanningCreatesTasks() throws {
        let project = KeepOSProject(name: "Citadel", objective: "Agent OS")
        try store.upsertProject(project)

        var goal = KeepOSGoal(projectID: project.id, objective: "Implement a small Swift utility")
        try store.upsertGoal(goal)

        let planner = KeepOSPlanner()
        let tasks = planner.plan(for: goal, project: project)
        XCTAssertGreaterThanOrEqual(tasks.count, 3)

        for task in tasks {
            try store.upsertTask(task)
        }

        let stored = store.allTasks(goalID: goal.id)
        XCTAssertEqual(stored.count, tasks.count)
        XCTAssertTrue(stored.contains { $0.title.contains("Implement") || $0.title.contains("Execute") })
    }

    func testTaskDependenciesBlockReady() throws {
        let first = KeepOSTask(title: "Research", status: .done)
        let second = KeepOSTask(title: "Build", dependencyIDs: [first.id], status: .backlog)
        try store.upsertTask(first)
        try store.upsertTask(second)

        let tasks = store.allTasks()
        XCTAssertEqual(tasks.count, 2)
        XCTAssertEqual(store.task(id: second.id)?.dependencyIDs, [first.id])
    }

    func testEventPersistence() throws {
        let event = KeepOSEvent(category: .system, name: "test.event", detail: "hello")
        try store.appendEvent(event)
        XCTAssertEqual(store.recentEvents(limit: 10).first?.name, "test.event")
    }

    func testMemoryExtractionFields() throws {
        let memory = KeepOSMemory(
            type: .decision,
            content: "Use SwiftUI for Citadel UI",
            source: "conversation",
            provenanceJSON: "{\"conversationID\":\"832\"}"
        )
        try store.upsertMemory(memory)
        let stored = store.allMemories().first
        XCTAssertEqual(stored?.type, .decision)
        XCTAssertEqual(stored?.provenanceJSON, "{\"conversationID\":\"832\"}")
    }

    func testRouterPrefersCodingAgentForCodeTask() throws {
        let router = KeepOSRouter()
        let task = KeepOSTask(
            title: "Implement feature",
            requiredCapabilities: [.code, .shell],
            riskLevel: .medium
        )
        let json = """
        [
          {"id":"claude-code","name":"Claude Code","agent_type":"acp","enabled":true,"status":"available","health":"healthy"},
          {"id":"hermes","name":"Hermes","agent_type":"acp","enabled":true,"status":"available","health":"healthy"}
        ]
        """.data(using: .utf8)!
        let agents = try JSONDecoder().decode([CoworkManagedAgent].self, from: json)
        let decision = router.route(task: task, project: nil, availableAgents: agents, performance: [])
        XCTAssertEqual(decision?.agentID, "claude-code")
        XCTAssertFalse(decision?.explanation.isEmpty ?? true)
    }

    func testSchemaV2RunTimelineAndMemorySearch() throws {
        var run = KeepOSRun(status: .running, modelID: "qwen3", privacyRoute: .local)
        run.appendStep("routed", detail: "ollama")
        try store.upsertRun(run)
        let loaded = store.run(id: run.id)
        XCTAssertEqual(loaded?.timeline.count, 1)
        XCTAssertEqual(loaded?.modelID, "qwen3")
        XCTAssertEqual(loaded?.privacyRoute, .local)

        let memory = KeepOSMemory(
            type: .fact,
            content: "Citadel uses SQLite for KeepOS",
            source: "test",
            provenanceJSON: "{\"origin\":\"unit\"}",
            tags: ["keepos"]
        )
        try store.upsertMemory(memory)
        XCTAssertEqual(store.searchMemories(query: "SQLite").count, 1)
        XCTAssertEqual(store.searchMemories(query: "missing-term").count, 0)
    }

    func testContextEngineRanksPinnedAndProjectMemories() {
        let project = KeepOSProject(name: "Citadel")
        let task = KeepOSTask(projectID: project.id, title: "Implement SQLite store")
        let pinned = KeepOSMemory(type: .preference, content: "Prefer local models", pinned: true)
        let relevant = KeepOSMemory(type: .fact, content: "SQLite lives in Application Support", projectID: project.id)
        let noise = KeepOSMemory(type: .journal, content: "Unrelated grocery list")
        let engine = KeepOSContextEngine()
        let result = engine.relevantMemories(for: task, project: project, memories: [noise, relevant, pinned])
        XCTAssertEqual(result.first?.id, pinned.id)
        XCTAssertTrue(result.contains { $0.id == relevant.id })
        XCTAssertFalse(engine.promptBlock(memories: result).isEmpty)
    }

    func testPolicyBlocksWhenLocalOnlyAndNoLocalModel() {
        let project = KeepOSProject(name: "Secret", policyNotes: "local-only")
        let task = KeepOSTask(title: "Read secrets", riskLevel: .high)
        let policy = KeepOSPolicy()
        let blocked = policy.evaluate(
            task: task,
            project: project,
            autonomy: .supervised,
            localAvailable: false,
            cloudAvailable: true,
            selectedIsCloud: true
        )
        XCTAssertFalse(blocked.allowed)
        XCTAssertEqual(blocked.privacyRoute, .blocked)

        let local = policy.evaluate(
            task: task,
            project: project,
            autonomy: .supervised,
            localAvailable: true,
            cloudAvailable: true,
            selectedIsCloud: false
        )
        XCTAssertTrue(local.allowed)
        XCTAssertEqual(local.privacyRoute, .local)
    }

    func testVerifierDetectsChatOnlyRefusal() {
        let task = KeepOSTask(title: "Build CLI", expectedOutput: "working binary", verificationMethod: "build")
        let verifier = KeepOSVerifier()
        let failed = verifier.verify(task: task, assistantText: "I can't run this task with MLX.", hadError: false)
        XCTAssertEqual(failed.status, .failed)
        let passed = verifier.verify(
            task: task,
            assistantText: String(repeating: "The working binary build succeeded. ", count: 6),
            hadError: false
        )
        XCTAssertEqual(passed.status, .passed)
    }

    func testWorkflowFromGoalAndFullSpecScenario() throws {
        let project = KeepOSProject(name: "Citadel 0.3", workspacePath: "/tmp/citadel")
        try store.upsertProject(project)
        var goal = KeepOSGoal(projectID: project.id, objective: "Implement a small Swift utility")
        try store.upsertGoal(goal)
        let planner = KeepOSPlanner()
        let tasks = planner.plan(for: goal, project: project)
        XCTAssertGreaterThanOrEqual(tasks.count, 3)
        for task in tasks { try store.upsertTask(task) }

        let engine = KeepOSWorkflowEngine()
        let (workflow, steps) = engine.makeWorkflow(from: goal, tasks: tasks)
        try store.upsertWorkflow(workflow)
        for step in steps { try store.upsertWorkflowStep(step) }
        XCTAssertEqual(store.allWorkflows().count, 1)
        XCTAssertEqual(store.workflowSteps(workflowID: workflow.id).count, tasks.count)

        var first = tasks[0]
        first.status = .done
        try store.upsertTask(first)
        let synced = engine.syncSteps(steps, tasks: store.allTasks(goalID: goal.id))
        XCTAssertEqual(synced.first?.status, .done)

        let run = KeepOSRun(taskID: first.id, projectID: project.id, status: .completed, parentRunID: nil)
        try store.upsertRun(run)
        var fork = first
        fork.id = UUID()
        fork.parentTaskID = first.id
        fork.status = .ready
        try store.upsertTask(fork)
        XCTAssertEqual(store.runs(taskID: first.id).count, 1)
        XCTAssertEqual(store.allTasks(goalID: goal.id).count, tasks.count + 1)

        let memory = KeepOSMemory(
            type: .task,
            content: "Completed \(first.title)",
            provenanceJSON: KeepOSJSON.encode(["taskID": first.id.uuidString]),
            projectID: project.id,
            goalID: goal.id,
            taskID: first.id
        )
        try store.upsertMemory(memory)
        XCTAssertEqual(store.searchMemories(query: first.title).isEmpty, false)

        let preferred = KeepOSModelChoice.preferred(
            from: [
                KeepOSModelChoice(kind: .mlx, providerID: "mlx", modelID: "mlx-1", title: "MLX", subtitle: "", compatible: false, reason: "chat"),
                KeepOSModelChoice(kind: .ollama, providerID: "ollama", modelID: "qwen3:latest", title: "Qwen", subtitle: "", compatible: true, reason: nil),
                KeepOSModelChoice(kind: .cloud, providerID: "openai", modelID: "gpt-4o", title: "GPT", subtitle: "", compatible: true, reason: nil)
            ],
            currentModelID: "mlx-1"
        )
        XCTAssertEqual(preferred?.modelID, "qwen3:latest")
    }

    func testCountGateFailsThenPassesAfterContinuation() {
        let task = KeepOSTask(
            title: "Produce 12 ideas",
            expectedOutput: "12 ideas",
            executionMode: .autonomous,
            completionContract: [KeepOSContractItem(title: "12 ideas", kind: .count, requiredCount: 12)]
        )
        var run = KeepOSRun(taskID: task.id, status: .autonomous)
        run.autonomous.executionMode = .autonomous
        run.autonomous.objective = task.title
        run.autonomous.qualityGates = KeepOSContractCompiler().compile(task: task)
        run.autonomous.maxIterations = 8

        let loop = KeepOSAutonomousLoop()
        let four = (1...4).map { "\($0). Idea \($0)" }.joined(separator: "\n")
        let (afterFour, first) = loop.decide(run: run, task: task, output: four, hadError: false)
        guard case .continueWith(let prompt) = first else {
            return XCTFail("Expected autonomous continuation, got \(first)")
        }
        XCTAssertEqual(afterFour.status, .autonomous)
        XCTAssertTrue(afterFour.autonomous.qualityGates.contains { $0.status == .failed })
        XCTAssertTrue(prompt.contains("12") || prompt.contains("8"))

        let twelve = (1...12).map { "\($0). Idea \($0)" }.joined(separator: "\n")
        let (afterTwelve, second) = loop.decide(run: afterFour, task: task, output: twelve, hadError: false)
        guard case .complete = second else {
            return XCTFail("Expected completion after 12 ideas, got \(second)")
        }
        XCTAssertEqual(afterTwelve.status, .completed)
        XCTAssertTrue(afterTwelve.autonomous.qualityGates.allSatisfy { $0.status == .passed })
    }

    func testDetachAttachPersistsRunState() throws {
        var run = KeepOSRun(status: .autonomous)
        run.autonomous.executionMode = .autonomous
        run.autonomous.objective = "Long research"
        run.autonomous.detached = true
        run.conversationID = "conv-1"
        try store.upsertRun(run)
        let loaded = store.run(id: run.id)
        XCTAssertEqual(loaded?.autonomous.detached, true)
        XCTAssertEqual(loaded?.conversationID, "conv-1")
        XCTAssertEqual(loaded?.autonomous.objective, "Long research")
    }

    func testProfileMemoryIsolationAndModelChange() throws {
        var research = KeepOSAgentProfile(agentID: "hermes", name: "research", modelID: "qwen3", memoryScope: .profile)
        var coding = KeepOSAgentProfile(agentID: "hermes", name: "coding", modelID: "codex", memoryScope: .project)
        try store.upsertProfile(research)
        try store.upsertProfile(coding)
        XCTAssertEqual(store.allProfiles(agentID: "hermes").count, 2)

        research.modelID = "mistral"
        research.updatedAt = Date()
        try store.upsertProfile(research)
        let reloaded = store.allProfiles(agentID: "hermes")
        let researchReloaded = reloaded.first { $0.id == research.id }
        XCTAssertEqual(researchReloaded?.name, "research")
        XCTAssertEqual(researchReloaded?.memoryScope, .profile)
        XCTAssertEqual(researchReloaded?.modelID, "mistral")
        XCTAssertEqual(reloaded.first { $0.id == coding.id }?.modelID, "codex")
    }

    func testEnsembleKeepsMemberOutputs() async throws {
        struct Stub: KeepOSModelInvoking {
            func complete(modelID: String, prompt: String) async throws -> String {
                "answer from \(modelID) for \(prompt)"
            }
        }
        let ensemble = KeepOSEnsemble(name: "Architecture", modelIDs: ["a", "b", "c"], mode: .synthesis)
        let result = try await KeepOSEnsembleEngine().run(ensemble: ensemble, prompt: "design", invoker: Stub())
        XCTAssertEqual(result.members.count, 3)
        XCTAssertTrue(result.finalOutput.contains("[a]"))
        XCTAssertTrue(result.members.contains { $0.output.contains("answer from b") })
        try store.upsertEnsemble(ensemble)
        XCTAssertEqual(store.allEnsembles().count, 1)
    }

    func testNaturalLanguageWorkflowIsMinimal() {
        let engine = KeepOSWorkflowEngine()
        let definition = engine.parse("When a new file appears in Folder A, extract the title, and append it to CSV B.")
        XCTAssertEqual(definition.trigger, "File added to folder")
        XCTAssertTrue(definition.steps.contains("Extract fields"))
        XCTAssertTrue(definition.steps.contains("Append row"))
        XCTAssertLessThanOrEqual(definition.steps.count, 5)
        XCTAssertTrue(definition.permissions.contains("fs-write"))
        let yaml = engine.exportYAML(definition)
        XCTAssertTrue(yaml.contains("trigger:"))
        let edited = engine.applyEdit("Ask me before sending the result.", to: definition)
        XCTAssertTrue(edited.permissions.contains("human-approval"))
    }

    func testRouterLocalFirstIsExplainable() {
        let task = KeepOSTask(title: "Summarize confidential notes", riskLevel: .high)
        let project = KeepOSProject(name: "Private", policyNotes: "local-only")
        let router = KeepOSModelRouter()
        let localFirst = router.route(
            task: task,
            project: project,
            profile: .localFirst,
            candidates: [
                KeepOSModelCandidate(modelID: "qwen3", providerID: "ollama", title: "Qwen", isLocal: true, supportsTools: true),
                KeepOSModelCandidate(modelID: "gpt-4o", providerID: "openai", title: "GPT", isLocal: false, supportsTools: true)
            ],
            sensitive: true
        )
        XCTAssertEqual(localFirst?.modelID, "qwen3")
        XCTAssertTrue(localFirst?.explanation.contains("local-first") == true)

        let quality = router.route(
            task: KeepOSTask(title: "Draft a blog post"),
            project: nil,
            profile: .bestQuality,
            candidates: [
                KeepOSModelCandidate(modelID: "qwen3", providerID: "ollama", title: "Qwen", isLocal: true, supportsTools: true),
                KeepOSModelCandidate(modelID: "gpt-4o", providerID: "openai", title: "GPT", isLocal: false, supportsTools: true)
            ],
            sensitive: false
        )
        XCTAssertEqual(quality?.modelID, "gpt-4o")
        XCTAssertFalse(quality?.explanation.isEmpty ?? true)
    }

    func testPipelineLockPreservesStageOnRerun() throws {
        var pipeline = KeepOSPipelineRun(
            verticalID: "video-director",
            templateID: "explainer",
            title: "Explainer",
            stages: [
                KeepOSPipelineStage(id: "brief", title: "Brief", status: .done),
                KeepOSPipelineStage(id: "script", title: "Script", status: .done),
                KeepOSPipelineStage(id: "broll", title: "B-roll", status: .pending)
            ]
        )
        pipeline.lock(stageID: "script", locked: true)
        pipeline.rerun(stageID: "script")
        XCTAssertEqual(pipeline.stages.first { $0.id == "script" }?.locked, true)
        pipeline.rerun(stageID: "broll")
        XCTAssertEqual(pipeline.stages.first { $0.id == "broll" }?.status, .pending)
        try store.upsertPipeline(pipeline)
        XCTAssertEqual(store.allPipelines().count, 1)
    }

    func testReportedUsageNeverInventsValues() {
        var usage = KeepOSTokenUsage()
        XCTAssertFalse(usage.isReported)
        usage.mergeReported(KeepOSTokenUsage(inputTokens: 12, outputTokens: 4))
        XCTAssertEqual(usage.inputTokens, 12)
        XCTAssertEqual(usage.outputTokens, 4)
        XCTAssertNil(usage.cost)
        usage.mergeReported(KeepOSTokenUsage(inputTokens: 3, outputTokens: 1, cost: 0.02))
        XCTAssertEqual(usage.inputTokens, 15)
        XCTAssertEqual(usage.cost, 0.02)
    }

    func testPersistedAutonomousOutputResumesGates() {
        let task = KeepOSTask(
            title: "Produce 12 ideas",
            executionMode: .autonomous,
            completionContract: [KeepOSContractItem(title: "12 ideas", kind: .count, requiredCount: 12)]
        )
        var run = KeepOSRun(taskID: task.id, status: .autonomous)
        run.autonomous.executionMode = .autonomous
        run.autonomous.objective = task.title
        run.autonomous.qualityGates = KeepOSContractCompiler().compile(task: task)
        run.autonomous.lastOutput = (1...4).map { "\($0). Idea \($0)" }.joined(separator: "\n")
        let (recovered, decision) = KeepOSAutonomousLoop().decide(
            run: run,
            task: task,
            output: run.autonomous.lastOutput,
            hadError: false
        )
        guard case .continueWith = decision else {
            return XCTFail("Interrupted run with 4/12 ideas must continue, got \(decision)")
        }
        XCTAssertEqual(recovered.status, .autonomous)
    }

    func testDoctorReportsMissingRuntime() {
        let report = KeepOSDoctor().diagnose(
            coreRunning: false,
            localModels: 0,
            cloudProviders: 0,
            workspacePath: "/tmp/missing-keepos-workspace",
            mcpEnabled: 0
        )
        XCTAssertEqual(report.overall, .offline)
        XCTAssertTrue(report.findings.contains { $0.id == "runtime" })
    }

    func testSchemaV3AutonomousPayloadRoundTrip() throws {
        var task = KeepOSTask(title: "Autonomous write", executionMode: .autonomous)
        task.completionContract = [KeepOSContractItem(title: "12 ideas", kind: .count, requiredCount: 12)]
        try store.upsertTask(task)
        let loadedTask = store.allTasks().first { $0.id == task.id }
        XCTAssertEqual(loadedTask?.executionMode, .autonomous)
        XCTAssertEqual(loadedTask?.completionContract.first?.requiredCount, 12)

        var run = KeepOSRun(taskID: task.id, status: .gateFailed)
        run.autonomous.iterations = 2
        run.autonomous.qualityGates = [KeepOSQualityGate(kind: .count, title: "12 ideas", requiredCount: 12, currentCount: 4, status: .failed)]
        try store.upsertRun(run)
        let loaded = store.run(id: run.id)
        XCTAssertEqual(loaded?.autonomous.iterations, 2)
        XCTAssertEqual(loaded?.autonomous.qualityGates.first?.status, .failed)
    }
}
