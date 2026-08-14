import SwiftUI

struct ProjectsView: View {
    @EnvironmentObject var keepOS: KeepOSState
    @State private var showCreate = false
    @State private var newName = ""
    @State private var newObjective = ""
    @State private var newWorkspace = ""

    var body: some View {
        HStack(spacing: 0) {
            projectList
                .frame(width: 280)
            Divider().opacity(0.3)
            projectDetail
                .frame(maxWidth: .infinity)
        }
        .sheet(isPresented: $showCreate) { createSheet }
    }

    private var projectList: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(L10n.keepOSProjects)
                    .font(.ps(16, weight: .bold))
                Spacer()
                Button(L10n.keepOSCreateProject) { showCreate = true }
                    .prismButton(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)

            if keepOS.projects.isEmpty {
                Text(L10n.keepOSNoProjects)
                    .font(.ps(12))
                    .foregroundStyle(PrismTheme.textTertiary)
                    .padding(.horizontal, 16)
            } else {
                List(selection: Binding(
                    get: { keepOS.selectedProjectID },
                    set: { keepOS.selectedProjectID = $0 }
                )) {
                    ForEach(keepOS.projects) { project in
                        Text(project.name)
                            .font(.ps(12))
                            .tag(Optional(project.id))
                    }
                }
                .listStyle(.plain)
            }
        }
    }

    @ViewBuilder
    private var projectDetail: some View {
        if let id = keepOS.selectedProjectID,
           let project = keepOS.projects.first(where: { $0.id == id }) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    Text(project.name)
                        .font(.ps(20, weight: .bold))
                    if !project.objective.isEmpty {
                        Text(project.objective)
                            .font(.ps(13))
                            .foregroundStyle(PrismTheme.textSecondary)
                    }
                    if let path = project.workspacePath, !path.isEmpty {
                        Label(path, systemImage: "folder")
                            .font(.ps(11))
                            .foregroundStyle(PrismTheme.textTertiary)
                    }
                    let projectGoals = keepOS.goals.filter { $0.projectID == project.id }
                    if !projectGoals.isEmpty {
                        Text(L10n.keepOSGoals)
                            .font(.ps(13, weight: .semibold))
                        ForEach(projectGoals) { goal in
                            Text(goal.objective)
                                .font(.ps(12))
                        }
                    }
                }
                .padding(24)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        } else {
            VStack {
                Text(L10n.t("Select a project", "Sélectionnez un projet"))
                    .font(.ps(13))
                    .foregroundStyle(PrismTheme.textTertiary)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    private var createSheet: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(L10n.keepOSCreateProject)
                .font(.ps(16, weight: .bold))
            TextField(L10n.t("Name", "Nom"), text: $newName)
            TextField(L10n.t("Objective", "Objectif"), text: $newObjective)
            TextField(L10n.t("Workspace path", "Chemin workspace"), text: $newWorkspace)
            HStack {
                Spacer()
                Button(L10n.t("Cancel", "Annuler")) { showCreate = false }
                    .prismButton(.secondary)
                Button(L10n.t("Create", "Créer")) {
                    createProject()
                }
                .prismButton(.primary)
            }
        }
        .padding(24)
        .frame(width: 420)
    }

    private func createProject() {
        guard !newName.trimmingCharacters(in: .whitespaces).isEmpty else { return }
        let workspace = newWorkspace.trimmingCharacters(in: .whitespaces)
        do {
            let project = try keepOS.createProject(
                name: newName.trimmingCharacters(in: .whitespaces),
                objective: newObjective,
                workspacePath: workspace.isEmpty ? nil : workspace
            )
            keepOS.selectedProjectID = project.id
            newName = ""
            newObjective = ""
            newWorkspace = ""
            showCreate = false
        } catch {
            keepOS.lastError = error.localizedDescription
        }
    }
}
