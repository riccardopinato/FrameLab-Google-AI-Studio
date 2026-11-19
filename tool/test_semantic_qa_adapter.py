#!/usr/bin/env python3
"""Read-only adapter regression; no network or user data."""
import json
from pathlib import Path
import tempfile
import unittest

from semantic_qa_adapter import collect, verify_report, TARGETS

def sample():
    def t(locale):
        return {"locale": locale, "title": "Exposure", "summary": "Try one stop.",
                "body": "Hold ISO fixed and change shutter time."
                        if locale != "pt-BR" else "Mantenha ISO fixo e altere o obturador.",
                "status": "published", "sourceVersion": 1}
    return {
        "baseLocale": "en", "locales": ["en", *TARGETS],
        "sources": [{"id": "original", "url": None, "rightsStatus": "publishable",
                     "rightsVerification": "verified"}],
        "contents": [
            {"id": "published-one", "editorialStatus": "published",
             "canonicalLocale": "en", "version": 1, "sourceIds": ["original"],
             "translations": [t(l) for l in ("en", *TARGETS)],
             "type": "tip", "category": "exposure", "difficulty": "beginner"},
            {"id": "private-draft", "editorialStatus": "needsReview"},
        ],
    }

class FrameLabSemanticAdapterTests(unittest.TestCase):
    def inspect(self, pkg):
        with tempfile.TemporaryDirectory() as tmp:
            path = Path(tmp) / "editorial/catalog/package.json"
            path.parent.mkdir(parents=True)
            path.write_text(json.dumps(pkg), encoding="utf-8")
            return collect(Path(tmp))

    def test_six_targets_include_distinct_ptbr_and_exclude_drafts(self):
        out = self.inspect(sample())
        self.assertEqual(out["scope"]["publishedRecords"], 1)
        self.assertEqual(out["scope"]["excludedUnpublished"], 1)
        self.assertEqual(out["targetLocales"], list(TARGETS))
        self.assertNotEqual(out["records"][0]["translations"]["pt"],
                            out["records"][0]["translations"]["pt-BR"])
        self.assertEqual(out["records"][0]["protectedTerms"], ["ISO"])

    def test_missing_ptbr_fails_closed(self):
        pkg = sample()
        pkg["contents"][0]["translations"].pop()
        with self.assertRaisesRegex(ValueError, "missing/extra locale"):
            self.inspect(pkg)

    def test_stale_version_fails_closed(self):
        pkg = sample()
        pkg["contents"][0]["translations"][1]["sourceVersion"] = 0
        with self.assertRaisesRegex(ValueError, "unpublished/stale"):
            self.inspect(pkg)

    def test_missing_publication_rights_fails_closed(self):
        pkg = sample()
        pkg["sources"][0]["rightsStatus"] = "pending"
        with self.assertRaisesRegex(ValueError, "non-publishable"):
            self.inspect(pkg)

    def test_no_false_certification(self):
        report = {"adapter": "framelab_photography_editorial",
                  "recordCount": 1, "comparisonCount": 6,
                  "targetLocales": list(TARGETS), "certification": "NOT_CERTIFIED"}
        self.assertEqual(verify_report(report, 1)["comparisons"], 6)
        report["certification"] = "GOLDEN"
        with self.assertRaises(ValueError):
            verify_report(report, 1)

    def test_live_bundle_coverage(self):
        root = Path(__file__).resolve().parents[1]
        if not (root / "editorial/catalog/package.json").exists():
            self.skipTest("Synthetic fixture run without live repo")
        out = collect(root)
        self.assertGreaterEqual(out["scope"]["publishedRecords"], 30)
        self.assertEqual(out["scope"]["totalComparedLocales"], 6)
        self.assertTrue(all(set(r["translations"]) == set(TARGETS)
                            for r in out["records"]))

if __name__ == "__main__":
    unittest.main()
