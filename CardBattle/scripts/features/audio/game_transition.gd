class_name GameTransition
extends RefCounted
## Pindah scene dengan transisi memudar (autoload SceneTransition). Kalau autoload tidak ada
## (tes headless), langsung pindah scene.

static func go(path: String) -> void:
	var tree := Engine.get_main_loop() as SceneTree
	if tree == null:
		return
	var st := tree.root.get_node_or_null("SceneTransition")
	if st != null:
		st.go(path)
	else:
		tree.change_scene_to_file(path)
