"""Tests for .agents/tools/traceability.py."""

import importlib.util
import sys
import tempfile
import unittest
from pathlib import Path

TOOL = Path(__file__).resolve().parents[2] / ".agents" / "tools" / "traceability.py"
spec = importlib.util.spec_from_file_location("traceability", TOOL)
traceability = importlib.util.module_from_spec(spec)
sys.modules[spec.name] = traceability
spec.loader.exec_module(traceability)

SRS = """
| ID | Requirement | Origin | Prio |
|---|---|---|---|
| FR-SEL-01 | The system discards stations out of service. | D-010 | M |
| FR-SEL-02 | The system computes distances. | D-021 | M |
| NFR-PRIV-01 | Location is never sent. | D-002 | M |
"""

STORIES = """
# User stories

### US-01 · See the nearest station
- **Epic:** EP-02 · **Priority:** Must · **Value:** High
- **Acceptance criteria:**
  - **AC-01.1** — Given …, when …, then ….
  - **AC-01.2** — Given …, when …, then ….
- **Requirements:** FR-SEL-01, FR-SEL-02

### US-02 · Story with problems
- **Epic:** EP-06 · **Priority:** Should · **Value:** Low
- **Requirements:** FR-XXX-99
"""


class ParseTest(unittest.TestCase):
    def test_requirements_in_order_without_duplicates(self):
        self.assertEqual(
            traceability.parse_requirements(SRS + "| FR-SEL-01 | dup | D-1 | M |\n"),
            ["FR-SEL-01", "FR-SEL-02", "NFR-PRIV-01"],
        )

    def test_stories_are_parsed(self):
        stories = traceability.parse_stories(STORIES)
        self.assertEqual([s.id for s in stories], ["US-01", "US-02"])
        self.assertEqual(stories[0].epic, "EP-02")
        self.assertEqual(stories[0].criteria, ["AC-01.1", "AC-01.2"])
        self.assertEqual(stories[0].requirements, ["FR-SEL-01", "FR-SEL-02"])


class MalformedTest(unittest.TestCase):
    def test_id_cell_with_extra_text_is_reported(self):
        srs = SRS + "| NFR-BAT-02, D-039 | Battery | No work without widgets. | D-039 | M |\n"
        self.assertEqual(traceability.malformed_rows(srs), ["NFR-BAT-02, D-039"])
        self.assertNotIn("NFR-BAT-02", traceability.parse_requirements(srs))

    def test_valid_rows_are_not_reported(self):
        self.assertEqual(traceability.malformed_rows(SRS), [])


class GapsTest(unittest.TestCase):
    def test_all_gap_kinds_are_detected(self):
        gaps = traceability.find_gaps(
            traceability.parse_requirements(SRS), traceability.parse_stories(STORIES)
        )
        self.assertEqual(gaps["requirements_without_story"], ["NFR-PRIV-01"])
        self.assertEqual(gaps["stories_without_criteria"], ["US-02"])
        self.assertEqual(gaps["unknown_requirement_refs"], ["FR-XXX-99"])
        self.assertEqual(gaps["stories_without_requirements"], [])

    def test_empty_documents_have_no_gaps(self):
        gaps = traceability.find_gaps([], [])
        self.assertFalse(any(gaps.values()))


class MainTest(unittest.TestCase):
    def test_check_exits_1_on_gaps_and_writes_nothing(self):
        with tempfile.TemporaryDirectory() as tmp:
            docs = Path(tmp)
            (docs / "srs.md").write_text(SRS, encoding="utf-8")
            (docs / "user-stories.md").write_text(STORIES, encoding="utf-8")
            self.assertEqual(traceability.main(["--docs", str(docs), "--check"]), 1)
            self.assertFalse((docs / "traceability.md").exists())

    def test_write_renders_matrix_with_test_cases(self):
        with tempfile.TemporaryDirectory() as tmp:
            docs = Path(tmp)
            (docs / "srs.md").write_text(SRS, encoding="utf-8")
            (docs / "user-stories.md").write_text(STORIES, encoding="utf-8")
            traceability.main(["--docs", str(docs)])
            out = (docs / "traceability.md").read_text(encoding="utf-8")
            self.assertIn("| FR-SEL-01 | EP-02 | US-01 | AC-01.1, AC-01.2 | TC-01.1, TC-01.2 |", out)
            self.assertIn("NFR-PRIV-01", out)


if __name__ == "__main__":
    unittest.main()
