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
- **File tree:** every file the plan touches, drawn as described under [Overview diagrams](#overview-diagrams)
- **Call flow:** how the touched functions call each other, drawn the same way; include it when a task changes a call path
- **Decisions beyond the spec:** choices the plan makes that the spec does not state, one line each
- **Global constraints:** project-wide requirements that apply to every task, with exact values from the spec
- Docs used
- Verification baseline
- Ordered task overview table with columns: checkbox, task number/title, objective, and a link to `tasks/NN-<slug>.md`

Each task summary in the index must link to its task file using a relative path: `[tasks/01-<slug>.md](tasks/01-<slug>.md)`.

### Overview diagrams

Both diagrams are `text` code blocks for a reader who wants the shape at a
glance. Inputs, results, operations, rules, and failures belong in the tasks.

File tree, grouped by directory, one touched file per line, each with a label:

```text
src/orders/
├─ service.ts (modified)
├─ store.ts (new)
└─ legacy-store.ts (deleted)
```

Call flow, where each line is `function (label) ─▷ [system]`, with the label and
the system only where they apply. The line ends there: `OrderStore.save`, not
`OrderStore.save(order)`, and `[database]`, not `[database] insert order`.

```text
POST /orders
└─► OrderService.placeOrder (modified)
    ├─► PaymentClient.charge (new) ─▷ [payment API]
    └─► OrderStore.save (new) ─▷ [database]
```

- **First line:** what triggers the flow, such as a route, job, event, command, or user action. Draw one diagram per trigger.
- **`─►`** calls a function in this repository, nested under its caller in call order. The overview shows the functions called from another file; the task diagrams add the logic inside a file.
- **`─▷ [system]`** leaves the repository. Name the system in the project's words, such as `[database]` or `[payment API]`. A library, the log, or a value already in memory is not a system.
- **Labels:** `(new)`, `(modified)`, and `(deleted)`. An existing, unchanged function has no label. The call flow shows the state after the change, so deletions appear only in the file tree.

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
  placeOrder(draft: OrderDraft): Promise<PlaceOrderResult>;
}

// from Task 01
class OrderStore {
  save(order: Order): Promise<Order>;
}
```

**Flow:**

```text
POST /orders
└─► OrderService.placeOrder(draft) → PlaceOrderResult (modified)
    └─► OrderStore.save(order) → Order
        └─▷ [database] insert order, items
```

1. `OrderService.placeOrder`: without items, returns `no-items` before calling `OrderStore`; the adapter answers 422.
2. `OrderStore.save`: once stored, the adapter answers 201 with the order.

**Test scenarios:**
- an order with no items is refused and nothing is stored
- an order with 2 items is stored with both items

**Constraints:**
- Store the order and its items in one transaction.
- Expected refusals are results, not exceptions (`docs/CODING_GUIDELINES.md`).

**Verify:** `pnpm test tests/orders/service.test.ts` — all scenarios pass

**Commit:** `feat: refuse orders without items`
````

- **Files:** exact paths marked Create, Modify, Delete, or Test, with each file's responsibility.
- **Declarations:** only what the plan introduces: types and core functions this task adds or changes, signatures it uses from earlier tasks, and schema changes, in the project's language. Code already in the repository appears by name in Flow. Core functions are the ones the Flow diagram shows, private or not.
- **Flow:** this task's part of the call flow as a diagram, then up to six numbered steps.
  - The diagram follows [Overview diagrams](#overview-diagrams) and adds inputs and results: `function(inputs) → result`. An external call gets its own line under the function that owns it: `─▷ [system] operation (what is sent) → what is used from the answer`. Operations that succeed or fail together share one line. Labels describe this task only, so a function from an earlier task has none.
  - Show a function when it implements a rule from the spec, creates or carries state that a later step needs, or decides an outcome such as failing, skipping, or choosing a path. If the worker got it wrong, the feature would be wrong. Mechanical functions that format, wrap a call, log, or build an object have no line; the worker chooses them. What gets logged is a step.
  - Carried state, such as a session, a cursor, or a lock, appears in the inputs and results of every line that reads or changes it.
  - The steps state what the diagram cannot show: rules, decisions, and the outcome of each failure path. Start each step with the diagram function that decides it. Give algorithm steps only where they carry a decision.
- **Test scenarios:** the test names, grouped by test file when there are several. The worker writes the bodies.
- **Constraints:** rules that no other field states, one line each, such as transaction boundaries, ordering, and the coding guidelines that apply.

A task without code, such as a documentation change, writes "None" under
Declarations and Test scenarios and describes the content change under Flow
without a diagram.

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
