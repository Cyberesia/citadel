import Foundation

extension L10n {
    static var forge: String { t("Forge", "Forge") }
    static var forgeBrand: String { t("Citadel Forge", "Citadel Forge") }
    static var openForge: String { t("Open Forge…", "Ouvrir Forge…") }
    static var forgeSubtitle: String {
        t("Create images, video, sound and stories with local AI.",
          "Créez images, vidéo, son et récits avec l’IA locale.")
    }
    static var forgeStudio: String { t("Studio", "Studio") }
    static var forgeAuteur: String { t("Auteur", "Auteur") }
    static var forgeEdit: String { t("Edit", "Édition") }
    static var forgeLibrary: String { t("Library", "Bibliothèque") }
    static var forgeModels: String { t("Models", "Modèles") }
    static var forgeQueue: String { t("Queue", "File d’attente") }
    static var forgeCreate: String { t("Create", "Créer") }
    static var forgeGenerate: String { t("Generate", "Générer") }
    static var forgeGenerating: String { t("Generating…", "Génération…") }
    static var forgeSecondsUnit: String { t("s", "s") }
    static var forgeFPSUnit: String { t("fps", "im/s") }
    static var forgeChooseFile: String { t("Choose…", "Choisir…") }
    static var forgeGenerateAnyway: String { t("Generate anyway", "Générer quand même") }
    static var forgeAddReference: String { t("Add Reference", "Ajouter une référence") }
    static var forgeInstallModel: String { t("Install Model", "Installer le modèle") }
    static var forgeReady: String { t("Ready", "Prêt") }
    static var forgeWaitingForResources: String { t("Waiting for Resources", "En attente de ressources") }
    static var forgeRelipsync: String { t("Re-lipsync", "Resynchroniser les lèvres") }
    static var forgeRecast: String { t("Recast", "Remplacer le personnage") }
    static var forgeRepaint: String { t("Repaint", "Repeindre") }
    static var forgeOutpaint: String { t("Outpaint", "Étendre l’image") }
    static var forgeRetake: String { t("Retake", "Refaire le plan") }
    static var forgeSourceSoundtrack: String { t("Source Soundtrack", "Bande-son source") }
    static var forgeKeepSourceAudio: String { t("Keep Source Audio", "Conserver l’audio source") }
    static var forgeGenerateSynchronizedAudio: String { t("Generate Synchronized Audio", "Générer l’audio synchronisé") }
    static var forgeOpenInEdit: String { t("Open in Edit", "Ouvrir dans Édition") }
    static var forgeEditAnything: String { t("Edit Anything", "Tout modifier") }
    static var forgeMore: String { t("More", "Plus") }
    static var forgeHelpTitle: String { t("Forge guide", "Guide Forge") }
    static var forgeHelpShort: String { t("Guide", "Guide") }
    static var forgeHelpSearch: String { t("Search help…", "Rechercher dans l’aide…") }
    static var forgeHelpPick: String { t("Choose a topic on the left.", "Choisissez un sujet à gauche.") }
    static var forgeHelpNoResults: String { t("No matching articles.", "Aucun article correspondant.") }
    static func forgeHelpForPage(_ page: String) -> String {
        t("For this page: \(page)", "Pour cette page : \(page)")
    }

    static var forgeEmptyStudio: String {
        t("Describe what you want to create, add references if needed, then choose a local model.",
          "Décrivez ce que vous voulez créer, ajoutez des références si besoin, puis choisissez un modèle local.")
    }
    static var forgeEmptyAuteur: String {
        t("Turn a song, script or idea into an editable sequence of shots.",
          "Transformez une chanson, un script ou une idée en une séquence de plans éditable.")
    }
    static var forgeEmptyLibrary: String {
        t("Your generated media and projects will appear here.",
          "Vos médias générés et projets apparaîtront ici.")
    }
    static var forgeEmptyModels: String {
        t("Install a compatible local model to start creating.",
          "Installez un modèle local compatible pour commencer à créer.")
    }
    static var forgeEmptyQueue: String {
        t("Generation jobs will appear here.",
          "Les tâches de génération apparaîtront ici.")
    }
    static var forgeNewProject: String { t("New Project", "Nouveau projet") }
    static var forgeOpenProject: String { t("Open Project", "Ouvrir le projet") }
    static var forgeRename: String { t("Rename", "Renommer") }
    static var forgeDuplicate: String { t("Duplicate", "Dupliquer") }
    static var forgeDelete: String { t("Delete", "Supprimer") }
    static var forgeDeleteConfirm: String {
        t("Delete this Forge project? Media files on disk will be removed.",
          "Supprimer ce projet Forge ? Les fichiers média sur disque seront retirés.")
    }
    static var forgeRecentProjects: String { t("Recent projects", "Projets récents") }
    static var forgeCurrentProject: String { t("Current project", "Projet actuel") }
    static var forgeSaveToProject: String { t("Save to Project", "Enregistrer dans le projet") }
    static var forgeAddToTimeline: String { t("Add to Timeline", "Ajouter à la timeline") }
    static var forgeGenerateVariation: String { t("Generate Variation", "Générer une variation") }
    static var forgeReveal: String { t("Reveal in Finder", "Afficher dans le Finder") }
    static var forgeCancel: String { t("Cancel", "Annuler") }
    static var forgeRetry: String { t("Retry", "Réessayer") }
    static var forgeResume: String { t("Resume", "Reprendre") }
    static var forgeRemove: String { t("Remove", "Retirer") }
    static var forgeVerify: String { t("Verify", "Vérifier") }
    static var forgeUpdate: String { t("Update", "Mettre à jour") }
    static var forgeCopyModelID: String { t("Copy model ID", "Copier l’identifiant") }
    static var forgeEnhancePrompt: String { t("Enhance Prompt", "Enrichir le prompt") }
    static var forgeOriginal: String { t("Original", "Original") }
    static var forgeEnhanced: String { t("Enhanced", "Enrichi") }
    static var forgePrompt: String { t("Prompt", "Prompt") }
    static var forgeNegativePrompt: String { t("Negative prompt", "Prompt négatif") }
    static var forgeAdvanced: String { t("Advanced", "Avancé") }
    static var forgeInspector: String { t("Inspector", "Inspecteur") }
    static var forgeParameters: String { t("Parameters", "Paramètres") }
    static var forgeSeed: String { t("Seed", "Graine") }
    static var forgeRandomize: String { t("Randomize", "Aléatoire") }
    static var forgeReuseSeed: String { t("Reuse Seed", "Réutiliser la graine") }
    static var forgeLocal: String { t("Local", "Local") }
    static var forgeExternalRuntime: String { t("External local runtime", "Runtime local externe") }
    static var forgeRemote: String { t("Remote / cloud", "Distant / cloud") }
    static var forgeReviewModelLicense: String { t("Review model license", "Consulter la licence du modèle") }
    static var forgeRuntimeUnavailable: String { t("Runtime unavailable", "Runtime indisponible") }
    static var forgeRuntimePendingAdapter: String {
        t("Runtime unavailable. Weights can still be installed; generation waits for a verified adapter.",
          "Runtime indisponible. Les poids peuvent être installés ; la génération attend un adaptateur vérifié.")
    }
    static var forgeManagedRuntimeMissing: String {
        t("Forge could not provision the managed MLX helper runtime for this model.",
          "Forge n’a pas pu provisionner le runtime MLX géré pour ce modèle.")
    }
    static var forgeSDXLTurboNotes: String {
        t("On-device MLX image generation via Citadel mlx-swift. Fast few-step stills; typical download is about 7 GB.",
          "Génération d’images MLX sur l’appareil via mlx-swift Citadel. Images rapides en quelques pas ; téléchargement d’environ 7 Go.")
    }
    static var forgeLTX25Notes: String {
        t("Current LTX target. Self-contained LTX-2.5 4-bit for mlx-serve (~36–39 GB, Gemma-4 encoder included). Managed Zig runtime, no Homebrew. 48 GB unified memory recommended.",
          "Cible LTX actuelle. LTX-2.5 4 bits autonome pour mlx-serve (~36–39 Go, encodeur Gemma-4 inclus). Runtime Zig géré, sans Homebrew. 48 Go de mémoire unifiée recommandés.")
    }
    static var forgeLTX23Notes: String {
        t("Compatible LTX fallback. Distilled 4-bit (~20.5 GB) plus a separate Gemma 3 12B 4-bit text encoder (~8 GB) for the LTX pipeline — not the Auteur planner. Managed Python MLX helper; no Homebrew or ffmpeg install steps.",
          "Variante LTX compatible. Distilled 4 bits (~20,5 Go) plus un encodeur texte Gemma 3 12B 4 bits séparé (~8 Go) pour le pipeline LTX — pas le planificateur Auteur. Helper Python MLX géré ; pas d’étapes Homebrew ni ffmpeg.")
    }
    static var forgeH3Notes: String {
        t("Self-contained MiniMax H3 packs (FL2VA / Ref2VA, 4-bit or 8-bit, Turbo LoRA on FL2VA). ~41 GB typical. Heavy generation; 48+ GB unified memory recommended. Install stays available on Apple Silicon.",
          "Packs MiniMax H3 autonomes (FL2VA / Ref2VA, 4 bits ou 8 bits, Turbo LoRA sur FL2VA). ~41 Go typiques. Génération lourde ; 48 Go et plus de mémoire unifiée recommandés. Install reste disponible sur Apple Silicon.")
    }
    static var forgeMuseTalkNotes: String {
        t("Optional Re-lipsync post-production. Not a text-to-video engine. MLX UNet + VAE + Whisper (~1.6 GB) with native Vision face tracking and AVFoundation paste-back.",
          "Post-production Re-lipsync optionnelle. Pas un moteur texte-vers-vidéo. UNet + VAE + Whisper MLX (~1,6 Go) avec suivi de visage Vision et collage AVFoundation natifs.")
    }
    static var forgeMusic3Notes: String {
        t("MiniMax Music 3 on mlx-serve. Lyrics required. 8-bit pack is about 13.5 GB; other MLX quants exist. 24 GB unified memory recommended.",
          "MiniMax Music 3 via mlx-serve. Paroles requises. Pack 8 bits d’environ 13,5 Go ; d’autres quantifications MLX existent. 24 Go de mémoire unifiée recommandés.")
    }
    static var forgeACEStepNotes: String {
        t("ACE-Step 1.5 XL Turbo on mlx-serve. Style prompt required; lyrics optional for vocals. About 4–5 GB for the 4-bit packs.",
          "ACE-Step 1.5 XL Turbo via mlx-serve. Prompt de style requis ; paroles optionnelles. Environ 4–5 Go pour les packs 4 bits.")
    }
    static var forgeCatalogVoice: String { t("Voice / SFX", "Voix / SFX") }
    static var forgeCatalogPostProduction: String { t("Video post-processing", "Post-production vidéo") }
    static var forgeLipSync: String { t("Lip Sync", "Synchronisation labiale") }
    static func forgeHeavyWorkloadWarning(_ name: String, _ summary: String) -> String {
        let extra = summary.isEmpty ? "" : " · \(summary)"
        return t(
            "\(name): heavy generation workload. 48+ GB unified memory recommended\(extra).",
            "\(name) : génération lourde. 48 Go et plus de mémoire unifiée recommandés\(extra)."
        )
    }
    static var forgeNoRunnableModels: String {
        t("No on-device MLX model is available for this mode yet.",
          "Aucun modèle MLX sur l’appareil n’est encore disponible pour ce mode.")
    }
    static var forgeRelipsyncOptionalProvider: String {
        t("Optional re-lipsync provider. Never runs automatically on generated video.",
          "Fournisseur optionnel de resynchronisation. Ne s’exécute jamais automatiquement.")
    }
    static var forgeRelipsyncNeedsAudio: String {
        t("Re-lipsync needs replacement dialogue audio.",
          "La resynchronisation nécessite un audio de dialogue de remplacement.")
    }
    static var forgeInstallNotInstalled: String { t("Not installed", "Non installé") }
    static var forgeInstallQueued: String { t("Queued", "En file") }
    static var forgeInstallDownloading: String { t("Downloading", "Téléchargement") }
    static var forgeInstallVerifying: String { t("Verifying", "Vérification") }
    static var forgeInstallUpdateAvailable: String { t("Update available", "Mise à jour disponible") }
    static var forgeInstallRemoving: String { t("Removing", "Suppression") }
    static var forgeInstallUnavailable: String { t("Unavailable", "Indisponible") }
    static var forgeInstallError: String { t("Error", "Erreur") }
    static var forgeUnsupported: String { t("Unsupported", "Non pris en charge") }
    static var forgeCompatExcellent: String { t("Excellent", "Excellent") }
    static var forgeCompatCompatible: String { t("Compatible", "Compatible") }
    static var forgeCompatConstrained: String { t("Constrained", "Contraint") }
    static var forgeEstimate: String { t("estimate", "estimation") }
    static var forgeModalityImage: String { t("Image", "Image") }
    static var forgeModalityVideo: String { t("Video", "Vidéo") }
    static var forgeModalityMusic: String { t("Music", "Musique") }
    static var forgeModalityVoice: String { t("Voice / SFX", "Voix / SFX") }
    static var forgeModalitySFX: String { t("Sound effects", "Effets sonores") }
    static var forgeModalityLanguage: String { t("Language", "Langage") }
    static var forgeModalityUnderstanding: String { t("Understanding", "Compréhension") }
    static var forgeProjectFreeform: String { t("Freeform", "Libre") }
    static var forgeProjectMusicVideo: String { t("Music Video", "Clip") }
    static var forgeProjectShortFilm: String { t("Short Film", "Court métrage") }
    static var forgeProjectImageCollection: String { t("Image Collection", "Collection d’images") }
    static var forgeProjectAudio: String { t("Audio Project", "Projet audio") }
    static var forgeAudioMixed: String { t("Mixed", "Mixé") }
    static var forgeAudioMuted: String { t("Muted", "Muet") }
    static var forgePresetEconomy: String { t("Economy", "Économie") }
    static var forgePresetBalanced: String { t("Balanced", "Équilibré") }
    static var forgePresetQuality: String { t("Quality", "Qualité") }
    static var forgeParamDuration: String { t("Duration", "Durée") }
    static var forgeParamFrameRate: String { t("Frame rate", "Cadence") }
    static var forgeParamSeed: String { t("Seed", "Graine") }
    static var forgeParamSteps: String { t("Steps", "Étapes") }
    static var forgeParamGuidance: String { t("Guidance", "Guidage") }
    static var forgeParamIntensity: String { t("Intensity", "Intensité") }
    static var forgeParamLanguage: String { t("Language", "Langue") }
    static var forgeParamSpeed: String { t("Speed", "Vitesse") }
    static var forgeParamInstrumental: String { t("Instrumental", "Instrumental") }
    static var forgeParamLyrics: String { t("Lyrics", "Paroles") }
    static var forgeStartFrame: String { t("Start Frame", "Image de départ") }
    static var forgeEndFrame: String { t("End Frame", "Image de fin") }
    static var forgeControlVideo: String { t("Control video", "Vidéo de contrôle") }
    static var forgeMask: String { t("Mask", "Masque") }
    static var forgeJobQueued: String { t("Queued", "En file") }
    static var forgeJobResolving: String { t("Resolving model", "Résolution du modèle") }
    static var forgeJobPreparing: String { t("Preparing", "Préparation") }
    static var forgeJobRunning: String { t("Generating", "Génération") }
    static var forgeJobPostProcessing: String { t("Post-processing", "Post-traitement") }
    static var forgeJobSaving: String { t("Saving", "Enregistrement") }
    static var forgeJobSucceeded: String { t("Succeeded", "Réussi") }
    static var forgeJobCancelled: String { t("Cancelled", "Annulé") }
    static var forgeJobFailed: String { t("Failed", "Échoué") }
    static var forgeJobInterrupted: String { t("Interrupted", "Interrompu") }
    static var forgeAuteurIntent: String { t("Intent", "Intention") }
    static var forgeAuteurSourceAnalysis: String { t("Source Analysis", "Analyse source") }
    static var forgeAuteurTreatment: String { t("Treatment", "Traitement") }
    static var forgeAuteurSceneMap: String { t("Scene Map", "Carte des scènes") }
    static var forgeAuteurShotPlan: String { t("Shot Plan", "Plan de découpage") }
    static var forgeAuteurReferences: String { t("Reference Preparation", "Préparation des références") }
    static var forgeAuteurPrompts: String { t("Prompt Compilation", "Compilation des prompts") }
    static var forgeAuteurStoryboard: String { t("Storyboard Review", "Revue du storyboard") }
    static var forgeAuteurRenderQueue: String { t("Render Queue", "File de rendu") }
    static var forgeAuteurContinuity: String { t("Continuity Pass", "Passe de continuité") }
    static var forgeAuteurAssembly: String { t("Assembly", "Assemblage") }
    static var forgeAuteurFinishing: String { t("Finishing", "Finition") }
    static var forgeLockShot: String { t("Lock shot", "Verrouiller le plan") }
    static var forgeUnlockShot: String { t("Unlock shot", "Déverrouiller le plan") }
    static var forgeRenderShot: String { t("Render this shot", "Rendre ce plan") }
    static var forgeRegenerateShot: String { t("Regenerate shot", "Régénérer le plan") }
    static var forgeSplitShot: String { t("Split", "Couper") }
    static var forgeImportSong: String { t("Import song", "Importer une chanson") }
    static var forgeAnalyzeAudio: String { t("Analyze audio", "Analyser l’audio") }
    static var forgePlanProduction: String { t("Create plan", "Créer le plan") }
    static var forgeRenderAll: String { t("Render unlocked shots", "Rendre les plans déverrouillés") }
    static var forgeAssemble: String { t("Assemble", "Assembler") }
    static var forgeExport: String { t("Export", "Exporter") }
    static var forgeReviewMode: String { t("Review mode", "Mode revue") }
    static var forgeAutomaticMode: String { t("Automatic mode", "Mode automatique") }
    static var forgeMemoryWarning: String {
        t("This configuration is likely to exceed available unified memory. Forge can switch to the lighter model variant and reduce resolution.",
          "Cette configuration risque de dépasser la mémoire unifiée disponible. Forge peut passer à une variante plus légère et réduire la résolution.")
    }
    static var forgeAdjust: String { t("Adjust", "Ajuster") }
    static var forgeKeepSettings: String { t("Keep Settings", "Conserver les réglages") }
    static var forgeSearch: String { t("Search", "Rechercher") }
    static var forgeFavorites: String { t("Favorites", "Favoris") }
    static var forgeDiagnostics: String { t("Diagnostics", "Diagnostic") }
    static var forgeSettings: String { t("Forge settings", "Réglages Forge") }
    static var forgeAutoMemory: String { t("Automatic memory optimization", "Optimisation automatique de la mémoire") }
    static var forgePreferredLLM: String { t("Preferred planner model", "Modèle de planification préféré") }
    static var forgeIdleUnload: String { t("Idle model unload (seconds)", "Déchargement des modèles inactifs (secondes)") }
    static var forgePlay: String { t("Play", "Lecture") }
    static var forgePause: String { t("Pause", "Pause") }
    static var forgeNoModelsInstalled: String {
        t("No media runtime is ready yet. Install a Citadel local LLM for Auteur planning, or use Studio once a native media adapter is available.",
          "Aucun runtime média n’est prêt. Installez un LLM local Citadel pour la planification Auteur, ou utilisez Studio dès qu’un adaptateur natif est disponible.")
    }
    static var forgeHistory: String { t("History", "Historique") }
    static var forgeReferences: String { t("References", "Références") }
    static var forgeSelectModel: String { t("Select model", "Choisir un modèle") }
    static var forgeInstalled: String { t("Installed", "Installé") }
    static var forgeCapabilities: String { t("Capabilities", "Capacités") }
    static var forgeRemoveCompleted: String { t("Remove completed", "Retirer les terminés") }
    static var forgeOpenResult: String { t("Open result", "Ouvrir le résultat") }
    static var forgeErrorDetails: String { t("Error details", "Détails de l’erreur") }
    static var forgeBrush: String { t("Brush", "Pinceau") }
    static var forgeSegment: String { t("Segment", "Segmenter") }
    static var forgeImportMask: String { t("Import mask", "Importer un masque") }
    static var forgeReplacementAudio: String { t("Replacement audio", "Audio de remplacement") }
    static var forgeSubject: String { t("Subject", "Sujet") }
    static var forgeRevert: String { t("Revert", "Revenir") }
    static var forgePreview: String { t("Preview", "Aperçu") }
    static var forgeVersion: String { t("Version", "Version") }
    static var forgeSelectedVersion: String { t("Selected version", "Version active") }
    static var forgeImportMedia: String { t("Import media", "Importer un média") }
    static var forgeUnsupportedFormat: String {
        t("This file type is not supported. Use common image, video or audio formats handled by macOS.",
          "Ce type de fichier n’est pas pris en charge. Utilisez des formats image, vidéo ou audio courants gérés par macOS.")
    }
    static var forgeRecoverInstallModel: String { t("Install the model from Models, then retry.", "Installez le modèle depuis Modèles, puis réessayez.") }
    static var forgeRecoverChooseAnotherModel: String { t("Choose a model whose runtime is ready.", "Choisissez un modèle dont le runtime est prêt.") }
    static var forgeRecoverLowerSettings: String { t("Lower resolution or pick Economy, then retry.", "Baissez la résolution ou choisissez Économie, puis réessayez.") }
    static var forgeRecoverRetry: String { t("Fix the issue, then retry.", "Corrigez le problème, puis réessayez.") }
    static func forgeErrorModelNotInstalled(_ name: String) -> String {
        t("\(name) is not installed.", "\(name) n’est pas installé.")
    }
    static func forgeErrorModelUnavailable(_ name: String) -> String {
        t("\(name) is unavailable.", "\(name) est indisponible.")
    }
    static func forgeErrorIncompatibleHardware(_ name: String) -> String {
        t("\(name) is not compatible with this Mac.", "\(name) n’est pas compatible avec ce Mac.")
    }
    static func forgeErrorInsufficientMemory(_ required: String, _ available: String) -> String {
        t("This model variant needs about \(required) of unified memory. About \(available) is currently measurable.",
          "Cette variante nécessite environ \(required) de mémoire unifiée. Environ \(available) est mesurable actuellement.")
    }
    static func forgeErrorCorruptedModel(_ name: String) -> String {
        t("\(name) looks incomplete or corrupted. Remove it and install again.",
          "\(name) semble incomplet ou corrompu. Retirez-le puis réinstallez.")
    }
    static var forgeDownloadFailed: String { t("Download failed", "Échec du téléchargement") }
    static var forgeRetryInstall: String { t("Retry Install", "Réessayer l’installation") }
    static func forgeErrorDownloadFailed(_ detail: String) -> String {
        t("Download failed: \(detail)", "Échec du téléchargement : \(detail)")
    }
    static func forgeErrorInferenceFailed(_ detail: String) -> String {
        t("Generation failed: \(detail)", "Échec de la génération : \(detail)")
    }
    static var forgeErrorCancelled: String { t("Cancelled.", "Annulé.") }
    static func forgeErrorInvalidInput(_ detail: String) -> String {
        t(detail, detail)
    }
    static func forgeErrorMediaDecode(_ detail: String) -> String {
        t("Could not read media: \(detail)", "Impossible de lire le média : \(detail)")
    }
    static func forgeErrorMediaEncode(_ detail: String) -> String {
        t("Could not write media: \(detail)", "Impossible d’écrire le média : \(detail)")
    }
    static func forgeErrorPersistence(_ detail: String) -> String {
        t("Could not save the project: \(detail)", "Impossible d’enregistrer le projet : \(detail)")
    }
    static func forgeErrorProviderUnavailable(_ name: String) -> String {
        t("\(name) is not available.", "\(name) n’est pas disponible.")
    }
    static func forgeErrorMalformedPlan(_ detail: String) -> String {
        t("Auteur could not use the planner output: \(detail)", "Auteur n’a pas pu utiliser la sortie du planificateur : \(detail)")
    }
    static func forgeErrorDiskSpace(_ required: String, _ available: String) -> String {
        t("Not enough disk space. Needs about \(required), about \(available) free.",
          "Pas assez d’espace disque. Environ \(required) requis, environ \(available) libre.")
    }
    static func forgeErrorUnsupportedTransition(_ from: String, _ to: String) -> String {
        t("Cannot move a job from \(from) to \(to).", "Impossible de passer une tâche de \(from) à \(to).")
    }
    static func forgeErrorRuntimeUnavailable(_ name: String) -> String {
        t("\(name) has no verified runtime on this Mac yet.", "\(name) n’a pas encore de runtime vérifié sur ce Mac.")
    }
    static func forgeErrorSchemaMigration(_ detail: String) -> String {
        t("Could not migrate this Forge project: \(detail)", "Impossible de migrer ce projet Forge : \(detail)")
    }
    static var forgeIdea: String { t("Idea", "Idée") }
    static var forgeTone: String { t("Tone", "Tonalité") }
    static var forgeVisualStyle: String { t("Visual style", "Style visuel") }
    static var forgeCharacters: String { t("Characters", "Personnages") }
    static var forgeLocations: String { t("Locations", "Lieux") }
    static var forgeDuration: String { t("Duration", "Durée") }
    static var forgeFilterAll: String { t("All", "Tous") }
    static var forgeFailedGenerations: String { t("Interrupted", "Interrompus") }
    static var forgeNoProject: String { t("No project selected", "Aucun projet sélectionné") }
    static var forgeCreateFirstProject: String { t("Create a project to start.", "Créez un projet pour commencer.") }
    static var forgeMemoryGB: String { t("Unified memory", "Mémoire unifiée") }
    static var forgeLicense: String { t("License", "Licence") }
    static var forgeSource: String { t("Source", "Source") }
    static var forgePrivacy: String { t("Privacy", "Confidentialité") }
    static var forgeOpenSource: String { t("Open source page", "Ouvrir la page source") }
    static var forgeOpenModels: String { t("Open Models", "Ouvrir Modèles") }
    static var forgeInstallNoPublicWeights: String {
        t("No public weight source is listed for this model yet.",
          "Aucune source publique de poids n’est encore indiquée pour ce modèle.")
    }
    static var forgeDiskSize: String { t("Disk size", "Taille disque") }
}
