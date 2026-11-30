# AGENTS.md

General rules for any agent (Claude Code, Codex, Copilot, etc.) working in this repository.

## Project

**BiciRadar**: an Android home-screen widget that shows bike availability at the nearest BiciMAD (Madrid public bike-sharing) stations at a glance, without opening the official app or a map. Flutter + `home_widget`, data from the open **GBFS** feed. No backend, no accounts, no maps.

Requirements live in `docs/`: start with `docs/README.md`.

## Layout

| Path | Contents |
|------|----------|
| `docs/` | Product and requirements documentation (PRD, SRS, user stories, decisions, open questions, traceability) |
| `assets/` | Visual design references exported from Figma (3 styles × 2 sizes × states) |
| `.agents/skills/` | Specialized skills (read the relevant `SKILL.md` before acting) |
| `.agents/tools/` | Helper scripts for agents (Python, standard library only) |
| `tests/tools/` | Tests for the agent tools |
| `env/` | Local Python virtual environment for the tools — **do not modify or read** |
| `lib/`, `test/` | Flutter app: `domain/`, `data/`, `l10n/` and part of `platform/` so far (see `.agents/skills/architecture/SKILL.md`) |
| `tool/` | Dart developer tools run on demand, e.g. `gbfs_smoke.dart` (live GBFS smoke test); their logic is tested in `test/tool/` |
| `android/` | Android project (application id `io.github.cristian1a.biciradar`); native widget not created yet |

## Environment

```bash
# Agent tools (Python 3.12, standard library only)
python3 .agents/tools/traceability.py --check
python3 -m unittest discover -s tests/tools

# Flutter app
flutter pub get
dart format --set-exit-if-changed . && flutter analyze && flutter test

# Live check of the BiciMAD feeds (needs Internet; never in CI)
dart run tool/gbfs_smoke.dart
```

## Rules

1. **Read the right skill** in `.agents/skills/<name>/SKILL.md` before architecture, testing or requirements tasks.
2. **Do not invent business rules.** Every behavior must trace to a requirement (`FR-*`, `NFR-*`) in `docs/srs.md`, which traces to a decision (`D-xxx`). If something is missing, add an open question (`Q-xxx`) instead of deciding silently (see the `requirements` skill).
3. Every logic change comes with its test. Run the checks above before calling something done.
4. Selection, traffic-light and formatting logic is **pure Dart with no Flutter or Android imports**, so it can be unit-tested (see the `architecture` skill).
5. Do not add dependencies without justification; declare them in `pubspec.yaml` and say why in the PR.
6. No commits, pushes or file deletions without the user's confirmation.
7. Everything versioned or published (code, UI strings keys, docs, commits, issues, PRs) is in **English**. User-facing UI text is localized in Spanish and English (`NFR-I18N-01`). Reply to the user in the language they write in.
8. Commits, branches and issues follow `CONTRIBUTING.md` (Conventional Commits, reference to an issue and to `FR-*`/`US-*`).
9. **Privacy:** the user's location never leaves the device and never appears in logs or crash reports (`NFR-PRIV-01`, `NFR-PRIV-02`).
10. **Secrets:** no API keys or credentials in the APK or the repo (`NFR-SEC-01`). The signing keystore and `key.properties` are never committed. Local secrets live in `.env` (git-ignored): never print, copy or commit its contents.

## Reference docs

- `docs/prd.md` — vision, scope, success metrics, assumptions, risks.
- `docs/srs.md` — functional and non-functional requirements, interfaces, data, widget state model.
- `docs/user-stories.md` — epics and user stories with Given/When/Then acceptance criteria.
- `docs/traceability.md` — generated matrix: requirement → epic → story → acceptance criteria → test case.
- `docs/decision-log.md` — every confirmed decision (`D-xxx`) and why.
- `docs/open-questions.md` — open and resolved questions (`Q-xxx`).
- `docs/technical-findings.md` — verified facts vs. assumptions about GBFS, Android widgets, routing APIs (`TF-xxx`).
- `docs/design-brief-figma.md` — brief for the missing design states.
