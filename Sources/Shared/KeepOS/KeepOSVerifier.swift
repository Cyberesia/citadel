import Foundation

/// Lightweight verification after a task run — keyword and error-pattern checks, not an LLM judge.
public struct KeepOSVerifier: Sendable {
    public init() {}

    public func verify(task: KeepOSTask, assistantText: String, hadError: Bool) -> KeepOSVerificationResult {
        let text = assistantText.trimmingCharacters(in: .whitespacesAndNewlines)
        if hadError || looksLikeFailure(text) {
            return KeepOSVerificationResult(
                status: .failed,
                summary: "The run reported an error or refusal."
            )
        }
        if text.isEmpty {
            return KeepOSVerificationResult(
                status: .unavailable,
                summary: "No assistant output to verify."
            )
        }

        let expected = tokens(from: task.expectedOutput)
        let method = tokens(from: task.verificationMethod)
        let hay = tokens(from: text)
        let needed = expected.union(method)
        if !needed.isEmpty {
            let hit = needed.intersection(hay)
            if hit.count >= max(1, needed.count / 3) {
                return KeepOSVerificationResult(
                    status: .passed,
                    summary: "Output matched expected signals (\(hit.count)/\(needed.count))."
                )
            }
            return KeepOSVerificationResult(
                status: .pending,
                summary: "Output needs review against expected result."
            )
        }

        if text.count >= 80 {
            return KeepOSVerificationResult(
                status: .passed,
                summary: "Substantial reply received; no explicit verification method."
            )
        }
        return KeepOSVerificationResult(
            status: .pending,
            summary: "Short reply — mark done after you review."
        )
    }

    private func looksLikeFailure(_ text: String) -> Bool {
        let lower = text.lowercased()
        let markers = [
            "i can't run this task",
            "je ne peux pas exécuter",
            "chat-only",
            "tool calling is not supported",
            "permission denied",
            "fatal error"
        ]
        return markers.contains { lower.contains($0) }
    }

    private func tokens(from text: String) -> Set<String> {
        let parts = text.lowercased().split { !$0.isLetter && !$0.isNumber }
        return Set(parts.map(String.init).filter { $0.count > 2 })
    }
}
