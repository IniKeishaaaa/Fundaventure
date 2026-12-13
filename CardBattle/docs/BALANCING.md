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

12 kartu: 2x Tarik Dua (draw 2, cost 0), 2x Tinta Pulih (healing lewat New Ink, cost 1),
4x Perisai Tinta (10 shield, cost 1), 3x Tebas (14 dmg, cost 1), 1x Tusukan (22 dmg, cost 2).
