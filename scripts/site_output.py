"""Keep the publish tree limited to current generated files."""
import json
from pathlib import Path
import re
from source_notices import license_files

ROOT = Path(__file__).resolve().parents[1]
WEB_FILES = {"index.html", "index.pck", "index.png", "index.icon.png", "index.apple-touch-icon.png"}


def finalize_site(site, cases):
    site = site.resolve()
    if site != (ROOT / "_site").resolve():
        raise ValueError("Output cleanup only operates on the owned _site directory")
    expected = {"index.html", "style.css", "icon.svg", ".nojekyll"}
    for case in cases:
        key = case["id"]
        if not re.fullmatch(r"[a-z0-9]+(?:-[a-z0-9]+)*", key):
            raise ValueError("Invalid case ID")
        expected.update(f"{key}/{name}" for name in WEB_FILES)
        expected.add(f"credits/{key}.html")
        expected.add(f"notices/{key}/SOURCE.json")
        game = ROOT / "games" / key
        for file in license_files(game):
            expected.add(f"notices/{key}/" + file.relative_to(game).as_posix())
        if (ROOT / "site/previews" / f"{key}.png").exists():
            expected.add(f"previews/{key}.png")
    expected.update("notices/" + file.relative_to(ROOT / "notices").as_posix()
                    for file in (ROOT / "notices").rglob("*") if file.is_file())
    runtime = json.loads((ROOT / ".build/runtime-sharing.json").read_text(encoding="utf-8"))
    expected.update(runtime["runtime_files"])
    manifest = ROOT / ".build/site-files.json"
    previous = json.loads(manifest.read_text(encoding="utf-8")) if manifest.exists() else []
    obsolete = set(previous) - expected
    # Validate the complete removal list before deleting any owned output.
    paths = []
    for relative in obsolete:
        file = site / relative
        if Path(relative).is_absolute() or ".." in Path(relative).parts or not file.resolve().is_relative_to(site):
            raise ValueError("Recorded generated output escaped the site")
        if file.exists() and not file.is_file():
            raise ValueError("Recorded output is not a file")
        paths.append(file)
    parents = set()
    for file in paths:
        file.unlink(missing_ok=True)
        parents.update(p for p in file.parents if p != site and p.is_relative_to(site))
    for parent in sorted(parents, key=lambda p: len(p.parts), reverse=True):
        if parent.is_dir() and not any(parent.iterdir()):
            parent.rmdir()
    actual = {file.relative_to(site).as_posix() for file in site.rglob("*") if file.is_file()}
    unexpected = actual - expected
    missing = expected - actual
    if unexpected or missing:
        raise ValueError(f"Invalid publish tree; unexpected={sorted(unexpected)}, missing={sorted(missing)}")
    manifest.write_text(json.dumps(sorted(expected), indent=2) + "\n", encoding="utf-8")
    return sorted(obsolete)
