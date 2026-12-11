"""Install pinned official Godot editor and Web templates, verifying SHA-512."""
from pathlib import Path
import argparse
import hashlib
import json
import os
import platform
import shutil
import urllib.request
import zipfile

VERSION = "4.7.2"
BASE = f"https://github.com/godotengine/godot-builds/releases/download/{VERSION}-stable/"


def fetch(name, destination, checksum=None):
    request = urllib.request.Request(BASE + name, headers={"User-Agent": "anything-to-godot-examples"})
    partial = destination.with_suffix(destination.suffix + ".part")
    try:
        with urllib.request.urlopen(request, timeout=120) as response, partial.open("wb") as output:
            shutil.copyfileobj(response, output)
        if checksum:
            with partial.open("rb") as stream:
                digest = hashlib.file_digest(stream, "sha512").hexdigest()
            if digest != checksum:
                raise ValueError(f"SHA-512 mismatch for {name}")
        partial.replace(destination)
    finally:
        partial.unlink(missing_ok=True)


def install(destination):
    if platform.system() not in {"Windows", "Linux"} or platform.machine().lower() not in {"amd64", "x86_64"}:
        raise RuntimeError("This installer supports x86-64 Windows and Linux")
    system = "win64.exe" if os.name == "nt" else "linux.x86_64"
    editor = f"Godot_v{VERSION}-stable_{system}.zip"
    templates = f"Godot_v{VERSION}-stable_export_templates.tpz"
    editor_base = f"Godot_v{VERSION}-stable_"
    required = {editor: ({editor_base + "win64.exe", editor_base + "win64_console.exe"} if os.name == "nt" else {editor_base + "linux.x86_64"}),
                templates: {"templates/web_nothreads_debug.zip", "templates/web_nothreads_release.zip"}}
    destination.mkdir(parents=True, exist_ok=True)
    checksums = destination / "SHA512-SUMS.txt"
    fetch("SHA512-SUMS.txt", checksums)
    expected = {}
    for line in checksums.read_text(encoding="utf-8").splitlines():
        parts = line.split()
        if len(parts) == 2:
            expected[parts[1].lstrip("*")] = parts[0]
    receipt_path = destination / "installation.json"
    receipt = json.loads(receipt_path.read_text(encoding="utf-8")) if receipt_path.exists() else {}
    extracted = []
    for name in [editor, templates]:
        cached = receipt.get(name, {})
        if cached.get("archive_sha512") == expected[name] and set(cached.get("files", {})) == required[name]:
            valid = True
            for relative, digest in cached["files"].items():
                file = destination / relative
                if not file.resolve().is_relative_to(destination.resolve()) or not file.is_file():
                    valid = False
                    break
                with file.open("rb") as stream:
                    if hashlib.file_digest(stream, "sha512").hexdigest() != digest:
                        valid = False
                        break
            if valid:
                continue
        extracted.clear()
        archive = destination / name
        # Keep downloads in one owned cache and reuse only checksum-matching files.
        valid = False
        if archive.exists():
            with archive.open("rb") as stream:
                valid = hashlib.file_digest(stream, "sha512").hexdigest() == expected[name]
        if not valid:
            print(f"Downloading {name}", flush=True)
            fetch(name, archive, expected[name])
        with zipfile.ZipFile(archive) as package:
            members = {Path(info.filename).name: info for info in package.infolist() if not info.is_dir()}
            if not {Path(relative).name for relative in required[name]}.issubset(members):
                raise ValueError(f"Missing required files in {name}")
            for info in package.infolist():
                filename = Path(info.filename).name
                if name == editor and filename in required[name]:
                    result = destination / filename
                elif name == templates and filename in {"web_nothreads_debug.zip", "web_nothreads_release.zip"}:
                    result = destination / "templates" / filename
                else:
                    continue
                if not result.resolve().is_relative_to(destination.resolve()):
                    raise ValueError("Installation output escaped destination")
                result.parent.mkdir(exist_ok=True)
                with package.open(info) as source, result.open("wb") as output:
                    shutil.copyfileobj(source, output)
                if os.name != "nt":
                    result.chmod(0o755)
                extracted.append(result)
        receipt[name] = {"archive_sha512": expected[name], "files": {}}
        for file in extracted:
            with file.open("rb") as stream:
                receipt[name]["files"][file.relative_to(destination).as_posix()] = hashlib.file_digest(stream, "sha512").hexdigest()
    # The full template bundle is only an acquisition input; retain selected Web files.
    (destination / templates).unlink(missing_ok=True)
    receipt_path.write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    executable = destination / f"Godot_v{VERSION}-stable_{system}"
    if os.name == "nt":
        executable = destination / f"Godot_v{VERSION}-stable_win64_console.exe"
    return executable.resolve()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--destination", type=Path, default=Path(".tools/godot"))
    args = parser.parse_args()
    print(install(args.destination))
