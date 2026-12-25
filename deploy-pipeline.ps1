<#
.SYNOPSIS
    Deploys the ZeroCool AI Coding Pipeline templates into a target repository.

.DESCRIPTION
    Creates the required .agents and .ai folder structure in the target repository
    and copies AGENTS.md, coding rules, feature-slice skill, constitution.md, and
    slice-template.md into place without overwriting existing slice-01.md+ files.

.PARAMETER TargetRepoPath
    Path to the target repository root directory.

.PARAMETER Force
    Overwrites preserved config files (.ai\constitution.md, Directory.Build.props, etc.).
    Existing slice-XX.md files (e.g., slice-01.md, slice-02.md) are NEVER overwritten.

.PARAMETER ReferenceUrl
    Optional URL of a live reference/example website to reverse-engineer for UI & styles.
    Verified for HTTP reachability before enabling UI comparison tasks in .ai\ui\ui.config.json.

.PARAMETER NoReferenceSite
    Explicitly disables UI reference-site comparison without prompting (greenfield UI mode).

.PARAMETER RunUiSetup
    Automatically runs .ai\ui\setup-ui.ps1 when an accessible ReferenceUrl is configured.

.PARAMETER UpdateModels
    Upgrades an existing .ai\models.json to the latest v4 routing (expert retries-exhausted tier, per-model
    temperature, nomic-embed-text embedding config, CommitMsg, upgraded CropCheck, non-Qwen Review3 fallback)
    without overwriting other preserved files like constitution.md or ui.config.json.
    Saves a backup of the previous file to .ai\models.json.bak before replacing.

.EXAMPLE
    .\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyDotNetApp"

.EXAMPLE
    .\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyDotNetApp" -UpdateModels

.EXAMPLE
    .\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyDotNetApp" -ReferenceUrl "https://example.com" -RunUiSetup

.EXAMPLE
    .\deploy-pipeline.ps1 -TargetRepoPath "C:\_GIT\MyDotNetApp" -NoReferenceSite
#>
[CmdletBinding(SupportsShouldProcess = $true)]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [ValidateNotNullOrEmpty()]
    [string]$TargetRepoPath,

    [Parameter(Mandatory = $false)]
    [switch]$Force,

    [Parameter(Mandatory = $false)]
    [string]$ReferenceUrl = '',

    [Parameter(Mandatory = $false)]
    [switch]$NoReferenceSite,

    [Parameter(Mandatory = $false)]
    [switch]$RunUiSetup,

    [Parameter(Mandatory = $false)]
    [switch]$UpdateModels
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'

$templatesRoot = Join-Path -Path $PSScriptRoot -ChildPath 'templates'

if (-not (Test-Path -Path $templatesRoot -PathType Container)) {
    throw "Templates directory not found at '$templatesRoot'."
}

if (-not (Test-Path -Path $TargetRepoPath -PathType Container)) {
    throw "Target repository path '$TargetRepoPath' does not exist or is not a directory."
}

$resolvedTarget = (Resolve-Path -Path $TargetRepoPath).Path

$directoriesToCreate = @(
    '.agents\rules',
    '.agents\skills\feature-slice',
    '.agents\skills\pipeline-guide',
    '.agents\skills\ui-fidelity',
    '.agents\skills\css-debug-playbook',
    '.agents\skills\ui-reference-capture',
    '.agents\skills\escalation-brief',
    '.agents\skills\lessons-learned',
    '.agents\skills\style-extraction',
    '.agents\skills\visual-verify',
    '.agents\skills\ui-fix',
    '.ai\slices',
    '.ai\ui\lib'
)

$createdDirs = [System.Collections.Generic.List[string]]::new()
$copiedFiles = [System.Collections.Generic.List[string]]::new()
$skippedFiles = [System.Collections.Generic.List[string]]::new()

Write-Host "Deploying ZeroCool AI Coding Pipeline to: $resolvedTarget" -ForegroundColor Cyan

# 1. Ensure required directories exist
foreach ($relDir in $directoriesToCreate) {
    $fullDir = Join-Path -Path $resolvedTarget -ChildPath $relDir
    if (-not (Test-Path -Path $fullDir -PathType Container)) {
        if ($PSCmdlet.ShouldProcess($fullDir, 'Create directory')) {
            New-Item -Path $fullDir -ItemType Directory -Force | Out-Null
            $createdDirs.Add($relDir)
        }
    }
}

# 2. Define exact template files to deploy (never touches existing slice-01.md+ files)
$filesToDeploy = @(
    @{ RelativePath = 'AGENTS.md';                                 PreserveIfExists = $false },
    @{ RelativePath = 'Directory.Build.props';                     PreserveIfExists = $true  },
    @{ RelativePath = '.editorconfig';                             PreserveIfExists = $true  },
    @{ RelativePath = '.agents\rules\csharp-standards.md';         PreserveIfExists = $false },
    @{ RelativePath = '.agents\rules\blazor-maui-ui.md';           PreserveIfExists = $false },
    @{ RelativePath = '.agents\rules\wix-maui-packaging.md';       PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\feature-slice\SKILL.md';     PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\pipeline-guide\SKILL.md';    PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\ui-fidelity\SKILL.md';       PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\css-debug-playbook\SKILL.md'; PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\ui-reference-capture\SKILL.md'; PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\escalation-brief\SKILL.md';  PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\lessons-learned\SKILL.md';   PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\style-extraction\SKILL.md';  PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\visual-verify\SKILL.md';      PreserveIfExists = $false },
    @{ RelativePath = '.agents\skills\ui-fix\SKILL.md';             PreserveIfExists = $false },
    @{ RelativePath = '.ai\constitution.md';                       PreserveIfExists = $true  },
    @{ RelativePath = '.ai\lessons.md';                            PreserveIfExists = $true  },
    @{ RelativePath = '.ai\models.json';                           PreserveIfExists = $true  },
    @{ RelativePath = '.ai\golden-slice-example.md';               PreserveIfExists = $false },
    @{ RelativePath = '.ai\run-stage.ps1';                         PreserveIfExists = $false },
    @{ RelativePath = '.ai\check-memory.ps1';                      PreserveIfExists = $false },
    @{ RelativePath = '.ai\embed-index.ps1';                       PreserveIfExists = $false },
    @{ RelativePath = '.ai\verify-slice.ps1';                      PreserveIfExists = $false },
    @{ RelativePath = '.ai\update-repo-map.ps1';                   PreserveIfExists = $false },
    @{ RelativePath = '.ai\install-hooks.ps1';                     PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\package.json';                       PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\ui.config.json';                     PreserveIfExists = $true  },
    @{ RelativePath = '.ai\ui\.stylelintrc.json';                  PreserveIfExists = $true  },
    @{ RelativePath = '.ai\ui\.gitignore';                         PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\common.ps1';                         PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\setup-ui.ps1';                       PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\capture-reference.ps1';              PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\capture-reference.mjs';              PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\verify-ui.ps1';                      PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\verify-ui.mjs';                      PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\ui-loop.ps1';                        PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\ui-bakeoff.ps1';                     PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\build-escalation.ps1';               PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\lib\common.mjs';                     PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\lib\assets.mjs';                     PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\lib\compare.mjs';                    PreserveIfExists = $false },
    @{ RelativePath = '.ai\ui\lib\pixels.mjs';                     PreserveIfExists = $false },
    @{ RelativePath = '.ai\slices\slice-template.md';              PreserveIfExists = $false },
    @{ RelativePath = '.ai\slices\slice-ui-template.md';           PreserveIfExists = $false }
)

foreach ($entry in $filesToDeploy) {
    $relPath = $entry.RelativePath
    $srcPath = Join-Path -Path $templatesRoot -ChildPath $relPath
    $dstPath = Join-Path -Path $resolvedTarget -ChildPath $relPath

    if (-not (Test-Path -Path $srcPath -PathType Leaf)) {
        throw "Required template file is missing: '$srcPath'."
    }

    # Explicit safety guard: never overwrite numbered slice files (slice-01.md, slice-02.md, etc.)
    $leafName = Split-Path -Path $dstPath -Leaf
    if ($leafName -match '^slice-\d+.*\.md$' -and (Test-Path -Path $dstPath -PathType Leaf)) {
        $skippedFiles.Add("$relPath (protected existing slice)")
        continue
    }

    if ($entry.PreserveIfExists -and -not $Force -and (Test-Path -Path $dstPath -PathType Leaf)) {
        if ($relPath -eq '.ai\models.json' -and $UpdateModels) {
            $backupPath = "$dstPath.bak"
            if ($PSCmdlet.ShouldProcess($dstPath, "Backup existing models.json to '$backupPath' and update to v4")) {
                Copy-Item -Path $dstPath -Destination $backupPath -Force
                Copy-Item -Path $srcPath -Destination $dstPath -Force
                $copiedFiles.Add('.ai\models.json (upgraded to v4 via -UpdateModels; previous saved to .ai\models.json.bak)')
            }
            continue
        }
        $skippedFiles.Add("$relPath (already exists; use -Force to overwrite)")
        continue
    }

    if ($PSCmdlet.ShouldProcess($dstPath, "Copy template '$relPath'")) {
        Copy-Item -Path $srcPath -Destination $dstPath -Force
        $copiedFiles.Add($relPath)
    }
}

# 2b. Keep generated/working files out of git in the target repo (idempotent)
$ignorePath = Join-Path -Path $resolvedTarget -ChildPath '.gitignore'
$ignoreMarker = '# ZeroCool AI Coding Pipeline (generated files)'
$ignoreBlock = @($ignoreMarker, '.ai/last-ui-diff.txt', '.ai/last-visual-diff.txt', '.ai/last-error.txt', '.ai/escalation.md', '.ai/out/', '.ai/repo-map.md', '.ai/index.json', '.ai/slice-context.md')
$existingIgnore = if (Test-Path -Path $ignorePath -PathType Leaf) { [System.IO.File]::ReadAllText($ignorePath) } else { '' }
if ($existingIgnore -notmatch [regex]::Escape($ignoreMarker)) {
    if ($PSCmdlet.ShouldProcess($ignorePath, 'Append pipeline ignore rules')) {
        $prefix = if ($existingIgnore -and -not $existingIgnore.EndsWith("`n")) { "`r`n" } else { '' }
        [System.IO.File]::AppendAllText($ignorePath, $prefix + "`r`n" + ($ignoreBlock -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
        $copiedFiles.Add('.gitignore (pipeline rules appended)')
    }
} else {
    # block already present (older deploy): append only the rules that are new in this version
    $have = @($existingIgnore -split "`r?`n" | ForEach-Object { $_.Trim() })
    $missing = @($ignoreBlock | Where-Object { $_ -ne $ignoreMarker -and $have -notcontains $_ })
    if ($missing.Count -gt 0 -and $PSCmdlet.ShouldProcess($ignorePath, 'Append new pipeline ignore rules')) {
        $prefix = if ($existingIgnore -and -not $existingIgnore.EndsWith("`n")) { "`r`n" } else { '' }
        [System.IO.File]::AppendAllText($ignorePath, $prefix + ($missing -join "`r`n") + "`r`n", (New-Object System.Text.UTF8Encoding($false)))
        $copiedFiles.Add(".gitignore (new rules appended: $($missing -join ', '))")
    }
}

# 3. Print deployment summary
Write-Host ""
Write-Host "Deployment complete." -ForegroundColor Green

if ($createdDirs.Count -gt 0) {
    Write-Host "Created directories:" -ForegroundColor Yellow
    foreach ($d in $createdDirs) { Write-Host "  + $d" }
}

if ($copiedFiles.Count -gt 0) {
    Write-Host "Copied files:" -ForegroundColor Yellow
    foreach ($f in $copiedFiles) { Write-Host "  + $f" }
}

if ($skippedFiles.Count -gt 0) {
    Write-Host "Preserved existing files:" -ForegroundColor DarkGray
    foreach ($s in $skippedFiles) { Write-Host "  - $s" }
}

$existingSlices = Get-ChildItem -Path (Join-Path -Path $resolvedTarget -ChildPath '.ai\slices') -Filter 'slice-*.md' -File -ErrorAction SilentlyContinue |
    Where-Object { $_.Name -match '^slice-\d+.*\.md$' }

if ($existingSlices) {
    Write-Host "Preserved numbered slices:" -ForegroundColor DarkGray
    foreach ($slice in $existingSlices) { Write-Host "  - .ai\slices\$($slice.Name)" }
}

# 3b. v4 notice: models.json is preserved on re-deploy, so a pre-v4 file lacks v4 routing (embedding, CommitMsg, expert tier)
$deployedModels = Join-Path -Path $resolvedTarget -ChildPath '.ai\models.json'
if ((Test-Path -Path $deployedModels -PathType Leaf) -and -not $WhatIfPreference) {
    $mtxt = [System.IO.File]::ReadAllText($deployedModels)
    if ($mtxt -notmatch '"fallbacks"' -or $mtxt -notmatch '"CommitMsg"' -or $mtxt -notmatch '"embedding"') {
        Write-Warning "Preserved .ai\models.json predates v4 (missing v4 embedding config, CommitMsg stage, or expert retries-exhausted routing)."
        if ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
            $ans = Read-Host 'Upgrade .ai\models.json to v4 now? (Your current file will be backed up to .ai\models.json.bak; other configs stay untouched) [y/N]'
            if ($ans -match '^\s*[yY]') {
                $srcModels = Join-Path -Path $templatesRoot -ChildPath '.ai\models.json'
                Copy-Item -Path $deployedModels -Destination "$deployedModels.bak" -Force
                Copy-Item -Path $srcModels -Destination $deployedModels -Force
                Write-Host "  Upgraded .ai\models.json to v4 (backup saved to .ai\models.json.bak)." -ForegroundColor Green
            } else {
                Write-Host "  Kept existing .ai\models.json. Re-run with -UpdateModels anytime to upgrade it." -ForegroundColor DarkGray
            }
        } else {
            Write-Host "  Re-run with -UpdateModels to upgrade .ai\models.json to v4 (backs up to .ai\models.json.bak; preserves constitution.md and ui.config.json)." -ForegroundColor Yellow
        }
    }
}

# 4. Configure optional reference website for UI reverse-engineering (only enabled when accessible)
$uiConfigPath = Join-Path -Path $resolvedTarget -ChildPath '.ai\ui\ui.config.json'
$uiEnabled = $false
$configuredUrl = ''

if (-not $WhatIfPreference -and (Test-Path -Path $uiConfigPath -PathType Leaf)) {
    $uiCfg = [System.IO.File]::ReadAllText($uiConfigPath, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
    $existingUrl = if ($uiCfg.PSObject.Properties['referenceUrl']) { ([string]$uiCfg.referenceUrl).Trim() } else { '' }
    $existingEnabled = if ($uiCfg.PSObject.Properties['enabled']) { [bool]$uiCfg.enabled } else { $false }

    $candidateUrl = ''
    if ($NoReferenceSite) {
        $candidateUrl = ''
    } elseif (-not [string]::IsNullOrWhiteSpace($ReferenceUrl)) {
        $candidateUrl = $ReferenceUrl.Trim()
    } elseif ($existingEnabled -and -not [string]::IsNullOrWhiteSpace($existingUrl) -and $existingUrl -notmatch 'YOUR-PRODUCTION-SITE') {
        $candidateUrl = $existingUrl
    } elseif ([Environment]::UserInteractive -and -not [Console]::IsInputRedirected) {
        Write-Host ""
        $ans = Read-Host 'Is there a live example/reference website URL to reverse-engineer for UI & styles? (Leave blank for None)'
        $candidateUrl = if ($null -ne $ans) { $ans.Trim() } else { '' }
    }

    if ([string]::IsNullOrWhiteSpace($candidateUrl)) {
        $uiEnabled = $false
        $configuredUrl = ''
    } else {
        if ($candidateUrl -notmatch '^https?://') { $candidateUrl = 'https://' + $candidateUrl }
        $configuredUrl = $candidateUrl
        Write-Host "Checking accessibility of reference website: $configuredUrl ..." -ForegroundColor Cyan
        try {
            $resp = Invoke-WebRequest -Uri $configuredUrl -Method Get -TimeoutSec 10 -UseBasicParsing -ErrorAction Stop
            if ([int]$resp.StatusCode -lt 400) {
                $uiEnabled = $true
                Write-Host "  Accessible (HTTP $([int]$resp.StatusCode)) - UI-fidelity comparison track ENABLED." -ForegroundColor Green
            } else {
                Write-Warning "Reference website returned HTTP $([int]$resp.StatusCode). UI comparison tasks will stay disabled until the site is accessible."
            }
        } catch {
            Write-Warning "Could not access '$configuredUrl' ($($_.Exception.Message)). UI comparison tasks will stay disabled until the site is accessible."
        }
    }

    if ($uiCfg.PSObject.Properties['enabled']) { $uiCfg.enabled = $uiEnabled }
    else { $uiCfg | Add-Member -NotePropertyName 'enabled' -NotePropertyValue $uiEnabled }
    $uiCfg.referenceUrl = $configuredUrl
    [System.IO.File]::WriteAllText($uiConfigPath, ($uiCfg | ConvertTo-Json -Depth 8), (New-Object System.Text.UTF8Encoding($false)))

    if ($uiEnabled -and $RunUiSetup) {
        Push-Location $resolvedTarget
        try { & (Join-Path $resolvedTarget '.ai\ui\setup-ui.ps1') } finally { Pop-Location }
    }
}

Write-Host ""
if ($uiEnabled) {
    Write-Host "Next steps (Reference website active: $configuredUrl):" -ForegroundColor Cyan
    if (-not $RunUiSetup) { Write-Host "  1. .\.ai\ui\setup-ui.ps1 [-OllamaTuning] [-PullModels]" }
    Write-Host "  2. Set appUrl & app.start in .ai\ui\ui.config.json (your *.Web Blazor Server project)"
    Write-Host "  3. .\.ai\ui\capture-reference.ps1 -FontsOut <Shared.UI>\wwwroot\fonts -CssOut <Shared.UI>\wwwroot\css"
    Write-Host "  4. Open the repo in Antigravity and say: ""Start the pipeline"""
} else {
    Write-Host "Next steps (No accessible reference website - UI comparison tasks skipped):" -ForegroundColor Cyan
    Write-Host "  1. Open the repo in Antigravity and say: ""Start the pipeline"""
    Write-Host "  (If you later want to match a live website, pass -ReferenceUrl <url> or set enabled=true + referenceUrl in .ai\ui\ui.config.json)"
}

