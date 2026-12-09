<#
.SYNOPSIS
  Installs the QA agents into your project (or into VS Code for every project), then runs the
  preflight check. No admin rights needed.

.EXAMPLE
  # In your project folder, for GitHub Copilot (the default):
  irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1 | iex

.EXAMPLE
  # With options (install once for every project, or for Claude Code, or both):
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1))) -Scope user
  & ([scriptblock]::Create((irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1))) -Client claude

.PARAMETER Client   copilot (default) | claude | both
.PARAMETER Scope    project (default: files go into the project, commit them for your team) |
                    user (Copilot only: agents available in every VS Code project on this computer)
.PARAMETER Target   project folder (default: current folder)
.PARAMETER Force    replace files that differ from the released version (yours are kept as .bak)
.PARAMETER Ref      branch or tag to install from (default main), for example v1.2.0
.PARAMETER Example  also copy the fictional personal-loan BRD and test cases into qa\ to try the reviewer
.PARAMETER SkipPreflight  do not run the readiness check at the end
#>
param(
    [ValidateSet('copilot', 'claude', 'both')] [string] $Client = 'copilot',
    [ValidateSet('project', 'user')] [string] $Scope = 'project',
    [string] $Target = (Get-Location).Path,
    [switch] $Force,
    [string] $Ref = 'main',
    [switch] $Example,
    [switch] $SkipPreflight
)

$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
$Repo = "https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/$Ref"
$Utf8 = New-Object System.Text.UTF8Encoding($false)   # no BOM: JSON readers reject it

if ($Scope -eq 'user' -and $Example) { throw '-Example needs a project: run it without -Scope user.' }
if ($Scope -eq 'user' -and $Client -ne 'copilot') { throw '-Scope user is for GitHub Copilot only. Claude Code agents are installed per project.' }
if (-not (Test-Path $Target -PathType Container)) { throw "Target folder not found: $Target" }
$Target = (Resolve-Path $Target).Path

# Source: a local clone when this script runs from one, otherwise GitHub.
$Local = if ($PSCommandPath) { Split-Path -Parent $PSCommandPath } else { $null }
$UseLocal = $Local -and (Test-Path (Join-Path $Local 'manifest.txt'))
function Get-SourceText([string] $Path) {
    if ($UseLocal) { return [IO.File]::ReadAllText((Join-Path $Local $Path)) }
    try { return (Invoke-WebRequest -Uri "$Repo/$Path" -UseBasicParsing -TimeoutSec 60).Content }
    catch {
        throw "Cannot download $Path from GitHub ($($_.Exception.Message)).`n" +
        "Behind a company proxy or SSL inspection? Clone the repository instead and run .\install.ps1 from it:`n" +
        "  git clone https://github.com/sachisahoo987/QA-AI-AGENTS-MCP.git"
    }
}

$UserDir = Join-Path $env:APPDATA 'Code\User'
function Get-Destination([string] $Component, [string] $Path) {
    if ($Scope -eq 'user') {
        switch ($Component) {
            'copilot' { return Join-Path $UserDir ('prompts\' + (Split-Path $Path -Leaf)) }
            'knowledge' { return Join-Path $UserDir ('qa-knowledge\' + (Split-Path $Path -Leaf)) }  # keeps ../qa-knowledge links valid
            'copilot-mcp' { return Join-Path $UserDir 'mcp.json' }
        }
    }
    if ($Component -eq 'example') { $Path = $Path -replace '^examples/lending-brd-review/', '' }
    return Join-Path $Target ($Path -replace '/', '\')
}

$Components = switch ($Client) {
    'copilot' { @('copilot', 'copilot-mcp', 'knowledge') }
    'claude' { @('claude', 'claude-mcp', 'knowledge') }
    'both' { @('copilot', 'copilot-mcp', 'claude', 'claude-mcp', 'knowledge') }
}

if ($Example) { $Components = @($Components) + 'example' }
Write-Host "Installing QA agents for $Client ($Scope scope) from $(if ($UseLocal) { $Local } else { "GitHub ($Ref)" })"
Write-Host "Into: $(if ($Scope -eq 'user') { $UserDir } else { $Target })`n"

$manifest = (Get-SourceText 'manifest.txt') -split "`r?`n" | Where-Object { $_ -and -not $_.StartsWith('#') }
$stats = @{ added = 0; updated = 0; same = 0; kept = 0 }
$mcpNotes = @()

foreach ($line in $manifest) {
    $component, $path = $line -split ' ', 2
    if ($component -notin $Components) { continue }
    $dest = Get-Destination $component $path
    $text = Get-SourceText $path
    New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null

    if ($component -like '*-mcp' -and (Test-Path $dest)) {
        # Merge our servers into the existing MCP configuration instead of replacing it.
        $key = if ($component -eq 'copilot-mcp') { 'servers' } else { 'mcpServers' }
        try {
            $mine = Get-Content $dest -Raw | ConvertFrom-Json
            $ours = $text | ConvertFrom-Json
            if (-not $mine.$key) { $mine | Add-Member -NotePropertyName $key -NotePropertyValue ([pscustomobject]@{}) }
            $added = @()
            foreach ($server in $ours.$key.PSObject.Properties) {
                if (-not $mine.$key.PSObject.Properties[$server.Name]) {
                    $mine.$key | Add-Member -NotePropertyName $server.Name -NotePropertyValue $server.Value; $added += $server.Name
                }
            }
            if ($ours.inputs) {
                if (-not $mine.inputs) { $mine | Add-Member -NotePropertyName inputs -NotePropertyValue @() }
                foreach ($entry in $ours.inputs) { if (-not ($mine.inputs | Where-Object { $_.id -eq $entry.id })) { $mine.inputs = @($mine.inputs) + $entry } }
            }
            if ($added) {
                Copy-Item $dest "$dest.bak" -Force
                [IO.File]::WriteAllText($dest, ($mine | ConvertTo-Json -Depth 20), $Utf8)
                Write-Host "  merged   $dest  (+ $($added -join ', '); previous file saved as .bak)"; $stats.updated++
            } else { Write-Host "  same     $dest  (all servers already present)"; $stats.same++ }
        } catch {
            $mcpNotes += "$dest has comments or is not plain JSON, so it was not changed. Add the servers from $Repo/$path"
            Write-Host "  kept     $dest  (could not merge safely, see the note below)"; $stats.kept++
        }
        continue
    }

    if (Test-Path $dest) {
        $current = [IO.File]::ReadAllText($dest)
        if (($current -replace "`r`n", "`n") -eq ($text -replace "`r`n", "`n")) { $stats.same++; continue }
        if (-not $Force) { Write-Host "  kept     $dest  (yours differs; -Force replaces it and keeps .bak)"; $stats.kept++; continue }
        Copy-Item $dest "$dest.bak" -Force
        [IO.File]::WriteAllText($dest, $text, $Utf8); Write-Host "  updated  $dest"; $stats.updated++
    } else {
        [IO.File]::WriteAllText($dest, $text, $Utf8); Write-Host "  added    $dest"; $stats.added++
    }
}

Write-Host "`nDone: $($stats.added) added, $($stats.updated) updated, $($stats.same) already up to date, $($stats.kept) kept as yours."
foreach ($note in $mcpNotes) { Write-Host "NOTE: $note" -ForegroundColor Yellow }

if (-not $SkipPreflight) {
    Write-Host "`nChecking this computer...`n"
    $preflight = Join-Path ([IO.Path]::GetTempPath()) 'qa-agents-preflight.ps1'
    [IO.File]::WriteAllText($preflight, (Get-SourceText 'scripts/preflight.ps1'), (New-Object System.Text.UTF8Encoding($true)))
    $clientArg = if ($Client -eq 'both') { 'any' } else { $Client }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $preflight -Client $clientArg -Project $Target
    $code = $LASTEXITCODE
    Remove-Item $preflight -ErrorAction SilentlyContinue
}

Write-Host @"

Next steps
  1. Open the project in VS Code$(if ($Client -ne 'claude') { ' and open Copilot Chat' }).
  2. Put requirement documents (BRD, sign-off, change requests) in qa\requirements\
     and test cases in qa\test-cases\  (Word, PDF, Excel, PowerPoint, CSV ... all work).
  3. Type /review-test-cases   (or pick an agent in the agent dropdown).
  Guide: https://github.com/sachisahoo987/QA-AI-AGENTS-MCP/blob/main/docs/GETTING_STARTED.md
"@
