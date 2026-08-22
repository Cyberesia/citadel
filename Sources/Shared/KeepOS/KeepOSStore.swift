import Foundation
import SQLite3

/// Local-first persistence for Citadel's Agent Operating Layer.
public final class KeepOSStore: @unchecked Sendable {
    private let database: SQLiteHandle

    public static var defaultPath: String {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("Citadel/KeepOS/keepos.sqlite").path
    }

    public var path: String { database.path }

    public init(path: String = KeepOSStore.defaultPath) throws {
        database = try SQLiteHandle(path: path)
        try migrate()
    }

    // MARK: - Schema

    private func migrate() throws {
        try database.exec(KeepOSStoreSchema.migrationsBootstrap)
        let applied = currentSchemaVersion()
        if applied < 1 {
            try database.exec(KeepOSStoreSchema.version1)
            try recordMigration(1)
        }
        if applied < 2 {
            try database.exec(KeepOSStoreSchema.version2)
            try recordMigration(2)
        }
        if applied < 3 {
            try database.exec(KeepOSStoreSchema.version3)
            try recordMigration(3)
        }
    }

    private func currentSchemaVersion() -> Int {
        database.sync {
            var statement: OpaquePointer?
            defer { if statement != nil { sqlite3_finalize(statement) } }
            guard sqlite3_prepare_v2(
                database.db,
                "SELECT COALESCE(MAX(version), 0) FROM keepos_schema_migrations;",
                -1, &statement, nil
            ) == SQLITE_OK else { return 0 }
            guard sqlite3_step(statement) == SQLITE_ROW else { return 0 }
            return Int(sqlite3_column_int(statement, 0))
        }
    }

    private func recordMigration(_ version: Int) throws {
        try database.run(
            "INSERT OR IGNORE INTO keepos_schema_migrations(version, applied_at) VALUES (?, ?);"
        ) { statement in
            sqlite3_bind_int(statement, 1, Int32(version))
            sqlite3_bind_double(statement, 2, Date().timeIntervalSince1970)
        }
    }

    // MARK: - Projects

    public func upsertProject(_ project: KeepOSProject) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_projects(
            id, name, objective, instructions, workspace_path,
            preferred_agent_ids, preferred_model_ids, allowed_tool_ids,
            budget_daily, budget_currency, policy_notes, tags,
            created_at, updated_at, archived
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, project.id.uuidString)
            bindText(s, 2, project.name)
            bindText(s, 3, project.objective)
            bindText(s, 4, project.instructions)
            bindText(s, 5, project.workspacePath)
            bindText(s, 6, KeepOSJSON.encode(project.preferredAgentIDs))
            bindText(s, 7, KeepOSJSON.encode(project.preferredModelIDs))
            bindText(s, 8, KeepOSJSON.encode(project.allowedToolIDs))
            if let budget = project.budgetDaily {
                sqlite3_bind_double(s, 9, budget)
            } else { sqlite3_bind_null(s, 9) }
            bindText(s, 10, project.budgetCurrency)
            bindText(s, 11, project.policyNotes)
            bindText(s, 12, KeepOSJSON.encode(project.tags))
            sqlite3_bind_double(s, 13, project.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 14, project.updatedAt.timeIntervalSince1970)
            sqlite3_bind_int(s, 15, project.archived ? 1 : 0)
        }
    }

    public func deleteProject(id: UUID) throws {
        try database.run("DELETE FROM keepos_projects WHERE id=?;") { s in
            bindText(s, 1, id.uuidString)
        }
    }

    public func allProjects(includeArchived: Bool = false) -> [KeepOSProject] {
        database.sync {
            let sql = includeArchived
                ? "SELECT * FROM keepos_projects ORDER BY updated_at DESC;"
                : "SELECT * FROM keepos_projects WHERE archived=0 ORDER BY updated_at DESC;"
            return queryProjects(sql: sql)
        }
    }

    public func project(id: UUID) -> KeepOSProject? {
        database.sync {
            queryProjects(sql: "SELECT * FROM keepos_projects WHERE id=? LIMIT 1;", bind: { s in
                self.bindText(s, 1, id.uuidString)
            }).first
        }
    }

    // MARK: - Goals

    public func upsertGoal(_ goal: KeepOSGoal) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_goals(
            id, project_id, objective, context, constraints, desired_outputs,
            deadline, priority, budget, budget_currency, preferred_agent_ids,
            autonomy, status, created_at, updated_at, completed_at
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, goal.id.uuidString)
            bindText(s, 2, goal.projectID?.uuidString)
            bindText(s, 3, goal.objective)
            bindText(s, 4, goal.context)
            bindText(s, 5, goal.constraints)
            bindText(s, 6, goal.desiredOutputs)
            bindOptionalDate(s, 7, goal.deadline)
            bindText(s, 8, goal.priority.rawValue)
            if let budget = goal.budget { sqlite3_bind_double(s, 9, budget) } else { sqlite3_bind_null(s, 9) }
            bindText(s, 10, goal.budgetCurrency)
            bindText(s, 11, KeepOSJSON.encode(goal.preferredAgentIDs))
            bindText(s, 12, goal.autonomy.rawValue)
            bindText(s, 13, goal.status.rawValue)
            sqlite3_bind_double(s, 14, goal.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 15, goal.updatedAt.timeIntervalSince1970)
            bindOptionalDate(s, 16, goal.completedAt)
        }
    }

    public func deleteGoal(id: UUID) throws {
        try database.run("DELETE FROM keepos_goals WHERE id=?;") { s in
            bindText(s, 1, id.uuidString)
        }
    }

    public func allGoals(status: KeepOSGoalStatus? = nil, projectID: UUID? = nil) -> [KeepOSGoal] {
        database.sync {
            var clauses: [String] = []
            if status != nil { clauses.append("status=?") }
            if projectID != nil { clauses.append("project_id=?") }
            let whereClause = clauses.isEmpty ? "" : "WHERE " + clauses.joined(separator: " AND ")
            let sql = "SELECT * FROM keepos_goals \(whereClause) ORDER BY updated_at DESC;"
            return queryGoals(sql: sql) { s in
                var index: Int32 = 1
                if let status {
                    self.bindText(s, index, status.rawValue)
                    index += 1
                }
                if let projectID {
                    self.bindText(s, index, projectID.uuidString)
                }
            }
        }
    }

    public func goal(id: UUID) -> KeepOSGoal? {
        database.sync {
            queryGoals(sql: "SELECT * FROM keepos_goals WHERE id=? LIMIT 1;") { s in
                self.bindText(s, 1, id.uuidString)
            }.first
        }
    }

    // MARK: - Tasks

    public func upsertTask(_ task: KeepOSTask) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_tasks(
            id, goal_id, project_id, parent_task_id, title, requirements, expected_output,
            dependency_ids, complexity, required_capabilities, recommended_agent_id,
            recommended_model_id, assigned_agent_id, routing_explanation, tool_requirements,
            risk_level, verification_method, status, priority, sort_order,
            conversation_id, run_id, created_at, updated_at, started_at, completed_at,
            execution_mode, completion_contract_json
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, task.id.uuidString)
            bindText(s, 2, task.goalID?.uuidString)
            bindText(s, 3, task.projectID?.uuidString)
            bindText(s, 4, task.parentTaskID?.uuidString)
            bindText(s, 5, task.title)
            bindText(s, 6, task.requirements)
            bindText(s, 7, task.expectedOutput)
            bindText(s, 8, KeepOSJSON.encode(task.dependencyIDs.map(\.uuidString)))
            sqlite3_bind_int(s, 9, Int32(task.complexity))
            bindText(s, 10, KeepOSJSON.encode(task.requiredCapabilities.map(\.rawValue)))
            bindText(s, 11, task.recommendedAgentID)
            bindText(s, 12, task.recommendedModelID)
            bindText(s, 13, task.assignedAgentID)
            bindText(s, 14, task.routingExplanation)
            bindText(s, 15, KeepOSJSON.encode(task.toolRequirements))
            bindText(s, 16, task.riskLevel.rawValue)
            bindText(s, 17, task.verificationMethod)
            bindText(s, 18, task.status.rawValue)
            bindText(s, 19, task.priority.rawValue)
            sqlite3_bind_int(s, 20, Int32(task.sortOrder))
            bindText(s, 21, task.conversationID)
            bindText(s, 22, task.runID?.uuidString)
            sqlite3_bind_double(s, 23, task.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 24, task.updatedAt.timeIntervalSince1970)
            bindOptionalDate(s, 25, task.startedAt)
            bindOptionalDate(s, 26, task.completedAt)
            bindText(s, 27, task.executionMode.rawValue)
            bindText(s, 28, KeepOSJSON.encode(task.completionContract))
        }
    }

    public func deleteTask(id: UUID) throws {
        try database.run("DELETE FROM keepos_tasks WHERE id=?;") { s in
            bindText(s, 1, id.uuidString)
        }
    }

    public func allTasks(
        status: KeepOSTaskStatus? = nil,
        goalID: UUID? = nil,
        projectID: UUID? = nil
    ) -> [KeepOSTask] {
        database.sync {
            var clauses: [String] = []
            if status != nil { clauses.append("status=?") }
            if goalID != nil { clauses.append("goal_id=?") }
            if projectID != nil { clauses.append("project_id=?") }
            let whereClause = clauses.isEmpty ? "" : "WHERE " + clauses.joined(separator: " AND ")
            let sql = "SELECT * FROM keepos_tasks \(whereClause) ORDER BY sort_order ASC, created_at ASC;"
            return queryTasks(sql: sql) { s in
                var index: Int32 = 1
                if let status {
                    self.bindText(s, index, status.rawValue)
                    index += 1
                }
                if let goalID {
                    self.bindText(s, index, goalID.uuidString)
                    index += 1
                }
                if let projectID {
                    self.bindText(s, index, projectID.uuidString)
                }
            }
        }
    }

    public func task(id: UUID) -> KeepOSTask? {
        database.sync {
            queryTasks(sql: "SELECT * FROM keepos_tasks WHERE id=? LIMIT 1;") { s in
                self.bindText(s, 1, id.uuidString)
            }.first
        }
    }

    // MARK: - Runs

    public func upsertRun(_ run: KeepOSRun) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_runs(
            id, task_id, goal_id, project_id, agent_id, conversation_id,
            status, started_at, ended_at, summary,
            model_id, verification_status, timeline_json, fortress_snapshot_json,
            privacy_route, parent_run_id, autonomous_json
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, run.id.uuidString)
            bindText(s, 2, run.taskID?.uuidString)
            bindText(s, 3, run.goalID?.uuidString)
            bindText(s, 4, run.projectID?.uuidString)
            bindText(s, 5, run.agentID)
            bindText(s, 6, run.conversationID)
            bindText(s, 7, run.status.rawValue)
            sqlite3_bind_double(s, 8, run.startedAt.timeIntervalSince1970)
            bindOptionalDate(s, 9, run.endedAt)
            bindText(s, 10, run.summary)
            bindText(s, 11, run.modelID)
            bindText(s, 12, run.verificationStatus.rawValue)
            bindText(s, 13, KeepOSJSON.encode(run.timeline))
            bindText(s, 14, run.fortressSnapshotJSON)
            bindText(s, 15, run.privacyRoute?.rawValue)
            bindText(s, 16, run.parentRunID?.uuidString)
            bindText(s, 17, KeepOSJSON.encode(run.autonomous))
        }
    }

    public func run(id: UUID) -> KeepOSRun? {
        database.sync {
            queryRuns(sql: "SELECT * FROM keepos_runs WHERE id=? LIMIT 1;") { s in
                self.bindText(s, 1, id.uuidString)
            }.first
        }
    }

    public func runs(taskID: UUID, limit: Int = 20) -> [KeepOSRun] {
        database.sync {
            queryRuns(sql: "SELECT * FROM keepos_runs WHERE task_id=? ORDER BY started_at DESC LIMIT ?;") { s in
                self.bindText(s, 1, taskID.uuidString)
                sqlite3_bind_int(s, 2, Int32(limit))
            }
        }
    }

    public func allRuns(limit: Int = 100) -> [KeepOSRun] {
        database.sync {
            queryRuns(sql: "SELECT * FROM keepos_runs ORDER BY started_at DESC LIMIT ?;") { s in
                sqlite3_bind_int(s, 1, Int32(limit))
            }
        }
    }

    public func activeRuns() -> [KeepOSRun] {
        database.sync {
            queryRuns(sql: """
            SELECT * FROM keepos_runs
            WHERE status IN (
                'pending','preparing','autonomous','working','running','waiting',
                'verifying','gateFailed','needsUser','paused','interrupted','recoverable'
            )
            ORDER BY started_at DESC;
            """)
        }
    }

    // MARK: - Memories

    public func upsertMemory(_ memory: KeepOSMemory) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_memories(
            id, type, tier, content, source, confidence, provenance_json,
            project_id, goal_id, task_id, agent_id, conversation_id, artifact_id,
            tags, valid_from, valid_until, superseded_by, forgotten, pinned,
            created_at, updated_at
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, memory.id.uuidString)
            bindText(s, 2, memory.type.rawValue)
            bindText(s, 3, memory.tier.rawValue)
            bindText(s, 4, memory.content)
            bindText(s, 5, memory.source)
            sqlite3_bind_double(s, 6, memory.confidence)
            bindText(s, 7, memory.provenanceJSON)
            bindText(s, 8, memory.projectID?.uuidString)
            bindText(s, 9, memory.goalID?.uuidString)
            bindText(s, 10, memory.taskID?.uuidString)
            bindText(s, 11, memory.agentID)
            bindText(s, 12, memory.conversationID)
            bindText(s, 13, memory.artifactID?.uuidString)
            bindText(s, 14, KeepOSJSON.encode(memory.tags))
            bindOptionalDate(s, 15, memory.validFrom)
            bindOptionalDate(s, 16, memory.validUntil)
            bindText(s, 17, memory.supersededBy?.uuidString)
            sqlite3_bind_int(s, 18, memory.forgotten ? 1 : 0)
            sqlite3_bind_int(s, 19, memory.pinned ? 1 : 0)
            sqlite3_bind_double(s, 20, memory.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 21, memory.updatedAt.timeIntervalSince1970)
        }
    }

    public func allMemories(projectID: UUID? = nil, includeForgotten: Bool = false) -> [KeepOSMemory] {
        database.sync {
            var clauses: [String] = []
            if !includeForgotten { clauses.append("forgotten=0") }
            if projectID != nil { clauses.append("project_id=?") }
            let whereClause = clauses.isEmpty ? "" : "WHERE " + clauses.joined(separator: " AND ")
            let sql = "SELECT * FROM keepos_memories \(whereClause) ORDER BY updated_at DESC;"
            return queryMemories(sql: sql) { s in
                if let projectID {
                    self.bindText(s, 1, projectID.uuidString)
                }
            }
        }
    }

    public func searchMemories(query: String, limit: Int = 40) -> [KeepOSMemory] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return Array(allMemories().prefix(limit)) }
        return database.sync {
            queryMemories(
                sql: """
                SELECT * FROM keepos_memories
                WHERE forgotten=0 AND (content LIKE ? OR tags LIKE ? OR provenance_json LIKE ?)
                ORDER BY pinned DESC, updated_at DESC
                LIMIT ?;
                """
            ) { s in
                let like = "%\(trimmed)%"
                self.bindText(s, 1, like)
                self.bindText(s, 2, like)
                self.bindText(s, 3, like)
                sqlite3_bind_int(s, 4, Int32(limit))
            }
        }
    }

    // MARK: - Artifacts

    public func upsertArtifact(_ artifact: KeepOSArtifact) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_artifacts(
            id, type, title, path, content, creator_agent_id,
            project_id, goal_id, task_id, run_id, version, parent_artifact_id,
            verification_status, created_at, updated_at
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, artifact.id.uuidString)
            bindText(s, 2, artifact.type.rawValue)
            bindText(s, 3, artifact.title)
            bindText(s, 4, artifact.path)
            bindText(s, 5, artifact.content)
            bindText(s, 6, artifact.creatorAgentID)
            bindText(s, 7, artifact.projectID?.uuidString)
            bindText(s, 8, artifact.goalID?.uuidString)
            bindText(s, 9, artifact.taskID?.uuidString)
            bindText(s, 10, artifact.runID?.uuidString)
            sqlite3_bind_int(s, 11, Int32(artifact.version))
            bindText(s, 12, artifact.parentArtifactID?.uuidString)
            bindText(s, 13, artifact.verificationStatus.rawValue)
            sqlite3_bind_double(s, 14, artifact.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 15, artifact.updatedAt.timeIntervalSince1970)
        }
    }

    public func allArtifacts(projectID: UUID? = nil, limit: Int = 200) -> [KeepOSArtifact] {
        database.sync {
            if let projectID {
                return queryArtifacts(
                    sql: "SELECT * FROM keepos_artifacts WHERE project_id=? ORDER BY updated_at DESC LIMIT ?;"
                ) { s in
                    self.bindText(s, 1, projectID.uuidString)
                    sqlite3_bind_int(s, 2, Int32(limit))
                }
            }
            return queryArtifacts(
                sql: "SELECT * FROM keepos_artifacts ORDER BY updated_at DESC LIMIT ?;"
            ) { s in
                sqlite3_bind_int(s, 1, Int32(limit))
            }
        }
    }

    // MARK: - Attention

    public func upsertAttention(_ item: KeepOSAttentionItem) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_attention(
            id, kind, title, detail, consequence, recommended_action,
            project_id, goal_id, task_id, conversation_id, confirmation_call_id,
            resolved, created_at, resolved_at
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, item.id.uuidString)
            bindText(s, 2, item.kind.rawValue)
            bindText(s, 3, item.title)
            bindText(s, 4, item.detail)
            bindText(s, 5, item.consequence)
            bindText(s, 6, item.recommendedAction)
            bindText(s, 7, item.projectID?.uuidString)
            bindText(s, 8, item.goalID?.uuidString)
            bindText(s, 9, item.taskID?.uuidString)
            bindText(s, 10, item.conversationID)
            bindText(s, 11, item.confirmationCallID)
            sqlite3_bind_int(s, 12, item.resolved ? 1 : 0)
            sqlite3_bind_double(s, 13, item.createdAt.timeIntervalSince1970)
            bindOptionalDate(s, 14, item.resolvedAt)
        }
    }

    public func unresolvedAttention() -> [KeepOSAttentionItem] {
        database.sync {
            queryAttention(sql: "SELECT * FROM keepos_attention WHERE resolved=0 ORDER BY created_at DESC;")
        }
    }

    public func resolveAttention(id: UUID) throws {
        try database.run("""
        UPDATE keepos_attention SET resolved=1, resolved_at=? WHERE id=?;
        """) { s in
            sqlite3_bind_double(s, 1, Date().timeIntervalSince1970)
            bindText(s, 2, id.uuidString)
        }
    }

    // MARK: - Events

    public func appendEvent(_ event: KeepOSEvent) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_events(
            id, category, name, detail, project_id, goal_id, task_id, run_id,
            agent_id, conversation_id, metadata_json, timestamp
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, event.id.uuidString)
            bindText(s, 2, event.category.rawValue)
            bindText(s, 3, event.name)
            bindText(s, 4, event.detail)
            bindText(s, 5, event.projectID?.uuidString)
            bindText(s, 6, event.goalID?.uuidString)
            bindText(s, 7, event.taskID?.uuidString)
            bindText(s, 8, event.runID?.uuidString)
            bindText(s, 9, event.agentID)
            bindText(s, 10, event.conversationID)
            bindText(s, 11, event.metadataJSON)
            sqlite3_bind_double(s, 12, event.timestamp.timeIntervalSince1970)
        }
    }

    public func recentEvents(limit: Int = 200, since: Date? = nil) -> [KeepOSEvent] {
        database.sync {
            if let since {
                return queryEvents(
                    sql: "SELECT * FROM keepos_events WHERE timestamp >= ? ORDER BY timestamp DESC LIMIT ?;"
                ) { s in
                    sqlite3_bind_double(s, 1, since.timeIntervalSince1970)
                    sqlite3_bind_int(s, 2, Int32(limit))
                }
            }
            return queryEvents(
                sql: "SELECT * FROM keepos_events ORDER BY timestamp DESC LIMIT ?;"
            ) { s in
                sqlite3_bind_int(s, 1, Int32(limit))
            }
        }
    }

    // MARK: - Agent Performance

    public func upsertPerformance(_ record: KeepOSAgentPerformanceRecord) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_agent_performance(
            agent_id, task_type, success_count, failure_count, total_retries,
            total_duration, verification_failures, total_cost, user_interventions, updated_at
        ) VALUES (?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, record.agentID)
            bindText(s, 2, record.taskType)
            sqlite3_bind_int(s, 3, Int32(record.successCount))
            sqlite3_bind_int(s, 4, Int32(record.failureCount))
            sqlite3_bind_int(s, 5, Int32(record.totalRetries))
            sqlite3_bind_double(s, 6, record.totalDuration)
            sqlite3_bind_int(s, 7, Int32(record.verificationFailures))
            sqlite3_bind_double(s, 8, record.totalCost)
            sqlite3_bind_int(s, 9, Int32(record.userInterventions))
            sqlite3_bind_double(s, 10, record.updatedAt.timeIntervalSince1970)
        }
    }

    public func performance(for agentID: String) -> [KeepOSAgentPerformanceRecord] {
        database.sync {
            queryPerformance(sql: "SELECT * FROM keepos_agent_performance WHERE agent_id=?;") { s in
                self.bindText(s, 1, agentID)
            }
        }
    }

    public func allPerformance() -> [KeepOSAgentPerformanceRecord] {
        database.sync {
            queryPerformance(sql: "SELECT * FROM keepos_agent_performance ORDER BY updated_at DESC;")
        }
    }

    // MARK: - Workflows

    public func upsertWorkflow(_ workflow: KeepOSWorkflow) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_workflows(
            id, name, project_id, goal_id, created_at, updated_at,
            definition_json, version, source_prompt
        )
        VALUES (?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, workflow.id.uuidString)
            bindText(s, 2, workflow.name)
            bindText(s, 3, workflow.projectID?.uuidString)
            bindText(s, 4, workflow.goalID?.uuidString)
            sqlite3_bind_double(s, 5, workflow.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 6, workflow.updatedAt.timeIntervalSince1970)
            bindText(s, 7, workflow.definitionJSON)
            sqlite3_bind_int(s, 8, Int32(workflow.version))
            bindText(s, 9, workflow.sourcePrompt)
        }
    }

    public func upsertWorkflowStep(_ step: KeepOSWorkflowStep) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_workflow_steps(id, workflow_id, task_id, title, sort_order, status)
        VALUES (?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, step.id.uuidString)
            bindText(s, 2, step.workflowID.uuidString)
            bindText(s, 3, step.taskID?.uuidString)
            bindText(s, 4, step.title)
            sqlite3_bind_int(s, 5, Int32(step.sortOrder))
            bindText(s, 6, step.status.rawValue)
        }
    }

    public func allWorkflows() -> [KeepOSWorkflow] {
        database.sync {
            queryWorkflows(sql: "SELECT * FROM keepos_workflows ORDER BY updated_at DESC;")
        }
    }

    public func workflowSteps(workflowID: UUID) -> [KeepOSWorkflowStep] {
        database.sync {
            queryWorkflowSteps(
                sql: "SELECT * FROM keepos_workflow_steps WHERE workflow_id=? ORDER BY sort_order ASC;"
            ) { s in
                self.bindText(s, 1, workflowID.uuidString)
            }
        }
    }

    // MARK: - Threads

    public func upsertThread(_ thread: KeepOSThread) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_threads(id, title, project_id, goal_id, conversation_ids, created_at, updated_at)
        VALUES (?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, thread.id.uuidString)
            bindText(s, 2, thread.title)
            bindText(s, 3, thread.projectID?.uuidString)
            bindText(s, 4, thread.goalID?.uuidString)
            bindText(s, 5, KeepOSJSON.encode(thread.conversationIDs))
            sqlite3_bind_double(s, 6, thread.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 7, thread.updatedAt.timeIntervalSince1970)
        }
    }

    public func allThreads() -> [KeepOSThread] {
        database.sync {
            queryThreads(sql: "SELECT * FROM keepos_threads ORDER BY updated_at DESC;")
        }
    }

    // MARK: - Profiles

    public func upsertProfile(_ profile: KeepOSAgentProfile) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_profiles(
            id, agent_id, name, model_id, provider_id, system_instructions,
            memory_scope, workspace_path, skill_ids, mcp_ids, fallback_model_id,
            created_at, updated_at
        ) VALUES (?,?,?,?,?,?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, profile.id.uuidString)
            bindText(s, 2, profile.agentID)
            bindText(s, 3, profile.name)
            bindText(s, 4, profile.modelID)
            bindText(s, 5, profile.providerID)
            bindText(s, 6, profile.systemInstructions)
            bindText(s, 7, profile.memoryScope.rawValue)
            bindText(s, 8, profile.workspacePath)
            bindText(s, 9, KeepOSJSON.encode(profile.skillIDs))
            bindText(s, 10, KeepOSJSON.encode(profile.mcpIDs))
            bindText(s, 11, profile.fallbackModelID)
            sqlite3_bind_double(s, 12, profile.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 13, profile.updatedAt.timeIntervalSince1970)
        }
    }

    public func deleteProfile(id: UUID) throws {
        try database.run("DELETE FROM keepos_profiles WHERE id=?;") { s in
            bindText(s, 1, id.uuidString)
        }
    }

    public func allProfiles(agentID: String? = nil) -> [KeepOSAgentProfile] {
        database.sync {
            if let agentID {
                return queryProfiles(sql: "SELECT * FROM keepos_profiles WHERE agent_id=? ORDER BY name ASC;") { s in
                    self.bindText(s, 1, agentID)
                }
            }
            return queryProfiles(sql: "SELECT * FROM keepos_profiles ORDER BY name ASC;")
        }
    }

    public func upsertEnsemble(_ ensemble: KeepOSEnsemble) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_ensembles(
            id, name, model_ids, judge_model_id, synthesis_model_id, mode, created_at, updated_at
        ) VALUES (?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, ensemble.id.uuidString)
            bindText(s, 2, ensemble.name)
            bindText(s, 3, KeepOSJSON.encode(ensemble.modelIDs))
            bindText(s, 4, ensemble.judgeModelID)
            bindText(s, 5, ensemble.synthesisModelID)
            bindText(s, 6, ensemble.mode.rawValue)
            sqlite3_bind_double(s, 7, ensemble.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 8, ensemble.updatedAt.timeIntervalSince1970)
        }
    }

    public func allEnsembles() -> [KeepOSEnsemble] {
        database.sync {
            queryEnsembles(sql: "SELECT * FROM keepos_ensembles ORDER BY updated_at DESC;")
        }
    }

    public func upsertPipeline(_ pipeline: KeepOSPipelineRun) throws {
        try database.run("""
        INSERT OR REPLACE INTO keepos_pipelines(
            id, vertical_id, template_id, title, stages_json, created_at, updated_at, run_id
        ) VALUES (?,?,?,?,?,?,?,?);
        """) { s in
            bindText(s, 1, pipeline.id.uuidString)
            bindText(s, 2, pipeline.verticalID)
            bindText(s, 3, pipeline.templateID)
            bindText(s, 4, pipeline.title)
            bindText(s, 5, KeepOSJSON.encode(pipeline.stages))
            sqlite3_bind_double(s, 6, pipeline.createdAt.timeIntervalSince1970)
            sqlite3_bind_double(s, 7, pipeline.updatedAt.timeIntervalSince1970)
            bindText(s, 8, pipeline.runID?.uuidString)
        }
    }

    public func allPipelines() -> [KeepOSPipelineRun] {
        database.sync {
            queryPipelines(sql: "SELECT * FROM keepos_pipelines ORDER BY updated_at DESC;")
        }
    }

    // MARK: - Query helpers

    private func queryProjects(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSProject] {
        var results: [KeepOSProject] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            let project = KeepOSProject(
                id: id,
                name: stringCol(statement, 1) ?? "",
                objective: stringCol(statement, 2) ?? "",
                instructions: stringCol(statement, 3) ?? "",
                workspacePath: stringCol(statement, 4),
                preferredAgentIDs: decodeStringArray(col(statement, 5)),
                preferredModelIDs: decodeStringArray(col(statement, 6)),
                allowedToolIDs: decodeStringArray(col(statement, 7)),
                budgetDaily: doubleCol(statement, 8),
                budgetCurrency: stringCol(statement, 9) ?? "CHF",
                policyNotes: stringCol(statement, 10) ?? "",
                tags: decodeStringArray(col(statement, 11)),
                createdAt: dateCol(statement, 12) ?? Date(),
                updatedAt: dateCol(statement, 13) ?? Date(),
                archived: intCol(statement, 14) == 1
            )
            results.append(project)
        }
        return results
    }

    private func queryGoals(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSGoal] {
        var results: [KeepOSGoal] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            let goal = KeepOSGoal(
                id: id,
                projectID: uuidCol(statement, 1),
                objective: stringCol(statement, 2) ?? "",
                context: stringCol(statement, 3) ?? "",
                constraints: stringCol(statement, 4) ?? "",
                desiredOutputs: stringCol(statement, 5) ?? "",
                deadline: dateCol(statement, 6),
                priority: KeepOSPriority(rawValue: stringCol(statement, 7) ?? "") ?? .normal,
                budget: doubleCol(statement, 8),
                budgetCurrency: stringCol(statement, 9) ?? "CHF",
                preferredAgentIDs: decodeStringArray(col(statement, 10)),
                autonomy: KeepOSAutonomyLevel(rawValue: stringCol(statement, 11) ?? "") ?? .supervised,
                status: KeepOSGoalStatus(rawValue: stringCol(statement, 12) ?? "") ?? .draft,
                createdAt: dateCol(statement, 13) ?? Date(),
                updatedAt: dateCol(statement, 14) ?? Date(),
                completedAt: dateCol(statement, 15)
            )
            results.append(goal)
        }
        return results
    }

    private func queryTasks(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSTask] {
        var results: [KeepOSTask] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            let cols = sqlite3_column_count(statement)
            let depStrings: [String] = decodeStringArray(col(statement, 7))
            let caps: [KeepOSAgentCapability] = decodeStringArray(col(statement, 9))
                .compactMap { KeepOSAgentCapability(rawValue: $0) }
            let task = KeepOSTask(
                id: id,
                goalID: uuidCol(statement, 1),
                projectID: uuidCol(statement, 2),
                parentTaskID: uuidCol(statement, 3),
                title: stringCol(statement, 4) ?? "",
                requirements: stringCol(statement, 5) ?? "",
                expectedOutput: stringCol(statement, 6) ?? "",
                dependencyIDs: depStrings.compactMap(UUID.init(uuidString:)),
                complexity: Int(sqlite3_column_int(statement, 8)),
                requiredCapabilities: caps,
                recommendedAgentID: stringCol(statement, 10),
                recommendedModelID: stringCol(statement, 11),
                assignedAgentID: stringCol(statement, 12),
                routingExplanation: stringCol(statement, 13),
                toolRequirements: decodeStringArray(col(statement, 14)),
                riskLevel: KeepOSRiskLevel(rawValue: stringCol(statement, 15) ?? "") ?? .low,
                verificationMethod: stringCol(statement, 16) ?? "",
                status: KeepOSTaskStatus(rawValue: stringCol(statement, 17) ?? "") ?? .backlog,
                priority: KeepOSPriority(rawValue: stringCol(statement, 18) ?? "") ?? .normal,
                sortOrder: Int(sqlite3_column_int(statement, 19)),
                conversationID: stringCol(statement, 20),
                runID: uuidCol(statement, 21),
                createdAt: dateCol(statement, 22) ?? Date(),
                updatedAt: dateCol(statement, 23) ?? Date(),
                startedAt: dateCol(statement, 24),
                completedAt: dateCol(statement, 25),
                executionMode: KeepOSExecutionMode(
                    rawValue: cols > 26 ? (stringCol(statement, 26) ?? "") : ""
                ) ?? .interactive,
                completionContract: KeepOSJSON.decode(
                    [KeepOSContractItem].self,
                    from: cols > 27 ? stringCol(statement, 27) : nil
                ) ?? []
            )
            results.append(task)
        }
        return results
    }

    private func queryRuns(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSRun] {
        var results: [KeepOSRun] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            let cols = sqlite3_column_count(statement)
            let timeline: [KeepOSRunStep] = KeepOSJSON.decode(
                [KeepOSRunStep].self,
                from: cols > 12 ? stringCol(statement, 12) : nil
            ) ?? []
            results.append(KeepOSRun(
                id: id,
                taskID: uuidCol(statement, 1),
                goalID: uuidCol(statement, 2),
                projectID: uuidCol(statement, 3),
                agentID: stringCol(statement, 4),
                conversationID: stringCol(statement, 5),
                status: KeepOSRunStatus(rawValue: stringCol(statement, 6) ?? "") ?? .pending,
                startedAt: dateCol(statement, 7) ?? Date(),
                endedAt: dateCol(statement, 8),
                summary: stringCol(statement, 9) ?? "",
                modelID: cols > 10 ? stringCol(statement, 10) : nil,
                verificationStatus: KeepOSVerificationStatus(
                    rawValue: cols > 11 ? (stringCol(statement, 11) ?? "") : ""
                ) ?? .pending,
                timeline: timeline,
                fortressSnapshotJSON: cols > 13 ? (stringCol(statement, 13) ?? "{}") : "{}",
                privacyRoute: cols > 14
                    ? KeepOSPrivacyRoute(rawValue: stringCol(statement, 14) ?? "")
                    : nil,
                parentRunID: cols > 15 ? uuidCol(statement, 15) : nil,
                autonomous: KeepOSJSON.decode(
                    KeepOSAutonomousPayload.self,
                    from: cols > 16 ? stringCol(statement, 16) : nil
                ) ?? KeepOSAutonomousPayload()
            ))
        }
        return results
    }

    private func queryMemories(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSMemory] {
        var results: [KeepOSMemory] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSMemory(
                id: id,
                type: KeepOSMemoryType(rawValue: stringCol(statement, 1) ?? "") ?? .fact,
                tier: KeepOSMemoryTier(rawValue: stringCol(statement, 2) ?? "") ?? .longTerm,
                content: stringCol(statement, 3) ?? "",
                source: stringCol(statement, 4) ?? "",
                confidence: sqlite3_column_double(statement, 5),
                provenanceJSON: stringCol(statement, 6) ?? "{}",
                projectID: uuidCol(statement, 7),
                goalID: uuidCol(statement, 8),
                taskID: uuidCol(statement, 9),
                agentID: stringCol(statement, 10),
                conversationID: stringCol(statement, 11),
                artifactID: uuidCol(statement, 12),
                tags: decodeStringArray(col(statement, 13)),
                validFrom: dateCol(statement, 14),
                validUntil: dateCol(statement, 15),
                supersededBy: uuidCol(statement, 16),
                forgotten: intCol(statement, 17) == 1,
                pinned: intCol(statement, 18) == 1,
                createdAt: dateCol(statement, 19) ?? Date(),
                updatedAt: dateCol(statement, 20) ?? Date()
            ))
        }
        return results
    }

    private func queryArtifacts(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSArtifact] {
        var results: [KeepOSArtifact] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSArtifact(
                id: id,
                type: KeepOSArtifactType(rawValue: stringCol(statement, 1) ?? "") ?? .other,
                title: stringCol(statement, 2) ?? "",
                path: stringCol(statement, 3),
                content: stringCol(statement, 4),
                creatorAgentID: stringCol(statement, 5),
                projectID: uuidCol(statement, 6),
                goalID: uuidCol(statement, 7),
                taskID: uuidCol(statement, 8),
                runID: uuidCol(statement, 9),
                version: Int(sqlite3_column_int(statement, 10)),
                parentArtifactID: uuidCol(statement, 11),
                verificationStatus: KeepOSVerificationStatus(rawValue: stringCol(statement, 12) ?? "") ?? .pending,
                createdAt: dateCol(statement, 13) ?? Date(),
                updatedAt: dateCol(statement, 14) ?? Date()
            ))
        }
        return results
    }

    private func queryAttention(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSAttentionItem] {
        var results: [KeepOSAttentionItem] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSAttentionItem(
                id: id,
                kind: KeepOSAttentionKind(rawValue: stringCol(statement, 1) ?? "") ?? .approval,
                title: stringCol(statement, 2) ?? "",
                detail: stringCol(statement, 3) ?? "",
                consequence: stringCol(statement, 4) ?? "",
                recommendedAction: stringCol(statement, 5) ?? "",
                projectID: uuidCol(statement, 6),
                goalID: uuidCol(statement, 7),
                taskID: uuidCol(statement, 8),
                conversationID: stringCol(statement, 9),
                confirmationCallID: stringCol(statement, 10),
                resolved: intCol(statement, 11) == 1,
                createdAt: dateCol(statement, 12) ?? Date(),
                resolvedAt: dateCol(statement, 13)
            ))
        }
        return results
    }

    private func queryEvents(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSEvent] {
        var results: [KeepOSEvent] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSEvent(
                id: id,
                category: KeepOSEventCategory(rawValue: stringCol(statement, 1) ?? "") ?? .system,
                name: stringCol(statement, 2) ?? "",
                detail: stringCol(statement, 3) ?? "",
                projectID: uuidCol(statement, 4),
                goalID: uuidCol(statement, 5),
                taskID: uuidCol(statement, 6),
                runID: uuidCol(statement, 7),
                agentID: stringCol(statement, 8),
                conversationID: stringCol(statement, 9),
                metadataJSON: stringCol(statement, 10) ?? "{}",
                timestamp: dateCol(statement, 11) ?? Date()
            ))
        }
        return results
    }

    private func queryPerformance(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSAgentPerformanceRecord] {
        var results: [KeepOSAgentPerformanceRecord] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            results.append(KeepOSAgentPerformanceRecord(
                agentID: stringCol(statement, 0) ?? "",
                taskType: stringCol(statement, 1) ?? "general",
                successCount: Int(sqlite3_column_int(statement, 2)),
                failureCount: Int(sqlite3_column_int(statement, 3)),
                totalRetries: Int(sqlite3_column_int(statement, 4)),
                totalDuration: sqlite3_column_double(statement, 5),
                verificationFailures: Int(sqlite3_column_int(statement, 6)),
                totalCost: sqlite3_column_double(statement, 7),
                userInterventions: Int(sqlite3_column_int(statement, 8)),
                updatedAt: dateCol(statement, 9) ?? Date()
            ))
        }
        return results
    }

    private func queryWorkflows(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSWorkflow] {
        var results: [KeepOSWorkflow] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            let cols = sqlite3_column_count(statement)
            results.append(KeepOSWorkflow(
                id: id,
                name: stringCol(statement, 1) ?? "",
                projectID: uuidCol(statement, 2),
                goalID: uuidCol(statement, 3),
                createdAt: dateCol(statement, 4) ?? Date(),
                updatedAt: dateCol(statement, 5) ?? Date(),
                definitionJSON: cols > 6 ? (stringCol(statement, 6) ?? "{}") : "{}",
                version: cols > 7 ? Int(sqlite3_column_int(statement, 7)) : 1,
                sourcePrompt: cols > 8 ? (stringCol(statement, 8) ?? "") : ""
            ))
        }
        return results
    }

    private func queryWorkflowSteps(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSWorkflowStep] {
        var results: [KeepOSWorkflowStep] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0), let workflowID = uuidCol(statement, 1) else { continue }
            results.append(KeepOSWorkflowStep(
                id: id,
                workflowID: workflowID,
                taskID: uuidCol(statement, 2),
                title: stringCol(statement, 3) ?? "",
                sortOrder: Int(sqlite3_column_int(statement, 4)),
                status: KeepOSTaskStatus(rawValue: stringCol(statement, 5) ?? "") ?? .backlog
            ))
        }
        return results
    }

    private func queryThreads(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSThread] {
        var results: [KeepOSThread] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSThread(
                id: id,
                title: stringCol(statement, 1) ?? "",
                projectID: uuidCol(statement, 2),
                goalID: uuidCol(statement, 3),
                conversationIDs: decodeStringArray(col(statement, 4)),
                createdAt: dateCol(statement, 5) ?? Date(),
                updatedAt: dateCol(statement, 6) ?? Date()
            ))
        }
        return results
    }

    // MARK: - Column helpers

    private func bindText(_ s: OpaquePointer?, _ index: Int32, _ value: String?) {
        SQLiteHandle.bindText(s, index: index, value: value)
    }

    private func bindOptionalDate(_ s: OpaquePointer?, _ index: Int32, _ date: Date?) {
        if let date {
            sqlite3_bind_double(s, index, date.timeIntervalSince1970)
        } else {
            sqlite3_bind_null(s, index)
        }
    }

    private func col(_ s: OpaquePointer?, _ index: Int32) -> String? {
        guard let c = sqlite3_column_text(s, index) else { return nil }
        return String(cString: c)
    }

    private func stringCol(_ s: OpaquePointer?, _ index: Int32) -> String? {
        guard sqlite3_column_type(s, index) != SQLITE_NULL else { return nil }
        return col(s, index)
    }

    private func uuidCol(_ s: OpaquePointer?, _ index: Int32) -> UUID? {
        guard let s = stringCol(s, index) else { return nil }
        return UUID(uuidString: s)
    }

    private func dateCol(_ s: OpaquePointer?, _ index: Int32) -> Date? {
        guard sqlite3_column_type(s, index) != SQLITE_NULL else { return nil }
        return Date(timeIntervalSince1970: sqlite3_column_double(s, index))
    }

    private func doubleCol(_ s: OpaquePointer?, _ index: Int32) -> Double? {
        guard sqlite3_column_type(s, index) != SQLITE_NULL else { return nil }
        return sqlite3_column_double(s, index)
    }

    private func intCol(_ s: OpaquePointer?, _ index: Int32) -> Int {
        Int(sqlite3_column_int(s, index))
    }

    private func decodeStringArray(_ json: String?) -> [String] {
        KeepOSJSON.decode([String].self, from: json) ?? []
    }

    private func queryProfiles(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSAgentProfile] {
        var results: [KeepOSAgentProfile] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSAgentProfile(
                id: id,
                agentID: stringCol(statement, 1) ?? "",
                name: stringCol(statement, 2) ?? "",
                modelID: stringCol(statement, 3),
                providerID: stringCol(statement, 4),
                systemInstructions: stringCol(statement, 5) ?? "",
                memoryScope: KeepOSMemoryScope(rawValue: stringCol(statement, 6) ?? "") ?? .profile,
                workspacePath: stringCol(statement, 7),
                skillIDs: decodeStringArray(col(statement, 8)),
                mcpIDs: decodeStringArray(col(statement, 9)),
                fallbackModelID: stringCol(statement, 10),
                createdAt: dateCol(statement, 11) ?? Date(),
                updatedAt: dateCol(statement, 12) ?? Date()
            ))
        }
        return results
    }

    private func queryEnsembles(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSEnsemble] {
        var results: [KeepOSEnsemble] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSEnsemble(
                id: id,
                name: stringCol(statement, 1) ?? "",
                modelIDs: decodeStringArray(col(statement, 2)),
                judgeModelID: stringCol(statement, 3),
                synthesisModelID: stringCol(statement, 4),
                mode: KeepOSEnsembleMode(rawValue: stringCol(statement, 5) ?? "") ?? .synthesis,
                createdAt: dateCol(statement, 6) ?? Date(),
                updatedAt: dateCol(statement, 7) ?? Date()
            ))
        }
        return results
    }

    private func queryPipelines(sql: String, bind: ((OpaquePointer?) -> Void)? = nil) -> [KeepOSPipelineRun] {
        var results: [KeepOSPipelineRun] = []
        var statement: OpaquePointer?
        defer { if statement != nil { sqlite3_finalize(statement) } }
        guard sqlite3_prepare_v2(database.db, sql, -1, &statement, nil) == SQLITE_OK else { return [] }
        bind?(statement)
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let id = uuidCol(statement, 0) else { continue }
            results.append(KeepOSPipelineRun(
                id: id,
                verticalID: stringCol(statement, 1) ?? "",
                templateID: stringCol(statement, 2) ?? "",
                title: stringCol(statement, 3) ?? "",
                stages: KeepOSJSON.decode([KeepOSPipelineStage].self, from: stringCol(statement, 4)) ?? [],
                createdAt: dateCol(statement, 5) ?? Date(),
                updatedAt: dateCol(statement, 6) ?? Date(),
                runID: uuidCol(statement, 7)
            ))
        }
        return results
    }
}
