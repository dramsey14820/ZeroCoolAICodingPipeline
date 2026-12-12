# ZeroCoolAICodingPipeline

Hybrid AI coding pipeline for **.NET 10+ (LTS)** applications (Shared RCL + Blazor Server + .NET MAUI Blazor Hybrid for Windows/WiX & Android) that pairs **frontier models** (Gemini / Claude) with **local Ollama models** (`qwen2.5-coder:7b`, `qwen3.5:9b`, `gemma4:e4b`, `qwen3.5:4b`) in Antigravity / Visual Studio 2026 to maximize code quality while keeping frontier token spend minimal.

It has **two tracks**:
- **Logic & Feature Track (Stages 1–6)** — Vertical-slice TDD with xUnit/bUnit, `dotnet build -warnaserror`, local repair, and two-family diff review.
- **UI-Fidelity Track (Stages U0–U4, conditional)** — Activated **only** when you have an accessible live reference/example website to reverse-engineer (prompted automatically during initialization or Stage 1). Runs an automated visual & computed-style diff loop (Playwright + Stylelint + regression locking) at **zero frontier tokens** inside the loop. If there is no reference website, all UI comparison tasks are automatically skipped and UI slices use standard `bUnit` TDD.

For full diagrams, stage details, and context-budget mechanics, see [PIPELINE-FLOW.md](PIPELINE-FLOW.md).

---

## 1. One-Time Machine Prerequisites

1. **.NET 10+ SDK (LTS)** installed.
2. **Node.js 18+** installed *(only required when reverse-engineering a live reference website via the UI-fidelity tooling)*.
3. **Ollama** running locally at `http://localhost:11434` with the pipeline models pulled:
   ```powershell
   ollama pull qwen2.5-coder:7b   # Tests, Implement, UiImplement
   ollama pull qwen3.5:9b         # Fix, UiFix, Review (Pass-1)
   ollama pull gemma4:e4b         # Review2 (second-family opinion)
   ollama pull qwen3.5:4b         # Summarize (cheap log/attempt helper)
   ```
   *(You can also let `.\.ai\ui\setup-ui.ps1 -PullModels` pull any missing models automatically.)*
4. *(Recommended on 8 GB VRAM GPUs)* Enable Ollama Flash Attention & quantized KV cache so 9B models stay 100% on GPU:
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
git commit -m "chore: initialize ZeroCool AI Coding Pipeline"
```

### What `deploy-pipeline.ps1` Installs

| Path | Contents | Preserved on Re-deploy? |
| :--- | :--- | :--- |
| `AGENTS.md`, `Directory.Build.props`, `.editorconfig` | Agent routing, Roslyn analyzer baseline, C# code style | `Directory.Build.props` & `.editorconfig` preserved unless `-Force` |
| `.agents/rules/` | `csharp-standards.md`, `blazor-maui-ui.md`, `wix-maui-packaging.md` | Always updated |
| `.agents/skills/` | `pipeline-guide`, `feature-slice`, `ui-fidelity`, `css-debug-playbook`, `ui-reference-capture`, `escalation-brief`, `lessons-learned` | Always updated |
| `.ai/` | `constitution.md`, `lessons.md`, `models.json`, `golden-slice-example.md`, `run-stage.ps1`, `verify-slice.ps1`, `update-repo-map.ps1`, `install-hooks.ps1` | `constitution.md`, `lessons.md`, `models.json` preserved unless `-Force` |
| `.ai/slices/` | `slice-template.md`, `slice-ui-template.md` | Numbered slices (`slice-01.md`+) are **never** overwritten |
| `.ai/ui/` | `setup-ui.ps1`, `capture-reference.ps1`, `verify-ui.ps1`, `ui-loop.ps1`, `build-escalation.ps1`, `ui-bakeoff.ps1`, `ui.config.json`, `.stylelintrc.json` | `ui.config.json` & `.stylelintrc.json` preserved unless `-Force` |
| `.gitignore` | Appends ignore rules for transient `.ai/` reports & backups | Appended once (idempotent) |

### Upgrading an Existing Repository

Re-run `deploy-pipeline.ps1` against the existing repo at any time to pull the latest rules, skills, and scripts without losing your custom configuration or slices:

```powershell
cd C:\_GIT\ZeroCoolAICodingPipeline
.\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyExistingApp"

cd C:\_GIT\MyExistingApp
.\.ai\ui\setup-ui.ps1   # installs/updates UI npm dependencies
```

---

## 3. Using the Pipeline — Track A: Logic & Feature Slices (Stages 1–6)

1. Open your target repository in Antigravity / Visual Studio 2026.
2. Start a chat with a mid-tier frontier model (**T2**, e.g. Gemini Medium / Claude Sonnet) and say:
   > **"Start the pipeline"** *(or **"Guide me through the next stage"** on later slices)*
3. Follow the `pipeline-guide` checkpoints:
   - **Stage 1 (Frontier)**: Asks 5–6 brief questions—including whether there is a live example/reference website to reverse-engineer (if not already set during `deploy-pipeline.ps1`), verifies the URL is reachable before enabling UI comparison, and writes `.ai/requirements.md`. Approve before continuing.
   - **Stage 2 (Frontier)**: Reads `.ai/repo-map.md`, proposes a slice roadmap, and writes `.ai/slices/slice-XX.md` (`slice-01.md` is always the `.NET 10+` Walking Skeleton). Set `Status: Ready`.
   - **Stage 3 — Red Phase (Local `qwen2.5-coder:7b`)**:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Tests -SlicePath .ai\slices\slice-01.md `
       -AllowedPaths tests\MyApp.Tests\SmokeTests.cs -IncludeUiRules -Apply
     dotnet test   # confirm expected failure (Red)
     ```
     *(Pass `-Apply` so `run-stage.ps1` writes directly to allowed paths and doesn't dump full code back into frontier chat context. Add `-IncludeWixRules` for WiX/Windows packaging slices, or `-DryRun` to preview token count first.)*
   - **Stage 4 — Green Phase (Local `qwen2.5-coder:7b`)**:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Implement -SlicePath .ai\slices\slice-01.md `
       -TargetFiles tests\MyApp.Tests\SmokeTests.cs `
       -AllowedPaths src\MyApp.Shared.UI\Components\Home.razor,src\MyApp.Web\Program.cs `
       -IncludeUiRules -Apply
     ```
   - **Stage 5 — Deterministic Gate & Local Repair (`verify-slice.ps1` + `qwen3.5:9b`)**:
     ```powershell
     .\.ai\verify-slice.ps1   # add -FormatCheck to enforce .editorconfig
     ```
     If red, run up to **2 local repair attempts** against the concise `.ai\last-error.txt`:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Fix -SlicePath .ai\slices\slice-01.md `
       -TargetFiles src\MyApp.Web\Program.cs -ErrorLog .ai\last-error.txt -Apply
     .\.ai\verify-slice.ps1
     ```
     If still red after 2 local attempts, stop retrying locally and escalate in a **fresh frontier chat** with `.ai\last-error.txt` and `git diff`.
   - **Stage 6 — Two-Tier Quality Gate & Commit**:
     ```powershell
     git add <slice-files>

     # Pass-1 local review (qwen3.5:9b) + optional second-family opinion (gemma4:e4b)
     .\.ai\run-stage.ps1 -Stage Review  -SlicePath .ai\slices\slice-01.md -IncludeUiRules
     .\.ai\run-stage.ps1 -Stage Review2 -SlicePath .ai\slices\slice-01.md -IncludeUiRules
     ```
     For `Risk: High` slices (or any Stage 5 escalation), complete Pass-2 review with a frontier model on `git diff --staged`. Then mark `Status: Done`, commit, and refresh the repo map:
     ```powershell
     git commit -m "feat(slice-01): <summary>"
     .\.ai\update-repo-map.ps1
     ```
4. Start a **fresh frontier chat** before starting the next slice.

---

## 4. Using the Pipeline — Track B: UI-Fidelity Slices (Stages U0–U4)

> **Conditional Track**: These comparison tasks run **only** when an accessible reference website is configured (`"enabled": true` and a reachable `"referenceUrl"` in `.ai\ui\ui.config.json`). If your app has no reference website (or the site isn't accessible), skip Section 4 completely—the pipeline automatically uses Track A (`bUnit` + `blazor-maui-ui.md`) for UI components.

Use this track whenever you are matching layouts and styles against a **live production website** (for example, an Astro site where you only have the running site, not the source files).

### Step U0 — Configure & Capture the Production Reference *(once per project; 0 LLM tokens)*

1. Ensure `.ai\ui\ui.config.json` in your target repo has `"enabled": true`, your reachable `"referenceUrl"` (already set if you entered it during `deploy-pipeline.ps1` or Stage 1), and your Blazor host command:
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
   *(Optional: add `hideSelectors`, `elementMap`, or `interactions` for hover/focus states—see `.agents/skills/ui-reference-capture/SKILL.md`.)*
2. Capture the live site (screenshots, computed styles, element boxes, breakpoints, `:root` tokens, and self-hosted fonts):
   ```powershell
   .\.ai\ui\capture-reference.ps1 `
     -FontsOut src\MyApp.Shared.UI\wwwroot\fonts `
     -CssOut   src\MyApp.Shared.UI\wwwroot\css
   ```
   This populates `.ai\ui\reference\` including `outline.md` (numbered visual blocks per route/viewport) and copies `fonts.css` + `tokens.css` into your Shared RCL `wwwroot\css`.

### Step U1 — One-Time Design-System Synthesis *(one T2 frontier call per project)*

In a fresh chat, give a T2 vision model the reference screenshots for your primary page plus `.ai/ui/reference/generated/tokens.css`, `fonts.css`, and `outline.md` to create:
- `src/<App>.Shared.UI/wwwroot/css/app.css` (reset parity, `@font-face`, design tokens)
- `.ai/ui/component-inventory.md` (1 line per reusable component)

Commit those baseline files before running per-section UI slices.

### Step U2 — Author a UI Slice (`Type: UI`)

Copy `.ai\slices\slice-ui-template.md` to `.ai\slices\slice-XX.md` and fill in:
- **Route(s)** (e.g. `/`)
- **Scope blocks** (section numbers from `.ai\ui\reference\outline.md`, e.g. `2` for Hero)
- **Target Files** (exact `.razor` and `.razor.css` files in backticks—the automated loop will only ever edit these paths)

### Steps U3 & U4 — Run the Automated Local UI Loop *(0 frontier tokens)*

```powershell
.\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-03.md -Routes / -Scope 2
```

What `ui-loop.ps1` does automatically:
1. Switches to safety branch `ui/slice-03`.
2. Runs `.ai\ui\verify-ui.ps1` (`dotnet build -warnaserror` → `stylelint` → Playwright render + computed-style/box/pixel diff + regression lock) to establish a baseline score.
3. Loops up to `-MaxIterations` (default `5`):
   - Calls `run-stage.ps1 -Stage UiFix` (or `UiImplement` if target files don't exist yet) with `-Apply`.
   - Re-runs `verify-ui.ps1`.
   - **Score improved**: keeps the edit and creates a git checkpoint commit.
   - **Score worse or unchanged**: automatically restores the snapshot, records why, and tries a different fix.
4. **On PASS (exit `0`)**: locks all passing elements in `.ai\ui\locked\locked.json` so later slices fail fast with `[REGRESSION]` if they break this section.
5. **On Stall (exit `3`)**: generates `.ai\escalation.md` + side-by-side crops (`.ai\ui\out\crops\*.png`).

### Step U5 — Escalate Only If Stalled, Then Review & Merge

- **If `ui-loop.ps1` exited `3` (stalled)**:
  1. Open a **fresh T2 chat** and provide **only** `.ai\escalation.md` and the listed crop PNGs (never full-page screenshots or raw `site.css`).
  2. Apply the returned unified diff (`git apply`), re-run `.\.ai\ui\verify-ui.ps1`, and append the returned `LESSON:` line to `.ai\lessons.md` so local models don't repeat the mistake.
- **Once green**:
  ```powershell
  # Optional local two-family review before merging the safety branch
  git switch main
  git merge --squash ui/slice-03
  .\.ai\run-stage.ps1 -Stage Review  -SlicePath .ai\slices\slice-03.md -IncludeUiRules
  .\.ai\run-stage.ps1 -Stage Review2 -SlicePath .ai\slices\slice-03.md -IncludeUiRules
  git commit -m "feat(slice-03): match hero section to reference"
  git branch -D ui/slice-03
  .\.ai\update-repo-map.ps1
  ```

---

## 5. Quality & Optimization Utilities

| Command / File | Purpose |
| :--- | :--- |
| `.\.ai\ui\verify-ui.ps1 [-Routes /] [-Scope 2]` | Run the deterministic UI gate standalone (build + stylelint + visual diff) without invoking any LLM |
| `.\.ai\ui\ui-bakeoff.ps1 -SlicePath ... -Models qwen2.5-coder:7b,qwen3.5:9b,gemma4:e4b` | Compare local Ollama models on the same real UI slice from the same commit; saves `.ai\ui\out\bakeoff.csv` |
| `.\.ai\run-stage.ps1 -Stage Summarize -InputFile <file>` | Summarize long logs or attempt histories locally with `qwen3.5:4b` |
| `.ai\models.json` | Customize per-stage local model, `numCtx`, `numPredict`, and `think` (`false` for `qwen3.5`/`gemma4` patch & review stages) |
| `.ai\ledger.csv` | Auto-generated log of every local stage call (slice, stage, model, prompt/output tokens, duration, truncation flag) |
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
.\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-01.md # local Ollama repairs them to score 0
```
