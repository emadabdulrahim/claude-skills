# Session Save Skill

Save the current Claude Code session as a structured note in Moody's Obsidian vault.

## What This Skill Does

At the end of a work session, this skill:
1. Reads `~/.claude/obsidian.json` to find the vault path (or prompts to set it up)
2. Infers the project name from the current directory or recent work
3. Creates the project folder in the vault if it doesn't already exist
4. Writes a session note to `Projects/[ProjectName]/sessions/YYYY-MM-DD - Title.md`

## Vault Location

The vault path is stored at `~/.claude/obsidian.json`:
```json
{ "vaultPath": "/Users/emadabdulrahim/Documents/Obsidian Vault" }
```

If this file doesn't exist, create it with the above content before proceeding.

## Steps to Execute

### 1. Load vault config
```bash
cat ~/.claude/obsidian.json 2>/dev/null || echo '{"vaultPath":"/Users/emadabdulrahim/Documents/Obsidian Vault"}'
```

### 2. Determine project name
- Use the current working directory name (e.g. `~/code/my-app` → `my-app`)
- Or infer from the conversation context
- Sanitize: replace spaces with hyphens, remove special characters

### 3. Ensure project exists in vault
Check if `$VAULT/Projects/$PROJECT_NAME/` exists. If not:
```bash
mkdir -p "$VAULT/Projects/$PROJECT_NAME/sessions"
```
Then create `$VAULT/Projects/$PROJECT_NAME/Context.md` using this template:
```markdown
---
date: YYYY-MM-DD
tags: [project, in-progress]
type: project
status: active
---

# Project: ProjectName

## Overview


## Tech Stack
-

## Goals & Requirements
-

## Architecture Notes
>

## Design Notes
>

## Claude Sessions
- [[]]

## Resources & References
-

## Status
- **Started:** YYYY-MM-DD
- **Current phase:**
- **Next milestone:**
```

### 4. Write the session note
Create `$VAULT/Projects/$PROJECT_NAME/sessions/YYYY-MM-DD - $TITLE.md`:

```markdown
---
date: YYYY-MM-DD
project: ProjectName
tags: [claude-session, development]
type: session
---

# YYYY-MM-DD - Title

## Goal
What we were trying to accomplish.

## What Was Built / Changed
Key implementation details, files touched, components created.

## Key Decisions & Reasoning
> What was decided and why — especially non-obvious choices.

## Learnings & Gotchas
> Things worth remembering for next time. Errors hit, edge cases, surprises.

## Code Snippets / Patterns
```
Paste any reusable patterns, commands, or code here
```

## Next Steps
- [ ]

## Links & References
-
```

### 5. Populate the note
Fill in all sections from the actual session:
- **Goal**: What was the user trying to accomplish?
- **What Was Built / Changed**: List files created/modified, features built
- **Key Decisions & Reasoning**: Non-obvious choices made and why
- **Learnings & Gotchas**: Errors hit, edge cases, surprises
- **Code Snippets / Patterns**: Any reusable code worth keeping
- **Next Steps**: Open tasks or follow-ups from the conversation
- **Links & References**: Any URLs, docs, or resources referenced

### 6. Confirm to user
Tell the user where the note was saved:
> ✅ Session saved to `Projects/[ProjectName]/sessions/YYYY-MM-DD - Title.md`

## Important Notes

- Date format is always `YYYY-MM-DD` (use today's date)
- Session titles should be short and descriptive (3–6 words, title case)
- If the project already has a `Context.md`, do NOT overwrite it
- Always create the `sessions/` subfolder if it's missing
- The vault path is `/Users/emadabdulrahim/Documents/Obsidian Vault`
