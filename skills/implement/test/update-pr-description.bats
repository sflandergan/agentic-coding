#!/usr/bin/env bats
# update-pr-description.sh test suite.
#
# Run with a scratch root below .temp/:
#   SCRATCH="$PWD/.temp/bats" bats skills/implement/test/update-pr-description.bats

REPO_ROOT="$(git rev-parse --show-toplevel)"
SCRIPT="$REPO_ROOT/skills/implement/scripts/update-pr-description.sh"

setup() {
  [ -n "${SCRATCH:-}" ] || { echo "SCRATCH must be set below .temp/" >&2; return 1; }
  FIXTURE="$SCRATCH/t$BATS_TEST_NUMBER"
  rm -rf "$FIXTURE"
  mkdir -p "$FIXTURE/bin"
  export STUB_DIR="$FIXTURE"
  cat > "$FIXTURE/bin/gh" <<'STUB'
#!/usr/bin/env bash
printf '%s\n' "$*" >> "$STUB_DIR/gh.log"
case "$1 $2" in
  "pr view")
    if [ -f "$STUB_DIR/no-pr" ]; then echo "no pull requests found" >&2; exit 1; fi
    case "$*" in
      *number*) echo 42 ;;
      *url*) echo "https://github.com/o/r/pull/42" ;;
    esac
    ;;
  "pr edit") cat > "$STUB_DIR/body.out" ;;
esac
STUB
  chmod +x "$FIXTURE/bin/gh"
  export PATH="$FIXTURE/bin:$PATH"
  printf '## Summary\nDid the thing.\n' > "$FIXTURE/body.md"
}

teardown() {
  [ -n "${FIXTURE:-}" ] && case "$FIXTURE" in "$SCRATCH"/*) rm -rf "$FIXTURE" ;; esac
}

@test "edits the current branch PR with title and body, then prints its URL" {
  run bash "$SCRIPT" --title "Add thing" --body-file "$FIXTURE/body.md"
  [ "$status" -eq 0 ]
  [ "$output" = "https://github.com/o/r/pull/42" ]
  grep -q -- "pr edit 42 --title Add thing --body-file -" "$FIXTURE/gh.log"
  [ "$(cat "$FIXTURE/body.out")" = "$(cat "$FIXTURE/body.md")" ]
}

@test "appends a Closes line for each --closes issue" {
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/body.md" --closes 11 --closes 12
  [ "$status" -eq 0 ]
  grep -qx "Closes #11" "$FIXTURE/body.out"
  grep -qx "Closes #12" "$FIXTURE/body.out"
}

@test "does not duplicate an existing closing reference" {
  printf 'Body\n\nFixes #11\n' > "$FIXTURE/body.md"
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/body.md" --closes 11
  [ "$status" -eq 0 ]
  [ "$(grep -ci 'closes #11\|fixes #11' "$FIXTURE/body.out")" -eq 1 ]
}

@test "recognizes a closing keyword followed by a colon" {
  printf 'Body\n\nCloses: #11\n' > "$FIXTURE/body.md"
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/body.md" --closes 11
  [ "$status" -eq 0 ]
  [ "$(grep -ci '#11' "$FIXTURE/body.out")" -eq 1 ]
}

@test "a closing reference to #110 does not satisfy #11" {
  printf 'Body\n\nCloses #110\n' > "$FIXTURE/body.md"
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/body.md" --closes 11
  [ "$status" -eq 0 ]
  grep -qx "Closes #11" "$FIXTURE/body.out"
}

@test "rejects a non-numeric --closes value without editing" {
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/body.md" --closes abc
  [ "$status" -ne 0 ]
  [ ! -f "$FIXTURE/body.out" ]
}

@test "rejects a missing title, missing body file, or empty body file" {
  run bash "$SCRIPT" --body-file "$FIXTURE/body.md"
  [ "$status" -ne 0 ]
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/nope.md"
  [ "$status" -ne 0 ]
  : > "$FIXTURE/empty.md"
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/empty.md"
  [ "$status" -ne 0 ]
  [ ! -f "$FIXTURE/body.out" ]
}

@test "fails without editing when the branch has no PR" {
  touch "$FIXTURE/no-pr"
  run bash "$SCRIPT" --title T --body-file "$FIXTURE/body.md"
  [ "$status" -ne 0 ]
  [ ! -f "$FIXTURE/body.out" ]
}
