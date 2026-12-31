# BenchTest AI — Repro Packs

Raw evidence for every long-form test on the [BenchTest AI](https://www.youtube.com/@BenchTestAIYT) YouTube channel.
If a number appears in a video, the prompt, the raw model output, and the scoring rule behind it are in this repo.
Don't trust the video — rerun it.

## Layout

One folder per video:

| Folder | Contents |
|---|---|
| `video-005/` | prompts, outputs, rubric, `reproduce.sh` |
| `video-006/` | prompts, outputs, rubric, `run.json` |
| `video-007/` | prompts, `run.json` |
| `video-008/` | `raw/` per-model JSON (prompts + outputs verbatim), `run.json`, scoring notes |

Each folder's README states the environment (hardware, runtime, quantization), the exact parameters,
and how to rerun. Tests are single-attempt, zero-retry unless stated otherwise.

## Ground rules

- Raw outputs are verbatim copies of what the models returned — failures included, nothing cleaned up.
- Local file paths in raw JSON are replaced with repo-relative names; nothing else is edited.
- API fee for local runs: $0 (hardware already owned; electricity excluded).
