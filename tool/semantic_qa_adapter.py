#!/usr/bin/env python3
"""FrameLab public editorial -> Semantic QA v1.0.1. READ ONLY. Never read photos,
user notes or the private PDF/OCR workspace. The shared engine is not copied."""
from __future__ import annotations
import argparse
import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
SOURCE = "en"
TARGETS = ("it", "es", "fr", "de", "pt", "pt-BR")
OUTPUT = ROOT / "build/semantic_qa/framelab_input.json"

def load(path: Path) -> dict:
    return json.loads(path.read_text(encoding="utf-8"))

def text_fields(record: dict, rid: str, lang: str) -> dict:
    result = {}
    for field in ("title", "summary", "body"):
        value = record.get(field)
        if not isinstance(value, str) or not value.strip():
            raise ValueError(f"{rid}/{lang}: missing {field}")
        result[field] = value
    return result

def collect(root: Path = ROOT) -> dict:
    bundle = load(root / "editorial/catalog/package.json")
    if bundle.get("baseLocale") != SOURCE or not isinstance(bundle.get("contents"), list):
        raise ValueError("Expected English canonical FrameLab editorial package")
    if set(bundle.get("locales", ())) != {SOURCE, *TARGETS}:
        raise ValueError("Unexpected locale matrix; pt and pt-BR must remain distinct")
    sources = {s["id"]: s for s in bundle.get("sources", [])
               if isinstance(s, dict) and isinstance(s.get("id"), str)}
    rows, seen, excluded = [], set(), 0
    for item in bundle["contents"]:
        if not isinstance(item, dict):
            raise ValueError("Malformed editorial content")
        if item.get("editorialStatus") != "published":
            excluded += 1
            continue
        rid = item.get("id")
        if not isinstance(rid, str) or not rid or rid in seen:
            raise ValueError(f"Invalid/duplicate published ID: {rid}")
        seen.add(rid)
        if item.get("canonicalLocale") != SOURCE or not isinstance(item.get("version"), int):
            raise ValueError(f"{rid}: invalid canonical locale/version")
        source_ids = item.get("sourceIds")
        if not isinstance(source_ids, list) or not source_ids:
            raise ValueError(f"{rid}: missing source provenance")
        for sid in source_ids:
            src = sources.get(sid)
            if not src or src.get("rightsStatus") != "publishable" or src.get("rightsVerification") != "verified":
                raise ValueError(f"{rid}: non-publishable/unknown source {sid}")
        ts = item.get("translations")
        if not isinstance(ts, list):
            raise ValueError(f"{rid}: missing translations")
        localized = {}
        for t in ts:
            if not isinstance(t, dict) or t.get("locale") in localized:
                raise ValueError(f"{rid}: invalid or duplicate locale")
            localized[t["locale"]] = t
        if set(localized) != {SOURCE, *TARGETS}:
            raise ValueError(f"{rid}: missing/extra locale, including pt-BR")
        fields = {}
        for locale, trans in localized.items():
            if trans.get("status") != "published" or trans.get("sourceVersion") != item["version"]:
                raise ValueError(f"{rid}/{locale}: unpublished/stale translation")
            fields[locale] = text_fields(trans, rid, locale)
        urls = [sources[sid].get("url") for sid in source_ids]
        rows.append({
            "id": rid, "source": fields[SOURCE],
            "translations": {locale: fields[locale] for locale in TARGETS},
            "protectedTerms": [term for term in ("ISO", "RAW", "JPEG")
                if term.casefold() in json.dumps(fields[SOURCE], ensure_ascii=False).casefold()],
            "sourceRefs": [url for url in urls if isinstance(url, str) and url.startswith("https://")],
            "context": {"type": item.get("type"), "category": item.get("category"),
                        "difficulty": item.get("difficulty"), "contentVersion": item["version"],
                        "sourceIds": source_ids},
        })
    if not rows:
        raise ValueError("No published editorial records")
    rows.sort(key=lambda r: r["id"])
    return {
        "schemaVersion": 1, "adapter": "framelab_photography_editorial",
        "privacy": "PUBLIC_EDITORIAL", "sourceLocale": SOURCE,
        "targetLocales": list(TARGETS),
        "domainRubric": (
            "Photography technical-semantic QA: preserve exposure stops, EV, f-numbers, "
            "shutter time, ISO, focusing distance, depth of field, focal length, "
            "composition, lighting, ordered exercise steps, camera handling, "
            "negations and equipment constraints. Generic photographic advice "
            "is not equivalent to a precise original instruction. "
            "Keep European and Brazilian Portuguese terminology distinct. "
            "AI fluency is not proof of optical correctness or copyright rights."
        ),
        "records": rows,
        "scope": {"publishedRecords": len(rows), "excludedUnpublished": excluded,
                  "totalComparedLocales": len(TARGETS),
                  "scopeLimit": "Bundled public editorial only; excludes user data and private workspace."},
    }

def verify_report(report: dict, expected: int) -> dict:
    if (report.get("adapter") != "framelab_photography_editorial"
        or report.get("recordCount") != expected
        or report.get("comparisonCount") != expected * len(TARGETS)
        or report.get("targetLocales") != list(TARGETS)
        or report.get("certification") != "NOT_CERTIFIED"):
        raise ValueError("Coverage mismatch or false certification")
    return {"published": expected, "comparisons": report["comparisonCount"],
            "mode": report.get("mode"), "counts": report.get("counts"),
            "certification": "NOT_CERTIFIED"}

def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument("--output", type=Path, default=OUTPUT)
    parser.add_argument("--verify-report", type=Path)
    parser.add_argument("--expected-count", type=int)
    args = parser.parse_args()
    if args.verify_report:
        if args.expected_count is None:
            parser.error("--expected-count is required with --verify-report")
        print(json.dumps(verify_report(load(args.verify_report), args.expected_count)))
        return 0
    payload = collect()
    args.output.parent.mkdir(parents=True, exist_ok=True)
    args.output.write_text(json.dumps(payload, ensure_ascii=False, indent=2)+"\n", encoding="utf-8")
    print(json.dumps({"scope": payload["scope"], "targetLocales": TARGETS}))
    return 0

if __name__ == "__main__":
    raise SystemExit(main())
