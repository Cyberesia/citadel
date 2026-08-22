import Foundation
import Security

enum CoworkHuggingFaceTokenStore {
    private static let service = "com.citadel.huggingface"
    private static let account = "access-token"
    private static let cache = Cache()

    static var hasToken: Bool { resolvedToken() != nil }

    static func resolvedToken() -> String? {
        if let env = environmentToken() { return env }
        if let cli = cliToken() { return cli }
        return cachedOrLoadKeychainToken()
    }

    static func saveUserToken(_ raw: String) throws {
        let token = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard token.count >= 8 else {
            throw CoworkMLXKleeDownloadError.failed(L10n.huggingFaceTokenInvalid)
        }
        try saveToDataProtectionKeychain(token)
        cache.store(token)
    }

    static func applyAuthorization(to request: inout URLRequest, token: String? = nil) {
        let value = (token ?? resolvedToken())?.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let value, !value.isEmpty else { return }
        request.setValue("Bearer \(value)", forHTTPHeaderField: "Authorization")
    }

    static func environmentToken() -> String? {
        let keys = ["HF_TOKEN", "HUGGING_FACE_HUB_TOKEN"]
        for key in keys {
            if let raw = ProcessInfo.processInfo.environment[key] {
                let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { return trimmed }
            }
        }
        return nil
    }

    static func cliToken(fileManager: FileManager = .default) -> String? {
        for url in cliTokenURLs(fileManager: fileManager) {
            if let token = readTokenFile(url) { return token }
        }
        return nil
    }

    static func cliTokenURLs(fileManager: FileManager = .default) -> [URL] {
        var urls: [URL] = []
        if let hfHome = ProcessInfo.processInfo.environment["HF_HOME"], !hfHome.isEmpty {
            urls.append(URL(fileURLWithPath: (hfHome as NSString).expandingTildeInPath, isDirectory: true)
                .appendingPathComponent("token"))
        }
        let home = fileManager.homeDirectoryForCurrentUser
        urls.append(home.appendingPathComponent(".cache/huggingface/token"))
        urls.append(home.appendingPathComponent(".huggingface/token"))
        return urls
    }

    private static func readTokenFile(_ url: URL) -> String? {
        guard let raw = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }

    private static func cachedOrLoadKeychainToken() -> String? {
        if let cached = cache.peek() {
            return cached
        }
        if let token = copyMatching(dataProtection: true, allowUI: false) {
            cache.store(token)
            return token
        }
        // One-shot recovery of the pre-Data-Protection login-keychain item.
        // Cached afterwards so SwiftUI never re-prompts in this process.
        if let token = copyMatching(dataProtection: false, allowUI: true) {
            try? saveToDataProtectionKeychain(token)
            cache.store(token)
            return token
        }
        cache.store(nil)
        return nil
    }

    private static func copyMatching(dataProtection: Bool, allowUI: Bool) -> String? {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
            kSecUseAuthenticationUI as String: allowUI
                ? kSecUseAuthenticationUIAllow
                : kSecUseAuthenticationUIFail
        ]
        if dataProtection {
            query[kSecUseDataProtectionKeychain as String] = true
        }
        var item: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &item)
        guard status == errSecSuccess, let data = item as? Data else { return nil }
        let token = String(data: data, encoding: .utf8)?
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return (token?.isEmpty == false) ? token : nil
    }

    private static func saveToDataProtectionKeychain(_ token: String) throws {
        let data = Data(token.utf8)
        let base: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecUseDataProtectionKeychain as String: true
        ]
        SecItemDelete(base as CFDictionary)
        var add = base
        add[kSecValueData as String] = data
        add[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let status = SecItemAdd(add as CFDictionary, nil)
        guard status == errSecSuccess else {
            throw CoworkMLXKleeDownloadError.failed(L10n.huggingFaceTokenSaveFailed)
        }
    }
}

private final class Cache: @unchecked Sendable {
    private let lock = NSLock()
    private var loaded = false
    private var token: String?

    func peek() -> String?? {
        lock.lock()
        defer { lock.unlock() }
        return loaded ? .some(token) : .none
    }

    func store(_ token: String?) {
        lock.lock()
        defer { lock.unlock() }
        loaded = true
        self.token = token
    }
}
