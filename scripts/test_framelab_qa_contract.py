"""Source-only safeguards for the new Step 8C evidence and Store drafts."""
from pathlib import Path
import tempfile
import unittest
import re
import xml.etree.ElementTree as ET
from zipfile import ZipFile

from framelab_qa_apk import APK_PROFILE, LOCAL_PERMISSION, PACKAGE as VERIFIED_PACKAGE, verify

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "com.riccardopinato.framelab"
LEGACY_PACKAGE = "com.framelab.framelab"
GOOD = f"package: name='{PACKAGE}' versionCode='1' versionName='0.1.0'\ntargetSdkVersion:'36'\nsdkVersion:'24'\n"
SIGN = ("Verifies\nNumber of signers: 1\n"
        "V2 Signer: certificate DN: C=US, O=Android, CN=Android Debug\n"
        "V2 Signer: certificate SHA-256 digest: " + ("f" * 64))


class FrameLabQaContract(unittest.TestCase):
    def setUp(self):
        tmp = tempfile.TemporaryDirectory()
        self.addCleanup(tmp.cleanup)
        self.apk = Path(tmp.name) / "app.apk"
        with ZipFile(self.apk, "w") as archive:
            archive.writestr("lib/arm64-v8a/libsynthetic.so", b"fixture, not an APK")

    def test_release_qa_identity_without_store_claim(self):
        result = verify(self.apk, GOOD, f"uses-permission: name='{LOCAL_PERMISSION}'", SIGN, "0.1.0+1")
        self.assertEqual(APK_PROFILE, result["authority"])
        self.assertEqual(PACKAGE, result["package"])
        self.assertFalse(result["releaseAuthorization"])
        self.assertEqual(36, result["targetSdk"])
        self.assertEqual([LOCAL_PERMISSION], result["requestedPermissions"])

    def test_side_effects_and_identity_fail_closed(self):
        for bad in [GOOD.replace(PACKAGE, LEGACY_PACKAGE), GOOD.replace("36", "35"),
                    GOOD + "application-debuggable\n",
                    GOOD.replace("versionCode='1'", "versionCode='2'")]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                verify(self.apk, bad, "", SIGN, "0.1.0+1")
        with self.assertRaises(ValueError):
            verify(self.apk, GOOD, "uses-permission-sdk-23: name='android.permission.INTERNET'", SIGN, "0.1.0+1")
        with self.assertRaises(ValueError):
            verify(self.apk, GOOD, "", SIGN.replace("Android Debug", "Private Key"), "0.1.0+1")

    def test_new_commercial_identity_does_not_accept_legacy_or_separate_qa(self):
        for old_package in [LEGACY_PACKAGE, *(LEGACY_PACKAGE + suffix for suffix in (
            ".qa", ".qa2", ".qa3", ".qa4", ".qa5"
        ))]:
            with self.subTest(old_package=old_package), self.assertRaises(ValueError):
                verify(self.apk, GOOD.replace(PACKAGE, old_package), "", SIGN, "0.1.0+1")
            with self.subTest(old_permission=old_package), self.assertRaises(ValueError):
                verify(self.apk, GOOD, f"uses-permission: name='{old_package}.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'", SIGN, "0.1.0+1")

    def test_source_application_id_namespace_and_authority_contract(self):
        gradle = (ROOT / "android/app/build.gradle.kts").read_text()
        self.assertEqual([PACKAGE], re.findall(r'(?m)^\s*applicationId\s*=\s*"([^"]+)"', gradle))
        self.assertEqual([LEGACY_PACKAGE], re.findall(r'(?m)^\s*namespace\s*=\s*"([^"]+)"', gradle))
        self.assertEqual(PACKAGE, VERIFIED_PACKAGE)
        self.assertEqual(PACKAGE + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION", LOCAL_PERMISSION)
        root = ET.parse(ROOT / "android/app/src/main/AndroidManifest.xml").getroot()
        android = "{http://schemas.android.com/apk/res/android}"
        self.assertNotIn("package", root.attrib)
        launchers = [activity for activity in root.findall("./application/activity")
                     if activity.find("intent-filter/action[@"+android+"name='android.intent.action.MAIN']") is not None]
        self.assertEqual(1, len(launchers))
        self.assertEqual(LEGACY_PACKAGE + ".MainActivity", launchers[0].get(android + "name"))
        for provider in root.findall("./application/provider"):
            # Any future authority must follow the actual applicationId, not the Kotlin namespace.
            self.assertTrue(provider.get(android + "authorities", "").startswith("${applicationId}."))
        for permission in root.findall("./permission") + root.findall("./uses-permission"):
            self.assertFalse(permission.get(android + "name", "").startswith(LEGACY_PACKAGE + "."))

    def test_signer_receipt_rejects_mismatched_labels_and_multiple_identities(self):
        combined = (
            SIGN.replace("Number of signers: 1", "Number of signers: 2")
            + "\nV2 Signer #2: certificate DN: CN=Other Key\n"
            + "V2 Signer #2: certificate SHA-256 digest: " + ("a" * 64)
        )
        invalid = (
            SIGN.replace("Verifies\n", ""),
            SIGN.replace("Number of signers: 1\n", ""),
            combined,
            SIGN.replace("V2 Signer: certificate SHA-256", "V3 Signer: certificate SHA-256"),
            SIGN.replace("CN=Android Debug", "NotCN=Android Debug"),
            SIGN + "\nV2 Signer: certificate SHA-256 digest: " + ("a" * 64),
            SIGN + "\nV2 Signer: certificate SHA-256 digest: malformed",
            SIGN + "\nNumber of signers: unknown",
            SIGN + "\nV2 Signer:certificate DN: CN=Android Debug",
            SIGN + "\nV2 Signer: certificate SHA-256 digest:" + ("f" * 64),
            SIGN + "\nNumber of signers:1",
            SIGN + "\nDOES NOT VERIFY",
            SIGN + "\nVerifies",
            SIGN.replace("V2 Signer:", "Arbitrary:"),
            SIGN.replace("V2 Signer:", "Signer #2"),
            SIGN.replace("V2 Signer:", "Source Stamp Signer:"),
            SIGN.replace("C=US, O=Android, CN=Android Debug", "CN=Android Debug, C=US, O=Android, CN=Android Debug"),
            SIGN.replace("C=US, O=Android, CN=Android Debug", r"O=Foo\,CN=Android Debug,C=US"),
            SIGN + "\nV3 Signer: certificate DN: CN=Android Debug, O=Android, C=US\n"
            + "V3 Signer: certificate SHA-256 digest: " + ("a" * 64),
        )
        for receipt in invalid:
            with self.subTest(receipt=receipt), self.assertRaises(ValueError):
                verify(self.apk, GOOD, "", receipt, "0.1.0+1")

    def test_legacy_numbered_single_signer_is_accepted(self):
        legacy = SIGN.replace("V2 Signer:", "Signer #1")
        self.assertEqual("f" * 64, verify(self.apk, GOOD, "", legacy, "0.1.0+1")["certificateSha256"])

    def test_same_certificate_across_schemes_is_not_multiple_identities(self):
        alternate = (
            SIGN + "\nV3 Signer: certificate DN: CN=Android Debug, O=Android, C=US\n"
            + "V3 Signer: certificate SHA-256 digest: " + ("f" * 64)
        )
        self.assertEqual("f" * 64, verify(self.apk, GOOD, "", alternate, "0.1.0+1")["certificateSha256"])

    def test_production_storage_probe_is_opt_in_and_emulator_scoped(self):
        runner = (ROOT / "scripts/run_step_8c_android_qa.sh").read_text()
        journey = (ROOT / "integration_test/step_8b_app_ui_journey_test.dart").read_text()
        self.assertIn("sys.boot_completed", runner)
        self.assertIn("ro.kernel.qemu", runner)
        self.assertIn("--dart-define=FRAMELAB_QA_ANDROID_APP_STORAGE=true", runner)
        self.assertIn("no OS backup/restore proof", runner)
        self.assertIn("PRAGMA database_list", journey)
        self.assertIn("AppDatabase()", journey)
        self.assertIn("temporary fixtures", journey)
        self.assertIn("expect(reopenedPath, productionDbPath)", journey)

    def test_store_listing_limits_and_preview_asset_shapes(self):
        copy = (ROOT / "release-kit/PLAY_LISTING_DRAFT.md").read_text()
        titles = [l.split(":", 1)[1].strip() for l in copy.splitlines()
                  if l.startswith(("Titolo:", "Title:", "Título:", "Titre :", "Titel:"))]
        short = [l.split(":", 1)[1].strip() for l in copy.splitlines()
                 if l.startswith(("Breve:", "Short:", "Courte :", "Kurz:"))]
        self.assertEqual(6, len(titles))
        self.assertEqual(6, len(short))
        self.assertTrue(all(1 <= len(s) <= 30 for s in titles))
        self.assertTrue(all(1 <= len(s) <= 80 for s in short))
        for name, dimensions, color in (("play-icon-preview.png", (512, 512), 6),
                                         ("play-feature-preview.png", (1024, 500), 2)):
            data = (ROOT / "release-kit/assets" / name).read_bytes()
            self.assertTrue(data.startswith(b"\x89PNG\r\n\x1a\n"))
            self.assertEqual(dimensions, (int.from_bytes(data[16:20], "big"),
                                          int.from_bytes(data[20:24], "big")))
            self.assertEqual((8, color), (data[24], data[25]))
            self.assertLessEqual(len(data), 1024 * 1024)
