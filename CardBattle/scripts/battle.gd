@tool
extends Control

# ===== PENGATURAN (sesuai dokumen desain) =====
const BASE_INK := 3              # Ink poin dasar, di-reset tiap turn
const MAX_HAND := 15             # Maksimal kartu di tangan
const DRAW_PER_TURN := 5        # Jumlah kartu ditarik tiap turn (bebas kamu ubah)
const RESHUFFLE_THRESHOLD := 5   # Sisa kartu di deck <= ini -> discard pile balik ke deck

# Lebar area kartu di tangan. Dibuat sebatas lebar buku supaya tidak menabrak pita di kiri dan kanan.
# Kartu yang lebih banyak akan saling menumpuk. Besarkan angka ini kalau ingin kartu lebih renggang.
const HAND_WIDTH := 499.0

# ===== FONT =====
# Font dipasang ke semua teks (kartu, label player/musuh, tombol, pita buku).
# Ganti path ini kalau mau memakai font lain.
const GAME_FONT := "res://assets/fonts/PatrickHand-Regular.ttf"

# ===== EFEK GETAR KETIKA HIT =====
const SHAKE_ANGLE := 6.0          # derajat putaran maksimal pada karakter yang kena hit
const SHAKE_DURATION := 0.3       # lama getar karakter (detik)
const SHAKE_SCREEN_POWER := 5.0   # kekuatan getar layar (piksel). 0 = layar tidak bergetar
const SHAKE_SCREEN_MIN_DMG := 8   # getar layar hanya muncul kalau damage >= angka ini
const HIT_FLASH_COLOR := Color(1.0, 0.35, 0.35)  # warna kedip saat kena hit

# ===== BAR HP MUSUH =====
# Bingkai bar = gambar di folder barenemy. Isi bar = gambar Healt1-7 (folder healt, sama seperti player).
const ENEMY_BAR_FRAME := "res://assets/barbawah/Healt.PNG"   # dipakai bar musuh DAN bar player
const ENEMY_BAR_WIDTH := 200.0              # lebar bar musuh di layar
const ENEMY_FILL_POS := Vector2(0.05, 0.25) # posisi isi bar di dalam bingkai (persen: x, y)
const ENEMY_FILL_WIDTH := 0.9               # lebar isi bar (persen dari lebar bingkai)

# Area di dalam bingkai tempat isi bar (bagian merah yang terlihat) ditempatkan.
# Rect2(x, y, lebar, tinggi) dalam PERSEN ukuran bingkai. Tinggi hanya dipakai untuk menentukan titik tengah vertikal.
# Ingin bar lebih panjang? Besarkan lebar. Ingin geser? Ubah x / y.
const ENEMY_FILL_AREA := Rect2(0.03, 0.2, 0.94, 0.6)

# Ukuran gambar musuh, dan posisi bar HP musuh di atas kepalanya.
# ENEMY_BAR_OFFSET = geser tambahan dari posisi dasar (tepat di atas gambar, rata tengah).
# y lebih kecil = bar lebih naik, y lebih besar = bar lebih turun. x untuk geser kiri/kanan.
const ENEMY_VISUAL_SIZE := Vector2(160, 200)
const ENEMY_BAR_OFFSET := Vector2(0, -6)

# ===== STATUS EFFECT (sesuai GDD, bagian "Status effect") =====
const PIERCING_DECAY := 1         # stack Piercing berkurang segini tiap turn pemain berakhir
const FORTIFIED_REDUCE := 5       # dmg yang diterima shield berkurang segini per stack Fortified Shield
const COUNTER_PERCENT := 0.25     # Counter Atk: 25% dmg musuh dikembalikan per stack (hanya kalau punya shield)
const NEW_INK_HEAL := 5           # New Ink: heal segini per stack di awal turn berikutnya
const INKED_PERCENT := 0.05       # Inked: dmg yang diberikan -5% per stack
const DRIED_PERCENT := 0.05       # Dried Ink: shield yang didapat -5% per stack
const BUFF_KEYS := ["piercing", "fortified", "counter", "new_ink"]   # status yang dihitung sebagai "buff" player
const STATUS_NAMES := {
	"piercing": "Piercing", "fortified": "Fortified", "counter": "Counter", "new_ink": "New Ink",
	"inked": "Inked", "dried": "Dried Ink", "painted": "Painted",
}

# ===== DRAWING TOOL (angka efek, daftar tool ada di drawing_tool_db.gd) =====
const TOOL_DRIP_DMG := 8          # Drip Paint: dmg serangan lanjutan per stack
const TOOL_FILL_SHIELD := 10      # Fill Tool: shield per stack
const TOOL_COMBO_COUNT := 3       # Drip Paint / Fill Tool aktif tiap sekian kartu sejenis dalam satu turn
const TOOL_PENCIL_DMG := 5        # Pencil: +dmg tiap serangan (per stack)
const TOOL_PEN_DMG := 15          # Pen: +dmg tiap serangan (per stack)
const TOOL_REPEATABLE := ["new_ink_bottle", "spray_paint", "drip_paint", "fill_tool"]   # efek yang diulang oleh Undo

# ===== PILE FUNDALIZED (pojok kanan bawah) =====
const FUNDALIZED_PILE_MARGIN := Vector2(24, 24)   # jarak pile dari tepi kanan & bawah layar
const FUNDALIZED_PILE_Z := 6                      # di atas kartu di tangan (z 5)

# ===== MAIN MENU =====
# Kalau pola gambar belum dipilih di run ini, battle pindah ke main menu dulu (di sana pemain memilih pola).
# GANTI path ini sesuai lokasi scene main menu kamu (klik kanan scene > Copy Path).
const MENU_SCENE := "res://main_menu.tscn"

# ===== MUSUH / MAP =====
# Daftar musuh ada di GameAssets.enemy_list.
# Map yang dimainkan = GameAssets.selected_enemy_index (0 = map 1).
var enemy_index := 0

# ===== STATE KARTU =====
var deck: Array[CardData] = []      # Card in deck
var hand: Array[CardData] = []      # Card in hand
var discard: Array[CardData] = []   # Discard pile
var ink := BASE_INK

# ===== STATE BATTLE (sederhana, bisa kamu ganti nanti) =====
var player_hp := 50
var player_max_hp := 50
var player_block := 0
# Status effect player (piercing, fortified, counter, new_ink) dan debuff dari musuh (inked, dried)
var player_status := {"piercing": 0, "fortified": 0, "counter": 0, "new_ink": 0, "inked": 0, "dried": 0}
var passive_counter_turn := 0   # kartu Fundalized: +1 Counter tiap turn kalau punya shield
var passive_counter_hit := 0    # kartu Fundalized: +1 Counter tiap kena hit
var enemy_name := ""
var enemy_hp := 60
var enemy_max_hp := 60
var enemy_attack := 8
var enemy_status := {"inked": 0, "dried": 0, "painted": 0}
var game_over := false

# ===== STATE PEMILIHAN KARTU / BUKU =====
var pending_cards: Array[CardData] = []  # kartu yang sedang ada di buku
var hand_backup: Array[CardData] = []    # isi tangan sebelum buku dibuka (untuk Batal)
var fundalized_pile: Array[CardData] = []   # kartu Fundalized yang sudah dipakai di room ini (tidak kembali ke deck)
var turn_number := 0           # turn ke berapa di battle ini (untuk tool yang aktif tiap 2 turn)
var _off_played := 0           # jumlah kartu ofensif dipakai di turn ini (Drip Paint)
var _def_played := 0           # jumlah kartu defensif dipakai di turn ini (Fill Tool)
var _boost_text := ""          # info boost tool gambar terakhir (untuk pesan)
var tool_label: Label          # daftar drawing tool yang dimiliki (kiri atas)
var busy := false                          # true selagi efek kartu diproses (menunggu popup pilih kartu)
var _pile_popup: Control                   # popup daftar pile yang sedang terbuka
var fundalized_ui: Control                 # tombol pile Fundalized di pojok kanan bawah
var fundalized_pile_view: PileUI           # tampilan pile (jumlah kartu)

# ===== NODE UI =====
var hp_bar: ProgressBar          # bar cadangan (dipakai kalau gambar health tidak ada)
var health_rect: TextureRect     # bar health dari gambar
var shield_rect: TextureRect     # bar shield dari gambar
var health_width := 0.0
var shield_width := 0.0
var player_label: Label
var enemy_label: Label
var message_label: Label
var hand_box: HBoxContainer
var restart_button: Button
# (tidak ada tombol Buka Buku: buku terbuka otomatis)     # tombol "Buka Buku" (muncul setelah ada kartu dipilih)
var enemy_box: VBoxContainer
var enemy_visual: Control
var player_visual: Control       # gambar karakter player (target VFX)
var enemy_bar: Control           # bar HP musuh (bingkai + isi)
var enemy_bar_fill: TextureRect  # isi bar HP musuh (gambar berganti sesuai persentase)
var book: BookUI                 # buku (tertutup saat idle, terbuka saat menggambar)
var droplet_label: Label         # jumlah ink droplet (pojok kanan atas)

# ===== ALAT EDITOR: UBAH UI BUATAN SCRIPT JADI NODE SCENE =====
# Centang "Bake To Scene" di Inspector, lalu simpan scene (Ctrl+S).
# Setelah itu semua node UI muncul di Scene tree dan bisa digeser/diubah ukurannya di viewport.
# "Unbake To Scene" mengembalikan ke mode lama (UI dibangun script lagi).
@export_group("Alat Editor")
@export var bake_to_scene := false:
	set(v):
		if v and Engine.is_editor_hint() and is_inside_tree():
			_bake_to_scene.call_deferred()
@export var unbake_to_scene := false:
	set(v):
		if v and Engine.is_editor_hint() and is_inside_tree():
			_unbake_to_scene.call_deferred()
@export_storage var baked := false   # tersimpan di scene, tidak tampil di Inspector

# ===== STATE EFEK GETAR =====
var _shake_tweens := {}          # target -> tween getar yang sedang berjalan
var _screen_shake_tween: Tween
var _screen_base_position := Vector2.ZERO


func _ready() -> void:
	if not Engine.is_editor_hint():
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		GameAssets.load_progress()   # Baca progres map yang tersimpan
		if not GameAssets.shapes_chosen:
			if ResourceLoader.exists(MENU_SCENE):
				# Belum memilih pola: ke main menu dulu (battle tidak tampil), nanti kembali ke sini
				get_tree().change_scene_to_file.call_deferred(MENU_SCENE)
				return
			# Path salah / scene belum dibuat: battle tetap jalan dengan semua pola aktif
			push_error("Battle: scene main menu tidak ditemukan di '%s'. Cek konstanta MENU_SCENE di battle.gd." % MENU_SCENE)
			GameAssets.shapes_chosen = true
	_screen_base_position = position
	_apply_font()
	_load_enemy_stats(GameAssets.selected_enemy_index)
	if baked and get_child_count() > 0:
		_bind_baked_ui()   # UI sudah jadi node scene: cukup hubungkan referensinya
	else:
		_build_ui()        # belum di-bake: script yang membangun UI seperti biasa
	_connect_pile_buttons()
	_build_fundalized_pile()
	deck = CardDatabase.build_starter_deck()
	_add_loot_cards_to_deck()
	deck.shuffle()
	_start_turn()


# Kartu hasil loot dari battle sebelumnya ikut masuk deck.
func _add_loot_cards_to_deck() -> void:
	LootStore.load_data()
	for card_name in LootStore.cards:
		# Kartu baru supaya tiap kartu loot adalah objek sendiri. Nama yang sudah tidak ada diabaikan.
		var c := CardDatabase.find_by_name(card_name)
		if c != null:
			deck.append(c)


# Pasang font ke semua teks (kartu, label player, tombol, pita buku).
# Semua UI dibuat sebagai anak node ini, jadi otomatis ikut tema ini.
func _apply_font() -> void:
	var font: Font = load(GAME_FONT)
	if font == null:
		return
	var t := Theme.new()
	t.default_font = font
	theme = t


# ============================================================
# MUSUH
# ============================================================
func _load_enemy_stats(index: int) -> void:
	enemy_index = clampi(index, 0, GameAssets.enemy_list.size() - 1)
	var e: Dictionary = GameAssets.enemy_list[enemy_index]
	enemy_name = e["name"]
	enemy_max_hp = e["hp"]
	enemy_hp = enemy_max_hp
	enemy_attack = e["attack"]
	enemy_status = {"inked": 0, "dried": 0, "painted": 0}


# ============================================================
# BAKE: UI BUATAN SCRIPT -> NODE SCENE (supaya bisa diatur dari editor)
# ============================================================
func _bake_to_scene() -> void:
	var root := get_tree().edited_scene_root
	if root == null or baked or get_child_count() == 0:
		return
	_set_owner_recursive(self, root)
	baked = true
	notify_property_list_changed()
	print("[Battle] UI sudah jadi node scene. Simpan scene (Ctrl+S), lalu geser node-nya di viewport.")


# Memberi "owner" ke tiap node supaya ikut tersimpan di file scene.
func _set_owner_recursive(node: Node, root: Node) -> void:
	for child in node.get_children():
		if str(child.name).contains("@"):
			child.name = child.get_class()   # nama otomatis "@..." tidak aman disimpan
		child.owner = root
		if child == book or child == hand_box:
			continue   # isi buku & kartu di tangan selalu dibuat ulang oleh script
		_set_owner_recursive(child, root)


func _unbake_to_scene() -> void:
	if not baked:
		return
	for child in get_children():
		remove_child(child)
		child.queue_free()
	hp_bar = null
	health_rect = null
	shield_rect = null
	baked = false
	notify_property_list_changed()
	_build_ui()
	_refresh_all()
	print("[Battle] Kembali ke mode lama: UI dibangun oleh script.")


# Beri nama tetap ke node penting (dipakai untuk mencarinya lagi setelah di-bake).
func _name_nodes() -> void:
	message_label.name = "MessageLabel"
	enemy_box.get_parent().name = "Stage"
	enemy_box.name = "EnemyBox"
	enemy_visual.name = "EnemyVisual"
	enemy_label.name = "EnemyLabel"
	enemy_bar.name = "EnemyBar"
	enemy_bar_fill.name = "EnemyBarFill"
	player_visual.get_parent().name = "PlayerBox"
	player_visual.name = "PlayerVisual"
	player_label.name = "PlayerLabel"
	hand_box.name = "HandBox"
	book.name = "Book"
	restart_button.name = "RestartButton"
	if health_rect != null:
		health_rect.name = "HealthBar"
		health_rect.get_parent().name = "Bars"
		health_rect.get_parent().get_parent().name = "PlayerHUD"
	if shield_rect != null:
		shield_rect.name = "ShieldBar"
	if hp_bar != null and hp_bar.is_inside_tree():
		hp_bar.name = "HpBar"


# Pengganti _build_ui() kalau UI sudah di-bake: cari node berdasarkan nama.
func _bind_baked_ui() -> void:
	message_label = find_child("MessageLabel", true, false) as Label
	enemy_box = find_child("EnemyBox", true, false) as VBoxContainer
	enemy_visual = find_child("EnemyVisual", true, false) as Control
	enemy_label = find_child("EnemyLabel", true, false) as Label
	enemy_bar = find_child("EnemyBar", true, false) as Control
	enemy_bar_fill = find_child("EnemyBarFill", true, false) as TextureRect
	player_visual = find_child("PlayerVisual", true, false) as Control
	player_label = find_child("PlayerLabel", true, false) as Label
	hand_box = find_child("HandBox", true, false) as HBoxContainer
	book = find_child("Book", true, false) as BookUI
	restart_button = find_child("RestartButton", true, false) as Button
	health_rect = find_child("HealthBar", true, false) as TextureRect
	shield_rect = find_child("ShieldBar", true, false) as TextureRect
	hp_bar = find_child("HpBar", true, false) as ProgressBar
	if hp_bar == null:
		hp_bar = ProgressBar.new()   # cadangan tersembunyi, tidak dimasukkan ke scene
		hp_bar.visible = false
	# Lebar bar dibaca dari node (diisi saat bake)
	health_width = health_rect.custom_minimum_size.x if health_rect != null else 0.0
	shield_width = shield_rect.custom_minimum_size.x if shield_rect != null else 0.0

	# Gambar musuh harus sesuai map yang sedang dimainkan, jadi diganti saat game berjalan
	# (di editor dibiarkan supaya node scene tidak berubah).
	if not Engine.is_editor_hint():
		var fresh := _make_enemy_visual()
		fresh.name = "EnemyVisual"
		var parent := enemy_visual.get_parent()
		var idx := enemy_visual.get_index()
		enemy_visual.remove_child(enemy_bar)
		parent.remove_child(enemy_visual)
		enemy_visual.queue_free()
		parent.add_child(fresh)
		parent.move_child(fresh, idx)
		fresh.add_child(enemy_bar)
		enemy_visual = fresh

	# Buku dibangun isinya oleh script, lalu sinyalnya dihubungkan
	book.setup()
	book.confirmed.connect(_on_book_confirmed)
	book.cancelled.connect(_on_book_cancelled)
	book.skip_pressed.connect(_on_end_turn_pressed)
	restart_button.pressed.connect(func(): get_tree().reload_current_scene())


func _make_enemy_visual() -> Control:
	var e: Dictionary = GameAssets.enemy_list[enemy_index]
	return GameAssets.make_visual(e["image"], e["color"], ENEMY_VISUAL_SIZE)


# ============================================================
# ALUR TURN
# ============================================================
func _start_turn() -> void:
	turn_number += 1
	_off_played = 0
	_def_played = 0
	ink = _max_ink()  # Ink kembali ke 3 tiap turn (+ Ink Bottle)
	# New Ink: heal di awal turn berikutnya, stack habis terpakai
	var heal := int(player_status["new_ink"]) * NEW_INK_HEAL
	if heal > 0:
		player_hp = mini(player_max_hp, player_hp + heal)
		player_status["new_ink"] = 0
		_fx_number(player_visual, "+%d HP" % heal)
	# Drawing tool yang aktif di awal turn
	if not Engine.is_editor_hint():
		_trigger_tool("new_ink_bottle")
		if turn_number % 2 == 0:
			_trigger_tool("eraser")
			_trigger_tool("spray_paint")
	var extra := LootStore.count_tool("swift_hand") if turn_number == 1 else 0   # Swift Hand: tarik lebih banyak di turn pertama
	_draw_cards(DRAW_PER_TURN + extra)
	_show_message("Map %d - Giliran kamu" % (enemy_index + 1))
	_refresh_all()


func _on_end_turn_pressed() -> void:
	if game_over:
		return
	if busy or (book != null and book.is_open):
		return
	# Kartu di tangan masuk discard pile, kecuali kartu Remained yang tetap di tangan
	var kept: Array[CardData] = []
	for c in hand:
		if c.remained:
			c.held_turns += 1
			c.ink_cost = maxi(0, c.base_cost - int(c.fx.get("held_cost", 0)) * c.held_turns)
			kept.append(c)
		else:
			c.reset_runtime()
			discard.append(c)
	hand = kept
	# Kartu Fundalized "Balas Tetap": +Counter tiap turn kalau punya shield
	if passive_counter_turn > 0 and player_block > 0:
		player_status["counter"] = int(player_status["counter"]) + passive_counter_turn
	# Piercing dikonsumsi tiap turn pemain berakhir
	player_status["piercing"] = maxi(0, int(player_status["piercing"]) - PIERCING_DECAY)
	_enemy_turn()
	if game_over:
		_refresh_all()
		return
	_start_turn()


func _enemy_turn() -> void:
	# Painted: giliran musuh dilewati (tidak bisa ditumpuk)
	if int(enemy_status["painted"]) > 0:
		enemy_status["painted"] = 0
		_fx_number(enemy_visual, "SKIP")
		return
	# Inked: dmg musuh -5% per stack
	var raw := maxi(0, roundi(enemy_attack * (1.0 - INKED_PERCENT * int(enemy_status["inked"]))))
	var had_shield := player_block > 0
	var dmg := raw
	# Fortified Shield: dmg yang diterima shield berkurang (hanya kalau punya shield)
	if had_shield:
		dmg = maxi(0, dmg - FORTIFIED_REDUCE * int(player_status["fortified"]))
	var absorbed := mini(player_block, dmg)
	var taken := dmg - absorbed
	player_hp = maxi(0, player_hp - taken)
	player_block = 0
	if taken > 0:
		_fx_attack(player_visual, taken)   # VFX + getar + angka damage di player
	if absorbed > 0:
		_fx_shield(player_visual)          # VFX: block menahan serangan
		if taken == 0:
			_fx_number(player_visual, "0") # semua serangan tertahan
	# Counter Atk: kembalikan 25% dmg musuh per stack, hanya kalau tadi punya shield
	var counter := int(player_status["counter"])
	if had_shield and counter > 0:
		var reflect := roundi(raw * COUNTER_PERCENT * counter)
		if reflect > 0:
			enemy_hp = maxi(0, enemy_hp - reflect)
			_fx_attack(enemy_visual, reflect)
	# Kartu Fundalized "Balas Dendam": +1 Counter tiap kena serangan
	if passive_counter_hit > 0:
		player_status["counter"] = int(player_status["counter"]) + passive_counter_hit
	_check_end()


# ============================================================
# DECK / HAND / DISCARD
# ============================================================
func _draw_cards(count: int) -> Array[CardData]:
	# Aturan: kalau sisa deck <= 5, discard pile balik ke deck lalu dikocok,
	# sehingga kartu yang ditarik ke tangan acak dari hasil discard pile.
	var drawn: Array[CardData] = []
	if deck.size() <= RESHUFFLE_THRESHOLD:
		_recycle_discard()
	for i in count:
		if deck.is_empty():
			_recycle_discard()
			if deck.is_empty():
				break
		var card: CardData = deck.pop_back()
		if hand.size() < MAX_HAND:
			hand.append(card)
			drawn.append(card)
		else:
			discard.append(card)  # Tangan penuh (15): kartu langsung terbuang
	return drawn


func _recycle_discard() -> void:
	if discard.is_empty():
		return
	deck.append_array(discard)
	discard.clear()
	deck.shuffle()


# ============================================================
# PILIH KARTU -> BUKU TERBUKA -> GAMBAR -> SELESAI
# Satu kartu = satu gambar. Klik kartu, buku langsung terbuka untuk kartu itu saja.
# ============================================================
func _on_card_pressed(card_ui: CardUI) -> void:
	if game_over or busy or book == null or book.is_open:
		return
	var card := card_ui.data
	if card.ink_cost > ink:
		_show_message("Ink poin tidak cukup!")
		return
	# Kartu keluar dari tangan sementara, buku dibuka untuk kartu ini saja
	hand_backup = hand.duplicate()
	pending_cards.assign([card])
	hand.erase(card)
	book.set_skip_enabled(false)
	book.open(pending_cards)
	hand_box.visible = false   # kartu di tangan disembunyikan selama buku terbuka (supaya tidak mengintip di bawah buku)
	_show_message("Gambar bentuknya di halaman kanan, lalu tekan Selesai")
	_refresh_all()


# score = akurasi gambar 0.0 - 1.0. Tier-nya (Perfect!, Keep it up!, ...) menentukan persen efek kartu (lihat BookUI.TIERS)
func _on_book_confirmed(score: float) -> void:
	busy = true
	hand_box.visible = true
	var tier := BookUI.tier_for(score)
	var cards := pending_cards.duplicate()
	pending_cards.clear()
	var result := ""
	var boost := _roll_shape_boost(book.current_shape)   # tool compass / ruler: efek kartu x2 / x3
	for card in cards:
		ink -= card.ink_cost
		_refresh_all()
		result = await _apply_effect(card, score, boost)   # bisa menunggu popup pilih kartu
		_count_card_for_tools(card)
		if card.fundalized:
			fundalized_pile.append(card)   # Fundalized: tidak masuk discard, tidak kembali ke deck
		else:
			card.reset_runtime()
			discard.append(card)           # Kartu yang dipakai masuk discard pile
	busy = false
	_check_end()
	if not game_over:
		if result == "MISS":
			_show_message("%s  Buff gagal (MISS)" % tier["label"])
		else:
			_show_message("%s  Efek kartu %d%%%s" % [tier["label"], roundi(float(tier["mult"]) * 100.0), _boost_text])
		book.set_skip_enabled(true)
	_refresh_all()


func _on_book_cancelled() -> void:
	hand_box.visible = true
	hand = hand_backup.duplicate()   # kartu kembali ke tangan seperti semula
	pending_cards.clear()
	book.set_skip_enabled(true)
	_show_message("Map %d - Giliran kamu" % (enemy_index + 1))
	_refresh_all()


# Efek kartu dikali persen tier akurasi (GDD "Drawing effect"):
# ofensif/defensif/debuff mengikuti persen tier, kartu buff tidak berubah tapi MISS kalau akurasi < BUFF_MISS_BELOW.
# Fungsi ini coroutine karena beberapa kartu menunggu pemain memilih kartu (buang / ubah cost).
# Daftar kunci efek ada di card_database.gd.
func _apply_effect(card: CardData, score: float, boost: int = 1) -> String:
	var mult := float(BookUI.tier_for(score)["mult"])
	var fx: Dictionary = card.fx
	var is_buff := card.type == CardData.Type.BUFF
	if is_buff and score < BookUI.BUFF_MISS_BELOW:
		_fx_number(player_visual, "MISS")
		return "MISS"
	var eff_scale := (1.0 if is_buff else mult) * boost

	# 1. Buang kartu dari tangan (Coret Brutal, Dinding Kurban)
	var discarded := 0
	if fx.has("discard"):
		discarded = await _discard_from_hand(int(fx["discard"]))

	# 2. Damage ke musuh. Inked pada player: dmg -5% per stack
	var deals_dmg := false
	for k in fx:
		if str(k).begins_with("dmg"):
			deals_dmg = true
	if deals_dmg:
		var d := int(fx.get("dmg", 0))
		d += int(fx.get("held_dmg", 0)) * card.held_turns
		d += int(fx.get("dmg_per_shield_card", 0)) * _count_in_hand(CardData.Type.DEFENSIVE)
		d += int(fx.get("dmg_per_piercing", 0)) * int(player_status["piercing"])
		d += int(fx.get("dmg_per_inked", 0)) * int(enemy_status["inked"])
		d += int(fx.get("dmg_per_dried", 0)) * int(enemy_status["dried"])
		if fx.has("dmg") and fx.has("discard_bonus"):
			d += int(fx["discard_bonus"]) * discarded
		d = maxi(0, roundi(d * eff_scale * (1.0 - INKED_PERCENT * int(player_status["inked"]))))
		if d > 0:
			d += LootStore.count_tool("pencil") * TOOL_PENCIL_DMG + LootStore.count_tool("pen") * TOOL_PEN_DMG   # Pencil / Pen
		_damage_enemy(d)

	# 3. Shield. Dried Ink pada player: shield -5% per stack
	if fx.has("shield") or fx.has("held_shield") or fx.has("shield_per_offensive_card") or fx.has("shield_per_fortified"):
		var sh := int(fx.get("shield", 0))
		sh += int(fx.get("held_shield", 0)) * card.held_turns
		sh += int(fx.get("shield_per_offensive_card", 0)) * _count_in_hand(CardData.Type.OFFENSIVE)
		sh += int(fx.get("shield_per_fortified", 0)) * int(player_status["fortified"])
		if not fx.has("dmg") and fx.has("discard_bonus"):
			sh += int(fx["discard_bonus"]) * discarded
		sh = maxi(0, roundi(sh * eff_scale * (1.0 - DRIED_PERCENT * int(player_status["dried"]))))
		player_block += sh
		_fx_shield(player_visual, sh)

	# 4. Stack status ke player
	for key in BUFF_KEYS:
		if not fx.has(key):
			continue
		var n := int(fx[key]) * boost
		if key == "fortified" and player_block > 0:
			n += int(fx.get("fortified_if_shield", 0))
		if key == "new_ink" and player_hp * 2 < player_max_hp:
			n += int(fx.get("new_ink_low_hp", 0))
		player_status[key] = int(player_status[key]) + n
		_fx_number(player_visual, "+%d %s" % [n, STATUS_NAMES[key]])

	# 5. Stack debuff ke musuh (dikali persen akurasi, minimal 1)
	for key in ["inked", "dried"]:
		if fx.has(key):
			var n := maxi(1, roundi(int(fx[key]) * eff_scale))
			enemy_status[key] = int(enemy_status[key]) + n
			_fx_number(enemy_visual, "+%d %s" % [n, STATUS_NAMES[key]])

	# 6. Buff khusus
	if fx.has("burst_buffs"):
		# Kumpulkan semua stack buff jadi damage, lalu semua buff dihapus
		var stacks := 0
		for key in BUFF_KEYS:
			stacks += int(player_status[key])
			player_status[key] = 0
		_damage_enemy(stacks * int(fx["burst_buffs"]))
	if fx.has("double_buffs"):
		for key in BUFF_KEYS:
			player_status[key] = int(player_status[key]) * 2
	if fx.has("shield_tax"):
		player_block = maxi(0, player_block - roundi(player_block * float(fx["shield_tax"])))
	if fx.has("ink"):
		ink += int(fx["ink"])
	match str(fx.get("passive", "")):
		"counter_each_turn":
			passive_counter_turn += 1
		"counter_on_hit":
			passive_counter_hit += 1

	# 7. Tarik kartu
	if fx.has("draw"):
		var drawn := _draw_cards(int(fx["draw"]))
		if fx.has("draw_bonus_type"):
			var want := CardData.Type.OFFENSIVE if str(fx["draw_bonus_type"]) == "offensive" else CardData.Type.DEFENSIVE
			for c in drawn:
				if c.type == want:
					_draw_cards(1)
					break
		if fx.has("draw_discard"):
			await _discard_from_hand(int(fx["draw_discard"]))

	# 8. Pilih kartu: ink cost jadi 0
	if fx.has("zero_cost_pick") and not hand.is_empty():
		var chosen := await _pick_from_hand("Pilih 1 kartu: ink cost jadi 0", 1)
		for c in chosen:
			c.ink_cost = 0
	return ""


# ============================================================
# DRAWING TOOL
# ============================================================
func _max_ink() -> int:
	return BASE_INK + LootStore.count_tool("ink_bottle")   # Ink Bottle: +1 ink poin per stack


# Tool gambar (Compass, Ruler, Triangle Ruler): peluang melipatgandakan efek kartu sesuai bentuk yang digambar.
# Mengembalikan pengali (1 = tidak aktif). Teks info disimpan di _boost_text.
func _roll_shape_boost(shape: String) -> int:
	_boost_text = ""
	var best := 1
	var best_name := ""
	for id in DrawingToolDB.TOOLS:
		var def: Dictionary = DrawingToolDB.TOOLS[id]
		var n := LootStore.count_tool(id)
		if n <= 0 or not def.has("shapes") or not (def["shapes"] as Array).has(shape):
			continue
		var stacks: float = 1.0 if def.get("evolved", false) else float(n)
		var chance: float = float(def["boost_chance"]) * stacks
		if randf() < chance and int(def["boost_mult"]) > best:
			best = int(def["boost_mult"])
			best_name = str(def["name"])
	if best > 1:
		_boost_text = "  x%d (%s)" % [best, best_name]
		_fx_number(player_visual, "x%d %s" % [best, best_name])
	return best


# Hitung kartu yang dipakai untuk tool Drip Paint (3 ofensif) dan Fill Tool (3 defensif) dalam satu turn
func _count_card_for_tools(card: CardData) -> void:
	if card.type == CardData.Type.OFFENSIVE:
		_off_played += 1
		if _off_played >= TOOL_COMBO_COUNT:
			_off_played = 0
			_trigger_tool("drip_paint")
	elif card.type == CardData.Type.DEFENSIVE:
		_def_played += 1
		if _def_played >= TOOL_COMBO_COUNT:
			_def_played = 0
			_trigger_tool("fill_tool")


# Jalankan efek tool. Kalau punya Undo, efek yang bisa diulang terpicu sekali lagi.
func _trigger_tool(id: String) -> void:
	if LootStore.count_tool(id) <= 0 or game_over:
		return
	_tool_effect(id)
	if TOOL_REPEATABLE.has(id) and LootStore.count_tool("undo") > 0:
		_tool_effect(id)


func _tool_effect(id: String) -> void:
	var n := mini(LootStore.count_tool(id), int(DrawingToolDB.get_def(id).get("max_stack", 99)))
	match id:
		"new_ink_bottle":
			player_status["new_ink"] = int(player_status["new_ink"]) + n
		"eraser":
			if int(player_status["inked"]) > 0 or int(player_status["dried"]) > 0:
				player_status["inked"] = 0
				player_status["dried"] = 0
				_fx_number(player_visual, "Eraser")
		"spray_paint":
			enemy_status["inked"] = int(enemy_status["inked"]) + n
			_fx_number(enemy_visual, "+%d Inked" % n)
		"drip_paint":
			_damage_enemy(TOOL_DRIP_DMG * n)
			_check_end()
		"fill_tool":
			player_block += TOOL_FILL_SHIELD * n
			_fx_shield(player_visual, TOOL_FILL_SHIELD * n)


# Daftar drawing tool di kiri atas (di bawah HUD). Hanya dibuat saat game berjalan.
func _update_tool_label() -> void:
	if Engine.is_editor_hint():
		return
	if tool_label == null or not is_instance_valid(tool_label):
		tool_label = Label.new()
		tool_label.name = "ToolLabel"
		tool_label.add_theme_font_size_override("font_size", 15)
		tool_label.z_index = 2
		add_child(tool_label)
		tool_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
		tool_label.offset_left = 12
		tool_label.offset_top = 150
	LootStore.load_data()
	var lines: Array[String] = []
	var tips: Array[String] = []
	var seen := {}
	for id in LootStore.tools:
		if seen.has(id) or not DrawingToolDB.TOOLS.has(id):
			continue
		seen[id] = true
		var n := LootStore.count_tool(id)
		var def := DrawingToolDB.get_def(id)
		lines.append(def["name"] if n <= 1 else "%s x%d" % [def["name"], n])
		tips.append("%s: %s" % [def["name"], def["desc"]])
	if lines.is_empty():
		tool_label.text = ""
		tool_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		return
	tool_label.text = "Drawing Tool\n" + "\n".join(lines)
	tool_label.tooltip_text = "\n".join(tips)
	tool_label.mouse_filter = Control.MOUSE_FILTER_STOP   # supaya tooltip muncul


func _damage_enemy(amount: int) -> void:
	# Piercing mengabaikan perisai musuh. Saat ini musuh belum punya shield, jadi dmg langsung ke HP.
	enemy_hp = maxi(0, enemy_hp - amount)
	_fx_attack(enemy_visual, amount)   # VFX: tebasan + getar + angka damage di musuh


func _count_in_hand(t: CardData.Type) -> int:
	var n := 0
	for c in hand:
		if c.type == t:
			n += 1
	return n


# Popup pilih kartu dari tangan. Mengembalikan kartu yang dipilih.
func _pick_from_hand(title_text: String, count: int) -> Array:
	var popup := CardPickPopup.new()
	add_child(popup)
	popup.setup(title_text, hand, count)
	var chosen: Array = await popup.picked
	return chosen


# Buang n kartu dari tangan ke discard pile. Kalau kartu di tangan <= n, semuanya langsung dibuang.
# Mengembalikan jumlah kartu yang dibuang.
func _discard_from_hand(n: int) -> int:
	n = mini(n, hand.size())
	if n <= 0:
		return 0
	var chosen: Array
	if hand.size() <= n:
		chosen = hand.duplicate()
	else:
		chosen = await _pick_from_hand("Buang %d kartu" % n, n)
	for c in chosen:
		hand.erase(c)
		c.reset_runtime()
		discard.append(c)
	_refresh_all()
	return chosen.size()


# ============================================================
# POPUP PILE (Card in deck, Discard pile, Fundalized)
# ============================================================
func _connect_pile_buttons() -> void:
	if book == null:
		return
	book.deck_pressed.connect(func(): _open_pile_popup("Card in deck", deck, "Urutan kartu diacak"))
	book.discard_pressed.connect(func(): _open_pile_popup("Discard pile", discard, "Kembali ke deck saat deck hampir habis"))


func _open_pile_popup(title_text: String, cards: Array, note: String = "") -> void:
	if busy or book == null or book.is_open:
		return
	if _pile_popup != null and is_instance_valid(_pile_popup):
		return
	var popup := PilePopup.new()
	add_child(popup)
	popup.setup(title_text, cards, note)
	_pile_popup = popup


# Pile Fundalized di pojok kanan bawah. Hanya dibuat saat game berjalan (bukan di editor).
func _build_fundalized_pile() -> void:
	if Engine.is_editor_hint():
		return
	if fundalized_ui != null and is_instance_valid(fundalized_ui):
		return
	var btn := Button.new()
	btn.name = "FundalizedPile"
	btn.focus_mode = Control.FOCUS_NONE
	var empty := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(state, empty)
	btn.custom_minimum_size = CardUI.CARD_SIZE
	btn.tooltip_text = "Fundalized: kartu yang hanya bisa dimainkan sekali tiap room. Klik untuk melihat isinya."
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	btn.z_index = FUNDALIZED_PILE_Z
	add_child(btn)
	btn.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	btn.offset_right = -FUNDALIZED_PILE_MARGIN.x
	btn.offset_left = btn.offset_right - CardUI.CARD_SIZE.x
	btn.offset_bottom = -FUNDALIZED_PILE_MARGIN.y
	btn.offset_top = btn.offset_bottom - CardUI.CARD_SIZE.y
	btn.pressed.connect(func(): _open_pile_popup("Fundalized", fundalized_pile, "Dimainkan sekali per room. Tidak kembali ke deck"))
	fundalized_pile_view = PileUI.new()
	btn.add_child(fundalized_pile_view)
	fundalized_pile_view.setup("Fundalized", 0, CardUI.FUNDALIZED_COLOR)
	fundalized_ui = btn


# ============================================================
# VFX (hitam putih, lihat BattleVFX.gd)
# ============================================================
func _center_of(c: Control) -> Vector2:
	return c.get_global_rect().get_center()


# amount >= 0: angka damage ("-6") ikut muncul di target
func _fx_attack(target: Control, amount: int = -1) -> void:
	if target == null:
		return
	BattleVFX.attack(self, _center_of(target))
	_hit_shake(target)                  # getar + kedip merah (ada di bawah, tidak tergantung BattleVFX)
	if amount >= SHAKE_SCREEN_MIN_DMG:
		_shake_screen(SHAKE_SCREEN_POWER)   # serangan besar: layar ikut bergetar
	if amount >= 0:
		BattleVFX.number(self, _center_of(target), "-%d" % amount)


# amount > 0: angka block ("+10") ikut muncul di target
func _fx_shield(target: Control, amount: int = -1) -> void:
	if target == null:
		return
	BattleVFX.shield(self, _center_of(target))
	if amount > 0:
		BattleVFX.number(self, _center_of(target), "+%d" % amount)


func _fx_number(target: Control, text: String) -> void:
	if target == null:
		return
	BattleVFX.number(self, _center_of(target), text)


# ============================================================
# EFEK GETAR KETIKA HIT
# Karakter ada di dalam VBoxContainer, dan container selalu mengembalikan "position".
# Karena itu getarnya memakai rotation (tidak diatur container), bukan position.
# ============================================================
func _hit_shake(target: Control) -> void:
	if target == null or not target.is_inside_tree():
		return
	# Hentikan getar sebelumnya di target yang sama supaya tidak bertumpuk
	if _shake_tweens.has(target):
		var old: Tween = _shake_tweens[target]
		if old != null and old.is_valid():
			old.kill()
	var pivot := target.size
	if pivot.x <= 0.0 or pivot.y <= 0.0:
		pivot = target.custom_minimum_size
	target.pivot_offset = pivot / 2.0
	target.rotation = 0.0
	target.self_modulate = Color.WHITE   # self_modulate: hanya gambar target yang berkedip, bar HP (anak node) tidak ikut merah

	var tw := target.create_tween()
	_shake_tweens[target] = tw
	# Kedip merah singkat berjalan bersamaan dengan getar
	tw.set_parallel(true)
	tw.tween_property(target, "self_modulate", HIT_FLASH_COLOR, 0.05)
	tw.tween_property(target, "self_modulate", Color.WHITE, 0.2).set_delay(0.05)
	# Getar kiri-kanan, makin lama makin kecil
	var steps := 6
	var step_time := SHAKE_DURATION / steps
	for i in steps:
		var falloff := 1.0 - float(i) / steps
		var dir := 1.0 if i % 2 == 0 else -1.0
		tw.tween_property(target, "rotation", deg_to_rad(SHAKE_ANGLE) * falloff * dir, step_time).set_delay(step_time * i)
	tw.tween_property(target, "rotation", 0.0, 0.05).set_delay(SHAKE_DURATION)
	tw.finished.connect(func():
		if is_instance_valid(target):
			target.rotation = 0.0
			target.self_modulate = Color.WHITE
		_shake_tweens.erase(target))


# Getar seluruh layar (node ini bukan anak container, jadi aman memakai position)
func _shake_screen(power: float = 5.0) -> void:
	if power <= 0.0 or not is_inside_tree():
		return
	if _screen_shake_tween != null and _screen_shake_tween.is_valid():
		_screen_shake_tween.kill()
	position = _screen_base_position
	_screen_shake_tween = create_tween()
	for i in 5:
		var falloff := 1.0 - float(i) / 5.0
		var off := Vector2(randf_range(-power, power), randf_range(-power, power)) * falloff
		_screen_shake_tween.tween_property(self, "position", _screen_base_position + off, 0.03)
	_screen_shake_tween.tween_property(self, "position", _screen_base_position, 0.03)


func _check_end() -> void:
	if game_over:
		return
	if enemy_hp <= 0:
		_finish("MENANG!", true)
	elif player_hp <= 0:
		_finish("KALAH...", false)


func _finish(text: String, won: bool) -> void:
	game_over = true
	book.set_skip_enabled(false)
	if won:
		if GameAssets.is_last_stage():
			# Semua map sudah selesai: progres balik ke map 1
			GameAssets.reset_progress()
			text += " Semua map selesai!"
			restart_button.text = "Mulai dari Map 1"
		else:
			# Naik ke map selanjutnya dan simpan progres
			GameAssets.advance_stage()
			restart_button.text = "Map Selanjutnya"
	else:
		# Kalah: balik ke map 1 dan simpan
		GameAssets.reset_progress()
		restart_button.text = "Main Lagi (Map 1)"
	message_label.text = text
	if won:
		# Menang: popup loot dulu, tombol lanjut muncul setelah loot diambil
		restart_button.visible = false
		_show_loot()
	else:
		restart_button.visible = true


# ============================================================
# LOOT SETELAH BATTLE (ink droplet + kartu + drawing tool)
# ============================================================
func _roll_loot() -> Dictionary:
	LootStore.load_data()
	var tool_id := _roll_tool_id()
	var loot := {
		"ink": randi_range(1, 3) + enemy_index,   # musuh map lebih tinggi = ink droplet lebih banyak
		"tool": tool_id,
		"tool_name": DrawingToolDB.display_name(tool_id),
	}
	loot["tool_new"] = not LootStore.has_tool(tool_id)
	# 3 pilihan kartu random (jenis kartunya berbeda-beda)
	var unique: Array[CardData] = CardDatabase.all_cards()
	unique.shuffle()
	loot["card_choices"] = unique.slice(0, 3)
	return loot


# Pilih drawing tool random. Tool yang langka lebih jarang muncul, tool yang stack-nya sudah penuh dilewati.
func _roll_tool_id() -> String:
	var pool: Array[String] = []
	for id in DrawingToolDB.lootable():
		if LootStore.count_tool(id) >= int(DrawingToolDB.get_def(id)["max_stack"]):
			continue
		for i in maxi(1, 5 - int(DrawingToolDB.get_def(id)["rarity"])):   # rarity 1 = 4 tiket, rarity 3 = 2 tiket
			pool.append(id)
	if pool.is_empty():
		return ""
	return pool[randi() % pool.size()]


func _show_loot() -> void:
	var loot := _roll_loot()
	LootStore.add_ink(int(loot["ink"]))   # ink droplet 100% pasti dapat, langsung disimpan
	_update_droplet_label()
	var popup := LootPopup.new()
	add_child(popup)
	popup.setup(loot)   # kartu & drawing tool disimpan saat pemain mengambilnya di popup
	popup.claimed.connect(func(): restart_button.visible = true)


# Label jumlah ink droplet di pojok kanan atas. Dibuat lewat script supaya ikut jalan walau UI sudah di-bake.
func _update_droplet_label() -> void:
	if droplet_label == null or not is_instance_valid(droplet_label) or not droplet_label.is_inside_tree():
		droplet_label = find_child("InkDropletLabel", true, false) as Label
	if droplet_label == null:
		droplet_label = Label.new()
		droplet_label.name = "InkDropletLabel"
		droplet_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		droplet_label.add_theme_font_size_override("font_size", 20)
		droplet_label.add_theme_color_override("font_color", Color(0.55, 0.75, 1.0))
		droplet_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		droplet_label.z_index = 2
		add_child(droplet_label)
		droplet_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
		droplet_label.offset_left = -240
		droplet_label.offset_right = -20
		droplet_label.offset_top = 12
		droplet_label.offset_bottom = 42
	LootStore.load_data()
	droplet_label.text = "Ink Droplet: %d" % LootStore.ink_droplets


# ============================================================
# UI: PEMBARUAN TAMPILAN
# ============================================================
func _show_message(text: String) -> void:
	if message_label:
		message_label.text = text


func _refresh_all() -> void:
	# Ink yang ditampilkan = sisa ink setelah dikurangi kartu yang ditandai
	# Pita di sisi buku: 3 = ink, 4 = deck, 2 = discard
	book.set_ink(ink, _max_ink())
	book.set_deck(deck.size())
	book.set_discard(discard.size())
	_update_droplet_label()
	_update_tool_label()
	_update_hud_bars()
	_update_enemy_bar()
	player_label.text = "Player\nBlock %d" % player_block
	var player_fx := _status_text(player_status)
	if player_fx != "":
		player_label.text += "\n" + player_fx
	enemy_label.text = enemy_name
	var enemy_fx := _status_text(enemy_status)
	if enemy_fx != "":
		enemy_label.text += "\n" + enemy_fx
	if fundalized_pile_view != null and is_instance_valid(fundalized_pile_view):
		fundalized_pile_view.set_count(fundalized_pile.size())
		fundalized_ui.modulate = Color.WHITE if not fundalized_pile.is_empty() else Color(1, 1, 1, 0.6)
	_refresh_hand()


# Teks status yang sedang aktif, contoh: "Piercing 2  Counter 1"
func _status_text(status: Dictionary) -> String:
	var parts: Array[String] = []
	for k in status:
		if int(status[k]) > 0:
			parts.append("%s %d" % [STATUS_NAMES[k], int(status[k])])
	return "  ".join(parts)


# Bar HP musuh: bingkai di belakang, isi bar (gambar folder healt) di depan.
func _make_enemy_bar() -> Control:
	var holder := Control.new()
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var bar_h := 24.0
	var frame_tex := GameAssets.get_texture(ENEMY_BAR_FRAME)
	if frame_tex != null:
		bar_h = ENEMY_BAR_WIDTH * frame_tex.get_height() / frame_tex.get_width()
	holder.custom_minimum_size = Vector2(ENEMY_BAR_WIDTH, bar_h)
	holder.size = holder.custom_minimum_size

	if frame_tex != null:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_SCALE
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		frame.size = Vector2(ENEMY_BAR_WIDTH, bar_h)
		holder.add_child(frame)

	var fill := TextureRect.new()
	fill.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	fill.stretch_mode = TextureRect.STRETCH_SCALE
	fill.modulate = GameAssets.HEALTH_TINT   # warna darah merah
	fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(fill)
	holder.set_meta("fill", fill)   # supaya isi bar bisa diambil lagi oleh pemanggil
	return holder


func _update_enemy_bar() -> void:
	var percent := float(enemy_hp) / float(maxi(1, enemy_max_hp))
	_update_hp_bar(enemy_bar, enemy_bar_fill, percent)


# Ganti gambar isi bar sesuai persentase (0.0 - 1.0) dan tempatkan di dalam bingkai.
func _update_hp_bar(bar: Control, fill: TextureRect, percent: float) -> void:
	if bar == null or fill == null:
		return
	var tex := GameAssets.get_health_texture(percent)
	if tex == null:
		return
	var holder_size := bar.custom_minimum_size
	var area := Rect2(holder_size * ENEMY_FILL_AREA.position, holder_size * ENEMY_FILL_AREA.size)
	# Bagian gambar yang benar-benar berwarna (tanpa ruang transparan di tepinya)
	var used := _health_used_rect()
	var k := area.size.x / used.size.x
	fill.texture = tex
	fill.size = tex.get_size() * k
	fill.position = Vector2(
		area.position.x - used.position.x * k,
		area.get_center().y - (used.position.y + used.size.y * 0.5) * k)


# Area berwarna pada gambar bar penuh (Healt1), dihitung sekali lalu disimpan.
var _health_used := Rect2()

func _health_used_rect() -> Rect2:
	if _health_used.size.x > 0.0:
		return _health_used
	var full := GameAssets.get_health_texture(1.0)
	var rect := Rect2(Vector2.ZERO, full.get_size())
	var img := full.get_image()
	if img != null:
		var r := img.get_used_rect()
		if r.size.x > 0:
			rect = Rect2(r)
	_health_used = rect
	return rect


# Ganti gambar bar health & shield sesuai persentase.
func _update_hud_bars() -> void:
	var hp_percent := float(player_hp) / float(maxi(1, player_max_hp))
	if health_rect != null:
		_set_bar_image(health_rect, GameAssets.get_health_texture(hp_percent), health_width)
	else:
		hp_bar.max_value = player_max_hp
		hp_bar.value = player_hp
	if shield_rect != null:
		var shield_percent := float(player_block) / float(GameAssets.SHIELD_MAX_DISPLAY)
		_set_bar_image(shield_rect, GameAssets.get_shield_texture(shield_percent), shield_width)


func _set_bar_image(rect: TextureRect, tex: Texture2D, width: float) -> void:
	if tex == null:
		return
	rect.texture = tex
	rect.custom_minimum_size = Vector2(width, width * tex.get_height() / tex.get_width())


func _refresh_hand() -> void:
	for child in hand_box.get_children():
		hand_box.remove_child(child)
		child.queue_free()
	var n := hand.size()
	var step := 110.0
	if n > 1:
		step = minf(110.0, (HAND_WIDTH - CardUI.CARD_SIZE.x) / (n - 1))
	# Separation negatif = kartu bertumpuk (supaya 15 kartu muat di layar)
	hand_box.add_theme_constant_override("separation", int(step - 100.0))
	for card in hand:
		var ui := CardUI.new()
		ui.setup(card, card.ink_cost <= ink)
		ui.pressed.connect(_on_card_pressed.bind(ui))
		hand_box.add_child(ui)


# ============================================================
# UI: MEMBANGUN TAMPILAN
# ============================================================
func _build_ui() -> void:
	# --- Background (3 lapisan: 1 -> 3 -> 2) ---
	var bg := ColorRect.new()
	bg.color = Color(0.09, 0.08, 0.13)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Lapisan 1: background_1
	var top_tex := GameAssets.get_texture(GameAssets.BG_TOP)
	if top_tex != null:
		var bg_top := TextureRect.new()
		bg_top.texture = top_tex
		bg_top.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_top.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		bg_top.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg_top)
		bg_top.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Lapisan 2: background_3, menempel di bawah layar
	var bottom_tex := GameAssets.get_texture(GameAssets.BG_BOTTOM)
	if bottom_tex != null:
		var bg_bottom := TextureRect.new()
		bg_bottom.texture = bottom_tex
		bg_bottom.expand_mode = TextureRect.EXPAND_FIT_HEIGHT_PROPORTIONAL
		bg_bottom.stretch_mode = TextureRect.STRETCH_SCALE
		bg_bottom.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg_bottom)
		bg_bottom.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		bg_bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN

	# Lapisan 3: background_2, menimpa semua background
	var overlay_tex := GameAssets.get_texture(GameAssets.BG_OVERLAY)
	if overlay_tex != null:
		var bg_overlay := TextureRect.new()
		bg_overlay.texture = overlay_tex
		bg_overlay.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		bg_overlay.stretch_mode = TextureRect.STRETCH_SCALE
		bg_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
		add_child(bg_overlay)
		bg_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# --- Pesan di atas ---
	message_label = Label.new()
	message_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	message_label.add_theme_font_size_override("font_size", 20)
	add_child(message_label)
	message_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	message_label.offset_top = 15
	message_label.offset_bottom = 55

	# --- Area karakter (player kiri, musuh kanan) ---
	# Turunkan/naikkan kedua angka ini (selisih tetap) untuk menyesuaikan garis pijakan
	var stage := HBoxContainer.new()
	stage.alignment = BoxContainer.ALIGNMENT_CENTER
	stage.add_theme_constant_override("separation", 320)
	add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	stage.offset_top = 120
	stage.offset_bottom = 430

	var player_box := VBoxContainer.new()
	var player_gap := Control.new()
	player_gap.custom_minimum_size = Vector2(0, 5)   # sama seperti musuh supaya kedua bar sejajar
	player_box.add_child(player_gap)
	player_visual = GameAssets.make_visual(GameAssets.PLAYER, Color(0.3, 0.6, 1.0), Vector2(160, 200))
	player_box.add_child(player_visual)
	player_label = Label.new()
	player_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	player_box.add_child(player_label)
	stage.add_child(player_box)

	enemy_box = VBoxContainer.new()
	var enemy_gap := Control.new()
	enemy_gap.custom_minimum_size = Vector2(0, 5)   # turunkan musuh sedikit, ubah sesuai selera
	enemy_box.add_child(enemy_gap)
	enemy_visual = _make_enemy_visual()
	enemy_box.add_child(enemy_visual)
	# Bar HP musuh ditaruh di atas kepala: jadi anak dari gambar musuh, rata tengah, tepat di atasnya
	enemy_bar = _make_enemy_bar()
	enemy_bar_fill = enemy_bar.get_meta("fill")
	enemy_visual.add_child(enemy_bar)
	enemy_bar.position = Vector2(
		(ENEMY_VISUAL_SIZE.x - enemy_bar.custom_minimum_size.x) / 2.0,
		-enemy_bar.custom_minimum_size.y) + ENEMY_BAR_OFFSET
	enemy_label = Label.new()
	enemy_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	enemy_box.add_child(enemy_label)
	stage.add_child(enemy_box)

	# --- Tengah bawah: kartu di tangan ---
	hand_box = HBoxContainer.new()
	hand_box.alignment = BoxContainer.ALIGNMENT_CENTER
	add_child(hand_box)
	hand_box.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	hand_box.offset_left = 150
	hand_box.offset_right = -160
	hand_box.offset_top = -190
	hand_box.offset_bottom = -10
	hand_box.z_index = 5   # kartu di tangan tampil di atas buku tertutup

	# --- HUD player di pojok kiri atas ---
	_build_player_hud()

	# --- Buku (tertutup saat idle, terbuka saat menggambar) ---
	book = BookUI.new()
	add_child(book)
	book.setup()
	book.confirmed.connect(_on_book_confirmed)
	book.cancelled.connect(_on_book_cancelled)
	book.skip_pressed.connect(_on_end_turn_pressed)   # pita 1 = skip turn
	# --- Tombol lanjut/ulang (muncul saat game selesai) ---
	# Teks tombol diatur di _finish(): Map Selanjutnya / Main Lagi (Map 1)
	restart_button = Button.new()
	restart_button.text = "Main Lagi"
	restart_button.visible = false
	restart_button.custom_minimum_size = Vector2(200, 50)
	restart_button.pressed.connect(func(): get_tree().reload_current_scene())
	add_child(restart_button)
	restart_button.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	restart_button.z_index = 30   # selalu di atas buku
	_name_nodes()


func _build_player_hud() -> void:
	# ===== UKURAN & POSISI HUD =====
	var hud_width := 300.0                 # ubah angka ini untuk memperbesar/memperkecil HUD (dulu 420)
	var hud_pos := Vector2(-40, 2)         # geser HUD. y lebih kecil = lebih ke atas, x negatif = lebih ke kiri
	var s := hud_width / 420.0             # skala otomatis untuk bar & slot di bawah

	var hud := Control.new()
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.position = hud_pos
	add_child(hud)

	# Gambar HUD kamu (potret + bingkai bar), paling belakang
	var frame_tex := GameAssets.get_texture(GameAssets.PLAYER_HUD)
	if frame_tex != null:
		var frame := TextureRect.new()
		frame.texture = frame_tex
		frame.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		frame.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT
		frame.custom_minimum_size = Vector2(hud_width, hud_width * frame_tex.get_height() / frame_tex.get_width())
		frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hud.add_child(frame)
	else:
		# Placeholder kalau gambar belum ada
		hud.add_child(GameAssets.make_visual("", Color(0.3, 0.6, 1.0), Vector2(110, 110) * s))

	# ===== BAR: health (atas), shield (bawah health), lalu 5 slot status =====
	var bar_pos := Vector2(150, 68) * s    # posisi bar health (x = kiri/kanan, y = atas/bawah)
	health_width = 237.0 * s               # lebar bar health
	shield_width = health_width * 0.7      # lebar bar shield (0.5 = setengah health, 1.0 = sama lebar)

	var bars := VBoxContainer.new()
	bars.position = bar_pos
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", int(4 * s))
	hud.add_child(bars)

	# --- Health ---
	var health_tex := GameAssets.get_health_texture(1.0)
	if health_tex != null:
		health_rect = TextureRect.new()
		health_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		health_rect.stretch_mode = TextureRect.STRETCH_SCALE
		health_rect.modulate = GameAssets.HEALTH_TINT   # warna darah merah
		health_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		health_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(health_rect)
		_set_bar_image(health_rect, health_tex, health_width)
	else:
		# Cadangan: bar biasa berwarna merah kalau gambar health tidak ditemukan
		hp_bar = ProgressBar.new()
		hp_bar.show_percentage = false
		hp_bar.custom_minimum_size = Vector2(health_width, 27.0 * s)
		hp_bar.max_value = player_max_hp
		hp_bar.value = player_hp
		var fill := StyleBoxFlat.new()
		fill.bg_color = Color(0.85, 0.1, 0.1)
		hp_bar.add_theme_stylebox_override("fill", fill)
		bars.add_child(hp_bar)

	# hp_bar tetap dibuat (tersembunyi) supaya tidak error kalau health_rect dipakai
	if hp_bar == null:
		hp_bar = ProgressBar.new()
		hp_bar.visible = false

	# --- Shield (kecil, di bawah health) ---
	var shield_tex := GameAssets.get_shield_texture(0.0)
	if shield_tex != null:
		shield_rect = TextureRect.new()
		shield_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		shield_rect.stretch_mode = TextureRect.STRETCH_SCALE
		shield_rect.modulate = GameAssets.SHIELD_TINT
		shield_rect.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		shield_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		bars.add_child(shield_rect)
		_set_bar_image(shield_rect, shield_tex, shield_width)

	# --- 5 slot status (di bawah shield) ---
	var slot_size := Vector2(26, 20) * s   # ukuran tiap slot
	var slot_gap := int(7 * s)             # jarak antar slot

	var slots := HBoxContainer.new()
	slots.mouse_filter = Control.MOUSE_FILTER_IGNORE
	slots.add_theme_constant_override("separation", slot_gap)
	bars.add_child(slots)
	for i in 5:
		slots.add_child(GameAssets.make_visual("", Color(1, 1, 1, 0.15), slot_size))
