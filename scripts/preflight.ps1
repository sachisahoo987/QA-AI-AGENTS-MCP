<#
.SYNOPSIS
  Checks that this Windows machine and project are ready for the QA agents, and prints the fix
  for anything that is missing.

.DESCRIPTION
  Needs nothing installed beforehand (built-in Windows PowerShell 5.1 or PowerShell 7).
  Run it from the folder of the project that holds (or will hold) the agents:

    powershell -ExecutionPolicy Bypass -File scripts\preflight.ps1
    powershell -ExecutionPolicy Bypass -File scripts\preflight.ps1 -Client claude -Mysql

  -Client  copilot (default) | claude | any | none   which chat client you use
  -Mysql        also require uv/uvx for the MySQL MCP server
  -NoDocuments  you only use text files (.md, .csv): uv/uvx becomes optional
  -Project folder to check for agent files (default: current folder)

  Exit code 0 when nothing required failed, 1 otherwise. Warnings never fail the run.
#>
param(
    [ValidateSet('copilot', 'claude', 'any', 'none')] [string] $Client = 'copilot',
    [switch] $Mysql,
    [switch] $NoDocuments,
    [string] $Project = (Get-Location).Path
)

$NodeMajor = 20
$script:Failed = 0
$script:Warned = 0

function Write-Ok([string] $Name, [string] $Detail) { Write-Host "[OK  ] $Name$(if ($Detail) { ": $Detail" })" -ForegroundColor Green }
function Write-Issue([string] $Tag, [string] $Name, [string] $Detail, [string[]] $Fix) {
    $color = if ($Tag -eq 'FAIL') { 'Red' } else { 'Yellow' }
    Write-Host "[$Tag] ${Name}: $Detail" -ForegroundColor $color
    foreach ($line in $Fix) { Write-Host "         -> $line" }
    if ($Tag -eq 'FAIL') { $script:Failed++ } else { $script:Warned++ }
}
function Get-Exe([string] $Name) { Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 }
function Invoke-Quiet([string] $Exe, [string[]] $Arguments) {
    try { $out = & $Exe @Arguments 2>$null; if ($LASTEXITCODE -eq 0) { return ($out | Out-String).Trim() } } catch { }
    return $null
}

Write-Host "QA agents preflight (Windows) for $Project`n"

# --- operating system
$os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
Write-Ok 'Operating system' "$($os.Caption) $($os.Version) ($env:PROCESSOR_ARCHITECTURE)"

# --- git
$git = Get-Exe 'git'
if ($git) { Write-Ok 'git' (Invoke-Quiet $git.Source @('--version')) }
else { Write-Issue 'FAIL' 'git' 'not found' @('winget install --id Git.Git -e', 'then open a new terminal') }

# --- Node.js / npm / npx (every MCP server is started with npx)
$node = Get-Exe 'node'
$nodeFix = @("winget install --id OpenJS.NodeJS.LTS -e", 'then open a new terminal')
if (-not $node) {
    Write-Issue 'FAIL' 'Node.js' "not found (the MCP servers need Node.js $NodeMajor)" $nodeFix
} else {
    $version = Invoke-Quiet $node.Source @('--version')
    $major = if ($version -match '^v(\d+)') { [int] $Matches[1] } else { 0 }
    if ($major -lt $NodeMajor) {
        Write-Issue 'FAIL' 'Node.js' "$version; the MCP servers need $NodeMajor or newer" $nodeFix
    } else { Write-Ok 'Node.js' $version }
    if (-not (Get-Exe 'npx')) { Write-Issue 'FAIL' 'npx' 'not found next to Node.js' @('Reinstall Node.js: ' + $nodeFix[0]) }
    else { Write-Ok 'npx' 'found' }
}

# --- PowerShell script policy (blocks npx.ps1 typed in PowerShell)
$policy = Get-ExecutionPolicy
if ($policy -in @('Restricted', 'AllSigned')) {
    Write-Issue 'WARN' 'PowerShell execution policy' "$($policy): typing npx in PowerShell fails with 'running scripts is disabled'" @(
        'Set-ExecutionPolicy -Scope CurrentUser RemoteSigned',
        'or type npx.cmd instead of npx (VS Code and Claude Code are not affected)')
} else { Write-Ok 'PowerShell execution policy' "$policy" }

# --- npm registry (npx downloads the MCP servers on first start)
$npm = Get-Exe 'npm'
if ($npm) {
    if ($null -ne (Invoke-Quiet $npm.Source @('ping'))) { Write-Ok 'npm registry' 'reachable' }
    else {
        Write-Issue 'WARN' 'npm registry' 'not reachable; npx cannot download the MCP servers' @(
            'Behind a company proxy: npm config set proxy http://<proxy>:<port>',
            '                         npm config set https-proxy http://<proxy>:<port>',
            'SSL inspection (cert error): setx NODE_EXTRA_CA_CERTS C:\certs\company-root-ca.pem',
            'Or ask IT for the internal npm registry: npm config set registry <url>')
    }
}

# --- browser for the Playwright MCP server (uses installed Google Chrome by default)
$chromePaths = @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe",
    "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe",
    "$env:LOCALAPPDATA\Google\Chrome\Application\chrome.exe")
$edgePaths = @("${env:ProgramFiles(x86)}\Microsoft\Edge\Application\msedge.exe", "$env:ProgramFiles\Microsoft\Edge\Application\msedge.exe")
if ($chromePaths | Where-Object { Test-Path $_ }) { Write-Ok 'Browser for Playwright MCP' 'Google Chrome' }
elseif ($edgePaths | Where-Object { Test-Path $_ }) {
    Write-Issue 'WARN' 'Browser for Playwright MCP' 'Google Chrome not found; Microsoft Edge is installed' @(
        'Install Chrome: winget install --id Google.Chrome -e',
        'or use Edge: add "--browser", "msedge" to the playwright server args in .vscode/mcp.json / .mcp.json')
} else {
    Write-Issue 'WARN' 'Browser for Playwright MCP' 'no Chrome or Edge found (needed only for UI tests)' @('winget install --id Google.Chrome -e')
}

# --- uv / uvx (MarkItDown reads Word/PDF/Excel/PowerPoint; also the MySQL server)
$uvFix = @('winget install --id astral-sh.uv -e', 'then open a new terminal')
$uvx = Get-Exe 'uvx'
if ($uvx) {
    Write-Ok 'uvx' (Invoke-Quiet (Get-Exe 'uv').Source @('--version'))
    try {
        Invoke-WebRequest -Uri 'https://pypi.org/simple/markitdown-mcp/' -UseBasicParsing -Method Head -TimeoutSec 15 | Out-Null
        Write-Ok 'PyPI' 'reachable (uvx can download the document reader)'
    } catch {
        Write-Issue 'WARN' 'PyPI' "not reachable: $($_.Exception.Message)" @(
            'Company proxy:            setx HTTPS_PROXY http://<proxy>:<port>',
            'SSL inspection (cert error): setx UV_NATIVE_TLS 1   (uses the Windows certificate store)',
            'Internal mirror:          setx UV_DEFAULT_INDEX https://<mirror>/simple',
            'then open a new terminal')
    }
} elseif ($Mysql -or -not $NoDocuments) {
    Write-Issue 'FAIL' 'uvx' 'not found (needed to read Word, PDF, Excel and PowerPoint files)' $uvFix
} else { Write-Issue 'WARN' 'uvx' 'not found (needed only for Word/PDF/Excel files and MySQL)' $uvFix }

# --- chat client
$hasCopilot = $false; $hasClaude = $false
if ($Client -ne 'none') {
    $code = Get-Exe 'code'
    if ($code) {
        $extensions = Invoke-Quiet $code.Source @('--list-extensions')
        $hasCopilot = [bool] ($extensions -match '(?im)^github\.copilot-chat$')
    }
    $hasClaude = [bool] (Get-Exe 'claude')
    $copilotFix = @('Install VS Code: winget install --id Microsoft.VisualStudioCode -e',
        'code --install-extension GitHub.copilot-chat   (and sign in to GitHub Copilot)')
    $claudeFix = @('Install Claude Code: https://docs.claude.com/en/docs/claude-code/setup')
    switch ($Client) {
        'copilot' {
            if ($hasCopilot) { Write-Ok 'GitHub Copilot Chat' 'installed in VS Code' }
            elseif (-not $code) { Write-Issue 'FAIL' 'VS Code' "'code' command not found" $copilotFix }
            else { Write-Issue 'FAIL' 'GitHub Copilot Chat' 'extension not installed in VS Code' @($copilotFix[1]) }
        }
        'claude' {
            if ($hasClaude) { Write-Ok 'Claude Code' 'installed' } else { Write-Issue 'FAIL' 'Claude Code' 'not found' $claudeFix }
        }
        'any' {
            if ($hasCopilot -or $hasClaude) { Write-Ok 'Chat client' "$(if ($hasCopilot) { 'Copilot Chat ' })$(if ($hasClaude) { 'Claude Code' })" }
            else { Write-Issue 'FAIL' 'Chat client' 'neither GitHub Copilot Chat nor Claude Code found' ($copilotFix + $claudeFix) }
        }
    }
}

# --- agent files in the project (or installed for this user)
$userPrompts = Join-Path $env:APPDATA 'Code\User\prompts'
$copilotCount = @(Get-ChildItem (Join-Path $Project '.github\agents') -Filter '*.agent.md' -ErrorAction SilentlyContinue).Count +
    @(Get-ChildItem $userPrompts -Filter '*.agent.md' -ErrorAction SilentlyContinue).Count
$claudeCount = @(Get-ChildItem (Join-Path $Project '.claude\agents') -Filter '*.md' -ErrorAction SilentlyContinue).Count
$installFix = 'irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1 | iex'
switch ($Client) {
    'copilot' {
        if ($copilotCount -eq 0) { Write-Issue 'FAIL' 'Agent files' 'no Copilot agents in this project or in VS Code' @($installFix) }
        else { Write-Ok 'Agent files' "$copilotCount Copilot agent(s)" }
    }
    'claude' {
        if ($claudeCount -eq 0) {
            Write-Issue 'FAIL' 'Agent files' "no .claude\agents in $Project" @(
                '& ([scriptblock]::Create((irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1))) -Client claude')
        } else { Write-Ok 'Agent files' "$claudeCount Claude Code agent(s)" }
    }
    'any' {
        if ($copilotCount + $claudeCount -eq 0) { Write-Issue 'FAIL' 'Agent files' 'no agents found' @($installFix) }
        else { Write-Ok 'Agent files' "$copilotCount Copilot, $claudeCount Claude Code" }
    }
}

# --- MCP configuration placeholders (Claude Code's .mcp.json)
$mcp = Join-Path $Project '.mcp.json'
if ($Client -in @('claude', 'any') -and (Test-Path $mcp)) {
    $text = Get-Content $mcp -Raw
    if ($text -match 'application-under-test|REPLACE_WITH') {
        Write-Issue 'WARN' '.mcp.json' 'still has placeholder values' @(
            'Set the filesystem path to your application folder and the MySQL password',
            'via an environment variable, or remove servers you do not use')
    } else { Write-Ok '.mcp.json' 'no placeholders left' }
}

Write-Host ''
if ($script:Failed -gt 0) {
    Write-Host "Preflight FAILED: $($script:Failed) problem(s), $($script:Warned) warning(s)." -ForegroundColor Red
    Write-Host "Run the '->' commands above, open a NEW terminal, then run this check again."
    exit 1
}
Write-Host "Preflight passed with $($script:Warned) warning(s). You are ready." -ForegroundColor Green
exit 0
