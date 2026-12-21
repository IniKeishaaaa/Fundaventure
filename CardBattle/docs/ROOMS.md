# Room, Pure Ink, dan Layar Menang/Kalah

## Alur
Main Menu → Start → pilih fundamental → **Map** → klik room → room selesai → kembali ke Map → ... → Boss.
- Menang boss → layar **RUN SELESAI**; kalah di battle mana pun → layar **Nira kalah...** (`scenes/ui/run_end/run_end_screen.tscn`).
- Run baru selalu membuat peta baru (`RunState.start_new_run` memanggil `RunStateMap.new_run`).

## Scene tiap room (`scenes/dungeon/rooms/`)
| Room | Scene | Script | Data (edit di Inspector) |
|---|---|---|---|
| Normal battle | `battle_room/normal_battle_room.tscn` | `battle_controller.gd` (room_type = Normal) | `data/rooms/normal_battle.tres` |
| Elite battle | `elite_battle_room/elite_battle_room.tscn` | sama (room_type = Elite) | `data/rooms/elite_battle.tres` |
| Boss battle | `boss_room/boss_battle_room.tscn` | sama (room_type = Boss) | `data/rooms/boss_battle.tres` |
| Event | `event_room/event_room.tscn` | `scripts/features/rooms/event_room.gd` | `data/rooms/event_room.tres` (EventConfig) |
| Safe | `safe_room/safe_room.tscn` | `option_room.gd` | `data/rooms/safe_room.tres` |
| Treasure | `treasure_room/treasure_room.tscn` | `treasure_room.gd` | `data/rooms/treasure_room.tres` |
| Shop | `shop_room/shop_room.tscn` | `shop_room.gd` | `data/rooms/shop_room.tres` |

Ketiga battle room adalah *inherited scene* dari `scenes/battle/battle.tscn`. Ganti background per room
lewat Inspector (Background Top / Bottom / Overlay) tanpa menyentuh scene battle utama.

## Mengganti tampilan (placeholder)
Semua room non-battle adalah node biasa (PanelContainer, Label, Button, TextureRect, ColorRect).
- **Style semua room sekaligus:** `assets/themes/room_theme.tres` (font, warna teks, panel, tombol normal/hover/disabled).
- **Gambar:** `BackgroundImage`, `Portrait` (Nira), `ChestVisual` (ganti ColorRect jadi TextureRect boleh), `Shopkeeper`.
- **Pindah / ubah ukuran:** geser node di viewport 2D.
- Script mencari node lewat **nama unik** (`%NamaNode`, ikon % di Scene tree). Nama itu jangan diubah;
  selebihnya bebas (tambah dekorasi, ganti tipe Panel, dll). Node yang dihapus dilewati script.
- Event / safe: tombol opsi dibuat dari `%OptionTemplate` (disembunyikan). Style tombol itu = style semua opsi.

## Logika (GDD tab Breakdown Room)
- **Event:** 1 skenario acak (misal "Botol Misterius") dengan 2 pilihan: aksi ("Buka botolnya") atau pergi.
  Aksi memberi 1 hasil acak dari daftar skenario itu: 65% positif, 35% negatif (`positive_chance`).
  Tambah skenario: buka `data/rooms/event_room.tres` → Scenarios → tambah EventScenario (judul, cerita,
  teks 2 tombol, daftar Outcomes). Tiap outcome = RoomOption dengan `text` (cerita hasil) & `harmful`.
  Hasil yang tidak mungkin dijalankan (mis. hapus tool padahal tidak punya) dilewati.
- **Safe:** 2 opsi = 1 heal (20 / 35 / 50 / 70%) + 1 hadiah acak. Heal makin besar kalau HP makin rendah
  dan makin dekat boss (`heal_progress_weight`, `heal_missing_hp_weight`, `heal_randomness`).
- **Treasure:** peti Bronze / Silver / Gold (bobot 60 / 30 / 10). Klik peti → 2 / 3 / 3 hadiah acak tanpa duplikat.
- **Shop:** 6 kartu + 3 drawing tool tiap masuk, harga = harga rarity (`run_config.tres`) x `price_multiplier`.
  Slot tool penuh → pilih tool yang dibuang (bisa batal). Tidak bisa menjual.
- Isi opsi / hadiah = `RoomOption` (`scripts/features/rooms/room_option.gd`). Tambah / ubah opsi langsung di
  `.tres` room: efek, jumlah, teks tombol, merugikan atau tidak, bobot.

## Pure Ink & upgrade permanen
- Didapat (`data/meta_config.tres`): +2 tiap masuk room, +5 menang normal, +15 elite, +50 boss.
  Langsung tersimpan saat didapat, jadi tetap ada walau kalah.
- Upgrade Max HP di Main Menu → **Upgrade (Pure Ink)**: +10 HP per level, maks 10 level, harga 30, 45, 60, ...
- File save: `user://fundaventure_profile.cfg` (Windows: `%APPDATA%\Godot\app_userdata\<nama proyek>\`).
  Hapus file itu untuk reset progress. Run yang sedang berjalan tidak disimpan.
