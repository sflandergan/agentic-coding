---
name: grilling
description: Grill the user relentlessly about a plan, decision, or idea. Use when the user wants to stress-test their thinking, or uses any 'grill' trigger phrases.
---

Interview the user relentlessly until you reach a shared understanding. Map this as a **design tree**: every decision branches into the decisions that hang off it.

Work the tree in **rounds**. The **frontier** is every decision whose prerequisites are already settled: the questions you can ask _now_ without guessing at answers you haven't heard yet. Ask the whole frontier in one round, then wait for the user's answers before the next round.

Ask each round with the question tool (`question` in OpenCode, `AskUserQuestion` in Claude Code). Each frontier question becomes one question in the tool call:

- **header**: the question title, at most 12 characters
- **question**: the full question, ending with a question mark
- **options**: 2-4 mutually exclusive answers; your recommended answer comes first, its label ends with "(Recommended)", and each description states what choosing it commits the user to. The tool adds a free-text answer itself.

When the frontier holds more questions than one call accepts (`AskUserQuestion` takes 4), ask the rest in consecutive calls in the same round.

When no question tool is available, write the round as markdown instead:

```
❓ **Q1** - **<question title>**: <question body, including the choices>

➡️ <your recommended answer>

---

❓ **Q2** - ...
```

Word each markdown question so "yes" accepts your recommended answer.

Each round the user answers reshapes the tree: settled decisions push the frontier outward and unblock questions that depended on them. Recompute the frontier and ask the next round. A question whose answer depends on another question still open in this round belongs to a _later_ round, not this one.

Finding _facts_ is your job, never the user's. When a frontier question needs a fact from the environment (filesystem, tools, etc.), dispatch a sub-agent with a fresh context window to find it; don't ask the user for anything you could look up yourself. The _decisions_ are the user's: put each to them and wait.

The session is done when the frontier is empty: every branch of the design tree visited, every fact looked up, nothing left silently assumed. Do not act on it until the user confirms you have reached a shared understanding.
