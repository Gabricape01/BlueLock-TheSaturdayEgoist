# Project instructions
- Target: Godot 4.6, GDScript, GL Compatibility, Android ARM64 landscape first; Windows is a development/test target.
- Keep the existing playable build on main. Work in a versioned branch and review CI before merging. Do not force-push or rewrite main.
- Preserve the personalized Grise campaign requirements. Since V9.16 every story trial and minigame is Rhythm-based (story/minigames/rhythm.gd, rhythm_match.gd); the old 3D football engine, Ego Striker and QTE were removed at Gabri's request (recoverable from git history).
- Keep Rhythm judgement deterministic and independent of rendering (chart time vs input time).
- Use touch-first controls; provide mouse equivalents. Avoid adding network requirements, analytics, credentials or paid dependencies to the game.
- Run `python3 tests/validate_assets.py`, `godot --headless --path . --editor --import`, and the story/Rhythm suites (`tests/test_adventure.gd`, `tests/test_minigames.gd`, `tests/test_story_rhythm.gd`, `tests/test_rhythm_match.gd`). Run the scene smoke test and export release builds with the existing presets.
- Never relax a failing regression just to obtain a green build. Report actual test results and distinguish headless checks from device tests.
- Do not commit generated APKs, EXEs, Godot caches, signing keys or CI logs. Use Actions artifacts. Keep .uid and import metadata for source assets.
- Update ROADMAP.md and CHANGELOG.md with significant changes. Prefer focused commits and small reversible changes.

## Documentation gate for every version
- Before changing code, read README.md, ROADMAP.md, CHANGELOG.md and check the previous version's latest CI. Preserve the campaign backlog in ROADMAP.md.
- On delivery, update README controls, build instructions and verified artifact/run links; update roadmap status and acceptance criteria; record implemented features, bugs fixed, test outcomes and unresolved issues in changelog. Do not mark planned or partially implemented features as finished.
- Separate automated tests, rendered screenshots and actual device/human playtests. 
- Include actual game captures when visual presentation changes; label controlled demos. Do not present concept art as a screenshot. Keep development tools out of the app menus (gift mode): QA shortcuts exist only for headless tests.
