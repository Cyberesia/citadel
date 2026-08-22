import Foundation
import Combine

enum CoworkMLXDownloadState: Sendable, Equatable {
    case idle
    case downloading
    case paused
}

@MainActor
final class CoworkMLXModelLibrary: ObservableObject {
    static let shared = CoworkMLXModelLibrary()

    @Published private(set) var installedByteSizes: [String: Int64] = [:]
    @Published private(set) var partialByteSizes: [String: Int64] = [:]
    @Published private(set) var downloadError: String?
    @Published private(set) var lastFailedRepoID: String?
    @Published var activeDownloadRepoID: String?
    @Published private(set) var activeDownloadState: CoworkMLXDownloadState = .idle
    @Published private(set) var downloadFraction: Double = 0
    @Published private(set) var downloadedBytes: Int64 = 0
    @Published private(set) var expectedBytes: Int64 = 0

    private var downloader: CoworkMLXKleeModelDownloader?
    private var downloadTask: Task<Void, Never>?

    func refreshInstalledByteSizes() {
        Task { await refreshInstalledByteSizesAsync() }
    }

    func refreshInstalledByteSizesAsync() async {
        var complete: [String: Int64] = [:]
        var partial: [String: Int64] = [:]
        for model in CoworkMLXModelCatalog.models {
            if let dir = await CoworkMLXHubSnapshot.localSnapshotDirectory(repoID: model.id) {
                complete[model.id] = CoworkMLXHubSnapshot.directoryAllocatedBytes(at: dir)
            } else if let loose = CoworkMLXHubSnapshot.largestLocalSnapshotAnyState(repoID: model.id) {
                partial[model.id] = loose.bytes
            }
        }
        installedByteSizes = complete
        partialByteSizes = partial
    }

    func installedModels() -> [CoworkMLXModelInfo] {
        CoworkMLXModelCatalog.models.filter { (installedByteSizes[$0.id] ?? 0) > 0 }
    }

    static func enrichedLoadErrorMessage(_ raw: String) -> String {
        let lower = raw.lowercased()
        let looksLikeMissingWeights =
            lower.contains("lm_head")
            || (lower.contains("key ") && lower.contains("not found"))
            || lower.contains("not found in ")
            || lower.contains("weight not found")
        guard looksLikeMissingWeights else { return raw }
        let hint = L10n.mlxIncompleteDownloadHint
        return raw + "\n\n" + hint
    }

    func startDownload(repoID: String, expectedBytes: Int64 = 0) {
        let trimmed = repoID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let catalogBytes = CoworkMLXModelCatalog.models.first { $0.id == trimmed }?.expectedDownloadBytes ?? 0
        beginTrackedDownload(repoID: trimmed, expectedBytes: expectedBytes > 0 ? expectedBytes : catalogBytes)

        downloadTask?.cancel()
        let dl = CoworkMLXKleeModelDownloader()
        downloader = dl
        dl.onProgress = { [weak self] done, total, _ in
            guard let self else { return }
            self.updateTrackedDownload(fraction: total > 0 ? Double(done) / Double(total) : 0, bytes: done, total: total)
        }

        downloadTask = Task {
            do {
                _ = try await dl.downloadModel(repoID: trimmed)
                self.finishTrackedDownload()
                await self.refreshInstalledByteSizesAsync()
            } catch is CancellationError {
                self.clearTrackedDownload()
            } catch {
                self.failTrackedDownload(error, repoID: trimmed)
            }
        }
    }

    func beginTrackedDownload(repoID: String, expectedBytes: Int64) {
        downloadError = nil
        lastFailedRepoID = nil
        activeDownloadRepoID = repoID
        activeDownloadState = .downloading
        downloadFraction = 0
        downloadedBytes = 0
        self.expectedBytes = expectedBytes
    }

    func updateTrackedDownload(fraction: Double, bytes: Int64, total: Int64) {
        downloadFraction = fraction
        downloadedBytes = bytes
        if total > 0 { expectedBytes = total }
    }

    func finishTrackedDownload() {
        activeDownloadRepoID = nil
        activeDownloadState = .idle
        downloadFraction = 1
    }

    func clearTrackedDownload() {
        activeDownloadRepoID = nil
        activeDownloadState = .idle
    }

    func failTrackedDownload(_ error: Error, repoID: String) {
        lastFailedRepoID = repoID
        activeDownloadRepoID = nil
        activeDownloadState = .idle
        downloadError = CoworkMLXDownloadUserFacing.message(
            for: error,
            repoID: repoID,
            hasToken: CoworkHuggingFaceTokenStore.hasToken
        )
    }

    func runTrackedDownload(_ work: @escaping @MainActor () async -> Void) {
        downloadTask?.cancel()
        downloadTask = Task { await work() }
    }

    func cancelDownload() {
        downloader?.cancel()
        downloadTask?.cancel()
        downloadTask = nil
        downloader = nil
        activeDownloadRepoID = nil
        activeDownloadState = .idle
    }

    func deleteCache(repoID: String) throws {
        if activeDownloadRepoID == repoID { cancelDownload() }
        try CoworkMLXHubCache.removeAllCacheData(forRepoID: repoID)
        installedByteSizes[repoID] = nil
        partialByteSizes[repoID] = nil
    }
}

enum CoworkMLXDownloadUserFacing {
    static func message(
        for error: Error,
        repoID: String,
        hasToken: Bool = false
    ) -> String {
        let raw = error.localizedDescription
        guard isHuggingFaceAuthFailure(raw) else { return raw }
        let name = repoID.split(separator: "/").last.map(String.init) ?? repoID
        return L10n.huggingFaceAuthInstallHelp(name, hasToken: hasToken)
    }

    static func isHuggingFaceAuthFailure(_ raw: String) -> Bool {
        let lower = raw.lowercased()
        return lower.contains("http 401")
            || lower.contains("http 403")
            || lower.contains("401/403")
            || (lower.contains("hugging face") && (lower.contains("401") || lower.contains("403")))
    }
}
