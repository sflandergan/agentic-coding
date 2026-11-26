# Setup modes

Determine the mode before proposing changes. A state file is authoritative only
when it is valid enough to identify a managed installation; malformed state is
a repair finding, not permission to treat the repository as fresh. After
classification, use [discovery.md](discovery.md) for inspection findings and
the routed workflow below for operations.

| Evidence | Mode | Required decision path |
| --- | --- | --- |
| `.agentic-coding.json` is present and identifies a supported installation | Managed | Check for a newer release first, then offer upgrade. Continue with repair or reconfiguration even when upgrade is declined. |
| `.agentic-coding.json` is present but does not identify a supported installation | Repair finding | Report the invalid state and resolve it before reconciliation. |
| No state file, but recognizable toolkit content beyond the `setup` bootstrap | Legacy adoption | Follow [legacy adoption](legacy-adoption.md) to classify candidates, approve mappings, and continue with missing installation operations. |
| No state file or prior toolkit content beyond the `setup` bootstrap | Fresh setup | Propose a complete, scoped installation. |

## Managed installations

1. [Read state and resolve the selected release](managed-preparation.md#read-state-and-resolve-the-release).
   For repair or reconfiguration, use the installed immutable release unless
   the user also approves an upgrade.
2. [Select the managed workflow](#select-the-managed-workflow) before writing
   any asset.
3. [Check for a setup refresh](managed-preparation.md#refresh-setup). If the
   refresh requires reinvocation, stop there. Otherwise, follow the workflow
   selected in step 2.

### Select the managed workflow

Use the recorded release and the selected release manifest. A selected release
is on the 4.0 line when its ref is `main` or a tag with major version 4 or later
and its manifest ships no `opencode-plugin:*` native asset.

| Selected release | Installed release | Workflow |
| --- | --- | --- |
| Does not meet the 4.0-line definition | Any supported installation | [Upgrade, repair, or reconfiguration](upgrade.md) |
| 4.0 line | Toolkit 3.x or earlier | [One-time toolkit 4.0 migration](upgrade-to-4.md) |
| 4.0 line | Toolkit 4.0 or later | [Upgrade, repair, or reconfiguration](upgrade.md) |
| 4.0 line | Release boundary unresolved | Ask for the installed release evidence before writing any asset. |

Use the recorded version for a stable tag. For a branch ref, inspect the
recorded commit, adapter records, and OpenCode configuration at the scope
recorded in state:

```bash
state_path="$repository_root/.agentic-coding.json"
recorded_commit="$(jq -r '.release.commit' "$state_path")"
if recorded_manifest="$(
  git -C "$repository_root" show "$recorded_commit:manifest.json" 2>/dev/null
)"; then
  jq -r '.release.ref' <<<"$recorded_manifest"
fi
jq -r '.managedAssets[] |
  select(.assetId | startswith("opencode-plugin:")) |
  .assetId' "$state_path"
opencode_home="${XDG_CONFIG_HOME:-$HOME/.config}/opencode"
case "$(jq -r '.scope.nativeAgents' "$state_path")" in
  project) opencode_config="$repository_root/opencode.json" ;;
  global) opencode_config="$opencode_home/opencode.json" ;;
esac
if [ -f "$opencode_config" ]; then
  if jq -e 'has("agent") or has("small_model") or
    (.provider["mistral-3rd-party"] != null) or
    ([.. | strings | select(startswith("mistral-3rd-party/"))] | length > 0)' \
    "$opencode_config" >/dev/null; then
    printf 'legacy-config\n'
  fi
fi
```

For a branch ref, treat an earlier tag in the recorded manifest, a recorded
`opencode-plugin:*` adapter, or the reported legacy configuration as
evidence of a pre-4.0 installation. If the release boundary remains
unresolved, use the final row of the table.

## Legacy adoption

Recognizable names include toolkit workflow skills such as `brainstorm`,
`bugfix`, `finish`, `idea`, `implement`, `planner`, `review-code`,
`review-plan`, and `ui-design`; other authored skills such as
`feature-documentation`, `git-publish`, `github-pr-comments`,
`grill-with-docs`, `implement-task`, `planning-structure`, `setup`,
`ui-design-task`, and `verification-before-completion`; role documents under
`docs/agents/`; `AGENTS.md` or `CLAUDE.md`; harness configuration such as
`opencode.json`, `settings.json`, or `config.toml`; and toolkit lockfiles or
plugin manifests. Use those names to locate candidates. Require evidence of
toolkit content or provenance in the repository to route to adoption, such as
a matching toolkit asset, toolkit-specific instructions, or a project lock
entry identifying the toolkit source. Use user-installed global plugins to
determine skill coverage for the selected harnesses.

Use [legacy-adoption.md](legacy-adoption.md) for candidate classification and
approval. Use [conflicts.md](conflicts.md) for the permitted outcomes.

## Fresh setup

Use [installation.md](installation.md). Treat all content as project-owned
until inspection and approval establish otherwise. A bootstrap copy of
`setup`, its harness links, and its lock entry belong to fresh setup. A fresh
setup may start from a dirty tree only after the user sees and approves the
existing changes.

## Classification outcomes

Use **upgrade** when an approved newer release will be reconciled, **repair**
when an existing managed asset is missing or inconsistent, and
**reconfiguration** when scope, harnesses, distribution, model guidance, or
role documentation changes. A run can combine an upgrade with repair or
reconfiguration, but each approved change must remain identifiable in the
final report.

Follow the selected workflow for conflict decisions, application,
verification, and state writing.
