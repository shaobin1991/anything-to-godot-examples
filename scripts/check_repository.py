"""Check portable projects, complete asset declarations, and license notices."""
import hashlib
import json
from pathlib import Path
import re

ROOT = Path(__file__).resolve().parents[1]
IGNORED = {".git", ".godot", ".build", ".tools", "_site", "__pycache__"}
ASSETS = {".png", ".jpg", ".jpeg", ".webp", ".svg", ".bmp", ".wav", ".mp3",
          ".ogg", ".ttf", ".otf", ".fbx", ".glb", ".gltf", ".fnt"}


def exact_path(root, relative):
    current = root
    for part in Path(relative).parts:
        if not current.is_dir() or part not in {path.name for path in current.iterdir()}:
            return False
        current /= part
    return current.exists()


def check(root):
    errors = []
    cases = json.loads((root / "cases.json").read_text(encoding="utf-8"))
    ids = [case["id"] for case in cases]
    if not ids or len(set(ids)) != len(ids):
        errors.append("cases.json: expected a nonempty list of unique cases")
    for case in cases:
        key = case["id"]
        if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", key):
            errors.append(f"Invalid case ID: {key}")
            continue
        project = (root / "games" / key).resolve()
        if not project.is_relative_to((root / "games").resolve()):
            errors.append(f"{key}: project path escaped games/")
            continue
        required = ["project.godot", "Main.tscn", "README.md", "SOURCE_LICENSE.txt", "SOURCE.json"]
        missing = [name for name in required if not exact_path(root, f"games/{key}/{name}") or not (project / name).is_file()]
        if missing:
            errors.append(f"{key}: missing {', '.join(missing)}")
            continue
        meta = json.loads((project / "SOURCE.json").read_text(encoding="utf-8"))
        for field in ["id", "title", "engine", "upstream", "revision", "license", "controls", "limitations"]:
            if meta.get(field) != case.get(field) or field not in case:
                errors.append(f"{key}: inconsistent {field} in cases.json and SOURCE.json")
        if not re.fullmatch(r"[a-f0-9]{40}", case.get("revision", "")) or not case.get("upstream", "").endswith("/tree/" + case["revision"]):
            errors.append(f"{key}: source URL must identify the pinned revision")
        license_text = (project / "SOURCE_LICENSE.txt").read_text(encoding="utf-8")
        if not case.get("license") or not license_text.strip():
            errors.append(f"{key}: missing license declaration")
        if case.get("license") == "MIT" and not all(fragment in license_text.upper() for fragment in ["PERMISSION IS HEREBY GRANTED", "THE ABOVE COPYRIGHT NOTICE", "THE SOFTWARE IS PROVIDED"]):
            errors.append(f"{key}: incomplete MIT license text")
        declared = set()
        for asset in meta.get("assets", []):
            relative = asset["file"]
            file = (project / relative).resolve()
            if not file.is_relative_to(project):
                errors.append(f"{key}: asset path escaped project: {relative}")
                continue
            if relative in declared:
                errors.append(f"{key}: duplicate asset declaration: {relative}")
            declared.add(relative)
            if not exact_path(project, relative):
                errors.append(f"{key}: missing asset or filename case mismatch: {relative}")
            if not asset.get("license"):
                errors.append(f"{key}: missing asset license: {relative}")
            if asset.get("license_file") and not exact_path(project, asset["license_file"]):
                errors.append(f"{key}: missing component notice or filename case mismatch: {asset['license_file']}")
            if not file.is_file() or hashlib.sha256(file.read_bytes()).hexdigest() != asset.get("sha256"):
                errors.append(f"{key}: asset hash mismatch: {relative}")
            if file.suffix.lower() in {".ttf", ".otf"}:
                if "SIL Open Font License" in asset.get("license", ""):
                    notices = [notice for notice in file.parent.iterdir() if notice.is_file() and "ofl" in notice.name.lower() and notice.suffix.lower() == ".txt"]
                    if not any("SIL OPEN FONT LICENSE" in notice.read_text(encoding="utf-8").upper() for notice in notices):
                        errors.append(f"{key}: font requires its declared OFL notice: {relative}")
                else:
                    notice = (project / asset.get("license_file", "")).resolve()
                    if not asset.get("license_file") or not notice.is_relative_to(project) or not notice.is_file() or not notice.read_text(encoding="utf-8").strip():
                        errors.append(f"{key}: font requires an explicit license_file: {relative}")
        actual = {file.relative_to(project).as_posix() for file in project.rglob("*")
                  if file.is_file() and file.suffix.lower() in ASSETS and not IGNORED.intersection(file.relative_to(project).parts)}
        for relative in sorted(actual - declared):
            errors.append(f"{key}: unlisted distributed asset: {relative}")
        for file in project.rglob("*"):
            if not file.is_file() or ".godot" in file.parts or file.suffix not in {".gd", ".tscn", ".tres"}:
                continue
            for relative in re.findall(r'''res://([^"'\n]+)''', file.read_text(encoding="utf-8")):
                relative = relative.split("::", 1)[0]
                if any(marker in relative for marker in ["%", "{", "}"]) or not Path(relative).suffix:
                    continue
                if not exact_path(project, relative):
                    errors.append(f"{key}: missing resource or filename case mismatch: {relative}")
    actual_projects = {p.name for p in (root / "games").iterdir() if p.is_dir() and (p / "project.godot").exists()}
    for key in sorted(actual_projects - set(ids)):
        errors.append(f"Unlisted game project: {key}")
    for file in root.rglob("*"):
        relative = file.relative_to(root)
        if not file.is_file() or IGNORED.intersection(relative.parts):
            continue
        if file.suffix.lower() in {".log", ".lnk", ".pck", ".wasm", ".exe", ".tpz", ".zip", ".7z"}:
            errors.append(f"{relative}: generated output, archive or local artifact belongs outside the source tree")
        if file.suffix.lower() in {".gd", ".tscn", ".godot", ".json", ".md", ".cfg", ".py", ".yml", ".css", ".svg", ".txt"}:
            text = file.read_text(encoding="utf-8-sig")
            if "\ufffd" in text:
                errors.append(f"{relative}: replacement character")
            if file != Path(__file__).resolve() and re.search(r"(?<![A-Za-z])[A-Za-z]:[/\\]|file(?:[+][^:]+)?://|vscode-resource", text):
                errors.append(f"{relative}: machine-specific reference")
        if file.stat().st_size > 95_000_000:
            errors.append(f"{relative}: oversized Git source file")
    return errors


if __name__ == "__main__":
    found = check(ROOT)
    for error in found:
        print(error)
    if found:
        raise SystemExit(1)
    print("PASS: portable projects, complete asset declarations, source notices and hashes")
