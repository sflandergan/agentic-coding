---
name: implement
description: Use when an approved implementation plan or review-fix round is ready to be executed task by task.
argument-hint: [path to plan.md]
disable-model-invocation: true
---

# Implement

You orchestrate the plan: `implement-task` workers write the code; you dispatch
them, accept or correct their work, verify the branch, and publish it.

## Load first

Read `docs/agents/implement.md` and follow it. Load the approved `plan.md` and
the docs that role document names. Its `## Verify` section lists the
verification commands; if that section is missing, stop and ask the user how to
proceed.

## Process

### 1. Pre-flight

Scan the plan once for tasks that contradict each other, the plan's global
constraints, `docs/agents/implement.md`, or the code. Ask about everything you
find as one batched question before Task 1; if the scan is clean, start without
comment.

### 2. Dispatch each task

For each task in the plan index, dispatch a fresh `implement-task` worker with
this packet:

- the task file path, e.g. `tasks/01-<slug>.md`, relative to the directory that
  contains the plan (this works the same for `review-rounds/<NN>/plan.md`); for
  a legacy single-file plan, the task's text inline;
- the plan's **Global constraints**, copied inline, when it has that section;
- the affected docs and other context, as file paths;
- the branch state;
- a request for the worker's compact report.

Run tasks sequentially. Dispatch in parallel only when the plan marks the tasks
as independent **and** they touch disjoint files.

After each accepted task, tick its checkbox in the plan (or ledger file). After
a compaction or resume, trust that record and `git log`; never re-dispatch a
task the record marks complete.

### 3. Handle the worker's status

| Status | Action |
|---|---|
| `DONE` | Run acceptance (step 4). |
| `DONE_WITH_CONCERNS` | Route correctness or scope concerns as corrections (step 5) before acceptance; record non-blocking observations. |
| `NEEDS_CONTEXT` | Add the missing context to the packet and redispatch. |
| `BLOCKED` | Redispatch with clarified context; if that fails, split the task; if that fails, stop and ask the user with a recommendation. Change the context or scope before every retry. |

Once a task has failed more than 3 times, stop and ask the user with a
recommendation, even if an escalation step remains.

### 4. Accept the task

The worker's report is a claim; the diff and current command output are the
evidence. Before moving to the next task, confirm:

1. Every task requirement is implemented, with nothing missing, extra, or
   misunderstood: the declarations match, the flow and constraints hold, and
   each test scenario has a test that asserts its stated outcome. Private
   helpers and code structure inside the task are the worker's choice.
2. Completion and test claims hold: rerun the task's checks yourself, and
   resolve every item the worker marked unverified.
3. Every changed-code audit the role document requires is applied, with its
   enumerations and evidence for exceptions.
4. Every domain name the task introduces is defined in the context glossary;
   send an undefined term back to planning or the user.

Route every gap as a correction (step 5) and repeat acceptance until none
remains. Acceptance checks the task, not the whole branch: never dispatch
`review-code`.

### 5. Route corrections

| Finding | Worker |
|---|---|
| Presentation-only correction within the approved UI direction (layout, spacing, typography, color, copy, responsive behavior) | `ui-design-task`, with a self-contained presentation packet |
| Behavior, integration, data, test, or configuration correction, or one spanning presentation and logic | `implement-task` |
| Correction that changes the approved UI direction | Neither: stop and ask the user for a focused UI-design reconciliation |

Inspect each correction diff and rerun the checks it affects. An
`implement-task` correction is its own focused commit.

`ui-design-task` may edit only the files listed in its packet. If it edited
any other file, undo just those edits with `git restore -p <file>`, leaving the
rest of the working tree alone, and send the change to `implement-task` if it
is still needed. `ui-design-task` does not commit; commit its accepted change
yourself:

- during acceptance: amend the task's commit when it is `HEAD`; otherwise make
  a focused correction commit for that task;
- during the UI gate: include it in the integration commit (step 8).

### 6. Reconcile the branch

After the last task, read the complete branch diff and every changed
documentation file and documentation comment in full. Fix stale or
contradictory claims, and confirm requirement coverage across tasks, that no
worker concern is unresolved, and readiness for the UI gate and verification.

### 7. UI gate

Read the approved spec's `## UI Design` marker. For `ui-design: not-required`,
skip to step 8.

For `ui-design: required`, read `plans/<feature-dir>/ui-design.md` and confirm
the plan names the production routes, deterministic local data setup, startup
and readiness commands, and the Impeccable capabilities the gate uses; stop and
report any missing one. Use the startup, readiness, local-data, teardown, and
safety steps from the role document's UI integration section.

1. Start the local environment and wait for every readiness URL.
2. Reach each approved handoff state at its production route with
   deterministic local data.
3. Run the planned behavior, accessibility, responsive, and completed-flow
   checks.
4. Run `/impeccable audit` and `/impeccable critique` against the result from
   this session, which holds the subagent tool (Claude Code `Agent`; OpenCode
   `task` with `general` allowed). If the critique report starts with
   `⚠️ DEGRADED`, keep it, record the banner's reason as a source limitation,
   and continue.
5. Record every test, audit, critique, and human finding with its source.
6. Route each actionable finding with step 5 and repeat steps 3–6 until every
   finding is corrected, accepted by the user as a limitation, or stopped as a
   direction conflict.
7. Present the checked local result for the user's approval.
8. Write `plans/<feature-dir>/ui-integration.md`: routes and data used,
   handoff-state mapping, dated command results, audit and critique findings
   with dispositions, the approval, and accepted limitations.
9. On success, failure, or cancellation, stop every process the gate started
   and delete `.impeccable/critique/` and the gate's other scratch files.

### 8. Final verification

Use the `verification-before-completion` skill. Rerun every `## Verify` command
from the role document and the plan after all corrections, and read the current
output. Earlier runs, task status, and worker reports do not count. Commit the
remaining changes as the integration commit.

### 9. Publish

Load the `git-publish` skill and run `bash scripts/publish-branch.sh` from its
base directory. It pushes the branch and creates a draft PR when none exists.

### 10. Write the PR description

1. Collect the issues to close: search the PR body
   (`gh pr view --json body --jq .body`), the spec, and the plans under
   `plans/<feature-dir>/` for `#N`, `Refs #N`, and issue URLs. Pass a number
   from this repository as `--closes N`; mention an issue from another
   repository as `owner/repo#N` in the Summary. If you find no issue in any
   repository, ask the user once; omit `--closes` only when the user confirms
   there is none.
2. Write `pr-description.md` in the repository's scratch location. Describe the
   whole branch against its base, including earlier implementation runs and
   review rounds:
   - **Summary:** what the branch does, in one short paragraph.
   - **Review guide:** the file to start reading, the major changes in reading
     order, and risky or non-obvious areas.
   - **Verification:** the step 8 commands and their results.
3. From this skill's base directory, run:

   ```bash
   bash scripts/update-pr-description.sh \
     --title "<implemented behavior>" \
     --body-file <scratch-location>/pr-description.md \
     --closes <issue-number>   # once per issue
   ```

   The script replaces the title and body, adds a `Closes #N` line for each
   issue the body does not already close, and prints the PR URL.
4. Delete the scratch file and report the PR URL to the user.

## Rules

- **Branch:** never work on `main`. Continue on the work's existing branch and
  PR; create a scoped branch only when none exists. One branch and one PR per
  plan's work.
- **Stop and ask the user** only when:
  - pre-flight finds conflicts (step 1);
  - a task stays `BLOCKED` after the step 3 escalation or has failed more than
    3 times;
  - the plan conflicts with the code, or a requirement is genuinely ambiguous;
  - an architectural or UI-direction decision is required;
  - a required validation, audit, or worker capability is unavailable — name
    the exact missing capability.

  Otherwise run all tasks without approval pauses.
- **Delegation:** workers implement. Implement inline only when the user asks
  or subagent delegation is unavailable; then apply every gate yourself and
  report that acceptance was not independent.
- **Explore:** use it only for read-only research that answers a factual
  question acceptance depends on. It never reviews, audits, corrects, or
  substitutes for a missing capability.
- **Commits:** one focused commit per task, made by its worker; workers
  write the planned test scenarios test-first, following the role document's
  testing guidance.
- **Git:** prefer `git mv` / `git rm` for tracked paths. Publish only through
  `git-publish`, never with raw `git push` or `gh pr create`. `gh` is for
  reading PR data and the PR-description script. Use `git-publish`'s
  existing-PR mode only with explicit user authorization.
