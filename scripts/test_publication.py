"""Regression checks for source declarations and owned publish output."""
import hashlib
import json
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import check_repository
import site_output
import source_notices
import build_site


class PublicationTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        self.case = {"id": "example", "title": "Example", "engine": "ExampleEngine", "upstream": "https://github.com/example/game/tree/" + "a" * 40,
                     "revision": "a" * 40, "license": "MIT", "controls": "Click", "limitations": "None"}
        self.game = self.root / "games/example"
        self.game.mkdir(parents=True)
        for name in ["project.godot", "Main.tscn", "README.md"]:
            (self.game / name).write_text("Example", encoding="utf-8")
        (self.game / "SOURCE_LICENSE.txt").write_bytes((Path(check_repository.__file__).resolve().parents[1] / "LICENSE").read_bytes())
        (self.root / "cases.json").write_text(json.dumps([self.case]), encoding="utf-8")
        self.meta = dict(self.case, assets=[])
        self.save_meta()

    def save_meta(self):
        (self.game / "SOURCE.json").write_text(json.dumps(self.meta), encoding="utf-8")

    def test_case_count_is_extensible(self):
        self.assertEqual(check_repository.check(self.root), [])

    def test_metadata_case_mismatch_rejected_on_any_platform(self):
        source = self.game / "SOURCE.json"
        source.rename(self.game / "metadata.tmp")
        (self.game / "metadata.tmp").rename(self.game / "source.json")
        self.assertTrue(any("missing SOURCE.json" in error for error in check_repository.check(self.root)))

    def test_resource_case_mismatch_rejected(self):
        (self.game / "picture.png").write_bytes(b"picture")
        (self.game / "Main.tscn").write_text('path="res://Picture.png"', encoding="utf-8")
        self.assertTrue(any("filename case mismatch: Picture.png" in error for error in check_repository.check(self.root)))

    def test_gallery_uses_declared_case_and_engine_counts(self):
        (self.root / "notices").mkdir()
        (self.root / "site").mkdir()
        for name in ["style.css", "icon.svg"]:
            (self.root / "site" / name).write_text("fixture", encoding="utf-8")
        site = self.root / "_site"
        site.mkdir()
        with patch.object(build_site, "ROOT", self.root):
            build_site.generate_gallery([self.case], site)
        text = (site / "index.html").read_text(encoding="utf-8")
        self.assertIn("1 open-source game, 1 source engine", text)
        self.assertEqual(text.count("<article>"), 1)

    def test_undeclared_asset_fails_instead_of_silently_passing(self):
        (self.game / "picture.png").write_bytes(b"picture")
        self.assertTrue(any("unlisted distributed asset" in error for error in check_repository.check(self.root)))
        self.meta["assets"] = [{"file": "picture.png", "sha256": hashlib.sha256(b"picture").hexdigest(), "license": "MIT"}]
        self.save_meta()
        self.assertEqual(check_repository.check(self.root), [])

    def test_source_drift_fails(self):
        self.meta["upstream"] = "https://github.com/example/other"
        self.save_meta()
        self.assertTrue(any("inconsistent upstream" in error for error in check_repository.check(self.root)))

    def test_duplicate_assets_and_truncated_license_fail(self):
        asset = {"file": "picture.png", "sha256": hashlib.sha256(b"picture").hexdigest(), "license": "MIT"}
        (self.game / "picture.png").write_bytes(b"picture")
        self.meta["assets"] = [asset, dict(asset)]
        self.save_meta()
        (self.game / "SOURCE_LICENSE.txt").write_text("Permission is hereby granted", encoding="utf-8")
        errors = check_repository.check(self.root)
        self.assertTrue(any("duplicate asset" in error for error in errors))
        self.assertTrue(any("incomplete MIT" in error for error in errors))

    def test_asset_cannot_escape_project(self):
        self.meta["assets"] = [{"file": "../../private.png", "sha256": "0", "license": "MIT"}]
        self.save_meta()
        self.assertTrue(any("asset path escaped" in error for error in check_repository.check(self.root)))

    def test_local_artifact_rejected(self):
        (self.root / "old-export.zip").write_bytes(b"archive")
        self.assertTrue(any("local artifact" in error for error in check_repository.check(self.root)))

    def test_explicit_component_notice_is_preserved(self):
        notice = self.game / "font-terms.txt"
        notice.write_text("Component license", encoding="utf-8")
        self.meta["assets"] = [{"file": "font.otf", "license_file": "font-terms.txt"}]
        self.save_meta()
        self.assertIn(notice, source_notices.license_files(self.game))

    def make_site(self):
        (self.root / ".build").mkdir()
        (self.root / "notices").mkdir()
        site = self.root / "_site"
        paths = {"index.html", "style.css", "icon.svg", ".nojekyll", "credits/example.html", "notices/example/SOURCE.json", "notices/example/SOURCE_LICENSE.txt", "runtime/engine.wasm"}
        paths.update("example/" + name for name in site_output.WEB_FILES)
        for relative in paths:
            file = site / relative
            file.parent.mkdir(parents=True, exist_ok=True)
            file.write_text("generated", encoding="utf-8")
        (self.root / ".build/runtime-sharing.json").write_text(json.dumps({"runtime_files": {"runtime/engine.wasm": "hash"}}), encoding="utf-8")
        return site

    def test_retired_outputs_cleaned_but_unknown_files_rejected(self):
        site = self.make_site()
        with patch.object(site_output, "ROOT", self.root):
            site_output.finalize_site(site, [self.case])
            retired = site / "retired/index.pck"
            retired.parent.mkdir()
            retired.write_bytes(b"old")
            manifest = self.root / ".build/site-files.json"
            files = json.loads(manifest.read_text(encoding="utf-8")) + ["retired/index.pck"]
            manifest.write_text(json.dumps(files), encoding="utf-8")
            self.assertEqual(site_output.finalize_site(site, [self.case]), ["retired/index.pck"])
            self.assertFalse(retired.parent.exists())
            unknown = site / "unregistered.txt"
            unknown.write_text("keep", encoding="utf-8")
            with self.assertRaises(ValueError):
                site_output.finalize_site(site, [self.case])
            self.assertEqual(unknown.read_text(encoding="utf-8"), "keep")

    def test_cleanup_rejects_escape_before_removing_any_file(self):
        site = self.make_site()
        outside = self.root / "keep.txt"
        outside.write_text("keep", encoding="utf-8")
        obsolete = site / "old.txt"
        obsolete.write_text("owned", encoding="utf-8")
        (self.root / ".build/site-files.json").write_text(json.dumps(["old.txt", "../keep.txt"]), encoding="utf-8")
        with patch.object(site_output, "ROOT", self.root), self.assertRaises(ValueError):
            site_output.finalize_site(site, [self.case])
        self.assertEqual(outside.read_text(encoding="utf-8"), "keep")
        self.assertEqual(obsolete.read_text(encoding="utf-8"), "owned")


if __name__ == "__main__":
    unittest.main()
