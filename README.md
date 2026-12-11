# Anything to Godot · Examples

Thirteen open-source games adapted to Godot from six source engines. These examples accompany [anything-to-godot](https://github.com/shaobin1991/anything-to-godot): editable Godot projects, pinned original sources, and a browser gallery you can build yourself.

| Source engine | Godot projects |
|---|---|
| Cocos2d-x | [2048](games/cocos-2048), [BlockGame](games/cocos-blockgame) |
| Cocos Creator | [Star Catcher](games/creator-star-catcher), [Flappy Bird](games/creator-flappy), [Airplane](games/creator-airplane) |
| Unity | [Tic-Tac-Toe](games/unity-tictactoe), [Pong](games/unity-pong) |
| Unreal Engine | [Tetris](games/unreal-tetris), [Ping Pong](games/unreal-pong) |
| LayaAir | [HitMole](games/laya-hitmole), [Snake Sample](games/laya-snake) |
| Egret | [Snake](games/egret-snake), [Finger Guess](games/egret-finger-guess) |

## Run a game

Install **Godot 4.7.2**, import a project's `games/<id>/project.godot`, and press **F5**. Each project's README lists its controls, original revision, and adaptation notes. No source-engine editor is needed to run the Godot versions.

The games were manually playtested. Source behavior is retained where possible; some rendering, physics, input and effects differ. The browser checks cover defined interaction paths, rather than complete visual or platform parity. These educational adaptations are unaffiliated with the original developers.

## Build the Web gallery

Requires Python 3.11+ and the Godot 4.7.2 editor and Web export templates. The installer supports x86-64 Linux and Windows and verifies official downloads against their SHA-512 checksums:

```sh
python scripts/install_godot.py
```

On Linux:

```sh
python scripts/build_site.py --godot .tools/godot/Godot_v4.7.2-stable_linux.x86_64 --templates .tools/godot/templates
```

On Windows:

```powershell
python scripts/build_site.py --godot .tools/godot/Godot_v4.7.2-stable_win64_console.exe --templates .tools/godot/templates
```

You can also pass an existing editor and a directory containing `web_nothreads_debug.zip` and `web_nothreads_release.zip`. The build uses an isolated local Godot profile, produces single-thread Web Release exports, and generates relative links and per-game Credits pages in `_site/`. Byte-identical engine bundles are stored once under `_site/runtime/`; every game retains its own resource pack. Different runtime bundles remain separate. This also lets the browser reuse the same cached engine across games. Deploy the entire `_site/` tree so each game's shared runtime remains available.

Serve the result over HTTP:

```sh
python -m http.server 8000 --directory _site --bind 127.0.0.1
```

Open `http://127.0.0.1:8000/`. A browser with WebAssembly and WebGL 2 is required. No special cross-origin isolation headers are needed. Keyboard-only examples are intended for desktop play.

The shared WebAssembly engine is about 39.5 MB before HTTP compression; a first visit downloads it even when the game's resource pack is only a few kilobytes. Use hosting with HTTP compression. On HTTPS or localhost, the gallery also stores the content-addressed engine in browser Cache Storage for reuse across games. Only engine binaries are cached this way; game resource packs and pages keep their normal update behavior. Obsolete engine entries are removed after a newer runtime is fetched. Storage denial or quota failures fall back to normal loading. Browser eviction can still require another download; this does not make complete games available offline.

Measure actual transfers and time until the game reports readiness with:

```sh
python scripts/measure_loading.py --url http://127.0.0.1:8000/ --cases cocos-blockgame cocos-2048
```

This records first and repeat visits in one browser context to `.build/loading.json`, including engine-cache hits. Later games in the same command can reuse the first game's engine. Network transfer sizes, decoded sizes and readiness times are separate measurements. A fresh context is used for each command; results depend on the network and machine. The script accepts `--channel msedge` for an installed Edge browser. Engine storage follows the decoded WASM size, approximately 40 MB for the official template, separate from game saves.

Pages builds use a [compiled shared template](docs/web-template.md) with features selected for these examples. To reproduce that configuration locally, build it and pass `--release-template .tools/optimized-template/web_nothreads_release.zip`. Without that option, the commands above use the official full template.

## Verify and deploy

```sh
python scripts/check_repository.py
python -m unittest discover -s scripts -p 'test_*.py'
python -m pip install -r requirements-validation.txt
python -m playwright install chromium
python scripts/check_site.py
```

For an installed Edge browser, use `python scripts/check_site.py --channel msedge`. The browser check serves the gallery under a repository subpath on plain HTTP and exercises every game's controls. It also blocks engine downloads to verify cross-game cache reuse, checks stale-entry cleanup, and tests denied storage and quota-failure fallbacks. Reports and screenshots are written to `.build/`.

The [Pages workflow](.github/workflows/pages.yml) builds and validates pull requests. To publish, select **GitHub Actions** as the repository's Pages source, then manually run **Build and deploy examples** on `main` with **deploy** enabled. A manual run without that option only builds the candidate. Pushes do not automatically deploy. See GitHub's [custom Pages workflow guide](https://docs.github.com/en/pages/getting-started-with-github-pages/using-custom-workflows-with-github-pages) and Godot's [Web export guide](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_web.html) for hosting requirements.

Builds reuse `_site/`, `.build/`, and each project's `.godot/` cache. Rebuild selected games with `--cases <id> ...`. These generated directories and `.tools/` are ignored by Git and may be deleted when no build or preview is running; rebuilding recreates them. Do not commit exports, caches, downloaded toolchains or validation screenshots.

The build records owned output in `.build/site-files.json` and removes recorded files that are no longer needed. Unexpected files in `_site/` stop publication instead of being deleted or uploaded. If you delete the build metadata, also clear `_site/` before a clean rebuild.

## Sources and licenses

Original revisions, asset hashes and upstream license declarations are recorded in each game's `SOURCE.json`. Original MIT notices are retained in `SOURCE_LICENSE.txt`; Noto and Liberation fonts retain their SIL Open Font License notices. The public 2048 example uses Noto Sans CJK in place of the source Microsoft YaHei font. Godot's license and third-party notices are included in [notices/godot](notices/godot).

The three CJK interfaces use renamed OFL font subsets containing their fixed UI characters and printable ASCII. To add text, regenerate the subsets with `pip install -r requirements-fonts.txt` and `python scripts/subset_ui_fonts.py --font <original-NotoSansCJKsc-Regular.otf>`. Use the original font matching `derived_from.sha256` in `SOURCE.json`; keep it outside `games/`. The script preserves copyright and license records, verifies glyph outlines and spacing, updates asset hashes, and replaces only matching declared fonts. Arbitrary user text needs an appropriate full font or additional glyph coverage.

The repository's [MIT license](LICENSE) covers the original adapter, gallery and build code added here. It does not replace the notices attached to upstream games, fonts or the Godot runtime. Review the relevant case's source and notices when redistributing it.

See [CONTRIBUTING.md](CONTRIBUTING.md) to add a reproducible example or improve an existing adaptation.
