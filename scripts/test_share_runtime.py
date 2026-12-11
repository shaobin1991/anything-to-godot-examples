"""Verify runtime identity, rebuild cleanup, and game-pack preservation."""
import json
from pathlib import Path
import tempfile
import unittest
import zipfile
from unittest.mock import patch
import share_runtime


class RuntimeSharingTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        (self.root / ".build").mkdir()
        self.site = self.root / "_site"
        self.site.mkdir()
        self.cases = [{"id": "first"}, {"id": "second"}]

    def export(self, key, wasm=b"same-engine"):
        directory = self.site / key
        directory.mkdir(exist_ok=True)
        for suffix in share_runtime.SUFFIXES:
            (directory / ("index" + suffix)).write_bytes(wasm if suffix == ".wasm" else suffix.encode())
        (directory / "index.pck").write_bytes(key.encode())
        config = {"executable": "index", "fileSizes": {}}
        (directory / "index.html").write_text('<script src="index.js"></script>\nconst GODOT_CONFIG = ' + json.dumps(config) + ';\n', encoding="utf-8")

    def compact(self):
        with patch.object(share_runtime, "ROOT", self.root):
            return share_runtime.share_runtime(self.site, self.cases)

    def test_identical_engine_shared_and_repeated_run_preserves_packs(self):
        for case in self.cases:
            self.export(case["id"])
        report = self.compact()
        self.assertEqual(report["runtime_bundles"], 1)
        self.assertEqual(len(list(self.site.rglob("*.wasm"))), 1)
        for case in self.cases:
            directory = self.site / case["id"]
            self.assertEqual((directory / "index.pck").read_bytes(), case["id"].encode())
            text = (directory / "index.html").read_text(encoding="utf-8")
            config = json.loads(share_runtime.CONFIG.search(text)[1])
            self.assertEqual(config["mainPack"], "index.pck")
            self.assertIn("../runtime/", text)
            self.assertEqual(text.count("<!-- runtime-cache:start -->"), 1)
            self.assertLess(text.index("<!-- runtime-cache:start -->"), text.index('<script src="../runtime/'))
        self.assertEqual(self.compact()["after_bytes"], report["after_bytes"])

    def test_different_runtime_kept_separate_then_obsolete_bundle_removed(self):
        self.export("first")
        self.export("second", b"different-engine")
        self.assertEqual(self.compact()["runtime_bundles"], 2)
        self.export("first", b"different-engine")
        self.assertEqual(self.compact()["runtime_bundles"], 1)
        self.assertEqual(len(list((self.site / "runtime").iterdir())), 1)

    def test_unrecognized_shell_keeps_original_runtime(self):
        self.export("first")
        (self.site / "first/index.html").write_text("unknown template", encoding="utf-8")
        with self.assertRaises(ValueError):
            self.compact()
        self.assertTrue((self.site / "first/index.wasm").exists())

    def test_prior_runtime_retained_for_cached_pages(self):
        for case in self.cases:
            self.export(case["id"])
        previous = self.root / "previous.zip"
        with zipfile.ZipFile(previous, "w") as archive:
            for suffix in share_runtime.SUFFIXES:
                archive.writestr("godot" + suffix, b"previous" + suffix.encode())
        with patch.object(share_runtime, "ROOT", self.root):
            report = share_runtime.share_runtime(self.site, self.cases, previous)
            self.assertEqual(len(report["retained_runtimes"]), 1)
            self.assertEqual(len(list(self.site.rglob("*.wasm"))), 2)
            self.assertEqual(share_runtime.share_runtime(self.site, self.cases, previous)["runtime_files"], report["runtime_files"])
        self.assertEqual((self.site / "first/index.pck").read_bytes(), b"first")


if __name__ == "__main__":
    unittest.main()
