"""Compile the pinned shared Web runtime; reuse only a hash-verified local result."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tarfile
import zipfile

ROOT = Path(__file__).resolve().parents[1]


def digest(file):
    with file.open("rb") as stream:
        return hashlib.file_digest(stream, "sha256").hexdigest()


def build(source, jobs, source_archive=None):
    config_file = ROOT / "config/web-template.json"
    config = json.loads(config_file.read_text(encoding="utf-8"))
    recipe = digest(config_file)
    output = ROOT / ".tools/optimized-template"
    archive = output / "web_nothreads_release.zip"
    receipt = output / "build.json"
    if receipt.exists() and archive.exists():
        previous = json.loads(receipt.read_text(encoding="utf-8"))
        if previous.get("recipe_sha256") == recipe and previous.get("archive_sha256") == digest(archive):
            (ROOT / ".build").mkdir(exist_ok=True)
            shutil.copyfile(receipt, ROOT / ".build/template.json")
            print("Verified cached Web template", flush=True)
            return
    if source_archive:
        if digest(source_archive) != config["source_archive_sha256"]:
            raise ValueError("Official source archive checksum mismatch")
        destination = ROOT / ".tools/archive-source"
        destination.mkdir(parents=True, exist_ok=True)
        with tarfile.open(source_archive) as packed:
            members = packed.getmembers()
            roots = {Path(item.name).parts[0] for item in members}
            if len(roots) != 1 or any(Path(item.name).is_absolute() or ".." in Path(item.name).parts for item in members):
                raise ValueError("Invalid source archive paths")
            packed.extractall(destination, filter="data")
        source = destination / roots.pop()
        revision = config["godot_commit"]
    else:
        source = source.resolve()
        revision = subprocess.check_output(["git", "rev-parse", "HEAD"], cwd=source, text=True).strip()
        if revision != config["godot_commit"]:
            raise ValueError("Godot source does not match the pinned commit")
        subprocess.run(["git", "diff", "--exit-code", "HEAD", "--"], cwd=source, check=True, stdout=subprocess.DEVNULL)
    import SCons
    if SCons.__version__ != config["scons"]:
        raise ValueError("Install requirements-build.txt in the active Python environment")
    compiler = shutil.which("emcc")
    if not compiler:
        raise ValueError("Activate Emscripten before building")
    version = subprocess.check_output([compiler, "--version"], text=True)
    found = re.search(r"(\d+\.\d+\.\d+)", version)
    if not found or found[1] != config["emscripten"]:
        raise ValueError("Emscripten does not match the pinned version")
    command = [sys.executable, "-m", "SCons", f"-j{jobs}"]
    command += [f"{key}={value}" for key, value in config["flags"].items()]
    log = ROOT / ".build/template-compile.log"
    log.parent.mkdir(exist_ok=True)
    print("Compiling shared Web template; see .build/template-compile.log", flush=True)
    with log.open("wb") as stream:
        subprocess.run(command, cwd=source, stdout=stream, stderr=subprocess.STDOUT, check=True)
    candidates = list((source / "bin").glob("godot.web.template_release*.zip"))
    if len(candidates) != 1:
        raise ValueError("Expected exactly one release archive in the dedicated source checkout")
    with zipfile.ZipFile(candidates[0]) as built:
        if built.testzip() is not None:
            raise ValueError("Invalid compiled template archive")
        wasm_files = [name for name in built.namelist() if name.endswith(".wasm")]
        if len(wasm_files) != 1:
            raise ValueError("Expected one WASM binary")
        wasm = built.read(wasm_files[0])
    output.mkdir(parents=True, exist_ok=True)
    shutil.copyfile(candidates[0], archive)
    receipt.write_text(json.dumps({"recipe_sha256": recipe, "archive_sha256": digest(archive),
        "godot_commit": revision, "emscripten": found[1], "scons": SCons.__version__,
        "wasm_bytes": len(wasm), "wasm_sha256": hashlib.sha256(wasm).hexdigest()}, indent=2) + "\n", encoding="utf-8")
    shutil.copyfile(receipt, ROOT / ".build/template.json")
    print(f"Built shared runtime: {len(wasm):,} WASM bytes", flush=True)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, default=ROOT / ".tools/godot-source")
    parser.add_argument("--jobs", type=int, default=min(os.cpu_count() or 2, 8))
    parser.add_argument("--source-archive", type=Path, help="Official checksum-verified source tar.xz instead of a Git checkout")
    args = parser.parse_args()
    if args.jobs < 1:
        parser.error("--jobs must be positive")
    build(args.source, args.jobs, args.source_archive)
