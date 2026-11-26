# Contributing

The repository is written in **English**: code, docs, commits, issues and PRs.
User-facing UI text is localized in Spanish and English (`NFR-I18N-01`).

## Commits — Conventional Commits

```
<type>(<scope>): <imperative summary, ≤ 72 characters, no trailing period>

<optional body: WHAT changes and WHY, not how. Lines ≤ 72.>

Refs: #<issue>   |   Closes: #<issue>
Req: FR-SEL-01, US-07
```

**Types**

| Type | Use |
|------|-----|
| `feat` | New feature |
| `fix` | Bug fix |
| `docs` | Documentation only |
| `test` | Add or fix tests |
| `refactor` | Code change without behavior change |
| `perf` | Performance improvement |
| `build` | Dependencies, Gradle, packaging |
| `ci` | Continuous integration |
| `chore` | Maintenance (config, .gitignore…) |

**Scopes** (layers and areas): `domain`, `data`, `location`, `refresh`, `widget`, `config`, `app`, `l10n`, `android`, `tools`, `docs`, `design`.

**Examples**
```
feat(domain): select nearest in-service stations within the radius

Filters out-of-service stations, sorts by geodesic distance and keeps
up to N per widget size.

Closes: #7
Req: FR-SEL-01, FR-SEL-03, FR-SEL-05, US-06
```
```
docs(srs): confirm relative age format

Refs: #12
Req: D-035
```

- One commit = one logical change. Tests go in the same commit as the code.
- A breaking change is marked with `!` (`feat(data)!: …`) and a `BREAKING CHANGE: …` footer.
- Local template: `git config commit.template .gitmessage`.

## Branches

`<type>/<issue>-<slug>` → `feat/7-station-selection`, `fix/12-stale-indicator`.
`main` is always stable; changes land through Pull Requests.

## Issues

Opened with the templates in `.github/ISSUE_TEMPLATE/`:

- **Title**: `[<scope>] <short description>` → `[domain] Traffic light for bike availability`
- **Feature**: one per user story — story ID (`US-xx`), requirement IDs, acceptance criteria as a checklist, technical notes.
- **Bug**: steps to reproduce, expected vs. actual, device/Android version/launcher, logs (never with location data).
- **Task**: work that is not a user story (docs, design, tooling, maintenance) — type, priority, description, a "done when" checklist and related IDs.

**Labels**

| Group | Labels |
|-------|--------|
| Type | `type:feature`, `type:bug`, `type:docs`, `type:chore`, `type:design` |
| Priority | `prio:must`, `prio:should`, `prio:later` |
| Area | `area:domain`, `area:data`, `area:widget`, `area:location`, `area:refresh`, `area:config`, `area:app`, `area:docs` |
| Status | `status:blocked`, `good first issue` |

Milestones: `v0.1 (MVP)`, then later releases.

## Requirements changes

Behavior comes from `docs/`. If a change needs a rule that is not there, open a
question in `docs/open-questions.md` instead of deciding in code. See
`.agents/skills/requirements/SKILL.md`.

## Before opening a PR

```bash
python3 -m unittest discover -s tests/tools
python3 .agents/tools/traceability.py --check
# once the Flutter app exists:
dart format --set-exit-if-changed . && flutter analyze && flutter test
```
