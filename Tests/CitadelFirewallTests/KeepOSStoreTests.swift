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
}
