# ADR Format

ADRs live in `docs/adr/` and use sequential numbering: `0001-slug.md`, `0002-slug.md`, etc.

Create the `docs/adr/` directory lazily: only when the first ADR is needed.

## Template

```md
# {Short title of the decision}

{1-3 sentences: what's the context, what did we decide, and why.}
```

That's it. An ADR can be a single paragraph. The value is in recording *that* a decision was made and *why*, not in filling out sections.

## Optional sections

Only include these when they add genuine value. Most ADRs won't need them.

- **Status** frontmatter (`proposed | accepted`): when the decision is not yet accepted, or the index needs the status spelled out
- **Considered Options**: only when the rejected alternatives are worth remembering
- **Consequences**: only when non-obvious downstream effects need to be called out

## When a decision changes

The code says _what_ the app does, and stays the source of truth for it. An ADR adds _why_. When the code moves on from an ADR:

1. Write a new ADR for the new decision, and list the old approach in its Considered Options ("we did this, and dropped it, because...").
2. Delete the old ADR file. Git keeps it.
3. Turn the old ADR's index row into a tombstone: Status `replaced by NNNN` with a link to the new ADR, Path `deleted`.

Also delete any ADR that fails the bar below, and set its row's Status to `removed` with Path `deleted`.

## Numbering

Take the highest Number in `docs/adr/index.md` and increment by one. Tombstone rows count, so a deleted ADR's number is never reused. Never renumber existing ADRs.

## Index

`docs/adr/index.md` is the catalogue of decisions. Every ADR number has one row in it, including deleted ADRs. Create the index together with the first ADR; do not leave it empty once an ADR exists. Read the index first when looking for an existing decision, then open the linked ADR.

When an ADR is created, renamed, accepted, replaced, or removed, update its row in the same change:

| Number | Title | Status | Path |
|---|---|---|---|
| 0002 | Billing calls Ordering over synchronous HTTP | replaced by [0004](0004-billing-consumes-ordering-events-via-outbox.md) | deleted |
| 0003 | Store money as integer cents | removed | deleted |
| 0004 | Billing consumes Ordering events through an outbox | accepted | [0004-billing-consumes-ordering-events-via-outbox.md](0004-billing-consumes-ordering-events-via-outbox.md) |

- Use the file number, the heading without `#`, and the status: `proposed`, `accepted`, `replaced by NNNN`, or `removed`.
- Keep rows in number order. Path is a relative link to the ADR file, or `deleted` for a tombstone.

## When to offer an ADR

All three of these must be true:

1. **Hard to reverse**: the cost of changing your mind later is meaningful
2. **Surprising without context**: a future reader will look at the code and wonder "why on earth did they do it this way?"
3. **The result of a real trade-off**: there were genuine alternatives and you picked one for specific reasons

If a decision is easy to reverse, skip it: you'll just reverse it. If it's not surprising, nobody will wonder why. If there was no real alternative, there's nothing to record beyond "we did the obvious thing."

### What qualifies

- **Architectural shape.** "We're using a monorepo." "The write model is event-sourced, the read model is projected into Postgres."
- **Integration patterns between contexts.** "Ordering and Billing communicate via domain events, not synchronous HTTP."
- **Technology choices that carry lock-in.** Database, message bus, auth provider, deployment target. Not every library: just the ones that would take a quarter to swap out.
- **Boundary and scope decisions.** "Customer data is owned by the Customer context; other contexts reference it by ID only." The explicit no-s are as valuable as the yes-s.
- **Deliberate deviations from the obvious path.** "We're using manual SQL instead of an ORM because X." Anything where a reasonable reader would assume the opposite. These stop the next engineer from "fixing" something that was deliberate.
- **Constraints not visible in the code.** "We can't use AWS because of compliance requirements." "Response times must be under 200ms because of the partner API contract."
- **Rejected alternatives when the rejection is non-obvious.** If you considered GraphQL and picked REST for subtle reasons, record it; otherwise someone will suggest GraphQL again in six months.
