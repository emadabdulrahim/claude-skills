---
name: worktree
description: Performs work in an isolated git worktree, creates a PR, and cleans up automatically. Use when the user wants isolated work that won't affect their current local branch, or when they mention "worktree", "isolated", "parallel work", or "don't touch my current branch".
---

<objective>
Perform requested work in a completely isolated git worktree, then create a PR and clean up. This ensures the user's current local work is never touched or corrupted.

The workflow guarantees:
- Work happens in `.worktrees/branch-name`, completely isolated
- User's current branch/changes are untouched
- All work is pushed to remote before cleanup
- PR is created for easy review
- Worktree is cleaned up only after verifying remote push
</objective>

<quick_start>
When user requests isolated work:

```bash
# 1. Create isolated worktree
bash ~/.claude/skills/worktree/scripts/worktree-work.sh create feature-name

# 2. Switch to worktree directory
cd $(bash ~/.claude/skills/worktree/scripts/worktree-work.sh path feature-name)

# 3. Do the requested work...

# 4. Commit, push, create PR
git add -A
git commit -m "feat: description"
git push -u origin feature-name
gh pr create --title "Title" --body "Description"

# 5. Return to original directory and cleanup
cd /original/repo/path
bash ~/.claude/skills/worktree/scripts/worktree-work.sh cleanup feature-name
```
</quick_start>

<essential_principles>
**NEVER touch the user's current working directory until cleanup is complete.**

1. All work happens inside `.worktrees/branch-name`
2. Always `cd` to the worktree path before making any file changes
3. Push to remote BEFORE attempting cleanup
4. Cleanup will FAIL if work isn't pushed (this is a safety feature)
5. Return PR URL to user so they can review/merge when ready
</essential_principles>

<workflow>
**Step 1: Create Worktree**

Generate a descriptive branch name from the task, then create the worktree:

```bash
bash ~/.claude/skills/worktree/scripts/worktree-work.sh create <branch-name>
```

The script will:
- Fail if branch/worktree already exists (safe default)
- Fetch latest from origin/main
- Create worktree in `.worktrees/<branch-name>`
- Copy all `.env*` files from main repo
- Add `.worktrees` to `.gitignore`

**Step 2: Switch Context**

Get the worktree path and cd into it:

```bash
cd $(bash ~/.claude/skills/worktree/scripts/worktree-work.sh path <branch-name>)
```

Verify you're in the right place:
```bash
pwd  # Should show .worktrees/<branch-name>
git branch --show-current  # Should show <branch-name>
```

**Step 3: Do the Work**

Perform the requested task. All file operations happen in the worktree.

**Step 4: Commit and Push**

```bash
git add -A
git commit -m "$(cat <<'EOF'
<type>: <description>

<body if needed>

🤖 Generated with [Claude Code](https://claude.com/claude-code)

Co-Authored-By: Claude <noreply@anthropic.com>
EOF
)"
git push -u origin <branch-name>
```

**Step 5: Create PR**

```bash
gh pr create --title "<title>" --body "$(cat <<'EOF'
## Summary
<bullet points>

## Test plan
- [ ] <how to verify>

🤖 Generated with [Claude Code](https://claude.com/claude-code)
EOF
)"
```

Capture and report the PR URL to the user.

**Step 6: Cleanup**

Return to the original repo directory (NOT the worktree), then cleanup:

```bash
cd <original-repo-path>
bash ~/.claude/skills/worktree/scripts/worktree-work.sh cleanup <branch-name>
```

The script will:
- Verify branch is pushed to remote
- Verify no uncommitted changes
- Verify local matches remote
- Remove the worktree
- Prune git worktree references

**Only proceed with cleanup if all verifications pass.**
</workflow>

<branch_naming>
Generate branch names from the task:

| Task Type | Pattern | Example |
|-----------|---------|---------|
| Feature | `feat/<short-desc>` | `feat/add-dark-mode` |
| Bug fix | `fix/<short-desc>` | `fix/login-redirect` |
| Refactor | `refactor/<short-desc>` | `refactor/auth-service` |
| Chore | `chore/<short-desc>` | `chore/update-deps` |

Keep branch names lowercase, use hyphens, max 50 chars.
</branch_naming>

<error_handling>
**If worktree creation fails:**
- Check if branch already exists: `git branch -a | grep <name>`
- Check if worktree exists: `ls -la .worktrees/`
- User may need to choose a different branch name

**If cleanup fails (work not pushed):**
- This is intentional safety! Work must be on remote.
- Run `git push -u origin <branch-name>` from the worktree
- Then retry cleanup

**If cleanup fails (uncommitted changes):**
- Safety feature! Commit your work first.
- Run `git add -A && git commit -m "message"` then `git push`
- Then retry cleanup

**If PR creation fails:**
- Check `gh auth status` for authentication
- Ensure branch is pushed: `git push -u origin <branch-name>`
- Try `gh pr create` again
</error_handling>

<success_criteria>
The workflow is complete when:
- [ ] Worktree created in `.worktrees/<branch-name>`
- [ ] Requested work completed in worktree
- [ ] Changes committed with descriptive message
- [ ] Branch pushed to origin
- [ ] PR created and URL reported to user
- [ ] Worktree cleaned up
- [ ] User informed they can checkout the branch later to test locally
</success_criteria>

<user_communication>
At the end, tell the user:

```
✓ Work completed in isolated worktree
✓ PR created: <PR-URL>
✓ Worktree cleaned up

When you're ready to test locally:
  git fetch origin
  git checkout <branch-name>
```
</user_communication>
