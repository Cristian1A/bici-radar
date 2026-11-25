# Agent tools

Helper scripts that agents (and people) can run. Each tool must be:

- **Self-contained**: one file, Python 3.12 standard library only, runnable with `python3 .agents/tools/<tool>.py`.
- **Non-interactive**: arguments via CLI, output to stdout (JSON preferred).
- **Safe**: no destructive side effects; if it writes files, only to a path given as an argument or to its documented output.

## Available tools

| Tool | Description | Usage |
|------|-------------|-------|
| `traceability.py` | Regenerates `docs/traceability.md` from `srs.md` and `user-stories.md`; `--check` exits 1 on coverage gaps | `python3 .agents/tools/traceability.py [--check] [--json]` |
| `gbfs_snapshot.py` | Downloads a GBFS snapshot (BiciMAD by default), optionally trimmed to a radius, as test fixtures | `python3 .agents/tools/gbfs_snapshot.py --out test/fixtures/gbfs/<name> [--lat --lon --radius]` |

## Adding a tool
1. Create `<name>.py` with `argparse` and a `main()` that returns an exit code.
2. Add its test in `tests/tools/test_<name>.py` (`unittest`, no network).
3. Document it in the table above.
