# First installation

Use this workflow after [discovery](discovery.md) identifies a Git repository
receiving the toolkit for the first time. Treat its existing files as
project-owned.
Resolve the selected release and fetch its pinned source with
[release.md](release.md).

## Confirm scope and prerequisites

Confirm the selected harnesses and the project or global scope for each
component.

For OpenCode, run this check before installing any skills, agents, or
configuration:

```bash
opencode --version
```

Require OpenCode 2.x. If the command is missing or reports another major,
show the [OpenCode V2 installation instructions](https://opencode.ai/docs/migrate-v1/#install-v2).
Stop before installing unless the user confirms a revised selection that
excludes OpenCode.

## Preview the installation

1. [Prepare skill installation](install-assets.md#prepare-skill-installation)
   for the confirmed scope and harnesses. Show the selected release ref,
   channel, and commit, the authored and third-party skills by distribution
   channel, native assets and their targets, documentation contributions,
   and collisions with existing files.
2. If OpenCode is selected, resolve the target from the approved native-agent
   scope and [preview the profile](opencode-profile.md#preview-the-profile).
   Obtain approval for the required configuration edits before starting the
   installation. If a required edit is declined or the target has incompatible
   settings, stop before installation and report the affected settings.
3. Obtain approval for the installation preview. Resolve each collision
   through [conflicts.md](conflicts.md) immediately before its affected write.

## Install and verify

1. [Install uncovered authored skills](install-assets.md#install-authored-skills)
   and [pinned third-party skills](install-assets.md#install-third-party-skills).
2. [Copy and verify native assets](install-assets.md#copy-native-assets).
   If OpenCode is selected, apply its approved profile and
   [verify the effective configuration](opencode-profile.md#verify-the-profile).
3. [Apply documentation contributions](install-assets.md#apply-documentation-contributions)
   and [verify CLI-managed skills](install-assets.md#verify-cli-managed-skills).
4. Write `.agentic-coding.json` atomically according to
   [state-file.md](state-file.md) after all checks succeed. Record the selected
   release, installed assets, and approved configuration. Ask the user to
   review and commit the state, lockfile, and approved project assets.

If an operation or verification fails, stop before writing state. Report the
completed writes and preserve the release scratch path as directed by
[release.md](release.md).
