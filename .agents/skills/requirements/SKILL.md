---
name: requirements
description: Keep BiciRadar's requirements documentation consistent — decisions, open questions, SRS requirements, user stories and the traceability matrix. Use it when a requirement, decision or story changes, when a question gets answered, when code needs a rule the docs do not have, or before opening an issue for a story.
---

# Requirements

The docs in `docs/` are the source of truth for behavior. Code implements them; it does not invent them.

## The chain

```
D-xxx (decision-log.md)  →  FR-*/NFR-* (srs.md)  →  US-xx + AC-xx.y (user-stories.md)  →  TC-xx.y (tests)
         ↑
Q-xxx (open-questions.md) when something is not decided yet
TF-xxx (technical-findings.md) for verified facts vs. assumptions
```

## Rules

1. **Never decide silently.** If code needs a rule that no `FR-*` covers, add a `Q-xxx` row (status `Open`) and ask the user. Do not pick a value and move on.
2. **Proposals are marked.** A rule suggested by an agent but not confirmed is written with `[P]` and a `Q-xxx` reference. It becomes a requirement only when the user confirms it, through a new `D-xxx`.
3. **Decisions are append-only.** To change one, add a new `D-xxx` and set the old one to `Superseded by D-yyy`. Never rewrite history.
4. **Facts carry their status.** In `technical-findings.md`, each finding is `Verified (date)` or `Assumption`. Do not turn an assumption into a requirement without verifying it.
5. **Requirements are atomic and testable.** One behavior per `FR-*`, with a measurable condition. No "fast", "user-friendly" or "should work well".
6. **IDs are stable.** Never reuse or renumber an ID; retire it instead (`~~FR-XXX-NN~~ Retired, see D-xxx`).

## When a question is answered

1. Add `D-xxx` to `decision-log.md` (date, decision, reason/implications, `Confirmed`).
2. Mark the `Q-xxx` as `Resolved → D-xxx`.
3. Update or add the `FR-*`/`NFR-*` in `srs.md`, citing the `D-xxx` as origin.
4. Update the user stories and acceptance criteria that depend on it.
5. Regenerate and check traceability:
   ```bash
   python3 .agents/tools/traceability.py            # rewrites docs/traceability.md
   python3 .agents/tools/traceability.py --check    # exit 1 if there are gaps
   ```

## When opening an issue for a story

Use the *Feature* template: story ID (`US-xx`), requirement IDs, and the story's acceptance criteria as a checklist. One issue per story; split a story if it does not fit in one PR.

## Formats

- **Requirement row** (`srs.md`): `| FR-AREA-NN | The system … | D-xxx | M/S |`
- **Story** (`user-stories.md`): heading `### US-xx · Title`, then Epic/Priority/Value, *As a / I want / So that*, `AC-xx.y` in Given/When/Then, Dependencies, `**Requirements:**` list. The traceability tool parses these lines: keep their format.
