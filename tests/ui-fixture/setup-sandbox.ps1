<#
.SYNOPSIS
    Builds a throw-away git repo that exercises the UI pipeline end-to-end against the local fixture sites.

.DESCRIPTION
    1. git init <Path>, deploy the pipeline templates into it
    2. copy tests\ui-fixture (reference "production" site + deliberately wrong "app")
    3. write a fixture ui.config.json and a UI slice targeting the app stylesheet
    4. npm install + Playwright browser (skip with -SkipSetup when already done)
    5. commit as the starting point

    Then run (in separate terminals / steps):
      node fixture\serve.mjs reference 4310          # keep running
      .\.ai\ui\capture-reference.ps1
      .\.ai\ui\verify-ui.ps1                          # FAIL (planted defects)
      .\.ai\ui\ui-loop.ps1 -SlicePath .ai\slices\slice-01.md   # local model fixes the CSS
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$Path,
    [switch]$SkipSetup
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$repo = Split-Path -Parent $repo

New-Item -ItemType Directory -Force -Path $Path | Out-Null
$Path = (Resolve-Path $Path).Path
Push-Location $Path
try {
    if (-not (Test-Path .git)) { git init -q -b main; git config user.email 'fixture@example.com'; git config user.name 'fixture' }
    & "$repo\deploy-pipeline.ps1" -TargetRepoPath $Path -NoReferenceSite | Out-Null
    Copy-Item -Path "$PSScriptRoot\reference-site", "$PSScriptRoot\app-site", "$PSScriptRoot\serve.mjs" -Destination (New-Item -ItemType Directory -Force -Path "$Path\fixture").FullName -Recurse -Force

    $cfg = @'
{
  "enabled": true,
  "referenceUrl": "http://localhost:4310",
  "appUrl": "http://localhost:4311",
  "app": { "start": "node fixture/serve.mjs app 4311", "cwd": ".", "readyPath": "/", "timeoutSec": 30 },
  "build": { "enabled": false },
  "interactions": [ { "route": "/", "viewport": "desktop", "name": "cta-hover", "action": "hover", "selector": ".btn", "appSelector": ".cta" } ]
}
'@
    [System.IO.File]::WriteAllText("$Path\.ai\ui\ui.config.json", $cfg, (New-Object System.Text.UTF8Encoding($false)))

    $slice = @'
# Slice 01: Fixture landing page (UI)

- **Type**: `UI`
- **Status**: `Ready`
- **Risk**: `Low`

## 1. Scope & Target Files
### In Scope
- Make the app stylesheet match the reference site (colors, spacing, radii, type).
### Target Files
- `fixture/app-site/styles/app.css`

## 2. Reference & Scope
- **Route(s)**: `/`, `/about`
- **Scope blocks**: whole page
'@
    [System.IO.File]::WriteAllText("$Path\.ai\slices\slice-01.md", $slice, (New-Object System.Text.UTF8Encoding($false)))

    if (-not $SkipSetup) { & "$Path\.ai\ui\setup-ui.ps1" }

    git add -A | Out-Null
    git commit -q -m 'fixture: starting point' 2>$null
    Write-Host "Sandbox ready at $Path" -ForegroundColor Green
} finally { Pop-Location }

