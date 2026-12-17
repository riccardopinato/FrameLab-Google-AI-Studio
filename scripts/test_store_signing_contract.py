"""Source-level controls for the Gradle signing selection; never a signing certificate."""
import pathlib
import unittest

ROOT = pathlib.Path(__file__).resolve().parents[1]
GRADLE = ROOT / "android/app/build.gradle.kts"
WORKFLOW = ROOT / ".github/workflows/p2-android-artifact-preflight.yml"
FACTORY_PREFLIGHT = ROOT / ".github/workflows/factory-play-paperwork.yml"


class StoreSigningContractTests(unittest.TestCase):
    def setUp(self):
        self.gradle = GRADLE.read_text(encoding="utf-8")

    def test_explicit_store_signing_requires_complete_readable_credentials(self):
        for token in (
            "FRAMELAB_STORE_FILE", "FRAMELAB_STORE_PASSWORD",
            "FRAMELAB_KEY_ALIAS", "FRAMELAB_KEY_PASSWORD",
            "if (requireStoreSigning && !hasStoreSigning)",
            "file(storeFilePath).let { it.isFile && it.canRead() }",
        ):
            self.assertIn(token, self.gradle)
        self.assertIn('if (requireStoreSigning && !hasStoreSigning) {\n    throw GradleException(', self.gradle)

    def test_invalid_store_flag_cannot_fall_back_to_debug(self):
        self.assertIn('when (System.getenv("FRAMELAB_REQUIRE_STORE_SIGNING")?.trim()?.lowercase())', self.gradle)
        self.assertIn('null, "false" -> false', self.gradle)
        self.assertIn('"true" -> true', self.gradle)
        self.assertIn('else -> throw GradleException("FRAMELAB_REQUIRE_STORE_SIGNING', self.gradle)

    def test_credentials_cannot_select_store_key_in_preview_mode(self):
        self.assertNotIn("if (hasStoreSigning)", self.gradle)
        self.assertIn('create("storeRelease") {\n            if (requireStoreSigning)', self.gradle)
        self.assertRegex(
            self.gradle,
            r'if \(requireStoreSigning\) \{\s+signingConfigs.getByName\("storeRelease"\)'
            r'\s+\} else \{\s+signingConfigs.getByName\("debug"\)',
        )

    def test_preview_ci_never_requests_store_signing_or_receives_credentials(self):
        workflow = WORKFLOW.read_text(encoding="utf-8")
        self.assertIn("FRAMELAB_REQUIRE_STORE_SIGNING: 'false'", workflow)
        for key in ("STORE_FILE", "STORE_PASSWORD", "KEY_ALIAS", "KEY_PASSWORD"):
            self.assertIn(f"FRAMELAB_{key}: ''", workflow)
        self.assertNotIn("secrets.", workflow)

    def test_signing_contract_test_is_wired_to_both_preflights(self):
        for workflow in (WORKFLOW, FACTORY_PREFLIGHT):
            self.assertIn("test_store_signing_contract.py", workflow.read_text(encoding="utf-8"))


if __name__ == "__main__":
    unittest.main()
