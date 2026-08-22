# Forge

[English](./forge.md) · [Français](./forge.fr.md)

Forge is Citadel’s local-first creative layer. It lives in the same main window as **Fortress** and **Keep**.

Create images, video, sound and stories with local AI. The model behind a task is replaceable. The project survives model changes.

## Local-first

- Default generation stays on-device.
- Model downloads happen only when you install a model.
- Source media is not uploaded unless you choose a remote provider.
- The UI labels **Local**, **External local runtime**, and **Remote / cloud** separately.

## Runtime architecture

Forge does not treat “MLX” as a single Citadel mlx-swift process.

```
Forge → capability provider → NativeSwiftMLXProvider | ManagedExternalMLXProvider
```

- **Native Swift MLX** — Citadel’s in-process mlx-swift path (SDXL Turbo stills, Citadel LLMs for Auteur planning).
- **Managed external MLX** — an isolated, versioned helper that Forge provisions itself:
  - **mlx-serve** (Zig) for LTX-2.5, MiniMax H3, MiniMax Music 3, ACE-Step 1.5
  - **managed Python** (python-build-standalone + venv) for LTX-2.3 Distilled and MuseTalk’s neural core

Forge never asks you to `brew install python` or `brew install ffmpeg` to make Generate work. Mux and export use AVFoundation / VideoToolbox when Citadel owns the file.

Installed files are not the same as **Ready**. Product states:

Known → Not installed → Downloading → Installed → Runtime ready → Compatible

or Installed → Runtime unavailable, or Hardware constrained.

Install stays available whenever a public weight repo exists. Size is not a reason to hide Install. The button is disabled only for a true incompatibility (not Apple Silicon). Heavy packs show a warning such as `~41 GB · Heavy generation · 48+ GB unified memory recommended`.

Gemma 3 12B used by LTX-2.3 is the **pipeline text encoder**, not the Auteur planning LLM. They must not share a product role.

## Modes

- **Studio** — manual image, video, music and voice/SFX generation.
- **Auteur** — turn a song, script or idea into an inspectable shot plan, then render per shot.
- **Edit** — non-destructive retake, re-lipsync, recast, repaint, outpaint and text-directed edits.
- **Library** — projects and generated assets.
- **Models** — install, verify, remove, and see Ready vs installed vs runtime unavailable. Grouped as Video, Image, Music, Voice/SFX, Video post-processing (Lip Sync), Language.
- **Queue** — cancellable jobs with interrupted recovery after relaunch.

## Model families

- **SDXL Turbo** — native Swift MLX stills.
- **LTX-2.5** — current LTX video target (`ddalcu/LTX-2.5-MLX-Serve-4bit`, self-contained, ~36–39 GB, encoder included). mlx-serve.
- **LTX-2.3 Distilled** — compatible fallback (`PocketAiHub/LTX-2.3-Distilled-MLX`, ~20.5 GB) plus a separate Gemma 3 12B 4-bit encoder (~8 GB) queued after LTX if missing.
- **H3** — MiniMax H3 complete packs, not the transformer-only PipeNetwork dump. Variants expose FL2VA / Ref2VA, 4-bit / 8-bit, Turbo LoRA, disk size, memory estimate, and hardware warnings. Default: `ddalcu/MiniMax-H3-FL2VA-MLX-Serve-4bit` (~41 GB).
- **MiniMax Music 3** — mlx-serve 8-bit pack; lyrics required.
- **ACE-Step 1.5** — mlx-serve Turbo 4-bit; lyrics optional.
- **MuseTalk** — optional **Re-lipsync** provider, not a Studio text-to-video engine. Models → Video post-processing → Lip Sync, and Edit → Re-lipsync. Native path: AVAssetReader → Vision face ROI → MuseTalk MLX inference → Core Image paste-back → AVAssetWriter → audio mux.
- Image families without a verified adapter (FLUX, Qwen Image, Krea) still offer Install when a public repo exists, and show **Runtime unavailable** until an adapter exists.

Review each model license. Forge does not guess commercial-use rights.

## Resources

Apple Silicon uses unified memory. `ForgeHardwareProfile` and `ForgeResourceCoordinator` admit one heavyweight generation at a time, estimate working set, and warn before a configuration is likely to exceed available memory. Interrupted in-flight jobs become **Interrupted** on relaunch — never shown as still running.

## Auteur

Auteur stages: Intent → Source Analysis → Treatment → Scene Map → Shot Plan → Reference Preparation → Prompt Compilation → Storyboard Review → Render Queue → Continuity Pass → Assembly → Finishing.

Music videos treat the imported song as the master soundtrack. Shot timing maps to exact source-audio ranges. Default mix keeps the pristine source audio.

## Post-production

Edits create derived assets. Re-lipsync is explicit and optional. Native synchronized audio from a generator is kept unless you ask to replace it.
