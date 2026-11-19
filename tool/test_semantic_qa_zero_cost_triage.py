#!/usr/bin/env python3
"""Fail-closed zero-cost FrameLab editorial regression tests."""
import json
from pathlib import Path
import unittest
from semantic_qa_zero_cost_triage import scan, LANGUAGE_MARKERS

def fixture(body: str):
    locales = [{"locale": "en", "body": "Set shutter at 1/125 s and measure ISO."}]
    locales += [{"locale": l, "body": body if l == "it" else "Complete instruction translated."}
                for l in LANGUAGE_MARKERS]
    return {"baseLocale": "en", "contents": [
        {"id": "photo-a", "version": 1, "editorialStatus": "published",
         "translations": locales},
        {"id": "photo-private", "editorialStatus": "needsReview", "translations": []},
    ]}

class TriageTests(unittest.TestCase):
    def test_detects_lost_action_and_does_not_certify(self):
        data = fixture("Segui la procedura descritta nel contenuto canonico.")
        out = scan(data)
        self.assertEqual(out["findingsCount"], 1)
        self.assertEqual(out["affectedRecordCount"], 1)
        self.assertEqual(out["perLocale"]["it"], 1)
        self.assertEqual(out["findings"][0]["id"], "photo-a")
        self.assertEqual(out["certification"], "NOT_CERTIFIED")
        self.assertFalse(out["semanticModelActuallyUsed"])
        self.assertEqual(out["costlyProviderCalls"], 0)

    def test_full_specific_translation_not_flagged(self):
        data = fixture("Imposta 1/125 s e controlla l'ISO.")
        self.assertEqual(scan(data)["findingsCount"], 0)
        # Absence of findings still does NOT certify meaning equivalence.
        self.assertEqual(scan(data)["certification"], "NOT_CERTIFIED")

    def test_missing_translation_fails_closed(self):
        data = fixture("Procedure described in the canonical content.")
        data["contents"][0]["translations"].pop()
        with self.assertRaisesRegex(ValueError, "Missing target body"):
            scan(data)

    def test_live_published_catalog_remains_inspectable(self):
        catalog = Path(__file__).resolve().parents[1] / "editorial/catalog/package.json"
        data = json.loads(catalog.read_text(encoding="utf-8"))
        result = scan(data)
        self.assertGreater(result["publishedRecords"], 0)
        self.assertEqual(result["findingsCount"],
                         sum(result["perLocale"].values()))
        self.assertEqual(len(result["findings"]),
                         len({(f["id"], f["locale"]) for f in result["findings"]}))
        self.assertEqual(result["costlyProviderCalls"], 0)

    def test_a1_exposure_instructions_do_not_contradict_their_own_goals(self):
        root = Path(__file__).resolve().parents[1]
        catalog = json.loads((root / "editorial/catalog/package.json").read_text(
            encoding="utf-8"))
        self.assertGreaterEqual(catalog["packageVersion"], 4)
        items = {x["id"]: x for x in catalog["contents"]}
        lock = items["editorial-exposure-lock-repeatable-comparison"]
        panorama = items["editorial-exposure-manual-panorama-consistency"]
        for record in (lock, panorama):
            self.assertEqual(record["version"], 2)
            self.assertEqual({x["locale"] for x in record["translations"]},
                             {"en", "it", "es", "fr", "de", "pt", "pt-BR"})
            self.assertTrue(all(x["sourceVersion"] == 2 and
                                x["method"] == "machineReviewed"
                                for x in record["translations"]))
        for t in lock["translations"]:
            body = t["body"]
            self.assertIn("AE-L", body)
            for stale in ("fixed subject and composition", "inquadratura fissi",
                          "encuadre fijos", "cadrage fixes",
                          "festem Motiv und Bildausschnitt",
                          "enquadramento fixos"):
                self.assertNotIn(stale.casefold(), body.casefold())
        overlap = {"en": "overlapping", "it": "sovrapposti",
                   "es": "solapadas", "fr": "se chevauchent",
                   "de": "überlappende", "pt": "sobrepostas",
                   "pt-BR": "sobrepostas"}
        for t in panorama["translations"]:
            self.assertIn(overlap[t["locale"]].casefold(), t["body"].casefold())

if __name__ == "__main__":
    unittest.main()
