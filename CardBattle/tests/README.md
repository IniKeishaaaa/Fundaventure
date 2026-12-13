# Test Plan

## Static validation (available without Godot)

Run from the project root:

```bash
python tests/validate_project.py
```

It checks project/main-scene wiring, literal `res://` paths, placeholder-only scripts, duplicate `class_name` declarations, and that drawing-tier rules are not owned by `BookUI`.

## Test aturan + simulasi balancing (Godot headless)

```bash
godot --headless --script res://tests/battle_sim.gd -- runs=100 accuracy=0.8
```

Bagian pertama memeriksa aturan GDD (Piercing, Fortified, Counter, Inked/Dried, New Ink, Ink carry-over,
Painted, slot tool, stack, evolve, difficulty, reset run). Exit code 1 kalau ada yang gagal.
Bagian kedua memainkan battle otomatis per room dan satu run penuh, lalu mencetak statistik balancing.

## Godot editor/runtime smoke test (must be run in Godot 4)

1. Import the folder containing `project.godot`; wait for asset import to finish.
2. Confirm the editor Output has no parse errors and no missing-resource errors.
3. Run the project. Main Menu should display the four fundamental drawing checkboxes.
4. Deselect all shapes and press **Mulai Run**; the menu should prevent starting and show a warning.
5. Select at least one shape and start; battle should load and draw the opening hand.
6. Play an offensive/defensive card, draw the requested shape, submit, and confirm the displayed tier/multiplier.
7. Test a Buff card at both sides of the 35% threshold; it should apply above/equal to 35% and MISS below 35%.
8. End turn; the enemy should act, player block should be consumed, and the next player turn should refill Ink Point and draw cards.
9. Complete one battle to verify the reward popup (card pick, tool pick, slot-full replace), then the Normal/Elite/Boss room choice.
10. Lose a battle and confirm the run-end popup resets the deck, tools, and Ink Droplet.
11. In the Battle scene editor, move a box inside the **Layout** node (e.g. `Hand`) and confirm the preview follows; run the game and confirm the same positions.
12. Drag a single-target card onto an enemy: the enemy highlights, the book rises/opens, the hand slides down; after drawing everything returns.

## Important boundary

The static validator is not a GDScript parser and does not replace running Godot. This update was parsed and smoke-tested headless in Godot 4.7.1 (menu, normal/elite/boss battle, card play, enemy turn, inventory, reward, room choice) and `tests/battle_sim.gd` passes; drawing with a real mouse still needs a manual check in the editor.
