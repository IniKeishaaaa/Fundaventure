# Dev-tool (cheat & preset musuh)

Hanya aktif di editor Godot / build debug (`DevTools.ENABLED` di `scripts/dev/dev_tools.gd`).
Dibuat otomatis oleh autoload GameMenu, jadi tidak perlu mengubah project.godot.

## Cara pakai
- **Ketik kodenya** kapan saja saat main (seperti cheat GTA San Andreas). Huruf besar/kecil sama saja.
- **F1** = buka/tutup panel: daftar cheat, tombol preset musuh, tombol God / Ink / Perfect / Kill all / HP penuh.
- Status aktif tampil di pojok kiri bawah (`DEV | Musuh: Nightmare | God ...`). Pilihan tersimpan di `user://fundaventure_settings.cfg`.

| Kode | Efek |
|---|---|
| HESOYAM | HP penuh + 30 shield + 1000 Ink Droplet |
| BAGUVIX | God mode (Nira tidak kena damage), ketik lagi = mati |
| INKALL | Ink tidak habis |
| PERFECT | Semua gambar dihitung Perfect |
| KILLALL | Kalahkan semua musuh (bisa untuk tes outro Voura) |
| HPONE | HP Nira jadi 1 |
| TOOLBOX | Semua drawing tool (sebanyak slot) |
| CARDPACK | 3 kartu acak |
| SKIPROOM | Kembali ke peta |
| UNLOCKALL | Story tamat + Arcade terbuka (profil aktif) |
| NORMALMODE / HARDMODE / BRUTALMODE / NIGHTMARE | Preset musuh (berlaku mulai battle berikutnya) |
| CHEATSOFF | Matikan God / Ink / Perfect |

## Preset musuh
File: `data/dev/presets/normal.tres`, `hard.tres`, `brutal.tres`, `nightmare.tres` (script `scripts/dev/enemy_preset.gd`).
Buka di Inspector dan ubah angkanya sendiri:
- **HP & damage**: pengali HP per kategori (normal / elite / boss), damage, shield.
- **Perilaku**: tambahan aksi per turn, peluang aksi ekstra, *aggression* (0 = biasa, 1 = selalu serangan terberat),
  tambahan peluang buff/debuff/summon dan bertahan, status & shield di awal battle.
- **Boss**: tambahan aksi boss, tambahan peluang revive alat, **Voura OG**, status tambahan untuk semua alat Voura.

Tutorial tidak terpengaruh preset.

**Nightmare**: HP x2, damage x1.9, +1 aksi, aggression penuh, mulai dengan 2 Piercing + 2 Fortified + 30 shield.
Voura kembali ke versi OG (saat alat & revive pertama kali masuk: HP 3400, alat 1000/1100/800/800, tiap alat
beraksi sendiri, revive alat cooldown 3, resisten -50% tetap, belum ada Mengamuk) dan semua alatnya mulai dengan 3 Counter.
