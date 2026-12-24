---
name: grill-with-docs
description: Use when a design, plan, spec, or business idea must be stress-tested against the authoritative docs the calling workflow's role doc names; sharpens terminology and, when allowed, updates glossaries and decision records inline.
---

Run the `/grilling` skill to grill the user about the artifact at hand.

## Target docs

The active role doc (under `docs/agents/`) names the authoritative docs for the
session: glossaries, decision records (ADRs), or business-context docs. In a
workflow session those docs are usually already loaded; do not re-read them.
If no role doc is loaded (standalone invocation), ask the user which docs are
authoritative before grilling. Do not guess the doc layout: the role doc is
the map.

## Doc updates

- **Engineering artifacts** (designs, plans, feature docs): also run the
  `/domain-modeling` skill, as a separate invocation. Both skills shape one
  grilling session: put each term conflict or fuzzy term into the current
  round as a question. `domain-modeling` owns the glossary and ADR formats.
- **Business ideas and other non-engineering artifacts**: run only
  `/grilling`; do not run `/domain-modeling`.
- **Owner-voice docs** (e.g. business-context docs): never edit them. The
  grilling output lands in the calling workflow's artifact (an issue, a spec, or
  the reasoned rejection).