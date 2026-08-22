import Foundation

enum CoworkMLXKleeHuggingFaceAPI {
    private static let requiredExtensions: Set<String> = [
        ".safetensors", ".json", ".txt", ".py", ".jinja", ".model", ".tiktoken",
    ]

    private static let requiredFileNames: Set<String> = [
        "config.json", "tokenizer.json", "tokenizer_config.json",
        "preprocessor_config.json", "processor_config.json",
        "video_preprocessor_config.json", "vocab.json", "merges.txt",
        "special_tokens_map.json", "generation_config.json",
        "chat_template.json", "added_tokens.json", "tokenizer.model",
    ]

    private static let excludedPatterns: [String] = [
        "README.md", ".gitattributes", ".gitignore",
        "original/", "onnx/", "flax_model", "tf_model", "pytorch_model",
        "model.bin", "consolidated",
    ]

    static func resolvedEndpoint() -> String {
        if let endpoint = ProcessInfo.processInfo.environment["HF_ENDPOINT"], !endpoint.isEmpty {
            return endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        }
        return "https://huggingface.co"
    }

    static func encodedRepoPath(_ modelID: String) -> String {
        modelID.split(separator: "/").map {
            $0.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? String($0)
        }.joined(separator: "/")
    }

    static func fetchFileList(modelID: String) async throws -> [CoworkMLXKleeHFFileEntry] {
        let repo = encodedRepoPath(modelID)
        if let siblings = try await fetchSiblings(repoPath: repo, modelID: modelID) {
            return siblings
        }
        return try await fetchTreeRecursive(repoPath: repo, modelID: modelID)
    }

    private static func fetchSiblings(repoPath: String, modelID: String) async throws -> [CoworkMLXKleeHFFileEntry]? {
        let urlString = "\(resolvedEndpoint())/api/models/\(repoPath)"
        let (data, http) = try await get(urlString)
        if http.statusCode == 404 { return nil }
        guard http.statusCode == 200 else {
            throw CoworkMLXKleeDownloadError.failed(
                "Hugging Face API returned HTTP \(http.statusCode) for \(modelID) (\(urlString))"
            )
        }
        let info = try JSONDecoder().decode(HFModelInfo.self, from: data)
        let files = (info.siblings ?? []).map {
            CoworkMLXKleeHFFileEntry(type: "file", path: $0.rfilename, size: $0.size)
        }
        return files.isEmpty ? nil : files
    }

    private static func fetchTreeRecursive(repoPath: String, modelID: String) async throws -> [CoworkMLXKleeHFFileEntry] {
        let urlString = "\(resolvedEndpoint())/api/models/\(repoPath)/tree/main?recursive=1"
        let (data, http) = try await get(urlString)
        guard http.statusCode == 200 else {
            throw CoworkMLXKleeDownloadError.failed(
                "Hugging Face API returned HTTP \(http.statusCode) for \(modelID) (\(urlString))"
            )
        }
        let entries = try JSONDecoder().decode([CoworkMLXKleeHFFileEntry].self, from: data)
        return entries.filter { $0.type == "file" }
    }

    private static func get(_ urlString: String) async throws -> (Data, HTTPURLResponse) {
        guard let url = URL(string: urlString) else {
            throw CoworkMLXKleeDownloadError.failed("Invalid Hugging Face API URL: \(urlString)")
        }
        var request = URLRequest(url: url)
        request.timeoutInterval = 30
        request.setValue("Citadel", forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        CoworkHuggingFaceTokenStore.applyAuthorization(to: &request)
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw CoworkMLXKleeDownloadError.failed("Invalid Hugging Face API response")
        }
        return (data, http)
    }

    static func filterFiles(_ files: [CoworkMLXKleeHFFileEntry]) -> [CoworkMLXKleeHFFileEntry] {
        files.filter { file in
            let name = (file.path as NSString).lastPathComponent
            let lower = file.path.lowercased()
            if name == "readme.md" || name == "license" || name == "license.md" || name == ".gitattributes" {
                return false
            }
            if excludedPatterns.contains(where: { lower.contains($0.lowercased()) }) {
                return false
            }
            if requiredFileNames.contains(name) { return true }
            return requiredExtensions.contains { name.hasSuffix($0) }
        }
    }
}

private struct HFModelInfo: Decodable {
    struct Sibling: Decodable {
        let rfilename: String
        let size: Int64?
    }

    let siblings: [Sibling]?
}
