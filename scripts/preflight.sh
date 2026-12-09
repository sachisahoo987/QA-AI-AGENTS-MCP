#!/usr/bin/env bash
# Checks that this macOS (or Linux) machine and project are ready for the QA agents, and prints
# the fix for anything that is missing. Needs nothing installed beforehand (macOS bash 3.2 works).
#
#   bash scripts/preflight.sh                        # from the project folder
#   bash scripts/preflight.sh --client claude --mysql
#
#   --client copilot (default) | claude | any | none   which chat client you use
#   --mysql                                            also require uv/uvx for the MySQL server
#   --no-documents                                     only text files (.md, .csv): uv/uvx optional
#   --project <dir>                                    folder to check (default: current folder)
#
# Exit code 0 when nothing required failed, 1 otherwise. Warnings never fail the run.

NODE_MAJOR=20
CLIENT=copilot
MYSQL=0
DOCS=1
PROJECT=$(pwd)
while [ $# -gt 0 ]; do
  case "$1" in
    --client) CLIENT="$2"; shift 2 ;;
    --mysql) MYSQL=1; shift ;;
    --no-documents) DOCS=0; shift ;;
    --project) PROJECT="$2"; shift 2 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
case "$CLIENT" in copilot|claude|any|none) ;; *) echo "--client must be copilot, claude, any or none" >&2; exit 2 ;; esac

FAILED=0
WARNED=0
MAC=0; [ "$(uname -s)" = "Darwin" ] && MAC=1
if [ -t 1 ]; then G=$'\033[32m'; Y=$'\033[33m'; R=$'\033[31m'; N=$'\033[0m'; else G=; Y=; R=; N=; fi

ok() { echo "${G}[OK  ]${N} $1${2:+: $2}"; }
issue() { # issue FAIL|WARN name detail fix-line...
  tag=$1; name=$2; detail=$3; shift 3
  if [ "$tag" = FAIL ]; then echo "${R}[FAIL]${N} $name: $detail"; FAILED=$((FAILED + 1))
  else echo "${Y}[WARN]${N} $name: $detail"; WARNED=$((WARNED + 1)); fi
  for line in "$@"; do echo "         -> $line"; done
}
has() { command -v "$1" >/dev/null 2>&1; }
pick() { if [ $MAC = 1 ]; then echo "$1"; else echo "$2"; fi; }

echo "QA agents preflight ($(pick macOS Linux)) for $PROJECT"
echo

# --- operating system
if [ $MAC = 1 ]; then ok "Operating system" "macOS $(sw_vers -productVersion) ($(uname -m))"
else ok "Operating system" "$(uname -sr) ($(uname -m))"; fi

# --- Homebrew (the fixes below use it on macOS)
if [ $MAC = 1 ]; then
  if has brew; then ok "Homebrew" "$(brew --version | head -1)"
  else issue WARN "Homebrew" "not found (the fixes below use it)" \
    '/bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"'; fi
fi

# --- git
if has git && git --version >/dev/null 2>&1; then ok "git" "$(git --version)"
else issue FAIL "git" "not found" "$(pick 'xcode-select --install' 'sudo apt install git')"; fi

# --- Node.js / npm / npx (every MCP server is started with npx)
NODE_FIX="$(pick "brew install node" "Install Node.js $NODE_MAJOR from https://nodejs.org or with nvm")"
if ! has node; then
  issue FAIL "Node.js" "not found (the MCP servers need Node.js $NODE_MAJOR)" "$NODE_FIX" "then open a new terminal"
else
  v=$(node --version 2>/dev/null); major=${v#v}; major=${major%%.*}
  case "$major" in ''|*[!0-9]*) major=0 ;; esac
  if [ "$major" -lt $NODE_MAJOR ]; then
    issue FAIL "Node.js" "$v; the MCP servers need $NODE_MAJOR or newer" "$NODE_FIX" "then open a new terminal"
  else ok "Node.js" "$v"; fi
  if has npx; then ok "npx" "found"; else issue FAIL "npx" "not found next to Node.js" "Reinstall Node.js: $NODE_FIX"; fi
fi

# --- npm registry (npx downloads the MCP servers on first start)
if has npm; then
  if npm ping >/dev/null 2>&1; then ok "npm registry" "reachable"
  else issue WARN "npm registry" "not reachable; npx cannot download the MCP servers" \
    "Behind a company proxy: npm config set proxy http://<proxy>:<port>" \
    "                         npm config set https-proxy http://<proxy>:<port>" \
    "SSL inspection (cert error): export NODE_EXTRA_CA_CERTS=/path/to/company-root-ca.pem" \
    "Or ask IT for the internal npm registry: npm config set registry <url>"; fi
fi

# --- browser for the Playwright MCP server (uses installed Google Chrome by default)
if [ $MAC = 1 ]; then
  if [ -d "/Applications/Google Chrome.app" ] || [ -d "$HOME/Applications/Google Chrome.app" ]; then
    ok "Browser for Playwright MCP" "Google Chrome"
  elif [ -d "/Applications/Microsoft Edge.app" ]; then
    issue WARN "Browser for Playwright MCP" "Google Chrome not found; Microsoft Edge is installed" \
      "Install Chrome: brew install --cask google-chrome" \
      'or use Edge: add "--browser", "msedge" to the playwright server args in .vscode/mcp.json / .mcp.json'
  else issue WARN "Browser for Playwright MCP" "no Chrome found (needed only for UI tests)" "brew install --cask google-chrome"; fi
else
  if has google-chrome || has google-chrome-stable; then ok "Browser for Playwright MCP" "Google Chrome"
  else issue WARN "Browser for Playwright MCP" "no Chrome found (needed only for UI tests)" \
    "npx playwright install --with-deps chrome"; fi
fi

# --- uv / uvx (MarkItDown reads Word/PDF/Excel/PowerPoint; also the MySQL server)
UV_FIX="$(pick 'brew install uv' 'curl -LsSf https://astral.sh/uv/install.sh | sh')"
if has uvx; then
  ok "uvx" "$(uv --version 2>/dev/null)"
  if curl -fsSI --max-time 15 https://pypi.org/simple/markitdown-mcp/ >/dev/null 2>&1; then
    ok "PyPI" "reachable (uvx can download the document reader)"
  else issue WARN "PyPI" "not reachable; uvx cannot download the document reader"     "Company proxy:               export HTTPS_PROXY=http://<proxy>:<port>"     "SSL inspection (cert error): export UV_NATIVE_TLS=1   (uses the system certificate store)"     "Internal mirror:             export UV_DEFAULT_INDEX=https://<mirror>/simple"     "add the line to ~/.zshrc to keep it"; fi
elif [ $MYSQL = 1 ] || [ $DOCS = 1 ]; then issue FAIL "uvx" "not found (needed to read Word, PDF, Excel and PowerPoint files)" "$UV_FIX" "then open a new terminal"
else issue WARN "uvx" "not found (needed only for Word/PDF/Excel files and MySQL)" "$UV_FIX"; fi

# --- chat client
CODE=""
if has code; then CODE=code
elif [ $MAC = 1 ] && [ -x "/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code" ]; then
  CODE="/Applications/Visual Studio Code.app/Contents/Resources/app/bin/code"
fi
HAS_COPILOT=0; HAS_CLAUDE=0
if [ "$CLIENT" != none ]; then
  if [ -n "$CODE" ] && "$CODE" --list-extensions 2>/dev/null | grep -qix 'github.copilot-chat'; then HAS_COPILOT=1; fi
  has claude && HAS_CLAUDE=1
fi
COPILOT_FIX1="Install VS Code: $(pick 'brew install --cask visual-studio-code' 'https://code.visualstudio.com/download')"
COPILOT_FIX2="code --install-extension GitHub.copilot-chat   (and sign in to GitHub Copilot)"
CLAUDE_FIX="Install Claude Code: https://docs.claude.com/en/docs/claude-code/setup"
case "$CLIENT" in
  copilot)
    if [ $HAS_COPILOT = 1 ]; then ok "GitHub Copilot Chat" "installed in VS Code"
    elif [ -z "$CODE" ]; then issue FAIL "VS Code" "not found" "$COPILOT_FIX1" "$COPILOT_FIX2"
    else issue FAIL "GitHub Copilot Chat" "extension not installed in VS Code" "$COPILOT_FIX2"; fi ;;
  claude)
    if [ $HAS_CLAUDE = 1 ]; then ok "Claude Code" "installed"; else issue FAIL "Claude Code" "not found" "$CLAUDE_FIX"; fi ;;
  any)
    if [ $HAS_COPILOT = 1 ] || [ $HAS_CLAUDE = 1 ]; then ok "Chat client" "found"
    else issue FAIL "Chat client" "neither GitHub Copilot Chat nor Claude Code found" "$COPILOT_FIX1" "$COPILOT_FIX2" "$CLAUDE_FIX"; fi ;;
esac

# --- agent files in the project (or installed for this user)
count() { ls "$1" 2>/dev/null | grep -c "$2"; }
USER_PROMPTS="$(pick "$HOME/Library/Application Support/Code/User/prompts" "$HOME/.config/Code/User/prompts")"
N_COPILOT=$(( $(count "$PROJECT/.github/agents" '\.agent\.md$') + $(count "$USER_PROMPTS" '\.agent\.md$') ))
N_CLAUDE=$(count "$PROJECT/.claude/agents" '\.md$')
INSTALL_FIX="curl -fsSL https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.sh | bash"
case "$CLIENT" in
  copilot) if [ "$N_COPILOT" -eq 0 ]; then issue FAIL "Agent files" "no Copilot agents in this project or in VS Code" "$INSTALL_FIX"
           else ok "Agent files" "$N_COPILOT Copilot agent(s)"; fi ;;
  claude)  if [ "$N_CLAUDE" -eq 0 ]; then issue FAIL "Agent files" "no .claude/agents in $PROJECT" "$INSTALL_FIX -s -- --client claude"
           else ok "Agent files" "$N_CLAUDE Claude Code agent(s)"; fi ;;
  any)     if [ $((N_COPILOT + N_CLAUDE)) -eq 0 ]; then issue FAIL "Agent files" "no agents found" "$INSTALL_FIX"
           else ok "Agent files" "$N_COPILOT Copilot, $N_CLAUDE Claude Code"; fi ;;
esac

# --- MCP configuration placeholders (Claude Code's .mcp.json)
if { [ "$CLIENT" = claude ] || [ "$CLIENT" = any ]; } && [ -f "$PROJECT/.mcp.json" ]; then
  if grep -qE 'application-under-test|REPLACE_WITH' "$PROJECT/.mcp.json"; then
    issue WARN ".mcp.json" "still has placeholder values" \
      "Set the MySQL password via an environment variable, or remove servers you do not use"
  else ok ".mcp.json" "no placeholders left"; fi
fi

echo
if [ $FAILED -gt 0 ]; then
  echo "${R}Preflight FAILED: $FAILED problem(s), $WARNED warning(s).${N}"
  echo "Run the '->' commands above, open a NEW terminal, then run this check again."
  exit 1
fi
echo "${G}Preflight passed with $WARNED warning(s). You are ready.${N}"
exit 0
