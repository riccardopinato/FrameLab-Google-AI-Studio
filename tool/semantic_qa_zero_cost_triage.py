#!/usr/bin/env python3
"""Zero-cost FrameLab semantic triage (never certifies translation fidelity).

Flags *demonstrable* loss of stand-alone procedural content: translations that
tell readers to follow the 'canonical content' without supplying that content.
The English version is the canonical source. This never accesses user data,
images or private OCR/PDF workspace and never invokes an AI provider.
"""
from __future__ import annotations

import argparse
from collections import Counter
import hashlib
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
LANGUAGE_MARKERS = {
    "it": "Segui la procedura descritta nel contenuto canonico",
    "es": "Sigue el procedimiento del contenido canónico",
    "fr": "Suivez la procédure du contenu canonique",
    "de": "Folge dem beschriebenen Ablauf",
    "pt": "Segue o procedimento do conteúdo canónico",
    "pt-BR": "Siga o procedimento do conteúdo canônico",
}

def scan(package: dict) -> dict:
    if package.get("baseLocale") != "en":
        raise ValueError("FrameLab canonical locale must be en")
    findings = []
    ids = set()
    rows = 0
    for item in package.get("contents", []):
        if item.get("editorialStatus") != "published":
            continue
        rows += 1
        rid = item["id"]
        if rid in ids:
            raise ValueError("Duplicate content ID")
        ids.add(rid)
        texts = {t["locale"]: t for t in item["translations"]}
        source = texts.get("en", {}).get("body", "")
        if not source:
            raise ValueError(f"Missing English canonical body: {rid}")
        for locale, marker in LANGUAGE_MARKERS.items():
            target = texts.get(locale, {}).get("body", "")
            if not target:
                raise ValueError(f"Missing target body: {rid}/{locale}")
            if marker.casefold() in target.casefold():
                findings.append({
                    "id": rid, "locale": locale, "code": "UNRESOLVED_CANONICAL_PROCEDURE_REFERENCE",
                    "severity": "HOLD_EDITORIAL_REVIEW",
                    "sourceEvidence": source[:240],
                    "targetEvidence": marker,
                    "explanation": ("Target replaces independently usable instructions "
                                    "with a reference to canonical text unavailable in that locale. "
                                    "Compare all steps with the source and prepare a faithful translation."),
                    "sourceVersion": item["version"],
                })
    findings.sort(key=lambda f: (f["id"], f["locale"]))
    histogram = Counter(f["locale"] for f in findings)
    return {
        "schemaVersion": 1,
        "adapter": "framelab_semantic_zero_cost_triage",
        "reviewType": "DETERMINISTIC_EDITORIAL_TRIAGE",
        "semanticModelActuallyUsed": False,
        "costlyProviderCalls": 0,
        "certification": "NOT_CERTIFIED",
        "publishedRecords": rows,
        "findingsCount": len(findings),
        "affectedRecordCount": len({f["id"] for f in findings}),
        "perLocale": {k: histogram[k] for k in LANGUAGE_MARKERS},
        "findings": findings,
    }

def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--input", type=Path,
                        default=ROOT / "editorial/catalog/package.json")
    parser.add_argument("--output", type=Path,
                        default=ROOT / "build/semantic_qa/zero_cost_triage.json")
    args = parser.parse_args()
    data = json.loads(args.input.read_text(encoding="utf-8"))
    result = scan(data)
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(result, ensure_ascii=False, indent=2) + "\n",
                           encoding="utf-8")
    print(json.dumps({k: v for k, v in result.items() if k != "findings"},
                     ensure_ascii=False))

if __name__ == "__main__":
    main()
