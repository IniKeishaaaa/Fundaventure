class_name BattleConfig
extends RefCounted
## Angka TAMPILAN battle (layout, getar, bar). Angka GAMEPLAY ada di file data (bisa diubah di Inspector):
##   data/run_config.tres     : HP pemain, ink, draw, ukuran tangan, slot tool, deck awal, rarity, skala musuh
##   data/status_config.tres  : angka status effect
##   data/rooms/*.tres        : musuh per room, kesulitan gambar, reward
##   data/enemies/*.tres      : stat & aksi tiap monster, data/enemies/ai/*.tres untuk AI
##   data/cards/*.tres, data/drawing_tools/*.tres

# Posisi & ukuran buku, kartu di tangan, karakter, pesan, dan pile Fundalized TIDAK diatur di sini:
# buka scenes/battle/battle.tscn lalu geser kotak di dalam node "Layout".

# ===== RESOURCE =====
const GAME_FONT := "res://assets/fonts/PatrickHand-Regular.ttf"
# Kalau pola gambar belum dipilih, battle pindah ke main menu dulu.
const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"
const MAP_SCENE := "res://scenes/dungeon/map/dungeon_map.tscn"
const RUN_END_SCENE := "res://scenes/ui/run_end/run_end_screen.tscn"

# ===== EFEK GETAR KETIKA HIT =====
const SHAKE_ANGLE := 6.0          # derajat putaran maksimal karakter yang kena hit
const SHAKE_DURATION := 0.3       # lama getar karakter (detik)
const SHAKE_SCREEN_POWER := 5.0   # kekuatan getar layar (piksel). 0 = tidak bergetar
const SHAKE_SCREEN_MIN_DMG := 8   # getar layar hanya muncul kalau damage >= angka ini
const HIT_FLASH_COLOR := Color(1.0, 0.35, 0.35)

# ===== BAR HP MUSUH =====
const ENEMY_BAR_FRAME := "res://assets/textures/ui/barbawah/Healt.PNG"   # dipakai bar musuh DAN bar player
const ENEMY_BAR_WIDTH := 290.0
const ENEMY_BAR_FONT := 20
const PART_BAR_WIDTH := 190.0
# Area isi bar di dalam bingkai: Rect2(x, y, lebar, tinggi) dalam PERSEN ukuran bingkai.
const ENEMY_FILL_AREA := Rect2(0.03, 0.2, 0.94, 0.6)

# ===== PILE FUNDALIZED =====
const FUNDALIZED_PILE_Z := 6      # di atas kartu di tangan (z 5)
