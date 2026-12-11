# Contributing

Keep each game independently runnable in `games/<id>/`. Use lowercase hyphenated IDs, Godot's `snake_case.gd` script names, and consistent scene names within the game. Match filename case exactly in resource paths and metadata so the same project works on Linux and Windows.

For a new example, provide a pinned upstream revision, its license text, source and asset provenance in `SOURCE.json`, controls, and any known adaptation differences. Update `cases.json` and the README's example table, and add a browser interaction path to `scripts/check_site.py`. Confirm that all distributed assets have an appropriate license; a source repository's license does not override a font's own restrictions.

List each distributed image, model, audio file and font in `SOURCE.json` with its project-relative path, SHA-256 and license. Keep OFL notices beside OFL fonts; other fonts must set `license_file` to their project-relative notice. The repository check rejects unlisted assets and inconsistent source metadata. Validation and gallery counts follow `cases.json` automatically.

Preserve the original game rules. If the source contains a defect, describe it in the adaptation notes before proposing a separate behavior change. Document intentional platform substitutions such as keyboard controls replacing a sensor.

Run the repository check, rebuild the affected game, and verify its browser input under the gallery subpath. Keep complete screenshots and build logs in the ignored `.build/` directory. Summarize the relevant result in your contribution; do not add migration diaries or machine-specific paths to the project.

Check resource-pack size and first-load transfers when adding assets. Include only needed resources; subset licensed fonts for fixed text and regenerate subsets when UI text changes. Use `scripts/measure_loading.py` against the intended host to distinguish compressed network bytes from decoded file sizes and game readiness. Shared runtime storage alone does not establish a fast first load.

Reuse the documented build directories instead of creating numbered export or validation copies. Delete obsolete temporary outputs after verification. Keep the current build while it is being previewed; never remove another project's files or active dependencies.

Report which original-source behavior you compared and which interaction you tested. Passing a script or browser check alone does not establish complete native-engine, visual, hardware-audio or SDK equivalence.
