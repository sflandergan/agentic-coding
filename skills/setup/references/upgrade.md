# Upgrade, repair, and reconfiguration

Use this workflow after [managed workflow routing](modes.md#managed-installations)
selects an ordinary upgrade, repair, or reconfiguration and the setup refresh
check permits continuation. Keep the installed release in place until the
required operations and verification succeed.

## Ordinary upgrade order

Show additions, updates, local modifications, retirements, configuration
changes, and documentation additions with their owner, target, and
current/resulting status. Use the difference summary and choices in
[conflicts.md](conflicts.md).

For a run that changes OpenCode, require `opencode --version` to report 2.x.
If the binary is missing or reports another major, show the
[OpenCode V2 installation instructions](https://opencode.ai/docs/migrate-v1/#install-v2)
and stop before applying the approved changes.

When applying OpenCode changes, stop before any OpenCode write or state
update if state records an `opencode-plugin:*` adapter absent from the
selected manifest. Use the [profile preview](opencode-profile.md#preview-the-profile)
to check the target and collect required configuration approvals. Collect any
OpenCode retirement approvals before starting the operations below.

1. Resolve each collision immediately before its operation through
   [conflicts.md](conflicts.md).
2. [Install uncovered authored skills](install-assets.md#install-authored-skills)
   from the selected immutable release.
3. [Install selected pinned third-party skills](install-assets.md#install-third-party-skills),
   then [retire shadowed CLI skills](install-assets.md#retire-shadowed-cli-skills).
4. [Copy and verify approved native assets](install-assets.md#copy-native-assets).
   Propose every manifest OpenCode native asset the target lacks, whether or
   not `managedAssets` records it.
5. Apply only the OpenCode configuration edits approved in the profile preview.

   Before editing an OpenCode file, copy it to
   `$scratch_dir/backup/<target>` and keep the copy until verification
   succeeds. On a failed apply or a failed verification, restore only the files
   this run changed and leave `release` and `managedAssets` unchanged.

   If the user declines a required configuration edit, or a legacy ref remains
   in the resulting effective configuration, make no removal in step 6, restore
   the OpenCode files this run changed, keep `release` and `managedAssets`
   unchanged, write only `retained` records for retirements declined in this run,
   and report the blocking paths. A declined optional model replacement keeps the
   existing value and does not block the run; a declined required native profile
   edit does block it.
6. Remove retired assets only after step 5 applied the approved configuration
   and the resulting effective configuration contains no active reference to a
   retired asset or a provider this run removed. Treat an asset ID recorded in
   `managedAssets` but absent from the selected manifest's `nativeAssets` as a
   managed retirement. Remove only IDs that appear in the recorded
   `managedAssets`; when `managedAssets` holds no retirement record, propose no
   retirement.

   Resolve each target from the recorded `managedAssets` scope: project targets
   are the recorded repository-relative paths, and global targets are the
   recorded harness-logical paths. Compare the on-disk hash with the recorded
   `releaseHash`. Route a mismatch or user modification through
   [conflicts.md](conflicts.md) and require approval for that target. Use the
   retired-managed-asset row for a retirement whose hash also mismatches. Never
   remove a plugins directory as a whole, and leave a directory that becomes
   empty in place.

   A target whose recorded file is absent is already absent. Do not copy it from
   the selected release; drop its record only after verification succeeds.

   Remove each approved target with `git rm` when it is tracked and `rm`
   otherwise. Drop the `managedAssets` record of every completed retirement,
   including one whose target was already absent, and keep the record of every
   retained target, so state never claims a deleted file.

   When one retired target imports another, treat those targets as one retirement
   decision: remove them together or retain them together. A retained importer
   blocks removal of its imported modules.

   Record each declined retirement in `retained` when the run reaches state
   writing. Set `reason` to `retirement-declined`, or to
   `retirement-declined-modified` when the target hash also mismatches its
   recorded `releaseHash`, and set `observedSource` to the target string from
   the recorded `managedAssets` entry. Persist a retained retirement without
   claiming a removal.

   A retained target is inert when the effective configuration contains no
   active reference to it; an active retained target blocks final verification.
7. [Apply approved missing documentation guidance](install-assets.md#apply-documentation-contributions).
8. [Verify CLI-managed skills](install-assets.md#verify-cli-managed-skills),
   native hashes, configuration, documentation, and retained outcomes. When
   this workflow applies OpenCode changes,
   [verify the profile](opencode-profile.md#verify-the-profile) and confirm the
   effective configuration resolves with no active reference to a retired asset
   or a provider this run removed. A reference that prevents those checks from
   passing blocks the upgrade; do not advance `release` or `managedAssets`, and
   write only the declined-retirement `retained` records before reporting the
   blocking paths.

   Record `configuration.opencodeModelProfile` as the selected profile, or as
   `custom-retained` when any existing model or variant differs from it and is
   retained. Record `configuration.contributions` with native key names and the
   selected release `sourceHash`.

   Otherwise, write the new state atomically by writing
   `.agentic-coding.json.tmp` beside the state file and moving it over
   `.agentic-coding.json`, only after all required operations succeed, following
   [state-file.md](state-file.md). Ask the user to review and commit the
   resulting state, lockfile, and project assets.

Reconfiguration changes only the chosen scope, harness, distribution,
configuration, model, or documentation fields. It applies that profile's
configuration assets from the selected release and writes no other category.

## Failure and retry at each operation

Every network command retries once with the same arguments. This includes
release resolution and fetching owned by [release.md](release.md), Vercel CLI
skill installation, and third-party skill installation. A second failure
stops that operation's dependent operations, leaves the recorded release
unchanged, and does not substitute another release.

For categories completed before the failure, report their exact on-disk result:
paths written or removed, hashes, lock entries, configuration and
documentation status, and retained warnings. Give the command that retries or
repairs each completed category. Do not describe a partially changed
installation as unchanged. Keep `$scratch_dir` and report its path; remove
scratch data only after all operations and state verification succeed.
