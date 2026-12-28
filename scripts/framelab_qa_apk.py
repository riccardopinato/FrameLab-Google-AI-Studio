#!/usr/bin/env python3
"""Inventory FrameLab's real QA APK output; never promote Play/rights gates."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import zipfile

PACKAGE = "com.riccardopinato.framelab"
LOCAL_PERMISSION = PACKAGE + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
APK_PROFILE = "QA_RELEASE_MODE_DISPOSABLE_DEBUG_SIGNING"


def verify(apk: Path, badging: str, permissions: str, signer: str, version: str) -> dict:
    match = re.search(
        r"^package: name='([^']+)' versionCode='(\d+)' versionName='([^']+)'",
        badging,
        re.M,
    )
    sdk = re.search(r"^targetSdkVersion:'(\d+)'", badging, re.M)
    name, code = version.split("+", 1)
    if not match or match.groups() != (PACKAGE, code, name) or not sdk or int(sdk[1]) < 36:
        raise ValueError("Unexpected APK package, version or target SDK")
    if "application-debuggable" in badging:
        raise ValueError("Expected release-mode APK for QA")
    requested = set(re.findall(r"^uses-permission(?:-sdk-\d+)?: name='([^']+)'", permissions, re.M))
    requested |= set(re.findall(r"^uses-permission(?:-sdk-\d+)?: name='([^']+)'", badging, re.M))
    if requested - {LOCAL_PERMISSION}:
        raise ValueError(f"Unreviewed merged APK permissions: {sorted(requested)}")
    # apksigner already verified the APK in CI. Parse its receipt fail-closed.
    # Known current scheme-prefixed and legacy numbered single-signer formats.
    label = r"(Signer #1|V(?:1|2|3|3\.1|3\.2|4) Signer:)"
    critical = re.compile(r"certificate\s*(?:DN\b|SHA\s*-\s*256\s*digest\b)", re.I)
    count_marker = re.compile(r"number\s*of\s*signers\b", re.I)
    dn_by_signer = {}
    digest_by_signer = {}
    counts = []
    verifies = []
    expected_dn = {"C": "US", "O": "Android", "CN": "Android Debug"}
    error = "APK is not signed with the expected single disposable Android debug identity"

    for line in signer.splitlines():
        if re.search(r"does\s+not\s+verify", line, re.I):
            raise ValueError(error)
        if line.strip().lower() == "verifies":
            verifies.append(line)
        if count_marker.search(line):
            match_count = re.fullmatch(r"Number of signers: (\d+)", line)
            if not match_count:
                raise ValueError(error)
            counts.append(match_count[1])
        if not critical.search(line):
            continue
        match_dn = re.fullmatch(label + r" certificate DN: (.+)", line)
        match_digest = re.fullmatch(label + r" certificate SHA-256 digest: ([0-9a-fA-F]{64})", line)
        if match_dn:
            signer_label, dn = match_dn.groups()
            parts = [part.strip().partition("=") for part in dn.split(",")]
            if (
                signer_label in dn_by_signer
                or len(parts) != len(expected_dn)
                or any(sep != "=" for _, sep, _ in parts)
                or {key: value for key, _, value in parts} != expected_dn
            ):
                raise ValueError(error)
            dn_by_signer[signer_label] = dn
        elif match_digest:
            signer_label, digest = match_digest.groups()
            if signer_label in digest_by_signer:
                raise ValueError(error)
            digest_by_signer[signer_label] = digest.lower()
        else:
            raise ValueError(error)

    if (
        verifies != ["Verifies"]
        or counts != ["1"]
        or not dn_by_signer
        or set(dn_by_signer) != set(digest_by_signer)
        or len(set(digest_by_signer.values())) != 1
        or ("Signer #1" in dn_by_signer and len(dn_by_signer) != 1)
    ):
        raise ValueError(error)
    certificate_sha256 = next(iter(digest_by_signer.values()))
    with zipfile.ZipFile(apk) as bundle:
        so = sorted(p for p in bundle.namelist() if p.startswith("lib/") and p.endswith(".so"))
        if not any(p.startswith("lib/arm64-v8a/") for p in so):
            raise ValueError("No ARM64 native libraries in APK")
        # ELF load-segment alignment was computed by the same run with GNU
        # readelf. The ZIP file list itself is evidence, not 16 KiB approval.
    with apk.open("rb") as stream:
        digest = hashlib.file_digest(stream, "sha256").hexdigest()
    return {
        "authority": APK_PROFILE,
        "package": PACKAGE,
        "versionName": name,
        "versionCode": int(code),
        "targetSdk": int(sdk[1]),
        "minSdk": int(m[1]) if (m := re.search(r"^sdkVersion:'(\d+)'", badging, re.M)) else None,
        "apkSha256": digest,
        "apkBytes": apk.stat().st_size,
        "certificateSha256": certificate_sha256,
        "requestedPermissions": sorted(requested),
        "nativeLibraries": so,
        "releaseAuthorization": False,
        "physicalQa": "NOT_VERIFIED",
        "playDataSafety": "NOT_VERIFIED",
    }


if __name__ == "__main__":
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument("apk", type=Path)
    cli.add_argument("evidence", type=Path)
    cli.add_argument("source_sha")
    cli.add_argument("tree_sha")
    a = cli.parse_args()
    version = re.search(r"^version:\s+(\S+)", Path("pubspec.yaml").read_text(), re.M)[1]
    result = verify(a.apk, *[(a.evidence / f).read_text() for f in (
        "aapt-badging.txt", "aapt-permissions.txt", "apksigner.txt")], version)
    result.update(sourceSha=a.source_sha, treeSha=a.tree_sha)
    report = json.dumps(result, indent=2, sort_keys=True) + "\n"
    (a.evidence / "identity.json").write_text(report)
    print(report, end="")
