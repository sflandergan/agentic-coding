#!/usr/bin/env bash
#
# test-installer.sh — Smoke-test init.sh and copy.sh installer output.
#
# Usage:
#   bash scripts/test-installer.sh <scratch-root>
#
# <scratch-root> must be under .temp/ — this script refuses to
# operate outside the repo's own scratch space.
#
# Exits 0 on success, 1 on any assertion failure.
#
# shellcheck disable=SC2317,SC2329  # functions are invoked by name via assert
# shellcheck disable=SC2016  # jq expressions use $variables, not shell expansion

set -euo pipefail

# ---------------------------------------------------------------------------
# Guard: scratch root must be under .temp/
# ---------------------------------------------------------------------------
SCRATCH="$(cd "$1" && pwd)" 2>/dev/null || {
  echo "ERROR: usage: $0 <scratch-root>" >&2
  exit 1
}
case "$SCRATCH" in
  */".temp"/*|*/".temp")
    ;;
  *)
    echo "ERROR: scratch root must be under .temp/ (got: $SCRATCH)" >&2
    exit 1
    ;;
esac

REPO_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

# Colours for pass/fail
PASS="  PASS"
FAIL="  FAIL"

pass_count=0
fail_count=0

pass() {
  local label="$1"
  echo "$PASS  $label"
  pass_count=$((pass_count + 1))
}

fail() {
  local label="$1"
  echo "$FAIL  $label"
  fail_count=$((fail_count + 1))
}

assert() {
  local label="$1"
  shift
  if "$@" &>/dev/null; then
    pass "$label"
  else
    fail "$label"
  fi
}

# Run a subshell with non-interactive stdin so `select` loops cannot stall or
# consume a caller's input. retry_select supplies "1" for each prompt that
# needs a valid choice; a trailing newline accepts remaining prompt defaults.
retry_select() {
  printf '%s\n%s\n' "$1" '1'
}

# copy_answers <stack> <model> <skills-mode> <extra>...
# Answers the stack, model, and skills prompts in order. <extra> lines answer
# any interleaved prompts such as the existing-opencode.json model override.
copy_answers() {
  local stack_choice="$1" model_choice="$2" skills_mode="$3"
  shift 3
  printf '%s\n' "$stack_choice" "$model_choice" "$@"
  retry_select "$skills_mode"
}

# With both agent namespaces present, the copy must stop before any write,
# direct the user to reconcile the file, and leave the target's Git status clean.
mixed_copy_guard() {
  local target="$1"
  local stderr_file="$2"
  local override_answer="$3"
  local status=0
  bash "$REPO_ROOT/scripts/copy.sh" "$target" \
    < <(copy_answers 1 1 1 "$override_answer") >/dev/null 2>"$stderr_file" || status=$?
  [[ "$status" -ne 0 ]] &&
    grep -qi 'reconcile' "$stderr_file" &&
    [[ -z "$(git -C "$target" status --porcelain --untracked-files=all)" ]]
}

assert_not() {
  local label="$1"
  shift
  if "$@" &>/dev/null; then
    fail "$label (unexpectedly succeeded)"
  else
    pass "$label"
  fi
}

# ---------------------------------------------------------------------------
# Installer scripts are retained for the deprecation window but advertise the
# setup skill as the replacement.
# ---------------------------------------------------------------------------
INIT_WARNING_STDERR="$SCRATCH/init-deprecation-warning.stderr"
COPY_WARNING_STDERR="$SCRATCH/copy-deprecation-warning.stderr"
{
  printf '1\n1\n\n' | bash "$REPO_ROOT/scripts/init.sh" >/dev/null
} 2>"$INIT_WARNING_STDERR" || true
{
  bash "$REPO_ROOT/scripts/copy.sh" "$SCRATCH/missing-project" >/dev/null
} 2>"$COPY_WARNING_STDERR" || true
assert "init.sh and copy.sh print deprecation warnings" \
  bash -c "
    for warning_file in \"\$3\" \"\$4\"; do
      grep -Fqx \"\$1\" \"\$warning_file\" && grep -Fqx \"\$2\" \"\$warning_file\" || exit 1
    done
  " _ \
  'WARNING: installer scripts are deprecated and will be removed in the next release.' \
  'Install the setup skill using the current command documented in README.md.' \
  "$INIT_WARNING_STDERR" "$COPY_WARNING_STDERR"

# ---------------------------------------------------------------------------
# Canonical authored skill names
# ---------------------------------------------------------------------------
AUTHORED_SKILLS="brainstorm bugfix domain-modeling feature-documentation finish git-publish github-pr-comments grill-with-docs grilling idea implement implement-task planner planning-structure review-code review-plan ui-design ui-design-task verification-before-completion"

# Hidden (support/worker) skills that should have user-invocable: false
HIDDEN_SKILLS="feature-documentation git-publish github-pr-comments implement-task planning-structure ui-design-task verification-before-completion"

# ---------------------------------------------------------------------------
# Execute piped init and capture output; return staged target path on stdout.
# ---------------------------------------------------------------------------
run_init() {
  local stack_choice="$1"   # 1=pnpm, 2=maven
  local model_choice="$2"   # 1=opencode-go only, 2=+openai
  local target="$3"
  local brainstorm_y="${4:-n}"

  if [[ "$model_choice" == "2" ]]; then
    printf '%s\n%s\n%s\n%s\n' "$stack_choice" "$model_choice" "$brainstorm_y" "$target" \
      | bash "$REPO_ROOT/scripts/init.sh" 2>/dev/null
  else
    printf '%s\n%s\n%s\n' "$stack_choice" "$model_choice" "$target" \
      | bash "$REPO_ROOT/scripts/init.sh" 2>/dev/null
  fi
  echo "$target"
}

# ---------------------------------------------------------------------------
# Execute piped copy and capture output
# ---------------------------------------------------------------------------
run_copy() {
  local target="$1"
  local stack_choice="$2"   # 1=pnpm, 2=maven
  local model_choice="$3"   # 1=opencode-go only, 2=+openai
  local skills_mode="$4"    # 1=skip, 2=add, 3=override
  local override_answer="${5:-}"

  if [[ -n "$override_answer" ]]; then
    bash "$REPO_ROOT/scripts/copy.sh" "$target" \
      < <(copy_answers "$stack_choice" "$model_choice" "$skills_mode" "$override_answer") 2>/dev/null
  else
    bash "$REPO_ROOT/scripts/copy.sh" "$target" \
      < <(copy_answers "$stack_choice" "$model_choice" "$skills_mode") 2>/dev/null
  fi
  echo "$target"
}

# ===================================================================
# TEST: Fresh pnpm init
# ===================================================================
echo ""
echo "=== Fresh pnpm init ==="
PNPM_TARGET="$SCRATCH/skill-smoke-pnpm"
mkdir -p "$SCRATCH"
run_init 1 1 "$PNPM_TARGET"

for skill_name in $AUTHORED_SKILLS; do
  assert "pnpm: .agents/skills/$skill_name/SKILL.md exists" \
    test -f "$PNPM_TARGET/.agents/skills/$skill_name/SKILL.md"

  actual_link="$(readlink "$PNPM_TARGET/.claude/skills/$skill_name" 2>/dev/null || echo '')"
  assert "pnpm: .claude/skills/$skill_name symlinks to ../../.agents/skills/$skill_name" \
    test "$actual_link" = "../../.agents/skills/$skill_name"
done

assert "pnpm: .opencode/agents/explore.md exists" \
  test -f "$PNPM_TARGET/.opencode/agents/explore.md"
assert "pnpm: .opencode/agents/implement-task.md exists" \
  test -f "$PNPM_TARGET/.opencode/agents/implement-task.md"
assert "pnpm: opencode.json defaults to the build agent" \
  jq -e '.default_agent == "build"' "$PNPM_TARGET/opencode.json"
assert "pnpm: opencode.json defaults to the build agent" \
  jq -e '.default_agent == "build"' "$PNPM_TARGET/opencode.json"
assert "pnpm: .opencode/agents/ui-design-task.md exists" \
  test -f "$PNPM_TARGET/.opencode/agents/ui-design-task.md"

assert "pnpm: docs/agents/idea.md exists" \
  test -f "$PNPM_TARGET/docs/agents/idea.md"
assert "pnpm: docs/agents/ui-design.md exists" \
  test -f "$PNPM_TARGET/docs/agents/ui-design.md"
assert "pnpm: docs/agents/ui-design-task.md exists" \
  test -f "$PNPM_TARGET/docs/agents/ui-design-task.md"

# Lock file has impeccable from pbakaus/impeccable
assert "pnpm: skills-lock.json has impeccable from pbakaus/impeccable" \
  jq -e '.skills.impeccable.source == "pbakaus/impeccable"' "$PNPM_TARGET/skills-lock.json"

# Toolkit does NOT supply preview.sh
assert_not "pnpm: no toolkit-supplied preview.sh" \
  test -f "$PNPM_TARGET/.agents/scripts/ui-design/preview.sh"

# Hidden skills have user-invocable: false
for hidden in $HIDDEN_SKILLS; do
  assert "pnpm: hidden skill $hidden has user-invocable: false" \
    grep -q "user-invocable: false" "$PNPM_TARGET/.agents/skills/$hidden/SKILL.md"
done

# ===================================================================
# TEST: Fresh maven init
# ===================================================================
echo ""
echo "=== Fresh maven init ==="
MAVEN_TARGET="$SCRATCH/skill-smoke-maven"
run_init 2 1 "$MAVEN_TARGET"

for skill_name in $AUTHORED_SKILLS; do
  assert "maven: .agents/skills/$skill_name/SKILL.md exists" \
    test -f "$MAVEN_TARGET/.agents/skills/$skill_name/SKILL.md"

  actual_link="$(readlink "$MAVEN_TARGET/.claude/skills/$skill_name" 2>/dev/null || echo '')"
  assert "maven: .claude/skills/$skill_name symlinks to ../../.agents/skills/$skill_name" \
    test "$actual_link" = "../../.agents/skills/$skill_name"
done

assert "maven: .opencode/agents/explore.md exists" \
  test -f "$MAVEN_TARGET/.opencode/agents/explore.md"
assert "maven: .opencode/agents/implement-task.md exists" \
  test -f "$MAVEN_TARGET/.opencode/agents/implement-task.md"
assert "maven: opencode.json defaults to the build agent" \
  jq -e '.default_agent == "build"' "$MAVEN_TARGET/opencode.json"
assert "maven: opencode.json defaults to the build agent" \
  jq -e '.default_agent == "build"' "$MAVEN_TARGET/opencode.json"
assert "maven: .opencode/agents/ui-design-task.md exists" \
  test -f "$MAVEN_TARGET/.opencode/agents/ui-design-task.md"

assert "maven: docs/agents/idea.md exists" \
  test -f "$MAVEN_TARGET/docs/agents/idea.md"
assert "maven: docs/agents/ui-design.md exists" \
  test -f "$MAVEN_TARGET/docs/agents/ui-design.md"
assert "maven: docs/agents/ui-design-task.md exists" \
  test -f "$MAVEN_TARGET/docs/agents/ui-design-task.md"

assert "maven: skills-lock.json has impeccable from pbakaus/impeccable" \
  jq -e '.skills.impeccable.source == "pbakaus/impeccable"' "$MAVEN_TARGET/skills-lock.json"

assert_not "maven: no toolkit-supplied preview.sh" \
  test -f "$MAVEN_TARGET/.agents/scripts/ui-design/preview.sh"

# ===================================================================
# TEST: OpenCode base profile assignments
# ===================================================================
echo ""
echo "=== OpenCode base profile ==="

assert_base_profile() {
  local label="$1"
  local target="$2"

  assert "$label: opencode.json uses the Go base assignments" \
    jq -e '
      (.model == "opencode-go/glm-5.3-flash") and
      (.agents.build.model == "opencode-go/glm-5.3-flash") and
      (.agents.explore.model == "opencode-go/deepseek-v4.1-flash#low") and
      (.agents["implement-task"].model == "opencode-go/deepseek-v4.1-flash#max") and
      (.agents["ui-design-task"].model == "opencode-go/glm-5.3-flash") and
      (.agents.title.model == "opencode-go/deepseek-v4.1-flash")
    ' "$target/opencode.json"
  assert "$label: opencode.json keeps the plan status and worker modes" \
    jq -e '
      (.agents.plan.disabled == true) and
      (.agents.plan.model == null) and
      (.agents["implement-task"].mode == "subagent") and
      (.agents["ui-design-task"].mode == "subagent")
    ' "$target/opencode.json"
  assert "$label: opencode.json defines no provider or policy defaults" \
    jq -e '
      (.provider == null) and
      (.permission == null) and
      (.permissions == null) and
      (.experimental == null)
    ' "$target/opencode.json"
}

assert_base_profile pnpm "$PNPM_TARGET"
assert_base_profile maven "$MAVEN_TARGET"

# ===================================================================
# TEST: OpenCode optional overlay composition
# ===================================================================
assert "mistral overlay changes only the project default and four agent models" \
  jq -e -s '
    (.[0] * .[1]) as $composed |
    (.[0] |
      .model = "mistral/zai-glm-5-3" |
      .agents.build.model = "mistral/deepseek-v4-1-flash-1017" |
      .agents.explore.model = "mistral/deepseek-v4-1-flash-1017#low" |
      .agents["implement-task"].model = "mistral/deepseek-v4-1-flash-1017#max" |
      .agents["ui-design-task"].model = "mistral/deepseek-v4-1-flash-1017"
    ) == $composed
  ' "$PNPM_TARGET/opencode.json" "$REPO_ROOT/templates/opencode/models-mistral.json"
assert "mistral overlay uses the native agents namespace" \
  jq -e -s '
    (.[1] | has("agent") | not) and
    ((.[1] | keys) == ["agents", "model"]) and
    ((.[1].agents // {}) | keys == ["build", "explore", "implement-task", "ui-design-task"]) and
    ((.[1].agents // {}) | all(.[]; keys == ["model"]))
  ' "$PNPM_TARGET/opencode.json" "$REPO_ROOT/templates/opencode/models-mistral.json"
assert "mistral overlay defines no provider" \
  jq -e -s '(.[0] * .[1]).provider == null' \
  "$PNPM_TARGET/opencode.json" "$REPO_ROOT/templates/opencode/models-mistral.json"
assert "openai overlay changes only the Build and worker models" \
  jq -e -s '
    (.[0] * .[1]) as $composed |
    (.[0] |
      .agents.build.model = "openai/gpt-6.1-sol#medium" |
      .agents["implement-task"].model = "openai/gpt-6-luna#xhigh" |
      .agents["ui-design-task"].model = "openai/gpt-6-luna#xhigh"
    ) == $composed and
    ($composed.agents.build.model == "openai/gpt-6.1-sol#medium") and
    ($composed.agents["implement-task"].model == "openai/gpt-6-luna#xhigh") and
    ($composed.agents["ui-design-task"].model == "openai/gpt-6-luna#xhigh") and
    ($composed.agents.explore.model == "opencode-go/deepseek-v4.1-flash#low") and
    ($composed.agents.explore.variant == null) and
    ($composed.agents.title.model == "opencode-go/deepseek-v4.1-flash") and
    ($composed.model == "opencode-go/glm-5.3-flash") and
    ($composed.provider == null)
  ' "$PNPM_TARGET/opencode.json" "$REPO_ROOT/templates/opencode/models-openai.json"
assert "openai overlay uses the native agents namespace" \
  jq -e -s '
    (.[1] | has("agent") | not) and
    (.[1] | has("model") | not) and
    ((.[1] | keys) == ["agents"]) and
    ((.[1].agents // {}) | keys == ["build", "implement-task", "ui-design-task"]) and
    ((.[1].agents // {}) | all(.[]; keys == ["model"]))
  ' "$PNPM_TARGET/opencode.json" "$REPO_ROOT/templates/opencode/models-openai.json"
assert_not "manifest ships no retired Mistral adapter IDs" \
  jq -e '.nativeAssets[] | select(.id | test("^opencode-plugin:mistral-3rd-party"))' \
  "$REPO_ROOT/manifest.json"

# ===================================================================
# TEST: Existing-target copy — add / override / skip modes
# ===================================================================
echo ""
echo "=== Existing-target copy modes ==="

# Create base fixture: a mini repo with a project-owned brainstorm skill,
# a non-symlink Claude customization, and a target-owned preview adapter.
BASE="$SCRATCH/skill-smoke-copy-base"
mkdir -p "$BASE/.agents/skills/brainstorm"
mkdir -p "$BASE/.agents/scripts/ui-design"
mkdir -p "$BASE/.claude/skills/brainstorm"
printf '%s\n' 'project skill marker' > "$BASE/.agents/skills/brainstorm/SKILL.md"
printf '%s\n' 'project Claude marker' > "$BASE/.claude/skills/brainstorm/KEEP.md"
cat > "$BASE/.agents/scripts/ui-design/preview.sh" << 'PREVIEW_EOF'
#!/usr/bin/env bash
printf "project-preview:%s\n" "$1"
PREVIEW_EOF

git -C "$BASE" init
git -C "$BASE" add .
git -C "$BASE" -c user.name='Smoke Test' -c user.email='smoke@example.com' commit -q -m 'test: add existing customization'

# Clone for each mode
ADD_TARGET="$SCRATCH/skill-smoke-copy-add"
OVERRIDE_TARGET="$SCRATCH/skill-smoke-copy-override"
SKIP_TARGET="$SCRATCH/skill-smoke-copy-skip"
git clone --quiet "$BASE" "$ADD_TARGET"
git clone --quiet "$BASE" "$OVERRIDE_TARGET"
git clone --quiet "$BASE" "$SKIP_TARGET"

# Run copy with add mode
run_copy "$ADD_TARGET" 1 1 2
# Run copy with override mode
run_copy "$OVERRIDE_TARGET" 1 1 3
# Run copy with skip mode
run_copy "$SKIP_TARGET" 1 1 1

# add mode preserves existing project skill marker
assert "add mode: preserves existing project skill marker" \
  grep -q 'project skill marker' "$ADD_TARGET/.agents/skills/brainstorm/SKILL.md"

# skip mode preserves existing project skill marker
assert "skip mode: preserves existing project skill marker" \
  grep -q 'project skill marker' "$SKIP_TARGET/.agents/skills/brainstorm/SKILL.md"

# override mode replaces the skill (project marker gone)
assert_not "override mode: replaces existing skill (project marker gone)" \
  grep -q 'project skill marker' "$OVERRIDE_TARGET/.agents/skills/brainstorm/SKILL.md"

# Override mode should have the toolkit's brainstrom SKILL.md
assert "override mode: has toolkit brainstorm SKILL.md" \
  test -f "$OVERRIDE_TARGET/.agents/skills/brainstorm/SKILL.md"

# Non-symlink Claude customization preserved in add and skip modes
assert "add mode: preserves non-symlink Claude KEEP.md" \
  test -f "$ADD_TARGET/.claude/skills/brainstorm/KEEP.md"
assert "skip mode: preserves non-symlink Claude KEEP.md" \
  test -f "$SKIP_TARGET/.claude/skills/brainstorm/KEEP.md"

# Override mode replaces the claude skill dir with a symlink
actual_link_override="$(readlink "$OVERRIDE_TARGET/.claude/skills/brainstorm" 2>/dev/null || echo '')"
assert "override mode: claude brainstorm is symlink to canonical target" \
  test "$actual_link_override" = "../../.agents/skills/brainstorm"

# All modes preserve the target-owned preview adapter
for mode_path in "$ADD_TARGET" "$OVERRIDE_TARGET" "$SKIP_TARGET"; do
  assert "${mode_path##*/}: preserves target-owned preview.sh" \
    cmp -s "$BASE/.agents/scripts/ui-design/preview.sh" "$mode_path/.agents/scripts/ui-design/preview.sh"
done

# ===================================================================
# TEST: Existing-target copy — profile composition onto both shapes
# ===================================================================
echo ""
echo "=== Existing-target profile composition ==="

# Native-shaped target: native `agents` fields, an unrelated top-level key, and
# a stale Build variant the profile does not select.
NATIVE_BASE="$SCRATCH/skill-smoke-copy-native-base"
mkdir -p "$NATIVE_BASE"
cat > "$NATIVE_BASE/opencode.json" << 'NATIVE_EOF'
{
  "theme": "nord",
  "model": "custom/local-default",
  "agents": {
    "build": { "model": "custom/local-build", "variant": "high", "mode": "primary" },
    "explore": { "model": "custom/local-explore" },
    "title": { "model": "custom/local-title" }
  }
}
NATIVE_EOF
git -C "$NATIVE_BASE" init -q
git -C "$NATIVE_BASE" add .
git -C "$NATIVE_BASE" -c user.name='Smoke Test' -c user.email='smoke@example.com' commit -q -m 'test: add native target config'

NATIVE_TARGET="$SCRATCH/skill-smoke-copy-native"
git clone --quiet "$NATIVE_BASE" "$NATIVE_TARGET"
run_copy "$NATIVE_TARGET" 1 1 1 y >/dev/null

assert "native copy: override keeps the native namespace only" \
  jq -e '(has("agent") | not) and ((.agents | type) == "object")' "$NATIVE_TARGET/opencode.json"
assert "native copy: override sets the project default model" \
  jq -e '.model == "opencode-go/glm-5.3-flash"' "$NATIVE_TARGET/opencode.json"
assert "native copy: override replaces the Build model and drops the stale variant" \
  jq -e '.agents.build.model == "opencode-go/glm-5.3-flash" and (.agents.build.variant == null)' \
  "$NATIVE_TARGET/opencode.json"
assert "native copy: override retains the staged Explore assignment" \
  jq -e '
    .agents.explore.model == "opencode-go/deepseek-v4.1-flash#low"
  ' "$NATIVE_TARGET/opencode.json"
assert "native copy: override adds the staged worker assignments and modes" \
  jq -e '
    .agents["implement-task"].model == "opencode-go/deepseek-v4.1-flash#max" and
    .agents["implement-task"].mode == "subagent" and
    .agents["ui-design-task"].model == "opencode-go/glm-5.3-flash" and
    .agents["ui-design-task"].mode == "subagent"
  ' "$NATIVE_TARGET/opencode.json"
assert "native copy: override retains unrelated settings and agent fields" \
  jq -e '
    .theme == "nord" and
    .agents.build.mode == "primary" and
    (has("small_model") | not)
  ' "$NATIVE_TARGET/opencode.json"
assert "native copy: override adds the staged plan entry without a model" \
  jq -e '.agents.plan.disabled == true and (.agents.plan.model == null)' "$NATIVE_TARGET/opencode.json"

# Legacy-only target: `agent`, `small_model`, and an unrelated agent field.
LEGACY_BASE="$SCRATCH/skill-smoke-copy-legacy-base"
mkdir -p "$LEGACY_BASE"
cat > "$LEGACY_BASE/opencode.json" << 'LEGACY_EOF'
{
  "theme": "nord",
  "model": "custom/local-default",
  "small_model": "custom/local-title",
  "agent": {
    "build": { "model": "custom/local-build", "variant": "high", "description": "project build" },
    "explore": { "model": "custom/local-explore" }
  }
}
LEGACY_EOF
git -C "$LEGACY_BASE" init -q
git -C "$LEGACY_BASE" add .
git -C "$LEGACY_BASE" -c user.name='Smoke Test' -c user.email='smoke@example.com' commit -q -m 'test: add legacy target config'

LEGACY_TARGET="$SCRATCH/skill-smoke-copy-legacy"
git clone --quiet "$LEGACY_BASE" "$LEGACY_TARGET"
run_copy "$LEGACY_TARGET" 1 1 1 y >/dev/null

assert "legacy copy: override stays in the legacy namespace" \
  jq -e '(.agents == null) and ((.agent | type) == "object")' "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override projects the default model" \
  jq -e '.model == "opencode-go/glm-5.3-flash"' "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override projects the title model to small_model" \
  jq -e '.small_model == "opencode-go/deepseek-v4.1-flash"' "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override replaces the Build model and drops the stale variant" \
  jq -e '.agent.build.model == "opencode-go/glm-5.3-flash" and (.agent.build.variant == null)' \
  "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override retains an unselected agent value" \
  jq -e '.agent.explore.variant == null and .agent.explore.model == "opencode-go/deepseek-v4.1-flash#low"' "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override adds the staged worker assignments and modes" \
  jq -e '
    .agent["implement-task"].model == "opencode-go/deepseek-v4.1-flash#max" and
    .agent["implement-task"].mode == "subagent" and
    .agent["ui-design-task"].model == "opencode-go/glm-5.3-flash" and
    .agent["ui-design-task"].mode == "subagent"
  ' "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override retains unrelated settings and agent fields" \
  jq -e '
    .theme == "nord" and
    .agent.build.description == "project build" and
    (.agent.title == null)
  ' "$LEGACY_TARGET/opencode.json"
assert "legacy copy: override adds the staged plan entry without a model" \
  jq -e '.agent.plan.disabled == true and (.agent.plan.model == null)' "$LEGACY_TARGET/opencode.json"

# Both namespaces present, with no AGENTS.md or CLAUDE.md in the base fixture:
# both override answers must stop before the first target write, direct the user
# to reconcile the file, and leave the target's Git status empty.
MIXED_BASE="$SCRATCH/skill-smoke-copy-mixed-base"
mkdir -p "$MIXED_BASE"
cat > "$MIXED_BASE/opencode.json" << 'MIXED_EOF'
{
  "model": "custom/local-default",
  "agent": { "build": { "model": "custom/local-build" } },
  "agents": { "build": { "model": "custom/native-build" } }
}
MIXED_EOF
git -C "$MIXED_BASE" init -q
git -C "$MIXED_BASE" add .
git -C "$MIXED_BASE" -c user.name='Smoke Test' -c user.email='smoke@example.com' commit -q -m 'test: add mixed target config'

assert_not "mixed base fixture: no AGENTS.md" test -f "$MIXED_BASE/AGENTS.md"
assert_not "mixed base fixture: no CLAUDE.md" test -f "$MIXED_BASE/CLAUDE.md"

MIXED_OVERRIDE_TARGET="$SCRATCH/skill-smoke-copy-mixed-override"
MIXED_MERGE_TARGET="$SCRATCH/skill-smoke-copy-mixed-merge"
git clone --quiet "$MIXED_BASE" "$MIXED_OVERRIDE_TARGET"
git clone --quiet "$MIXED_BASE" "$MIXED_MERGE_TARGET"
MIXED_OVERRIDE_STDERR="$SCRATCH/copy-mixed-override.stderr"
MIXED_MERGE_STDERR="$SCRATCH/copy-mixed-merge.stderr"

assert "mixed copy: override stops before writes, reconciles, and leaves Git clean" \
  mixed_copy_guard "$MIXED_OVERRIDE_TARGET" "$MIXED_OVERRIDE_STDERR" y
assert "mixed copy: non-override stops before writes, reconciles, and leaves Git clean" \
  mixed_copy_guard "$MIXED_MERGE_TARGET" "$MIXED_MERGE_STDERR" n
assert "mixed copy: override leaves opencode.json unchanged" \
  cmp -s "$MIXED_BASE/opencode.json" "$MIXED_OVERRIDE_TARGET/opencode.json"
assert "mixed copy: non-override leaves opencode.json unchanged" \
  cmp -s "$MIXED_BASE/opencode.json" "$MIXED_MERGE_TARGET/opencode.json"

# ===================================================================
# Summary
# ===================================================================
echo ""
echo "========================================"
echo "  Results: $pass_count passed, $fail_count failed"
echo "========================================"

if [[ "$fail_count" -gt 0 ]]; then
  exit 1
fi
exit 0
