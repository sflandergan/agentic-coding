#!/usr/bin/env bash
#
# copy.sh — Copy the agentic-coding toolkit into an existing Git project.
#
# Merges toolkit assets into a target project, preserving user-customized
# files and prompting before overwriting non-mergeable content.

set -euo pipefail

# ---------------------------------------------------------------------------
# Resolve toolkit root
# ---------------------------------------------------------------------------
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

die() {
  echo "ERROR: $*" >&2
  exit 1
}

require_tool() {
  local tool="$1"
  local hint="$2"
  if ! command -v "$tool" &>/dev/null; then
    die "'$tool' is required but not found on PATH. $hint"
  fi
}

warn_tool() {
  local tool="$1"
  local hint="$2"
  if ! command -v "$tool" &>/dev/null; then
    echo "WARNING: '$tool' is not installed. $hint"
    return 1
  fi
  return 0
}

# Prompt yes/no. $1 = prompt text, $2 = default (y or n). Returns 0 for yes.
ask_yn() {
  local prompt="$1"
  local default="${2:-n}"
  local hint
  if [[ "$default" == "y" ]]; then
    hint="Y/n"
  else
    hint="y/N"
  fi
  local reply
  read -rp "$prompt [$hint]: " reply
  reply="${reply:-$default}"
  reply_lower="$(echo "$reply" | tr '[:upper:]' '[:lower:]')"
  [[ "$reply_lower" == "y" || "$reply_lower" == "yes" ]]
}

# Ensure the .claude/skills/<name> symlink reflects the chosen SKILLS_MODE.
#   skip     -> never touch symlinks
#   add      -> create only when nothing exists (new or unlinked skill)
#   override -> always (re)point to the canonical target
ensure_symlink() {
  local skill_name="$1"
  local link_path="$TARGET/.claude/skills/$skill_name"
  local expected_target="../../.agents/skills/$skill_name"

  case "$SKILLS_MODE" in
    skip)
      return
      ;;
    add)
      [[ -d "$TARGET/.agents/skills/$skill_name" ]] || return
      # Leave anything already present untouched in add-only mode.
      [[ -L "$link_path" || -e "$link_path" ]] && return
      mkdir -p "$TARGET/.claude/skills"
      ln -s "$expected_target" "$link_path"
      COPIED+=(".claude/skills/$skill_name symlink (new)")
      ;;
    override)
      mkdir -p "$TARGET/.claude/skills"
      if [[ -L "$link_path" ]]; then
        [[ "$(readlink "$link_path")" == "$expected_target" ]] && return
        rm -f "$link_path"
        ln -s "$expected_target" "$link_path"
        COPIED+=(".claude/skills/$skill_name symlink (repointed)")
      elif [[ -e "$link_path" ]]; then
        rm -rf "$link_path"
        ln -s "$expected_target" "$link_path"
        COPIED+=(".claude/skills/$skill_name symlink (replaced non-symlink)")
      else
        ln -s "$expected_target" "$link_path"
        COPIED+=(".claude/skills/$skill_name symlink (new)")
      fi
      ;;
  esac
}

# ---------------------------------------------------------------------------
# 1. Validate arguments
# ---------------------------------------------------------------------------
if [[ $# -ne 1 ]]; then
  die "Usage: $0 <target-project-path>"
fi

TARGET="$1"

warn_deprecation() {
  cat >&2 <<'EOF'
WARNING: installer scripts are deprecated and will be removed in the next release.
Install the setup skill using the current command documented in README.md.
EOF
}
warn_deprecation

# Resolve to absolute path
if [[ -d "$TARGET" ]]; then
  TARGET="$(cd "$TARGET" && pwd)"
else
  die "Target '$TARGET' does not exist."
fi

# ---------------------------------------------------------------------------
# 2. Validate target is a Git repo with clean working tree
# ---------------------------------------------------------------------------
if ! git -C "$TARGET" rev-parse --git-dir &>/dev/null; then
  die "'$TARGET' is not a Git repository."
fi

if [[ -n "$(git -C "$TARGET" status --short 2>/dev/null)" ]]; then
  die "Working tree in '$TARGET' is dirty. Please commit or stash changes before running copy."
fi

echo "Target project: $TARGET"

# ---------------------------------------------------------------------------
# 3. Check required tools
# ---------------------------------------------------------------------------
require_tool jq "Install with: brew install jq"
NPX_AVAILABLE=true
warn_tool npx "Install Node.js (provides npx) to enable remote skill installation. It will be skipped." || NPX_AVAILABLE=false

# ---------------------------------------------------------------------------
# 4. Prompt for stack
# ---------------------------------------------------------------------------
echo ""
echo "Select a stack:"
select STACK_choice in "pnpm" "maven"; do
  if [[ -n "$STACK_choice" ]]; then
    STACK="$STACK_choice"
    break
  fi
  echo "Invalid selection. Please choose 1 or 2."
done

# ---------------------------------------------------------------------------
# 5. Prompt for model option
# ---------------------------------------------------------------------------
echo ""
echo "Select model option:"
select MODEL_choice in "opencode-go only" "opencode-go + OpenAI"; do
  case "$MODEL_choice" in
    "opencode-go only")
      MODELS="opencode-go"
      break
      ;;
    "opencode-go + OpenAI")
      MODELS="opencode-go+openai"
      break
      ;;
    *)
      echo "Invalid selection. Please choose 1 or 2."
      ;;
  esac
done

# Ask up front whether to override an existing opencode.json's model selection.
# Only relevant when the target already has one; a new file always gets the
# selected models regardless.
OVERRIDE_MODELS=false
if [[ -f "$TARGET/opencode.json" ]]; then
  echo ""
  if ask_yn "Override model selection in existing opencode.json?" "n"; then
    OVERRIDE_MODELS=true
  fi
fi

# ---------------------------------------------------------------------------
# 5b. Prompt for skills handling mode
# ---------------------------------------------------------------------------
echo ""
echo "How should skills be handled?"
select SKILLS_choice in "Don't modify skills" "Add skills only" "Override skills"; do
  case "$SKILLS_choice" in
    "Don't modify skills") SKILLS_MODE="skip"; break ;;
    "Add skills only")     SKILLS_MODE="add"; break ;;
    "Override skills")      SKILLS_MODE="override"; break ;;
    *) echo "Invalid selection. Please choose 1, 2, or 3." ;;
  esac
done

# ---------------------------------------------------------------------------
# 6. Build staging directory
# ---------------------------------------------------------------------------
STAGE="$(mktemp -d)"
trap 'rm -rf "$STAGE"' EXIT

echo "Building staging area in $STAGE ..."

# --- 6a. Copy template directories and native agent definitions (base layer) ---
mkdir -p "$STAGE/.opencode/agents"
cp -R "$ROOT/agents/opencode/subagents/." "$STAGE/.opencode/agents"
cp -R "$ROOT/templates/claude" "$STAGE/.claude"
mkdir -p "$STAGE/.agents/skills"
cp -R "$ROOT/skills/." "$STAGE/.agents/skills"
cp -R "$ROOT/templates/docs" "$STAGE/docs"

# --- 6b. Copy root files from templates ---
cp "$ROOT/templates/AGENTS.md" "$STAGE/AGENTS.md"
cp "$ROOT/templates/CLAUDE.md" "$STAGE/CLAUDE.md"
cp "$ROOT/templates/CONTEXT-MAP.md" "$STAGE/CONTEXT-MAP.md"
cp "$ROOT/templates/opencode/opencode.json" "$STAGE/opencode.json"
cp "$ROOT/templates/opencode/models-openai.json" "$STAGE/models-openai.json"
cp "$ROOT/core/skills-lock.json" "$STAGE/skills-lock.json"

# --- 6c. Merge stack overlays (stack overrides core) ---

# skills-lock.json: merge only if stack has one
if [[ -f "$ROOT/stacks/$STACK/skills-lock.json" ]]; then
  jq -s '{ version: (.[0].version // .[1].version // 1), skills: ((.[0].skills // {}) * (.[1].skills // {})) }' \
    "$ROOT/core/skills-lock.json" "$ROOT/stacks/$STACK/skills-lock.json" > "$STAGE/skills-lock.json"
else
  cp "$ROOT/core/skills-lock.json" "$STAGE/skills-lock.json"
fi

# --- 6d. AGENTS.md: concatenate template + stack (stack appended) ---
if [[ -f "$ROOT/stacks/$STACK/AGENTS.md" ]]; then
  {
    cat "$ROOT/templates/AGENTS.md"
    echo ""
    cat "$ROOT/stacks/$STACK/AGENTS.md"
  } > "$STAGE/AGENTS.md"
else
  cp "$ROOT/templates/AGENTS.md" "$STAGE/AGENTS.md"
fi

# --- 6e. Role docs: concatenate template + stack additions ---
mkdir -p "$STAGE/docs/agents"

_seen_role=""
for f in "$ROOT/templates/docs/agents/"*.md "$ROOT/stacks/$STACK/docs/agents/"*.md; do
  [[ -f "$f" ]] || continue
  fname="$(basename "$f")"
  # Skip if already processed (simple string-based dedup for bash 3 compat)
  if [[ " $_seen_role " == *" $fname "* ]]; then
    continue
  fi
  _seen_role="$_seen_role $fname"

  template_file="$ROOT/templates/docs/agents/$fname"
  stack_file="$ROOT/stacks/$STACK/docs/agents/$fname"

  if [[ -f "$template_file" && -f "$stack_file" ]]; then
    {
      cat "$template_file"
      echo ""
      cat "$stack_file"
    } > "$STAGE/docs/agents/$fname"
  elif [[ -f "$template_file" ]]; then
    cp "$template_file" "$STAGE/docs/agents/$fname"
  elif [[ -f "$stack_file" ]]; then
    cp "$stack_file" "$STAGE/docs/agents/$fname"
  fi
done

# --- 6f. OpenAI patch (model option) ---
if [[ "$MODELS" == "opencode-go+openai" ]]; then
  jq -s '.[0] * .[1]' "$STAGE/opencode.json" "$ROOT/templates/opencode/models-openai.json" > "$STAGE/opencode.json.tmp"
  mv "$STAGE/opencode.json.tmp" "$STAGE/opencode.json"
fi

echo "Staging area ready."

# ---------------------------------------------------------------------------
# Track files that are skipped for the summary
# ---------------------------------------------------------------------------
SKIPPED=()
COPIED=()

# ---------------------------------------------------------------------------
# 7a. Classify existing opencode.json before the first target write
# ---------------------------------------------------------------------------
# A file carrying both the native `agents` and legacy `agent` namespaces cannot
# be merged deterministically, so it stops before any target write. The
# classified namespace is reused by the merge step below.
AGENT_KEY=""
if [[ -f "$TARGET/opencode.json" ]]; then
  agent_shape=$(jq -r '
    (has("agents")) as $native | (has("agent")) as $legacy |
    if $native and $legacy then "mixed" elif $native then "native" else "legacy" end
  ' "$TARGET/opencode.json") || die "Unable to parse '$TARGET/opencode.json'."

  if [[ "$agent_shape" == "mixed" ]]; then
    die "opencode.json declares both 'agents' and 'agent'. Reconcile it into one namespace first, then rerun copy; nothing was changed."
  fi

  if [[ "$agent_shape" == "native" ]]; then
    AGENT_KEY="agents"
  else
    AGENT_KEY="agent"
  fi
fi

# ---------------------------------------------------------------------------
# 7b. AGENTS.md and CLAUDE.md handling
# ---------------------------------------------------------------------------
if [[ -s "$TARGET/AGENTS.md" ]]; then
  echo ""
  echo "AGENTS.md already exists in the target."
  if ask_yn "Keep it as-is? (no = append the toolkit's AGENTS.md to it)" "y"; then
    SKIPPED+=("AGENTS.md (existing non-empty, kept as-is)")
  else
    {
      cat "$TARGET/AGENTS.md"
      echo ""
      cat "$STAGE/AGENTS.md"
    } > "$STAGE/AGENTS.md.tmp"
    mv "$STAGE/AGENTS.md.tmp" "$TARGET/AGENTS.md"
    COPIED+=("AGENTS.md (merged)")
  fi
else
  cp "$STAGE/AGENTS.md" "$TARGET/AGENTS.md"
  COPIED+=("AGENTS.md (new)")
fi

if [[ -f "$TARGET/CLAUDE.md" ]]; then
  SKIPPED+=("CLAUDE.md (existing, skipped)")
else
  cp "$STAGE/CLAUDE.md" "$TARGET/CLAUDE.md"
  COPIED+=("CLAUDE.md (new)")
fi

if [[ -f "$TARGET/opencode.json" ]]; then
  # AGENT_KEY was classified in section 7a before any target write.
  if [[ "$OVERRIDE_MODELS" == "true" ]]; then
    # Overlay the selected profile's models onto the existing file. Each staged
    # agent contributes only its model, the subagent mode, and the `disabled`
    # flag. A profile's variant is encoded in the model identifier as
    # `provider/model#variant`, so the whole staged value is written and any
    # stale separate `variant` key is dropped. Only a `model` field makes an
    # agent a model override, so plan-style entries keep their staged `disabled`
    # flags but gain no null model. Permissions, prompts, colors, modes not set
    # by the profile, and other per-agent customization are preserved. A
    # legacy-only target receives the title model in `small_model` and never
    # gains a competing native namespace.
    jq -s --arg agent_key "$AGENT_KEY" '
      .[0] as $existing | .[1] as $staged |
      ($staged.agents // {}) as $profiles |
      def profile_model:
        .model + (if has("variant") then "#" + .variant else "" end);
      $existing
      | .model = ($staged.model // $existing.model)
      | if $agent_key == "agent" and ($profiles.title.model // null) != null
        then .small_model = $profiles.title.model else . end
      | .[$agent_key] = (
          reduce ($profiles | to_entries[] | select(.key != "title")) as $e
            ($existing[$agent_key] // {};
             .[$e.key] = (
               (.[$e.key] // {})
               | if ($e.value | has("model")) then
                   .model = ($e.value | profile_model) | del(.variant)
                 else . end
               | if ($e.value | has("mode")) then .mode = $e.value.mode else . end
               | if ($e.value | has("disabled")) then .disabled = $e.value.disabled else . end
             ))
        )
    ' "$TARGET/opencode.json" "$STAGE/opencode.json" > "$STAGE/opencode.json.tmp"
    mv "$STAGE/opencode.json.tmp" "$TARGET/opencode.json"
    COPIED+=("opencode.json (models overridden)")
  else
    jq -s --arg agent_key "$AGENT_KEY" '
      .[0] as $existing | .[1] as $staged |
      $existing | .[$agent_key] = (($staged.agents // {}) * ($existing[$agent_key] // {}))
    ' "$TARGET/opencode.json" "$STAGE/opencode.json" > "$STAGE/opencode.json.tmp"
    mv "$STAGE/opencode.json.tmp" "$TARGET/opencode.json"
    COPIED+=("opencode.json (merged agent entries)")
  fi
else
  cp "$STAGE/opencode.json" "$TARGET/opencode.json"
  COPIED+=("opencode.json (new)")
fi

# ---------------------------------------------------------------------------
# 10. .opencode/agents/*.md handling
# ---------------------------------------------------------------------------
echo ""
for agent_file in "$STAGE/.opencode/agents/"*.md; do
  [[ -f "$agent_file" ]] || continue
  fname="$(basename "$agent_file")"
  dst="$TARGET/.opencode/agents/$fname"
  if [[ -e "$dst" ]]; then
    if [[ "$SKILLS_MODE" == "override" ]]; then
      mkdir -p "$TARGET/.opencode/agents"
      cp "$agent_file" "$dst"
      COPIED+=(".opencode/agents/$fname (overwritten)")
    else
      SKIPPED+=(".opencode/agents/$fname (existing, skipped)")
    fi
  elif [[ "$SKILLS_MODE" == "skip" ]]; then
    SKIPPED+=(".opencode/agents/$fname (new, skipped: don't modify)")
  else
    mkdir -p "$TARGET/.opencode/agents"
    cp "$agent_file" "$dst"
    COPIED+=(".opencode/agents/$fname (new)")
  fi
done

# ---------------------------------------------------------------------------
# 11. .agents/skills/<authored-skill>/ handling
# ---------------------------------------------------------------------------
echo ""
AUTHORED_SKILLS=(
  brainstorm
  bugfix
  domain-modeling
  feature-documentation
  finish
  git-publish
  github-pr-comments
  grill-with-docs
  grilling
  idea
  implement
  implement-task
  planner
  planning-structure
  review-code
  review-plan
  ui-design
  ui-design-task
  verification-before-completion
)
for skill_name in "${AUTHORED_SKILLS[@]}"; do
  src="$STAGE/.agents/skills/$skill_name"
  dst="$TARGET/.agents/skills/$skill_name"
  if [[ -e "$dst" ]]; then
    if [[ "$SKILLS_MODE" == "override" ]]; then
      rm -rf "$dst"
      mkdir -p "$TARGET/.agents/skills"
      cp -R "$src" "$dst"
      COPIED+=(".agents/skills/$skill_name/ (overwritten)")
    else
      SKIPPED+=(".agents/skills/$skill_name/ (existing, skipped)")
    fi
  elif [[ "$SKILLS_MODE" == "skip" ]]; then
    SKIPPED+=(".agents/skills/$skill_name/ (new, skipped: don't modify)")
  else
    mkdir -p "$TARGET/.agents/skills"
    cp -R "$src" "$dst"
    COPIED+=(".agents/skills/$skill_name/ (new)")
  fi
  # Symlink follows the skill action (see ensure_symlink / SKILLS_MODE).
  ensure_symlink "$skill_name"
done

# ---------------------------------------------------------------------------
# 12. .claude/README.md handling
# ---------------------------------------------------------------------------
echo ""
if [[ -f "$TARGET/.claude/README.md" ]]; then
  if ask_yn "Overwrite .claude/README.md?" "n"; then
    cp "$STAGE/.claude/README.md" "$TARGET/.claude/README.md"
    COPIED+=(".claude/README.md (overwritten)")
  else
    SKIPPED+=(".claude/README.md (existing, skipped)")
  fi
else
  mkdir -p "$TARGET/.claude"
  cp "$STAGE/.claude/README.md" "$TARGET/.claude/README.md"
  COPIED+=(".claude/README.md (new)")
fi

# ---------------------------------------------------------------------------
# 13. DDD docs and area docs — create missing files only, never overwrite
#     Silent skip with a printed notice per file.
# ---------------------------------------------------------------------------
echo ""
# Top-level area docs
for doc_file in "$STAGE/docs/ARCHITECTURE.md" "$STAGE/docs/CODING_GUIDELINES.md" \
                "$STAGE/docs/TESTING.md" "$STAGE/docs/LOGGING.md" "$STAGE/CONTEXT-MAP.md"; do
  [[ -f "$doc_file" ]] || continue
  fname="$(basename "$doc_file")"
  if [[ "$fname" == "CONTEXT-MAP.md" ]]; then
    target_path="$TARGET/$fname"
  else
    target_path="$TARGET/docs/$fname"
  fi
  if [[ -f "$target_path" ]]; then
    SKIPPED+=("$fname (existing, skipped)")
  else
    mkdir -p "$(dirname "$target_path")"
    cp "$doc_file" "$target_path"
    COPIED+=("$fname (new)")
  fi
done

# Recursive docs: docs/agents/, docs/contexts/, docs/adr/, docs/features/
for subdir in agents contexts adr features; do
  src_dir="$STAGE/docs/$subdir"
  [[ -d "$src_dir" ]] || continue
  while IFS= read -r -d '' file; do
    rel="${file#"$STAGE/docs/"}"
    target_path="$TARGET/docs/$rel"
    if [[ -f "$target_path" ]]; then
      SKIPPED+=("docs/$rel (existing, skipped)")
    else
      mkdir -p "$(dirname "$target_path")"
      cp "$file" "$target_path"
      COPIED+=("docs/$rel (new)")
    fi
  done < <(find "$src_dir" -type f -not -name '.gitkeep' -print0)
done

# ---------------------------------------------------------------------------
# 14. skills-lock.json handling
# ---------------------------------------------------------------------------
echo ""
if [[ -f "$TARGET/skills-lock.json" ]]; then
  jq -s '{ version: (.[0].version // .[1].version // 1), skills: ((.[1].skills // {}) * (.[0].skills // {})) }' \
    "$TARGET/skills-lock.json" "$STAGE/skills-lock.json" > "$STAGE/skills-lock.json.tmp"
  mv "$STAGE/skills-lock.json.tmp" "$TARGET/skills-lock.json"
  COPIED+=("skills-lock.json (merged)")
else
  cp "$STAGE/skills-lock.json" "$TARGET/skills-lock.json"
  COPIED+=("skills-lock.json (new)")
fi

# ---------------------------------------------------------------------------
# 15. Install remote skills from merged lock file
# ---------------------------------------------------------------------------
echo ""
if [[ "$SKILLS_MODE" == "skip" ]]; then
  echo "Skills mode is 'don't modify'; skipping remote skill installation."
elif [[ "$NPX_AVAILABLE" == "true" ]]; then
  echo "Installing remote skills from skills-lock.json..."
  skill_keys=$(jq -r '.skills | keys[]' "$TARGET/skills-lock.json")
  for key in $skill_keys; do
    source_repo=$(jq -r ".skills[\"$key\"].source // empty" "$TARGET/skills-lock.json")
    source_type=$(jq -r ".skills[\"$key\"].sourceType // empty" "$TARGET/skills-lock.json")
    [[ -n "$source_repo" ]] || continue
    # add-only: leave already-installed skills untouched.
    if [[ "$SKILLS_MODE" == "add" && -e "$TARGET/.agents/skills/$key" ]]; then
      echo "  Skipping $key (already present; add-only mode)."
      SKIPPED+=("remote skill $key (existing, skipped)")
      continue
    fi
    # Map the lock source to a `skills` CLI source arg:
    #   github -> owner/repo shorthand; gitlab -> full URL.
    case "$source_type" in
      gitlab) src="https://gitlab.com/$source_repo" ;;
      *)      src="$source_repo" ;;
    esac
    echo "  Installing $key from $src ..."
    # Install the canonical SKILL.md tree into .agents/skills/ (also read by
    # OpenCode), then symlink it into .claude/skills/ like the authored skills.
    if ( cd "$TARGET" && npx --yes skills add "$src" --skill "$key" -a opencode --yes ); then
      ensure_symlink "$key"
    else
      echo "  WARNING: failed to install $key"
    fi
  done
else
  echo ""
  echo "npx not available; manually install these remote skills with 'npx skills add':"
  jq -r '.skills | keys[]' "$TARGET/skills-lock.json" | while read -r key; do
    source_repo=$(jq -r ".skills[\"$key\"].source // empty" "$TARGET/skills-lock.json")
    source_type=$(jq -r ".skills[\"$key\"].sourceType // empty" "$TARGET/skills-lock.json")
    echo "  - $key ($source_type/$source_repo)"
  done
fi

# ---------------------------------------------------------------------------
# 16. Print summary
# ---------------------------------------------------------------------------
echo ""
echo "========================================"
echo "Toolkit copy completed!"
echo "========================================"
echo ""
echo "  Target: $TARGET"
echo "  Stack:  $STACK"
echo "  Models: $MODELS"
echo "  Skills: $SKILLS_MODE"
echo ""

if [[ ${#COPIED[@]} -gt 0 ]]; then
  echo "Installed files:"
  for item in "${COPIED[@]}"; do
    echo "  + $item"
  done
  echo ""
fi

if [[ ${#SKIPPED[@]} -gt 0 ]]; then
  echo "Skipped files (already exist in target):"
  for item in "${SKIPPED[@]}"; do
    echo "  - $item"
  done
  echo ""
fi

echo "Next steps:"
echo "  cd $TARGET"
echo "  # Review AGENTS.md and customize for your project"
echo "  # Start with /brainstorm"
echo ""
