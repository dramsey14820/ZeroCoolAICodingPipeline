# ZeroCool AI Coding Pipeline — End-to-End Flow (v4)

This document describes the complete workflow for building **.NET 10+ (LTS)** applications (Shared RCL + Blazor Server + .NET MAUI Blazor Hybrid for Windows/WiX & Android) using the **ZeroCool AI Coding Pipeline**.

**Priorities (in order):** **token usage first, quality second, speed last.**

The pipeline pairs **frontier models** (**Gemini** and **Claude Sonnet 5.5 / Opus 5.5**, routed by slice type so Claude's separate quota pool handles UI architecture, implementation, and audits without draining Gemini) with **local Ollama models** (`qwen2.5-coder:7b`, `qwen3:8b`, `qwen3.5:9b`, `deepseek-r1:8b`, `deepseek-coder-v2:16b`, `gemma4:e4b`, `llama3.1:8b`, `mistral:7b`, `phi4-mini`, `qwen2.5-coder:3b`, `qwen3.5:4b`, `gemma3:4b`, `nomic-embed-text`) for zero-cost TDD generation, deterministic gates, expert error patching, local semantic retrieval, UI-fidelity loops, and multi-family Pass-1 diff reviews.

---

## What Changed in v4

- **Activated the `retries-exhausted` Expert Fix tier (`deepseek-r1:8b` & `deepseek-coder-v2:16b`)**: When normal local retries finish (`Attempt > retryCap`), `verify-slice.ps1` and `run-stage.ps1` offer **one zero-frontier-token Expert Fix shot** — `deepseek-r1:8b` (`think: true`, `temp: 0.6`) → RAM-guarded `deepseek-coder-v2:16b` (`needsRamGB: 10`) on `Fix`, and `deepseek-coder-v2:16b` → `deepseek-r1:8b` on `UiFix` — before escalating to a frontier chat.
- **Per-candidate `temperature` in `.ai/models.json` & `run-stage.ps1`**: Thinking models (`qwen3:8b` `think: true`, `deepseek-r1:8b`) run at `temperature: 0.6` to avoid `<think>` repetition loops, while deterministic code/review/summary stages stay at `0.2`.
- **Local Semantic Retrieval & Lesson Deduplication (`nomic-embed-text` + `.ai/embed-index.ps1`)**: `update-repo-map.ps1` incrementally caches embeddings in `.ai/index.json` (zero frontier tokens). Unlocks focused `.ai/slice-context.md` for Stage 2 on growing repos, top-K relevant `lessons.md` injection in `run-stage.ps1` once `lessons.md` exceeds 1,500 chars, and automatic near-duplicate lesson checks (`-Mode CheckLesson`).
- **Faster zero-token utilities (`phi4-mini:latest`) + new `CommitMsg` stage**: Promoted `phi4-mini:latest` (2.5 GB, 128K ctx) to primary for `Summarize` and added `run-stage.ps1 -Stage CommitMsg` to draft Conventional Commit messages from `git diff --staged` at zero frontier tokens.
- **True non-Qwen `Review3` diversity (`mistral:7b`) + `qwen2.5-coder:3b` floor**: `Review3` (`llama3.1:8b`) now falls back to `mistral:7b` → `phi4-mini:latest` (never duplicating Qwen from `Review`), and `qwen2.5-coder:3b` provides an ultra-low-VRAM floor fallback on `Tests`/`Implement`/`UiImplement` (plus ideal local IDE FIM autocomplete).
- **Upgraded Vision `CropCheck` fallback chain (`gemma4:e4b` → `qwen3.5:9b` → `gemma3:4b` → `qwen3.5:4b`)**: `build-escalation.ps1 -CropCheck` now walks the full `models.json` `CropCheck` chain, using 7.5B–9B multimodal models first for sharper pre-escalation visual descriptions.
- **Synced preflight & bake-off**: Updated `.ai/check-memory.ps1` with profiles for every v4 model (including `gemma4:e4b` at 16K UI ctx) and added `deepseek-r1:8b` to `.ai/ui/ui-bakeoff.ps1`.

### Retained from v3

- **Slice-type model routing (`Type: UI` vs `Type: Logic`)**: Stage 2 tags every slice (`UI` if it touches `.razor`, `.razor.css`, `app.css`, or Astro-derived layout; `Logic` otherwise). UI slices route specs and Pass-2 audits to **Claude Opus 5.5 (High)** and implementation to **Claude Sonnet 5.5 (High)** (using Antigravity's separate Claude quota pool without routing everything to Opus); Logic slices keep **Gemini (High/Medium)** for specs/audits and local **`qwen2.5-coder:7b`** for Red/Green.
- **Stronger local Fix & Review + 16K UI context**: Swapped **`qwen3:8b`** into `Fix` (`think: true`) and `Review` (`think: false`), kept **`qwen2.5-coder:7b`** on `Tests` (`8192`), and raised `num_ctx` to **`16384`** for UI `Implement`, `UiImplement`, and `Review*` stages so UI rules + slice spec + target files don't crowd an 8K window.
- **Deterministic CSS & Playwright visual gates in `verify-slice.ps1` (zero tokens)**: Added five automated CSS checks (`ZC1001`–`ZC1005`: no inline `style`, no hard-coded hex/px spacing, all `var(--...)` defined in `app.css`, no Bootstrap/Tailwind classes) plus a Playwright visual gate for UI slices that writes numeric diffs to `.ai/last-visual-diff.txt` and feeds a lean `UiFix` prompt (diff + `.razor.css` + tokens only). Unlocks a **3-retry** local cap for UI slices once the visual gate exists.
- **Three new skills**: `style-extraction` (one-time Astro → `app.css` tokens + `component-inventory.md`), `visual-verify` (Playwright visual gate), and `ui-fix` (lean diff-driven CSS repair).
- **Ordered local fallback chains + RAM/VRAM preflight**: `.ai/models.json` declares per-stage `fallbacks` walked by `run-stage.ps1` (interactive `[Y/n]` on family/slower switches; silent under `-NonInteractive` / `ui-loop.ps1`), adds optional **`Review3`** (`llama3.1:8b`), optional **`CropCheck`** (`gemma3:4b`), and adds `deepseek-coder-v2:16b` to `ui-bakeoff.ps1` only. New **`.ai/check-memory.ps1`** checks live Windows RAM, `nvidia-smi` VRAM, and Ollama `/api/ps` before loading >8 GB models.
- **Frontier degraded-mode ladder & ledger tripwire**: Added explicit quota-fallback rules and a two-slice escalation tripwire to `pipeline-guide/SKILL.md`.

---

## Visual Pipeline Flow

```mermaid
flowchart TD
    S0["Stage 0: Deploy Pipeline\ndeploy-pipeline.ps1 -> Target Repo"] --> S1

    S1["Stage 1: Business Requirements Brief\nUI: Gemini High | Logic: Gemini High/Med\nOutput: .ai/requirements.md"] --> C1{"User Approves\nRequirements?"}
    C1 -- "Revise" --> S1
    C1 -- "Approved" --> S2

    S2["Stage 2: Vertical Slice Mini-Spec\nUI: Claude Opus 5.5 High (+ style-extraction once)\nLogic: Gemini High/Med\nTags Type: UI | Logic in slice-XX.md"] --> C2{"User Approves\nSlice Spec?"}
    C2 -- "Revise" --> S2
    C2 -- "Approved (Ready)" --> S3

    S3["Stage 3: Red Phase (Failing Tests)\nOllama qwen2.5-coder:7b (num_ctx: 8192)\n.ai/run-stage.ps1 -Stage Tests"] --> S4

    S4["Stage 4: Green Phase (Implement Slice)\nLogic: Ollama qwen2.5-coder:7b (8192)\nUI: Claude Sonnet 5.5 High (or local 16384)"] --> S5Gate

    S5Gate{"Stage 5: Deterministic Gate (verify-slice.ps1, 0 tokens)\n1. dotnet build -warnaserror + dotnet test\n2. CSS checks (no inline/hex/px/undef var/BS/TW)\n3. Playwright visual gate (UI w/ reference)"}
    S5Gate -- "Red: Logic <=2 / UI w/ visual gate <=3" --> S5Fix["Local Repair Patch (fallback chain)\nBuild/CSS: Fix (qwen3:8b think:true)\nVisual: UiFix (qwen3.5:9b, lean diff+css+tokens)"]
    S5Fix --> S5Gate
    S5Gate -- "Cap Reached" --> S5Esc["Escalate to Frontier (fresh chat)\nLogic: Gemini | UI: Claude Sonnet 5.5\n(Degraded-mode ladder if quota hit)"]
    S5Esc --> S5Gate

    S5Gate -- "100% Green" --> S6Stage["Stage Changes\ngit add <slice-files>"]
    S6Stage --> S6P1["Stage 6 Pass-1: Local Multi-Family Diff Review\nqwen3:8b (Review) + gemma4:e4b (Review2) + optional llama3.1:8b (Review3)\nUI slices auto-use num_ctx: 16384"]
    S6P1 -- "Issues Found" --> S4
    S6P1 -- "Pass-1 Clean" --> S6P2["Stage 6 Pass-2: Architectural & Security Audit\nUI: Claude Opus 5.5 High\nLogic: Gemini High/Med (risk-gated)"]
    S6P2 -- "Changes Requested" --> S4
    S6P2 -- "Approved" --> Commit["Commit Slice & Mark Status: Done\ngit commit + update-repo-map.ps1"]
    Commit -- "Next Slice" --> S2
```

---

## UI-Fidelity Track (slices with `Type: UI` — Conditional on an Accessible Reference Website)

> **Conditional**: UI comparison tasks (`setup-ui`, `capture-reference`, `verify-ui`, `ui-loop`) and the Playwright visual gate in `verify-slice.ps1` run **only** when an accessible reference/example website is configured (`"enabled": true` and a reachable `"referenceUrl"` in `.ai/ui/ui.config.json`, prompted automatically during `deploy-pipeline.ps1` or Stage 1). When no reference site exists (or it cannot be accessed), all UI comparison tasks are skipped and UI slices follow Stages 1–6 above (`bUnit` + `blazor-maui-ui.md`, with the logic retry cap of 2).

When active, UI slices that must match a **production reference site** can run either through the Stage 4–5 visual gate (`Claude Sonnet 5.5` + `verify-slice.ps1` + `ui-fix`) or through the fully automated, zero-frontier-token `ui-loop.ps1`:

```mermaid
flowchart TD
    U0["U0: Capture reference (script, 0 tokens)\n.ai/ui/capture-reference.ps1"] --> U1["U1: Style extraction (one T2 call)\nstyle-extraction skill -> app.css tokens + component-inventory.md"]
    U1 --> U2["U2: UI slice spec (Claude Opus 5.5 High)\nslice-ui-template.md (Type: UI, route, blocks, files, tokens)"]
    U2 --> Loop["U3/U4: .ai/ui/ui-loop.ps1 (local models, -NonInteractive, 0 frontier tokens)\nInherits models.json fallback chain + check-memory.ps1"]
    Loop --> Gate{"verify-ui.ps1\nbuild + stylelint + style/box/pixel diff\n+ regression lock"}
    Gate -- "score improved" --> Keep["Keep + git checkpoint\n(ui/slice branch)"]
    Gate -- "worse" --> Revert["Auto-revert snapshot,\nremember why"]
    Keep --> Loop
    Revert --> Loop
    Gate -- "PASS" --> Lock["Lock passing elements\nPass-1 review (Review + Review2 + optional Review3 at 16K)"]
    Gate -- "stalled / max iterations" --> Esc["Escalation packet (optional -CropCheck via gemma3:4b)\n.ai/escalation.md -> fresh T2 chat (Claude Sonnet 5.5),\ndiff-only answer + LESSON line"]
    Esc --> Gate
    Lock --> Commit["Pass-2 Claude Opus 5.5 audit -> Commit / squash, update lessons.md"]
```

- **Gate** report (`.ai/last-ui-diff.txt` / `.ai/last-visual-diff.txt`, ~70 lines): root-cause-first divergences with `expected` (reference) vs `actual` (app), cascade suppressed, per-viewport (mobile/tablet/desktop), pixel bands, hover/focus states, a11y/runtime advisory.
- **Loop** safety: works on branch `ui/<slice>`, the model may only write the slice's target files, passes `-NonInteractive` to `run-stage.ps1` so fallback chains walk silently and log to `.ai/ledger.csv`, snapshots/reverts regressions, stops after 3 non-improving attempts.
- **Frontier-token policy**: one T2 call for U1 (`style-extraction`), at most one T2 escalation per UI slice, one T1 per milestone; frontier models never read screenshots or raw CSS dumps.

---

## Hardware & Model Routing (v4)

- **Local Ollama Endpoint**: `http://localhost:11434` (AMD Ryzen 7 7700, 16 GB RAM, RTX 4060 8 GB VRAM)
- **Local Context Ceiling**: `num_ctx: 8192` default (`Tests` always stays `8192`); **`16384`** automatically for UI `Implement`, `UiImplement`, and `Review*` stages via `.ai/models.json` `ui` overrides (costs ~1–2 GB extra KV cache, fits 8 GB VRAM with Flash Attention + `q8_0` KV cache).
- **Thinking & Temperature flags**: `think: true` + `temperature: 0.6` for `Fix` (`qwen3:8b`) and expert `deepseek-r1:8b`; `think: false` + `temperature: 0.2` for `Review` (`qwen3:8b`), `UiFix` (`qwen3.5:9b`), `Review2` (`gemma4:e4b`); `think: null` + `temperature: 0.2` for `Summarize`/`CommitMsg` (`phi4-mini:latest`) and `Review3` (`llama3.1:8b` → `mistral:7b`).

### Routing by Slice Type

| Slice Type | Stage | Purpose | Model | Thinking Effort | Helper / Skill | Exit Gate |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **UI** | **1** | Business requirements + reference site check | **Gemini (High)** | High | `pipeline-guide` | `.ai/requirements.md` approved |
| **UI** | **2** | UI slice spec (`Type: UI`) + one-time `style-extraction` | **Claude Opus 5.5** | High | `pipeline-guide`, `style-extraction` | `.ai/slices/slice-XX.md` `Ready` |
| **UI** | **3** | Failing bUnit/xUnit tests (`num_ctx: 8192`) | **`qwen2.5-coder:7b`** (local) | n/a | `run-stage.ps1 -Stage Tests -Apply` | Tests fail as expected (Red) |
| **UI** | **4** | Implement `.razor` + `.razor.css` using tokens | **Claude Sonnet 5.5** *(or local `16384`)* | High | `pipeline-guide` *(or `ui-loop.ps1`)* | Target files implemented |
| **UI** | **5** | Deterministic build/test + CSS checks + visual gate & repair | **`qwen3.5:9b`** (max **3*** retries) | n/a | `verify-slice.ps1`, `visual-verify`, `ui-fix` | Build, tests, CSS checks, visual gate green |
| **UI** | **6 P1** | Local diff review (after CSS checks; `num_ctx: 16384`) | **`qwen3:8b`** + `gemma4:e4b` (+ optional `llama3.1:8b`) | n/a (`think: false`) | `run-stage.ps1 -Stage Review`/`Review2`/`Review3` | Pass-1 clean |
| **UI** | **6 P2** | Architectural, styling & security audit | **Claude Opus 5.5** | High | `pipeline-guide` | Approved → `git commit` |
| **Logic** | **1** | Business requirements | **Gemini (High/Medium)** | High design / Med routine | `pipeline-guide` | `.ai/requirements.md` approved |
| **Logic** | **2** | Vertical slice spec (`Type: Logic`) | **Gemini (High/Medium)** | High design / Med routine | `pipeline-guide` | `.ai/slices/slice-XX.md` `Ready` |
| **Logic** | **3** | Failing xUnit/NSubstitute tests (`num_ctx: 8192`) | **`qwen2.5-coder:7b`** (local) | n/a | `run-stage.ps1 -Stage Tests -Apply` | Tests fail as expected (Red) |
| **Logic** | **4** | Implement production code (`num_ctx: 8192`) | **`qwen2.5-coder:7b`** (local) | n/a | `run-stage.ps1 -Stage Implement -Apply` | Target files implemented |
| **Logic** | **5** | Build/test/CSS gate & local repair | **`qwen3:8b`** (`think: true`, max **2** retries) | n/a | `verify-slice.ps1`, `run-stage.ps1 -Stage Fix` | `dotnet build -warnaserror`, tests, CSS green |
| **Logic** | **6 P1** | Local diff review (`num_ctx: 8192`) | **`qwen3:8b`** + `gemma4:e4b` (+ optional `llama3.1:8b`) | n/a (`think: false`) | `run-stage.ps1 -Stage Review`/`Review2`/`Review3` | Pass-1 clean |
| **Logic** | **6 P2** | Architectural & security audit (risk-gated) | **Gemini (High/Medium)** | High | `pipeline-guide` | Approved (`Risk: High`) → `git commit` |
| **Aux** | **U0–Esc / House** | Reference capture, crop check, log summary, commit msg, semantic index, bake-off | CLI / **`gemma4:e4b`** / **`phi4-mini`** / **`nomic-embed-text`** / `deepseek-r1:8b` + `deepseek-coder-v2:16b` | n/a | `capture-reference.ps1`, `build-escalation.ps1 -CropCheck`, `Summarize`, `CommitMsg`, `embed-index.ps1`, `ui-bakeoff.ps1` | Artifacts / `.ai/index.json` / `.ai/ui/out/bakeoff.csv` |

*\*UI Stage 5 retry cap of 3 applies only once the Playwright visual gate exists; without it, UI slices use the logic cap of 2.*

---

## Local Fallback Chains & RAM/VRAM Preflight (`.ai/models.json` + `.ai/check-memory.ps1`)

Each local stage in `.ai/models.json` declares an ordered `fallbacks` list in **quality order** (smallest viable model last):
- **`when: "ollama-error"`** triggers fallback on Ollama unreachable, model not pulled, HTTP 429/500, timeout, or empty/inconclusive output. A build that is still red after a model answered stays under the Stage 5 retry cap.
- **Interactive vs `-NonInteractive`**: Interactive runs prompt `[Y/n]` (one line) before switching to a different model family or slower model; `-NonInteractive` (used by `ui-loop.ps1`) walks the chain silently and logs every attempt to `.ai/ledger.csv`. If all candidates fail, `run-stage.ps1` throws a clear "all models in the chain failed" error.
- **Memory preflight (`.ai/check-memory.ps1`)**: Runs before any candidate with `needsRamGB`/`needsVramGB` or >8 GB weights, reading live free RAM (`Win32_OperatingSystem`), live VRAM (`nvidia-smi`), and loaded models (`/api/ps`, accounting for `OLLAMA_MAX_LOADED_MODELS=1` eviction). When short on memory it prints the biggest RAM users and offers `[C]lose apps and retry`, `[F]all back`, or `[P]roceed anyway` (refused if free RAM < 2 GB; auto-`[F]` under `-NonInteractive`).

### Local Memory Budget Table (8 GB VRAM / 16 GB RAM)

| Model | Weights | KV at 8K ctx (est.) | Needs VRAM | Needs RAM if offloaded | Role |
| :--- | :--- | :--- | :--- | :--- | :--- |
| `nomic-embed-text:latest` | 0.3 GB | ~0.1 GB | ~0.5 GB | — | Local semantic index (`.ai/embed-index.ps1`), lesson dedup |
| `qwen2.5-coder:3b` | 1.9 GB | ~0.5 GB | ~2.5 GB | — | Ultra-low-VRAM floor fallback + IDE inline FIM autocomplete |
| `phi4-mini:latest` | 2.5 GB | ~0.5 GB | ~3.2 GB | — | Primary `Summarize` & `CommitMsg`, low-VRAM `Review2`/`3` fallback |
| `gemma3:4b` / `qwen3.5:4b` | ~3.4 GB | ~0.5 GB | ~4.0 GB | — | `CropCheck` / `Summarize` / `CommitMsg` fallbacks |
| `mistral:7b` | 4.4 GB | ~1.0 GB | ~5.5 GB | — | Non-Qwen `Review3` fallback, `CommitMsg` fallback |
| `qwen2.5-coder:7b` | 4.7 GB | ~1.0 GB | ~6.0 GB | — | Primary `Tests`, `Implement`, `UiImplement`, final `Fix` fallback |
| `llama3.1:8b` | 4.9 GB | ~1.0 GB | ~6.0 GB | — | Optional `Review3` third-family reviewer |
| `qwen3:8b` | 5.2 GB | ~1.0 GB | ~6.5 GB | — | Primary `Fix` (`think:true`, `temp:0.6`), primary `Review` (`think:false`) |
| `deepseek-r1:8b` | 5.2 GB | ~1.0 GB | ~6.5 GB | — | Expert `retries-exhausted` `Fix` (`think:true`, `temp:0.6`) & `UiFix` fallback |
| `gemma4:e4b` | 6.6 GB | ~1.0 GB | ~7.5 GB *(~8.5 GB @ 16K)* | — | Primary `Review2`, primary vision `CropCheck` |
| `qwen3.5:9b` | 6.6 GB | ~1.0 GB | ~7.5 GB | — | Primary `UiFix` (`think:false`), `CropCheck` & `Fix`/`Review` fallback |
| `deepseek-coder-v2:16b` | 8.9 GB | ~1.0 GB | ~8.0 GB | ~1–2 GB | RAM-guarded `retries-exhausted` Expert `UiFix`/`Fix` + `ui-bakeoff.ps1` |
| `qwen3-coder:30b` (**DO NOT WIRE**) | 11–19 GB | ~1.0 GB | 8.0 GB | ~4–12 GB | **Not wired** on 16 GB RAM (revisit at 32 GB RAM) |

---

## Deterministic Gates (Stage 5 — Zero Tokens)

`.\.ai\verify-slice.ps1` executes in order and stops at the first failure:

1. **Optional format check** (`-FormatCheck`): `dotnet format --verify-no-changes`
2. **Build**: `dotnet build -warnaserror`
3. **Tests**: `dotnet test`
4. **Deterministic CSS checks** (before any model review, on slice `.razor` / `.razor.css` files):
   - `ZC1001` — No inline `style="..."` attributes *(escape hatch: `zc-allow-inline-style` comment)*
   - `ZC1002` — No hard-coded hex colors (`#rgb`/`#rrggbb`) in `.razor.css`
   - `ZC1003` — No hard-coded `px` spacing (`margin`/`padding`/`gap`/`inset`/`border-radius`) in `.razor.css`
   - `ZC1004` — Every `var(--...)` referenced must be defined in `app.css` (or locally)
   - `ZC1005` — No Bootstrap or Tailwind utility class names
5. **Playwright visual gate** (UI slices when a reference capture + Playwright exist): renders the slice's routes at mobile / tablet / desktop against the Blazor Server host, diffs against the captured reference, and on mismatch writes numeric deltas to `.ai/last-visual-diff.txt` for the lean `ui-fix` repair path (`run-stage.ps1 -Stage UiFix -VisualDiff .ai\last-visual-diff.txt`).

---

## Frontier Degraded-Mode Ladder (Quota / Rate Limit)

Defined in `.agents/skills/pipeline-guide/SKILL.md`:
1. Announce the switch in one line (never silently downgrade).
2. Highest available step: `Gemini High` → `Gemini Medium` → `Claude Sonnet 5.5` → local `qwen3:8b` (`think: true`, reasoning substitute) → local `qwen3.5:9b` (`think: false`, code/UI substitute).
3. **High-risk work** (auth, SQL/data, new `I*Service` contracts, Stage 5 escalations) must **not** drop below Claude Sonnet without explicit user approval (offer to wait instead).
4. **Low-risk work** (slice specs, copy changes) may drop straight to local.
5. Log a manual row in `.ai/ledger.csv`. Before Stage 1 of any slice, check `.ai/ledger.csv`: if the last two slices ended in a frontier escalation, flag it and ask whether to continue or pause frontier use.

---

## Strict Local Context Budget (`num_ctx: 8192` / `16384` for UI Implement & Review)

To keep local inference accurate on 8 GB VRAM, `.ai/run-stage.ps1` enforces:

| Always Included (Minimal Payload) | Never Included |
| :--- | :--- |
| `.ai/constitution.md` (~500 tokens) + `.ai/lessons.md` (capped) | Full-repository dumps |
| Active `.ai/slices/slice-XX.md` *(omitted in lean `-VisualDiff` mode)* | Unrelated slices or historical diffs |
| `.agents/rules/blazor-maui-ui.md` *(only with `-IncludeUiRules`)* | `bin/`, `obj/`, lockfiles |
| `.agents/rules/wix-maui-packaging.md` *(only with `-IncludeWixRules`)* | Verbose MSBuild diagnostic logs |
| Explicit `-TargetFiles` for the slice | Unstaged or unrelated changes |
| Concise `-ErrorLog`, `.ai/last-visual-diff.txt`, `.ai/last-ui-diff.txt`, or `git diff --staged` | Full-page screenshots or raw `site.css` dumps |
| `app.css` / `tokens.css` token lines + `css-debug-playbook` *(UI stages; auto-dropped first if over budget)* | Unrelated UI routes or historical attempt logs |

Use `-DryRun` on `.ai/run-stage.ps1` to preview estimated input tokens, active fallback chain, and memory preflight before calling Ollama. Every call logs to `.ai/ledger.csv` (recording the actual model that ran and any `fallback-of:` / `expert-attempt:` note) and flags silent truncation (`exit 4`).

---

## Target Application Architecture Guardrails

Every slice generated by this pipeline enforces:
- **Runtime**: `.NET 10+` (LTS only), `<Nullable>enable</Nullable>`, `-warnaserror`, explicit `public class Program` with `static void Main(string[] args)` (**no top-level statements**).
- **Multi-Target UI**: Shared Razor Class Library (`*.Shared.UI`) hosted by **Blazor Server** (`*.Web`) and **.NET MAUI Blazor Hybrid** (`*.Maui` via `BlazorWebView` for Windows Desktop + Android). No MAUI XAML feature screens.
- **Styling**: Pure **CSS Grid** (2D layouts) and **CSS Flexbox** (1D alignment) with `.razor.css` isolation, canonical `app.css` design tokens, mobile-first. No inline styles, Bootstrap, or Tailwind.
- **Boundaries**: Razor components inject `I*Service` interfaces only—never direct DB or platform APIs.
- **Desktop Packaging**: Unpackaged Windows MAUI builds (`WindowsPackageType=None`) for **WiX v7** MSI installers (`.agents/rules/wix-maui-packaging.md`); no MSIX-only APIs; WebView2 and user data written to AppData.
