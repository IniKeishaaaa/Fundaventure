# Update Sprint — Battle, AI Musuh, Inventory Run

Dokumen ini merangkum perubahan di slice battle dan kontrak yang bisa dipakai anggota tim lain
(room/map, shop, UI). Semua angka gameplay sekarang ada di file `.tres` dan bisa diubah di
Inspector Godot tanpa menyentuh kode (lihat `docs/BALANCING.md`).

## Keputusan desain (hasil diskusi)

| Topik | Keputusan |
|---|---|
| Status effect | Ikut tab **Breakdown status effect** di GDD |
| Piercing | Serangan mengabaikan shield target, 1 stack terpakai tiap serangan (kartu ke semua musuh tetap 1 stack) |
| Fortified Shield | Selama punya shield, damage -50%. 1 stack terpakai tiap pukulan |
| Counter Atk | Setelah giliran lawan: 25% x damage yang diterima x stack, dibalas ke penyerang. Semua stack habis |
| Inked / Dried Ink | -5% damage / shield per stack, maksimal -50% (`debuff_cap`), tidak berkurang sendiri (`debuff_decay_per_turn = 0`) |
| Painted | Giliran berikutnya dilewati, tidak bisa ditumpuk. Hanya dipakai boss, peluang kecil + cooldown |
| Ink poin | Di bawah 3 di-reset ke 3; di atas 3 sisa ink terbawa (tab Breakdown Sistem battle) |
| Reshuffle deck | Discard dikocok balik saat deck **habis** (tab Breakdown). Ubah `reshuffle_threshold` ke 5 untuk versi Overview |
| Shield pemain | Habis di awal giliran pemain berikutnya. Shield musuh habis di awal giliran musuh itu |
| Slot drawing tool | 5 slot. Tool yang di-stack tetap 1 slot. Slot penuh: pemain memilih tool yang dibuang atau melewatkan |
| Evolve | Setelah stack tool dasar penuh, versi Reinforced **pasti** ditawarkan di reward berikutnya (dan bisa dipakai shop). Saat diambil, menggantikan tool dasar di slot yang sama |
| Max stack Compass / Ruler / Triangle Ruler | 5 (contoh dari diskusi). GDD menulis 10: cukup ubah `max_stack` di `.tres` |
| Undo | Bukan evolve. Tool Epic terpisah, peluang muncul kecil (bobot Epic 3%) |
| Difficulty | Pola yang dicentang di menu = pola yang muncul di buku gambar. Tool bentuk lain (mis. Compass tanpa lingkaran) tidak muncul di reward |
| Rarity | 4 tier: Common / Uncommon / Rare / Epic, bobot muncul 60/25/12/3, harga 100/175/200/300 |
| Boss Voura | Sementara (menunggu diskusi tim). Lebih kuat, serangan bervariasi (multi-hit, serang + shield), shield tebal, spesial memakai semua buff/debuff, Painted peluang kecil + cooldown 4 turn, sesekali memanggil Brawler |

## Alur run sementara

Main Menu → **Start** → pilih fundamental → **Mulai Run** → Battle Room normal →
reward → **pilih room berikutnya (Normal / Elite / Boss)** → ... → kalahkan Voura = run selesai.
Kalah kapan pun = run berakhir, semua kartu / drawing tool / Ink Droplet di-reset.
HP pemain terbawa antar battle (belum ada heal sampai Safe Room dibuat).

## Kontrak untuk anggota tim lain

### Room / map (Sprint 4–5)
- Masuk battle: set `RunState.current_room = RoomConfig.Type.NORMAL / ELITE / BOSS`, lalu buka `scenes/battle/battle.tscn`.
- Musuh, kesulitan gambar, dan reward per room ada di `data/rooms/*.tres` (`RoomConfig`).
- Setelah reward, `BattleController._show_room_choice()` menampilkan pilihan room sementara.
  Ganti bagian ini dengan "kembali ke map" saat sistem map siap.
- Safe Room heal: ubah `RunState.hp` (maksimal `RunState.max_hp`).

### Shop / economy
- `RewardManager.roll_cards(6)` dan `RewardManager.roll_tools(3, RunState.inventory, RunState.shapes)` sudah memakai rarity, difficulty, dan aturan evolve.
- `RewardManager.price_of(item)` = harga item (harga sendiri atau default rarity).
- `RunState.inventory.spend_droplets(n)`, `add_card(card)`, `add_tool(id)` (cek hasilnya: `SLOTS_FULL` berarti tawarkan `replace_tool`).

### Inventory (`RunInventory`)
- `deck` (tanpa batas), `tool_order` + `tool_stacks` (5 slot), `droplets`.
- `check_tool(id)` memberi tahu apa yang terjadi tanpa mengubah inventory: `ADDED`, `STACKED`, `EVOLVED`, `SLOTS_FULL`, `MAXED`.
- Run baru / kalah: `RunState.start_new_run(shapes)` / `RunState.end_run()`.
- Pure Ink dan save permanen belum disentuh (Sprint 6–7).

## File baru utama

```text
data/                         # semua angka gameplay (.tres, edit di Inspector)
scripts/features/battle/      combatant.gd, enemy_view.gd, encounter_builder.gd, room_config.gd
scripts/features/enemies/     enemy_data.gd, enemy_action.gd, enemy_ai_profile.gd, enemy_database.gd
scripts/features/drawing_tools/drawing_tool_data.gd
scripts/features/inventory/   run_inventory.gd
scripts/features/loot/        rarity.gd
scripts/features/run/         run_config.gd, run_state.gd
scripts/features/status_effects/status_config.gd
scripts/ui/popups/            modal_panel.gd, reward_popup.gd, room_choice_popup.gd, run_end_popup.gd, inventory_popup.gd
scripts/ui/cards/tool_card_ui.gd
tests/battle_sim.gd           # test aturan + simulasi balancing tanpa UI
```

Dihapus: script duplikat lama di luar `scripts/features/` (yang tidak dipakai scene mana pun dan
menyebabkan error "class_name hides a global script class"), `LootStore` (diganti `RunInventory`),
progres "map/stage" di `GameAssets` (diganti `RunState`), dan `loot_popup.gd` (diganti `reward_popup.gd`).
