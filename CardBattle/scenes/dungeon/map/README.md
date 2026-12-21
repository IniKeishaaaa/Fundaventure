# SPRINT 4–5 — DUNGEON MAP SCENES

Scenes for the procedural room map and room selection. Map topology and selection rules belong in scripts/features/dungeon.

**Status:** planned; no runtime script/scene implementation yet. Create a script only when its first real responsibility and caller are defined.

## Cabang & kerapian (update)
- `min_lanes` (default 2): tiap tahap biasa (bukan START / Elite / Boss) minimal punya cabang sebanyak ini.
- Kalau `total_rooms` tidak cukup untuk `total_steps` dengan `min_lanes` cabang, jumlah tahap otomatis
  dikurangi (rata-rata `target_avg_lanes` cabang per tahap). Contoh 20 ruangan -> 11 tahap. Posisi Elite
  ikut diskalakan (`elite_step_number` 7 dari 17 -> tahap 5 dari 11).
- Node satu tahap dibagi rata dari atas ke bawah (sedikit acak), dan jalur antar tahap dibuat seperti
  tangga: tidak pernah saling silang, semua node punya jalur masuk & keluar.
