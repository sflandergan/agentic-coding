# Upstream: mattpocock/skills

Source: https://github.com/mattpocock/skills

## Forked skills

| Fork | Upstream path | Base commit |
|---|---|---|
| `skills/domain-modeling` | `skills/engineering/domain-modeling` | 6634aff3416b6cd9cc6ac825ab68349096ff35eb |
| `skills/grilling` | `skills/productivity/grilling` | 6634aff3416b6cd9cc6ac825ab68349096ff35eb |
| `skills/grill-with-docs` | `skills/engineering/grill-with-docs` | 6634aff3416b6cd9cc6ac825ab68349096ff35eb |

## Standing decisions

| ID | Topic | Decision | Reason |
|---|---|---|---|
| S1 | Glossary file names and location | Reject. Keep `CONTEXT-MAP.md` and `docs/contexts/<context>/CONTEXT.md`; translate upstream `GLOSSARY*` wording to ours | Renaming breaks every installed target repo |
| S2 | ADR index | Keep `docs/adr/index.md`; every ADR change updates its row in the same commit | Agents find decisions through the index |
| S3 | Wording and punctuation-only changes | Take | No behavior change, keeps diffs small |
| S4 | Harness metadata (`agents/openai.yaml`) | Take | Codex display metadata |
| S5 | grill-with-docs wrapper rules | Keep ours: role doc names target docs; business artifacts use grilling only; owner-voice docs are never edited | Workflow integration specific to this toolkit |
| S6 | ADR tombstones and numbering | Deleted ADRs keep an index row (`replaced by NNNN` or `removed`, Path `deleted`); next number = highest index number + 1; reject any upstream rule that renumbers or scans files for numbering | Stable ADR IDs; deleted numbers are never reused |
| S7 | Cross-skill invocation phrasing | Reject "call the Skill tool with" phrasing; keep `/name` references, one per skill to invoke | `/name` works in every supported harness and matches the rest of the toolkit; "Skill tool" is a Claude Code tool name |
| S8 | grilling round format | Keep ours: ask each round through the `question` / `AskUserQuestion` tool, recommended option first; upstream markdown round format only as the no-tool fallback | Agents given only the markdown format list questions as text instead of using the question tool |

## Sync log

### 2026-12-19: `272f99b..6634aff`

- **domain-modeling:** Taken 697d4ce, e12e7ec, 54bc6b6, 3216582. Logged acb2bcf, de544d8 (change and its revert).
- **grilling:** Taken e5932a7, 170ad48, 697d4ce, a4b2009, 294a2c9, 32af39b, 5626acd, 1495d01, bfdaef8, 86cba45, 85f83d3, 95249b0, 7739eae, 72188b2, 1fffdf0.
- **grill-with-docs:** none taken.

| Upstream commit | Skill | Summary | Outcome | Reason |
|---|---|---|---|---|
| bd8e81b | domain-modeling | Trigger on glossary and ADR writes | Adapted | S1: `CONTEXT.md` / `CONTEXT-MAP.md` names |
| d80fa0f | domain-modeling | Rename `CONTEXT*` to `GLOSSARY*` | Rejected | S1 |
| 2b7ab8c | domain-modeling | Bold related glossary terms inside definitions | Adapted | Operator: take it; rule and placeholder added to `CONTEXT-FORMAT.md` |
| 8755a4c | domain-modeling | New ADR plus delete the old one when the code moves on; drop Status lifecycle values | Adapted | Operator: take it; S2, S6: tombstone index rows, Status `proposed`/`accepted`, numbering from the index |
| 64dedfb | domain-modeling | Link to Fowler's bounded context page | Adapted | Operator: take it; file tree rewritten to the `docs/contexts/` layout (S1) |
| 697d4ce | grill-with-docs | Add `agents/openai.yaml` | Adapted | Operator: grill-with-docs stays model-invocable; `interface` kept, `policy` block dropped |
| d28dfdc | grill-with-docs | Explicit Skill-tool invocation phrasing | Rejected | S7 |
| fcf0071 | grill-with-docs | Skill-tool phrasing `with "name"` | Rejected | S7 |
| 447ca70 | grill-with-docs | Multiple Skill-tool calls, not one call with two names | Adapted | S5, S7: two separate `/name` invocations, `/domain-modeling` only for engineering artifacts |
