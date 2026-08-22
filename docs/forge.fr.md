# Forge

[English](./forge.md) · [Français](./forge.fr.md)

Forge est la couche créative local-first de Citadel. Elle vit dans la même fenêtre principale que **Fortress** et **Keep**.

Créer des images, de la vidéo, du son et des récits avec l’IA locale. Le modèle derrière une tâche est remplaçable. Le projet survit aux changements de modèle.

## Local-first

- La génération par défaut reste sur l’appareil.
- Les téléchargements de modèles n’ont lieu que lorsque vous installez un modèle.
- Les médias source ne sont pas envoyés ailleurs, sauf si vous choisissez un fournisseur distant.
- L’interface distingue **Local**, **Runtime local externe** et **Distant / cloud**.

## Architecture runtime

Forge ne traite pas « MLX » comme un seul processus mlx-swift Citadel.

```
Forge → fournisseur de capacité → NativeSwiftMLXProvider | ManagedExternalMLXProvider
```

- **MLX Swift natif** — chemin mlx-swift in-process de Citadel (stills SDXL Turbo, LLM Citadel pour la planification Auteur).
- **MLX externe géré** — un helper isolé et versionné que Forge provisionne lui-même :
  - **mlx-serve** (Zig) pour LTX-2.5, MiniMax H3, MiniMax Music 3, ACE-Step 1.5
  - **Python géré** (python-build-standalone + venv) pour LTX-2.3 Distilled et le cœur neural de MuseTalk

Forge ne vous demande jamais `brew install python` ni `brew install ffmpeg` pour que Generate fonctionne. Le mux et l’export utilisent AVFoundation / VideoToolbox lorsque Citadel possède le fichier.

Fichiers installés n’équivalent pas à **Prêt**. États produit :

Connu → Non installé → Téléchargement → Installé → Runtime prêt → Compatible

ou Installé → Runtime indisponible, ou Matériel contraint.

Install reste disponible dès qu’un dépôt de poids public existe. La taille n’est pas une raison de masquer Install. Le bouton n’est désactivé que pour une incompatibilité réelle (pas Apple Silicon). Les packs lourds affichent un avertissement du type `~41 Go · Génération lourde · 48+ Go de mémoire unifiée recommandés`.

Le Gemma 3 12B utilisé par LTX-2.3 est l’**encodeur texte du pipeline**, pas le LLM de planification Auteur. Ils ne doivent pas partager un rôle produit.

## Modes

- **Studio** — génération manuelle image, vidéo, musique et voix/SFX.
- **Auteur** — transformer une chanson, un script ou une idée en un plan de plans inspectable, puis rendre plan par plan.
- **Édition** — retake, re-lipsync, recast, repeindre, étendre et éditions dirigées par le texte, sans détruire la source.
- **Bibliothèque** — projets et assets générés.
- **Modèles** — installer, vérifier, retirer, et voir Prêt vs installé vs runtime indisponible. Groupés en Vidéo, Image, Musique, Voix/SFX, Post-production vidéo (Lip Sync), Langage.
- **File d’attente** — tâches annulables, récupération après interruption au relancement.

## Familles de modèles

- **SDXL Turbo** — stills MLX Swift natif.
- **LTX-2.5** — cible LTX actuelle (`ddalcu/LTX-2.5-MLX-Serve-4bit`, autonome, ~36–39 Go, encodeur inclus). mlx-serve. Durée 1–4 s à 24/25 im/s (plafond 97 images).
- **LTX-2.3 Distilled** — repli compatible (`PocketAiHub/LTX-2.3-Distilled-MLX`, ~20,5 Go) plus un encodeur Gemma 3 12B 4 bits séparé (~8 Go) mis en file après LTX s’il manque.
- **H3** — packs MiniMax H3 complets, pas le dump transformeur-only PipeNetwork. Les variantes exposent FL2VA / Ref2VA, 4 bits / 8 bits, LoRA Turbo, taille disque, estimation mémoire, et avertissements matériel. Défaut : `ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit` (~41 Go).
- **MiniMax Music 3** — pack mlx-serve 8 bits ; paroles obligatoires.
- **ACE-Step 1.5** — mlx-serve Turbo 4 bits ; paroles optionnelles.
- **MuseTalk** — fournisseur optionnel **Re-lipsync**, pas un moteur Studio text-to-video. Modèles → Post-production vidéo → Lip Sync, et Édition → Re-lipsync. Chemin natif : AVAssetReader → ROI visage Vision → inférence MuseTalk MLX → collage Core Image → AVAssetWriter → mux audio.
- Les familles image sans adaptateur vérifié (FLUX, Qwen Image, Krea) proposent quand même Install si un dépôt public existe, et affichent **Runtime indisponible** jusqu’à ce qu’un adaptateur existe.

Consultez la licence de chaque modèle. Forge ne suppose pas les droits d’usage commercial.

## Ressources

Apple Silicon utilise la mémoire unifiée. `ForgeHardwareProfile` et `ForgeResourceCoordinator` n’admettent qu’une génération lourde à la fois, estiment le working set, et avertissent avant qu’une configuration dépasse probablement la mémoire disponible. Les tâches interrompues deviennent **Interrupted** au relancement — jamais affichées comme encore en cours.

## Auteur

Étapes Auteur : Intention → Analyse source → Traitement → Carte des scènes → Plan de plans → Préparation des références → Compilation des prompts → Revue storyboard → File de rendu → Passe continuité → Assemblage → Finitions.

Les clips musicaux traitent la chanson importée comme bande-son maître. Le timing des plans correspond aux plages audio source. Le mix par défaut conserve l’audio source intact.

## Post-production

Les éditions créent des assets dérivés. Le re-lipsync est explicite et optionnel. L’audio synchronisé natif d’un générateur est conservé sauf si vous demandez à le remplacer.
