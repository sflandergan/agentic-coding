# Managed setup preparation

Use these steps at the points specified by the
[managed workflow router](modes.md#managed-installations).
For failed network commands, apply the
[retry rule](upgrade.md#failure-and-retry-at-each-operation).

## Read state and resolve the release

1. Require a clean tree and read the immutable installed release, actual CLI
   lock state, plugin inventory, and native hashes before proposing changes:

   ```bash
   test -z "$(git status --porcelain)"
   repository_root="$(git rev-parse --show-toplevel)"
   cat "$repository_root/.agentic-coding.json"
   case "$(jq -r '.scope.skills' "$repository_root/.agentic-coding.json")" in
     project)
       lock_path="$repository_root/skills-lock.json"
       if [ -f "$lock_path" ]; then
         cat "$lock_path"
       fi
       ;;
     global)
       if [ -n "${XDG_STATE_HOME:-}" ]; then
         lock_path="$XDG_STATE_HOME/skills/.skill-lock.json"
       else
         lock_path="$HOME/.agents/.skill-lock.json"
       fi
       if [ -f "$lock_path" ]; then
         cat "$lock_path"
       fi
       ;;
     *)
       printf 'ERROR: unsupported scope.skills: %s\n' "$(jq -r '.scope.skills' "$repository_root/.agentic-coding.json")" >&2
       exit 1
       ;;
   esac
   lock_keys_before=""
   if [ -f "$lock_path" ]; then
     lock_keys_before="$(jq -r '.skills | keys[]' "$lock_path" | LC_ALL=C sort -u)"
   fi
   claude plugin list --json
   codex plugin list --json
   ```

   Read `release.ref`, `release.channel`, and `release.commit` from the state
   file. For every managed native target, resolve its project or harness-
   logical path as defined by [manifest-schema.md](manifest-schema.md), then
   compare the on-disk hash with its recorded `releaseHash`. Record missing
   targets as absent in the inspection findings. Resolve `hash_script` to
   `scripts/hash-file.sh` under the running setup skill directory.

   ```bash
   if [ -f "$target" ]; then
     test "$(bash "$hash_script" "$target")" = "$releaseHash"
   else
     printf 'absent: %s\n' "$target"
   fi
   ```

2. Resolve the requested stable `latest`, exact semantic-version, or preview
   release through [release.md](release.md). Validate its manifest with
   [manifest-schema.md](manifest-schema.md), and use its immutable `commit` as
   `$commit`. Do not resolve the release again during this run.

## Refresh setup

After the resolved source is available, compare the selected `setup` hash with
the installed hash reported by the matching Vercel lock entry or plugin
metadata. Classify ownership and hash once, then use exactly one of these
branches:

- **Selected `setup` hash equals installed hash:** continue. For a
  **plugin-managed `setup` unchanged**, continue normally without requesting a
  plugin update.
- **Changed Vercel-managed `setup`:** install only `setup` from
  `$toolkit_remote/tree/$commit`, using every selected non-plugin `--agent` and
  the recorded project or global scope. For example:

  ```bash
  npx skills add "$toolkit_remote/tree/$commit" --skill setup --agent claude-code --agent opencode --agent codex --yes
  npx skills add "$toolkit_remote/tree/$commit" --skill setup --agent claude-code --agent opencode --agent codex --yes --global
  ```

  Remove flags for unselected harnesses and plugin-managed harnesses; use only
  the command matching the recorded scope. After a successful refresh, remove
  the generated checkout at `$clone_dir`, preserve `.agentic-coding.json`,
  and stop. Ask the user to review and commit the refreshed skill and
  lockfile before reinvoking setup.
- **Changed plugin-managed `setup`:** tell the user which plugin owns it and
  request that plugin's update. Preserve the release state, do not install a
  Vercel-managed copy, and stop.
- **No recorded `setup` hash:** continue. The running skill is the installed
  one, so there is no installed hash to compare.
