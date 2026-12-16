# Project instructions
- Target: Godot 4.6, GDScript, GL Compatibility, Android ARM64 landscape first; Windows is a development/test target.
- Keep the existing playable build on main. Work in a versioned branch and review CI before merging. Do not force-push or rewrite main.
- Preserve the personalized Grise campaign requirements and the Score! Hero-inspired draw-to-pass/shoot approach. The current Godot prototype is not the complete campaign.
- Keep physics deterministic and independent of rendering. No scripted guaranteed receiver or teleporting ball to endpoints; opponents must be able to contest passes. Maintain rewind correctness.
- Use touch-first controls; provide mouse equivalents. Avoid adding network requirements, analytics, credentials or paid dependencies to the game.
- Run `python3 tests/validate_assets.py`, `godot --headless --path . --editor --import`, and `godot --headless --path . --script tests/test_football.gd`. Run the scene smoke test and export debug builds with the existing presets.
- Never relax a failing regression just to obtain a green build. Report actual test results and distinguish headless checks from device tests.
- Do not commit generated APKs, EXEs, Godot caches, signing keys or CI logs. Use Actions artifacts. Keep .uid and import metadata for source assets.
- Update ROADMAP.md and CHANGELOG.md with significant changes. Prefer focused commits and small reversible changes.

## Documentation gate for every version
- Before changing code, read README.md, ROADMAP.md, CHANGELOG.md and check the previous version's latest CI. Preserve the campaign backlog in ROADMAP.md.
- On delivery, update README controls, build instructions and verified artifact/run links; update roadmap status and acceptance criteria; record implemented features, bugs fixed, test outcomes and unresolved issues in changelog. Do not mark planned or partially implemented features as finished.
- Separate automated tests, rendered screenshots and actual device/human playtests. Record 48-scenario coverage as a result, not a guarantee of playability for all custom or Flow-enabled scenarios.
- Include actual game captures when visual presentation changes; label controlled demos. Do not present concept art as a screenshot. Keep development tools separate from the final gift mode.
