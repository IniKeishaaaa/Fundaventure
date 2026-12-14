# Fundaventure — Agile Project Structure

Rebase struktur ini dibuat dari arsip proyek asli dan **GDD Fundaventure 2026**. Fokusnya adalah fondasi core gameplay dan struktur feature-first yang dapat dikembangkan per sprint.

## Membuka proyek

1. Ekstrak ZIP ke folder kerja.
2. Buka Godot Project Manager → **Import**.
3. Pilih folder yang berisi `project.godot`.
4. Jalankan proyek; scene awal adalah Main Menu.

Target resolusi mengikuti GDD: 1920×1080 (16:9), target platform Windows PC.

## Status

- Struktur script aktif dipindahkan ke `scripts/features/<feature>`.
- Aset source dan `.import` metadata dipertahankan.
- Menu awal minimal ditambahkan untuk memilih fundamental gambar dan memulai battle.
- Scoring tier diekstrak ke `DrawingRules`; battle/effect tidak lagi meminta tier dari `BookUI`.
- Template `.gd` kosong dihapus. Sprint berikutnya memiliki folder + `README.md` kontrak awal.
- Battle slice (update terbaru): multi-musuh + AI sesuai GDD, rarity, inventory run, reward, pilihan room sementara. Detail di `docs/BATTLE_UPDATE.md`, cara balancing di `docs/BALANCING.md`.
- Sudah dicek di Godot 4.7.1 (parse + smoke test headless) dan `tests/battle_sim.gd` lulus.

## Dokumen untuk melanjutkan

- `docs/ARCHITECTURE.md` — batas modul dan dependency flow.
- `docs/GAMEPLAY_CONTRACTS.md` — aturan yang bersumber dari GDD.
- `docs/SPRINT_BACKLOG.md` — pekerjaan per sprint dan Definition of Done.
- `docs/CONTRIBUTING.md` — cara menambahkan fitur tanpa menambah coupling.
- `docs/BATTLE_UPDATE.md` — keputusan desain battle + kontrak untuk room/shop.
- `docs/BALANCING.md` — mengubah angka lewat Inspector, tanpa coding.
- `docs/ROOMS.md` — logika & tampilan tiap room, Pure Ink, layar menang/kalah.
- `docs/LAYOUT.md` — mengatur posisi buku, kartu, karakter di editor (node Layout), tanpa coding.
- `tests/validate_project.py` — validasi statis folder/path/placeholder.
- `tests/battle_sim.gd` — test aturan + simulasi balancing.

Jangan menganggap folder yang berisi README sebagai fitur yang sudah selesai; itu adalah ruang lingkup sprint yang belum diimplementasikan.
