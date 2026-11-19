#!/usr/bin/env python3
"""Deterministic numeric/technical anchor check for 38 public photo lessons.

This checks formatting-sensitive quantities across EN and six translations.
It does NOT evaluate meaning, factual correctness or human/AI approval.
No data leaves the runner and no paid model/API is invoked.
"""
from __future__ import annotations
import argparse
from collections import Counter
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
TARGETS = ("it", "es", "fr", "de", "pt", "pt-BR")
NUMBER = re.compile(r"(?<![\w])[-+]?\d+(?:[./]\d+)*")

def normalize(s: str) -> str:
    return re.sub(r"(?<=\d),(?=\d)", ".", s.translate(
        str.maketrans({"−": "-", "–": "-", "—": "-"})))

def anchors(body: str) -> set[str]:
    return set(NUMBER.findall(normalize(body)))

def analyze(package: dict) -> dict:
    if package.get("baseLocale") != "en":
        raise ValueError("Expected English canonical catalog")
    findings = []
    by_locale = Counter()
    pairs = 0
    total_checked = 0
    published = 0
    ids = set()
    for row in package["contents"]:
        if row.get("editorialStatus") != "published":
            continue
        published += 1
        rid = row["id"]
        if rid in ids:
            raise ValueError(f"Duplicate published ID: {rid}")
        ids.add(rid)
        locales = {v["locale"]: v for v in row["translations"]}
        if set(locales) != {"en", *TARGETS}:
            raise ValueError(f"Missing/duplicate published locale: {rid}")
        src = locales["en"]["body"]
        src_anchors = anchors(src)
        for locale in TARGETS:
            translated = locales[locale]["body"]
            if not translated.strip():
                raise ValueError(f"Missing translated body {rid}/{locale}")
            if locales[locale]["sourceVersion"] != row["version"]:
                raise ValueError(f"Stale translation sourceVersion {rid}/{locale}")
            pairs += 1
            total_checked += len(src_anchors)
            absent = sorted(src_anchors - anchors(translated))
            if absent:
                findings.append({
                    "id": rid, "locale": locale,
                    "code": "MISSING_NUMERIC_TECHNICAL_ANCHOR",
                    "severity": "REVIEW",
                    "sourceAnchorsMissing": absent,
                    "sourceEvidence": src[:250],
                    "targetEvidence": translated[:250],
                })
                by_locale[locale] += 1
    findings.sort(key=lambda f: (f["id"], f["locale"]))
    return {
        "schemaVersion": 1,
        "adapter": "framelab_numeric_anchor_offline",
        "sourceLocale": "en",
        "published": published,
        "comparedLocalePairs": pairs,
        "numericAnchorChecks": total_checked,
        "findingsCount": len(findings),
        "perLocale": {k: by_locale[k] for k in TARGETS},
        "semanticModelActuallyUsed": False,
        "paidAiApiCalls": 0,
        "certification": "NOT_CERTIFIED",
        "limits": ("Numeric anchors only; text equivalents, photographer intent, "
                   "safety, clarity and cross-language semantics need separate review"),
        "findings": findings,
    }

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--input", type=Path, default=ROOT/"editorial/catalog/package.json")
    p.add_argument("--output", type=Path, default=ROOT/"build/semantic_qa/technical_anchors.json")
    a = p.parse_args()
    result = analyze(json.loads(a.input.read_text(encoding="utf-8")))
    a.output.parent.mkdir(parents=True, exist_ok=True)
    a.output.write_text(json.dumps(result, ensure_ascii=False, indent=2)+"\n",
                        encoding="utf-8")
    print(json.dumps({k:v for k,v in result.items() if k!="findings"},
                     ensure_ascii=False))

if __name__ == "__main__":
    main()
