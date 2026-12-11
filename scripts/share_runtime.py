"""Share byte-identical Godot Web runtime bundles using EngineConfig paths."""
import hashlib
import json
from pathlib import Path
import re
import shutil

ROOT = Path(__file__).resolve().parents[1]
SUFFIXES = (".wasm", ".js", ".audio.worklet.js", ".audio.position.worklet.js")
CONFIG = re.compile(r"const GODOT_CONFIG = (\{[^\n]+\});")


def size(path):
    return sum(file.stat().st_size for file in path.rglob("*") if file.is_file())


def share_runtime(site, cases):
    site = site.resolve()
    if site != (ROOT / "_site").resolve():
        raise ValueError("Runtime compaction only operates on the owned _site output")
    before = size(site)
    used = set()
    records = []
    for case in cases:
        if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", case["id"]):
            raise ValueError("Invalid case ID")
        folder = (site / case["id"]).resolve()
        if not folder.is_relative_to(site):
            raise ValueError("Game output path escaped the site")
        page = folder / "index.html"
        text = page.read_text(encoding="utf-8")
        match = CONFIG.search(text)
        if not match:
            raise ValueError(f"Unrecognized Godot HTML configuration: {case['id']}")
        config = json.loads(match[1])
        if (folder / "index.wasm").is_file():
            # Hash every engine-side file, so different templates can never merge.
            digest = hashlib.sha256()
            for suffix in SUFFIXES:
                file = folder / ("index" + suffix)
                digest.update(suffix.encode())
                digest.update(file.read_bytes())
            name = "godot-4.7.2-" + digest.hexdigest()[:16]
            shared = site / "runtime" / name
            if not shared.resolve().is_relative_to(site):
                raise ValueError("Shared runtime path escaped the site")
            shared.mkdir(parents=True, exist_ok=True)
            for suffix in SUFFIXES:
                original = folder / ("index" + suffix)
                target = shared / ("engine" + suffix)
                if target.exists():
                    if hashlib.sha256(original.read_bytes()).digest() != hashlib.sha256(target.read_bytes()).digest():
                        raise ValueError(f"Runtime content mismatch: {target}")
                else:
                    shutil.copyfile(original, target)
            base = "../runtime/" + name + "/engine"
            config["executable"] = base
            config["mainPack"] = "index.pck"
            config["fileSizes"] = {"index.pck": (folder / "index.pck").stat().st_size,
                                   base + ".wasm": (shared / "engine.wasm").stat().st_size}
            updated = text[:match.start(1)] + json.dumps(config, separators=(",", ":")) + text[match.end(1):]
            if '<script src="index.js"></script>' not in updated:
                raise ValueError(f"Unrecognized script tag: {case['id']}")
            updated = updated.replace('<script src="index.js"></script>', f'<script src="{base}.js"></script>')
            page.write_text(updated, encoding="utf-8")
            for suffix in SUFFIXES:
                generated = (folder / ("index" + suffix)).resolve()
                if not generated.is_relative_to(site):
                    raise ValueError("Generated runtime path escaped the site")
                generated.unlink()
        base = config["executable"]
        runtime = (folder / base).resolve()
        if not runtime.is_relative_to(site / "runtime"):
            raise ValueError(f"Invalid shared runtime path: {case['id']}")
        for suffix in SUFFIXES:
            if not runtime.with_name(runtime.name + suffix).is_file():
                raise ValueError(f"Missing shared runtime component: {case['id']} {suffix}")
        used.add(runtime.parent)
        records.append({"id": case["id"], "runtime": runtime.relative_to(site).as_posix()})
    # Remove obsolete owned bundles without touching arbitrary files or directories.
    for folder in (site / "runtime").iterdir():
        if folder in used or not folder.is_dir() or not re.fullmatch(r"godot-[0-9.]+-[0-9a-f]{16}", folder.name):
            continue
        expected = {"engine" + suffix for suffix in SUFFIXES}
        if {file.name for file in folder.iterdir()} != expected:
            raise ValueError(f"Unexpected files in obsolete runtime bundle: {folder}")
        for file in folder.iterdir():
            if not file.resolve().is_relative_to(site):
                raise ValueError("Obsolete runtime path escaped the site")
            file.unlink()
        folder.rmdir()
    report = {"before_bytes": before, "after_bytes": size(site), "runtime_bundles": len(used), "cases": records,
              "runtime_files": {file.relative_to(site).as_posix(): hashlib.sha256(file.read_bytes()).hexdigest()
                                for folder in sorted(used) for file in sorted(folder.iterdir())}}
    (ROOT / ".build/runtime-sharing.json").write_text(json.dumps(report, indent=2) + "\n", encoding="utf-8")
    print(f"Shared runtime: {len(cases)} games, {len(used)} bundle(s), {before - report['after_bytes']:,} bytes removed")
    return report


if __name__ == "__main__":
    share_runtime(ROOT / "_site", json.loads((ROOT / "cases.json").read_text(encoding="utf-8")))
