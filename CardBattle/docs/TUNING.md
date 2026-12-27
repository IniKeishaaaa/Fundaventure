# Tempat balancing (tone manual)

Semua angka di bawah ini diubah lewat **Inspector Godot**: klik file `.tres` di FileSystem, ubah angkanya, Ctrl+S.
Tidak perlu menyentuh kode.

## Voura (boss)
`data/enemies/voura_tuning.tres` (berlaku untuk tubuh + 4 alat sekaligus)
| Setting | Arti | Sekarang |
|---|---|---|
| body_hp_mult / part_hp_mult | Pengali HP tubuh / semua alat | 0.8 / 0.8 |
| damage_mult | Pengali damage semua serangan Voura & alat | 1.1 |
| actions_per_turn | Jumlah aksi Voura per turn (tubuh + semua alat digabung) | 2 |
| attack_part_share | Mode ofensif: peluang serangan dilakukan Sabit (sisanya tubuh) | 0.6 |
| heal_enabled / heal_percent | Heal HP tubuh / besar heal (persen max HP) | on / 0.12 |
| heal_below_hp | Hanya heal kalau HP di bawah | 0.8 |
| heal_chance_base / heal_chance_low_hp | Peluang heal = dasar + tambahan x (1 - HP%) | 0.05 / 0.45 |
| heal_cooldown / heal_min_turn | Jeda heal / mulai turn | 3 / 2 |
| shield_mult | Pengali shield dari Perisai Voura | 0.8 |
| damage_taken_all_parts | Resisten: damage ke tubuh saat 4 alat hidup (0.5 = -50%). Tiap alat hancur resisten berkurang rata (3: -38%, 2: -25%, 1: -12%) | 0.5 |
| rage_enabled | Semua alat hancur -> Mengamuk (sekali per battle) | on |
| rage_heal_percent / rage_shield | Heal tubuh saat Mengamuk / shield yang didapat | 0.3 / 40 |
| rage_revive_hp_percent | HP semua alat yang pulih saat Mengamuk | 0.75 |
| rage_actions_per_turn | Aksi per turn selama Raging (tanpa resisten) | 3 |
| revive_enabled / revive_chance / revive_chance_per_dead | Voura memulihkan alat / peluang dasar / tambahan per alat hancur | on / 0.1 / 0.08 |
| revive_hp_percent / revive_cooldown / revive_min_turn | HP alat yang pulih / jeda / mulai turn | 0.5 / 1 / 3 |
| rage_revive_count | Selama Raging, 1 aksi revive memulihkan sekian alat | 2 |
| revive_guaranteed_when_all_dead | Semua alat hancur -> revive pasti terjadi (begitu cooldown selesai) | on |
| part_spread | Jarak alat dari tubuh (px), biar gampang ditarget | 45 |
| float_amplitude / float_period | Tinggi & kecepatan melayang | 16 / 1.4 |
| sway_degrees | Goyang miring tubuh Voura | 1.5 |

Ukuran Voura: `visual_size` di voura.tres dan 4 file alatnya (harus sama, sekarang 520x580).

Angka dasar & aksi tiap bagian: `data/enemies/voura.tres`, `voura_scythe.tres`, `voura_shield.tres`,
`voura_book.tres`, `voura_brush.tres` (max_hp, attack, daftar Actions).

Cara Voura memilih aksi (tiap turn maks `actions_per_turn`):
0. Semua alat hancur & belum pernah Mengamuk -> niat "Mengamuk" langsung muncul; di gilirannya Voura heal 30%,
   +40 shield, semua alat pulih, lalu masuk Raging (tanpa resisten, 3 aksi per turn). Setelah itu alat yang hancur
   pulih lewat revive biasa.
1. Heal HP (peluang makin besar saat HP tipis, ada cooldown), lalu revive alat (peluang kecil, cooldown).
2. Selama **Sabit** ada -> ofensif: serangan (Sabit/tubuh) + buff Kuas (kalau tidak cooldown) atau serangan.
3. Sabit hancur -> defensif: shield (Perisai / Selubung Hampa tubuh) atau debuff Buku, + serangan dasar tubuh.
Siaga Balas (Kuas) memberi Counter hanya ke tubuh Voura (`target = BOSS_BODY`).
Peran tiap alat diatur di file alatnya: `part_role` (attack / defense / debuff / buff).
Alat mana yang dipulihkan: acak berbobot `revive_weight` di file alatnya (hanya dari alat yang hancur).
Sekarang Sabit 50, Perisai 30, Kuas 10, Buku 10 -> kalau Sabit & Perisai hancur, Sabit ~62%, Perisai ~38%.

## Audio
`data/audio_config.tres`: volume musik & SFX, lama crossfade, lagu per room (kosong = hening, sekarang
main menu, map, dan safe room hening), dan daftar file per jenis SFX (beberapa file = dipilih acak).
File: `assets/audio/music/`, `assets/audio/sfx/`. Pemutar: autoload `AudioManager`
(`scripts/autoload/audio_manager.gd`); dari kode panggil `GameAudio.sfx("hit")` / `GameAudio.music("shop")`.

| SFX | Kapan bunyi |
|---|---|
| hit | Serangan kena (Nira / musuh) |
| shield | Dapat shield |
| card | Kartu dimainkan, kartu diambil dari hadiah |
| page | Buku terbuka untuk menggambar |
| draw_loop | Selama menggores (berhenti saat jari / mouse dilepas) |
| coin | Dapat Ink Droplet, beli di shop |
| reward | Popup hadiah muncul |

## Hadiah battle
| File | Isi |
|---|---|
| `data/rooms/normal_battle.tres` | droplets_min/max, **card_choices** (5) & **card_picks** (3), card_rarity_weights, tool_chance, tool_choices, tool_picks |
| `data/rooms/elite_battle.tres` | sama; sekarang 300-380 droplet, kartu **pilih 4 dari 6** (rarity tinggi), tool pilih 2 dari 4, evolve 25%, `heal_percent_reward` 0.1 |
| `data/run_config.tres` | rarity_weights (bobot rarity default), rarity_prices (harga shop), evolve_chance_per_stack |

| `data/rooms/treasure_room.tres` | Tiap peti: `guaranteed` (hadiah pasti, sekarang pilih kartu rarity tinggi: Bronze/Silver 1 dari 3, Gold 2 dari 4) + `items` acak |
| `data/rooms/event_room.tres` | Hasil tiap skenario (Outcomes). Tiap skenario punya minimal 1 hasil positif berupa kartu |

## Arena (background) per room
Klik root scene room di `scenes/dungeon/rooms/...` -> Inspector -> Background:
background_top (BG), background_bottom (ground), background_overlay (foreground), `no_overlay`,
`ground_offset_y` (geser ground supaya permukaannya pas dengan kaki). Elite: aset di
`assets/textures/Backgrounds/elite/`, boss: `assets/textures/Backgrounds/boss/`.
Boss room juga menimpa kotak `Layout/EnemyArea` (lebih besar, Voura melayang di atas jurang).

## Musuh (semua)
`data/run_config.tres`: normal/elite/boss **hp_scale** & **damage_scale** (pengali semua musuh per kategori).
Per musuh: `data/enemies/<nama>.tres` (max_hp, attack, Actions, AI).

## Counter (data/status_config.tres)
| Field | Arti | Sekarang |
|---|---|---|
| counter_damage_per_stack | Tiap kena serangan (meski diblok / diredam Fortified) balas stack x ini | 3 |
| counter_consume_percent / counter_min_consume | Stack yang terpakai setelah membalas (dibulatkan ke atas) | 0.25 / 1 |

## Hadiah
- Kartu: `card_picks` / `card_choices` di `data/rooms/*.tres` (Battle 2 dari 4, Elite 3 dari 5).
- Condong ke paket pilihan: `reward_manager.gd` PACK_THEME_BIAS (1.5 = 2.5x lebih sering), tema per efek di THEME_KEYS.
- Event: `data/rooms/event_room.tres` good_bonus (bonus tiap hasil positif: +60 Ink Droplet, pilih 1 dari 3 kartu).

## Map & spawn musuh
| Apa | Tempat | Sekarang |
|---|---|---|
| Jumlah tahap / posisi Elite / jumlah ruangan | `scenes/dungeon/map/dungeon_map.tscn`: total_steps, elite_step_number, total_rooms | 13 / 7 / 24 (5 ruangan sebelum Elite, 5 sesudah, lalu Boss) |
| Ukuran node & jarak | node_size, min_node_distance, jitter_x | 80 / 115 / 12 |
| Musuh battle normal setelah Elite | `data/rooms/normal_battle.tres`: post_elite_normal_min / max / extra_chance | 2 / 2 / 0.35 (35% jadi 3 musuh) |

## Tampilan ruangan (Event, Safe, Treasure, Shop)
Asset: `assets/textures/rooms/` (common = dipakai semua ruangan, shop / treasure / event = khusus).
Posisi elemen bisa digeser langsung di scene `scenes/dungeon/rooms/*/*.tscn` (TextureRect / TextureButton biasa):
| Node | Isi |
|---|---|
| TextBox (+ %TitleLabel, %DescriptionLabel) | kotak teks atas |
| StatusBar (+ %HpLabel, %DropletLabel, %PureInkLabel) | HP / Ink Droplet / Pure Ink di kanan atas |
| %Option1 / %Option2 (+ Label) | pilihan bernomor di Event & Safe Room. Setelah memilih, pilihan 1 jadi "Lanjut" |
| ConfirmBox: %OpenButton / %ShopButton, %SkipButton (NAH), %ContinueButton (LANJUT) | Treasure & Shop |
| %ChestButton | gambar peti; gambar per jenis peti di `data/rooms/treasure_room.tres` (field texture) |
| %ShopPopup (Book, %CardsGrid, %ToolsGrid, detail, %BuyButton, %BackButton) | buku toko. Ukuran kartu: `shop_room.gd` SHOP_CARD_SCALE |
Efek hover tombol gambar: `room_base.gd` HOVER_SCALE / HOVER_TINT.

## Map: ukuran ikon & hover
- Ukuran node: `dungeon_map.tscn` node_size (66) & min_node_distance (100).
- Hover: `map_node.tscn` / `map_node.gd` hover_color (ring oranye), hover_glow_color, hover_ring_scale.

## Pemain & deck
| File | Isi |
|---|---|
| `data/run_config.tres` | player_max_hp, base_ink, draw_per_turn, max_hand, tool_slots, **starter_deck** (Deck Dasar), **deck_packs** |
| `data/decks/benteng.tres`, `ofensif.tres`, `defensif.tres`, `debuff.tres` | 4 paket beginner (terbuka dari awal, 5 kartu) |
| `data/decks/*_advance.tres` | 4 paket Advance (7 kartu): `unlocked_by_default = false`, `price_pure_ink` = harga beli di halaman Upgrade (150) |
| `data/meta_config.tres` | Upgrade Max HP (Pure Ink): +HP per level, harga, level maks |

## Status effect (semua flat)
`data/status_config.tres`:
| Setting | Arti | Sekarang |
|---|---|---|
| piercing_damage_per_stack | +damage tiap pukulan per stack Piercing (permanen sampai battle selesai) | 1 |
| piercing_pierce_per_stack / piercing_pierce_max | Bagian damage yang menembus shield per stack / batas | 0.1 / 0.5 |
| fortified_reduce_per_stack / fortified_decay_per_turn | Pukulan diterima -N per stack / berkurang tiap awal giliran | 1 / 1 |
| inked_per_stack | Tiap pukulan yang diberikan -N per stack | 1 |
| dried_per_stack | Tiap dapat shield -N per stack | 2 |
| vulnerable_per_stack | Rentan: tiap pukulan yang diterima +N per stack | 1 |
| debuff_decay_per_turn | Inked, Dried & Rentan berkurang tiap akhir giliran | 1 |
| new_ink_heal | Heal per stack New Ink | 5 |

## Kartu & drawing tool
- Kartu: `data/cards/*.tres` (ink_cost, rarity, fx). Daftar kunci `fx` ada di `scripts/features/cards/card_database.gd`.
- Drawing tool: `data/drawing_tools/*.tres` (value, max_stack, rarity, interval_turns).
- Kunci fx baru: `vulnerable` (beri Rentan), `detonate` (Ledakkan: damage per stack Inked+Dried+Rentan, lalu
  debuff itu habis), `double_debuffs`, `dmg_per_debuff`, `passive` + `passive_amount`
  (`shield_each_turn`, `new_ink_each_turn`, `vulnerable_all_each_turn`, `fortified_each_turn`).

## Efek visual
- Warna efek status (debuff, buff, New Ink, Counter): `scripts/features/battle/status_fx.gd` -> `COLORS`.
- Angka damage (ukuran, lama tampil, jarak acak, label Total): `scripts/features/battle/battle_fx.gd` (konstanta DMG_* / TOTAL_*).

## Animasi idle
`assets/animations/<nama>/<nama>_idle.tres` (SpriteFrames, animasi "idle", 12 fps). Dipasang di
`data/enemies/<nama>.tres` -> **Idle Frames**. Nira: `GameAssets.PLAYER_IDLE`. Kosongkan Idle Frames
untuk kembali ke gambar diam (`sprite`). Kecepatan: buka file SpriteFrames -> Speed (FPS).

## UI & tampilan
| Apa | Tempat |
|---|---|
| Lebar bar HP musuh / alat / Nira | `battle_config.gd` ENEMY_BAR_WIDTH, PART_BAR_WIDTH; `battle_ui.gd` PLAYER_BAR_WIDTH |
| Ketebalan semua bar HP | `hp_bar.gd` THICKNESS |
| Vignette HP rendah | `battle_ui.gd` LOW_HP_START / LOW_HP_MAX, shader `assets/shaders/low_hp_vignette.gdshader` |
| Panah target & penanda | `target_arrow.gd`, `target_marker.gd` (warna, ukuran) |
| Lama transisi scene | `scripts/autoload/scene_transition.gd` FADE_OUT / FADE_IN |
| Ikon kartu | `assets/textures/cards/icons/<tipe>_cost<1-3>.png` (cost 0 = ikon cost 1, cost 4+ = cost 3). Isi `icon_path` di kartu untuk ikon khusus |
| Ikon drawing tool | field **Icon** di `data/drawing_tools/*.tres` (gambar di `assets/textures/drawing_tools/`) |
| Ikon status | `assets/textures/ui/status/`, daftar di `status_icon.gd` ICON_PATHS |
| Pita buku (Ink / Deck / Buang / Akhiri) | ukuran & posisi: node `Layout/BookIdle|BookDrawing/Tab*` di battle.tscn; ikon `assets/textures/ui/book/icons/`; teks keterangan di `book_ui.gd` `_make_tabs` |
| Teks kartu | `card_ui.gd` TEXT_MARGIN_X / TEXT_MARGIN_BOTTOM, name_size / desc_size (huruf mengecil otomatis sampai muat) |
| Animasi kartu ditarik / dibuang | `battle_ui.gd` DRAW_TIME, DRAW_STAGGER, DISCARD_TIME |
| Teks buff/debuff/shield melayang | `battle_fx.gd` FLOAT_DELAY, FLOAT_SLOTS, STATUS_TEXT_COLORS; angka total damage: TOTAL_COLOR |
| Ukuran musuh | `visual_size` (dan `float_height`) di `data/enemies/*.tres`. Elite sekarang 250, Ascended Divine Circle 265 |

## Menu & simpan run
Tombol **Menu** (kanan atas, juga tombol Esc): volume musik & efek suara (tersimpan di
`user://fundaventure_settings.cfg`), Simpan Run, Simpan & ke Menu Utama, Selesaikan Run.
Save: `user://fundaventure_run.save` (1 slot) berisi keadaan run saat terakhir di map. Main menu menampilkan
**Lanjutkan Run** kalau ada save. Mulai run baru / run selesai = save dihapus. Kode: `scripts/features/run/run_save.gd`,
`scripts/autoload/game_menu.gd`.
