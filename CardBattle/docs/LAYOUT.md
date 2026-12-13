# Mengatur Tampilan Battle (tanpa kode)

Buka `scenes/battle/battle.tscn`, lalu pilih node **Layout** di panel Scene. Di viewport 2D akan muncul
kotak-kotak garis berwarna. Kotak ini hanya panduan editor; saat game berjalan kotaknya tidak terlihat,
tapi UI battle mengikuti posisi dan ukurannya.

| Kotak | Mengatur |
|---|---|
| `PlayerArea` (biru) | Tempat Nira. Kaki Nira menempel di sisi bawah kotak; ukuran gambar menyesuaikan kotak |
| `EnemyArea` (merah) | Tempat musuh berjajar. Sisi bawah = garis pijakan musuh |
| `BookIdle` (kuning) | Buku agak tertutup (`Bukuclose.png`) saat memilih kartu |
| `BookIdle/Tab*` | Posisi & ukuran pita saat buku idle: `TabEndTurn`, `TabDiscard`, `TabInk`, `TabDeck` |
| `BookDrawing` (hijau) | Buku terbuka (`Bukuopen.png`) saat menggambar. Buku naik dari BookIdle ke sini |
| `BookDrawing/LeftPage` | Halaman kiri: kartu yang dipilih |
| `BookDrawing/RightPage` | Halaman kanan: area menggambar pola |
| `BookDrawing/Tab*` | Posisi & ukuran pita saat buku terbuka |
| `Hand` (ungu) | Kartu di tangan. **Tinggi kotak = tinggi kartu**, jadi kartu ikut membesar/mengecil |
| `HandDrawing` (ungu tua) | Posisi kartu di tangan saat buku terbuka (turun, setengah keluar layar, tetap terlihat) |
| `Message` | Teks info giliran |
| `FundalizedPile` | Tumpukan kartu Fundalized |

Cara pakai:
1. Klik kotaknya (atau pilih di panel Scene), lalu geser / tarik sudutnya di viewport.
   Untuk angka persis, isi `Position` dan `Size` di Inspector (bagian Layout → Transform).
2. Preview battle di editor langsung ikut berubah.
3. Simpan scene (Ctrl+S) lalu jalankan game.

Tips:
- `Layout` → Inspector → **Show Book Preview** menampilkan gambar buku tipis di dalam kotak BookIdle /
  BookDrawing supaya halaman dan pita mudah dicocokkan dengan gambarnya.
- Kotak `Tab*` dan `LeftPage` / `RightPage` adalah anak kotak buku, jadi ikut berpindah saat kotak buku digeser.
- Kalau sebuah kotak terhapus, posisi bawaan di `scripts/features/battle/battle_layout.gd` (`DEFAULTS`) yang dipakai.

## Kontrol kartu

- **Hover**: kartu naik dan membesar.
- **Drag kartu single-target ke musuh**: musuh tersorot. Lepas untuk menarget musuh itu.
  Kalau hanya ada 1 musuh, lepas di mana saja di atas tangan.
- **Drag kartu lain** (shield, buff, serangan ke semua musuh): lepas di atas area tangan.
- **Klik kartu**: dimainkan ke target yang sedang dipilih (klik musuh untuk mengganti target).
- Setelah kartu dipilih, buku agak tertutup bergeser turun dan buku terbuka bergeser naik (tanpa fade),
  kartu di tangan turun ke `HandDrawing` dan tetap terlihat di bawah. Setelah menggambar, semuanya
  bergeser kembali. Jarak & kecepatan geser: `SLIDE_DISTANCE` dan `ANIM_TIME` di `book_ui.gd`.

Fitur lama "Bake To Scene" dihapus karena digantikan kotak Layout ini.

## Ikon status effect

Status yang dimiliki Nira / musuh tampil sebagai ikon bulat di atas nama dan bar HP, dengan angka stack
di pojok. Arahkan cursor ke ikon untuk melihat nama dan penjelasannya. Ikon sementara digambar kode
(`scripts/features/status_effects/status_icon.gd`). Kalau gambar ikon sudah ada, isi path-nya di
`ICON_PATHS` di file itu. Jarak bar HP musuh ke kepala: `BAR_GAP` di `enemy_view.gd`;
lebar bar HP Nira: `PLAYER_BAR_WIDTH` di `battle_ui.gd`.
