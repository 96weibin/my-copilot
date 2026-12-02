# Personal Copilot Workspace

This repository holds personal Copilot customizations and selected knowledge, not the
source of the projects they describe.

## Contents

- `copilot-instructions.md`: global guidance and Git workflow.
- `skills/`: reusable workflows and, where needed, their scripts and tests.
- `agents/`: specialized agents.
- `kb/README.md`: index for on-demand knowledge; KB pages are not automatically loaded.
- `agile/`, `english/`, and `plans/`: selected reviewed project and learning context.
- `runtime-state/`, logs, session files, and `mcp-config.json`: local state; do not stage.

## Using and maintaining

Keep the repository in the user's `.copilot` directory, or follow the relevant Copilot
client's instructions to install the customizations. Environment-specific paths must be
checked on the target machine. Do not overwrite an existing local config
or credential. Verify discovery in a new session; an indexed KB page is read only when a
workflow or the user requests it.

`scripts/Resolve-DefectAnalysisState.ps1` remains available for existing per-scope
defect-analysis state under ignored `runtime-state/`. It preserves old project state
files and refuses ambiguous migrations. Back up personal state separately if it must
survive a machine change. Restoring this repository alone does not restore ignored state
or credentials.

## Before sharing

Review individual staged files with `git diff --staged`; never use a blanket `git add .`.
Do not commit credentials, runtime data, or local MCP configuration. KB and planning
documents may contain internal code or business information: confirm organization policy
and repository visibility before publishing or pushing. Stage changes for review only;
commit and push require explicit user requests.
