# QA AI Agents MCP

Seven AI QA agents for **GitHub Copilot** (VS Code) and **Claude Code**, on Windows and macOS.
The headline agent, **test-case-reviewer**, validates your test cases against the signed-off BRD:
it reads Word, PDF, Excel and PowerPoint files, builds a traceability matrix, finds coverage gaps,
contradictions and stale tests, recomputes financial figures (with a built-in lending checklist),
and writes a review report.

**New here? Read [docs/GETTING_STARTED.md](docs/GETTING_STARTED.md).** In short, in your project folder:

```powershell
# Windows (PowerShell)
irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1 | iex
```

```bash
# macOS (Terminal)
curl -fsSL https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.sh | bash
```

Then put the BRD and sign-off documents in `qa/requirements/`, the test cases in `qa/test-cases/`,
open Copilot Chat and type `/review-test-cases`. The installer never overwrites your files and
checks your computer, printing the fix for anything missing.

The sample domain for the browser, API and database agents is a generic task-management
application. Treat its routes and business rules as examples, not as requirements for another
application.

## Project layout

```text
.github/
  agents/                  # GitHub Copilot custom agents
  prompts/                 # Copilot / shortcuts
  qa-knowledge/            # domain checklists (lending)
.claude/
  agents/                  # Claude Code agents
  skills/                  # On-demand QA procedures and sample domain knowledge
.vscode/mcp.json           # MCP servers for VS Code
.mcp.json                  # MCP servers for Claude Code
install.ps1, install.sh    # one-command installers
scripts/preflight.*        # readiness check with fixes
examples/lending-brd-review/  # fictional BRD + test cases + answer key
docs/                      # guide; scenario and strategy outputs
tests/                     # Playwright tests generated for the target application
```

## QA agents

| Agent | Copilot shortcut | What it does |
|---|---|---|
| **test-case-reviewer** | `/review-test-cases` | validates test cases against the signed-off BRD (any file format); traceability, gaps, contradictions, calculations, domain checks |
| test-scenario-designer | `/create-scenarios` | traceable functional scenarios in `docs/test-scenarios.md` |
| test-strategy-architect | `/test-strategy` | scenario-to-layer plan in `docs/test-strategy.md` |
| ui-test-agent | `/generate-tests` | writes, runs and debugs Playwright tests |
| api-test-agent | `/api-tests` | writes, runs and debugs API tests |
| database-test-agent | `/database-tests` | verifies schema, constraints and persistence in a test database |
| qa-test-reviewer | `/review-tests` | reviews automated test code and reports findings by severity; read-only |

Each agent exists twice, kept in step: `.github/agents/*.agent.md` for Copilot (procedures inside
the file) and `.claude/agents/*.md` for Claude Code (procedures in `.claude/skills/`).

MCP servers (pinned versions, same in `.vscode/mcp.json` and `.mcp.json`): **markitdown** reads
documents locally; **playwright**, **rest-api** and **mysql** serve the UI, API and database
agents. VS Code asks for the test API URL and database password the first time a server starts
and stores the password securely; nothing secret is committed.

## Use with GitHub Copilot

1. Run the installer above in your project (or `-Scope user` / `--scope user` to have the agents
   in every VS Code project). For a team, commit the installed files.
2. Open the project in VS Code and open Copilot Chat.
3. Pick an agent in the agent dropdown, or type a shortcut such as `/review-test-cases`.
   Buttons after a response hand the work to the next agent.
4. The UI, API and database agents need their MCP servers started from the MCP view
   (`MCP: List Servers`).

On GitHub.com, custom agents in `.github/agents/` can be selected for the Copilot coding agent
where your plan includes it; its MCP servers are configured in the repository's Copilot settings.
Organization admins may need to allow custom agents and MCP servers in the Copilot policies; see
the [IT and admin checklist](docs/GETTING_STARTED.md#for-companies-it-and-admin-checklist).

## Use with Claude Code

Install with `-Client claude` / `--client claude` (or open this folder), then select an agent in
the agent picker or ask the assistant to delegate a QA task. Configure credentials through
environment variables (`QA_MYSQL_PASSWORD`), never in committed files, and use test environments
only.

## Example application

The included Postman collection and SQL schema use a task-management example. Update the base URL, endpoint paths, payloads, and sample data to match your target application before running them. Run the SQL only against a fresh, disposable test database.

## Running browser tests

The test agent inspects the target application's existing Playwright setup before generating tests. If the project has Playwright installed, run a focused test with:

```powershell
npx playwright test tests\<feature>.spec.js --reporter=line
```

Tests should run against a local or explicitly designated test environment only.

## Get it on Agensi

Install these agents as ready-to-use Claude Code skills:

- **[QA Agents Core](https://agensi.io/skills/qa-agents-core)** (free): the six agents in this repo, packaged as one skill.
- **[QA Agents Pro](https://agensi.io/skills/qa-agents-pro)**: all six agents plus nine more for failure triage, flaky-test detection, root cause analysis, self-healing locators (web, Android, iOS), risk-based test selection, pairwise testing, API coverage and defect reports, with six tested scripts.

New to Agensi? [Sign up with my referral link](https://agensi.io/r/SACHIROCKZZ).

<sub>Affiliate link: if you sign up through it, I may earn a commission from Agensi at no extra cost to you.</sub>
