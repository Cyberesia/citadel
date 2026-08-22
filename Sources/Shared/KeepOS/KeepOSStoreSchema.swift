import Foundation

enum KeepOSStoreSchema {
    static let migrationsBootstrap = """
    CREATE TABLE IF NOT EXISTS keepos_schema_migrations (
        version INTEGER PRIMARY KEY,
        applied_at REAL NOT NULL
    );
    """

    static let version1 = """
    CREATE TABLE IF NOT EXISTS keepos_projects (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        objective TEXT NOT NULL DEFAULT '',
        instructions TEXT NOT NULL DEFAULT '',
        workspace_path TEXT,
        preferred_agent_ids TEXT NOT NULL DEFAULT '[]',
        preferred_model_ids TEXT NOT NULL DEFAULT '[]',
        allowed_tool_ids TEXT NOT NULL DEFAULT '[]',
        budget_daily REAL,
        budget_currency TEXT NOT NULL DEFAULT 'CHF',
        policy_notes TEXT NOT NULL DEFAULT '',
        tags TEXT NOT NULL DEFAULT '[]',
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL,
        archived INTEGER NOT NULL DEFAULT 0
    );

    CREATE TABLE IF NOT EXISTS keepos_goals (
        id TEXT PRIMARY KEY,
        project_id TEXT,
        objective TEXT NOT NULL,
        context TEXT NOT NULL DEFAULT '',
        constraints TEXT NOT NULL DEFAULT '',
        desired_outputs TEXT NOT NULL DEFAULT '',
        deadline REAL,
        priority TEXT NOT NULL DEFAULT 'normal',
        budget REAL,
        budget_currency TEXT NOT NULL DEFAULT 'CHF',
        preferred_agent_ids TEXT NOT NULL DEFAULT '[]',
        autonomy TEXT NOT NULL DEFAULT 'supervised',
        status TEXT NOT NULL DEFAULT 'draft',
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL,
        completed_at REAL,
        FOREIGN KEY(project_id) REFERENCES keepos_projects(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_tasks (
        id TEXT PRIMARY KEY,
        goal_id TEXT,
        project_id TEXT,
        parent_task_id TEXT,
        title TEXT NOT NULL,
        requirements TEXT NOT NULL DEFAULT '',
        expected_output TEXT NOT NULL DEFAULT '',
        dependency_ids TEXT NOT NULL DEFAULT '[]',
        complexity INTEGER NOT NULL DEFAULT 1,
        required_capabilities TEXT NOT NULL DEFAULT '[]',
        recommended_agent_id TEXT,
        recommended_model_id TEXT,
        assigned_agent_id TEXT,
        routing_explanation TEXT,
        tool_requirements TEXT NOT NULL DEFAULT '[]',
        risk_level TEXT NOT NULL DEFAULT 'low',
        verification_method TEXT NOT NULL DEFAULT '',
        status TEXT NOT NULL DEFAULT 'backlog',
        priority TEXT NOT NULL DEFAULT 'normal',
        sort_order INTEGER NOT NULL DEFAULT 0,
        conversation_id TEXT,
        run_id TEXT,
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL,
        started_at REAL,
        completed_at REAL,
        FOREIGN KEY(goal_id) REFERENCES keepos_goals(id) ON DELETE SET NULL,
        FOREIGN KEY(project_id) REFERENCES keepos_projects(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_runs (
        id TEXT PRIMARY KEY,
        task_id TEXT,
        goal_id TEXT,
        project_id TEXT,
        agent_id TEXT,
        conversation_id TEXT,
        status TEXT NOT NULL DEFAULT 'pending',
        started_at REAL NOT NULL,
        ended_at REAL,
        summary TEXT NOT NULL DEFAULT '',
        FOREIGN KEY(task_id) REFERENCES keepos_tasks(id) ON DELETE SET NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_memories (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        tier TEXT NOT NULL DEFAULT 'longTerm',
        content TEXT NOT NULL,
        source TEXT NOT NULL DEFAULT '',
        confidence REAL NOT NULL DEFAULT 1.0,
        provenance_json TEXT NOT NULL DEFAULT '{}',
        project_id TEXT,
        goal_id TEXT,
        task_id TEXT,
        agent_id TEXT,
        conversation_id TEXT,
        artifact_id TEXT,
        tags TEXT NOT NULL DEFAULT '[]',
        valid_from REAL,
        valid_until REAL,
        superseded_by TEXT,
        forgotten INTEGER NOT NULL DEFAULT 0,
        pinned INTEGER NOT NULL DEFAULT 0,
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_artifacts (
        id TEXT PRIMARY KEY,
        type TEXT NOT NULL,
        title TEXT NOT NULL,
        path TEXT,
        content TEXT,
        creator_agent_id TEXT,
        project_id TEXT,
        goal_id TEXT,
        task_id TEXT,
        run_id TEXT,
        version INTEGER NOT NULL DEFAULT 1,
        parent_artifact_id TEXT,
        verification_status TEXT NOT NULL DEFAULT 'pending',
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_attention (
        id TEXT PRIMARY KEY,
        kind TEXT NOT NULL,
        title TEXT NOT NULL,
        detail TEXT NOT NULL DEFAULT '',
        consequence TEXT NOT NULL DEFAULT '',
        recommended_action TEXT NOT NULL DEFAULT '',
        project_id TEXT,
        goal_id TEXT,
        task_id TEXT,
        conversation_id TEXT,
        confirmation_call_id TEXT,
        resolved INTEGER NOT NULL DEFAULT 0,
        created_at REAL NOT NULL,
        resolved_at REAL
    );

    CREATE TABLE IF NOT EXISTS keepos_events (
        id TEXT PRIMARY KEY,
        category TEXT NOT NULL,
        name TEXT NOT NULL,
        detail TEXT NOT NULL DEFAULT '',
        project_id TEXT,
        goal_id TEXT,
        task_id TEXT,
        run_id TEXT,
        agent_id TEXT,
        conversation_id TEXT,
        metadata_json TEXT NOT NULL DEFAULT '{}',
        timestamp REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_agent_performance (
        agent_id TEXT NOT NULL,
        task_type TEXT NOT NULL DEFAULT 'general',
        success_count INTEGER NOT NULL DEFAULT 0,
        failure_count INTEGER NOT NULL DEFAULT 0,
        total_retries INTEGER NOT NULL DEFAULT 0,
        total_duration REAL NOT NULL DEFAULT 0,
        verification_failures INTEGER NOT NULL DEFAULT 0,
        total_cost REAL NOT NULL DEFAULT 0,
        user_interventions INTEGER NOT NULL DEFAULT 0,
        updated_at REAL NOT NULL,
        PRIMARY KEY(agent_id, task_type)
    );

    CREATE INDEX IF NOT EXISTS idx_keepos_tasks_goal ON keepos_tasks(goal_id);
    CREATE INDEX IF NOT EXISTS idx_keepos_tasks_status ON keepos_tasks(status);
    CREATE INDEX IF NOT EXISTS idx_keepos_goals_status ON keepos_goals(status);
    CREATE INDEX IF NOT EXISTS idx_keepos_events_timestamp ON keepos_events(timestamp DESC);
    CREATE INDEX IF NOT EXISTS idx_keepos_attention_resolved ON keepos_attention(resolved);
    CREATE INDEX IF NOT EXISTS idx_keepos_memories_project ON keepos_memories(project_id);
    """

    static let version2 = """
    ALTER TABLE keepos_runs ADD COLUMN model_id TEXT;
    ALTER TABLE keepos_runs ADD COLUMN verification_status TEXT NOT NULL DEFAULT 'pending';
    ALTER TABLE keepos_runs ADD COLUMN timeline_json TEXT NOT NULL DEFAULT '[]';
    ALTER TABLE keepos_runs ADD COLUMN fortress_snapshot_json TEXT NOT NULL DEFAULT '{}';
    ALTER TABLE keepos_runs ADD COLUMN privacy_route TEXT;
    ALTER TABLE keepos_runs ADD COLUMN parent_run_id TEXT;

    CREATE TABLE IF NOT EXISTS keepos_workflows (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        project_id TEXT,
        goal_id TEXT,
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_workflow_steps (
        id TEXT PRIMARY KEY,
        workflow_id TEXT NOT NULL,
        task_id TEXT,
        title TEXT NOT NULL,
        sort_order INTEGER NOT NULL DEFAULT 0,
        status TEXT NOT NULL DEFAULT 'backlog',
        FOREIGN KEY(workflow_id) REFERENCES keepos_workflows(id) ON DELETE CASCADE
    );

    CREATE TABLE IF NOT EXISTS keepos_threads (
        id TEXT PRIMARY KEY,
        title TEXT NOT NULL,
        project_id TEXT,
        goal_id TEXT,
        conversation_ids TEXT NOT NULL DEFAULT '[]',
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL
    );

    CREATE INDEX IF NOT EXISTS idx_keepos_workflow_steps_wf ON keepos_workflow_steps(workflow_id);
    CREATE INDEX IF NOT EXISTS idx_keepos_memories_content ON keepos_memories(content);
    """

    static let version3 = """
    ALTER TABLE keepos_runs ADD COLUMN autonomous_json TEXT NOT NULL DEFAULT '{}';
    ALTER TABLE keepos_tasks ADD COLUMN execution_mode TEXT NOT NULL DEFAULT 'interactive';
    ALTER TABLE keepos_tasks ADD COLUMN completion_contract_json TEXT NOT NULL DEFAULT '[]';
    ALTER TABLE keepos_workflows ADD COLUMN definition_json TEXT NOT NULL DEFAULT '{}';
    ALTER TABLE keepos_workflows ADD COLUMN version INTEGER NOT NULL DEFAULT 1;
    ALTER TABLE keepos_workflows ADD COLUMN source_prompt TEXT NOT NULL DEFAULT '';

    CREATE TABLE IF NOT EXISTS keepos_profiles (
        id TEXT PRIMARY KEY,
        agent_id TEXT NOT NULL,
        name TEXT NOT NULL,
        model_id TEXT,
        provider_id TEXT,
        system_instructions TEXT NOT NULL DEFAULT '',
        memory_scope TEXT NOT NULL DEFAULT 'profile',
        workspace_path TEXT,
        skill_ids TEXT NOT NULL DEFAULT '[]',
        mcp_ids TEXT NOT NULL DEFAULT '[]',
        fallback_model_id TEXT,
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_ensembles (
        id TEXT PRIMARY KEY,
        name TEXT NOT NULL,
        model_ids TEXT NOT NULL DEFAULT '[]',
        judge_model_id TEXT,
        synthesis_model_id TEXT,
        mode TEXT NOT NULL DEFAULT 'synthesis',
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL
    );

    CREATE TABLE IF NOT EXISTS keepos_pipelines (
        id TEXT PRIMARY KEY,
        vertical_id TEXT NOT NULL,
        template_id TEXT NOT NULL,
        title TEXT NOT NULL,
        stages_json TEXT NOT NULL DEFAULT '[]',
        created_at REAL NOT NULL,
        updated_at REAL NOT NULL,
        run_id TEXT
    );

    CREATE INDEX IF NOT EXISTS idx_keepos_profiles_agent ON keepos_profiles(agent_id);
    CREATE INDEX IF NOT EXISTS idx_keepos_runs_status ON keepos_runs(status);
    """
}
