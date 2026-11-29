# ZeroCoolAICodingPipeline

AI coding pipeline for **.NET 10+ (LTS)** applications (Shared RCL + Blazor Server + .NET MAUI Blazor Hybrid for Windows/WiX & Android) that chains **Gemini (High/Medium)** with local **Ollama** (`qwen2.5-coder:7b` and `qwen3.5:9b`) in Antigravity / Visual Studio 2026.

For the full workflow diagram, model routing, and context-budget rules, see [PIPELINE-FLOW.md](PIPELINE-FLOW.md).

---

## Prerequisites

1. **.NET 10+ SDK (LTS)** installed.
2. **Ollama** running locally at `http://localhost:11434` with the pipeline models pulled:
   ```powershell
   ollama pull qwen2.5-coder:7b
   ollama pull qwen3.5:9b
   ```
3. *(Optional — Windows Desktop MSI packaging)* Accept the WiX Toolset v7 EULA once on the build machine:
   ```powershell
   wix eula accept wix7
   ```

---

## Step 1: Initialize a Target Repository

From the `ZeroCoolAICodingPipeline` repository, run `deploy-pipeline.ps1` against your new or existing target repository:

```powershell
cd C:\_GIT\ZeroCoolAICodingPipeline
.\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyNewApp"
```

This deploys:
- `AGENTS.md`, `Directory.Build.props`, and `.editorconfig`
- `.agents/rules/` (`csharp-standards.md`, `blazor-maui-ui.md`, `wix-maui-packaging.md`)
- `.agents/skills/` (`pipeline-guide`, `feature-slice`)
- `.ai/` (`constitution.md`, `slice-template.md`, `golden-slice-example.md`, `run-stage.ps1`, `verify-slice.ps1`, `update-repo-map.ps1`)

> **Updating an existing repo**: Re-run `deploy-pipeline.ps1` at any time to pull updated rules, skills, and scripts. Existing `.ai/slices/slice-01.md`+ files are never overwritten, and `.ai/constitution.md` is preserved unless you pass `-Force`.

---

## Step 2: Start the Pipeline

1. Open your target repository (`C:\_GIT\MyNewApp`) in Antigravity / Visual Studio 2026.
2. Start a chat with **Gemini (High/Medium)** and say:
   > **"Start the pipeline"**
3. This triggers the `pipeline-guide` skill, which auto-detects your current stage and walks you through the workflow with explicit checkpoints:
   - **Stage 1 (Gemini)**: Interviews you with 4–6 questions and drafts `.ai/requirements.md`.
   - **Stage 2 (Gemini)**: Proposes a vertical-slice roadmap and authors `.ai/slices/slice-01.md` (Walking Skeleton for new apps).
   - **Stage 3 — Red Phase (Local Ollama `qwen2.5-coder:7b`)**:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Tests -SlicePath .ai\slices\slice-01.md -IncludeUiRules
     ```
     *(Add `-IncludeWixRules` for Windows desktop packaging / WiX MSI slices.)*
   - **Stage 4 — Green Phase (Local Ollama `qwen2.5-coder:7b`)**:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Implement -SlicePath .ai\slices\slice-01.md -TargetFiles <test-and-target-files> -IncludeUiRules
     ```
   - **Stage 5 — Deterministic Gate & Local Repair (`verify-slice.ps1` + `qwen3.5:9b`)**:
     ```powershell
     .\.ai\verify-slice.ps1
     ```
     On failure, run up to **2** local repair attempts using the auto-captured `.ai\last-error.txt`:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Fix -SlicePath .ai\slices\slice-01.md -TargetFiles <failing-files> -ErrorLog .ai\last-error.txt
     ```
     If still failing after 2 attempts, escalate directly to Gemini with `.ai\last-error.txt` and `git diff`.
   - **Stage 6 — Two-Tier Quality Gate & Commit**:
     Stage your slice files (`git add <slice-files>`), run Pass-1 local review:
     ```powershell
     .\.ai\run-stage.ps1 -Stage Review -SlicePath .ai\slices\slice-01.md -IncludeUiRules
     ```
     For `Risk: High` slices (or Stage 5 escalations), complete Pass-2 review with Gemini on `git diff --staged`, then commit and refresh the repo map:
     ```powershell
     git commit -m "feat(slice-01): <summary>"
     .\.ai\update-repo-map.ps1
     ```
4. Start a fresh Gemini chat (or run `/compact`) and say **"Guide me through the next stage"** for the next slice.
