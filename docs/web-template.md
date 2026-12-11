# Build the shared Web template

The Pages gallery uses a smaller Godot export template compiled for these examples. The ordinary gallery build still works with official templates. This guide builds the optimized template and verifies the resulting games.

## Requirements

- Godot 4.7.2 editor and official Web templates for importing and exporting projects.
- Python 3.11+ and the packages in `requirements-build.txt`.
- Emscripten 4.0.11, activated in the terminal running the build.
- Git, several gigabytes of free disk space, and enough memory for link-time optimization. A machine with 16 GB RAM or more is recommended.

Versions and features are pinned in [config/web-template.json](../config/web-template.json). The template retains 2D physics, 3D rendering, animation, audio, JavaScriptBridge and advanced text rendering. It omits features unused by the current games, including 3D physics, navigation, multiplayer, XR and runtime FBX/GLTF importers. The full editor still imports source assets before export.

## Prepare the source and tools

From the repository root:

```sh
git clone --depth 1 --branch 4.7.2-stable https://github.com/godotengine/godot.git .tools/godot-source
python -m pip install -r requirements-build.txt
```

Install Emscripten 4.0.11 with [emsdk](https://emscripten.org/docs/getting_started/downloads.html). Run `emsdk install 4.0.11` and `emsdk activate 4.0.11`, then load `emsdk_env.sh` on Linux or call `emsdk_env.bat` from Windows Command Prompt. Running the batch file in a child process does not update a parent PowerShell session.

Confirm that `emcc --version` reports 4.0.11, then compile:

```sh
python scripts/build_web_template.py
```

The script verifies the source revision and compiler versions, writes `.build/template-compile.log`, and produces `.tools/optimized-template/web_nothreads_release.zip` with a hash receipt. It reuses an archive only when both its content hash and build recipe match. Use `--jobs 4` to reduce compilation parallelism.

Alternatively, download the official `godot-4.7.2-stable.tar.xz` from the [4.7.2 release](https://github.com/godotengine/godot-builds/releases/tag/4.7.2-stable), then pass `--source-archive <path>`. The script verifies its pinned SHA-256 and extracts it under `.tools/archive-source/`. That archive contains only Git revision metadata; a `git log` warning during timestamp detection does not indicate a C++ compilation failure.

## Export and verify

Add the compiled template to the ordinary build command:

```sh
python scripts/build_site.py --godot <editor> --templates <official-web-template-directory> --release-template .tools/optimized-template/web_nothreads_release.zip
python scripts/check_site.py
```

The override applies only to the isolated build profile. Project export presets remain portable. Build receipts record the template hash; byte-identical runtimes are shared across games. Serve `_site/` as described in the README, then use `scripts/measure_loading.py` to measure startup and cache reuse.

The Pages workflow compiles this same recipe on Linux and checks every game before publication. Windows and Linux builds may produce different binary hashes; each build records and tests its own output.

Optimized builds also retain the official template's previous runtime bundle for pages cached before this transition. New pages reference only the optimized bundle, so this does not add to their download. This bounded compatibility copy increases the deployed directory size; the browser check verifies that a page referring to that previous engine still starts.

## Update the template

When adding a game that needs an omitted feature, update the recipe and rebuild. Test all games with the resulting template before deploying it. A smaller binary alone does not establish gameplay, rendering or audio equivalence.

Reuse the fixed `.tools/` paths. Generated source build files can be removed after compilation when no build is running; retain the compiled ZIP and receipt while used for export. These files are ignored by Git.

See Godot's [Web compilation guide](https://docs.godotengine.org/en/stable/engine_details/development/compiling/compiling_for_web.html) and [size optimization guide](https://docs.godotengine.org/en/stable/engine_details/development/compiling/optimizing_for_size.html) for other configurations.
