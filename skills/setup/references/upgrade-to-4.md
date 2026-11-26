# Toolkit 3.x to 4.0 migration

Use this one-time workflow when the
[managed workflow router](modes.md#managed-installations) selects it and the
setup refresh check permits continuation. It owns
the OpenCode model, provider, and adapter migration, its rollback, and the one
state write for this run. Use [upgrade.md](upgrade.md) for non-OpenCode
operations, network retry, and failure reporting. Use
[install-assets.md](install-assets.md) for install mechanics and
[conflicts.md](conflicts.md) for every modified, unproven, or retired target.

The migration is one approval and one operation. Do not offer to keep
`provider.mistral-3rd-party` or an active adapter; a declined approval stops the
run before the first write.

## 1. Require OpenCode V2

```bash
opencode --version
```

Require a `2` major version. When `opencode` is missing or reports a V1
version, show <https://opencode.ai/v2/docs/migrate-v1> and stop this run before
writing any OpenCode file or state. Leave the recorded release and existing
files unchanged.

## 2. Resolve affected paths and inspect effective config

Use the state, release, manifest, and extracted source from
[managed setup preparation](managed-preparation.md). Resolve the recorded
native-agent scope and its OpenCode paths:

```bash
state_path="$repository_root/.agentic-coding.json"
native_scope="$(jq -r '.scope.nativeAgents' "$state_path")"
opencode_home="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
case "$native_scope" in
  project)
    config_path="$repository_root/opencode.json"
    run_dir="$repository_root"
    ;;
  global)
    config_path="$opencode_home/opencode.json"
    run_dir="$scratch_dir"
    ;;
  *)
    printf 'ERROR: unsupported scope.nativeAgents: %s\n' "$native_scope" >&2
    exit 1
    ;;
esac
```

Resolve every recorded adapter target in that scope. Project targets are
repository-relative; global targets are harness-logical under `$opencode_home`:

```bash
while IFS=$'\t' read -r asset_id adapter_scope adapter_target; do
  case "$adapter_scope" in
    project) printf '%s\t%s\n' "$asset_id" "$repository_root/$adapter_target" ;;
    global) printf '%s\t%s\n' "$asset_id" "$opencode_home/$adapter_target" ;;
  esac
done < <(jq -r '.managedAssets[] |
  select(.assetId | startswith("opencode-plugin:")) |
  [.assetId, .scope, .target] | @tsv' "$state_path")
```

Resolve the selected OpenCode subagent targets the same way:

```bash
jq -r --arg scope "$native_scope" '
  .nativeAssets[] |
  select(.harness == "opencode" and .kind == "subagent") |
  [.id, .source,
   (if $scope == "project" then .projectTarget else .globalTarget end),
   .releaseHash] | @tsv' "$manifest_path"
```

Do not use the repository-root `opencode.json` for a global installation.

Run the effective configuration from the affected scope:

```bash
(cd "$run_dir" && opencode debug config --standalone) > "$scratch_dir/config-before.json"
(cd "$run_dir" && opencode debug agents --standalone) > "$scratch_dir/agents-before.json"
```

Compare those effective documents with `$config_path` and name every overriding
layer in the preview: a global or project `opencode.json` other than the
recorded target, `OPENCODE_CONFIG`, `OPENCODE_CONFIG_CONTENT`, or a provider
layer. When an effective value differs from the managed file, show both values.

For an isolated fixture, point `HOME` and every `XDG_*` variable at that
fixture's home for every command in this guide, and run a global installation
from outside the fixture repository.

## 3. Build the proposed migration

Select and [compose the profile](opencode-profile.md#compose-the-profile) for
the migration preview. For `opencode-go-mistral`:

```bash
jq -s '.[0] * .[1]' \
  "$source_dir/templates/opencode/opencode.json" \
  "$source_dir/templates/opencode/models-mistral.json" \
  > "$scratch_dir/selected-profile.json"
```

Use the matching composition for another selected profile. Read the legacy model
values from the on-disk configuration and read each replacement from
`$scratch_dir/selected-profile.json`. For `opencode-go-mistral`, apply these
known legacy replacements:

| Native target | Legacy value | Replacement |
| --- | --- | --- |
| `model` | `mistral-3rd-party/zai-glm-5-3` | selected `model` |
| `agents.build.model` | `mistral-3rd-party/zai-glm-5-3` | selected `agents.build.model` |
| `agents.explore.model` | `mistral-3rd-party/zai-glm-5-3` | selected `agents.explore.model` |
| `agents.implement-task.model` | `mistral-3rd-party/zai-glm-5-3` | selected `agents.implement-task.model` |
| `agents.ui-design-task.model` | `mistral-3rd-party/zai-glm-5-3` | selected `agents.ui-design-task.model` |
| `agents.title.model` (from `small_model`) | `mistral-3rd-party/zai-glm-5-3` | selected `agents.title.model` |

A key the selected profile does not set, or any other active
`mistral-3rd-party/*` model ref, needs a user-approved replacement model
identifier. Include that answer in the same preview. Stop before any write when
the user supplies no replacement; never map a custom ref silently. A user choice
to keep an active legacy ref is unresolved, so stop rather than write it.

Reconcile the legacy shape in the proposed configuration:

- Convert top-level `agent` to `agents`, `agent.plan.disable` to
  `agents.plan.disabled`, and `small_model` to `agents.title.model`. Move a
  remaining key that exists only under `agent` into the matching `agents` entry.
- When a legacy key and its native equivalent both exist, compare the values at
  the resulting native key, show both values, and require an approved resolution
  for that key as part of the single approval in step 4. This includes an
  overlapping `agent`/`agents` entry, `agent.plan.disable` with
  `agents.plan.disabled`, and `small_model` with `agents.title.model`.
- Keep a separate `variant` key when its model value is retained. Encode a
  variant this migration sets inside the model identifier as
  `provider/model#variant` and delete that separate key.
- Propose the reconciled configuration without the legacy keys, an emptied
  `agent` object, and `small_model`; remove them from the target only when step
  6 applies the approved proposal.

When a required value, including an overlapping key, remains unresolved, stop
before any write.

Remove `provider.mistral-3rd-party` as part of this migration. Show its complete
content in the preview. Preserve every other provider entry and every unrelated
model, setting, permission, and plugin.

Propose the selected release's OpenCode subagent assets from the step 2 list.
Copy their selected `source` files and record their selected `releaseHash`.

Read the exact recorded adapter IDs from step 2. A recorded `opencode-plugin:*`
ID that is absent from the selected `nativeAssets` is a retirement. When the
state records them, the 3.x adapter IDs are
`opencode-plugin:mistral-3rd-party`,
`opencode-plugin:mistral-3rd-party-compatibility`, and
`opencode-plugin:mistral-3rd-party-readme`. Treat a recorded target absent on
disk as already absent; never copy it from the 4.0 release. Resolve a modified
target through [conflicts.md](conflicts.md) before including it in the preview.

## 4. Preview one approval

Write the proposed configuration to `$scratch_dir/proposed/opencode.json` and
show:

- `diff -u "$config_path" "$scratch_dir/proposed/opencode.json"`.
- The legacy shape reconciliation, including both values for every overlapping
  key, its approved resolution, and the removed `agent` and `small_model` keys.
- The current `provider.mistral-3rd-party` content and its proposed removal.
- Each selected native agent target and whether it is created or replaced.
- Each recorded adapter ID with its resolved path, present or already absent
  status, tracked status, and hash match or mismatch.
- The state changes: selected `release`, `configuration.opencodeModelProfile`,
  `configuration.contributions`, native agent records added, and adapter
  records dropped.

Ask one yes/no question that approves the model replacements, shape
reconciliation, provider removal, native agent writes, and adapter retirement
as one operation. Do not offer a partial approval or a keep option for the
provider or an active adapter.

When the user declines, stop before any write. Leave every file, the Git index,
`release`, and `managedAssets` unchanged.

## 5. Record the rollback baseline

Before the first write, enumerate every affected OpenCode path: `$config_path`,
every selected native agent target, every recorded adapter target, and the
state file. Record each path's existence and whether a project path is tracked:

```bash
mkdir -p "$scratch_dir/original/files" "$scratch_dir/original/state"
printf 'kind\tpath\texisted\ttracked\tindex_clean\n' \
  > "$scratch_dir/original/paths.tsv"
```

Append one tab-separated row for each path with this shape:

- `kind`: `config`, `agent`, `adapter`, or `state`.
- `path`: the absolute path.
- `existed`: `yes` or `no` before this run.
- `tracked`: `yes` when the path is below `$repository_root` and Git tracks it.
- `index_clean`: `yes` when the path has no staged or unstaged change.

For a project path, resolve the last three fields:

```bash
relative="${path#"$repository_root/"}"
tracked=no
git -C "$repository_root" ls-files --error-unmatch -- "$relative" \
  >/dev/null 2>&1 && tracked=yes
index_clean=no
if git -C "$repository_root" diff --quiet -- "$relative" &&
   git -C "$repository_root" diff --cached --quiet -- "$relative"; then
  index_clean=yes
fi
```

Save every existing file with
`cp -p "$path" "$scratch_dir/original/files/<key>"` and save the original state
with `cp -p "$state_path" "$scratch_dir/original/state/.agentic-coding.json"`.
Keep the original state until every check in this guide passes.

## 6. Apply and check the model/provider changes

Write the proposed configuration through a same-directory temporary file:

```bash
cp "$scratch_dir/proposed/opencode.json" "${config_path}.tmp"
jq empty "${config_path}.tmp"
mv "${config_path}.tmp" "$config_path"
```

Copy each selected native agent to its target, create its parent directory, and
verify its selected `releaseHash` with `bash scripts/hash-file.sh`.

Run the model and provider checks before removing any adapter:

```bash
(cd "$run_dir" && opencode debug config --standalone) > "$scratch_dir/config-after.json"
(cd "$run_dir" && opencode debug agents --standalone) > "$scratch_dir/agents-after.json"
```

Confirm the project default, Build, worker, and title assignments equal the
approved selected profile values, the selected worker agents are discovered, and
the effective configuration contains no `mistral-3rd-party` provider or model
ref. When a check fails, follow [Roll back](#roll-back) and stop.

## 7. Retire adapters and verify

Remove only the adapter targets approved in step 4. For each present target,
remove the file with `rm -- "$path"`; do not use `git rm` and do not stage the
deletion. A tracked target then shows an unstaged deletion in `git status`,
which the user reviews and commits after this run. Treat an absent target as
already retired; do not create or copy it.

Run the retirement checks from the affected scope:

```bash
(cd "$run_dir" && opencode debug config --standalone) > "$scratch_dir/config-final.json"
(cd "$run_dir" && opencode debug agents --standalone) > "$scratch_dir/agents-final.json"
```

Verify:

- Every present approved adapter target is gone and every absent target remains
  absent.
- Unrelated plugins and providers remain.
- The effective configuration contains no `mistral-3rd-party` ref and no active
  reference to a removed provider.
- The expected project default, Build, worker, and title assignments match the
  approved result.
- `git -C "$repository_root" diff --cached --name-status` shows no entry this run
  staged.

When a check fails, follow [Roll back](#roll-back) and stop.

## 8. Complete the run

For a managed migration, after the migration checks pass, continue with
[upgrade.md](upgrade.md)'s ordinary order from step 3 for the remaining
non-OpenCode categories, then its step 7 documentation and step 8 verification.
Skip its OpenCode configuration and native-asset operations, its adapter
retirement, and its state write; this guide has already read state, applied the
OpenCode assets, and owns the one state publish for the run. When a later
category fails, report its completed paths as [upgrade.md](upgrade.md) requires,
follow [Roll back](#roll-back) for the OpenCode migration, and leave the
original state in place.

## 9. Publish state

Update a copy of the original state with `jq`:

- Set `release` to the selected `$release_ref`, `$release_channel`, and
  `$release_commit`.
- Set `configuration.opencodeModelProfile` to the selected profile, or
  `custom-retained` when an approved retained value differs from it.
- Set `configuration.contributions` to the selected `opencode:config` and
  selected profile entries with native key names and their `sourceHash` values
  under [state-file.md](state-file.md).
- Remove every completed adapter record, including a record whose file was
  already absent, and remove a matching `retained` entry for a retirement
  completed in this run. Add a `managedAssets` record for every selected native
  agent with its `assetId`, harness, scope, target, and `releaseHash`.
- Keep every unrelated `managedAssets` and `retained` record.

Write the new state to `"${state_path}.tmp"` beside the state file, validate it
with `jq empty`, and move it over the original state with `mv`. Then verify the
state parses and contains the selected release, the expected native records, and
no retired adapter record. Ask the user to review and commit the state, the
modified OpenCode files, and the adapter deletions.

## Roll back

Run this section for any failure after the first write and before the state
publish. Read `$scratch_dir/original/paths.tsv` and touch only those paths.

- For a path that existed before this run and whose bytes, mode, or index state
  changed, restore its saved contents and mode with `cp -p`.
- For a path that did not exist before this run and now exists, remove the file
  this run created and leave its parent directory in place.
- For a tracked project path whose baseline `index_clean` is `yes` and that this
  run staged, restore the index with
  `git -C "$repository_root" reset -q -- "$relative"`. Do not reset a path that
  had staged changes before the run.
- Remove `"${state_path}.tmp"` when it exists. Leave the original state file in
  place.
- Leave every unrecorded file, provider, plugin, and unrelated index entry
  unchanged.

Report each restored and removed path with its hash, and keep `$scratch_dir`
until the user confirms recovery.
