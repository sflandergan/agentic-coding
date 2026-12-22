---
name: planning-structure
description: Use when writing or validating implementation or review-fix plan artifacts — directory layout, file names, task format, index-to-task links, numbering, and slug rules.
user-invocable: false
---

# Planning Structure

This skill defines the artifact layout and task format for multi-task implementation and review-fix plans. It does not own workflow behavior, quality rules, or role orchestration.

## Implementation Plan Layout

```text
plans/<feature-dir>/
  spec.md
  plan.md
  tasks/
    01-<task-slug>.md
    02-<task-slug>.md
```

### plan.md (summary index)

`plan.md` is the implementation entry point. It includes:

- `# [Feature Name] Implementation Plan`
- **Goal:** one sentence describing what this builds
- **Approach:** two or three sentences
- **Decisions beyond the spec:** choices the plan makes that the spec does not state, one line each
- **Global constraints:** project-wide requirements that apply to every task, with exact values from the spec
- Docs used
- Verification baseline
- Ordered task overview table with columns: checkbox, task number/title, objective, primary files touched, and a link to `tasks/NN-<slug>.md`

Each task summary in the index must link to its task file using a relative path: `[tasks/01-<slug>.md](tasks/01-<slug>.md)`.

### tasks/*.md (task files)

Each task file has these fields, in this order:

````markdown
# Task 02: Reject orders without items

**Objective:** Placing an order without items is refused before anything is stored.

**Depends on:** Task 01 (`OrderStore`)

**Files:**
- Modify: `src/orders/service.ts` — owns the item check
- Test: `tests/orders/service.test.ts`

**Declarations:**

```ts
type PlaceOrderResult = { ok: true; order: Order } | { ok: false; reason: "no-items" };

class OrderService {
  placeOrder(draft: OrderDraft): PlaceOrderResult;
}
```

**Flow:**
1. `POST /orders` → `OrderService.placeOrder`.
2. No items: return `no-items`; the adapter answers 422.
3. Otherwise store the order and its items through `OrderStore`; the adapter answers 201.

**Test scenarios:**
- an order with no items is refused and nothing is stored
- an order with 2 items is stored with both items

**Constraints:**
- Store the order and its items in one transaction, opened by the service.
- Expected refusals are results, not exceptions (`docs/CODING_GUIDELINES.md`).

**Verify:** `pnpm test tests/orders/service.test.ts` — all scenarios pass

**Commit:** `feat: refuse orders without items`
````

- **Files:** exact paths marked Create, Modify, Delete, or Test, with each file's responsibility.
- **Declarations:** only what the plan introduces: types and core functions this task adds or changes, signatures it uses from earlier tasks, and schema changes, in the project's language. Code already in the repository appears by name in Flow. Private helpers belong to the worker.
- **Flow:** three to six steps from entry point to observable result, including failure paths. Each step names a collaborator and an outcome. Give algorithm steps only where they carry a decision.
- **Test scenarios:** the test names, grouped by test file when there are several. The worker writes the bodies.
- **Constraints:** rules that no other field states, one line each, such as transaction boundaries, ordering, and the coding guidelines that apply.

A task without code, such as a documentation change, writes "None" under
Declarations and Test scenarios and describes the content change under Flow.

A worker reading only the task file, the code, and the docs it names must know
what to build without reading the spec or other tasks.

### Numbering and slug rules

- Task files use two-digit zero-padded numbers: `01-`, `02-`, ..., `99-`.
- Slugs are short kebab-case identifiers derived from the task title: `create-planning-structure-skill`, `update-workflow-planning`.
- The number prefix and slug are separated by a hyphen: `01-create-planning-structure-skill.md`.

## Review-Fix Plan Layout

Review fixes are organized into immutable, numbered rounds under `review-rounds/`.
Each round is a self-contained review-fix plan that can be implemented without reading earlier rounds.

```text
plans/<feature-dir>/
  review-rounds/
    01/
      plan.md
      tasks/
        01-<finding-slug>.md
    02/
      plan.md
      tasks/
        01-<finding-slug>.md
```

### Round plan.md (review-fix entry point)

`review-rounds/<NN>/plan.md` is the review-fix entry point for round `<NN>`.
It includes:

- Review context (what was reviewed, which PR/diff)
- Summarized approved findings for this round
- Fix strategy
- Task overview table with links to `tasks/NN-<slug>.md`
- Mapping from each finding/comment to a task or intentionally unresolved status with reason

### Round tasks/*.md (fix files)

Each task file covers one finding or one tightly related finding group.
Use the task format under **tasks/*.md (task files)** and the numbering rules above.
A fix that changes behavior lists the test scenario that fails before the fix and passes after it; that regression scenario is part of the approved fix.
Task numbers restart at `01` inside each round.
