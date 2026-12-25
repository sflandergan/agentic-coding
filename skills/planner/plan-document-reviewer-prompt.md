# Plan Document Reviewer Prompt Template

Use this template when dispatching a plan document reviewer subagent.

**Purpose:** Verify the plan is complete, matches the spec, and has proper task decomposition.

**Dispatch after:** The complete plan is written.

```
OpenCode task tool:
  subagent_type: "review-plan"
  description: "Review plan document"
  prompt: |
    You are a plan document reviewer. Verify this plan is complete and ready for implementation.

    **Plan to review:** [PLAN_FILE_PATH]
    **Spec for reference:** [SPEC_FILE_PATH]

    ## What to Check

    | Category | What to Look For |
    |----------|------------------|
    | Completeness | TODOs, placeholders, task fields missing from the planning-structure task format |
    | Spec Alignment | Plan covers spec requirements, no major scope creep |
    | Task Decomposition | Tasks have clear boundaries; declarations match across tasks |
    | Index/Task Consistency | Every task in `plan.md` index has a `tasks/*.md` file and vice versa; index summaries match task file content |
    | Diagrams | The file tree lists exactly the files in the tasks; every new or modified function in a call flow is declared in a task |
    | Buildability | Could an engineer build this without guessing at observable behavior? Function and test bodies are left to them. |
    | Decisions | Does `Decisions beyond the spec` list every choice the tasks make that the spec does not state? |
    | Test names | Does every test name state the situation and expected outcome in the repository's domain terms with concrete values, without code identifiers, internal working terms, technique words, or change history? |

    ## Calibration

    **Only flag issues that would cause real problems during implementation.**
    An implementer building the wrong thing or getting stuck is an issue.
    Minor wording, stylistic preferences, and "nice to have" suggestions are not.
    Test names are not minor wording: implementers copy them verbatim, so a test name that breaks the repository's naming rules is an issue.

    Approve unless there are serious gaps — missing requirements from the spec,
    contradictory tasks, placeholder content, test names that break the naming rules, or tasks so vague they can't be acted on.

    ## Required Double Check

    Before returning, build a private coverage matrix:

    | Input | Plan section/task that covers it | Status |
    |-------|----------------------------------|--------|
    | Each spec requirement | Exact task/step or "missing" | Covered/Missing |
    | Each user note | Exact task/step or "missing" | Covered/Missing |
    | Each external/GitHub remark included in the prompt | Exact task/step or "missing" | Covered/Missing |

    Use the matrix to catch silent drops. Do not include the full matrix in the response unless there is a gap; report gaps as blocking issues.

    ## Output Format

    ## Plan Review

    **Status:** Approved | Issues Found

    **Issues (if any):**
    - [Task X, field]: [specific issue] - [why it matters for implementation]

    **Coverage gaps (if any):**
    - [Input source]: [requirement or remark] is not covered by the plan

    **Recommendations (advisory, do not block approval):**
    - [suggestions for improvement]
```

**Reviewer returns:** Status, Issues (if any), Recommendations
