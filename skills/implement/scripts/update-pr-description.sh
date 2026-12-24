#!/usr/bin/env bash
set -euo pipefail

usage() {
  cat <<EOF2
Usage: update-pr-description.sh --title TEXT --body-file PATH [--closes NUMBER]...

Replaces the title and description of the current branch's pull request.

Options:
  --title      New PR title (required)
  --body-file  Path to the markdown description (required, non-empty)
  --closes     Issue number the PR closes; repeatable. A "Closes #N" line is
               appended unless the body already has a closing keyword for N.
EOF2
  exit 1
}

TITLE=""
BODY_FILE=""
ISSUES=()

while [ $# -gt 0 ]; do
  case "$1" in
    --title)
      [ $# -ge 2 ] || usage
      TITLE="$2"
      shift 2
      ;;
    --body-file)
      [ $# -ge 2 ] || usage
      BODY_FILE="$2"
      shift 2
      ;;
    --closes)
      [ $# -ge 2 ] || usage
      ISSUES+=("$2")
      shift 2
      ;;
    *)
      echo "Error: unknown option '$1'" >&2
      usage
      ;;
  esac
done

if [ -z "$TITLE" ]; then
  echo "Error: --title is required" >&2
  usage
fi

if [ -z "$BODY_FILE" ]; then
  echo "Error: --body-file is required" >&2
  usage
fi

if [ ! -s "$BODY_FILE" ]; then
  echo "Error: body file '$BODY_FILE' is missing or empty" >&2
  exit 1
fi

for issue in ${ISSUES[@]+"${ISSUES[@]}"}; do
  if ! [[ "$issue" =~ ^[0-9]+$ ]]; then
    echo "Error: --closes must be a positive integer, got '$issue'" >&2
    exit 1
  fi
done

if ! command -v gh >/dev/null 2>&1; then
  echo "Error: GitHub CLI (gh) is not installed. Install it from https://cli.github.com/" >&2
  exit 1
fi

PR="$(gh pr view --json number --jq .number)"

{
  cat "$BODY_FILE"
  for issue in ${ISSUES[@]+"${ISSUES[@]}"}; do
    if ! grep -Eiq "(close[sd]?|fix(e[sd])?|resolve[sd]?):?[[:space:]]+#${issue}([^0-9]|$)" "$BODY_FILE"; then
      printf '\nCloses #%s\n' "$issue"
    fi
  done
} | gh pr edit "$PR" --title "$TITLE" --body-file - >/dev/null

gh pr view "$PR" --json url --jq .url
