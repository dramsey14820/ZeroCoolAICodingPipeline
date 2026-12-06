# UI-fidelity fixture

A self-contained end-to-end test for the UI tooling (no .NET app or internet needed):

- `reference-site/` - Astro-like "production" site (hashed `/_astro` CSS, scoped `data-astro-cid-*` selectors, `:root` tokens, `@font-face`, sitemap).
- `app-site/` - the "app", rebuilt with different markup/classes and **planted CSS defects** (h1 size/margin, hero padding, grid gap, card radius, button colors).
- `serve.mjs` - static server (`node serve.mjs reference 4310`, `node serve.mjs app 4311`).
- `setup-sandbox.ps1` - creates a throw-away git repo, deploys the pipeline into it, copies the fixture, installs npm/Playwright.

```powershell
.\tests\ui-fixture\setup-sandbox.ps1 -Path C:\temp\zc-e2e
cd C:\temp\zc-e2e
Start-Process node -ArgumentList 'fixture\serve.mjs','reference','4310'      # keep running
.\.ai\ui\capture-reference.ps1
.\.ai\ui\verify-ui.ps1                                                       # FAIL: planted defects listed root-cause first
.\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-01.md                       # local model repairs fixture\app-site\styles\app.css
```

Expected: the gate lists the planted defects; the loop (with Ollama + `qwen3.5:9b`) converges or, if it stalls, writes `.ai\escalation.md`.

