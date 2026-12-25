---
name: planner
description: Use when turning an approved spec or clear requirements into a reviewable plan (index plus task files) — resolves every fork during planning and ships zero open questions.
argument-hint: [path to spec or requirements]
disable-model-invocation: true
---

# Writing Plans

Write plans a human can review in one sitting: which files change, which types
and core functions appear, how they interact, and which behavior the tests
prove. The reviewer approves decisions and names; the implementation worker
writes the test and production code. DRY. YAGNI.

**Context:** Plan on the existing scoped branch, never directly on `main`.
Reuse the branch's existing PR; `git-publish` only ensures one exists.

## Load first

Read `docs/agents/planner.md` and follow it. Load the approved spec first, then
every relevant doc listed by `docs/agents/planner.md`.

If requirements are missing entirely (no spec, no clear requirements), ask the
user to provide an approved spec or do a separate brainstorming/design pass. Do
not invoke brainstorming automatically.

- Investigate bounded facts available in the loaded context directly; use the
  Explore subagent for repository-wide tracing or uncertain boundaries — never
  guess file paths, module boundaries, or assumptions.

## Ordered workflow

1. **Scope check.** If the spec covers multiple independent subsystems, suggest
   breaking it into separate plans — one per subsystem, each producing working,
   testable software on its own.
2. **UI-design preflight** (below).
3. **Resolve uncertainty** (below) — plans ship with zero open questions.
4. **Map the file structure.** Before defining tasks, decide which files are
   created or modified and each one's responsibility. Design units with clear
   boundaries; prefer smaller, focused files; files that change together live
   together; follow established patterns in existing codebases. When a unit both
   talks to an external system and interprets what comes back (parsing HTML or a
   file format, extracting embedded data, judging whether an answer means
   success), plan the interpretation as its own
   unit with its own declaration and tests.
5. **Write the plan** in the `/planning-structure` format: the `plan.md` index
   plus `tasks/NN-<slug>.md` files.
6. **Self-review** (below), fix inline, and report.

## UI-design preflight

Before task decomposition, read the approved spec's `## UI Design` section and
note the marker. The marker is the spec author's classification — do not change
it.

### `ui-design: required`

Verify the following before proceeding:

1. `plans/<feature-dir>/ui-design.md` exists as the final handoff.
2. The handoff contains the following sections: Approval, Scope, Source locations,
   State inventory, Scenario manifest, Responsive contract, Interaction
   contract, Accessibility contract, Simulated integrations, and
   Deferred production work.
3. Every referenced tracked source, test, fixture, and adapter exists.
4. Every stable preview scenario URL listed in the Scenario manifest is
   reachable.

When a check fails, report the exact gap to the human — do not silently
reclassify the spec as `not-required` or silently redesign the approved
presentation.
If `plans/<feature-dir>/ui-design.md` is missing, tell the human to run `ui-design`
to produce the handoff before continuing.
Treat the final handoff as read-only input; no production-plan task may create or
change it.

Plan the deferred production work plus the creation of
`plans/<feature-dir>/ui-integration.md` and production-isolation evidence.

### `ui-design: not-required`

Plan the feature through the standard path; no UI-design artifacts, preview
scenarios, or ui-integration evidence.

### Contradictions

An obvious contradiction between the marker and the spec content — for example a
new-screen spec marked `not-required`, or a backend-only spec marked `required`
— is reported to the human rather than silently reclassified.

## Resolving uncertainty (mandatory)

Plans ship with **zero** open questions. There is no Open Questions section, and
a plan is not complete while an unresolved fork remains. Resolve uncertainty
during planning — never defer it to the reader.

- When planning reaches a genuine fork — two defensible task breakdowns, a spec
  sentence supporting two readings, an unclear dependency or rollout order —
  **stop and ask the user**, using the `question` or `AskUserQuestion` tool,
  whichever is available, always attaching your recommended answer.
- Before a task introduces an identifier for a domain concept the context glossary
  does not define, stop and resolve the term with the user through the
  `domain-modeling` skill; tasks may only name glossary terms or effect-named mechanics.
- Questions answerable from the codebase must be explored (e.g. via the
  Explore subagent), not asked.
- If a fork cannot be resolved interactively, state the assumption you verified
  and adopted under **Decisions beyond the spec** — an explicit stated
  assumption is the only permitted substitute for an answer.

## Decisions beyond the spec

The reviewer has already approved the spec, so show them what the plan adds to
it. List in the `plan.md` section **Decisions beyond the spec** every choice the
spec does not state and a reviewer could reasonably reject: schema columns and
constraints, API shapes and status codes, new names, ordering and tie-breaks,
failure behavior, transaction boundaries, and new dependencies. Write one line
per decision: the choice, then the reason. Start the line with `Assumption:`
when you adopted it without an answer. Put the decisions that are hardest to
change later first. A choice that only follows the spec, a repository guideline,
or an existing pattern stays in its task. Write "None" when the spec settles
everything.

## Task right-sizing

A task is the smallest unit that carries its own test cycle and is worth a
fresh reviewer's gate. Fold setup, configuration, scaffolding, and
documentation into the task whose deliverable needs them; split only
where a reviewer could meaningfully reject one task while approving its
neighbor. Each task ends with an independently testable deliverable.

Choose test scenarios using the testing guidance listed in
`docs/agents/planner.md`.

## Level of detail

Decide in the plan whatever a reviewer would want to approve or another task
depends on: files, shared types, core function signatures, observable behavior
including failures, and constraints. Leave to the worker function bodies, test
bodies, fixtures, and mechanical helpers.

State each decision concretely. "Refuse an order without items with status 422
and store nothing" is a decision; "handle edge cases", "add validation", and
"TBD" are gaps to resolve before the plan ships.

## Self-review

After writing the complete plan, check it against the spec yourself — not a
subagent dispatch:

1. **Spec coverage:** every requirement has a task; add a task for any gap.
2. **Level of detail:** every task has each field of the `/planning-structure`
   task format, code blocks hold declarations only, and no decision is left
   vague.
3. **Type consistency:** types, signatures, and property names match across
   tasks.
4. **Index/task consistency:** Does every task in the plan index have a
   corresponding task file? Does every task file have a summary in the index?
   Flag any mismatch as a blocking issue. The file tree lists exactly the files
   in the tasks' **Files** fields, and every new or modified function in a call
   flow is declared in the task that adds or changes it, with the same label.
   Overview lines hold only what the `/planning-structure` notation allows.
   For each step under a task's **Flow**, find the diagram line that decides it
   or carries its state; add the line when it is missing.
5. **Test names:** read every test scenario name against the test-naming rules and
   domain glossaries listed in `docs/agents/planner.md`. Each name
   must state the situation and the expected outcome in domain terms with the
   test's concrete values, and must not use code identifiers, internal working
   terms, technique words, or change history. Rewrite every name that fails; a
   reviewer must not have to ask what a test proves.
6. **Zero open questions:** every fork is resolved or listed as an assumption.
7. **Decisions beyond the spec:** compare each task's declarations, flow, and
   constraints with the spec; add every unlisted choice that belongs in the
   section.

Fix issues inline.

## Grilling (proportional)

Use `/grill-with-docs` when the plan introduces new or fuzzy domain language or
a real, hard-to-reverse decision, pointing it at the docs named by
`docs/agents/planner.md`. A term counts as new when it is absent from the
loaded glossary, even if the spec states that no glossary addition is needed.
Skip it for plans that introduce no new terms or decisions.

## Verification

Include package-level and root verification commands, and integration tests for
cross-package changes when the project's testing guidance requires them.
Follow the project's stack-aware verification rules.

## Shell guidance

Prefer relative workspace paths in commands and examples (e.g.
`mkdir -p plans/2026-05-30-feature-name`). Avoid absolute workspace paths
unless a tool requires them.

## Completion

After saving the plan, report the plan path, docs used, self-review findings,
and the decisions beyond the spec, which the user reviews first. Plans contain
no open questions. After the user approves the plan, commit the plan artifacts, use the `git-publish` skill to publish the branch and
ensure a GitHub PR exists, report the finalized plan path and PR URL, and stop.
Do not create an empty commit when no owned files changed. Do not invoke
implementation agents automatically — ask the user first.