"""Source-only safeguards for the new Step 8C evidence and Store drafts."""
from pathlib import Path
import tempfile
import unittest
from zipfile import ZipFile

from framelab_qa_apk import APK_PROFILE, LOCAL_PERMISSION, verify

ROOT = Path(__file__).resolve().parents[1]
PACKAGE = "com.framelab.framelab"
GOOD = f"package: name='{PACKAGE}' versionCode='1' versionName='0.1.0'\ntargetSdkVersion:'36'\nsdkVersion:'24'\n"
SIGN = "Signer #1 certificate DN: CN=Android Debug, O=Android, C=US\nSigner #1 certificate SHA-256 digest: " + ("f" * 64)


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
        self.assertFalse(result["releaseAuthorization"])
        self.assertEqual(36, result["targetSdk"])
        self.assertEqual([LOCAL_PERMISSION], result["requestedPermissions"])

    def test_side_effects_and_identity_fail_closed(self):
        for bad in [GOOD.replace("com.framelab", "com.other"), GOOD.replace("36", "35"),
                    GOOD + "application-debuggable\n",
                    GOOD.replace("versionCode='1'", "versionCode='2'")]:
            with self.subTest(bad=bad), self.assertRaises(ValueError):
                verify(self.apk, bad, "", SIGN, "0.1.0+1")
        with self.assertRaises(ValueError):
            verify(self.apk, GOOD, "uses-permission-sdk-23: name='android.permission.INTERNET'", SIGN, "0.1.0+1")
        with self.assertRaises(ValueError):
            verify(self.apk, GOOD, "", SIGN.replace("Android Debug", "Private Key"), "0.1.0+1")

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
