---
name: review-code
description: Use when reviewing an implementation in a local diff or pull request.
argument-hint: [optional PR / scope]
disable-model-invocation: true
---

Keep review actions read-only except for an explicitly requested review-fix round that meets the handoff gates below. Use recorded verification results; do not run test suites, start applications, implement fixes, commit, publish, or draft or post GitHub replies.

Review $ARGUMENTS, or use the branch PR or local diff when no scope is given. Read `docs/agents/review-code.md` and load the project sources it lists. Record the review scope, base/head revisions where applicable, and the included local changes; a commit ID alone does not identify an uncommitted diff.

## PR feedback

Read open PR comments first using [github-pr-comments](../github-pr-comments/SKILL.md), **Read Comments** only. Review the local diff if there is no PR. If retrieval fails, name the PR and the feedback gap.

Check each PR or user claim against the reviewed code, including outdated comments. Preserve native feedback IDs; assign `U1`, `U2`, etc. to user remarks and sub-IDs to separate claims. Retain each source quote and available anchor. Link supported claims to findings, including multiple remarks about the same defect; keep unrelated claims separate unless evidence links them. Ask about unclear claims and proposed rejections in the decision batch below; retain reasons for deferred or rejected items.

## Review checks

Dispatch read-only Explore to investigate changed areas and feedback claims. Trace relevant callers, contracts, and failure paths, including unchanged code. Verify the cited code yourself before reporting findings.

Report actionable defects or evidenced violations of project rules. Cite the triggering condition and concrete consequence, or the violated rule and evidence. When code does not establish an outcome, state the verified effect and mark the remaining impact unverified. Separate optional improvements and verification gaps from confirmed defects.

- **Plan conformance.** Compare the diff with the approved scope and cite the requirement and implementation for each mismatch. Ask which scope applies if it is ambiguous. With no approved scope, mark conformance unverified and continue. If the plan or ADR itself causes a defect, surface that decision.
- **Test assertions.** Compare each changed test's name and setup with its assertions. Cite any promised behavior the assertions miss and a wrong result that would still pass. Inspect relevant existing tests for changed behavior even when no tests changed. Report missing coverage only after checking it; otherwise mark coverage unverified. An unchanged test suite is not evidence that coverage is absent.
- **Naming.** Check changed domain terms against the glossary and decisions. Flag generic names such as `ResultItem` when the declaration or use leaves the value's role unclear. Cite the term and propose a name grounded in its meaning.
- **Test layers.** Apply project testing guidance. Cite both tests when they prove the same behavior and identify the lowest suitable layer. Keep coverage that proves a distinct integration boundary or user outcome.
- **Coding guidelines.** Apply the required repository audits to whole changed declarations. Cite the rule, location, and evidence for any exception. For skills and docs, read each changed file in full and cite duplicated, conflicting, stale, or ambiguous instructions.
- **Correctness.** Check security, architecture, and observable regressions, including unintended changes outside the approved scope. Check that recorded verification results cover the reviewed changes; flag missing or stale results as evidence gaps, not proof of a defect.

For `ui-design: required`, check the feature's `ui-design.md` and `ui-integration.md` against the plan, including referenced artifacts and accepted limitations. Cite missing evidence and continue the independent checks. Require refreshed evidence for fixes that affect presentation or production mapping.

## Decisions and handoff

Assign stable finding IDs (`F1`, `F2`, etc.) and report by severity with locations, impact, linked feedback IDs, and a short proposed fix for each finding. Use the project's severity scale; otherwise use high for security, data loss, or broken core flows, medium for limited behavioral defects, and low for other evidenced rule violations. Report optional improvements and evidence gaps separately; say when there are no findings.

1. If decisions remain unresolved, report findings followed by one decision batch covering behavior or scope choices, unclear feedback, and proposed rejections. For each tradeoff, give options, a recommendation, and consequences. End with the decision questions and wait for operator alignment. Keep fix-set approval for a later turn after alignment; do not write a round while decisions remain open. Record any operator-approved deferrals outside the fix scope.
2. Once decisions are resolved or explicitly deferred outside scope, present the exact proposed fix set and ask once for outstanding approval. Treat recommendations, silence, and approval of a finding alone as insufficient approval of its fix. Honor explicit approval already given; the operator may approve the exact fix set and request a round in one response.
3. Write only when actionable fixes are explicitly approved, the operator explicitly requests a round, and the feature directory is agreed. If the operator asks for a chat-only report or there are no actionable fixes, report and stop. Otherwise ask for any missing prerequisite and stop without writing. Do not write a draft round to hold unresolved assumptions; keep those in chat.
4. Read and follow [planning-structure](../planning-structure/SKILL.md), **Review-Fix Plan Layout**, before selecting the next round under the agreed feature directory's `review-rounds/`. Inspect existing rounds; preserve them. Stop without writing on invalid numbering, a prior round missing its index or tasks directory, or an occupied next path. Include only approved executable fixes; map deferred items to their agreed reasons. Report the new plan path and stop.
