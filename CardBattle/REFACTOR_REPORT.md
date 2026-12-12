# Fundaventure — Refactor Report

## Summary

This package is a clean rebase of the original `Fundaventure.zip`, guided by `GDD Fundaventure 2026.docx`. It is intentionally prepared for weekly Agile development instead of trying to pre-create every planned manager before its sprint begins.

## Structural changes

- Added `project.godot` and set the Main Menu as the entry scene.
- Moved implemented scripts into feature-owned folders under `scripts/features/`.
- Moved reusable UI components into `scripts/ui/cards/`, `scripts/ui/popups/`, and `scripts/ui/screens/`.
- Moved `GameAssets` into `scripts/core/` and the prototype `LootStore` into the economy feature.
- Removed 11 pass-only template scripts and other unimplemented manager stubs. Future work has README-backed folders rather than empty `.gd` files.
- Added architecture, gameplay contract, sprint backlog, contribution guide, and static test instructions.

## Logic and integration changes

- Added a minimal Main Menu for selecting one or more drawing fundamentals and entering the current battle prototype.
- Extracted scoring tiers and the Buff miss threshold into `DrawingRules`.
- Updated battle/card-effect logic to use `DrawingRules` rather than relying on `BookUI` static methods.
- Changed `BattleManager` to emit `presentation_requested` signals instead of holding a `BattleFX` object. `BattleController` now adapts those events to the visual layer.
- Removed `DrawPad`'s dependency on `BookUI` for stroke colors/width.
- Split editor preview setup from runtime battle setup so the Battle scene's Bake To Scene workflow can still build its editable UI without starting a turn or reading run progress.

## Asset and configuration repairs

- Corrected script paths to match the original asset tree under `assets/textures/`.
- Set unavailable ink/deck/discard icon constants to empty values so callers can use fallbacks instead of loading nonexistent files.
- Removed a stray standalone `s` in the original `GameAssets` script that would break parsing.
- Updated the Battle scene script reference after moving the controller.
- Removed temporary `.tmp` scene files from the package.

## Screenshot error: `BookUI.tier_for()`

In the original source archive inspected for this refactor, `scripts/drawing/book_ui.gd` already contains a static `tier_for(score)` function. Therefore, the screenshot error does not match the exact script source in the supplied archive. One likely explanation is that the editor was seeing a stale global script-class cache or a different project revision. The new architecture removes that fragile dependency: score tiers now belong to `DrawingRules`, and battle/effect code no longer calls `BookUI.tier_for()`.

## Planned, not implemented

The folder skeleton and backlog point to the GDD's next slices: procedural map and room types (Battle, Elite, Event, Shop, Treasure, Safe, Boss), then Shop/Ink Droplet and permanent Pure Ink progression, then testing/balance and publishing. Those folders contain README contracts only; they are not represented as completed features.

## Verification status

- Static project validation: **passed** (`python tests/validate_project.py`).
- Resource-path scan: **passed** for literal `res://` references in scripts/scenes.
- Placeholder and duplicate `class_name` scan: **passed**.
- Godot editor import, GDScript parse, and runtime gameplay tests: **not run** because a Godot executable was not available in the authoring environment. Follow `tests/README.md` when opening the project in Godot 4.
