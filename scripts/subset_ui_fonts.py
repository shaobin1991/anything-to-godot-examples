"""Subset a declared OFL font to the characters used by each game's fixed UI."""
import argparse
import hashlib
import json
from pathlib import Path
import re
from fontTools import subset
from fontTools.ttLib import TTFont
from fontTools.pens.recordingPen import RecordingPen

ROOT = Path(__file__).resolve().parents[1]


def ui_characters(project):
    chars = {chr(value) for value in range(32, 127)}
    for file in project.rglob("*"):
        if not file.is_file() or ".godot" in file.parts or file.suffix not in {".gd", ".tscn", ".tres", ".json"} or file.name.lower() == "source.json":
            continue
        text = file.read_text(encoding="utf-8")
        chars.update(text)
        chars.update(chr(int(value, 16)) for value in re.findall(r"\\u([0-9a-fA-F]{4})", text))
    return {ord(char) for char in chars}


def make_subset(source, output, wanted, family):
    original = TTFont(source)
    original_map = original.getBestCmap()
    wanted = sorted(set(wanted).intersection(original_map))
    font = TTFont(source)
    options = subset.Options()
    options.layout_features = ["*"]
    options.name_IDs = ["*"]
    options.name_legacy = True
    options.name_languages = ["*"]
    options.glyph_names = True
    options.notdef_outline = True
    worker = subset.Subsetter(options=options)
    worker.populate(unicodes=wanted)
    worker.subset(font)
    font.recalcTimestamp = False
    postscript_name = re.sub(r"[^A-Za-z0-9-]", "", family) + "-Regular"
    if "CFF " in font:
        cff = font["CFF "].cff
        cff.fontNames = [postscript_name]
        for top in cff.topDictIndex:
            top.FullName = family
            top.FamilyName = family
    for record in font["name"].names:
        replacement = None
        if record.nameID in {1, 4, 16}:
            replacement = family
        elif record.nameID == 6:
            replacement = postscript_name
        elif record.nameID == 3:
            replacement = family + ";UI-subset"
        if replacement:
            record.string = replacement.encode(record.getEncoding())
    font.save(output)
    result = TTFont(output)
    result_map = result.getBestCmap()
    if not set(wanted).issubset(result_map):
        raise ValueError("Subset lost required UI characters")
    if original["head"].unitsPerEm != result["head"].unitsPerEm:
        raise ValueError("Subset changed font units")
    before_glyphs, after_glyphs = original.getGlyphSet(), result.getGlyphSet()
    for codepoint in wanted:
        before, after = original_map[codepoint], result_map[codepoint]
        if original["hmtx"][before] != result["hmtx"][after]:
            raise ValueError("Subset changed glyph spacing")
        old_pen, new_pen = RecordingPen(), RecordingPen()
        before_glyphs[before].draw(old_pen)
        after_glyphs[after].draw(new_pen)
        if old_pen.value != new_pen.value:
            raise ValueError(f"Subset changed outline U+{codepoint:04X}")
    return wanted


def run(source):
    source = source.resolve()
    if source.is_relative_to((ROOT / "games").resolve()):
        raise ValueError("Keep the original font outside games/ so it cannot be replaced")
    source_hash = hashlib.sha256(source.read_bytes()).hexdigest()
    reports = []
    for project in sorted((ROOT / "games").iterdir()):
        if not (project / "SOURCE.json").exists():
            continue
        path = project / "SOURCE.json"
        previous = path.read_text(encoding="utf-8")
        meta = json.loads(previous)
        changed = False
        for asset in meta["assets"]:
            if asset.get("sha256") != source_hash and asset.get("derived_from", {}).get("sha256") != source_hash:
                continue
            if "SIL Open Font License" not in asset.get("license", ""):
                raise ValueError("UI subsetting requires a declared OFL font")
            old = project / asset["file"]
            output = old.with_name("ExampleUICJK-Regular.otf")
            if not output.resolve().is_relative_to(project.resolve()) or source == output.resolve():
                raise ValueError("Invalid subset output")
            old_size = old.stat().st_size
            original_relative = old.relative_to(project).as_posix()
            new_relative = output.relative_to(project).as_posix()
            wanted = make_subset(source, output, ui_characters(project), "Example UI CJK")
            if old != output:
                for file in project.rglob("*"):
                    if file.is_file() and ".godot" not in file.parts and file.suffix in {".gd", ".tscn", ".tres"}:
                        text = file.read_text(encoding="utf-8")
                        updated = text.replace("res://" + original_relative, "res://" + new_relative)
                        if updated != text:
                            file.write_text(updated, encoding="utf-8")
                old.unlink()
            asset.update(file=new_relative, sha256=hashlib.sha256(output.read_bytes()).hexdigest(),
                         derived_from={"family": "Noto Sans CJK SC", "sha256": source_hash,
                                       "upstream": "https://github.com/notofonts/noto-cjk"},
                         subset={"generator": "scripts/subset_ui_fonts.py", "codepoints": wanted})
            changed = True
            reports.append({"id": project.name, "before": old_size, "after": output.stat().st_size,
                            "glyphs": len(wanted), "outlines_and_spacing_preserved": True})
        if changed:
            path.write_text(json.dumps(meta, indent=2) + "\n", encoding="utf-8")
    if not reports:
        raise ValueError("No matching declared font found")
    (ROOT / ".build").mkdir(exist_ok=True)
    (ROOT / ".build/font-subsets.json").write_text(json.dumps(reports, indent=2) + "\n", encoding="utf-8")
    return reports


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--font", type=Path, required=True, help="Original full OFL font; kept outside the source repository")
    args = parser.parse_args()
    print(json.dumps(run(args.font), indent=2))
