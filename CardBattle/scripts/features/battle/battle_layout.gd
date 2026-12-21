@tool
class_name BattleLayout
extends Control
## Panduan layout battle yang bisa diatur LANGSUNG DI EDITOR (tanpa kode).
## Node ini ada di scenes/battle/battle.tscn dengan nama "Layout". Tiap anaknya adalah kotak
## ReferenceRect (garis putus-putus, hanya terlihat di editor). Geser / ubah ukuran kotaknya
## di viewport 2D, simpan scene, dan UI battle mengikuti posisi kotak itu saat game berjalan.
##
##   PlayerArea     : tempat Nira (berdiri rata bawah, di tengah kotak)
##   EnemyArea      : tempat musuh berjajar (rata bawah = garis pijakan)
##   BookIdle       : buku agak tertutup (Bukuclose) saat memilih kartu
##     TabEndTurn / TabDiscard / TabInk / TabDeck : posisi & ukuran pita saat buku idle
##   BookDrawing    : buku terbuka (Bukuopen) saat menggambar
##     LeftPage / RightPage : halaman kartu terpilih & area menggambar
##     TabEndTurn / TabDiscard / TabInk / TabDeck : posisi & ukuran pita saat buku terbuka
##   Hand           : kartu di tangan (tinggi kotak = tinggi kartu, kartu ikut membesar/mengecil)
##   HandDrawing    : posisi kartu di tangan saat buku terbuka (turun, setengah keluar layar)
##   Message        : teks info giliran
##   FundalizedPile : tumpukan kartu Fundalized
##
## Kalau sebuah kotak dihapus, posisi bawaan (DEFAULTS) yang dipakai.

signal layout_changed

const DEFAULTS := {
	"PlayerArea": Rect2(290, 85, 340, 420),
	"EnemyArea": Rect2(980, 30, 820, 475),
	"BookIdle": Rect2(300, 605, 1320, 700),
	"BookIdle/TabInk": Rect2(-42, 101, 170, 92),
	"BookIdle/TabDeck": Rect2(-23, 322, 170, 92),
	"BookIdle/TabEndTurn": Rect2(1192, 94, 170, 92),
	"BookIdle/TabDiscard": Rect2(1206, 346, 170, 92),
	"BookDrawing": Rect2(448, 515, 1024, 575),
	"BookDrawing/LeftPage": Rect2(92, 92, 389, 356),
	"BookDrawing/RightPage": Rect2(543, 92, 389, 356),
	"BookDrawing/TabInk": Rect2(-116, 75, 170, 92),
	"BookDrawing/TabDeck": Rect2(-125, 414, 170, 92),
	"BookDrawing/TabEndTurn": Rect2(972, 69, 170, 92),
	"BookDrawing/TabDiscard": Rect2(979, 414, 170, 92),
	"Hand": Rect2(470, 760, 980, 290),
	"HandDrawing": Rect2(470, 990, 980, 290),
	"Message": Rect2(560, 24, 800, 40),
	"FundalizedPile": Rect2(1730, 770, 120, 240),
}

## Tampilkan gambar buku tipis-tipis di dalam kotak BookIdle / BookDrawing (hanya di editor),
## supaya halaman & pita mudah dicocokkan dengan gambarnya.
@export var show_book_preview := true:
	set(v):
		show_book_preview = v
		_update_previews()

var _emit_pending := false


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if not Engine.is_editor_hint():
		visible = false   # kotak panduan tidak pernah tampil / menghalangi klik saat game berjalan
		return
	_update_previews()
	_watch(self)


## Kotak dalam koordinat layar battle (1920x1080). path contoh "Hand" atau "BookIdle/TabInk".
## Untuk anak BookIdle / BookDrawing, posisi relatif ke kotak bukunya.
func rect(path: String) -> Rect2:
	var node := get_node_or_null(path) as Control
	if node == null:
		return DEFAULTS.get(path, Rect2())
	return Rect2(node.position, node.size)


## Rect tanpa node (dipakai kalau scene tidak punya node Layout).
static func default_rect(path: String) -> Rect2:
	return DEFAULTS.get(path, Rect2())


func _watch(node: Node) -> void:
	for child in node.get_children():
		if child is Control:
			var c := child as Control
			if not c.item_rect_changed.is_connected(_queue_changed):
				c.item_rect_changed.connect(_queue_changed)
			_watch(c)
	if not node.child_entered_tree.is_connected(_on_child_entered):
		node.child_entered_tree.connect(_on_child_entered)


func _on_child_entered(_n: Node) -> void:
	_watch.call_deferred(self)
	_queue_changed()


func _queue_changed() -> void:
	if _emit_pending:
		return
	_emit_pending = true
	_emit_changed.call_deferred()


func _emit_changed() -> void:
	_emit_pending = false
	layout_changed.emit()


func _update_previews() -> void:
	if not is_inside_tree():
		return
	for book in ["BookIdle", "BookDrawing"]:
		var prev := get_node_or_null(book + "/Preview") as CanvasItem
		if prev != null:
			prev.visible = show_book_preview and Engine.is_editor_hint()
