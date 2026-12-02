---
name: session-kb-update
description: "Extract and persist learnings from the current session into the KB. TRIGGER when: user says '我们完成了', '收工', '今天就到这里', '结束了', 'session 结束', 'wrap up', 'we are done', '写入kb', '更新kb', '整理一下这次学到的', or signals the end of a development session. DO NOT TRIGGER for mid-session questions or when the user is still actively implementing."
argument-hint: "Optional focus area, e.g. 'ag-grid patterns' or 'EDS tokens'"
user-invocable: true
---

# Session KB Update

At the end of a development session, extract reusable patterns, bug fixes, and design decisions, then persist them into the appropriate KB pages.

中文说明：session 结束时提炼知识，默认写入全局 KB (`~/.copilot/kb/`)；只有用户明确要求时才写项目 KB。

## Goal

把一次性的解决过程变成可复用的知识，供未来 session 直接调用，避免重复踩坑。

## Decision Tree

```
Session ending detected?
        ↓
Read session artifacts (plan.md, SQL todos, checkpoints)
        ↓
Identify learnable content
        ↓
Classify each item:
  ├── Reusable cross-project pattern → global KB
  └── Reusable project-specific pattern → global KB with project tag
Explicit user request for project KB? → use the requested project location
        ↓
Report what was written (or skipped)
```

## Procedure

### Step 1 — Gather Session Context

Read in order:
1. Session `plan.md` — what problem was solved
2. SQL todos — completed tasks and their descriptions
3. Checkpoint index at `checkpoints/index.md` — titles of prior work
4. Any `files/` artifacts noted in prior checkpoints

Do **not** re-read full source files unless needed to extract a specific pattern.

### Step 2 — Discover KB Structure

1. Read `~/.copilot/kb/README.md` and relevant existing global pages.
2. Consult project documentation as optional read-only context.
3. Use a project KB as the write target only when the user explicitly requests it.

### Step 3 — Classify and Route Content

Route both general and project-specific reusable knowledge to the matching global page.
Include the project name and evidence for project-specific entries. Create a focused page
if needed, and update the global index. Use a project KB only on explicit request.

Skip if:
- Already documented in the target KB
- One-off business logic (not reusable)
- Temporary workaround

### Step 4 — Write to KB (Append-only Rules)

- Preserve existing correct content; revise it only when supported by current evidence
- Place under most specific matching `##` section; create new section if no match
- Update an existing `Last Updated` field when present
- Concise, factual language — include code examples when applicable
- Keep each entry self-contained (understandable without session context)

### Step 5 — Report

```
✅ KB Updated:
- ~/.copilot/kb/ag-grid-patterns.md → added "cellRenderer + valueFormatter conflict"
- ~/.copilot/kb/aura-defect-patterns.md → added a project-specific rule

⏭ Skipped:
- [item] — already documented / not reusable
```

If nothing new, say so clearly — no forced updates.

## Rules

- Do **not** ask for permission — write and report afterward
- **Git: write files + `git add` only. Do NOT commit or push.** Tell the user what was staged and let them review before committing.
- Keep business-domain rules labeled with their project and domain.
- If unsure → err on the side of **not** writing (quality over quantity)
- Always check target KB page first to avoid duplicates
- Default to global KB even if the project has its own KB.

## Global KB Files (`~/.copilot/kb/`)

| File | What goes here |
|---|---|
| `ag-grid-patterns.md` | Column defs, renderer tricks, export pitfalls |
| `aurelia-form-patterns.md` | Aurelia form and validation patterns |
| `coding-patterns.md` | General TypeScript/JS patterns and gotchas |
| `eds-tokens.md` | Shared EDS/Shoelace token reference |

Check the index before creating a page; update it whenever a new page is added.

## Project KB Files (`.github/kb/`)

Only write project KB files when explicitly requested. Discover them dynamically from the current project.
Common Aura project files:
- `pages/common-data-grid.md`
- `pages/common-form-controls.md`
- `projects/aura.md`
- `projects/common.md`
