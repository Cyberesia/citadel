# Changelog

All notable changes to Citadel are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/).

## [Unreleased]

### Fixed

- **French labels in Fortress** — a rule’s direction and a connection’s status are translated instead of showing the raw values (`outgoing`, `established`), in the inspector, the history and the rule detail.
- **Suspect title in French** — “L’app X n’est pas signée et contacte Y” reads correctly whatever the app’s name.
- **Map legend** — “1 active flow” / “1 flux actif” in the singular.
- **Rule suggestions** — “Autoriser” and “Refuser” stay on one line at every text size.
- **Tabs in a narrow window** — tab names are no longer cut off. When space runs short, the other sections, the guide and “More” shrink to their icon (with a tooltip) first.
- **Forge Studio in a narrow window** — the prompt controls wrap onto a second row, so the page and its inspector fit the window.
- **City names on the globe** — as large as on the flat map at any zoom level. They stay inside the map and never overlap each other, the controls or the legend.
- **Summary bar in Activity** — the bar, or its “Show status bar” button, has its own row under the panel instead of covering the map legend and the end of the lists.
- **Activity tab** — its icon is back.

## [0.1.5] - 2026-09-18

Keep **Ask** direct chat (Ollama + MLX) is reliable again: local models no longer spiral in fake “thinking”, answers render cleanly, **Stop** actually cancels the stream, and the thread stays pinned above the composer without duplicate first messages.

### Fixed

- **Ollama `think` mode** — enabled only for models that support it (Qwen3, DeepSeek-R1, `reasoning`, etc.); Gemma and other chat models no longer hit HTTP 400 or loop in self-talk.
- **Thinking dumped into the answer** — reasoning stays in the thinking card; the bubble gets a best-effort final quote/draft, not the full trace (`*Actually, I'll go with:* …`).
- **Stop during direct chat** — **Stop** in the composer cancels in-flight Ollama `/api/chat` streams (not only CoworkCore WebSocket turns).
- **Send while streaming** — you can keep typing, but **Send** / Return are disabled until the stream ends.
- **Flattened markdown** — normalizes glued list headings (`**1. Title****2. Title**`) and renders chat answers block-by-block.
- **Chat layout** — transcript is oldest → newest and **anchored to the bottom** above the composer (no messages stacking at the top).
- **Duplicate first message** — merge dedupes same-role/same-text when local UUID and server ID differ; CoworkCore/MLX paths no longer persist a premature local stamp that reorders on reload.
- **Qwen MLX** — implicit-thinking split no longer swallows the first assistant reply into the reasoning card.

## [0.1.4] - 2026-08-22

Citadel’s third product surface: **Forge** ships next to Fortress and Keep. KeepOS grows from Mission Control into control-room, research, and vertical pipelines. Hugging Face installs and Studio Generate are wired to real model limits.

### Added

- **Forge** — local-first studio in the same window as Fortress and Keep: Studio, Auteur, Edit, Library, Models, Queue, Guide. English and French in-app strings. See [docs/forge.md](docs/forge.md).
- **Forge runtimes** — native Swift MLX (SDXL Turbo stills, Auteur planner LLM) and managed external MLX (no Homebrew): **mlx-serve** for LTX-2.5 / H3 / MiniMax Music 3 / ACE-Step 1.5; **python-build-standalone** for LTX-2.3 Distilled and MuseTalk.
- **Video catalog** — **LTX-2.5** (`ddalcu/LTX-2.5-MLX-Serve-4bit`, encoder included) is the current target; **LTX-2.3 Distilled** remains the PocketAI fallback with a separate Gemma 3 12B text encoder (not the Auteur planner). H3 FL2VA / Ref2VA variants stay visible with Install, disk/memory estimates, and hardware warnings.
- **Audio & post** — MiniMax Music 3 (lyrics required), ACE-Step 1.5 (lyrics optional), MuseTalk **Re-lipsync** (Vision + AVFoundation; not a text-to-video engine).
- **Forge Studio** — duration and frame rate match what the selected model can run (LTX-2.5: 1–4 s at 24/25 fps). Start/end frame and control video are file pickers. Generate shows progress in Studio and surfaces errors instead of failing silently.
- **KeepOS control room** — agent profiles, verticals (research / video director), quality gates, doctor, ensemble routing, autonomous run inspector, and Agent Factory.

### Fixed

- **Hugging Face listing 404** — recursive tree walks no longer double nested paths; listing prefers the model siblings API. Token UI is not required for a public 404.
- **Hugging Face token** — stored for Citadel without login-keychain prompts on every SwiftUI render; gated packs still need license acceptance on the same Hugging Face account as the token.
- **Generate no-op** — memory warnings use a real alert with **Generate anyway**; jobs no longer vanish into an unseen Queue.

## [0.1.3] - 2026-08-08

- **Response streaming optimisation (Murmura-style)** — delta coalescing + typewriter; live markdown on the answer while it types (no raw `**markdown**` snap at the end); throttled UI updates instead of per-token redraws.
- **Live Ollama reasoning** — direct `/api/chat` stream with `think: true` so thinking appears immediately (no long blank wait).
- **Retractable thinking cards** — stream live, then auto-collapse (expandable); plain text for thinking so large models stay smooth.
- **GFM tables in chat** — bordered markdown tables in answers (not monospace/PDF-style columns).
- **Global tool-permission card** — Allow/Deny prompts stay visible across Keep tabs and Fortress; survive leaving the chat; optional “Open session” when the conversation is closed.
- **Collapsible Fortress status bar** — hide/show the bottom “Watching locally / Surveillance locale” bar so Activity summaries stay readable.
- **Richer agent activity status** — banner/header show the live tool, permission wait, reasoning, or assistant name (with roller + shimmer), not only “Agent working…”.
- **Cloud direct chat** — SOTA / BYOK models (e.g. Luna) can answer without ACP/MCP injection blocking the turn.
- **Clearer MLX → tools guidance** — banner/chips and copy point to Ollama or a cloud model that supports tools; “Switch model…” sheet.

### Fixed

- **Permission prompts missing on the first turn** — resync confirmation queue on tool calls; do not wipe pending confirmations when switching Keep tabs.
- **Allow/Deny after leaving chat** — responses resolve against the anchored conversation ID so tools are not stuck as “User denied”.
- **Reply vanishing mid-stream** — implicit-thinking / coalescer edge cases no longer swallow the answer after it appears.
- **Ollama model persistence** — last Ollama model (e.g. Qwen coding) stays selected instead of resetting to `latest`.
- **Direct-chat transcript** — streamed answers persist across reload instead of wiping.
- **Local dictation** — Apple Speech + mic recorder rewrite; mic turns red while recording / green when idle; phrases append instead of overwrite; clearer “click to dictate / click to transcribe”; main window restored after mic permission (no disappearing app).

## [0.1.2] - 2026-08-07

### Added

- **Workspace document search** — generic matching by filename, Finder/Spotlight content index (`kMDItemTextContent`), and local text extraction fallback (PDF, DOCX, PPTX, XLSX, CSV, etc.); no domain-specific keywords.
- **Update detection** — checks [Cyberesia/citadel](https://github.com/Cyberesia/citadel) releases on launch and in Settings; optional alert with direct DMG download link.
- **Model retention** — last Keep model/provider choice restored on relaunch (UserDefaults).

### Fixed

- **Aperçu (Preview) panel** — PDF/DOCX open from local workspace folders via on-disk read (no dependency on CoworkCore `read-buffer`); PDF viewer uses full panel height.
- **Document excerpt UI** — compact « N documents indexés — toucher pour développer » summary in chat history when many files were inlined.
- **Voice dictation** — `NSMicrophoneUsageDescription` and `NSSpeechRecognitionUsageDescription` in Info.plist; safer Apple Speech lifecycle (on-device availability check, main-thread buffers, no auto-stop race); clearer error when Keep is not running; CoworkCore STT fallback when on-device text is empty.
- **Cloud model errors** — provider-aware messages (no spurious Ollama advice when using OpenAI).

## [0.1.1] - 2026-08-06

### Fixed

- **Document attachments** — PDF/DOCX sent as proper `local` file refs; copied into workspace on send; preview panel (*Aperçu*) clarified.
- **Document indexing (chat-only models)** — PDF/DOCX text extracted on-device (Murmura-style) and inlined in the message, so models without tool support (e.g. DeepSeek R1) can answer about attached or workspace files.
- **Workspace file matching** — asking about a name auto-includes matching PDFs/DOCX from the workspace folder.
- **Document attachments UI** — excerpts render in collapsible indexed cards with think-tag shimmer (not raw text in the orange bubble); question stays in the orange bubble only.
- **Cloud model + MCP** — Cursor/Aisance-style MCP curation; cloud-first error messages (no spurious Ollama advice on OpenAI); auto-retry without MCP on failure.

## [0.1.0] - 2026-08-03

### Added

- Initial public release: Fortress firewall, Keep agents, Prism UI.
- Open-source README (EN/FR), documentation scaffold, and release guide.

[Unreleased]: https://github.com/Cyberesia/citadel/compare/v0.1.5...HEAD
[0.1.5]: https://github.com/Cyberesia/citadel/compare/v0.1.4...v0.1.5
[0.1.4]: https://github.com/Cyberesia/citadel/compare/v0.1.3...v0.1.4
[0.1.3]: https://github.com/Cyberesia/citadel/compare/v0.1.2...v0.1.3
[0.1.2]: https://github.com/Cyberesia/citadel/compare/v0.1.1...v0.1.2
[0.1.1]: https://github.com/Cyberesia/citadel/compare/v0.1.0...v0.1.1
[0.1.0]: https://github.com/Cyberesia/citadel/releases/tag/v0.1.0
