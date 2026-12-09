"""Repository consistency checks (run in CI): agents, prompts, MCP configs and the manifest."""

import json
import re
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[2]
errors: list[str] = []


def front_matter(path: Path) -> dict:
    text = path.read_text(encoding="utf-8")
    if not text.startswith("---\n"):
        errors.append(f"{path}: no front matter")
        return {}
    return yaml.safe_load(text.split("---\n")[1]) or {}


copilot = {p.name.removesuffix(".agent.md"): front_matter(p) for p in (ROOT / ".github/agents").glob("*.agent.md")}
claude = {p.stem: front_matter(p) for p in (ROOT / ".claude/agents").glob("*.md")}
for name, head in copilot.items():
    if head.get("name") != name:
        errors.append(f"copilot agent {name}: name field is {head.get('name')!r}")
    if not head.get("description"):
        errors.append(f"copilot agent {name}: no description")
    for handoff in head.get("handoffs", []):
        if handoff.get("agent") not in copilot:
            errors.append(f"copilot agent {name}: handoff to unknown agent {handoff.get('agent')!r}")
if set(copilot) != set(claude):
    errors.append(f"Copilot and Claude Code agents differ: {sorted(set(copilot) ^ set(claude))}")

for prompt in (ROOT / ".github/prompts").glob("*.prompt.md"):
    if front_matter(prompt).get("agent") not in copilot:
        errors.append(f"{prompt.name}: agent is not a Copilot agent")

vscode = json.loads((ROOT / ".vscode/mcp.json").read_text(encoding="utf-8"))
declared = {i["id"] for i in vscode.get("inputs", [])}
used = set(re.findall(r"\$\{input:([^}:]+)", (ROOT / ".vscode/mcp.json").read_text(encoding="utf-8")))
if declared != used:
    errors.append(f".vscode/mcp.json inputs declared {sorted(declared)} but used {sorted(used)}")
claude_mcp = json.loads((ROOT / ".mcp.json").read_text(encoding="utf-8"))
if set(vscode["servers"]) != set(claude_mcp["mcpServers"]):
    errors.append(".vscode/mcp.json and .mcp.json define different servers")
for config in (vscode["servers"], claude_mcp["mcpServers"]):
    for name, server in config.items():
        args = " ".join(server.get("args", []))
        if "@latest" in args or (server.get("command") == "uvx" and "==" not in args):
            errors.append(f"MCP server {name}: version is not pinned ({args})")

for agent in list((ROOT / ".github/agents").glob("*.agent.md")):
    for link in re.findall(r"\]\((\.\./[^)]+)\)", agent.read_text(encoding="utf-8")):
        if not (agent.parent / link).resolve().is_file():
            errors.append(f"{agent.name}: broken link {link}")

listed = {line.split(" ", 1)[1] for line in (ROOT / "manifest.txt").read_text().splitlines() if line and not line.startswith("#")}
expected = {
    *(str(p.relative_to(ROOT).as_posix()) for p in (ROOT / ".github/agents").glob("*.agent.md")),
    *(str(p.relative_to(ROOT).as_posix()) for p in (ROOT / ".github/prompts").glob("*.prompt.md")),
    *(str(p.relative_to(ROOT).as_posix()) for p in (ROOT / ".github/qa-knowledge").glob("*.md")),
    *(str(p.relative_to(ROOT).as_posix()) for p in (ROOT / ".claude").rglob("*") if p.is_file()),
    *(str(p.relative_to(ROOT).as_posix()) for p in (ROOT / "examples/lending-brd-review").rglob("*") if p.is_file()),
    ".vscode/mcp.json",
    ".mcp.json",
}
if listed != expected:
    errors.append(f"manifest.txt out of date: missing {sorted(expected - listed)}, extra {sorted(listed - expected)}")

print("\n".join(errors) or f"OK: {len(copilot)} agents, manifest {len(listed)} files")
sys.exit(1 if errors else 0)
