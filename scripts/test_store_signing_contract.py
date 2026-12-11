"""FrameLab source-only Gradle signing guard, never a signing certificate."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
GRADLE = ROOT / "android/app/build.gradle.kts"

class StoreSigningContractTests(unittest.TestCase):
    def test_explicit_store_signing_must_fail_closed(self):
        contents = GRADLE.read_text(encoding="utf-8")
        for token in (
            "FRAMELAB_REQUIRE_STORE_SIGNING", "FRAMELAB_STORE_FILE",
            "FRAMELAB_STORE_PASSWORD", "FRAMELAB_KEY_ALIAS",
            "FRAMELAB_KEY_PASSWORD", "if (requireStoreSigning && !hasStoreSigning)",
            "file(storeFilePath).isFile", 'signingConfigs.getByName("storeRelease")',
        ):
            self.assertIn(token, contents, token)
        self.assertIn('signingConfigs.getByName("debug")', contents)
        self.assertNotIn('// TODO: Add your own signing config', contents)

if __name__ == "__main__":
    unittest.main()
