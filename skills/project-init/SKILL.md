# Project Init Skill

Initialize a new project in Moody's Obsidian vault with a full `Context.md` and `sessions/` folder.

## What This Skill Does

When starting a new project, this skill:
1. Asks for project name, description, tech stack, and goal in one shot
2. Creates `Projects/[ProjectName]/Context.md` populated with the provided info
3. Creates `Projects/[ProjectName]/sessions/` subfolder ready for session notes
4. Confirms setup to the user

## Vault Location

`/Users/emadabdulrahim/Documents/Obsidian Vault`

Also stored at `~/.claude/obsidian.json`:
```json
{ "vaultPath": "/Users/emadabdulrahim/Documents/Obsidian Vault" }
```

## Steps to Execute

### 1. Gather project info

Ask the user (in a single message) for:
- **Project name** — short, no spaces preferred (e.g. `MyApp`, `Portfolio-Redesign`)
- **Description** — one sentence: what is this and why does it exist?
- **Tech stack** — languages, frameworks, tools (e.g. Next.js, TypeScript, Convex, Tailwind)
- **Goal** — what does success look like for this project?

If the user already provided any of this information, use it and only ask for what's missing.

### 2. Sanitize the project name
- Replace spaces with hyphens
- Remove special characters except hyphens and underscores
- Use title-case or preserve user's casing

### 3. Check for existing project
```bash
ls "$VAULT/Projects/$PROJECT_NAME/" 2>/dev/null
```
If it already exists, warn the user and ask if they want to continue (will not overwrite existing `Context.md`).

### 4. Create the project structure
```bash
mkdir -p "$VAULT/Projects/$PROJECT_NAME/sessions"
```

### 5. Write Context.md
Create `$VAULT/Projects/$PROJECT_NAME/Context.md` populated with the gathered info:

```markdown
---
date: YYYY-MM-DD
tags: [project, in-progress]
type: project
status: active
---

# Project: ProjectName

## Overview
[User's description]

## Tech Stack
- [Each tech item on its own line]

## Goals & Requirements
- [User's goal]

## Architecture Notes
> Add key structural decisions and reasoning here as the project evolves.

## Design Notes
> Add UI/UX decisions, design system approach, component patterns here.

## Claude Sessions
> Links to session notes will appear here.
- [[]]

## Resources & References
-

## Status
- **Started:** YYYY-MM-DD
- **Current phase:** Planning
- **Next milestone:**
```

### 6. Write obsidian.json if missing
```bash
echo '{"vaultPath":"/Users/emadabdulrahim/Documents/Obsidian Vault"}' > ~/.claude/obsidian.json
```

### 7. Confirm to user
Tell the user what was created:
> ✅ Project initialized:
> - `Projects/ProjectName/Context.md` — project overview
> - `Projects/ProjectName/sessions/` — ready for session notes
>
> Run `/session-save` at the end of any session to log your work.

## Important Notes

- Never overwrite an existing `Context.md` — only create it if it doesn't exist
- Always create the `sessions/` subfolder
- Date format is always `YYYY-MM-DD` (use today's date)
- The vault is at `/Users/emadabdulrahim/Documents/Obsidian Vault`
- After creating the project, suggest the user run `/session-save` at the end of their first session
