# Sprint Backlog — Fundaventure

Backlog mengikuti pembagian sprint mingguan pada GDD. Ini adalah kerangka teknis yang bisa dipecah lagi saat meeting Sabtu; jangan menganggap seluruh item di bawah sudah selesai.

## Sprint 1–3 — Core Gameplay (GDD: 6 Nov–26 Nov)

**Tujuan:** prototipe core turn-based deckbuilding dan gambar fundamental.

- [x] Pertarungan dasar dan alur turn pemain/musuh tersedia di prototype.
- [x] Data kartu + database + deck/hand/discard/fundalized pile tersedia.
- [x] Input gambar, scoring, dan multiplier akurasi tersedia.
- [x] Status effect dan drawing tool dasar sudah memiliki logic.
- [x] Validasi runtime di Godot 4.7 (parse + smoke test menu → battle → reward → pilih room).
- [x] Pisahkan test balancing dari scene UI (`tests/battle_sim.gd`).
- [x] Multi-musuh, intent, AI normal/elite/boss sesuai GDD; data monster di `.tres`.
- [x] Rarity kartu & drawing tool, inventory run (5 slot, stack, evolve), reset run.

**Definition of Done:** build dapat dibuka, battle dimulai, satu kartu dimainkan lewat drawing book, efek sesuai tier akurasi, turn musuh berjalan, menang/kalah terdeteksi.

## Sprint 4–5 — Map & Room Mechanics (GDD: 27 Nov–10 Des)

**Tujuan:** map acak dan ruang sesuai GDD.

- [ ] Bentuk graph map dengan jalur bercabang dan pilihan room.
- [ ] Room type: Battle, Elite Battle, Event, Shop, Treasure, Safe, Boss.
- [x] Battle normal/elite memberi reward sesuai aturan drop GDD (`data/rooms/*.tres`).
- [ ] Room selesai mengembalikan kontrol ke map; jalur berikutnya tervalidasi.
- [ ] Boss room wajib pada akhir jalur.

**Kontrak yang perlu disepakati sebelum coding:** `RoomType`, data node map, seed RNG per run, interface `enter/complete/exit`, reward payload, dan siapa pemilik state run.

**Definition of Done:** satu run bisa melewati map, memilih jalur, masuk/keluar room, mengambil reward, dan sampai boss tanpa mengganti scene secara ad-hoc.

## Sprint 6–7 — UI & Permanent Stats (GDD: 11 Des–24 Des)

**Tujuan:** HUD/menu/shop dan meta-progression.

- [ ] UI map dan room polish berdasarkan wireframe GDD.
- [ ] Shop menggunakan Ink Droplet untuk kartu/drawing tools.
- [ ] Pure Ink dihitung saat run berakhir (menang/kalah) sesuai aturan penalti/reward.
- [ ] Unlock deck tier dan permanent stat upgrade.
- [ ] Profile save/load; migrasi dari file prototype `progress.cfg` / `loot.cfg` bila dibutuhkan.

**Kontrak yang perlu disepakati:** `PlayerProfile`, `RunState`, `Wallet`, `Inventory`, `SaveRepository`; pemisahan currency permanen vs sementara.

**Definition of Done:** state persistent bertahan setelah restart, state run dibersihkan pada run baru, dan UI tidak menyimpan/mengubah file secara langsung.

## Sprint 8–9 — Testing & Evaluation (GDD: 25 Des–7 Jan)

- [ ] Unit test tier akurasi, status, biaya Ink, deck recycle, dan reward tables.
- [ ] Integration test battle normal/elite/boss.
- [ ] Balance kartu, musuh, drawing tool, dan reward economy.
- [ ] Profiling pada resolusi target dan perbaikan bug prioritas tinggi.

## Sprint 10 — Finishing & Publishing (GDD: 8 Jan–14 Jan)

- [ ] Final art/audio/UI pass.
- [ ] Windows export preset dan clean build.
- [ ] Uji build di mesin selain development PC.
- [ ] Itch.io page, screenshots, controls, credits, dan known issues.

## Aturan kerja Agile

- Satu issue = satu behaviour atau satu perubahan data yang bisa direview.
- Cabang: `feature/<sprint>-<nama>` / `fix/<area>-<bug>`.
- Setiap merge menyertakan: konteks, file yang berubah, cara test, hasil test, risiko regresi.
- Jangan menambah manager/autoload baru hanya untuk menghindari dependency injection.
- Jangan commit file cache `.godot/`; asset `.import` dari aset source tetap dipertahankan.
- Folder planned cukup dengan README sampai sprint dimulai dan acceptance criteria jelas.
