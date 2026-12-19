# Legacy adoption

Use this workflow when [discovery](discovery.md) finds recognizable toolkit
content and no `.agentic-coding.json`. Start with the candidate paths
from discovery, resolve the selected release, and fetch its archive so
`source_dir` is available. Validate the manifest with
[manifest-schema.md](manifest-schema.md).

## Classify candidates

Compare each candidate with the matching file under `source_dir`, or compare
its content with the manifest hash when the manifest identifies that asset.
Use these classifications exactly:

- **Exact:** the candidate bytes match the selected source or its manifest
  hash.
- **Modified:** the candidate has proven selected-release provenance and its
  bytes differ from the selected source or hash.
- **Unproven:** the candidate cannot be tied to the selected source or hash.

For every candidate, present a row containing its current path, selected
source, canonical target, classification, and the behavior-changing differences
defined in [conflicts.md](conflicts.md). Resolve modified and unproven
candidates through [conflicts.md](conflicts.md) immediately before their
affected write.

Repo-internal skills are never adoption candidates. The toolkit's
`.agents/skills/agent-planning`, `agent-implementation`, `agent-review`,
`agent-verification`, and `upstream-skill-sync` directories are self-maintenance assets, not manifest
assets. If a candidate path matches one, report it as unexpected non-manifest
content, propose removal with `npx skills remove --skill <name> --yes`
(appending `--global` for global scope), and do not add it to `managedAssets`.

Approve each exact candidate before adopting it. Adoption leaves its bytes in
place and adds the candidate's `assetId`, harness, scope, canonical target, and
selected `releaseHash` to `managedAssets` in the state written under
[state-file.md](state-file.md). It does not rewrite the candidate.

List obsolete legacy links and paths as explicit retirement proposals with
their affected targets and replacement, if any. Apply removal only after
approval; never remove them as a side effect of adoption.

## Complete the approved adoption

1. Confirm harnesses and component scopes and
   [prepare skill installation](install-assets.md#prepare-skill-installation).
   When OpenCode is selected, require `opencode --version` to report 2.x and
   [preview the profile](opencode-profile.md#preview-the-profile). If the
   prerequisite fails, the target is incompatible, or a required edit is
   declined, stop before applying the adoption.
2. Install the missing [authored skills](install-assets.md#install-authored-skills)
   and [third-party skills](install-assets.md#install-third-party-skills).
   The Vercel CLI creates or updates its lock for these installs.
3. [Copy the approved native assets](install-assets.md#copy-native-assets).
   Apply approved configuration edits and documentation
   [contributions](install-assets.md#apply-documentation-contributions).
   Resolve collisions and approved retirements using the decisions above.
4. [Verify CLI-managed skills](install-assets.md#verify-cli-managed-skills),
   adopted assets, and applied changes, including the
   [OpenCode profile](opencode-profile.md#verify-the-profile) if selected.
   Write the first state file atomically using [state-file.md](state-file.md)
   only after verification succeeds. Ask the user to review and commit the
   state, lockfile, and approved project assets. On failure, report completed
   writes and preserve scratch as directed by [release.md](release.md).
