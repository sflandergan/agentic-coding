# Asset installation and verification

Use these operations for the assets approved by the calling workflow. Resolve
the release with [release.md](release.md) and use the scope and harness paths
defined by [manifest-schema.md](manifest-schema.md).

## Prepare skill installation

Check the selected release's `requirements.skillsCli` constraint and accept
only the tested CLI major before running a skill install. Record the confirmed
skill scope as `skill_scope` (`project` or `global`).

Resolve the matching lock path and snapshot existing lock keys before any
install:

```bash
case "$skill_scope" in
  project)
    lock_path="$repository_root/skills-lock.json"
    ;;
  global)
    if [ -n "${XDG_STATE_HOME:-}" ]; then
      lock_path="$XDG_STATE_HOME/skills/.skill-lock.json"
    else
      lock_path="$HOME/.agents/.skill-lock.json"
    fi
    ;;
  *)
    printf 'ERROR: unsupported skill scope: %s\n' "$skill_scope" >&2
    exit 1
    ;;
esac

lock_keys_before=""
if [ -f "$lock_path" ]; then
  lock_keys_before="$(jq -r '.skills | keys[]' "$lock_path" | LC_ALL=C sort -u)"
fi
```

For each selected plugin-capable harness, run its inventory command:

```bash
claude plugin list --json
codex plugin list --json
```

Treat authored skills as plugin-managed for a harness only when the
installed metadata identifies the `agentic-coding` plugin and exposes the
corresponding authored inventory. Otherwise ask before excluding those
skills from Vercel CLI installation.

## Install authored skills

Use the manifest's `skills.authored` inventory. Skip the batch if no selected
harness needs the CLI for authored skills. Before installing, run discovery
against the selected immutable release:

```bash
unset INSTALL_INTERNAL_SKILLS
listing="$(NO_COLOR=1 npx skills add "$toolkit_remote/tree/${release_commit}" --list)"
printf '%s\n' "$listing"
```

Proceed with the wildcard only when the listing matches the manifest's
authored inventory. Stop if discovery fails or lists any repo-internal skill
(`agent-planning`, `agent-implementation`, `agent-review`,
`agent-verification`, or `upstream-skill-sync`). Keep `INSTALL_INTERNAL_SKILLS` unset for the install.

Install the approved authored skills in one command per scope. Repeat
`--agent` once per uncovered harness and append `--global` for global scope.
For project scope with two uncovered harnesses:

```bash
npx skills add "$toolkit_remote/tree/${release_commit}" --skill '*' --agent "${harness_1}" --agent "${harness_2}" --yes
```

For a partial inventory, use one command per approved manifest name with
`--skill <name>` in place of the wildcard. Combine all harnesses receiving
that skill in the same command so the CLI creates one real copy and links the
other harness paths.

## Install third-party skills

Install each approved third-party manifest entry from its immutable source
tree and named skill. In the same command, repeat `--agent` once per approved
harness using the Vercel CLI for that skill. The project-scope form:

```bash
npx skills add "https://github.com/${source}/tree/${entry_commit}" --skill "${skill_name}" --agent "${harness_1}" --agent "${harness_2}" --yes
```

Use the manifest `source`, `commit` (as `entry_commit`), and `name` fields.
Append `--global` for global scope.

## Retire shadowed CLI skills

Run this after [Install authored skills](#install-authored-skills), which
already replaced the copy for every harness that installs authored skills
through the Vercel CLI. A CLI-installed skill shadows the plugin when its lock
entry name is in the selected manifest's `skills.authored` inventory and its
`source` is not the toolkit's `owner/repo` from `$toolkit_remote`. Find them in
the lock:

```bash
toolkit_source="${toolkit_remote#https://github.com/}"
toolkit_source="${toolkit_source%.git}"
jq -r --arg toolkit "$toolkit_source" --slurpfile manifest "$manifest_path" '
  ($manifest[0].skills.authored | map(.name)) as $authored
  | .skills | to_entries[]
  | select((.key | IN($authored[])) and .value.source != $toolkit)
  | [.key, .value.source] | @tsv
' "$lock_path"
```

For each result, present a [conflicts.md](conflicts.md) difference summary
naming the skill, its lock source, and the plugin skill it shadows, then
propose removing the copy from every agent:

```bash
npx skills remove --skill "${skill_name}" --yes
```

Append `--global` for global scope. After removal, confirm the lock entry and
the skill directories are gone:

```bash
jq -e --arg name "$skill_name" '.skills | has($name) | not' "$lock_path"
```

For project scope, also confirm `.agents/skills/<name>` and each selected
harness's project skill link are absent.

When the user declines, keep the skill and record a `retained` entry: `assetId`
`skill:<name>`, `target` `.agents/skills/<name>` for project scope or the
harness-logical skill path for global scope, `observedSource` the lock source,
and `reason` `shadows-authored-skill`. Name each retained shadow in the final
report as a duplicate skill name that the user can remove later.

## Copy native assets

For each approved `nativeAssets` entry, resolve `projectTarget` against
`repository_root` or `globalTarget` against the harness home. Resolve
`hash_script` to `scripts/hash-file.sh` under the running setup skill directory.
Create the parent directory, copy the source, and verify the installed hash:

```bash
mkdir -p "$(dirname "$target")"
cp "$source_dir/$source" "$target"
test "$(bash "$hash_script" "$target")" = "$releaseHash"
```

## Apply documentation contributions

Preview each targeted edit from the manifest's `documentation` mappings.
Apply the approved edits and verify their resulting text and paths.
Documentation remains project-owned.

## Verify CLI-managed skills

Read the lock and fail only for repo-internal skills or for newly added
entries that are absent from the manifest's authored and third-party
inventories. Do not treat a pre-existing lock entry from another source as
a toolkit asset.

```bash
if [ -f "$lock_path" ]; then
  installed_skills="$(jq -r '.skills | keys[]' "$lock_path" | LC_ALL=C sort -u)"
else
  installed_skills=""
fi
manifest_skills="$(
  jq -r '.skills.authored[].name, .skills.thirdParty[].name' "$manifest_path" \
    | LC_ALL=C sort -u
)"
repo_internal_skills=$'agent-implementation\nagent-planning\nagent-review\nagent-verification\nupstream-skill-sync'
unexpected=""
while IFS= read -r installed; do
  [ -n "$installed" ] || continue
  if grep -Fxq "$installed" <<< "$repo_internal_skills"; then
    unexpected+="$installed"$'\n'
  elif ! grep -Fxq "$installed" <<< "$lock_keys_before" &&
       ! grep -Fxq "$installed" <<< "$manifest_skills"; then
    unexpected+="$installed"$'\n'
  fi
done <<< "$installed_skills"
if [ -n "$unexpected" ]; then
  printf 'ERROR: Vercel lock contains unexpected skill(s):\n%s' "$unexpected" >&2
  exit 1
fi
```

For each skill installed by a batch covering two or more harnesses, verify
that exactly one harness location holds the real directory and the other
harness locations are symlinks into it. Project-scope example:

```bash
test -L "$repository_root/.claude/skills/${skill_name}"
```

Resolve global-scope harness paths from the harness homes defined by
[manifest-schema.md](manifest-schema.md). A real directory where a symlink
is required means the batch ran without combining its harnesses; rerun the
batch as one command before writing state.

If the check fails, stop before writing state. Report each unexpected name
with its installed path and the exact
`npx skills remove --skill <name> --yes` command, appending `--global` for
global scope; remove only after approval. A pre-existing lock entry from
another source is not a toolkit violation and must be left untouched.
