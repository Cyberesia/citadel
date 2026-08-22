import Foundation

public enum KeepOSHealthState: String, Codable, CaseIterable, Sendable {
    case healthy
    case degraded
    case offline
    case authRequired
    case updateAvailable
    case restartRequired
}

public struct KeepOSDoctorFinding: Identifiable, Equatable, Sendable {
    public var id: String
    public var title: String
    public var detail: String
    public var state: KeepOSHealthState
    public var autoFixable: Bool

    public init(id: String, title: String, detail: String, state: KeepOSHealthState, autoFixable: Bool = false) {
        self.id = id
        self.title = title
        self.detail = detail
        self.state = state
        self.autoFixable = autoFixable
    }
}

public struct KeepOSDoctorReport: Equatable, Sendable {
    public var findings: [KeepOSDoctorFinding]
    public var overall: KeepOSHealthState

    public init(findings: [KeepOSDoctorFinding]) {
        self.findings = findings
        if findings.contains(where: { $0.state == .offline || $0.state == .authRequired }) {
            overall = findings.contains(where: { $0.state == .offline }) ? .offline : .authRequired
        } else if findings.contains(where: { $0.state == .degraded || $0.state == .restartRequired }) {
            overall = .degraded
        } else {
            overall = .healthy
        }
    }
}

public struct KeepOSDoctor: Sendable {
    public init() {}

    public func diagnose(
        coreRunning: Bool,
        localModels: Int,
        cloudProviders: Int,
        workspacePath: String?,
        mcpEnabled: Int
    ) -> KeepOSDoctorReport {
        var findings: [KeepOSDoctorFinding] = []
        if !coreRunning {
            findings.append(KeepOSDoctorFinding(
                id: "runtime",
                title: "Runtime stopped",
                detail: "Keep core is not running.",
                state: .offline,
                autoFixable: true
            ))
        }
        if localModels == 0 && cloudProviders == 0 {
            findings.append(KeepOSDoctorFinding(
                id: "models",
                title: "No models",
                detail: "Add a local Ollama model or a cloud provider.",
                state: .degraded
            ))
        }
        if let workspacePath, !workspacePath.isEmpty,
           !FileManager.default.fileExists(atPath: workspacePath) {
            findings.append(KeepOSDoctorFinding(
                id: "workspace",
                title: "Workspace missing",
                detail: workspacePath,
                state: .degraded
            ))
        }
        if mcpEnabled == 0 {
            findings.append(KeepOSDoctorFinding(
                id: "mcp",
                title: "MCP tools off",
                detail: "File and shell tools are not enabled.",
                state: .degraded,
                autoFixable: true
            ))
        }
        if findings.isEmpty {
            findings.append(KeepOSDoctorFinding(
                id: "ok",
                title: "Healthy",
                detail: "Runtime, models, and workspace look usable.",
                state: .healthy
            ))
        }
        return KeepOSDoctorReport(findings: findings)
    }
}
