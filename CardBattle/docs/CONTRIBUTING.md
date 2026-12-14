# Contributing & Sprint Workflow

## Saat mengambil task

1. Baca `docs/ARCHITECTURE.md` dan contract fitur yang disentuh.
2. Pastikan task punya acceptance criteria dan behaviour yang bisa diuji.
3. Pilih folder fitur yang menjadi pemilik behaviour tersebut. Jangan menaruh gameplay rule di scene UI.
4. Buat script/scene saat ada responsibility + caller nyata; jangan menambah `pass` manager sebagai placeholder.

## Saat menambah fitur

- Aturan murni (scoring, damage modifier, reward roll) ditempatkan di domain/rules file dalam feature owner.
- Data kartu/item/enemy dibuat data-driven; hindari duplikasi angka antara UI dan executor.
- UI mengirim intent dan menampilkan state; UI tidak langsung memanipulasi file save.
- Signal untuk perubahan state/event yang perlu diamati beberapa komponen. Gunakan Callable/direct method untuk command spesifik.
- Hindari autoload global baru tanpa alasan lifetime lintas scene yang jelas.

## Checklist sebelum merge

- [ ] Godot project dibuka tanpa parse error.
- [ ] Perubahan diuji pada scene/flow yang relevan.
- [ ] Asset path dan file casing diverifikasi.
- [ ] Tidak ada manager/script kosong atau duplikasi aturan.
- [ ] Manual/automated test yang dijalankan dicatat di PR.
- [ ] Perubahan contract/backlog didokumentasikan bila memengaruhi sprint selanjutnya.
