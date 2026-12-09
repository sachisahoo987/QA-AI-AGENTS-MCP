# Getting started with the QA agents

Seven AI QA agents for **GitHub Copilot** (VS Code) and **Claude Code**. The headline one, the
**test-case-reviewer**, validates your test cases against the signed-off BRD: it reads your
Word, PDF, Excel or PowerPoint files, builds a traceability matrix, finds coverage gaps and
contradictions, recomputes financial figures, and writes a review report.

It works the same on **Windows** and **macOS**. You do not need admin rights.

---

## Quick start (3 steps)

**1. Have VS Code with GitHub Copilot Chat** (signed in to your Copilot licence). For reading
Word/PDF/Excel files you also need **uv**; the installer's check tells you if it is missing.

**2. In your project folder, run one command.** It copies the agents into the project, never
overwrites your own files, and checks your computer:

Windows (PowerShell):

```powershell
irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1 | iex
```

macOS (Terminal):

```bash
curl -fsSL https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.sh | bash
```

Fix anything the check marks **FAIL** with the command it prints, open a new terminal, and run
the check again (see [Preflight check](#preflight-check)).

**3. Review your test cases.** Put the documents in two folders of the project:

```text
qa/requirements/   BRD, sign-off documents, change requests
qa/test-cases/     test cases or scenarios
```

Open the project in VS Code, open Copilot Chat and type:

```text
/review-test-cases
```

Press Enter at both questions to use those folders. When it finishes you have
`docs/test-case-review.md` (the report) and `docs/traceability-matrix.csv` (opens in Excel).

> **Try it in two minutes** with the fictional personal-loan example in
> [examples/lending-brd-review](../examples/lending-brd-review): add `-Example` (Windows) or
> `--example` (macOS) to the install command, or copy its `qa` folder into your project; run
> `/review-test-cases`, and compare the result with
> [EXPECTED-FINDINGS.md](../examples/lending-brd-review/EXPECTED-FINDINGS.md), the answer key
> (wrong EMI, missing GST, a test made stale by a change request, missed boundaries...).

---

## The agents

| Agent | Shortcut | What it does |
|---|---|---|
| **test-case-reviewer** | `/review-test-cases` | validates test cases against the signed-off BRD (any format); traceability matrix, gaps, contradictions, calculations, domain checks |
| qa-test-reviewer | `/review-tests` | reviews **automated** test code (Playwright, API, unit) |
| test-scenario-designer | `/create-scenarios` | writes traceable scenarios from requirements |
| test-strategy-architect | `/test-strategy` | assigns scenarios to unit / API / component / end-to-end |
| ui-test-agent | `/generate-tests` | writes, runs and debugs Playwright tests |
| api-test-agent | `/api-tests` | writes, runs and debugs API tests |
| database-test-agent | `/database-tests` | verifies schema, constraints and persistence in a test database |

Pick an agent in the agent dropdown of Copilot Chat, or type its shortcut. Buttons after a
response hand the work on: test-case-reviewer → *Draft the missing test cases*; scenario
designer → strategy architect → UI / API test agent → QA test reviewer.

You never type file locations unless you want to: the agents read the project that is open in
VS Code.

---

## How the test-case-reviewer works

1. **Finds the documents**: what you named, otherwise `qa/requirements/` and `qa/test-cases/`,
   otherwise likely file names (`*BRD*`, `*sign*off*`, `*test*case*`...). It tells you which
   files it uses.
2. **Reads every format** (see the table below) and checks that it really got text.
3. **Establishes the baseline**: title, version, date and **sign-off status** of each
   requirements document; the latest signed-off version wins; **change requests override** the
   sections they change. It extracts a numbered requirement list (the BRD's own IDs, or section
   numbers) and lists ambiguities in the BRD as questions for the BA.
4. **Applies the domain checklist**: for loans and credit, the built-in
   [lending checklist](../.github/qa-knowledge/lending-domain.md) (lifecycle, EMI and
   amortization, day count, rounding, fees and GST, DPD/NPA, maker-checker, RBI / US / EU
   prompts). It asks for the jurisdiction when the BRD does not state it.
5. **Validates** every test case: coverage gaps (including boundaries), contradictions with the
   BRD, orphans, tests made stale by a change request, **recomputed calculations**, vague
   expected results, missing data, invented values, duplicates, real-looking personal data.
6. **Reports** findings by severity (Critical, High, Medium, Low), each with the BRD quote, the
   impact and a concrete fix, marked *Defect* or *Question*; the coverage %; missing test cases;
   BRD questions; and the traceability matrix CSV.

It never edits your BRD or test cases.

### Supported files

| Format | Read |
|---|---|
| Word `.docx`, PDF (with text), Excel `.xlsx` and `.xls` (all sheets), PowerPoint `.pptx`, Outlook `.msg`, `.zip` bundles | yes, converted locally by MarkItDown |
| `.md`, `.txt`, `.csv`, `.json`, `.xml` (Jira exports), `.html` (Confluence exports), `.feature`, `.eml` | yes, read directly |
| **Scanned PDF** (image only) | no text inside: the agent says so and asks for the Word file, a searchable PDF, or the pages attached to the chat as images |
| Old `.doc`, `.ppt`, `.rtf` | not readable: save as `.docx` / `.pptx` / PDF |

### Edge cases it handles

| Situation | What happens |
|---|---|
| No requirements document | it stops and asks; it reviews quality only if you explicitly say so, and labels the report "no baseline" |
| BRD is a draft or unsigned | the review is marked **provisional** |
| Several BRD versions, change requests | the latest signed-off version is used; each CR override is listed; tests still following replaced behavior are flagged as stale |
| Test cases without requirement IDs | mapping is inferred from content and marked *inferred* |
| Unclear Excel columns, several sheets, hidden columns | every sheet is read; the assumed column mapping is stated, and you are asked if it is ambiguous |
| Very large documents | reviewed section by section; the report states exactly what was reviewed |
| Calculation rules missing in the BRD (rounding, day count) | raised as a BRD question instead of guessing |
| Regulatory checks | raised as *questions* unless the BRD states the obligation (not legal advice) |
| Personal data in test cases | flagged; never copied into the report |
| Document reader not running | the agent says so and how to start it |

### Add your own domain

Create `.github/qa-knowledge/<domain>-domain.md` (for example `insurance-domain.md`) in the same
style as the lending checklist. The reviewer looks for these files and applies the one that
matches the BRD.

---

## Preflight check

The installers run it automatically. To run it on its own, from the project folder:

```powershell
# Windows
powershell -ExecutionPolicy Bypass -File scripts\preflight.ps1
```

```bash
# macOS
bash scripts/preflight.sh
```

(In a project where you only installed the agents, download it first, or simply run the
installer again: it re-checks without changing anything.)

It checks the operating system, git, Node.js 20+ and npx, the npm registry, Chrome for UI tests,
uv/uvx and PyPI (for reading Word/PDF/Excel), VS Code with Copilot Chat (or Claude Code), and that
the agents are installed. **Every failure prints the command that fixes it on your system.**

| Option (Windows / macOS) | Use it when |
|---|---|
| `-Client claude` / `--client claude` | you use Claude Code |
| `-Client any` / `--client any` | either client is fine |
| `-Mysql` / `--mysql` | you use the database agent with MySQL |
| `-NoDocuments` / `--no-documents` | your documents are only `.md` / `.csv` (uv becomes optional) |

---

## Install options

Windows: `& ([scriptblock]::Create((irm https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.ps1))) <options>`
macOS: `curl -fsSL https://raw.githubusercontent.com/sachisahoo987/QA-AI-AGENTS-MCP/main/install.sh | bash -s -- <options>`

| Windows | macOS | Effect |
|---|---|---|
| `-Scope user` | `--scope user` | install once into VS Code: the Copilot agents appear in **every** project on this computer |
| `-Client claude` / `-Client both` | `--client claude` / `--client both` | install the Claude Code agents (`.claude/`, `.mcp.json`), or both |
| `-Force` | `--force` | **update** files you have not customised away: changed files are replaced, yours saved as `.bak` |
| `-Ref v1.0.0` | `--ref v1.0.0` | install a fixed release (recommended for teams) |
| `-Target <folder>` | `--target <folder>` | install into another folder |
| `-Example` | `--example` | also copy the fictional personal-loan BRD and test cases into `qa/` to try the reviewer |

**For a team**: install in the project and **commit** `.github/agents`, `.github/prompts`,
`.github/qa-knowledge` and `.vscode/mcp.json`. Everyone who clones the project has the agents;
nobody else needs to run the installer (only the preflight check, for uv and Node).

**Existing MCP configuration**: the installer adds only the servers you do not have and keeps a
`.bak`. If your file contains comments it is left untouched and you are told what to add.

**Update**: run the installer again with `-Force` / `--force`. **Uninstall**: delete the files
listed in [manifest.txt](../manifest.txt).

---

## For companies: IT and admin checklist

| Topic | What to know |
|---|---|
| **Copilot policies** | Organization admins may need to allow **custom agents** and **MCP servers** in the Copilot policy settings. If the agents or the document reader do not appear, check these first. |
| **Content exclusions** | Copilot content-exclusion rules can stop the agents reading `qa/` files. Exclude only what must stay out. |
| **Confidential documents** | Documents are converted to text **locally** by MarkItDown; the text then goes to the Copilot model like any file you open in chat. Use your company's Copilot Business / Enterprise licence and its data-protection terms. The agents never copy personal data into reports. |
| **No admin rights** | `winget` and Homebrew installs of uv and VS Code run per user; Node.js LTS may need IT on some managed Windows machines. |
| **Proxy / SSL inspection** | Set `HTTPS_PROXY`; for SSL inspection set `UV_NATIVE_TLS=1` (uv uses the system certificate store) and `NODE_EXTRA_CA_CERTS` to the company root certificate. The preflight check prints these when it detects the problem. |
| **Internal mirrors** | `npm config set registry <url>` and `UV_DEFAULT_INDEX=<url>/simple`. The MCP server versions are **pinned** (MarkItDown 0.0.1a9, Playwright MCP 0.0.86, REST 0.4.0, MySQL 0.4.5), so they can be mirrored and approved once. |
| **Blocked GitHub downloads** | Clone the repository (or copy it from an internal Git server) and run `install.ps1` / `install.sh` from the clone; nothing else is downloaded from GitHub. |
| **What gets installed** | Only the text files in [manifest.txt](../manifest.txt). No executables; MCP servers are fetched from npm / PyPI when first started. |
| **OneDrive-synced machines** | uv can fail with "os error 396" on OneDrive; the shipped configuration already sets `UV_LINK_MODE=copy` for the servers. |
| **PowerShell execution policy** | `irm ... | iex` is not blocked by the policy; typing `npx` in PowerShell can be: the check prints the fix. |

---

## Troubleshooting

| Symptom | Fix |
|---|---|
| Agents not in the Copilot Chat dropdown | Reload VS Code (`Developer: Reload Window`); check that `.github/agents/*.agent.md` exists in the **opened** folder; ask your admin whether custom agents are allowed. |
| "convert_to_markdown" / document reader not available | Open the MCP view (or Command Palette → `MCP: List Servers`) and start **markitdown**; run the preflight check for uv. |
| Reader starts but fails with `os error 396` | You are on OneDrive: the shipped config sets `UV_LINK_MODE=copy`; if you wrote your own config, add it to the server's `env`. |
| A PDF comes back empty | It is scanned: provide the Word file, a searchable PDF, or attach the pages to the chat. |
| `irm` / `curl` cannot download the installer | Proxy or SSL inspection: clone the repository and run the installer from it. |
| `running scripts is disabled on this system` when typing `npx` | `Set-ExecutionPolicy -Scope CurrentUser RemoteSigned`, or type `npx.cmd`. |
| Claude Code on Windows cannot start an `npx` server | Use `"command": "cmd", "args": ["/c", "npx", ...]` for that server in `.mcp.json`. |
| Playwright cannot find Chrome | Install Chrome, or add `"--browser", "msedge"` to the playwright server args. |
| The review used the wrong column as "expected result" | Tell the agent the column mapping, for example "Expected result is column F". |
