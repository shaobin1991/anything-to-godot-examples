"""Exercise verified cold/warm installs using small checksum-bound ZIP fixtures."""
import hashlib
import io
import json
import os
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import zipfile
import install_godot


class InstallTests(unittest.TestCase):
    def setUp(self):
        self.temp = tempfile.TemporaryDirectory()
        self.addCleanup(self.temp.cleanup)
        self.root = Path(self.temp.name)
        system = "win64.exe" if os.name == "nt" else "linux.x86_64"
        self.editor = f"Godot_v4.7.2-stable_{system}.zip"
        self.templates = "Godot_v4.7.2-stable_export_templates.tpz"
        editor_files = {"Godot_v4.7.2-stable_win64.exe": b"editor", "Godot_v4.7.2-stable_win64_console.exe": b"console"} if os.name == "nt" else {"Godot_v4.7.2-stable_linux.x86_64": b"editor"}
        self.payloads = {self.editor: self.archive(editor_files), self.templates: self.archive({"templates/web_nothreads_debug.zip": b"debug", "templates/web_nothreads_release.zip": b"release"})}
        self.update_checksums()
        self.requests = []

    @staticmethod
    def archive(files):
        stream = io.BytesIO()
        with zipfile.ZipFile(stream, "w") as package:
            for name, data in files.items():
                package.writestr(name, data)
        return stream.getvalue()

    def update_checksums(self):
        self.payloads["SHA512-SUMS.txt"] = "\n".join(hashlib.sha512(data).hexdigest() + "  " + name for name, data in self.payloads.items() if name != "SHA512-SUMS.txt").encode()

    def fetch(self, name, destination, checksum=None):
        self.requests.append(name)
        data = self.payloads[name]
        if checksum:
            self.assertEqual(hashlib.sha512(data).hexdigest(), checksum)
        destination.write_bytes(data)

    def install(self):
        with patch.object(install_godot, "fetch", self.fetch):
            return install_godot.install(self.root)

    def test_cold_install_warm_cache_and_corruption_recovery(self):
        executable = self.install()
        self.assertTrue(executable.is_file())
        self.assertFalse((self.root / self.templates).exists())
        self.requests.clear()
        self.install()
        self.assertEqual(self.requests, ["SHA512-SUMS.txt"])
        (self.root / "templates/web_nothreads_release.zip").write_bytes(b"corrupt")
        self.requests.clear()
        self.install()
        self.assertIn(self.templates, self.requests)
        self.assertEqual((self.root / "templates/web_nothreads_release.zip").read_bytes(), b"release")

    def test_partial_receipt_does_not_hide_missing_template(self):
        self.install()
        path = self.root / "installation.json"
        receipt = json.loads(path.read_text(encoding="utf-8"))
        del receipt[self.templates]["files"]["templates/web_nothreads_release.zip"]
        path.write_text(json.dumps(receipt), encoding="utf-8")
        (self.root / "templates/web_nothreads_release.zip").unlink()
        self.requests.clear()
        self.install()
        self.assertIn(self.templates, self.requests)

    def test_incomplete_verified_archive_fails_install(self):
        self.payloads[self.templates] = self.archive({"templates/web_nothreads_debug.zip": b"debug"})
        self.update_checksums()
        with self.assertRaisesRegex(ValueError, "Missing required files"):
            self.install()

    def test_checksum_failure_removes_partial_download(self):
        target = self.root / "download.zip"
        with patch.object(install_godot.urllib.request, "urlopen", return_value=io.BytesIO(b"wrong")):
            with self.assertRaisesRegex(ValueError, "SHA-512 mismatch"):
                install_godot.fetch("example.zip", target, "0" * 128)
        self.assertFalse(target.exists())
        self.assertFalse(target.with_suffix(".zip.part").exists())


if __name__ == "__main__":
    unittest.main()
