"""Collect upstream and explicitly declared component license notices."""
import json


def license_files(game):
    game = game.resolve()
    files = {file for file in game.rglob("*") if file.is_file() and ".godot" not in file.relative_to(game).parts
             and any(word in file.name.lower() for word in ["license", "ofl", "notice", "copyright"])}
    meta = json.loads((game / "SOURCE.json").read_text(encoding="utf-8"))
    for asset in meta.get("assets", []):
        if not asset.get("license_file"):
            continue
        file = (game / asset["license_file"]).resolve()
        if not file.resolve().is_relative_to(game.resolve()) or not file.is_file():
            raise ValueError("Declared component notice is missing or outside its project")
        files.add(file)
    return sorted(files, key=lambda file: file.relative_to(game).as_posix())
