# AI models

Every model here allows **commercial use**. Weights are downloaded from their original repositories and checked
against the sha256 pinned in [`AI/Models/catalog.json`](../AI/Models/catalog.json). The catalog has a disk budget
(`budget_gb`, 50 GB by default) that `manage-models` will not go over without `--allow-over-budget`.

```bash
creative-studio manage-models list            # tier, size, license, installed?
creative-studio manage-models install <id...>
creative-studio manage-models verify
```

## ComfyUI models (catalog)

| id | Tier | Use | Size | Source | License |
|---|---|---|---|---|---|
| `z-image-turbo` | essential | text → image in 8 steps | 12.2 GB | Comfy-Org/Z-Image-Turbo (Tongyi-MAI) | Apache-2.0 |
| `flux2-klein-4b` | essential | image editing with references, text → image | 4.4 GB (+ shared encoder) | black-forest-labs/FLUX.2-klein-4b-fp8, Comfy-Org | Apache-2.0 |
| `birefnet` | essential | background removal → PNG with alpha | 0.4 GB | Comfy-Org/BiRefNet | MIT |
| `sdxl-base` | optional | text → image, largest ControlNet/LoRA ecosystem | 6.9 GB | Stability AI | CreativeML OpenRAIL++-M |
| `z-image-turbo-bf16` | optional | Z-Image at full precision | larger | Comfy-Org | Apache-2.0 |
| `wan22-ti2v-5b` | optional | text/image → 720p video, ~5 s | — | Wan-AI / Comfy-Org | Apache-2.0 |
| `wan22-i2v-14b`, `wan22-lightx2v-i2v` | experimental | high-quality image → video | 28.6 GB | Wan-AI, lightx2v | Apache-2.0 |

Measured on an RTX 5070 (12 GB): text → image 1344×768 in 5 s (14 s including model load), a 1024² edit in 8 s,
background removal in about 1 s per image. VRAM with the models loaded: ~9.8 GB.

## Transcription and audio (downloaded on first use)

| Model | Use | Size | License |
|---|---|---|---|
| faster-whisper large-v3 (Systran) | transcription | 2.9 GB | MIT |
| wav2vec2 alignment model for your language (WhisperX `--align`) | word timings | ~1–2.5 GB | usually Apache-2.0: check the model card |
| HTDemucs (Meta) | voice / background separation | 81 MB | MIT |

They live in `~/.cache/huggingface/hub` and count toward the budget in `manage-models status`.

## Left out on purpose

| Model | Why |
|---|---|
| FLUX.1 dev, FLUX.2 klein 9B | non-commercial license |
| FLUX.3 klein | "Kommunity" license: free only under a revenue cap, and access needs sign-up |
| InsightFace (and nodes that need it) | non-commercial license; `creative-studio diag` warns if it shows up |
| LivePortrait | tried for animating a still character: lips and hair deform on anything but tiny motions |
| Wan 2.2 14B as a default | does not fit in 12 GB without heavy offloading; slow |
| pyannote 3.x diarization | needs a Hugging Face token and accepting terms |
