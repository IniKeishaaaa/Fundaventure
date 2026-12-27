# Panduan Balancing (tanpa coding)

Semua angka gameplay ada di folder `data/`. Klik file `.tres` di FileSystem Godot, ubah di Inspector, simpan (Ctrl+S).

| File | Isi |
|---|---|
| `data/run_config.tres` | HP pemain, ink dasar, kartu ditarik per turn, ukuran tangan, slot tool (5), deck awal, bobot & harga rarity, **skala HP/damage musuh per kategori** |
| `data/status_config.tres` | Angka status effect (Fortified 50%, Counter 25%, New Ink 5, Inked/Dried 5%, batas debuff) |
| `data/rooms/normal_battle.tres`, `elite_battle.tres`, `boss_battle.tres` | Jumlah musuh, toleransi gambar, Ink Droplet, jumlah pilihan kartu/tool, peluang tool, bobot rarity khusus room |
| `data/enemies/<monster>.tres` | HP, atk, gambar, ukuran tampil, `float_height` & `bob_amplitude` (musuh terbang), daftar aksi (serang / perisai / buff / debuff / summon) |
| `data/enemies/ai/ai_normal.tres`, `ai_elite.tres`, `ai_boss.tres` | Aturan AI: jumlah aksi per turn, kapan bertahan, peluang spesial, bobot light/medium/heavy |
| `data/cards/<kartu>.tres` | Nama, cost, tipe, **rarity**, efek (`fx`), Remained / Fundalized |
| `data/drawing_tools/<tool>.tres` | Rarity, harga, max stack, nilai efek, bentuk yang diperkuat, evolve |

## Skala musuh

Angka monster di `data/enemies/*.tres` **sama persis dengan tabel GDD** (Brawler HP 520, atk 5, dst).
Dengan angka kartu GDD (Tebas 14 dmg), satu battle normal memakan 12+ turn dan hampir mustahil dimenangkan,
jadi `run_config.tres` memakai pengali per kategori:

| Kategori | HP & shield | Damage |
|---|---:|---:|
| Normal | 0.15 | 0.28 |
| Elite | 0.11 | 0.22 |
| Boss | 0.12 | 0.22 |

HP pemain 160. Ubah ke 1.0 untuk kembali ke angka GDD apa adanya.

## Aksi musuh (EnemyAction)

- **Ofensif**: `tier` (Light/Medium/Heavy), `atk_mult` (damage = atk x mult), `hits` (multi-hit),
  `bonus_status` + `bonus_per_stack` (contoh Mercenary: + 1 x stack piercing), `self_shield`.
- **Defensif**: `shield` (boleh digabung status, contoh Cangkang Dasar Voura: shield + Fortified).
- **Spesial**: `status` + `stacks` + `target` (Player / Self / All Allies), atau `summon` (EnemyData) + `max_allies`.
- **AI**: `weight` (makin besar makin sering), `cooldown` (turn), `min_turn` (baru boleh dipakai mulai turn ke-).

## Menambah kartu / tool / monster baru

Duplikat file `.tres` yang mirip (klik kanan → Duplicate), ganti `id` jadi unik, lalu ubah isinya.
File di folder `data/cards/`, `data/drawing_tools/`, dan `data/enemies/` terbaca otomatis.
Monster baru otomatis ikut muncul di room sesuai `category` (matikan `spawn_in_rooms` untuk monster khusus summon).

## Mengecek balancing

```bash
godot --headless --script res://tests/battle_sim.gd -- runs=100 accuracy=0.8
```

Mencetak persentase menang, rata-rata turn, dan sisa HP per room dengan bot sederhana, plus simulasi run penuh.
Bisa mencoba angka tanpa mengubah file, contoh: `-- elite_hp_scale=0.1 player_hp=180`.
Hasil terakhir (akurasi 80%): normal 100% menang (~7 turn), elite ~83% dengan deck awal (~15 turn),
run penuh 8 battle tanpa heal ~15–30% sampai boss kalah.

## Deck awal (data/run_config.tres → starter_deck)

12 kartu, berisi 1 kartu standar untuk tiap buff / debuff: 3x Tebas, 2x Perisai Tinta, Tarik Dua,
Tameng Kilat (Fortified), Asah Tembus (Piercing), Siap Balas (+5 shield, Counter), Tinta Baru (New Ink),
Cipratan (Inked), Retakan (Rentan + Dried).

## Update balancing (status, kartu, drawing tool)

**Status effect** (`data/status_config.tres`):
- Inked / Dried Ink berkurang 1 tiap akhir giliran pemiliknya, maksimal -30%.
- Fortified hilang semua saat shield habis (pecah atau di-reset di awal giliran musuh).
- Counter: (40% damage diterima + 4) x stack, semua stack habis setelah membalas. High risk high reward.
- Musuh: aksi Inked / Dried / Fortified punya cooldown 2–3 turn (`cooldown` di aksi monster).

**Drawing tool:**
- New Ink Bottle aktif tiap 2 turn.
- Evolve: selama tool dasarnya dimiliki, versi evolve punya peluang muncul `evolve_chance_per_stack`
  (run_config, 15%) x stack. 1 stack = 15%, 5 stack = 75%.
- Universal Ruler (+ Reinforced): boost semua pola, hanya muncul kalau 3+ pola dicentang. Saat itu
  Compass / Ruler / Triangle Ruler tidak muncul (`min_selected_shapes` / `max_selected_shapes`).
- Baru: Quick Sketch (tiap 3 kartu: +1 ink), Layering Brush (+1 stack tiap dapat Piercing/Fortified/Counter),
  Sharpener (awal turn +1 Piercing), Steel Clip (awal turn +1 Fortified kalau punya shield).

**Kartu:** 14 kartu baru (build Piercing, Shield/Counter, mesin ink, AoE) dan buff kartu stack lama.
Finisher: Tusukan Pamungkas (6 + Piercing x Piercing), Balasan Tertunda (12 per Counter),
Hantaman Tameng / Gelombang Tameng (damage dari shield). Teks kartu disederhanakan, font lebih besar.

**Skala musuh** (run_config): normal HP 0.16 / damage 0.33, elite damage 0.24 (shield pemain sekarang
bertahan antar giliran, jadi damage musuh dinaikkan sedikit).

## Update 2: UI, Voura, map

**Voura (boss akhir) = 5 bagian, HP terpisah** (`data/enemies/voura*.tres`):
| Bagian | HP dasar | Peran |
|---|---|---|
| Voura (tubuh) | 3400 | Serangan biasa/beruntun/berat. Spesial "Pulihkan Alat": hidupkan 1 alat yang hancur (HP 50%), peluang kecil (special_chance 0.25, cooldown 3, mulai turn 3) |
| Sabit | 1000 | Serangan besar & beruntun |
| Perisai | 1100 | Shield ke semua bagian (+ Fortified) |
| Buku | 800 | Debuff ke Nira (Inked, Dried, Painted) |
| Kuas | 800 | Buff semua bagian (Piercing, Counter, New Ink) + panggil kroco |

- Resisten Voura bertahap (lihat `damage_taken_all_parts` di TUNING.md) dan hilang saat Raging.
- Tubuh kalah = semua alat ikut hancur = menang.
- HP dikali `boss_hp_scale` (0.12): tubuh 408, alat 96–132.
- Menambah bagian ke boss lain: isi `parts` di EnemyData. Gambar bagian harus berukuran kanvas sama
  dengan gambar tubuh (ditumpuk persis). `part_info_side` = sisi kotak info (-1 kiri, 1 kanan).
- Aksi baru: `shield_target = ALL_ALLIES` (shield ke semua musuh), `revive_part` (hidupkan bagian).

**Balance:** Pen +6/stack (dulu +15). HP musuh normal 0.19, elite 0.13. Hadiah battle naik
(normal 130–160 droplet, pilih 1 dari 4 kartu, 60% drawing tool; elite 200–260, 4 kartu, evolve 10%).
Bug: setelah tool evolve, versi biasanya tidak lagi muncul di reward/shop/event.

**Map:** tiap tahap biasa minimal `min_lanes` (2) cabang. Kalau `total_rooms` tidak cukup untuk
`total_steps`, jumlah tahap otomatis dikurangi (Elite ikut diskalakan). Sekarang 30 ruangan, 16 tahap.
Jalur antar tahap berbentuk "tangga": tidak pernah saling silang, semua node punya jalur masuk & keluar.

**UI:** kartu 110x180 (dulu 90x180) + kotak Hand lebih besar; intent musuh = ikon besar (hover = detail
musuh); shield tampil di teks bar HP ("120 / 160  +25 Shield"); angka damage muncul acak di sekitar
target, bertahan lebih lama, dan pukulan beruntun dijumlah jadi label "Total".

## Update 3: status flat, AoE, survival, panah target
- Semua status jadi flat (angka di `data/status_config.tres`, tabel di `docs/TUNING.md`).
  Piercing: +1 dmg per pukulan per stack, tembus shield 10%/stack (maks 50%), permanen sepanjang battle.
  Fortified: pukulan diterima -1 per stack, tanpa syarat shield, -1 stack tiap awal giliran.
  Counter: damage diterima + 2 per stack, sekali setelah giliran lawan, semua stack habis.
  Inked: pukulan -1 per stack. Dried: shield -2 per stack.
- Kartu yang disesuaikan: Tusukan Pamungkas (6 + 4/Piercing, tembus shield, buang Piercing), Tembus Tinta
  (12 + 2/Piercing, tembus shield), Tajam Abadi (+1/turn), Tusuk Beruntun (3/Piercing), Gandakan Tajam &
  Mata Tajam cost naik, kartu Fortified diberi stack lebih banyak. Sharpener aktif tiap 2 turn; Steel Clip
  tidak butuh shield lagi.
- Musuh: bonus damage per Piercing di Mercenary dihapus (diganti efek Piercing flat), Asah Pedang
  cooldown 2. Fortified musuh 2-3 stack. Kuas Voura tidak lagi memanggil kroco (diganti Lapisan Kuas:
  +2 Fortified ke semua bagian).
- 12 kartu baru: 6 AoE (Hujan Duri, Gelombang Kering, Sapuan Bertahan, Ledakan Balas, Coretan Lebar,
  Badai Penghabisan), 3 survival paket (Tusukan Penyerap, Tameng Darurat, Napas Tinta), 3 survival pool
  (Kuda-kuda Tajam, Serap Coretan, Perban Tinta). Paket deck sekarang 5 kartu.
- Kartu serangan 1 musuh: saat ditarik, kartu tetap di tangan dan muncul panah ke target
  (`scripts/features/battle/target_arrow.gd`).

## Update 4: deck Debuff, Rentan & Ledakkan, paket Advance
- Status baru **Rentan** (`vulnerable`): musuh menerima +1 damage per pukulan per stack, -1 stack tiap akhir giliran.
- **Ledakkan** (`detonate`): semua stack Inked + Dried + Rentan di musuh meledak jadi damage (3 per stack di kartu
  Ledakkan), lalu debuff itu habis. Bisa dipadukan dengan build healing, piercing, atau shield/fortified/counter.
- 4 paket beginner terbuka dari awal: Benteng, Ofensif, Defensif, Debuff (baru).
- 4 paket Advance (Benteng/Ofensif/Defensif/Debuff Advance, 7 kartu): dibeli sekali di halaman **Upgrade**
  seharga 150 Pure Ink, lalu bisa dicentang di halaman Pilih Deck. Tersimpan di profil (`unlocked_packs`).
- 17 kartu baru (total 103), termasuk kartu Fundalized (Benteng Abadi, Mata Air Tinta, Kutukan Abadi,
  Ritme Coretan) dan Remained (Tameng Siaga, Bilah Tersimpan, Simpanan Tinta, Noda Mengendap, Coretan Tersimpan).
- Voura: alat yang dipulihkan dipilih berbobot (Sabit > Perisai > Kuas = Buku), dan kalau semua alat hancur
  revive pasti terjadi setelah cooldown.
- Hasil sim (bot sederhana, deck dasar saja): Battle 100%, Elite 100%, full run ~7/10.

## Update 5: map lebih panjang, Raging Voura
- Map: 6 tahap sebelum Elite + 7 tahap sesudah Elite, lalu Boss (30 ruangan, 16 tahap).
- Battle normal setelah Elite: selalu 2 musuh, 35% jadi 3 (`RunState.elite_defeated`, ikut tersimpan di save).
- Voura: resisten -50% saat 4 alat hidup, berkurang ~12% tiap alat hancur. Semua alat hancur -> Mengamuk
  (heal 30%, +40 shield, semua alat pulih 75% HP), lalu Raging: tanpa resisten, 3 aksi per turn.
  Revive biasa cooldown 3 -> 2.
- Pencil: +5 -> +3 damage per stack.
- Hasil sim (bot, deck dasar saja): Battle 100%, Elite ~88%, Boss ~60% (dulu ~100%), full run 8/10.

## Update 6: 4 paket dirombak
| Paket | Fokus | Beginner (5) | Advance (7) |
|---|---|---|---|
| Benteng | Shield + Fortified + Counter, damage dari Shield | Benteng Bertingkat, Duri Siaga, Hantaman Tameng, Sayat Tameng, Tameng Darurat | Baja Tinta, Gelombang Tameng, Hantaman Benteng, Balasan Tertunda, Pantulan, Tembok Tumbuh, Benteng Abadi |
| Ofensif | All-in Piercing + sedikit survival | Asah Cepat, Fokus Ganda, Tusuk Beruntun, Tembus Tinta, Kuda-kuda Tajam | Mata Tajam, Gandakan Tajam, Tajam Abadi (+2/turn), Tusukan Pamungkas, Tusukan Penyerap, Perisai Runcing*, Tusuk Bertahan* |
| Defensif | New Ink + Ink point (support / spam) | Tinta Mengalir, Tinta Pulih, Napas Tinta, Tinta Cepat, Korban Darah* | Mata Air Tinta (+1 Ink), Sumber Tinta*, Aliran Tajam*, Tukar Darah*, Kurban Kartu*, Tinta Balik*, Simpanan Tinta |
| Debuff | Inked / Dried / Rentan lalu Ledakkan | Retak Lebar, Sebaran Tinta, Gelombang Kering, Ledakkan, Tirai Noda | Ledakan Berantai, Gandakan Noda, Hantam Noda, Letupan Basah, Kutukan Abadi, Noda Mengendap, Kabut Kering |
(* = kartu baru, total 111 kartu)

Kunci efek baru: `shield_per_piercing`, `hp_cost` (bayar HP, sisa minimal 1), `ink_per_discard`,
`new_ink_to_ink` (N stack New Ink = 1 Ink), pasif `ink_each_turn`.

## Update 7: bug fix & balancing
- Bug: halaman buku tertinggal melayang kalau kartu dimainkan saat buku masih menutup (diperbaiki).
- Bug: serangan yang habis diredam Fortified tidak punya animasi dan tidak memicu Counter (diperbaiki).
- Counter: balas langsung 3 per stack tiap kena serangan, lalu stack -25% (min 1). Kartu Counter +1 stack.
- Map: 5 ruangan, Elite, 5 ruangan, Boss.
- Event: hasil positif + bonus (+60 Ink Droplet, pilih 1 dari 3 kartu); hasil negatif sedikit lebih berat.
- Hadiah kartu: Battle 2 dari 4, Elite 3 dari 5; kartu bertema paket pilihan 2.5x lebih sering.
- Voura: HP 4000 (pengali 1.0), alat 900-1150, revive 20% + 12%/alat hilang, cooldown 1, Raging revive 2 alat.

