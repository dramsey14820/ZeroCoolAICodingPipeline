# ZeroCool AI Coding Pipeline — Improvement Recommendations

**Focus:** fix the "many passes to get layout/styles right" problem, lower frontier-token spend, and add quality loops.
**Priorities (yours):** quality and token spend over speed. Longer local runs are fine.
**Basis:** I read `PIPELINE-FLOW.md`, `AGENTS.md`, `.ai/run-stage.ps1`, `.ai/verify-slice.ps1`, the constitution, the rules, both skills and the slice template.

> [!NOTE]
> **What I could and couldn't verify.**
> - I couldn't verify the Gemini 4 / Claude 5.5 model names, quotas or relative cost. I use tiers (T1/T2/T3) below. Map them to your real models.
> - The Ollama model facts (Qwen3.5 and Gemma 4 take image input, context sizes, VRAM) come from a web search and the model pages. Confirm them locally with `ollama show <model>` and `ollama ps`.
> - The code snippets are **untested sketches**. Nothing in your repo has been changed.
> - "8100 token" is read as your `num_ctx: 8192`.

---

## 1. TL;DR

1. **The model is not your main problem. Your pipeline has no way to see the UI.**
   - Stage 5 passes on `dotnet build` and `dotnet test`. Neither can tell you that a heading is 40px instead of 48px or that a grid collapses at 768px.
   - The Pass-1 reviewer is a text-only pass over a diff. It can't catch visual defects.
   - So the build gate passes and a human or Gemini does the visual QA, one slow, expensive pass at a time.
2. **Build a deterministic visual-fidelity loop** that costs zero LLM tokens (Section 4).
   - Capture the live Astro site once.
   - Extract computed styles, bounding boxes and screenshots.
   - Re-render your Blazor app with Playwright and diff it.
   - Convert the diff into a short text report, like `last-error.txt`, that a local 7–9B model can act on.
3. **Run UI slices on a different track.**
   - Red/Green with xUnit and bUnit doesn't measure CSS fidelity.
   - Use a "Visual Red → Visual Green" loop instead.
4. **Use frontier models for only two things on UI work.**
   - One-time design-system synthesis from screenshots plus extracted CSS.
   - Escalation after the local loop stalls, with a cropped diff packet.
5. **Local models:** keep `qwen2.5-coder:7b` and `qwen3.5:9b` as the workhorses.
   - Run `qwen3.5:9b` with `think:false` for patches.
   - Add `gemma4:e4b` as a second-family reviewer.
   - Use `qwen3.5:4b` as a cheap summarizer and triage model.
   - Decide with a small bake-off (Section 6.3), not opinions.
6. **Add feedback loops that cost no frontier tokens.** Section 7 lists them. The best are a lessons-learned file, a stylelint/CSS gate, a regression lock and an escalation budget.
7. **Fix several concrete issues in `run-stage.ps1`** (Section 8). Two matter most: the hard-coded ```` ```csharp ```` fence on CSS/Razor files, and thinking tokens eating your 8k window.

---

## 2. Diagnosis: why styling takes many passes

| # | Root cause | Evidence in the repo | Effect |
|---|---|---|---|
| D1 | **No machine-readable visual spec.** The reference is "the website". Models are asked to infer layout from prose or from a screenshot pasted into a chat. | The slice template has Gherkin only. There is no visual acceptance section. | Models guess values (spacing, font sizes, colors) and get them roughly right. |
| D2 | **No visual gate.** | `verify-slice.ps1` runs build, test and an optional format check only. | The gate goes green while the UI is wrong. |
| D3 | **TDD is the wrong tool for CSS.** | Stages 3–4 generate xUnit/bUnit tests. | bUnit asserts markup, not computed layout. Tokens and time go on tests that can't catch the actual bugs. |
| D4 | **Risk-gating skips review for the slices that need it.** | `Risk: Low` covers "CSS/layout tweaks", which skip Pass-2. | Styling defects are only found later, in manual passes. |
| D5 | **Context is too thin for CSS.** | `blazor-maui-ui.md` has rules but no fidelity pitfalls. The local prompt carries no reference values. | The model rebuilds what a browser already knows. |
| D6 | **Known Blazor/Astro mismatches are not encoded.** | Not in any rule or skill. | The same bugs come back every pass (list in Section 5.3). |
| D7 | **No memory across passes.** | No lessons file. Each fresh chat re-learns the same corrections. | Repeat mistakes cost tokens. |
| D8 | **Fixes cascade.** Layout drift in one section moves everything below it. | No ordering or locking of fixes. | Fixing section 3 can break section 2, and nothing detects that. |
| D9 | **Likely token leak: local output reads back through Gemini.** | `run-stage.ps1` prints the whole model response to the terminal. | If the Antigravity agent runs the script, Gemini reads every local output, which defeats the local-first design. Needs checking (Section 8, item 7). |

---

## 3. "Am I using the right models?"

### 3.1 Short answer
- **For logic and CRUD slices:** broadly yes. Local 7B for generation, 9B for repair and review, frontier for specs and risky review is a sound split.
- **For UI fidelity:** the model assignments aren't the bottleneck, but two changes help.
  - Use a frontier vision-capable model once to digest the visual reference. This is a short, high-value call.
  - Give local models explicit target values (computed styles and pixel deltas) instead of asking them to infer from pictures or prose.

### 3.2 Frontier tiers

Fill in your own mapping. My suggestion rests on the assumption that your list is roughly strongest → lightest, which I can't confirm.

| Tier | Use for | Suggested | Frequency |
|---|---|---|---|
| **T1 (strongest, most expensive)** | A second escalation that T2 couldn't solve. Hard architecture or security review on `Risk: High` slices. | Claude Opus 5.5 or the top Gemini 4 | Rare, budgeted |
| **T2 (strong, mid cost)** | Stage 1–2 specs. One-time design-system synthesis from screenshots. First escalation from a stalled local loop. | Claude Sonnet 5.5 or a mid Gemini 4 | Once per page or milestone |
| **T3 (light, cheap)** | Slice-checklist bookkeeping, commit messages, summarizing long logs. This work can often move to local `qwen3.5:4b`. | Gemini Hydrogen | Frequent, small |
| **Orchestrator** | Use only if it routes without loading big contexts. | — | — |

> [!TIP]
> Don't leave the chat agent on a T1 model while doing routine pipeline work. Switch tiers per stage. The chat context is re-billed every turn, so long chats are the biggest hidden cost.

### 3.3 Local models

| Model | Role today | Recommendation |
|---|---|---|
| `qwen2.5-coder:7b` | Tests and Implement | Keep for C#/Razor generation. It is strong at plain code and weaker at CSS reasoning. For UI, feed it **explicit values**. It fits 8 GB VRAM with room to spare, so test `num_ctx` 12–16k with `OLLAMA_FLASH_ATTENTION=1` and `OLLAMA_KV_CACHE_TYPE=q8_0`. Check `ollama ps` shows 100% GPU. |
| `qwen3.5:9b` | Fix and Review | Keep. **Send `think:false`** for patch and review. A thinking model burns your 8k window on reasoning and may return little or nothing. At Q4 it nearly fills 8 GB VRAM, so keep `num_ctx` at 8192 for it. |
| `qwen3.5:4b` (installed) | Unused | Use as a **cheap helper** that never writes production code: summarize `last-error.txt`, update the slice checklist, draft commit messages and write lessons-learned entries. It is natively multimodal, so use it for coarse screenshot triage ("is the footer present and 3 columns?"). |
| `gemma4:e4b` (installed) | Unused | Use as the **Pass-1 reviewer, or a second reviewer after `qwen3.5:9b`**. A different model family makes different mistakes, so two reviewers find more than one. It accepts image input in Ollama (check your build), and you can use it for coarse visual triage. |
| `gemma4:e2b` (installed) | Unused | Skip for now. Too small to be a reliable reviewer. Try it as a pure log-summarizer if `qwen3.5:4b` is too slow. |

**Optional additions.** I haven't benchmarked these, so treat them as bake-off candidates:

| Candidate | Why | Caveat |
|---|---|---|
| `qwen2.5-coder:14b` | Better code and CSS quality than 7B. | Q4 is about 9 GB, so it will **partially offload to CPU/RAM** on your 8 GB card. Slow, but you said speed is secondary. Memory is tight at 16 GB total. |
| An embedding model (e.g. `nomic-embed-text`) | Retrieve only the relevant repo-map entries and past lessons instead of loading whole files. | Needs a small retrieval script. Low priority. |
| 30B-class coder MoEs | — | **Don't**: they won't fit your 8 GB VRAM and 16 GB RAM without heavy swapping. |

> [!IMPORTANT]
> **Small vision models are not pixel judges.** Use `qwen3.5:9b`, `qwen3.5:4b` or `gemma4:e4b` with images only for coarse sanity checks ("hero image missing", "wrong column count"). Precision comes from the deterministic diff in Section 4. Images also eat a large share of an 8k context.

### 3.4 Storage and hardware notes
- Your system drive is 83% full (773 of 932 GB). Models in `%USERPROFILE%\.ollama` and Playwright's browser downloads add up.
- Move rarely used models to the external drive by setting `OLLAMA_MODELS` and keeping only the two or three daily models on the SSD. USB load times are slower, but load happens once per session.
- Store reference screenshots **outside the git repo or in Git LFS**. Commit only the small JSON and a few key PNGs.
- With 8 GB VRAM, set `OLLAMA_MAX_LOADED_MODELS=1`. Swapping the 7b and 9b models is slow but acceptable.

---

## 4. The UI-fidelity loop (the main recommendation)

### 4.1 Principle
Make the live Astro site the **executable specification**. The loop is:

```
Reference (captured once)  ──┐
                              ├─► diff engine ─► short text report ─► local model patches CSS/Razor ─► repeat
Blazor render (every loop) ──┘
```

Every step except the patch is deterministic and free. The local model only ever sees small, concrete, text-form instructions:

```
FIRST DIVERGENCE (viewport 1280):
  [hero-title]  font-size  expected 48px  actual 40px
  [hero-title]  margin-bottom expected 24px actual 16px
  [features]    top y      expected 640   actual 612  (Δ-28, cascades below)
Band diff: y0-320 0.4% | y320-640 1.1% | y640-960 12.4% ...
```

### 4.2 One-time reference capture (Stage U0 — zero LLM tokens)
Use Playwright (.NET `Microsoft.Playwright`, a small console tool in `tools/UiRef`). For each route and each viewport (suggest 375×812 Android-like, 768×1024, 1280×800 or 1440×900):

1. **Screenshots.** Full-page, with animations disabled. Wait for `document.fonts.ready`. Fix the viewport, color scheme and reduced-motion setting.
2. **Computed styles and boxes** for landmark and text elements: `header, nav, main, section, h1–h6, p, a, button, img, footer, li, [class]` (see the sketch in Appendix A). Store `getBoundingClientRect()` plus a curated property list as JSON.
3. **The site's published CSS.** Astro ships bundled CSS under `/_astro/*.css`. It is public, and you can fetch it without the source. Extract from it:
   - the `:root` custom properties (design tokens)
   - `@font-face` rules and `@media` breakpoints
   - the font files (woff2), which you must **self-host in `wwwroot/fonts`**
   - Astro appends scoped attributes (`[data-astro-cid-xxxx]`). Strip them before feeding anything to a model.
4. **`reference/<route>/<viewport>.png`, `elements.json` and `tokens.json`**, versioned by capture date.

> [!NOTE]
> Only do this for a site you own or have the right to replicate.

### 4.2a Working from the production site only (no Astro source)

Everything in 4.2 uses only what the browser receives from the live site. The Astro source is never needed. Here is what that gives you and what it doesn't.

| What you can get from production | How |
|---|---|
| Real DOM structure and class names | Playwright `page.ContentAsync()` after render. Prefer this to view-source if the page hydrates islands. |
| All page routes | `/sitemap-index.xml` or `/sitemap-0.xml` if present, plus crawling internal `<a href>` links. |
| Final styling | The bundled `/_astro/*.css` files, plus computed styles from the live page. **Computed styles are the source of truth**. The CSS files are only a convenience. |
| Fonts and images | The URLs in `@font-face` and `<img>`/`<picture>`. Download them into `wwwroot`. |
| Design tokens | `:root` custom properties in the CSS. If none exist, derive them from the most frequent computed values (colors, spacing, font sizes). A script can count these. |

| Limit | Consequence | Mitigation |
|---|---|---|
| CSS is minified, with hashed file names and scoped `data-astro-cid-*` attributes | No component boundaries or readable names. | Don't port the CSS verbatim. Use it for tokens and `@font-face`. Rebuild the rules per component from computed styles. Pretty-print before sending anything to a model. |
| You see only states you trigger | Hover, focus, open menus and `:target` states are missed. | Script them in the capture (hover, focus, click the menu) and store those as extra reference entries. |
| Client JS (islands) | Behavior isn't visible as source. | Capture before and after interaction. Re-implement behavior in Blazor from observed behavior. Record it as Gherkin. |
| Content may change | The reference drifts. | Capture the reference with a date. Re-capture only on purpose. Mask dynamic regions (dates, rotating banners) in the diff. |
| Different layouts at unseen breakpoints | Missed responsive rules. | Read the `@media` breakpoints from the CSS. Capture at each breakpoint plus 1 px either side. |
| Third-party embeds, analytics and cookie banners | Pollute screenshots. | Block those domains and hide the elements during capture. |

Because the reference is a snapshot of the running site, **the pipeline never needs the Astro project**. Add a rule to `ui-reference-capture` stating that nothing is ever inferred from "how Astro would do it". Only observed values count.

### 4.3 One-time design-system synthesis (Stage U1 — one T2 call per project)
Give a vision-capable T2 model the 3 reference screenshots per key page, `tokens.json`, and a trimmed CSS dump. Ask it for:
- `wwwroot/css/app.css` with the design tokens (colors, spacing, type scale, radii, shadows, breakpoints) and base/reset rules matching the reference
- `.ai/ui/component-inventory.md`: one line per reusable component (props, variants, which tokens it uses)
- `.ai/ui/layout-notes.md`: the page shell, grid and breakpoint behavior

Commit all three. This is the highest-leverage frontier spend: **once**, not once per pass. Every later local call gets the relevant tokens and a one-line component spec rather than rediscovering them.

### 4.4 Per-slice UI contract (replace Gherkin for UI slices)
Add a **UI slice variant** (`slice-ui-template.md`) with:
- Route and component(s) in scope
- Viewports and tolerances (default ±1 px for lengths, ±2 px for box position, 0 for color, ≤0.5% pixel diff per band)
- Element map: `name → reference selector → app selector (data-testid)`. Text elements can be **auto-paired by matching normalized text**, which saves manual mapping.
- Reference artifacts (paths, not content)
- Acceptance: "visual diff within tolerance at all viewports" plus 1–3 behavioral Gherkin scenarios if the component is interactive

Convention: components expose `data-testid` on landmarks, and the rule file says so.

### 4.5 The visual gate: `verify-ui.ps1` (Stage U3)
1. `dotnet build -warnaserror` (the existing gate).
2. Start the **Blazor Server host** (`*.Web`). It renders the same Razor Class Library (RCL) as MAUI.
3. Capture the same routes and viewports and compare them to the reference.
4. Write `.ai/last-ui-diff.txt` (hard-capped at about 60 lines):
   - **Divergences in document order, first first.** Layout drift cascades, so fix top-down, one or two divergences per pass.
   - Style diffs (`property expected actual`) from the JSON compare.
   - Per-band pixel-diff percentages to localize problems.
   - A score. Exit code 0 only if everything is within tolerance.
5. Save heat-map and crop PNGs for escalation only. Never send them to local models by default.

Also run these cheap deterministic checks in the same pass:
- **stylelint** on `*.css` and `*.razor.css` (catches typos, unknown properties, duplicate selectors; needs Node)
- **axe-core** accessibility via `Deque.AxeCore.Playwright` (contrast and labels)
- **Console errors and failed requests** (missing fonts and images show up here)

### 4.6 The local repair loop (Stage U4)
Use a **monotonic-progress rule** instead of a flat "2 retries":

```
for i in 1..5:
    run verify-ui   -> score_i
    if pass: done
    if i >= 3 and score_i is not better than score_(i-2): stop  (stalled)
    local model patches the first 1–2 divergences only
    re-run verify-ui; if it made things worse -> git checkout that file, count as a failed attempt
if stalled or i == 5: escalate (Section 4.7)
```

Prompt payload per iteration (about 1.5–3k tokens):
- Constitution, plus the lessons file (about 300 tokens each)
- The relevant token and component lines only
- The single component's `.razor` and `.razor.css`
- The first divergences, with the reference values from `elements.json` for just those elements

Run it with `qwen3.5:9b` (`think:false`) or the winner of your bake-off. Run it as a script loop, not as an agent chat, so frontier tokens stay at zero.

### 4.7 Escalation packet (to T2, then T1)
Before spending frontier tokens, auto-build `.ai/escalation.md` with:
- The slice's UI contract
- Latest `last-ui-diff.txt` and the diffs of the failed local attempts (not full files)
- **Only the cropped reference and actual PNGs** around the first divergence, not full-page images
- The component files that are in scope

Ask the frontier model for **a unified diff only, no prose**, to limit output tokens. If T2 doesn't fix it, **change tactics** instead of repeating: use T1 once, or ask a human (you) to pin down which of the two renders is wrong.

### 4.8 Regression lock (fixes the "fix A, break B" problem)
When a section passes, record its element boxes and per-band diffs as a **passed baseline** (`.ai/ui/locked/<route>.json`). `verify-ui` always re-checks every locked section and fails fast if one regresses, naming the section and the change that caused it. This is a plain deterministic check and removes a large share of repeat passes.

### 4.9 Checking MAUI parity
- **Windows (WebView2 is Chromium):** the Playwright Chromium render on the Blazor Server host is an accurate proxy. For a real check, launch the MAUI app with `WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS=--remote-debugging-port=9222` and attach Playwright over CDP, so the real host is diffed too (advanced; add later).
- **Android WebView:** emulate with Playwright's mobile device profile (e.g. 412×915, deviceScaleFactor ≈ 2.6) as the proxy.
- Do a short manual device check at each milestone. Rules such as `env(safe-area-inset-*)`, `100dvh` and fonts are the usual differences.

---

## 5. Skills, rules and templates to add or change

### 5.1 New skills (`templates/.agents/skills/`)

| Skill | Purpose | Notes |
|---|---|---|
| **`ui-fidelity`** | Procedure for the loop in Section 4: which scripts to run, order, stop and escalate rules. | Keep it under 150 lines. The agent should *run scripts*, not re-derive logic. |
| **`css-debug-playbook`** | A checklist of known Blazor-vs-Astro pitfalls (5.3). | Local model reads it on a failed diff. Keep it compact so it fits in 8k. |
| **`ui-reference-capture`** | How to run Stage U0 and refresh the reference after the live site changes. | Small. |
| **`escalation-brief`** | Builds the smallest packet for T2/T1 (Section 4.7). | Enforce "unified diff only". |
| **`lessons-learned`** | After any escalation, append a one-line generalized rule to `.ai/lessons.md`, and prune it. | Cap at about 300 tokens. Included in local prompts. |

### 5.2 Changes to existing files
- **`pipeline-guide`**: Add a **track detector**. If a slice is `Type: UI`, route to Stages U0–U4. Otherwise route to the existing 1–6.
- **`feature-slice`**: Mark Steps 2–3 (tests, implement) as logic-only. Add a pointer to `ui-fidelity` for UI slices.
- **`slice-template.md`**: Add `Type: Logic | UI`. Make `Risk` for UI slices depend on *whether the visual gate passed*, not "CSS is low risk".
- **`blazor-maui-ui.md`**: Add the fidelity rules from 5.3 and the `data-testid` convention. It currently has architecture rules but no fidelity rules.
- **`constitution.md`**: Add one line: *"UI work is verified by `verify-ui.ps1`, not by tests."* Keep it under the 300-token cap.
- **`AGENTS.md`**: Document the U-track, model assignments and the escalation budget.
- **`deploy-pipeline.ps1`**: Copy the new skills and `.ai/ui` scripts. The directory list is hard-coded, so update it.

### 5.3 Pitfall checklist for the `css-debug-playbook` and UI rules
These are common causes of "close but not right". Check each against your app.

1. **CSS isolation scope.** `.razor.css` styles apply only to that component's own elements. Elements rendered by a child component need `::deep`. This is the most frequent cause of "my style isn't applying".
2. **Leftover template CSS.** The Blazor template ships Bootstrap, `h1:focus`, `#blazor-error-ui`, `.content` padding and `app.css` defaults that alter spacing and fonts. Remove or neutralize them. Your rules already say no Bootstrap, so verify it's actually gone from `App.razor`/layout.
3. **Global reset parity.** Astro sites usually carry their own reset or base styles. Copy the reference's `box-sizing`, `html` font-size, body line-height and heading margins, otherwise every element is a little off.
4. **Fonts.** Self-host the exact font files and weights, with matching `font-display`. A fallback font looks nearly right but shifts line-wrapping and the layout below it.
5. **Extra wrapper elements.** Blazor layouts and `ErrorBoundary` add wrappers that change `>` selectors and flex/grid direct-children behavior.
6. **Units and viewport.** `100vh` is unreliable on Android WebView; prefer `100dvh` or flex-based sizing. Use `env(safe-area-inset-*)` for notches.
7. **Images and SVG.** Match intrinsic size, `object-fit`, aspect-ratio and `srcset` behavior. Astro often emits optimized images with explicit width/height.
8. **Hover/focus/active states and transitions.** Capture them in the reference when they matter.
9. **Scoped attribute artifacts.** If CSS was copied from the reference, strip `[data-astro-cid-*]` selectors.
10. **Dark mode and `prefers-reduced-motion`.** Decide whether you match them. Pin them in the reference capture.

---

## 6. Revised pipeline

### 6.1 Two tracks

```mermaid
flowchart TD
    A["Slice type?"] -->|Logic| L["Existing Stages 1-6"]
    A -->|UI| U0["U0: Reference capture (script, 0 tokens, once)"]
    U0 --> U1["U1: Design-system synthesis (T2, once per project)"]
    U1 --> U2["U2: UI slice spec + element map"]
    U2 --> U3["U3: Implement (local 7B/9B, explicit values)"]
    U3 --> V["verify-ui.ps1: build + stylelint + visual diff + regression lock"]
    V -->|"within tolerance"| R["Pass-1 review (local, different family)"]
    V -->|"fail"| F["Local patch (first divergences only, think:false)"]
    F --> V
    V -->|"stalled / over budget"| E["Escalate: T2 with crops, diff-only output"]
    E --> V
    R --> C["Commit, lock baseline, update lessons.md"]
```

### 6.2 Model routing (proposed)

| Stage | Task | Model |
|---|---|---|
| U0 | Reference capture | Script only |
| U1 | Design-system synthesis | **T2**, vision-capable (once per project) |
| U2 | UI slice spec | T2 or T3. Often mostly templated from `elements.json`. |
| U3 | Implement component | `qwen2.5-coder:7b` (or bake-off winner), explicit values |
| V | Visual and CSS gate | Deterministic |
| U4 | Patch | `qwen3.5:9b` `think:false` (or bake-off winner) |
| Pass-1 | Review | `gemma4:e4b`, then `qwen3.5:9b` if you want two reviewers |
| Escalation | Stalled loop | T2 first, T1 on a second escalation, diff-only output |
| Bookkeeping | Summaries, commit messages, lessons | `qwen3.5:4b` |

### 6.3 Model bake-off (cheap, local, do this before committing to routing)
1. Pick 5 UI tasks from your real app (a header, a card grid, a form, a footer, a responsive nav).
2. For each candidate model, run the U4 loop from the same starting state with the same prompts.
3. Record: iterations to pass, tokens, wall time, whether it regressed locked sections.
4. Candidates: `qwen2.5-coder:7b`, `qwen3.5:9b` (think off), `qwen3.5:4b`, `gemma4:e4b`, optionally `qwen2.5-coder:14b` (offloaded).
5. Pick the routing from data. The result may differ from my guesses above.

### 6.4 Escalation budget
- Per UI slice: at most **1 T2 escalation**, and at most **1 T1 escalation** per milestone.
- When the budget is exhausted, stop and ask the human instead of looping more. Burned budget usually means the spec or the reference is wrong, not the code.
- Log each escalation to `.ai/ledger.csv` (see 7.5).

---

## 7. Code-quality loops to add

| # | Loop | Cost | What it catches |
|---|---|---|---|
| 7.1 | **Visual-fidelity loop** (Section 4) | 0 frontier tokens | Layout, spacing, fonts, colors, responsive drift, regressions |
| 7.2 | **CSS lint gate** (`stylelint` + `stylelint-config-standard`) | 0 | CSS typos, invalid values, duplicates, specificity problems |
| 7.3 | **Static analysis gate.** Extend `Directory.Build.props` with analyzers such as Roslynator, Meziantou.Analyzer and the .NET analyzers at `AnalysisMode=All` or a curated subset. Run `verify-slice.ps1 -FormatCheck` by default. | 0 | Code smells and API misuse before any LLM reviews the code |
| 7.4 | **Structured review loop.** Make Pass-1 emit a fixed JSON/checklist (rule ID, file, line, severity). Run it with two model families. Gate on "no `High` findings". | Local only | Reviewer rambling; the runner can parse and apply the result |
| 7.5 | **Token ledger.** `run-stage.ps1` appends `date, slice, stage, model, prompt_tokens, output_tokens` to `.ai/ledger.csv`. Record frontier escalations by hand or via a helper. | 0 | Shows where tokens go, so tuning isn't guesswork. Do this first. |
| 7.6 | **Lessons file (`.ai/lessons.md`).** After every escalation, add one generalized line. Include it in local prompts, with a cap of about 300 tokens. | Tiny | Repeat mistakes (D7) |
| 7.7 | **Accessibility pass** (axe-core via Playwright) | 0 | Contrast, missing labels, tap targets (matches your 44px rule) |
| 7.8 | **Coverage threshold** (coverlet) and optional **mutation testing** (Stryker.NET) for logic slices | 0 (slow) | Hollow tests, which matter most because small local models write them |
| 7.9 | **Truncation guard.** Fail if `prompt_eval_count` is within about 5% of `num_ctx`. | 0 | Ollama truncates silently; the constitution may get cut |
| 7.10 | **Pre-commit hook** running `verify-slice.ps1` and `verify-ui.ps1` | 0 | Commits that skip the gates |

---

## 8. Concrete issues in `.ai/run-stage.ps1`

| # | Issue | Fix |
|---|---|---|
| 1 | **No `think` control.** Qwen3.5 thinks by default. Thinking tokens count against `num_ctx` and can leave no room for the answer. | Add `think = $false` to the request body for Fix, Review and UI patch stages. Keep thinking on for one-off hard problems only. Cap output with `options.num_predict`. |
| 2 | **Every target file is fenced as ```` ```csharp ````** (line 125). `.razor`, `.css` and `.razor.css` get the wrong hint. | Map extension → language (`.cs`→csharp, `.razor`→razor, `.css`→css, `.json`→json). |
| 3 | **Over-budget input only warns.** Ollama then truncates silently, and the model may lose the constitution. | Fail (or auto-trim) when the estimate exceeds the budget. After the call, check `prompt_eval_count` vs `num_ctx`. |
| 4 | **Token estimator uses 3.8 chars/token.** CSS and Razor tokenize worse. | Use about 3.0–3.3 for `.css`/`.razor` content. Prefer Ollama's own `prompt_eval_count` once you have the first reading. |
| 5 | **Stage list is fixed** (`Tests, Implement, Fix, Review`). | Add `UiImplement` and `UiFix`. They take `-UiDiff .ai\last-ui-diff.txt` and `-Tokens` and `-ComponentFiles` parameters. |
| 6 | **No model output apply step.** Output is printed for a human or agent to copy. | Add `-Apply`. Parse `### path` + fenced block pairs, back up the originals (or require a clean `git status`), write the files, and print only a summary. |
| 7 | **Full response printed to the console.** If the Antigravity agent runs the script, Gemini ingests all of it. | Default to writing to `-OutputPath` and printing only the path, token counts and a one-line status. Use `-Apply` to avoid pasting code through the frontier model. Check your setup to confirm whether this leak applies. |
| 8 | **No determinism or caching options.** | Set `options.seed`, and set `keep_alive` so models stay loaded within a loop. Reuse a stable prompt prefix. |
| 9 | **No ledger.** | Append usage to `.ai/ledger.csv` (see 7.5). |
| 10 | **Prompt rules are partly duplicated** between `run-stage.ps1`, the constitution and the rules files. They can drift. | Single-source the system prompt from the constitution. |

Suggested minimal change for items 1–2:

```powershell
# request body
$body = @{
    model    = $model
    stream   = $false
    think    = $false                # skip for stages where you want reasoning
    options  = @{ num_ctx = $maxNumCtx; temperature = 0.2; num_predict = 2048; seed = 42 }
    messages = @(...)
}

# fence language by extension
$lang = switch ([IO.Path]::GetExtension($file).ToLower()) {
    '.cs' { 'csharp' } '.razor' { 'razor' } '.css' { 'css' } '.json' { 'json' } default { 'text' }
}
```

---

## 9. Token-spend principles

1. **Frontier models write specs and judge hard cases. Scripts and local models do the loops.**
2. **Short chats.** Start a fresh chat per slice (already in your flow) and per escalation. Re-billing a long chat each turn costs more than anything else.
3. **Send diffs, not files.** Ask for a unified diff as output. Avoid asking models to restate whole files.
4. **Crops, not full-page screenshots,** for frontier vision calls.
5. **Don't ask the frontier model to read tool output you can summarize** with a script or `qwen3.5:4b`.
6. **Give the reference values, not the picture,** to local models.
7. **Budget escalations** (Section 6.4) and review the ledger weekly.
8. **Expected effect:** the main saving should come from UI slices needing about one frontier call instead of several. I have no measurements for your project. The ledger (7.5) is how you'll know. Establish a baseline for 1–2 slices *before* changing anything else.

---

## 10. Suggested rollout (highest return first)

| Phase | Work | Frontier tokens | Effort |
|---|---|---|---|
| **0 — Measure** | Add the ledger (7.5). Record passes and escalations for your next 2 UI sections. | 0 | Small |
| **1 — Cheap fixes** | `run-stage.ps1` items 1–4 (think off, fence language, budget enforcement, estimator). Add `lessons.md`. Add the CSS pitfall rules (5.3). | 0 | Small |
| **2 — Capture** | Stage U0 reference capture. Run U1 design-system synthesis once for the app. | One T2 call | Medium |
| **3 — Visual gate** | `verify-ui.ps1` with the diff report, stylelint and the regression lock. Add the UI slice template and `ui-fidelity` skill. | 0 | Medium–Large |
| **4 — Local loop** | `UiImplement`/`UiFix` stages, `-Apply`, monotonic-progress loop script. | 0 | Medium |
| **5 — Models** | Run the bake-off (6.3) and set final routing. Add `gemma4:e4b` as a second reviewer. | 0 | Small |
| **6 — Polish** | Axe, coverage and mutation testing, pre-commit hook, CDP attach to real WebView2, escalation-packet script. | 0 | Optional |

> [!TIP]
> Phase 1 plus Phase 3 is the minimum that changes the story. Phase 3 is the one that stops the "several passes" loop.

---

## Appendix A — Sketch: computed-style extraction

Run in the page context through Playwright `EvaluateAsync`. **Untested sketch.**

```javascript
() => {
  const props = [
    'display','position','width','height',
    'margin-top','margin-right','margin-bottom','margin-left',
    'padding-top','padding-right','padding-bottom','padding-left',
    'font-family','font-size','font-weight','line-height','letter-spacing','text-align',
    'color','background-color','border-top-width','border-top-color','border-radius','box-shadow',
    'gap','grid-template-columns','flex-direction','justify-content','align-items','object-fit'
  ];
  const sel = 'header,nav,main,section,article,aside,footer,h1,h2,h3,h4,h5,h6,p,a,button,img,li,input,label';
  return [...document.querySelectorAll(sel)].map((el, i) => {
    const cs = getComputedStyle(el);
    const r = el.getBoundingClientRect();
    return {
      i, tag: el.tagName.toLowerCase(),
      text: (el.textContent || '').trim().replace(/\s+/g, ' ').slice(0, 60),
      box: { x: Math.round(r.x), y: Math.round(r.y + scrollY), w: Math.round(r.width), h: Math.round(r.height) },
      style: Object.fromEntries(props.map(p => [p, cs.getPropertyValue(p)]))
    };
  });
}
```

Pair reference and app elements by `tag + normalized text`, falling back to `data-testid`. Report only properties that differ beyond tolerance.

## Appendix B — Sketch: capture settings for determinism

```csharp
// Microsoft.Playwright — untested sketch
var ctx = await browser.NewContextAsync(new() {
    ViewportSize = new() { Width = 1280, Height = 800 },
    ColorScheme = ColorScheme.Light,
    ReducedMotion = ReducedMotion.Reduce,
    DeviceScaleFactor = 1
});
var page = await ctx.NewPageAsync();
await page.GotoAsync(url, new() { WaitUntil = WaitUntilState.NetworkIdle });
await page.EvaluateAsync("document.fonts.ready");
await page.AddStyleTagAsync(new() { Content = "*,*::before,*::after{animation:none!important;transition:none!important;caret-color:transparent!important}" });
await page.ScreenshotAsync(new() { Path = "...", FullPage = true });
```

Keep the same Chromium version for the reference and the app runs. Re-capture the reference only on purpose.

## Appendix C — UI slice template (sketch)

```markdown
# Slice XX: <Section name> (UI)
- **Type**: UI
- **Status**: Draft | Ready | In Progress | In Review | Done
- **Route(s)**: /
- **Viewports**: 375, 768, 1280
- **Tolerance**: lengths ±1px, box ±2px, color exact, band diff ≤0.5%

## Scope & Target Files
- `src/<App>.Shared.UI/Components/<Name>.razor`
- `src/<App>.Shared.UI/Components/<Name>.razor.css`

## Reference
- `.ai/ui/reference/<route>/<viewport>.png`
- `.ai/ui/reference/<route>/elements.json`
- Tokens used: --color-brand, --space-4, --font-heading

## Element map
| name | reference selector | app selector |
|---|---|---|
| hero-title | main h1 | [data-testid=hero-title] |

## Acceptance
- [ ] `verify-ui.ps1` green at all viewports
- [ ] Locked sections unchanged
- [ ] (interactive only) Gherkin scenarios 1–3

## Budget
- Local iterations ≤ 5, stalled = escalate once (T2)
```

## Appendix D — Verification checklist before you adopt these changes
- [ ] `ollama show qwen3.5:9b` and `ollama show gemma4:e4b` list image input if you plan to use vision.
- [ ] `ollama ps` shows 100% GPU for your `num_ctx` choice.
- [ ] A baseline of passes and tokens exists for at least 1–2 UI sections.
- [ ] The Antigravity agent's cost per slice has been measured, including whether it reads local output.
- [ ] You are allowed to copy the production site's assets and fonts (check font licenses).
- [ ] The production URL, sitemap and any login or cookie-banner behavior are noted for the capture script.

