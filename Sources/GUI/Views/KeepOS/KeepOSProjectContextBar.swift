import SwiftUI

/// Persistent project scope for Goals, Tasks, and creation sheets.
struct KeepOSProjectContextBar: View {
    @EnvironmentObject var keepOS: KeepOSState
    var allowAll: Bool = true

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: "folder.fill")
                .font(.ps(11, weight: .semibold))
                .foregroundStyle(PrismTheme.accentSecondary)
            Text(L10n.keepOSSwitchProject)
                .font(.ps(11))
                .foregroundStyle(PrismTheme.textTertiary)
            Picker("", selection: $keepOS.selectedProjectID) {
                if allowAll {
                    Text(L10n.keepOSAllProjects).tag(Optional<UUID>.none)
                }
                ForEach(keepOS.projects) { project in
                    Text(project.name).tag(Optional(project.id))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .font(.ps(12, weight: .semibold))
            .prismClickable()
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background {
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(PrismTheme.surfaceMuted.opacity(0.45))
        }
    }
}

struct KeepOSProjectPicker: View {
    @EnvironmentObject var keepOS: KeepOSState
    @Binding var projectID: UUID?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(L10n.keepOSProject)
                .font(.ps(11, weight: .semibold))
                .foregroundStyle(PrismTheme.textSecondary)
            Picker("", selection: $projectID) {
                Text(L10n.keepOSInbox).tag(Optional<UUID>.none)
                ForEach(keepOS.projects) { project in
                    Text(project.name).tag(Optional(project.id))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .frame(maxWidth: .infinity, alignment: .leading)

            Text(assignmentHint)
                .font(.ps(10))
                .foregroundStyle(PrismTheme.textTertiary)
        }
    }

    private var assignmentHint: String {
        if let name = keepOS.projectName(for: projectID) {
            return L10n.t(
                "This will belong to \(name).",
                "Ceci appartiendra à \(name)."
            )
        }
        return L10n.keepOSInbox
    }
}
