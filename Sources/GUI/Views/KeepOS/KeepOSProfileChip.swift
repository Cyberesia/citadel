import SwiftUI

struct KeepOSProfileChip: View {
    @EnvironmentObject var keepOS: KeepOSState
    @EnvironmentObject var cowork: CoworkState
    @State private var showPopover = false
    @State private var newName = ""

    private var agentID: String {
        cowork.selectedAssistantID
    }

    private var scoped: [KeepOSAgentProfile] {
        let matches = keepOS.profiles.filter { $0.agentID == agentID }
        return matches.isEmpty ? keepOS.profiles : matches
    }

    private var selected: KeepOSAgentProfile? {
        keepOS.selectedProfileID.flatMap { id in keepOS.profiles.first { $0.id == id } }
    }

    var body: some View {
        CoworkConfigChipTrigger(
            icon: "person.crop.circle",
            title: selected?.name ?? "default",
            tint: PrismTheme.textPrimary,
            isPresented: $showPopover
        ) {
            VStack(alignment: .leading, spacing: 8) {
                Text(L10n.keepOSProfiles)
                    .font(.ps(11, weight: .semibold))
                ForEach(scoped) { profile in
                    PrismSelectableRow(title: profile.name, isSelected: keepOS.selectedProfileID == profile.id) {
                        keepOS.selectProfile(profile)
                        showPopover = false
                    }
                    Text(profile.modelID ?? L10n.keepOSNotConfigured)
                        .font(.ps(9))
                        .foregroundStyle(PrismTheme.textTertiary)
                        .padding(.leading, 12)
                }
                Divider()
                HStack {
                    TextField(L10n.keepOSNewProfile, text: $newName)
                        .textFieldStyle(.roundedBorder)
                    Button(L10n.keepOSNewProfile) {
                        let name = newName.trimmingCharacters(in: .whitespaces)
                        guard !name.isEmpty else { return }
                        _ = try? keepOS.createProfile(agentID: agentID, name: name)
                        newName = ""
                    }
                    .prismButton(.secondary)
                }
                if let id = keepOS.selectedProfileID {
                    HStack {
                        Button(L10n.keepOSDuplicateProfile) { try? keepOS.duplicateProfile(id: id) }
                            .prismButton(.secondary)
                        Button(L10n.keepOSDeleteProfile) { try? keepOS.deleteProfile(id: id) }
                            .prismButton(.secondary)
                    }
                }
                if let selected {
                    Text(memoryLabel(selected.memoryScope))
                        .font(.ps(10))
                        .foregroundStyle(PrismTheme.textSecondary)
                }
            }
            .padding(12)
            .prismPopoverChrome(width: 280, maxHeight: 360)
        }
    }

    private func memoryLabel(_ scope: KeepOSMemoryScope) -> String {
        switch scope {
        case .shared: return "Shared memory"
        case .profile: return "Profile memory"
        case .project: return "Project memory"
        case .none: return "No long-term memory"
        }
    }
}
