# ZeroCoolAICodingPipeline (v4)

Hybrid AI coding pipeline for **.NET 10+ (LTS)** applications (Shared RCL + Blazor Server + .NET MAUI Blazor Hybrid for Windows/WiX & Android) that pairs **frontier models** (**Gemini** and **Claude Sonnet 5.5 / Opus 5.5**, routed by slice type) with **local Ollama models** (`qwen2.5-coder:7b`, `qwen3:8b`, `qwen3.5:9b`, `deepseek-r1:8b`, `deepseek-coder-v2:16b`, `gemma4:e4b`, `llama3.1:8b`, `mistral:7b`, `phi4-mini`, `qwen2.5-coder:3b`, `qwen3.5:4b`, `gemma3:4b`, `nomic-embed-text`) in Antigravity / Visual Studio 2026.

**Priorities (in order):** **token usage first, quality second, speed last.**

It has **two tracks** (and routes models by slice type `Type: UI` vs `Type: Logic`):
- **Logic & Feature Track (Stages 1–6)** — Vertical-slice TDD with xUnit/bUnit, deterministic gates (`dotnet build -warnaserror`, `dotnet test`, zero-token CSS/token checks, and Playwright visual gate for UI slices), ordered local fallback chains + a **`retries-exhausted` Expert Fix tier** (`deepseek-r1:8b` / `deepseek-coder-v2:16b`) with RAM/VRAM preflight (`.ai/check-memory.ps1`), **local semantic retrieval** (`nomic-embed-text`), zero-token housekeeping (`CommitMsg` / `Summarize` via `phi4-mini`), and true multi-family diff review.
- **UI-Fidelity Track (Stages U0–U4, conditional)** — Activated **only** when you have an accessible live reference/example website to reverse-engineer (prompted automatically during initialization or Stage 1). Runs an automated visual & computed-style diff loop (Playwright + Stylelint + regression locking) at **zero frontier tokens** inside the loop, inheriting the v4 fallback chain automatically. If there is no reference website, all UI comparison tasks are automatically skipped and UI slices use standard `bUnit` TDD.

For full diagrams, "What changed in v4", routing tables, and context-budget mechanics, see [PIPELINE-FLOW.md](PIPELINE-FLOW.md).

---

## 1. One-Time Machine Prerequisites

Target local profile: **AMD Ryzen 7 7700, 16 GB RAM, NVIDIA RTX 4060 (8 GB VRAM)** (or equivalent).

1. **.NET 10+ SDK (LTS)** installed.
2. **Node.js 18+** installed *(only required when reverse-engineering a live reference website via the UI-fidelity tooling / Playwright visual gate)*.
3. **Ollama** running locally at `http://localhost:11434` with the pipeline models pulled:
   ```powershell
   # Primary stage & embedding models
   ollama pull qwen2.5-coder:7b       # Tests (8K), Implement (Logic 8K / UI 16K), UiImplement
   ollama pull qwen3:8b               # Primary local Fix (think:true, temp 0.6) & Pass-1 Review (think:false)
   ollama pull qwen3.5:9b             # Primary UiFix (think:false) & vision/review fallback
   ollama pull gemma4:e4b             # Review2 (2nd-family) & primary vision CropCheck
   ollama pull llama3.1:8b            # Review3 (optional 3rd-family opinion)
   ollama pull phi4-mini:latest       # Summarize & CommitMsg (fast 2.5 GB zero-token helper)
   ollama pull nomic-embed-text       # Local semantic retrieval & lesson dedup (.ai/embed-index.ps1)

   # Expert retries-exhausted & family-diverse fallbacks (also pulled by setup-ui.ps1 -PullFallbacks)
   ollama pull deepseek-r1:8b         # Expert Fix (retries-exhausted, think:true, temp 0.6)
   ollama pull deepseek-coder-v2:16b  # Expert Fix / UiFix MoE fallback (RAM-guarded) & ui-bakeoff
   ollama pull mistral:7b             # Review3 non-Qwen fallback & CommitMsg fallback
   ollama pull qwen2.5-coder:3b       # Ultra-low-VRAM floor fallback + IDE inline FIM autocomplete
   ollama pull qwen3.5:4b             # Summarize / CommitMsg / Review2 / CropCheck fallback
   ollama pull gemma3:4b              # CropCheck vision fallback
   ```
   > **Do NOT wire `qwen3-coder:30b` (Q4_K_M or Q2_K)** on a 16 GB RAM box — 30B builds require heavy RAM offloading or lose syntax precision at Q2_K. Revisit after a RAM upgrade to 32 GB.
   *(You can also let `.\.ai\ui\setup-ui.ps1 -PullModels` pull missing primary + embedding models, or `-PullFallbacks` to pull all fallback models too.)*
4. *(Recommended on 8 GB VRAM GPUs)* Enable Ollama Flash Attention & quantized KV cache so 8B–9B models stay 100% on GPU (and 16K UI contexts fit comfortably):
   ```powershell
   # Or pass -OllamaTuning to .ai\ui\setup-ui.ps1 inside any deployed repo, then restart the Ollama tray app
   [Environment]::SetEnvironmentVariable('OLLAMA_FLASH_ATTENTION', '1', 'User')
   [Environment]::SetEnvironmentVariable('OLLAMA_KV_CACHE_TYPE', 'q8_0', 'User')
   [Environment]::SetEnvironmentVariable('OLLAMA_MAX_LOADED_MODELS', '1', 'User')
   ```
5. *(Optional — Windows Desktop MSI packaging)* Accept the WiX Toolset v7 EULA once:
   ```powershell
   wix eula accept wix7
   ```

---

## 2. Initialize a New Repository (or Upgrade an Existing One)

### Brand-New Repository

```powershell
# 1. Create and initialize your target git repository
mkdir C:\_GIT\MyNewApp
cd C:\_GIT\MyNewApp
git init -b main

# 2. Deploy the ZeroCool pipeline templates from this repo
#    - Interactively asks if you have a live example/reference website URL to reverse-engineer,
#      checks HTTP reachability, and enables UI comparison ONLY if accessible.
#    - Non-interactive options: -ReferenceUrl "https://..." [-RunUiSetup]  OR  -NoReferenceSite
cd C:\_GIT\ZeroCoolAICodingPipeline
.\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyNewApp"

# 3. ONLY if you enabled a reference website above (skip for greenfield apps with no reference site):
cd C:\_GIT\MyNewApp
.\.ai\ui\setup-ui.ps1 -PullModels

# 4. (Optional) Install git pre-commit quality gate
#    -Ui runs verify-ui.ps1 when .razor/.css files are staged (auto-skipped when no reference site is enabled)
.\.ai\install-hooks.ps1 -Ui

# 5. Commit the initial pipeline scaffold
git add -A
git commit -m "chore: initialize ZeroCool AI Coding Pipeline v3"
```

### What `deploy-pipeline.ps1` Installs

| Path | Contents | Preserved on Re-deploy? |
| :--- | :--- | :--- |
| `AGENTS.md`, `Directory.Build.props`, `.editorconfig` | Agent routing, Roslyn analyzer baseline, C# code style | `Directory.Build.props` & `.editorconfig` preserved unless `-Force` |
| `.agents/rules/` | `csharp-standards.md`, `blazor-maui-ui.md`, `wix-maui-packaging.md` | Always updated |
| `.agents/skills/` | `pipeline-guide`, `feature-slice`, `style-extraction`, `visual-verify`, `ui-fix`, `ui-fidelity`, `css-debug-playbook`, `ui-reference-capture`, `escalation-brief`, `lessons-learned` | Always updated |
| `.ai/` | `constitution.md`, `lessons.md`, `models.json`, `golden-slice-example.md`, `run-stage.ps1`, `check-memory.ps1`, `embed-index.ps1`, `verify-slice.ps1`, `update-repo-map.ps1`, `install-hooks.ps1` | `constitution.md`, `lessons.md`, `models.json` preserved unless `-Force` |
| `.ai/slices/` | `slice-template.md`, `slice-ui-template.md` | Numbered slices (`slice-01.md`+) are **never** overwritten |
| `.ai/ui/` | `setup-ui.ps1`, `capture-reference.ps1`, `verify-ui.ps1`, `ui-loop.ps1`, `build-escalation.ps1`, `ui-bakeoff.ps1`, `ui.config.json`, `.stylelintrc.json` | `ui.config.json` & `.stylelintrc.json` preserved unless `-Force` |
| `.gitignore` | Appends ignore rules for transient `.ai/` reports (`last-error.txt`, `last-ui-diff.txt`, `last-visual-diff.txt`) & backups | Appended idempotently |

### Upgrading an Existing Repository

Re-run `deploy-pipeline.ps1` against the existing repo at any time to pull the latest rules, skills, and scripts without losing your custom configuration or slices:

```powershell
cd C:\_GIT\ZeroCoolAICodingPipeline
.\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyExistingApp" -UpdateModels
# -UpdateModels backs up your old .ai\models.json to .ai\models.json.bak and installs the v4 routing
# (expert retries-exhausted tier, per-model temperature, nomic-embed-text config, CommitMsg, upgraded CropCheck,
# non-Qwen Review3 fallback) while preserving constitution.md, ui.config.json, and slices.

cd C:\_GIT\MyExistingApp
.\.ai\ui\setup-ui.ps1   # installs/updates UI npm dependencies
```

---

## 3. Model Routing by Slice Type (v4)

Stage 2 tags every slice as `Type: UI` (touches `.razor`, `.razor.css`, `app.css`, or Astro-derived layout) or `Type: Logic` (everything else). `run-stage.ps1` and `verify-slice.ps1` read the tag automatically.

| Slice Type | Stage 1 (Req) | Stage 2 (Spec) | Stage 3 (Red) | Stage 4 (Green) | Stage 5 (Gate & Fix) | Stage 6 Pass-1 | Stage 6 Pass-2 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **UI** | Gemini (High) | Claude Opus 5.5 (High) | `qwen2.5-coder:7b` (`8K`) | Claude Sonnet 5.5 (High) *(or local `16K`)* | `verify-slice.ps1` (CSS + Playwright visual gate) + `qwen3.5:9b` (max 3*) | `qwen3:8b` (`16K`) + `Review2`/`3` | Claude Opus 5.5 (High) |
| **Logic** | Gemini (High/Med) | Gemini (High/Med) | `qwen2.5-coder:7b` (`8K`) | `qwen2.5-coder:7b` (`8K`) | `verify-slice.ps1` (build/test/CSS) + `qwen3:8b` (max 2) | `qwen3:8b` (`8K`) + `Review2`/`3` | Gemini (High/Med), risk-gated |

*\*UI retry cap of 3 applies only once the Playwright visual gate exists (captured reference + Playwright installed); otherwise the logic cap (2) applies. Claude and Gemini draw from separate Antigravity quota pools; Opus is reserved for architecture/audits while Sonnet handles UI implementation.*

---

## 4. Using the Pipeline — Track A: Logic & Feature Slices (Stages 1–6)

1. Open your target repository in Antigravity / Visual Studio 2026.
2. Start a chat with a frontier model (**Gemini High/Medium** for Logic; **Claude Opus 5.5 / Sonnet 5.5** for UI) and say:
   > **"Start the pipeline"** *(or **"Guide me through the next stage"** on later slices)*
3. Follow the `pipeline-guide` checkpoints (which also includes the **frontier degraded-mode ladder** and the **ledger escalation tripwire**):
   - **Stage 1 (Frontier)**: Asks 5–6 brief questions—including whether there is a live example/reference website to reverse-engineer—verifies reachability, and writes `.ai/requirements.md`. Approve before continuing.
   - **Stage 2 (Frontier)**: Reads `.ai/repo-map.md`, proposes a slice roadmap with `Type: UI | Logic`, runs `style-extraction` once before the first UI slice (creating `wwwroot/css/app.css` tokens + `.ai/ui/component-inventory.md`), and writes `.ai/slices/slice-XX.md` (`slice-01.md` is always the `.NET 10+` Walking Skeleton). Set `Status: Ready`.
   - **Stage 3 — Red Phase (Local `qwen2.5-coder:7b`, `num_ctx: 8192`)**:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Tests -SlicePath .ai\slices\slice-01.md `
       -AllowedPaths tests\MyApp.Tests\SmokeTests.cs -IncludeUiRules -Apply
     dotnet test   # confirm expected failure (Red)
     ```
     *(Pass `-DryRun` to preview token count, active fallback chain, and memory preflight before calling Ollama.)*
   - **Stage 4 — Green Phase (Logic: Local `qwen2.5-coder:7b` · UI: Claude Sonnet 5.5 High in chat)**:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Implement -SlicePath .ai\slices\slice-01.md `
       -TargetFiles tests\MyApp.Tests\SmokeTests.cs `
       -AllowedPaths src\MyApp.Shared.UI\Components\Home.razor,src\MyApp.Web\Program.cs `
       -IncludeUiRules -Apply
     ```
   - **Stage 5 — Deterministic Gate & Local Repair (`verify-slice.ps1` + local fallback chain)**:
     ```powershell
     .\.ai\verify-slice.ps1   # build -warnaserror -> dotnet test -> CSS checks -> Playwright visual gate (UI)
     ```
     - **Deterministic CSS checks** (zero tokens, before model review) enforce: no inline `style="..."` (`ZC1001`), no hard-coded hex colors (`ZC1002`), no hard-coded `px` spacing (`ZC1003`), every `var(--...)` defined in `app.css` (`ZC1004`), and no Bootstrap/Tailwind class names (`ZC1005`).
     - **Playwright visual gate** (zero tokens, UI slices with a captured reference): renders routes at mobile/tablet/desktop and writes numeric diff summary to `.ai\last-visual-diff.txt`.
     - If build/test/CSS is red, run local repair against `.ai\last-error.txt` (`qwen3:8b`, `think: true`, with automatic fallback chain):
       ```powershell
       .\.ai\run-stage.ps1 -Stage Fix -SlicePath .ai\slices\slice-01.md `
         -TargetFiles src\MyApp.Web\Program.cs -ErrorLog .ai\last-error.txt -Attempt 1 -Apply
       ```
     - If the visual gate is red, run the lean `ui-fix` repair path (`.ai\last-visual-diff.txt` + target `.razor.css` + `app.css` tokens only):
       ```powershell
       .\.ai\run-stage.ps1 -Stage UiFix -SlicePath .ai\slices\slice-03.md `
         -TargetFiles src\MyApp.Shared.UI\Components\Hero.razor.css `
         -VisualDiff .ai\last-visual-diff.txt -Attempt 1 -Apply
       ```
     - **Expert Retry & Escalation Cap**: When the normal local cap is reached (2 for Logic, 3 for UI with visual gate), `verify-slice.ps1` offers **one local Expert Fix attempt** (`-Attempt 3` Logic / `-Attempt 4` UI) routed via `"when": "retries-exhausted"` (`deepseek-r1:8b` → RAM-guarded `deepseek-coder-v2:16b` for `Fix`; `deepseek-coder-v2:16b` → `deepseek-r1:8b` for `UiFix`). If still red after that expert shot, stop local retries and escalate to a fresh frontier chat.
   - **Stage 6 — Two-Tier Quality Gate & Commit**:
     ```powershell
     git add <slice-files>

     # Pass-1 local multi-family review (UI slices automatically use num_ctx: 16384)
     .\.ai\run-stage.ps1 -Stage Review  -SlicePath .ai\slices\slice-01.md -IncludeUiRules  # qwen3:8b
     .\.ai\run-stage.ps1 -Stage Review2 -SlicePath .ai\slices\slice-01.md -IncludeUiRules  # gemma4:e4b
     .\.ai\run-stage.ps1 -Stage Review3 -SlicePath .ai\slices\slice-01.md -IncludeUiRules  # llama3.1:8b -> mistral:7b (optional 3rd family)

     # Optional zero-token Conventional Commit message via phi4-mini
     .\.ai\run-stage.ps1 -Stage CommitMsg -SlicePath .ai\slices\slice-01.md
     ```
     Complete Pass-2 audit on `git diff --staged` (**Claude Opus 5.5 High** for UI slices; **Gemini High/Medium** risk-gated for Logic slices). Mark `Status: Done`, commit, and refresh the repo map + local semantic index:
     ```powershell
     git commit -m "feat(slice-01): <summary>"
     .\.ai\update-repo-map.ps1
     ```
4. Start a **fresh frontier chat** before starting the next slice.

---

## 5. Using the Pipeline — Track B: UI-Fidelity Slices (Stages U0–U4)

> **Conditional Track**: These comparison tasks run **only** when an accessible reference website is configured (`"enabled": true` and a reachable `"referenceUrl"` in `.ai\ui\ui.config.json`). If your app has no reference website (or the site isn't accessible), skip Section 5 completely—the pipeline automatically uses Track A (`bUnit` + `blazor-maui-ui.md`) for UI components.

Use this track whenever you are matching layouts and styles against a **live production website** (for example, an Astro site where you only have the running site, not the source files).

### Step U0 — Configure & Capture the Production Reference *(once per project; 0 LLM tokens)*

1. Ensure `.ai\ui\ui.config.json` in your target repo has `"enabled": true`, your reachable `"referenceUrl"`, and your Blazor host command:
   ```json
   {
     "enabled": true,
     "referenceUrl": "https://your-production-site.example",
     "appUrl": "http://localhost:5099",
     "app": {
       "start": "dotnet run --project src/MyApp.Web --no-launch-profile --urls http://localhost:5099",
       "cwd": ".",
       "readyPath": "/",
       "timeoutSec": 180
     },
     "build": { "enabled": true, "target": "" }
   }
   ```
2. Capture the live site (screenshots, computed styles, element boxes, breakpoints, `:root` tokens, and self-hosted fonts):
   ```powershell
   .\.ai\ui\capture-reference.ps1 `
     -FontsOut src\MyApp.Shared.UI\wwwroot\fonts `
     -CssOut   src\MyApp.Shared.UI\wwwroot\css
   ```
   This populates `.ai\ui\reference\` including `outline.md` and copies `fonts.css` + `tokens.css` into your Shared RCL `wwwroot\css`.

### Step U1 — One-Time Style Extraction & Design-System Synthesis *(one T2 frontier call per project)*

Follow `.agents/skills/style-extraction/SKILL.md` once per app to produce and commit:
- `src/<App>.Shared.UI/wwwroot/css/app.css` (canonical `--color-*`, `--space-*`, `--radius-*`, type-scale tokens, reset, `@font-face`)
- `.ai/ui/component-inventory.md` (1 line per Astro component/page → Blazor equivalent, Grid/Flex structure, breakpoints)

### Step U2 — Author a UI Slice (`Type: UI`)

Copy `.ai\slices\slice-ui-template.md` to `.ai\slices\slice-XX.md` (with Claude Opus 5.5 High) and fill in `Route(s)`, `Scope blocks` (from `outline.md`), `Tokens to use`, and exact `Target Files`.

### Steps U3 & U4 — Run the Automated Local UI Loop *(0 frontier tokens)*

```powershell
.\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-03.md -Routes / -Scope 2
```

`ui-loop.ps1` calls `run-stage.ps1 -Stage UiFix -NonInteractive`, so it automatically inherits the v3 local fallback chain and RAM/VRAM preflight silently (logging every step to `.ai\ledger.csv`). On `PASS` (exit `0`) it locks elements in `.ai\ui\locked\locked.json`; on stall (exit `3`) it generates `.ai\escalation.md` + side-by-side crops (`.ai\ui\out\crops\*.png`).

### Step U5 — Escalate Only If Stalled, Then Review & Merge

- **If `ui-loop.ps1` exited `3` (stalled)**:
  1. *(Optional)* Run local vision triage on the crops before spending frontier tokens:
     ```powershell
     .\.ai\ui\build-escalation.ps1 -SlicePath .ai\slices\slice-03.md -Compress -CropCheck
     ```
  2. Open a **fresh T2 chat** (Claude Sonnet 5.5 High) and provide **only** `.ai\escalation.md` and the listed crop PNGs (never full-page screenshots or raw `site.css`).
  3. Apply the returned unified diff (`git apply`), re-run `.\.ai\ui\verify-ui.ps1`, and append the returned `LESSON:` line to `.ai\lessons.md`.
- **Once green**:
  ```powershell
  git switch main
  git merge --squash ui/slice-03
  .\.ai\run-stage.ps1 -Stage Review  -SlicePath .ai\slices\slice-03.md -IncludeUiRules
  .\.ai\run-stage.ps1 -Stage Review2 -SlicePath .ai\slices\slice-03.md -IncludeUiRules
  .\.ai\run-stage.ps1 -Stage Review3 -SlicePath .ai\slices\slice-03.md -IncludeUiRules  # optional 3rd family
  git commit -m "feat(slice-03): match hero section to reference"
  git branch -D ui/slice-03
  .\.ai\update-repo-map.ps1
  ```

---

## 6. Quality, Fallback & Optimization Utilities

| Command / File | Purpose |
| :--- | :--- |
| `.\.ai\verify-slice.ps1 [-CssChecksOnly] [-FormatCheck]` | Deterministic Stage 5 gate: build `-warnaserror` + `dotnet test` + CSS token/rule checks + Playwright visual gate (UI) |
| `.\.ai\check-memory.ps1 -Model <model> [-ReportOnly]` | Live Windows RAM (`Win32_OperatingSystem`) + VRAM (`nvidia-smi`) + Ollama `/api/ps` preflight with `[C]lose / [F]all back / [P]roceed` prompt |
| `.\.ai\embed-index.ps1 [-Mode Index\|Query\|SliceContext\|CheckLesson]` | Local semantic indexing & retrieval via `nomic-embed-text` (top-K Stage 2 `.ai\slice-context.md`, top-K `lessons.md` injection, duplicate-lesson check) |
| `.\.ai\ui\verify-ui.ps1 [-Routes /] [-Scope 2]` | Standalone UI visual gate (build + stylelint + computed-style/box/pixel diff + regression lock) |
| `.\.ai\ui\ui-bakeoff.ps1 -SlicePath ... [-Models ...]` | Compare local Ollama models on the same UI slice (`qwen2.5-coder:7b`, `qwen3:8b`, `qwen3.5:9b`, `deepseek-r1:8b`, `gemma4:e4b`, `deepseek-coder-v2:16b`); saves `.ai\ui\out\bakeoff.csv` |
| `.\.ai\run-stage.ps1 -Stage Summarize -InputFile <file>` | Summarize long logs or attempt histories locally with `phi4-mini:latest` (fallback `qwen3.5:4b`) |
| `.\.ai\run-stage.ps1 -Stage CommitMsg [-SlicePath ...]` | Draft a Conventional Commit message from `git diff --staged` locally with `phi4-mini:latest` (0 frontier tokens) |
| `.ai\models.json` | Per-stage routing, per-model `temperature`, `ui` `numCtx: 16384` overrides, `embedding` config, `retryCaps`, and ordered `fallbacks` (`when`, `needsRamGB`, `needsVramGB`) |
| `.ai\ledger.csv` | Auto-generated log of every local stage call, fallback attempt, and manual frontier degraded-mode switch |
| `.ai\lessons.md` | Compact cross-slice rules automatically injected into local prompts (keep under ~20 lines) |
| `.\.ai\install-hooks.ps1 [-Ui] [-Uninstall]` | Install/remove a git pre-commit hook enforcing `verify-slice.ps1` (and `verify-ui.ps1` when `-Ui` is set) |

### Verifying the Pipeline Itself (Built-In Local Fixture)

This repository includes a self-contained Astro-like reference site and deliberately broken app fixture in [tests/ui-fixture/README.md](tests/ui-fixture/README.md) so you can test the entire UI loop without touching a real app:

```powershell
.\tests\ui-fixture\setup-sandbox.ps1 -Path C:\temp\zc-e2e
cd C:\temp\zc-e2e
Start-Process node -ArgumentList 'fixture\serve.mjs','reference','4310'
.\.ai\ui\capture-reference.ps1
.\.ai\ui\verify-ui.ps1                                 # FAIL with planted CSS defects
.\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-01.md # local Ollama repairs them via v3 fallback chain
```
