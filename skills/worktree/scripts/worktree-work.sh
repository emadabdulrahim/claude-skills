#!/bin/bash

# Worktree Work Manager
# Safe worktree creation and cleanup for isolated agent work
# Safety-first: verifies remote push before cleanup

set -e

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

# Get repo root (works from any subdirectory)
get_git_root() {
  git rev-parse --show-toplevel 2>/dev/null
}

GIT_ROOT=$(get_git_root)
if [[ -z "$GIT_ROOT" ]]; then
  echo -e "${RED}Error: Not in a git repository${NC}"
  exit 1
fi

WORKTREE_DIR="$GIT_ROOT/.worktrees"

# Ensure .worktrees is in .gitignore
ensure_gitignore() {
  local gitignore="$GIT_ROOT/.gitignore"
  if [[ -f "$gitignore" ]]; then
    if ! grep -q "^\.worktrees$" "$gitignore" 2>/dev/null; then
      echo ".worktrees" >> "$gitignore"
      echo -e "${GREEN}✓ Added .worktrees to .gitignore${NC}"
    fi
  else
    echo ".worktrees" > "$gitignore"
    echo -e "${GREEN}✓ Created .gitignore with .worktrees${NC}"
  fi
}

# Copy .env files from main repo to worktree
copy_env_files() {
  local worktree_path="$1"

  for f in "$GIT_ROOT"/.env*; do
    if [[ -f "$f" ]]; then
      local basename=$(basename "$f")
      if [[ "$basename" != ".env.example" ]]; then
        cp "$f" "$worktree_path/$basename"
        echo -e "  ${GREEN}✓ Copied $basename${NC}"
      fi
    fi
  done
}

# Create worktree for isolated work
create() {
  local branch_name="$1"

  if [[ -z "$branch_name" ]]; then
    echo -e "${RED}Error: Branch name required${NC}"
    echo "Usage: worktree-work.sh create <branch-name>"
    exit 1
  fi

  local worktree_path="$WORKTREE_DIR/$branch_name"

  # Check if worktree already exists
  if [[ -d "$worktree_path" ]]; then
    echo -e "${RED}Error: Worktree already exists: $branch_name${NC}"
    echo -e "Path: $worktree_path"
    exit 1
  fi

  # Check if branch already exists
  if git show-ref --verify --quiet "refs/heads/$branch_name" 2>/dev/null; then
    echo -e "${RED}Error: Branch already exists: $branch_name${NC}"
    exit 1
  fi

  # Determine main branch
  local main_branch="main"
  if ! git show-ref --verify --quiet "refs/heads/main" 2>/dev/null; then
    if git show-ref --verify --quiet "refs/heads/master" 2>/dev/null; then
      main_branch="master"
    else
      echo -e "${RED}Error: Neither 'main' nor 'master' branch found${NC}"
      exit 1
    fi
  fi

  echo -e "${BLUE}Creating isolated worktree: $branch_name${NC}"
  echo "  Base: $main_branch"
  echo "  Path: $worktree_path"

  # Fetch latest from origin
  echo -e "${BLUE}Fetching latest from origin...${NC}"
  git fetch origin "$main_branch" --quiet

  # Create worktree directory
  mkdir -p "$WORKTREE_DIR"
  ensure_gitignore

  # Create worktree from origin/main (latest remote, not local)
  echo -e "${BLUE}Creating worktree...${NC}"
  git worktree add -b "$branch_name" "$worktree_path" "origin/$main_branch"

  # Copy env files
  echo -e "${BLUE}Copying environment files...${NC}"
  copy_env_files "$worktree_path"

  echo ""
  echo -e "${GREEN}✓ Worktree created successfully!${NC}"
  echo ""
  echo -e "Worktree path: ${BLUE}$worktree_path${NC}"
  echo -e "Branch: ${BLUE}$branch_name${NC}"
}

# Verify branch is pushed to remote
verify_pushed() {
  local branch_name="$1"
  local worktree_path="$WORKTREE_DIR/$branch_name"

  if [[ ! -d "$worktree_path" ]]; then
    echo -e "${RED}Error: Worktree not found: $branch_name${NC}"
    exit 1
  fi

  # Check if branch exists on remote
  if ! git ls-remote --exit-code --heads origin "$branch_name" &>/dev/null; then
    echo -e "${RED}Error: Branch not pushed to remote: $branch_name${NC}"
    echo "Push the branch first: git push -u origin $branch_name"
    exit 1
  fi

  # Check for uncommitted changes
  cd "$worktree_path"
  if [[ -n $(git status --porcelain) ]]; then
    echo -e "${RED}Error: Uncommitted changes in worktree${NC}"
    git status --short
    exit 1
  fi

  # Check if local is ahead of remote
  local local_sha=$(git rev-parse HEAD)
  local remote_sha=$(git rev-parse "origin/$branch_name" 2>/dev/null || echo "")

  if [[ "$local_sha" != "$remote_sha" ]]; then
    echo -e "${RED}Error: Local branch differs from remote${NC}"
    echo "Local:  $local_sha"
    echo "Remote: $remote_sha"
    echo "Push your changes first"
    exit 1
  fi

  echo -e "${GREEN}✓ Branch safely pushed to remote${NC}"
}

# Clean up worktree (only after verification)
cleanup() {
  local branch_name="$1"

  if [[ -z "$branch_name" ]]; then
    echo -e "${RED}Error: Branch name required${NC}"
    echo "Usage: worktree-work.sh cleanup <branch-name>"
    exit 1
  fi

  local worktree_path="$WORKTREE_DIR/$branch_name"

  if [[ ! -d "$worktree_path" ]]; then
    echo -e "${YELLOW}Worktree not found: $branch_name${NC}"
    echo "Nothing to clean up."
    exit 0
  fi

  # Safety check: verify pushed
  echo -e "${BLUE}Verifying branch is safely pushed...${NC}"
  verify_pushed "$branch_name"

  # Return to git root if we're in the worktree
  cd "$GIT_ROOT"

  echo -e "${BLUE}Removing worktree...${NC}"
  git worktree remove "$worktree_path" --force

  echo -e "${BLUE}Pruning worktree references...${NC}"
  git worktree prune

  # Clean up empty .worktrees directory
  if [[ -d "$WORKTREE_DIR" && -z "$(ls -A "$WORKTREE_DIR" 2>/dev/null)" ]]; then
    rmdir "$WORKTREE_DIR" 2>/dev/null || true
  fi

  echo ""
  echo -e "${GREEN}✓ Worktree cleaned up successfully!${NC}"
  echo -e "Branch ${BLUE}$branch_name${NC} remains on remote for PR/merge"
}

# Get worktree path for a branch
path() {
  local branch_name="$1"

  if [[ -z "$branch_name" ]]; then
    echo -e "${RED}Error: Branch name required${NC}"
    exit 1
  fi

  local worktree_path="$WORKTREE_DIR/$branch_name"

  if [[ ! -d "$worktree_path" ]]; then
    echo -e "${RED}Error: Worktree not found: $branch_name${NC}"
    exit 1
  fi

  echo "$worktree_path"
}

# List worktrees
list() {
  if [[ ! -d "$WORKTREE_DIR" ]]; then
    echo -e "${YELLOW}No worktrees found${NC}"
    exit 0
  fi

  echo -e "${BLUE}Active worktrees:${NC}"
  for worktree_path in "$WORKTREE_DIR"/*; do
    if [[ -d "$worktree_path" ]]; then
      local name=$(basename "$worktree_path")
      local branch=$(git -C "$worktree_path" rev-parse --abbrev-ref HEAD 2>/dev/null || echo "unknown")
      echo "  $name → $branch"
    fi
  done
}

# Show help
help() {
  cat << 'EOF'
Worktree Work Manager - Safe isolated development

Usage: worktree-work.sh <command> [options]

Commands:
  create <branch-name>    Create new worktree from latest main/master
  cleanup <branch-name>   Remove worktree (only after verifying push)
  verify <branch-name>    Check if branch is safely pushed
  path <branch-name>      Print worktree path
  list                    List active worktrees
  help                    Show this help

Safety Features:
  - Fails if branch/worktree already exists
  - Creates from origin/main (not local main)
  - Copies .env files automatically
  - Cleanup ONLY works if branch is pushed to remote
  - Cleanup fails if there are uncommitted changes
  - Cleanup fails if local differs from remote

Examples:
  worktree-work.sh create feature-auth
  worktree-work.sh path feature-auth
  worktree-work.sh cleanup feature-auth
EOF
}

# Main
case "${1:-help}" in
  create)  create "$2" ;;
  cleanup) cleanup "$2" ;;
  verify)  verify_pushed "$2" ;;
  path)    path "$2" ;;
  list)    list ;;
  help|*)  help ;;
esac
