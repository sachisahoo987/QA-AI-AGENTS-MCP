#!/usr/bin/env bash
# Installs the QA agents into your project (or into VS Code for every project), then runs the
# preflight check. No sudo needed. macOS bash 3.2 and Linux.
#
#   # in your project folder, for GitHub Copilot (the default):
#   curl -fsSL https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.sh | bash
#   # with options:
#   curl -fsSL https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.sh | bash -s -- --scope user
#
#   --client copilot (default) | claude | both
#   --scope  project (default: files go into the project; commit them for your team)
#            user    (Copilot only: agents available in every VS Code project on this computer)
#   --target <dir>   project folder (default: current folder)
#   --force          replace files that differ from the released version (yours kept as .bak)
#   --ref <ref>      branch or tag to install from (default main)
#   --example        also copy the fictional personal-loan BRD and test cases into qa/
#   --skip-preflight do not run the readiness check at the end
set -eu

CLIENT=copilot; SCOPE=project; TARGET=$(pwd); FORCE=0; REF=main; PREFLIGHT=1; EXAMPLE=0
while [ $# -gt 0 ]; do
  case "$1" in
    --client) CLIENT="$2"; shift 2 ;;
    --scope) SCOPE="$2"; shift 2 ;;
    --target) TARGET="$2"; shift 2 ;;
    --force) FORCE=1; shift ;;
    --ref) REF="$2"; shift 2 ;;
    --skip-preflight) PREFLIGHT=0; shift ;;
    --example) EXAMPLE=1; shift ;;
    -h|--help) sed -n '2,17p' "$0" 2>/dev/null || true; exit 0 ;;
    *) echo "unknown option: $1" >&2; exit 2 ;;
  esac
done
case "$CLIENT" in copilot|claude|both) ;; *) echo "--client must be copilot, claude or both" >&2; exit 2 ;; esac
case "$SCOPE" in project|user) ;; *) echo "--scope must be project or user" >&2; exit 2 ;; esac
[ "$SCOPE" = user ] && [ "$CLIENT" != copilot ] && { echo "--scope user is for GitHub Copilot only" >&2; exit 2; }
[ -d "$TARGET" ] || { echo "target folder not found: $TARGET" >&2; exit 2; }
TARGET=$(cd "$TARGET" && pwd)

REPO="https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/$REF"
LOCAL=""
case "$0" in *install.sh) d=$(cd "$(dirname "$0")" && pwd); [ -f "$d/manifest.txt" ] && LOCAL="$d" ;; esac

fetch() { # fetch <repo path> <destination file>
  if [ -n "$LOCAL" ]; then cp "$LOCAL/$1" "$2"; return; fi
  curl -fsSL --retry 2 --max-time 60 "$REPO/$1" -o "$2" || {
    echo "Cannot download $1 from GitHub." >&2
    echo "Behind a company proxy or SSL inspection? Clone the repository and run ./install.sh from it:" >&2
    echo "  git clone https://github.com/sachisahoo987/QA-AI-AGENTS-MCP.git" >&2
    exit 1; }
}

if [ "$(uname -s)" = Darwin ]; then USERDIR="$HOME/Library/Application Support/Code/User"; else USERDIR="$HOME/.config/Code/User"; fi
dest_for() { # dest_for <component> <path>
  if [ "$SCOPE" = user ]; then
    case "$1" in
      copilot) echo "$USERDIR/prompts/$(basename "$2")"; return ;;
      knowledge) echo "$USERDIR/qa-knowledge/$(basename "$2")"; return ;;  # keeps ../qa-knowledge links valid
      copilot-mcp) echo "$USERDIR/mcp.json"; return ;;
    esac
  fi
  case "$1" in example) echo "$TARGET/${2#examples/lending-brd-review/}"; return ;; esac
  echo "$TARGET/$2"
}
case "$CLIENT" in
  copilot) COMPONENTS=" copilot copilot-mcp knowledge " ;;
  claude) COMPONENTS=" claude claude-mcp knowledge " ;;
  both) COMPONENTS=" copilot copilot-mcp claude claude-mcp knowledge " ;;
esac

[ $EXAMPLE = 1 ] && COMPONENTS="$COMPONENTS example "
[ $EXAMPLE = 1 ] && [ "$SCOPE" = user ] && { echo "--example needs a project: run it without --scope user" >&2; exit 2; }
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT
echo "Installing QA agents for $CLIENT ($SCOPE scope) from ${LOCAL:-GitHub ($REF)}"
if [ "$SCOPE" = user ]; then echo "Into: $USERDIR"; else echo "Into: $TARGET"; fi
echo
fetch manifest.txt "$TMP/manifest.txt"
ADDED=0; UPDATED=0; SAME=0; KEPT=0; NOTES=""

merge_mcp() { # merge_mcp <key> <ours> <mine>  -> prints added server names, exit 3 if not plain JSON
  node -e '
    const fs = require("fs"); const [key, oursF, mineF] = process.argv.slice(1);
    let mine; try { mine = JSON.parse(fs.readFileSync(mineF, "utf8")); } catch { process.exit(3); }
    const ours = JSON.parse(fs.readFileSync(oursF, "utf8"));
    mine[key] = mine[key] || {}; const added = [];
    for (const [k, v] of Object.entries(ours[key] || {})) if (!(k in mine[key])) { mine[key][k] = v; added.push(k); }
    if (ours.inputs) { mine.inputs = mine.inputs || [];
      for (const i of ours.inputs) if (!mine.inputs.some(m => m.id === i.id)) mine.inputs.push(i); }
    if (added.length) { fs.copyFileSync(mineF, mineF + ".bak"); fs.writeFileSync(mineF, JSON.stringify(mine, null, 2) + "\n"); }
    console.log(added.join(", "));' "$1" "$2" "$3"
}

while read -r component path; do
  path=${path%$'\r'}   # manifest checked out with Windows line endings
  case "$component" in ''|'#'*) continue ;; esac
  case "$COMPONENTS" in *" $component "*) ;; *) continue ;; esac
  dest=$(dest_for "$component" "$path")
  mkdir -p "$(dirname "$dest")"
  fetch "$path" "$TMP/file"

  case "$component" in *-mcp)
    if [ -f "$dest" ]; then
      key=servers; [ "$component" = claude-mcp ] && key=mcpServers
      if ! command -v node >/dev/null 2>&1; then
        NOTES="$NOTES\nNOTE: $dest exists and Node.js is missing, so it was not merged. Add the servers from $REPO/$path"
        echo "  kept     $dest  (cannot merge without Node.js, see the note below)"; KEPT=$((KEPT + 1)); continue
      fi
      if added=$(merge_mcp "$key" "$TMP/file" "$dest"); then
        if [ -n "$added" ]; then echo "  merged   $dest  (+ $added; previous file saved as .bak)"; UPDATED=$((UPDATED + 1))
        else echo "  same     $dest  (all servers already present)"; SAME=$((SAME + 1)); fi
      else
        NOTES="$NOTES\nNOTE: $dest has comments or is not plain JSON, so it was not changed. Add the servers from $REPO/$path"
        echo "  kept     $dest  (could not merge safely, see the note below)"; KEPT=$((KEPT + 1))
      fi
      continue
    fi ;;
  esac

  if [ -f "$dest" ]; then
    if cmp -s "$TMP/file" "$dest" || [ "$(tr -d '\r' < "$TMP/file")" = "$(tr -d '\r' < "$dest")" ]; then SAME=$((SAME + 1)); continue; fi
    if [ $FORCE = 0 ]; then echo "  kept     $dest  (yours differs; --force replaces it and keeps .bak)"; KEPT=$((KEPT + 1)); continue; fi
    cp "$dest" "$dest.bak"; cp "$TMP/file" "$dest"; echo "  updated  $dest"; UPDATED=$((UPDATED + 1))
  else
    cp "$TMP/file" "$dest"; echo "  added    $dest"; ADDED=$((ADDED + 1))
  fi
done < "$TMP/manifest.txt"

echo
echo "Done: $ADDED added, $UPDATED updated, $SAME already up to date, $KEPT kept as yours."
[ -n "$NOTES" ] && printf "%b\n" "$NOTES"

if [ $PREFLIGHT = 1 ]; then
  echo; echo "Checking this computer..."; echo
  fetch scripts/preflight.sh "$TMP/preflight.sh"
  cl=$CLIENT; [ "$cl" = both ] && cl=any
  bash "$TMP/preflight.sh" --client "$cl" --project "$TARGET" || true
fi

cat <<EOF

Next steps
  1. Open the project in VS Code$( [ "$CLIENT" != claude ] && echo " and open Copilot Chat" ).
  2. Put requirement documents (BRD, sign-off, change requests) in qa/requirements/
     and test cases in qa/test-cases/  (Word, PDF, Excel, PowerPoint, CSV ... all work).
  3. Type /review-test-cases   (or pick an agent in the agent dropdown).
  Guide: https://github.com/sachisahoo987/QA-AI-AGENTS-MCP/blob/main/docs/GETTING_STARTED.md
EOF
