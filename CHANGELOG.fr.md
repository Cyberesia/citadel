# Journal des modifications

Les changements notables de Citadel sont documentés ici.

Le format suit [Keep a Changelog](https://keepachangelog.com/fr/1.1.0/).  
Les versions **0.1.0–0.1.3** restent détaillées en anglais dans [CHANGELOG.md](./CHANGELOG.md).

## [Non publié]

### Corrigé

- **Libellés français dans Fortress** — le sens d’une règle et l’état d’une connexion sont traduits au lieu d’afficher la valeur brute (`outgoing`, `established`), dans l’inspecteur, l’historique et le détail d’une règle.
- **Titre d’un suspect** — « L’app X n’est pas signée et contacte Y » se lit bien quel que soit le nom de l’app.
- **Légende de la carte** — « 1 flux actif » au singulier.
- **Suggestions de règles** — « Autoriser » et « Refuser » tiennent sur une ligne à toutes les tailles de texte.
- **Onglets dans une fenêtre étroite** — leurs noms ne sont plus coupés. Quand la place manque, les autres sections, le guide et « Plus » se réduisent d’abord à leur icône (avec une infobulle).
- **Forge Studio dans une fenêtre étroite** — les commandes du prompt passent sur une deuxième ligne : la page et son inspecteur tiennent dans la fenêtre.
- **Noms de villes sur le globe** — aussi grands que sur la carte à plat, quel que soit le zoom. Ils restent dans la carte et ne se superposent plus, ni entre eux, ni avec les boutons ou la légende.
- **Barre de résumé d’Activité** — la barre, ou son bouton « Afficher la barre », a sa propre ligne sous le panneau au lieu de recouvrir la légende de la carte et la fin des listes.
- **Onglet Activité** — son icône est de retour.

## [0.1.5] - 2026-09-18

Le chat direct **Demander** (Ollama + MLX) est de nouveau fiable : les modèles locaux ne partent plus en boucle de faux « raisonnement », les réponses s’affichent correctement, **Arrêter** coupe vraiment le flux, et le fil reste collé au composer sans doublon sur le premier message.

### Corrigé

- **Mode `think` Ollama** — activé uniquement pour les modèles compatibles (Qwen3, DeepSeek-R1, `reasoning`, etc.) ; Gemma et les autres modèles chat n’envoient plus de HTTP 400 ni de monologue en boucle.
- **Raisonnement dans la bulle** — le thinking reste dans la carte dédiée ; la bulle reçoit une citation/brouillon final, pas la trace complète (`*Actually, I'll go with:* …`).
- **Arrêter en chat direct** — **Arrêter** dans le composer annule les flux Ollama `/api/chat` en cours (pas seulement les tours CoworkCore WebSocket).
- **Envoi pendant le stream** — vous pouvez continuer à taper, mais **Envoyer** / Entrée sont désactivés jusqu’à la fin du flux.
- **Markdown aplati** — normalisation des titres de liste collés (`**1. Titre****2. Titre**`) et rendu des réponses bloc par bloc.
- **Disposition du chat** — fil du plus ancien au plus récent, **ancré en bas** au-dessus du composer (plus de messages qui s’empilent en haut).
- **Doublon du premier message** — fusion qui ignore même rôle / même texte quand l’UUID local et l’ID serveur diffèrent ; les chemins CoworkCore/MLX ne persistent plus un tampon local prématuré qui réordonne au rechargement.
- **Qwen MLX** — la séparation « thinking implicite » n’avale plus la première réponse dans la carte Raisonnement.

## [0.1.4] - 2026-08-22

Troisième surface produit : **Forge** arrive à côté de Fortress et Keep. KeepOS passe du Mission Control à une salle de contrôle, la recherche et des pipelines verticaux. Les installs Hugging Face et Generate dans Studio suivent les limites réelles des modèles.

### Ajouté

- **Forge** — atelier local-first dans la même fenêtre que Fortress et Keep : Studio, Auteur, Édition, Bibliothèque, Modèles, File d’attente, Guide. Chaînes EN/FR dans l’app. Voir [docs/forge.fr.md](docs/forge.fr.md).
- **Runtimes Forge** — MLX Swift natif (stills SDXL Turbo, LLM de planification Auteur) et MLX externe géré (sans Homebrew) : **mlx-serve** pour LTX-2.5 / H3 / MiniMax Music 3 / ACE-Step 1.5 ; **python-build-standalone** pour LTX-2.3 Distilled et MuseTalk.
- **Catalogue vidéo** — **LTX-2.5** (`ddalcu/LTX-2.5-MLX-Serve-4bit`, encodeur inclus) est la cible actuelle ; **LTX-2.3 Distilled** reste le repli PocketAI avec un encodeur texte Gemma 3 12B séparé (pas le planificateur Auteur). Les variantes H3 FL2VA / Ref2VA restent visibles avec Install, estimations disque/mémoire et avertissements matériel.
- **Audio et post** — MiniMax Music 3 (paroles obligatoires), ACE-Step 1.5 (paroles optionnelles), MuseTalk **Re-lipsync** (Vision + AVFoundation ; ce n’est pas un moteur text-to-video).
- **Studio Forge** — durée et cadence correspondent à ce que le modèle peut réellement générer (LTX-2.5 : 1–4 s à 24/25 im/s). Image de départ / de fin et vidéo de contrôle sont des sélecteurs de fichiers. Generate affiche la progression dans Studio et montre les erreurs au lieu d’échouer en silence.
- **Salle de contrôle KeepOS** — profils d’agents, verticaux (recherche / réalisateur vidéo), portes qualité, doctor, routage d’ensemble, inspecteur de run autonome, et Agent Factory.

### Corrigé

- **404 Hugging Face** — le parcours d’arborescence ne double plus les chemins imbriqués ; la liste utilise l’API siblings. Un 404 public n’exige pas de jeton.
- **Jeton Hugging Face** — enregistré pour Citadel sans invite trousseau à chaque rendu SwiftUI ; les packs gated exigent toujours l’acceptation de licence sur le même compte que le jeton.
- **Generate inerte** — l’alerte mémoire est un vrai dialogue avec **Générer quand même** ; les tâches ne disparaissent plus dans une file invisible.

[Non publié]: https://github.com/Cyberesia/citadel/compare/v0.1.5...HEAD
[0.1.5]: https://github.com/Cyberesia/citadel/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/Cyberesia/citadel/compare/v0.1.3...v0.1.4
