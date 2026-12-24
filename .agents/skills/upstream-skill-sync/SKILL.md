---
name: upstream-skill-sync
description: Use when a third-party source of forked skills in this toolkit repo has new upstream commits, or the operator asks to upgrade or sync forked skills
metadata:
  internal: true
---

# Upstream Skill Sync

Port upstream changes into forked skills. The ledger under `docs/upstream/`
records what was already settled; the operator, the human running this sync,
decides what it does not cover.

## Ledger

The **source slug** is the upstream GitHub `<org>/<repo>`, lowercased, with
every character other than `a-z` and `0-9` replaced by `-`:
`mattpocock/skills` → `mattpocock-skills`, `Acme-Labs/Agent.Skills` →
`acme-labs-agent-skills`. The ledger is `docs/upstream/<source-slug>.md`:

- **Forked skills:** fork path, upstream path, base commit (last synced).
- **Standing decisions:** `S<n>` rules that settle a kind of change in advance.
  IDs are per ledger.
- **Sync log:** one entry per sync run, oldest first:

  ```md
  ### <YYYY-MM-DD>: `<base short SHA>..<target short SHA>`

  - **<fork name>:** Taken <SHAs>. Logged <SHAs> (<why>).

  | Upstream commit | Skill | Summary | Outcome | Reason |
  |---|---|---|---|---|
  ```

  `<base>` is the oldest base commit among the synced forks. Omit a Taken or
  Logged clause that has no SHAs. The table lists only `Adapted` and
  `Rejected` commits. Outcome is `Taken`,
  `Adapted`, `Rejected`, or `Logged` (no net change, such as a change and its
  revert). Reason is a standing decision ID, or `Operator: <answer>`, followed
  by what was translated for `Adapted`.

Every commit up to a fork's base commit is settled. A new ledger starts with
the upstream commit the fork was copied from as base commit and no standing
decisions.

## Workflow

1. **Select the ledger.** Use the ledger for the requested source. When none
   exists, stop and ask the operator whether to create one.
2. **Prepare.** Work on a `chore/` branch. Clone or fetch the upstream into
   `.temp/upstream/<source-slug>` and record `HEAD` as `<target>`.
3. **Check for moves.** For each fork row run
   `git -C <clone> diff -M --name-status <base>..<target> -- <upstream path>`.
   When the upstream folder itself is gone or moved, stop and ask the operator for
   the new path, then update the fork row. A new file inside the folder is a
   pending change like any other.
4. **List pending commits.** For each fork row run
   `git -C <clone> log --reverse --format='%h %s' <base>..<target> -- <upstream path>`.
5. **Classify.** Read `git -C <clone> show <sha> -- <upstream path>` for each
   pending commit:
   - A standing decision covers it → record that outcome without asking.
   - A later pending commit reverts it → `Logged` for both.
   - Otherwise → operator question.
6. **Ask the operator in one round.** One numbered question per undecided commit
   or group of commits with one theme, each with the commit IDs, the effect on
   this toolkit, and a recommended outcome (`Taken`, `Adapted`, `Rejected`),
   worded so "yes" accepts it. When an answer settles a kind of change that
   will recur, ask whether to record it as the next `S<n>`. Wait for answers.
7. **Apply.** Edit the fork for every `Taken` and `Adapted` outcome, applying
   standing decisions as translations (for example renamed files or terms).
8. **Update dependents.** Run `grep -rn "<fork name>" skills templates stacks agents README.md`
   plus a grep for each file, term, or behavior the sync changed. Update each
   dependent that now contradicts the fork. Name each dependent change in the
   final report.
9. **Book-keep.** Append one sync log entry for this run. Add any new
   standing decisions. Set every synced fork's base commit to the full
   `<target>` SHA.
10. **Verify.**
    - Completeness: every SHA from step 4's log command appears exactly once
      for that fork in this run's entry, in its Taken/Logged line or its table.
    - Grep the forks for every rejected rename or term; expect no matches.
    - Run the checks AGENTS.md "Verification Baseline" names for the changed
      files, and fresh-agent RED/GREEN for each behavior change to a skill.
    - Run the `agent-verification` skill before claiming done.
11. **Finish.** Commit the fork, dependents, and ledger. Delete
    `.temp/upstream/<source-slug>`. Report the target commit, the outcome
    count per fork, new standing decisions, and the dependents changed.
