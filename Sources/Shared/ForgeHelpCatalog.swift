import Foundation

struct ForgeHelpArticle: Identifiable, Hashable, Sendable {
    let id: String
    let modes: [String]
    let title: [String: String]
    let body: [String: String]
    let keywords: [String]

    func resolvedTitle(locale: CitadelLocale = .current) -> String {
        title[locale.rawValue] ?? title["en"] ?? title.values.first ?? ""
    }

    func resolvedBody(locale: CitadelLocale = .current) -> String {
        body[locale.rawValue] ?? body["en"] ?? body.values.first ?? ""
    }

    func matches(_ query: String) -> Bool {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return true }
        let hay = ([resolvedTitle(), resolvedBody()] + keywords + Array(title.values) + Array(body.values))
            .joined(separator: " ")
            .lowercased()
        return q.split(whereSeparator: \.isWhitespace).allSatisfy { hay.contains($0) }
    }
}

enum ForgeHelpCatalog {
    static func articles(forModeRaw mode: String? = nil, query: String = "") -> [ForgeHelpArticle] {
        all.filter { article in
            let modeOK = mode == nil || article.modes.isEmpty || article.modes.contains(mode!)
            return modeOK && article.matches(query)
        }
    }

    static let all: [ForgeHelpArticle] = [
        ForgeHelpArticle(
            id: "forge-what",
            modes: ["studio", "auteur", "edit", "library", "models", "queue"],
            title: ["en": "What is Forge?", "fr": "Qu’est-ce que Forge ?"],
            body: [
                "en": "Forge is Citadel’s local-first creative environment. Install compatible models, generate stills, video and sound in Studio, or turn a song or idea into an inspectable shot plan with Auteur. Everything stays on your Mac unless you explicitly download a model or choose a remote provider.",
                "fr": "Forge est l’environnement créatif local de Citadel. Installez des modèles compatibles, générez images, vidéo et son dans Studio, ou transformez une chanson ou une idée en un plan de découpage inspectable avec Auteur. Tout reste sur votre Mac sauf téléchargement explicite ou fournisseur distant choisi."
            ],
            keywords: ["forge", "local", "studio", "auteur"]
        ),
        ForgeHelpArticle(
            id: "forge-studio",
            modes: ["studio"],
            title: ["en": "Studio", "fr": "Studio"],
            body: [
                "en": "Studio is manual generation. Switch Image, Video, Music or Voice, pick a local model, write a prompt, add references, then Generate. Results are saved into the current project with provenance (model, seed, parameters).",
                "fr": "Studio est la génération manuelle. Choisissez Image, Vidéo, Musique ou Voix, un modèle local, un prompt, des références, puis Générer. Les résultats sont enregistrés dans le projet avec leur provenance."
            ],
            keywords: ["studio", "prompt", "generate"]
        ),
        ForgeHelpArticle(
            id: "forge-auteur",
            modes: ["auteur"],
            title: ["en": "Auteur", "fr": "Auteur"],
            body: [
                "en": "Auteur turns a high-level idea or song into a treatment, scene map and timed shots. Review mode pauses before expensive renders. Music videos lock shot timing to the source soundtrack. You can lock shots, retake one clip, and assemble without stretching the master audio.",
                "fr": "Auteur transforme une idée ou une chanson en traitement, scènes et plans calés. Le mode revue s’arrête avant les rendus coûteux. Pour un clip, le timing des plans suit la bande-son source. Vous pouvez verrouiller, refaire un plan, et assembler sans étirer l’audio maître."
            ],
            keywords: ["auteur", "storyboard", "soundtrack"]
        ),
        ForgeHelpArticle(
            id: "forge-edit",
            modes: ["edit"],
            title: ["en": "Edit", "fr": "Édition"],
            body: [
                "en": "Edit is non-destructive. Retake, Re-lipsync, Recast, Repaint, Outpaint and Edit Anything create derived assets. Re-lipsync uses MuseTalk with native Vision face tracking and AVFoundation paste-back. It is explicit and optional; native synchronized generation is kept unless you ask otherwise.",
                "fr": "L’édition est non destructive. Retake, Re-lipsync, recast, repeindre, étendre et tout modifier créent des assets dérivés. Re-lipsync utilise MuseTalk avec suivi de visage Vision et collage AVFoundation. C’est explicite et optionnel."
            ],
            keywords: ["edit", "relipsync", "retake"]
        ),
        ForgeHelpArticle(
            id: "forge-models",
            modes: ["models"],
            title: ["en": "Models", "fr": "Modèles"],
            body: [
                "en": "Installed is not Ready. Ready means files are complete, a verified runtime exists, and the Mac is compatible. SDXL Turbo is native Swift MLX. LTX-2.5 is the current video target (mlx-serve). LTX-2.3 Distilled is a fallback. H3, Music 3, ACE-Step and MuseTalk Re-lipsync stay visible with Install, variants, and hardware warnings — never hidden because a pack is large. Review each model license before use.",
                "fr": "Installé n’est pas Prêt. Prêt exige des fichiers complets, un runtime vérifié et un Mac compatible. SDXL Turbo est du MLX Swift natif. LTX-2.5 est la cible vidéo actuelle (mlx-serve). LTX-2.3 Distilled est une variante de repli. H3, Music 3, ACE-Step et MuseTalk Re-lipsync restent visibles avec Install, variantes et avertissements matériel — jamais masqués parce qu’un pack est lourd. Consultez la licence de chaque modèle."
            ],
            keywords: ["models", "download", "runtime", "license"]
        ),
        ForgeHelpArticle(
            id: "forge-resources",
            modes: ["models", "queue", "studio"],
            title: ["en": "Memory and jobs", "fr": "Mémoire et tâches"],
            body: [
                "en": "Apple Silicon uses unified memory. Forge admits one heavyweight generation at a time, estimates working set, and can warn before overcommit. Interrupted jobs become Interrupted on relaunch — retry them; they are never shown as still running.",
                "fr": "Apple Silicon utilise une mémoire unifiée. Forge n’admet qu’une génération lourde à la fois et peut avertir avant un dépassement. Les tâches interrompues restent Interrompu au relancement — réessayez-les."
            ],
            keywords: ["memory", "queue", "unified"]
        )
    ]
}
