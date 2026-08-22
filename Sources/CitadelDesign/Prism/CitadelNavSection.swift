import Foundation

/// Top-level navigation groups in the Citadel shell.
/// Only one group is expanded at a time.
public enum CitadelNavSection: String, Sendable {
    case fortress
    case cowork
    case forge
}
