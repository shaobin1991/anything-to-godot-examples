"""Build single-threaded Godot Web Release cases and a relative-link gallery."""
import argparse
import hashlib
import html
import json
import os
from pathlib import Path
import shutil
import subprocess
from urllib.parse import quote
from share_runtime import share_runtime
from site_output import finalize_site
from source_notices import license_files

ROOT = Path(__file__).resolve().parents[1]
VERSION = "4.7.2"


def build(args):
    cases = json.loads((ROOT / "cases.json").read_text(encoding="utf-8"))
    selected = set(args.cases or [case["id"] for case in cases])
    unknown = selected - {case["id"] for case in cases}
    if unknown:
        raise ValueError(f"Unknown cases: {sorted(unknown)}")
    workspace = ROOT / ".build"
    site = ROOT / "_site"
    workspace.mkdir(exist_ok=True)
    site.mkdir(exist_ok=True)
    env = os.environ.copy()
    profile = workspace / "profile"
    if os.name == "nt":
        env["APPDATA"] = str(profile / "Roaming")
        env["LOCALAPPDATA"] = str(profile / "Local")
        template_dest = profile / "Roaming/Godot/export_templates/4.7.2.stable"
    else:
        env["XDG_DATA_HOME"] = str(profile / "share")
        env["XDG_CONFIG_HOME"] = str(profile / "config")
        env["XDG_CACHE_HOME"] = str(profile / "cache")
        template_dest = profile / "share/godot/export_templates/4.7.2.stable"
    template_dest.mkdir(parents=True, exist_ok=True)
    for name in ["web_nothreads_debug.zip", "web_nothreads_release.zip"]:
        template = Path(args.templates) / name
        if name == "web_nothreads_release.zip" and args.release_template:
            template = Path(args.release_template)
        shutil.copyfile(template, template_dest / name)
    executable = str(Path(args.godot).resolve())
    version = subprocess.check_output([executable, "--version"], env=env, timeout=30).decode().strip()
    if not version.startswith(VERSION + ".stable"):
        raise ValueError(f"Expected Godot {VERSION}.stable; got {version}")
    receipts = []
    for case in cases:
        key = case["id"]
        if key not in selected:
            continue
        project = ROOT / "games" / key
        output = site / key
        output.mkdir(exist_ok=True)
        for phase, extra in [
            ("import", ["--editor", "--import", "--quit"]),
            ("export", ["--export-release", "Web", str(output / "index.html")]),
        ]:
            command = [executable, "--headless", "--path", str(project), *extra]
            result = subprocess.run(command, capture_output=True, env=env, timeout=240)
            data = result.stdout + result.stderr
            (workspace / f"{key}-{phase}.log").write_bytes(data)
            if result.returncode or b"ERROR:" in data or b"SCRIPT ERROR:" in data:
                raise RuntimeError(f"{key}: {phase} failed; see .build/{key}-{phase}.log")
        source_digest = hashlib.sha256()
        for file in sorted(project.rglob("*")):
            if not file.is_file() or ".godot" in file.parts or file.suffix == ".import":
                continue
            source_digest.update(file.relative_to(project).as_posix().encode())
            source_digest.update(b"\0")
            source_digest.update(file.read_bytes())
        receipt = {"id": key, "godot": version, "configuration": "single-thread Web Release",
                   "stage": "raw export before shared runtime packaging",
                   "release_template_sha256": hashlib.sha256((template_dest / "web_nothreads_release.zip").read_bytes()).hexdigest(),
                   "source_sha256": source_digest.hexdigest(),
                   "files": {file.name: hashlib.sha256(file.read_bytes()).hexdigest()
                             for file in sorted(output.iterdir()) if file.is_file()}}
        receipts.append(receipt)
        print(f"Built {key}", flush=True)
    # Merge receipts for explicitly selected rebuilds in the same fixed output tree.
    receipt_path = workspace / "build.json"
    previous = json.loads(receipt_path.read_text(encoding="utf-8")) if receipt_path.exists() else []
    active_ids = {case["id"] for case in cases}
    by_id = {row["id"]: row for row in previous if row["id"] in active_ids}
    by_id.update({row["id"]: row for row in receipts})
    receipt_path.write_text(json.dumps(list(by_id.values()), indent=2) + "\n", encoding="utf-8")
    missing = [case["id"] for case in cases if not (site / case["id"] / "index.html").is_file()]
    if missing:
        print(f"Partial build; gallery generation requires: {', '.join(missing)}")
        return
    generate_gallery(cases, site)
    previous = Path(args.templates) / "web_nothreads_release.zip" if args.release_template else None
    share_runtime(site, cases, previous_template=previous)
    finalize_site(site, cases)
    total = sum(file.stat().st_size for file in site.rglob("*") if file.is_file())
    if total > 950_000_000:
        raise RuntimeError(f"Site exceeds the publication size budget: {total} bytes")
    print(f"Gallery ready: {len(cases)} cases, {total:,} bytes")


def generate_gallery(cases, site):
    e = html.escape
    case_count = len(cases)
    engine_count = len({case["engine"] for case in cases})
    game_label = "game" if case_count == 1 else "games"
    engine_label = "engine" if engine_count == 1 else "engines"
    (site / "credits").mkdir(exist_ok=True)
    notices = site / "notices"
    shutil.copytree(ROOT / "notices", notices, dirs_exist_ok=True)
    cards = []
    source_base = "https://github.com/shaobin1991/anything-to-godot-examples/tree/main/games/"
    for case in cases:
        key = case["id"]
        dest = notices / key
        dest.mkdir(exist_ok=True)
        game = ROOT / "games" / key
        notice_links = []
        for path in license_files(game):
            relative = path.relative_to(game)
            target = dest / relative
            target.parent.mkdir(parents=True, exist_ok=True)
            shutil.copyfile(path, target)
            relative_url = quote(relative.as_posix(), safe="/")
            notice_links.append(f'<li><a href="../notices/{key}/{relative_url}">{e(relative.as_posix())}</a></li>')
        meta = (game / "SOURCE.json").read_text(encoding="utf-8")
        (dest / "SOURCE.json").write_text(meta, encoding="utf-8")
        credits = f'''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><title>{e(case['title'])} — Credits</title><link rel="stylesheet" href="../style.css"><main class="credits"><a href="../">← All games</a><h1>{e(case['title'])}</h1><p>Godot adaptation of a {e(case['engine'])} game. <a href="{e(case['upstream'])}">Original source</a> · <a href="{source_base+key}">Godot source</a></p><p>{e(case['controls'])}</p><h2>Adaptation notes</h2><p>{e(case['limitations'])}</p><h2>Licenses and sources</h2><ul>{''.join(notice_links)}<li><a href="../notices/{key}/SOURCE.json">Asset paths and hashes</a></li><li><a href="../notices/godot/LICENSE.txt">Godot license</a> · <a href="../notices/godot/COPYRIGHT.txt">Godot third-party notices</a></li></ul><p>Upstream assets retain the upstream repository's license declaration; additional fonts retain their own notices. Educational adaptations, unaffiliated with the original developers. No analytics or advertising are added. Games may store progress locally in your browser.</p><p><a class="play" href="../{key}/">Play</a></p></main></html>'''
        (site / "credits" / f"{key}.html").write_text(credits, encoding="utf-8")
        preview = ROOT / "site/previews" / f"{key}.png"
        artwork = ""
        if preview.exists():
            (site / "previews").mkdir(exist_ok=True)
            shutil.copyfile(preview, site / "previews" / preview.name)
            artwork = f'<a class="preview" href="{key}/" tabindex="-1" aria-hidden="true"><img src="previews/{key}.png" alt="" loading="lazy"></a>'
        cards.append(f'''<article>{artwork}<div class="content"><span class="engine">{e(case['engine'])}</span><h2>{e(case['title'])}</h2><p>{e(case['controls'])}</p><div class="links"><a class="play" href="{key}/">Play</a><a href="{source_base+key}">Code</a><a href="credits/{key}.html">Credits</a></div></div></article>''')
    homepage = f'''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width, initial-scale=1"><meta name="description" content="Play {case_count} open-source {game_label} adapted to Godot from {engine_count} source {engine_label}."><title>Anything to Godot — Play the examples</title><link rel="icon" href="icon.svg"><link rel="stylesheet" href="style.css"><header><a href="https://github.com/shaobin1991/anything-to-godot">anything-to-godot</a><h1>Play the examples.</h1><p>{case_count} open-source {game_label}, {engine_count} source {engine_label}, running in Godot.</p><nav><a href="https://github.com/shaobin1991/anything-to-godot-examples">Source &amp; build instructions</a></nav></header><main class="grid">{''.join(cards)}</main><footer><p>Educational adaptations, unaffiliated with their original developers. Source behavior is retained where possible; individual differences and licenses are listed under Credits. Games may save progress in your browser. No analytics or advertising are added.</p><p>Requires WebAssembly and WebGL 2. Keyboard-only games are best played on a computer.</p></footer></html>'''
    (site / "index.html").write_text(homepage, encoding="utf-8")
    for name in ["style.css", "icon.svg"]:
        shutil.copyfile(ROOT / "site" / name, site / name)
    (site / ".nojekyll").write_text("", encoding="utf-8")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--godot", required=True, help="Godot 4.7.2 executable")
    parser.add_argument("--templates", required=True, help="Directory containing the two no-thread Web templates")
    parser.add_argument("--cases", nargs="*", help="Rebuild selected cases in the fixed output tree")
    parser.add_argument("--release-template", help="Optional compiled release ZIP; leaves project presets unchanged")
    build(parser.parse_args())
