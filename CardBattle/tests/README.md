# Test Plan

## Static validation (available without Godot)

Run from the project root:

```bash
python tests/validate_project.py
```

It checks project/main-scene wiring, literal `res://` paths, placeholder-only scripts, duplicate `class_name` declarations, and that drawing-tier rules are not owned by `BookUI`.

## Godot editor/runtime smoke test (must be run in Godot 4)

1. Import the folder containing `project.godot`; wait for asset import to finish.
2. Confirm the editor Output has no parse errors and no missing-resource errors.
3. Run the project. Main Menu should display the four fundamental drawing checkboxes.
4. Deselect all shapes and press **Mulai Run**; the menu should prevent starting and show a warning.
5. Select at least one shape and start; battle should load and draw the opening hand.
6. Play an offensive/defensive card, draw the requested shape, submit, and confirm the displayed tier/multiplier.
7. Test a Buff card at both sides of the 35% threshold; it should apply above/equal to 35% and MISS below 35%.
8. End turn; the enemy should act, player block should be consumed, and the next player turn should refill Ink Point and draw cards.
9. Complete one battle to verify the reward popup, claim flow, and restart/next-map button.
10. In the Battle scene editor, verify **Bake To Scene** still builds the editable UI tree without starting gameplay turns.

## Important boundary

The static validator is not a GDScript parser and does not replace running Godot. Godot runtime/editor verification remains pending because the authoring environment used to prepare this archive has no Godot executable.
