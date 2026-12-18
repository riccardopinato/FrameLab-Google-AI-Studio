#!/usr/bin/env python3
"""Inventory FrameLab's real QA APK output; never promote Play/rights gates."""

import argparse
import hashlib
import json
from pathlib import Path
import re
import zipfile

PACKAGE = "com.framelab.framelab"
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
    sha = re.search(r"certificate SHA-256 digest: ([0-9a-f]{64})", signer, re.I)
    if not sha or not re.search(r"certificate DN: .*CN=Android Debug(?:,|$)", signer, re.M):
        raise ValueError("APK is not signed with the expected disposable Android debug identity")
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
        "certificateSha256": sha[1].lower(),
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
