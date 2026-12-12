# ZeroCool AI Coding Pipeline — End-to-End Flow

This document describes the complete workflow for building **.NET 10+ (LTS)** applications (Shared RCL + Blazor Server + .NET MAUI Blazor Hybrid for Windows/WiX & Android) using the **ZeroCool AI Coding Pipeline**.

The pipeline pairs **Gemini (High/Medium)** for architecture, slicing, escalation, and final security/design audits with **local Ollama models** (`qwen2.5-coder:7b`, `qwen3.5:9b`, plus `gemma4:e4b` as a second reviewer and `qwen3.5:4b` as a cheap helper) for zero-cost TDD generation, error patching, UI-fidelity repair loops, and Pass-1 diff reviews. UI work (matching a production reference site) runs on a separate **UI-fidelity track** (see below) whose loop uses no frontier tokens.

---

## Visual Pipeline Flow

```mermaid
flowchart TD
    S0["Stage 0: Deploy Pipeline\ndeploy-pipeline.ps1 -> Target Repo"] --> S1

    S1["Stage 1: Business Requirements Brief\nGemini (High/Medium)\nOutput: .ai/requirements.md"] --> C1{"User Approves\nRequirements?"}
    C1 -- "Revise" --> S1
    C1 -- "Approved" --> S2

    S2["Stage 2: Vertical Slice Mini-Spec\nGemini (High/Medium)\nOutput: .ai/slices/slice-XX.md"] --> C2{"User Approves\nSlice Spec?"}
    C2 -- "Revise" --> S2
    C2 -- "Approved (Ready)" --> S3

    S3["Stage 3: Red Phase (Failing Tests)\nOllama qwen2.5-coder:7b (num_ctx: 8192)\n.ai/run-stage.ps1 -Stage Tests"] --> S4

    S4["Stage 4: Green Phase (Implement Slice)\nOllama qwen2.5-coder:7b (num_ctx: 8192)\n.ai/run-stage.ps1 -Stage Implement"] --> S5Gate

    S5Gate{"Stage 5: Deterministic Gate\ndotnet build -warnaserror\n+ dotnet test"}
    S5Gate -- "Red (Attempt <= 2)" --> S5Fix["Local Repair Patch\nOllama qwen3.5:9b (num_ctx: 8192)\n.ai/run-stage.ps1 -Stage Fix"]
    S5Fix --> S5Gate
    S5Gate -- "Red (After 2 Retries)" --> S5Esc["Escalate to Gemini (High/Medium)\nExact Error Log + Minimal Diff"]
    S5Esc --> S5Gate

    S5Gate -- "100% Green" --> S6Stage["Stage Changes\ngit add <slice-files>"]
    S6Stage --> S6P1["Stage 6 Pass-1: Local Diff Review\nOllama qwen3.5:9b (num_ctx: 8192)\n.ai/run-stage.ps1 -Stage Review"]
    S6P1 -- "Issues Found" --> S4
    S6P1 -- "Pass-1 Clean" --> S6P2["Stage 6 Pass-2: Architectural & Security Audit\nGemini (High/Medium)\nReviews git diff --staged"]
    S6P2 -- "Changes Requested" --> S4
    S6P2 -- "Approved" --> Commit["Commit Slice & Mark Status: Done\ngit commit -m 'feat(slice-XX): ...'"]
    Commit -- "Next Slice" --> S2
```

---

## UI-Fidelity Track (slices with `Type: UI` — Conditional on an Accessible Reference Website)

> **Conditional**: UI comparison tasks (`setup-ui`, `capture-reference`, `verify-ui`, `ui-loop`) run **only** when an accessible reference/example website is configured (`"enabled": true` and a reachable `"referenceUrl"` in `.ai/ui/ui.config.json`, prompted automatically during `deploy-pipeline.ps1` or Stage 1). When no reference site exists (or it cannot be accessed), all UI comparison tasks are skipped and UI slices follow Stages 1–6 above (`bUnit` + `blazor-maui-ui.md`).

When active, UI slices that must match a **production reference site** (no framework source needed) use a deterministic visual gate instead of xUnit/bUnit:

```mermaid
flowchart TD
    U0["U0: Capture reference (script, 0 tokens)\n.ai/ui/capture-reference.ps1"] --> U1["U1: Design system (one T2 call)\nTokens, fonts, app.css, inventory"]
    U1 --> U2["U2: UI slice spec\nslice-ui-template.md (route, blocks, files)"]
    U2 --> Loop["U3/U4: .ai/ui/ui-loop.ps1 (local models, 0 frontier tokens)"]
    Loop --> Gate{"verify-ui.ps1\nbuild + stylelint + style/box/pixel diff\n+ regression lock"}
    Gate -- "score improved" --> Keep["Keep + git checkpoint\n(ui/slice branch)"]
    Gate -- "worse" --> Revert["Auto-revert snapshot,\nremember why"]
    Keep --> Loop
    Revert --> Loop
    Gate -- "PASS" --> Lock["Lock passing elements\nPass-1 review (Review + Review2)"]
    Gate -- "stalled / max iterations" --> Esc["Escalation packet\n.ai/escalation.md -> fresh T2 chat,\ndiff-only answer + LESSON line"]
    Esc --> Gate
    Lock --> Commit["Commit / squash, update lessons.md"]
```

- **Gate** report (`.ai/last-ui-diff.txt`, ~70 lines): root-cause-first divergences with `expected` (reference) vs `actual` (app), cascade suppressed, per-viewport (mobile/tablet/desktop), pixel bands, hover/focus states, a11y/runtime advisory.
- **Loop** safety: works on branch `ui/<slice>`, the model may only write the slice's target files, each attempt is snapshotted and reverted unless the score improves, stops after 3 non-improving attempts.
- **Frontier-token policy**: one T2 call for U1, at most one T2 escalation per UI slice, one T1 per milestone; frontier models never read screenshots or raw CSS dumps.
- **Setup**: `.\.ai\ui\setup-ui.ps1` once; configure `.ai/ui/ui.config.json`; details in `.agents/skills/ui-fidelity/SKILL.md`.

---

## Hardware & Model Routing

- **Local Ollama Endpoint**: `http://localhost:11434` (RTX 4060 8 GB VRAM, 16 GB RAM)
- **Strict Local Context Ceiling**: `num_ctx: 8192` tokens total (prompt + output) per local Ollama session, configurable per stage in `.ai/models.json`; the runner reserves output tokens, auto-trims optional context, and detects silent truncation
- **Thinking disabled for patch/review stages** (`think: false` in `.ai/models.json` for `qwen3.5:9b`, `qwen3.5:4b`, and `gemma4:e4b`) so reasoning tokens don't consume the 8k window or stall reviews

| Stage | Track | Purpose | Model | Helper / Skill | Exit Gate |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **0** | Both | Bootstrap repo + one-time UI tooling setup | Local CLI | `deploy-pipeline.ps1`, `.ai/ui/setup-ui.ps1` | `.agents/`, `.ai/`, Playwright & stylelint ready |
| **1** | Logic | Capture goals, user flows, Web/Windows/Android needs, non-goals | **Frontier (T2)** | `pipeline-guide` | `.ai/requirements.md` approved |
| **2** | Logic | Break work into vertical slices (contracts, SQL, 3–6 Gherkin scenarios) | **Frontier (T2)** | `pipeline-guide` | `.ai/slices/slice-XX.md` marked `Ready` |
| **3** | Logic | Generate failing `xUnit` / `FluentAssertions` / `NSubstitute` / `bUnit` tests | **Ollama `qwen2.5-coder:7b`** | `.ai/run-stage.ps1 -Stage Tests -Apply` | Tests fail for expected reason (Red) |
| **4** | Logic | Implement production code strictly within slice target files | **Ollama `qwen2.5-coder:7b`** | `.ai/run-stage.ps1 -Stage Implement -Apply` | Target files implemented (Green) |
| **5** | Logic | Build, test & patch errors (capped at **2 local retries** -> escalate) | **CLI + `qwen3.5:9b`** *(-> T2)* | `.ai/verify-slice.ps1`, `.ai/run-stage.ps1 -Stage Fix -Apply` | `dotnet build -warnaserror` & `dotnet test` green |
| **6** | Both | Two-tier code review on `git diff --staged` & commit | **`qwen3.5:9b` + `gemma4:e4b` -> T2/T1** | `.ai/run-stage.ps1 -Stage Review` / `Review2` | Pass-1 (+ Pass-2 if High risk) approved -> `git commit` |
| **U0** | UI | Capture live production reference (DOM, computed styles, tokens, fonts) | Local CLI (0 tokens) | `.ai/ui/capture-reference.ps1` / `ui-reference-capture` | `.ai/ui/reference/manifest.json` + `outline.md` |
| **U1** | UI | One-time design-system synthesis (`app.css`, component inventory) | **Frontier (T2 vision)** | `ui-fidelity` | Base `app.css` & tokens committed |
| **U2** | UI | Scope UI slice (route, block numbers from `outline.md`, target files) | **Frontier (T2/T3)** | `.ai/slices/slice-ui-template.md` | `.ai/slices/slice-XX.md` (`Type: UI`) `Ready` |
| **U3/U4** | UI | Automated implement/repair loop with auto-revert & regression lock | **`qwen2.5-coder:7b` / `qwen3.5:9b`** | `.ai/ui/ui-loop.ps1` / `ui-fidelity` | `.ai/ui/verify-ui.ps1` PASS (score 0) & baseline locked |
| **Esc** | UI | Minimal escalation packet on stall (crops + diff-only answer + lesson) | **Frontier (T2, then T1 once)** | `.ai/ui/build-escalation.ps1` / `escalation-brief` | Gate green + `.ai/lessons.md` updated |
| **Aux** | Both | Summarize long logs/attempts; benchmark local models | **`qwen3.5:4b`** / local | `run-stage.ps1 -Stage Summarize`, `ui-bakeoff.ps1` | Compact summary / `.ai/ui/out/bakeoff.csv` |

---

## Stage-by-Stage Details

### Stage 0 — Bootstrap, Deploy & Optional Reference Website Check
Deploy the reusable pipeline templates into any new or existing target repository:
```powershell
cd C:\_GIT\ZeroCoolAICodingPipeline
# Interactively asks if there is a live example/reference website to reverse-engineer
# (or pass -ReferenceUrl "https://..." [-RunUiSetup] or -NoReferenceSite)
.\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyNewApp"

# Only needed when a reference website is enabled:
cd C:\_GIT\MyNewApp
.\.ai\ui\setup-ui.ps1 -OllamaTuning -PullModels
```
- Creates `.agents\rules`, `.agents\skills\*` (7 skills), `.ai\slices`, and `.ai\ui\lib`.
- Copies `AGENTS.md`, `Directory.Build.props`, `.editorconfig`, rules, skills, `constitution.md`, `lessons.md`, `models.json`, `run-stage.ps1`, `verify-slice.ps1`, `install-hooks.ps1`, UI tooling, and both slice templates (`slice-template.md` and `slice-ui-template.md`), and appends pipeline ignore rules to `.gitignore`.
- Re-running later safely updates rules, skills, and scripts while preserving `Directory.Build.props`, `.editorconfig`, `.ai\constitution.md`, `.ai\lessons.md`, `.ai\models.json`, `.ai\ui\ui.config.json`, and `.ai\ui\.stylelintrc.json` (unless `-Force` is passed) and **never** overwriting numbered slices (`slice-01.md`+).

### Stage 1 — Business Requirements Brief *(Gemini)*
Open the target repository and say **"Start the pipeline"** (triggers `pipeline-guide`). Gemini interviews you with focused questions—including whether there is a live reference/example website URL to reverse-engineer (if not already configured in Stage 0). If a URL is given, it verifies HTTP reachability before enabling `"enabled": true` in `.ai/ui/ui.config.json`; if none or unreachable, UI comparison tasks stay disabled. Writes `.ai/requirements.md` covering users, primary flows, reference website status, Web/Desktop/Android nuances, data entities, and v1 non-goals.

### Stage 2 — Vertical Slice Mini-Specs *(Gemini)*
Gemini proposes a numbered slice roadmap and authors `.ai/slices/slice-XX.md` from `.ai/slices/slice-template.md`:
- For a **brand-new app**, **`slice-01.md`** is always the **Walking Skeleton**: `.NET 10+` LTS solution (`*.Shared.UI`, `*.Web` Blazor Server, `*.Maui` Blazor Hybrid with `WindowsPackageType=None`, `*.Tests`), explicit `Program.Main`, base CSS Grid/Flexbox shell, and one smoke/bUnit test.
- Each subsequent slice defines exact target files, DTOs/interfaces, SQL schema, 3–6 compact Gherkin scenarios, and a subtask checklist.

### Stage 3 — Red Phase: Test Generation *(Ollama `qwen2.5-coder:7b`)*
```powershell
.\.ai\run-stage.ps1 -Stage Tests -SlicePath .ai\slices\slice-01.md -IncludeUiRules
```
Generates unit/component tests mapped 1-to-1 to the slice's Gherkin scenarios. Run `dotnet test` to verify they fail for the expected reason.

### Stage 4 — Green Phase: Slice Implementation *(Ollama `qwen2.5-coder:7b`)*
```powershell
.\.ai\run-stage.ps1 -Stage Implement -SlicePath .ai\slices\slice-01.md -TargetFiles tests\MyApp.Tests\SmokeTests.cs -IncludeUiRules
```
Implements the slice strictly adhering to `.ai/constitution.md`, `.agents/rules/csharp-standards.md`, and `.agents/rules/blazor-maui-ui.md`.

### Stage 5 — Deterministic Gate & Local Repair *(CLI + Ollama `qwen3.5:9b`)*
```powershell
.\.ai\verify-slice.ps1
```
Runs `dotnet build -warnaserror` and `dotnet test` (pass `-FormatCheck` to also enforce `.editorconfig` via `dotnet format --verify-no-changes`). If either fails, it strips MSBuild noise and writes concise errors to `.ai\last-error.txt`, ready for:
```powershell
.\.ai\run-stage.ps1 -Stage Fix -SlicePath .ai\slices\slice-01.md -TargetFiles src\MyApp\Program.cs -ErrorLog .ai\last-error.txt
```
- **Retry Cap**: Maximum **2 local attempts** (`Attempt 1/2`, `Attempt 2/2`).
- If still red after attempt 2, stop local retries and escalate to **Gemini (High/Medium)** with the exact error log and current `git diff`.

### Stage 6 — Two-Tier Quality Gate & Commit *(`qwen3.5:9b` -> Gemini)*
1. Stage the slice's files:
   ```powershell
   git add <slice-files>
   ```
2. **Pass-1 Local Diff Review (`qwen3.5:9b` + optional second-family `gemma4:e4b`)**:
   ```powershell
   .\.ai\run-stage.ps1 -Stage Review  -SlicePath .ai\slices\slice-01.md -IncludeUiRules
   .\.ai\run-stage.ps1 -Stage Review2 -SlicePath .ai\slices\slice-01.md -IncludeUiRules
   ```
   Emits structured `FINDING|Severity|...` lines (exits `1` on any `High` finding, `2` if inconclusive, `0` on `PASS`). Catches missed Gherkin scenarios, rule violations (top-level statements, missing `CancellationToken`, MSIX-only APIs, unparameterized SQL), and obvious defects. Fix any issues and re-run `dotnet build -warnaserror` + `dotnet test`.
3. **Pass-2 Architectural & Security Audit *(Frontier T2/T1 — Risk-Gated)***:
   - **`Risk: High`** *(auth, SQL/data, new `I*Service` contracts, MAUI/WiX host, external HTTP, or Stage 5 escalation)*: Review filtered `git diff --staged` with a frontier model before committing.
   - **`Risk: Low`** *(established CRUD, copy changes, or UI slices that passed `verify-ui.ps1`)*: Pass-1 local review + green deterministic gate is sufficient.
4. **Commit, Refresh Repo Map & Reset Context**:
   Mark `slice-XX.md` as `Status: Done`, commit (`git commit -m "feat(slice-XX): <summary>"`), run `.\.ai\update-repo-map.ps1` to keep `.ai\repo-map.md` current for the next Stage 2 spec, and start a fresh frontier chat for the next slice.

### Stages U0–U4 — UI-Fidelity Track Details *(Slices with `Type: UI`)*
1. **Stage U0 — Capture Production Reference** *(0 LLM tokens)*:
   Edit `.ai\ui\ui.config.json` (`referenceUrl`, `appUrl`, `app.start`) and run:
   ```powershell
   .\.ai\ui\capture-reference.ps1 -FontsOut src\MyApp.Shared.UI\wwwroot\fonts -CssOut src\MyApp.Shared.UI\wwwroot\css
   ```
   Captures screenshots, computed styles, boxes, hover/focus states, tokens, and fonts strictly from the running production site (no Astro source needed).
2. **Stage U1 — One-Time Design-System Synthesis** *(one T2 vision call)*:
   Feed the captured key-page screenshots + `tokens.css` + `fonts.css` + `outline.md` once to build `wwwroot/css/app.css` and `.ai/ui/component-inventory.md`.
3. **Stage U2 — UI Slice Spec**:
   Author `.ai\slices\slice-XX.md` from `.ai\slices\slice-ui-template.md`, specifying route(s), block numbers from `outline.md`, and exact target `.razor` / `.razor.css` files.
4. **Stages U3 & U4 — Automated Local Loop** *(0 frontier tokens)*:
   ```powershell
   .\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-XX.md -Routes / -Scope 2
   ```
   Runs `verify-ui.ps1` → `run-stage.ps1 -Stage UiFix -Apply` → `verify-ui.ps1` on safety branch `ui/slice-XX`, keeps only strict score improvements, auto-reverts regressions, locks passing elements on `PASS`, and writes `.ai\escalation.md` on stall (budget: 1 T2 call per UI slice, 1 T1 call per milestone; append the returned `LESSON:` line to `.ai\lessons.md`).
5. **Merge & Review**:
   Squash-merge `ui/slice-XX`, run `Review` / `Review2`, commit, and refresh `.ai\repo-map.md`.

---

## Strict Local Context Budget (`num_ctx: 8192`)

To keep local inference fast and accurate on 8 GB VRAM, `.ai/run-stage.ps1` enforces:

| Always Included (Minimal Payload) | Never Included |
| :--- | :--- |
| `.ai/constitution.md` (~500 tokens) + `.ai/lessons.md` (capped) | Full-repository dumps |
| Active `.ai/slices/slice-XX.md` | Unrelated slices or historical diffs |
| `.agents/rules/blazor-maui-ui.md` *(only with `-IncludeUiRules`)* | `bin/`, `obj/`, lockfiles |
| `.agents/rules/wix-maui-packaging.md` *(only with `-IncludeWixRules`)* | Verbose MSBuild diagnostic logs |
| Explicit `-TargetFiles` for the slice | Unstaged or unrelated changes |
| Concise `-ErrorLog` *(Stage 5)*, `.ai/last-ui-diff.txt` *(UI track)*, or `git diff --staged` *(Stage 6)* | Full-page screenshots or raw `site.css` dumps |
| `.agents/skills/css-debug-playbook/SKILL.md` + `tokens.css` *(UI stages; auto-dropped first if over budget)* | Unrelated UI routes or historical attempt logs |

Use `-DryRun` on `.ai/run-stage.ps1` at any time to preview the estimated input token count and any auto-trimmed optional sections before calling Ollama. Every call appends token usage and timing to `.ai/ledger.csv` and flags silent truncation (`exit 4`) if `prompt_eval_count` approaches `num_ctx`. Use `-Apply` with `-AllowedPaths` / `-TargetFiles` to write generated files directly without printing full files into frontier chat context.

---

## Target Application Architecture Guardrails

Every slice generated by this pipeline enforces:
- **Runtime**: `.NET 10+` (LTS only), `<Nullable>enable</Nullable>`, `-warnaserror`, explicit `public class Program` with `static void Main(string[] args)` (**no top-level statements**).
- **Multi-Target UI**: Shared Razor Class Library (`*.Shared.UI`) hosted by **Blazor Server** (`*.Web`) and **.NET MAUI Blazor Hybrid** (`*.Maui` via `BlazorWebView` for Windows Desktop + Android). No MAUI XAML feature screens.
- **Styling**: Pure **CSS Grid** (2D layouts) and **CSS Flexbox** (1D alignment) with `.razor.css` isolation, mobile-first.
- **Boundaries**: Razor components inject `I*Service` interfaces only—never direct DB or platform APIs.
- **Desktop Packaging**: Unpackaged Windows MAUI builds (`WindowsPackageType=None`) for **WiX v7** MSI installers (`.agents/rules/wix-maui-packaging.md`); no MSIX-only APIs; WebView2 and user data written to AppData.

