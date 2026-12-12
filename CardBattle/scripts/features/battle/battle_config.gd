class_name BattleConfig
extends RefCounted
## Semua angka pengaturan battle ada di sini. Ubah di sini saja untuk balancing / tuning.
## (Angka status effect ada di status_effects/status_manager.gd)

# ===== ATURAN DASAR =====
const PLAYER_START_HP := 50
const BASE_INK := 3              # Ink poin dasar, di-reset tiap turn
const MAX_HAND := 15             # Maksimal kartu di tangan
const DRAW_PER_TURN := 5         # Jumlah kartu ditarik tiap turn
const RESHUFFLE_THRESHOLD := 5   # Sisa kartu di deck <= ini -> discard pile balik ke deck

# Lebar area kartu di tangan (sebatas lebar buku). Besarkan kalau ingin kartu lebih renggang.
const HAND_WIDTH := 499.0

# ===== RESOURCE =====
const GAME_FONT := "res://assets/fonts/PatrickHand-Regular.ttf"
# Kalau pola gambar belum dipilih, battle pindah ke main menu dulu.
const MENU_SCENE := "res://scenes/main_menu/main_menu.tscn"
const BATTLE_SCENE := "res://scenes/battle/battle.tscn"

# ===== EFEK GETAR KETIKA HIT =====
const SHAKE_ANGLE := 6.0          # derajat putaran maksimal karakter yang kena hit
const SHAKE_DURATION := 0.3       # lama getar karakter (detik)
const SHAKE_SCREEN_POWER := 5.0   # kekuatan getar layar (piksel). 0 = tidak bergetar
const SHAKE_SCREEN_MIN_DMG := 8   # getar layar hanya muncul kalau damage >= angka ini
const HIT_FLASH_COLOR := Color(1.0, 0.35, 0.35)

# ===== BAR HP MUSUH =====
const ENEMY_BAR_FRAME := "res://assets/textures/ui/barbawah/Healt.PNG"   # dipakai bar musuh DAN bar player
const ENEMY_BAR_WIDTH := 200.0
# Area isi bar di dalam bingkai: Rect2(x, y, lebar, tinggi) dalam PERSEN ukuran bingkai.
const ENEMY_FILL_AREA := Rect2(0.03, 0.2, 0.94, 0.6)
# Ukuran gambar musuh, dan geser bar HP dari posisi dasar (tepat di atas kepala, rata tengah).
const ENEMY_VISUAL_SIZE := Vector2(160, 200)
const ENEMY_BAR_OFFSET := Vector2(0, -6)

# ===== DRAWING TOOL (daftar tool ada di drawing_tool_db.gd) =====
const TOOL_DRIP_DMG := 8          # Drip Paint: dmg serangan lanjutan per stack
const TOOL_FILL_SHIELD := 10      # Fill Tool: shield per stack
const TOOL_COMBO_COUNT := 3       # Drip Paint / Fill Tool aktif tiap sekian kartu sejenis dalam satu turn
const TOOL_PENCIL_DMG := 5        # Pencil: +dmg tiap serangan (per stack)
const TOOL_PEN_DMG := 15          # Pen: +dmg tiap serangan (per stack)
const TOOL_REPEATABLE := ["new_ink_bottle", "spray_paint", "drip_paint", "fill_tool"]   # diulang oleh Undo

# ===== PILE FUNDALIZED (pojok kanan bawah) =====
const FUNDALIZED_PILE_MARGIN := Vector2(24, 24)
const FUNDALIZED_PILE_Z := 6      # di atas kartu di tangan (z 5)
