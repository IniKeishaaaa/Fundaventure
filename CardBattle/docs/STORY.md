# Cerita, Profil, Tutorial, Arcade

## Alur
1. **Layar judul** (latar hitam + partikel putih): Start Game / Load Game / Keluar.
   - Start Game memakai profil yang terakhir di-load. Belum ada profil -> ketik nama -> profil baru.
   - Load Game (muncul kalau sudah ada profil): 3 slot, Muat / Hapus / Buat Profil.
2. **Profil baru**: cutscene intro -> Nira bangun & bertemu Morren (VN) -> tutorial.
3. **Tutorial** (peta tetap): Battle -> Event -> Treasure -> Battle 2 -> Shop -> Elite -> Safe -> Boss Voura.
   Pemain tidak bisa kalah (Morren memulihkan HP ke 70%). Voura tidak bisa dikalahkan; di awal giliran ke-4
   ia melancarkan serangan mematikan -> Nira & Morren jatuh ke Abyss -> pilih deck -> story run.
4. **Story run**: run biasa. Voura dikalahkan -> outro (Voura jatuh, getar, beacon, putih) -> kota tanpa Voura.
5. **Arcade** terbuka setelah tamat: run tanpa cerita; setelah Voura bisa lanjut ke putaran berikutnya
   (deck tetap, HP pulih 30%, musuh HP +25% & damage +15% per putaran). Rekor putaran tersimpan di profil.

## File yang bisa diedit
| Apa | File |
|---|---|
| Semua dialog (VN) | `data/story/*.tres` -> field `text` di Inspector. Format: `nira:surprised: kalimat`, `morren:happy: ...`, `voura: ...`, `shopkeeper: ...` (Tuan Folio, `shopkeeper:unknown:` = nama "???"), `narrator: ...`, `@shake 20`, `@wait 0.5`, `@sfx hit`, `@focus hand` |
| Sorotan tutorial (`@focus`) | Kunci: hp, hud, tools, status, player, enemy, intent, enemy_hp, enemy_status, hand, card, end_turn, discard, ink, deck, book, droplets, drag (demo geser kartu ke musuh). `@focus` kosong = kembali ke VN biasa. Kalimat setelahnya muncul di bar melayang dengan potret pembicara |
| Potongan setengah badan / ukuran potret | `scripts/features/story/vn_overlay.gd`: SPEAKERS (crop & head, px gambar sumber) dan SLOTS (posisi di layar, "big" = Voura) |
| Sound effect cerita | `data/audio_config.tres` grup "Cerita & VN" (vn_blip, vn_next, vn_enter, vn_emote, chime, whoosh, rumble, sparkle, impact, drone). File bawaan di `assets/audio/sfx/story/`, boleh diganti |
| Ekspresi Nira | `assets/textures/story/nira/face_<ekspresi>.png` (neutral, speaking, surprised, scared) di atas `nira_base.png` |
| Morren | `assets/textures/story/morren/`: base + face_normal / face_think + hand_wave / hand_think (kanvas 1200x1600). Ekspresi -> wajah & tangan di `vn_overlay.gd` MORREN_POSE |
| Tuan Folio / Voura (VN) | `assets/textures/story/shopkeeper/shopkeeper.png`, `assets/textures/story/voura/voura_vn.png` (Voura tanpa alat, setengah badan). Naskah yang ada Voura-nya memakai "mode Voura": Voura besar di kiri, Nira (dibalik) & Morren di kanan |
| Penjelasan status di tutorial | `tutorial_director.gd`: STATUS_TUTORIAL |
| Kartu temuan Morren (contoh Fundalized & Remained, battle 2 tutorial) | `tutorial_director.gd`: FOUND_CARDS |
| Narasi & kecepatan intro | `scenes/story/intro_cutscene.tscn` -> Inspector: narration_1..6, speed |
| Gambar intro | `assets/textures/story/intro/` |
| Urutan ruangan & musuh tutorial | `scripts/features/story/tutorial_director.gd` (ROOM_ORDER, encounter()) |
| HP Voura di tutorial / giliran serangan mematikan / HP dipulihkan Morren | `tutorial_director.gd`: BOSS_HP_FLOOR (0.85), BOSS_FATAL_TURN (4), SAVE_HP_PERCENT (0.7) |
| Skala musuh Arcade | `scripts/features/story/story_flow.gd`: arcade_hp_mult / arcade_damage_mult |
| Droplet awal tutorial | `story_flow.gd`: TUTORIAL_DROPLETS (150) |

## Naskah dan kapan diputar
| Naskah | Kapan |
|---|---|
| tut_wake | setelah intro (Nira bangun, bertemu Morren, monster muncul) |
| tut_b1_start / tut_b1_draw / tut_b1_ink / tut_b1_win | battle tutorial pertama: awal, buku pertama terbuka, setelah kartu pertama, menang |
| tut_map | peta pertama kali dibuka (Morren memberi peta yang suka berubah) |
| tut_event / tut_treasure / tut_shop / tut_safe | masuk ruangan itu di tutorial |
| tut_b2_start / tut_b2_win | battle 2 (lawan sendiri, musuh memberi Inked). Status pertama kali muncul -> Morren menjelaskan (teks dari StatusManager) |
| tut_elite | awal battle elite tutorial |
| tut_boss_pre / tut_boss_mid / tut_boss_fatal / tut_fall | boss Voura tutorial |
| tut_saved | pemain tumbang di tutorial |
| tut_abyss | di dasar Abyss setelah tutorial |
| story_boss_pre | story mode: awal battle melawan Voura |
| story_voura_rage | story mode: semua alat Voura hancur (sebelum Mengamuk) |
| story_voura_defeat | story mode: Voura kalah, sebelum animasi mengerang (kedip putih-hitam), meledak, jatuh, beacon |
| outro_quake / outro_end | outro story |
| arcade_unlocked | setelah tamat pertama kali |

## Save
- `user://fundaventure_profiles.cfg` (slot terakhir), `user://profile_<n>.cfg`, `user://run_<n>.save`.
- Save lama (sebelum ada profil) otomatis dipindah ke slot 1 bernama "Nira" (intro & tutorial dianggap selesai).

## Main menu rak buku (tempat persembunyian Morren)
- Layar judul (Start Game / Load Game): latar hitam + partikel, musik `music_start_menu`.
- Setelah profil dipilih: `scripts/ui/screens/library_menu.gd` (rak buku fisheye mengikuti kursor, musik `music_main_menu`).
  Gambar di `assets/textures/menu/library/`. Atur kekuatan lengkung (`strength`), seberapa jauh pusatnya ikut kursor (`follow`),
  dan kecepatan kamera (`smooth`) di script itu. Posisi tombol buku: konstanta `BUTTONS` (posisi di komposisi 1920x1080).
- Tiap tombol membuka buku (`menu_book.gd`, aset buku battle) dengan pembatas buku sebagai tab. Isinya di `main_menu_books.gd`:
  PLAY (Story / Arcade), COLLECTION (Kartu / Alat / Status / Musuh), SHOP (Max HP / Deck Advance), SETTING (Suara / Profil).
- Tema kertas untuk semua popup, tombol & tooltip: `scripts/ui/paper_ui.gd`.

## Tombol di VN
- "Lewati" = lewati percakapan ini. "Lewati Tutorial" (hanya di tutorial) = semua penjelasan Morren berikutnya dilewati;
  dialog cerita (TutorialDirector.STORY_IDS) tetap diputar.
