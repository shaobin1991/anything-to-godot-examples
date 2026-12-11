"""Verify template-cache invalidation and source integrity before compilation."""
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import build_web_template


class WebTemplateTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        config = self.root / "config/web-template.json"
        config.parent.mkdir()
        config.write_text(json.dumps({"godot_commit": "a" * 40, "source_archive_sha256": "b" * 64}), encoding="utf-8")
        output = self.root / ".tools/optimized-template"
        output.mkdir(parents=True)
        self.archive = output / "web_nothreads_release.zip"
        self.archive.write_bytes(b"previously compiled template")
        self.receipt = output / "build.json"
        self.receipt.write_text(json.dumps({"recipe_sha256": build_web_template.digest(config),
            "archive_sha256": build_web_template.digest(self.archive)}), encoding="utf-8")

    def test_verified_cache_needs_no_build_toolchain(self):
        with patch.object(build_web_template, "ROOT", self.root), patch.object(build_web_template.subprocess, "check_output") as command:
            build_web_template.build(self.root, 1)
            command.assert_not_called()

    def test_modified_archive_cannot_reuse_cache(self):
        self.archive.write_bytes(b"corrupt")
        with patch.object(build_web_template, "ROOT", self.root), patch.object(build_web_template.subprocess, "check_output", return_value="wrong commit"):
            with self.assertRaisesRegex(ValueError, "pinned commit"):
                build_web_template.build(self.root, 1)

    def test_changed_recipe_requires_rebuild(self):
        config = self.root / "config/web-template.json"
        config.write_text(config.read_text(encoding="utf-8") + "\n", encoding="utf-8")
        with patch.object(build_web_template, "ROOT", self.root), patch.object(build_web_template.subprocess, "check_output", return_value="wrong commit"):
            with self.assertRaisesRegex(ValueError, "pinned commit"):
                build_web_template.build(self.root, 1)

    def test_bad_official_source_archive_rejected_before_extract(self):
        self.receipt.unlink()
        source = self.root / "source.tar.xz"
        source.write_bytes(b"bad download")
        with patch.object(build_web_template, "ROOT", self.root):
            with self.assertRaisesRegex(ValueError, "checksum mismatch"):
                build_web_template.build(self.root, 1, source)
        self.assertFalse((self.root / ".tools/archive-source").exists())


if __name__ == "__main__":
    unittest.main()
