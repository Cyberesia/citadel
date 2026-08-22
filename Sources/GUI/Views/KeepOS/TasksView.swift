import SwiftUI

struct TasksView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    @EnvironmentObject var router: CitadelShellRouter
    @State private var viewMode: TaskViewMode = .kanban
    @State private var showCreate = false
    @State private var newTitle = ""
    @State private var draftProjectID: UUID?
    @State private var pendingRunTaskID: UUID?

    enum TaskViewMode: String, CaseIterable {
        case kanban
        case list
    }

    private var columns: [KeepOSTaskStatus] {
        [.backlog, .ready, .running, .waiting, .review, .done]
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if visibleTasks.isEmpty {
                emptyState
            } else if viewMode == .kanban {
                kanbanBoard
            } else {
                taskList
            }
        }
        .padding(20)
        .sheet(isPresented: $showCreate) { createSheet }
        .sheet(isPresented: Binding(
            get: { pendingRunTaskID != nil },
            set: { if !$0 { pendingRunTaskID = nil } }
        )) {
            KeepOSTaskModelPicker(
                taskTitle: keepOS.tasks.first(where: { $0.id == pendingRunTaskID })?.title ?? L10n.keepOSTasks,
                onCancel: { pendingRunTaskID = nil },
                onRun: {
                    guard let taskID = pendingRunTaskID else { return }
                    pendingRunTaskID = nil
                    performExecute(taskID)
                }
            )
            .environmentObject(cowork)
        }
        .onChange(of: keepOS.presentCreateTask) { _, present in
            if present {
                draftProjectID = keepOS.selectedProjectID
                showCreate = true
                keepOS.presentCreateTask = false
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(L10n.keepOSTasks)
                    .font(.ps(16, weight: .bold))
                Spacer()
                Button(L10n.keepOSCreateTask) {
                    draftProjectID = keepOS.selectedProjectID
                    showCreate = true
                }
                .prismButton(.secondary)
                Picker("", selection: $viewMode) {
                    Image(systemName: "square.grid.3x1.fill").tag(TaskViewMode.kanban)
                    Image(systemName: "list.bullet").tag(TaskViewMode.list)
                }
                .pickerStyle(.segmented)
                .frame(width: 80)
                .prismSegmentedControl()
            }
            KeepOSProjectContextBar()
        }
    }

    private var visibleTasks: [KeepOSTask] { keepOS.scopedTasks }

    private var kanbanBoard: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(columns, id: \.self) { status in
                    KanbanColumn(
                        status: status,
                        tasks: visibleTasks.filter { $0.status == status },
                        projectName: { keepOS.projectName(for: $0) },
                        latestRun: { taskID in keepOS.runs.first { $0.taskID == taskID } },
                        onExecute: executeTask,
                        onComplete: completeTask,
                        onFork: forkTask
                    )
                }
            }
        }
        .frame(maxHeight: .infinity)
    }

    private var taskList: some View {
        List {
            ForEach(visibleTasks.sorted { $0.sortOrder < $1.sortOrder }) { task in
                TaskListRow(
                    task: task,
                    projectName: keepOS.projectName(for: task.projectID),
                    onExecute: { executeTask(task.id) },
                    onComplete: { completeTask(task.id) },
                    onFork: { forkTask(task.id) }
                )
            }
        }
        .listStyle(.plain)
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Spacer()
            Image(systemName: "checklist")
                .font(.system(size: 28))
                .foregroundStyle(PrismTheme.accentSecondary)
            Text(L10n.keepOSTasksEmptyTitle)
                .font(.ps(16, weight: .semibold))
            Text(L10n.keepOSTasksEmptyBody)
                .font(.ps(12))
                .foregroundStyle(PrismTheme.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)
            HStack(spacing: 10) {
                Button(L10n.keepOSOpenGoals) { router.coworkMode = .goals }
                    .prismButton(.primary)
                Button(L10n.keepOSCreateTask) {
                    draftProjectID = keepOS.selectedProjectID
                    showCreate = true
                }
                .prismButton(.secondary)
            }
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var createSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.keepOSCreateTask)
                .font(.ps(16, weight: .bold))
            KeepOSProjectPicker(projectID: $draftProjectID)
            TextField(L10n.t("Title", "Titre"), text: $newTitle, axis: .vertical)
                .lineLimit(2...4)
            HStack {
                Spacer()
                Button(L10n.t("Cancel", "Annuler")) { showCreate = false }
                    .prismButton(.secondary)
                Button(L10n.t("Create", "Créer")) { createTask() }
                    .prismButton(.primary)
            }
        }
        .padding(24)
        .frame(width: 440)
        .onAppear { draftProjectID = keepOS.selectedProjectID }
    }

    private func createTask() {
        let title = newTitle.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }
        do {
            _ = try keepOS.createTask(title: title, projectID: draftProjectID)
            keepOS.selectedProjectID = draftProjectID
            newTitle = ""
            showCreate = false
        } catch {
            keepOS.lastError = error.localizedDescription
        }
    }

    private func executeTask(_ id: UUID) {
        pendingRunTaskID = id
    }

    private func performExecute(_ id: UUID) {
        Task {
            do {
                try await keepOS.executeTask(id: id)
                router.coworkMode = .home
                cowork.requestComposerFocus()
            } catch {
                keepOS.lastError = error.localizedDescription
            }
        }
    }

    private func forkTask(_ id: UUID) {
        do { _ = try keepOS.forkTask(id: id) }
        catch { keepOS.lastError = error.localizedDescription }
    }

    private func completeTask(_ id: UUID) {
        do { try keepOS.completeTask(id: id, success: true) }
        catch { keepOS.lastError = error.localizedDescription }
    }
}

private struct KanbanColumn: View {
    let status: KeepOSTaskStatus
    let tasks: [KeepOSTask]
    let projectName: (UUID?) -> String?
    let latestRun: (UUID) -> KeepOSRun?
    let onExecute: (UUID) -> Void
    let onComplete: (UUID) -> Void
    let onFork: (UUID) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(status.rawValue.uppercased())
                .font(.ps(10, weight: .bold))
                .foregroundStyle(PrismTheme.textTertiary)
            ForEach(tasks) { task in
                TaskCard(
                    task: task,
                    projectName: projectName(task.projectID),
                    latestRun: latestRun(task.id),
                    onExecute: onExecute,
                    onComplete: onComplete,
                    onFork: onFork
                )
            }
        }
        .frame(width: 200, alignment: .top)
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(0.25))
        }
    }
}

private struct TaskCard: View {
    let task: KeepOSTask
    let projectName: String?
    var latestRun: KeepOSRun? = nil
    let onExecute: (UUID) -> Void
    let onComplete: (UUID) -> Void
    var onFork: ((UUID) -> Void)? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(task.title)
                .font(.ps(11, weight: .semibold))
                .foregroundStyle(PrismTheme.textPrimary)
                .lineLimit(3)

            if let projectName {
                Text(projectName)
                    .font(.ps(9, weight: .medium))
                    .foregroundStyle(PrismTheme.accentSecondary)
                    .lineLimit(1)
            }
            if task.executionMode == .autonomous {
                Text(L10n.keepOSAutonomous)
                    .font(.ps(9, weight: .medium))
                    .foregroundStyle(PrismTheme.accent)
            }
            if let run = latestRun, !run.autonomous.qualityGates.isEmpty {
                KeepOSGateProgressView(gates: run.autonomous.qualityGates)
            }

            if let explanation = task.routingExplanation {
                Text(explanation)
                    .font(.ps(9))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .lineLimit(2)
            }

            HStack(spacing: 6) {
                if task.status == .ready || task.status == .running {
                    miniButton(L10n.keepOSExecuteTask, kind: .primary) { onExecute(task.id) }
                }
                if task.status == .review || task.status == .running {
                    miniButton(L10n.keepOSMarkDone, kind: .compact) { onComplete(task.id) }
                }
                if task.status == .done || task.status == .failed || task.status == .review {
                    miniButton(L10n.keepOSForkTask, kind: .compact) { onFork?(task.id) }
                }
            }

            if let run = latestRun, !run.timeline.isEmpty, task.status == .running || task.status == .review {
                VStack(alignment: .leading, spacing: 2) {
                    ForEach(Array(run.timeline.suffix(3))) { step in
                        Text(step.name)
                            .font(.ps(9))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                }
            }
        }
        .padding(10)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(0.45))
        }
    }

    private func miniButton(_ title: String, kind: PrismButtonKind = .compact, action: @escaping () -> Void) -> some View {
        Button(title, action: action)
            .prismButton(kind)
    }
}

private struct TaskListRow: View {
    let task: KeepOSTask
    let projectName: String?
    let onExecute: () -> Void
    let onComplete: () -> Void
    var onFork: (() -> Void)? = nil

    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(task.title)
                    .font(.ps(12, weight: .medium))
                Text([projectName ?? L10n.keepOSNoProject, task.status.rawValue].joined(separator: " · "))
                    .font(.ps(10))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            Spacer()
            if task.status == .ready || task.status == .running {
                Button(L10n.keepOSExecuteTask, action: onExecute)
                    .prismButton(.primary)
            }
            if task.status == .review || task.status == .running {
                Button(L10n.keepOSMarkDone, action: onComplete)
                    .prismButton(.secondary)
            }
            if task.status == .done || task.status == .failed, let onFork {
                Button(L10n.keepOSForkTask, action: onFork)
                    .prismButton(.compact)
            }
        }
        .padding(.vertical, 6)
    }
}
