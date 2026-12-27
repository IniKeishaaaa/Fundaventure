from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
errors = []

if not (ROOT / "project.godot").is_file():
    errors.append("project.godot missing")

main_scene_match = re.search(r'run/main_scene="([^"]+)"', (ROOT / "project.godot").read_text())
if not main_scene_match:
    errors.append("run/main_scene not configured")
else:
    scene_path = main_scene_match.group(1)
    if not (ROOT / scene_path.replace("res://", "")).is_file():
        errors.append(f"main scene missing: {scene_path}")

# No pass-only placeholder scripts should survive in the active script tree.
for script in (ROOT / "scripts").rglob("*.gd"):
    text = script.read_text(encoding="utf-8-sig", errors="replace")
    meaningful = [line.strip() for line in text.splitlines() if line.strip() and not line.strip().startswith("#")]
    if meaningful and len(meaningful) <= 4 and all((line.startswith("extends ") or line == "pass" or line.endswith(": pass")) for line in meaningful):
        errors.append(f"placeholder-only script: {script.relative_to(ROOT)}")

# Literal res:// paths in scripts/scenes must resolve. Dynamic %d paths are checked using 1, %s paths by glob.
for source in list((ROOT / "scripts").rglob("*.gd")) + list((ROOT / "scenes").rglob("*.tscn")):
    text = source.read_text(encoding="utf-8-sig", errors="replace")
    quoted = re.findall(r'"(res://[^"]+)"', text)
    loose = [] if source.suffix in (".tscn", ".tres") else re.findall(r'res://[^"\s]+', text)
    for raw in quoted + [x for x in loose if not any(q.startswith(x) for q in quoted)]:
        raw = raw.rstrip(").,:;")
        if "*" in raw or "<" in raw:
            continue  # pola glob / placeholder di komentar, bukan path asli
        rel = raw[6:]
        rel = rel.replace("%d", "1")
        # Dynamic %s paths: at least one matching file must exist.
        if "%s" in rel:
            if not list(ROOT.glob(rel.replace("%s", "*"))):
                errors.append(f"missing resource path in {source.relative_to(ROOT)}: {raw}")
            continue
        # Ignore a trailing slash only if the folder itself exists.
        target = ROOT / rel
        if raw.endswith("/"):
            ok = target.is_dir()
        else:
            ok = target.is_file()
        if not ok:
            errors.append(f"missing resource path in {source.relative_to(ROOT)}: {raw}")

# Drawing tier calculations must not depend on a UI-class static method.
class_names = {}
for source in (ROOT / "scripts").rglob("*.gd"):
    text = source.read_text(encoding="utf-8-sig", errors="replace")
    if "BookUI.tier_for(" in text:
        errors.append(f"UI-owned tier API still referenced: {source.relative_to(ROOT)}")
    for class_name in re.findall(r"^class_name\s+(\w+)", text, re.M):
        class_names.setdefault(class_name, []).append(source.relative_to(ROOT))

for class_name, owners in class_names.items():
    if len(owners) > 1:
        errors.append(f"duplicate class_name {class_name}: {owners}")

rules_path = ROOT / "scripts/features/drawing/drawing_rules.gd"
if rules_path.is_file():
    rules_text = rules_path.read_text(encoding="utf-8-sig", errors="replace")
    expected_tiers = ["0.90", "0.80", "0.60", "0.35", "0.00"]
    for threshold in expected_tiers:
        if f'"min": {threshold}' not in rules_text:
            errors.append(f"DrawingRules missing GDD accuracy tier threshold {threshold}")
else:
    errors.append("DrawingRules.gd missing")

if errors:
    print("STATIC VALIDATION FAILED")
    for error in errors:
        print(" -", error)
    sys.exit(1)

print("STATIC VALIDATION PASSED")
print("Project file, main scene, resource paths, active scripts, and drawing-rule ownership look consistent.")
print("Note: this does not replace Godot import/parse/runtime testing.")
