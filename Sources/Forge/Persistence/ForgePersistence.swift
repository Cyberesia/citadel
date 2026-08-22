import Foundation

enum ForgeStorage {
    static func rootDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Library/Application Support", isDirectory: true)
        return base.appendingPathComponent("Citadel/Forge", isDirectory: true)
    }

    static func projectsDirectory() -> URL {
        rootDirectory().appendingPathComponent("Projects", isDirectory: true)
    }

    static func projectDirectory(id: UUID) -> URL {
        projectsDirectory().appendingPathComponent(id.uuidString, isDirectory: true)
    }

    static func jobsFile() -> URL {
        rootDirectory().appendingPathComponent("Jobs/jobs.json")
    }

    static func workspaceFile() -> URL {
        rootDirectory().appendingPathComponent("workspace.json")
    }

    static func tempDirectory(jobID: UUID) -> URL {
        rootDirectory().appendingPathComponent("Temp/\(jobID.uuidString)", isDirectory: true)
    }

    static func ensureDirectory(_ url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}

enum ForgeAtomicFile {
    static func write(_ data: Data, to url: URL) throws {
        try ForgeStorage.ensureDirectory(url.deletingLastPathComponent())
        let temp = url.deletingLastPathComponent()
            .appendingPathComponent(".\(url.lastPathComponent).\(UUID().uuidString).tmp")
        try data.write(to: temp, options: .atomic)
        if FileManager.default.fileExists(atPath: url.path) {
            _ = try FileManager.default.replaceItemAt(url, withItemAt: temp)
        } else {
            try FileManager.default.moveItem(at: temp, to: url)
        }
    }
}

enum ForgeProjectSchema {
    static let current = ForgeProject.currentSchemaVersion

    static func migrate(data: Data) throws -> ForgeProject {
        let object = try JSONSerialization.jsonObject(with: data)
        guard var dict = object as? [String: Any] else {
            throw ForgeError.schemaMigrationFailed("Project is not an object")
        }
        var version = dict["schemaVersion"] as? Int ?? 0
        var extras: [String: String] = [:]
        if let existing = dict["extras"] as? [String: String] {
            extras = existing
        }
        if version == 0 {
            extras["migratedFromMissingSchema"] = "true"
            dict["schemaVersion"] = 1
            version = 1
        }
        if version > current {
            throw ForgeError.schemaMigrationFailed("Unsupported schema version \(version)")
        }
        dict["extras"] = extras
        let migrated = try JSONSerialization.data(withJSONObject: dict)
        func decode(_ strategy: JSONDecoder.DateDecodingStrategy) throws -> ForgeProject {
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = strategy
            var project = try decoder.decode(ForgeProject.self, from: migrated)
            project.schemaVersion = current
            project.extras = extras
            return project
        }
        if let project = try? decode(.iso8601) {
            return project
        }
        do {
            return try decode(.secondsSince1970)
        } catch {
            throw ForgeError.schemaMigrationFailed(error.localizedDescription)
        }
    }
}

actor ForgeProjectStore {
    private let root: URL
    private var cache: [UUID: ForgeProject] = [:]

    init(root: URL = ForgeStorage.projectsDirectory()) {
        self.root = root
    }

    private func projectFolder(id: UUID) -> URL {
        root.appendingPathComponent(id.uuidString, isDirectory: true)
    }

    func loadAll() throws -> [ForgeProject] {
        try ForgeStorage.ensureDirectory(root)
        let fm = FileManager.default
        let contents = (try? fm.contentsOfDirectory(at: root, includingPropertiesForKeys: nil)) ?? []
        var projects: [ForgeProject] = []
        for dir in contents where dir.hasDirectoryPath {
            let manifest = dir.appendingPathComponent("project.json")
            guard fm.fileExists(atPath: manifest.path) else { continue }
            do {
                let project = try loadManifest(at: manifest)
                cache[project.id] = project
                projects.append(project)
            } catch {
                ForgeLog.error(ForgeLog.forge, "Failed to load project at \(dir.path): \(error.localizedDescription)")
            }
        }
        return projects.sorted { $0.modifiedAt > $1.modifiedAt }
    }

    func load(id: UUID) throws -> ForgeProject {
        if let cached = cache[id] { return cached }
        let manifest = projectFolder(id: id).appendingPathComponent("project.json")
        let project = try loadManifest(at: manifest)
        cache[id] = project
        return project
    }

    func save(_ project: ForgeProject) throws {
        var stored = project
        stored.modifiedAt = Date()
        stored.schemaVersion = ForgeProject.currentSchemaVersion
        let folder = projectFolder(id: stored.id)
        try ForgeStorage.ensureDirectory(folder)
        try ForgeStorage.ensureDirectory(folder.appendingPathComponent("Assets", isDirectory: true))
        try ForgeStorage.ensureDirectory(folder.appendingPathComponent("Derived", isDirectory: true))
        try ForgeStorage.ensureDirectory(folder.appendingPathComponent("Renders", isDirectory: true))
        try ForgeStorage.ensureDirectory(folder.appendingPathComponent("Thumbnails", isDirectory: true))
        try ForgeStorage.ensureDirectory(folder.appendingPathComponent("Masks", isDirectory: true))
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601
        let data = try encoder.encode(stored)
        try ForgeAtomicFile.write(data, to: folder.appendingPathComponent("project.json"))
        cache[stored.id] = stored
    }

    func delete(id: UUID) throws {
        let folder = projectFolder(id: id)
        if FileManager.default.fileExists(atPath: folder.path) {
            try FileManager.default.removeItem(at: folder)
        }
        cache.removeValue(forKey: id)
    }

    func duplicate(_ project: ForgeProject, name: String) throws -> ForgeProject {
        var copy = project
        copy.id = UUID()
        copy.name = name
        copy.createdAt = Date()
        copy.modifiedAt = Date()
        try save(copy)
        return copy
    }

    func fileURL(for asset: ForgeAsset, in project: ForgeProject) -> URL? {
        if let relative = asset.relativePath {
            return projectFolder(id: project.id).appendingPathComponent(relative)
        }
        if let bookmark = asset.bookmarkData {
            var stale = false
            return try? URL(
                resolvingBookmarkData: bookmark,
                options: [.withSecurityScope],
                relativeTo: nil,
                bookmarkDataIsStale: &stale
            )
        }
        return nil
    }

    private func loadManifest(at url: URL) throws -> ForgeProject {
        let data = try Data(contentsOf: url)
        return try ForgeProjectSchema.migrate(data: data)
    }
}

actor ForgeWorkspaceStore {
    private let url: URL
    private var workspace: ForgeWorkspace

    init(url: URL = ForgeStorage.workspaceFile()) {
        self.url = url
        self.workspace = ForgeWorkspace()
    }

    func load() -> ForgeWorkspace {
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode(ForgeWorkspace.self, from: data)
        else {
            return workspace
        }
        workspace = decoded
        return workspace
    }

    func save(_ workspace: ForgeWorkspace) throws {
        self.workspace = workspace
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try ForgeAtomicFile.write(try encoder.encode(workspace), to: url)
    }

    func current() -> ForgeWorkspace { workspace }
}
