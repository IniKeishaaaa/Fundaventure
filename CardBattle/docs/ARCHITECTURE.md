# Fundaventure — Architecture Guide

## Arah arsitektur

Proyek memakai **feature-first / vertical-slice architecture**. Setiap fitur gameplay memiliki tempat sendiri sehingga satu sprint bisa menambahkan satu irisan fitur dari aturan/data sampai scene/UI tanpa membuat manager global yang tidak jelas pemiliknya.

Prinsip utama:

1. **Satu sumber kebenaran per aturan.** Contoh: multiplier akurasi ada di `DrawingRules`, bukan dihitung ulang di `BookUI`, `BattleController`, dan `CardEffectExecutor`.
2. **Domain tidak bergantung pada UI.** `CardEffectExecutor`, `BattleManager`, dan `DrawingRules` tidak perlu tahu layout Control. UI memanggil aturan dan menampilkan hasilnya.
3. **Orkestrator tipis.** `BattleController` menyambungkan komponen dan menangani input/urutan async; perhitungan battle tetap di `BattleManager`, `TurnManager`, dan executor.
4. **Signal untuk notifikasi lintas komponen; pemanggilan langsung untuk operasi yang memang diminta.** Jangan membuat `EventBus` global untuk semua hal.
5. **Autoload dibatasi.** Saat ini tidak ada autoload wajib. Tambahkan satu hanya jika state/service benar-benar perlu hidup lintas scene dan tidak cocok sebagai dependency eksplisit.
6. **Tidak membuat script kosong.** Untuk sprint mendatang, folder memiliki `README.md` berisi tujuan, batas tanggung jawab, dan kontrak yang perlu diputuskan. Script dibuat ketika ada behaviour nyata yang bisa diuji.

## Struktur folder

```text
Fundaventure/
├── project.godot
├── assets/                         # asset asli; struktur/path dijaga
├── scenes/
│   ├── main_menu/                  # entry point prototipe
│   ├── battle/                     # reusable battle scene
│   ├── dungeon/map/                # Sprint 4–5
│   ├── dungeon/rooms/               # satu scene per room type
│   └── ui/                         # screen UI per feature
├── scripts/
│   ├── core/                       # utilitas lintas fitur (asset lookup)
│   ├── features/
│   │   ├── battle/                 # battle orchestration, turns, state, room config, encounter, FX, enemy view
│   │   ├── cards/                  # resource kartu, database, deck, effect executor
│   │   ├── drawing/                # input gambar, pad, buku, scoring rules
│   │   ├── drawing_tools/           # tool run-based
│   │   ├── enemies/                # EnemyData/EnemyAction/EnemyAIProfile + AI
│   │   ├── player/                 # data player selama battle
│   │   ├── status_effects/          # status state + kalkulasi efek
│   │   ├── rewards/                # undian reward & item shop (rarity, difficulty, evolve)
│   │   ├── inventory/              # RunInventory: deck, 5 slot drawing tool, Ink Droplet
│   │   ├── loot/                   # Rarity (tier, warna, undian berbobot)
│   │   ├── run/                    # RunConfig + RunState (state run lintas scene, tanpa autoload)
│   │   ├── economy/                # shop/wallet selanjutnya
│   │   ├── dungeon/                # Sprint 4–5
│   │   ├── events/                 # Sprint 4–5
│   │   └── progression/            # Sprint 6–7
│   └── ui/
│       ├── cards/                  # reusable card/pile widgets
│       ├── popups/                 # popup reusable
│       └── screens/                # menu/screen controllers
├── data/                           # angka gameplay (.tres): kartu, tool, monster, AI, room, run, status
├── docs/                           # keputusan arsitektur, backlog, kontrak, balancing
└── tests/                           # validator + test selanjutnya
```

## Dependency flow

```text
Main Menu / Room Scene
        │
        ▼
Feature Controller (input + orchestration)
        │
        ├── Domain / Rules ──► Data (Resource / RefCounted)
        │
        └── UI Presenter ────► Signals / callbacks
```

Dalam battle prototype:

- `BattleController` membaca `RunState.current_room` → `RoomConfig`, membuat musuh lewat `EncounterBuilder`, lalu menghubungkan `PlayerBattleData`, `EnemyInstance`, `DeckManager`, `BattleManager`, `DrawingToolManager`, `CardEffectExecutor`, `TurnManager`, `BattleUI`, dan `BattleFX`.
- `PlayerBattleData` dan `EnemyInstance` sama-sama turunan `Combatant`, sehingga aturan status berlaku sama untuk pemain dan musuh.
- `BattleManager` menjadi pusat mutasi state battle (damage, shield, status, Counter, target, summon) dan memancarkan `state_changed` / `battle_ended` / `enemy_added` serta `presentation_requested`. Ia tidak memegang object `BattleFX`.
- `TurnManager` memiliki alur start/end turn (async, jeda lewat `wait` Callable) dan memanggil `EnemyAI` (plan = intent, execute) serta `StatusEffectExecutor`.
- `DeckManager` mengelola draw/hand/discard/fundalized piles.
- `DrawingRules` memegang tier akurasi sesuai tabel GDD; `BookUI` hanya mengumpulkan input dan menampilkan feedback. `DrawPad` memiliki styling canvas sendiri dan tidak mengambil konstanta dari `BookUI`.
- `BattleController` menjadi composition root yang menerjemahkan `presentation_requested` dari logic battle menjadi pemanggilan `BattleFX`.
- `RunState` (static) menyimpan state run: pola gambar, HP, room berikutnya, dan `RunInventory`. Belum disimpan ke file; profile/save permanen tetap Sprint 6–7.
- Angka gameplay berada di Resource `.tres` di `data/` (lihat `docs/BALANCING.md`), bukan konstanta di script.

## Kontrak data yang perlu dijaga

- Kartu: `CardData` Resource (`data/cards/*.tres`); `id` stabil, `type`, `rarity`, `ink_cost`, `fx`, `remained`, `fundalized`.
- Drawing tool: `DrawingToolData` (`data/drawing_tools/*.tres`); `effect`, `max_stack`, `evolves_to`, `shapes`.
- Musuh: `EnemyData` + `EnemyAction` + `EnemyAIProfile` (`data/enemies/`).
- Efek kartu: data efek berada pada `CardData.fx`; interpreter tunggalnya `CardEffectExecutor`.
- Akurasi: float 0.0–1.0; tier didefinisikan di `DrawingRules`.
- Battle state: data sementara battle, jangan disimpan ke profile permanen secara langsung.
- Run economy: kartu, drawing tool, dan Ink Droplet bersifat sementara dalam run (`RunInventory`), di-reset saat run baru/kalah.
- Meta progression: Pure Ink, deck tier, dan stat upgrade adalah persistent profile data; implementasikan terpisah dari `RunInventory`.

## Apa yang belum dibuat (disengaja)

Map procedural dan room routing (sementara: pilihan Normal/Elite/Boss setelah battle), event/shop/treasure/safe room, wallet/shop final, Pure Ink/meta progression, profile save/load, settings, belum diimplementasikan. Test aturan + simulasi balancing ada di `tests/battle_sim.gd`. Folder dan acceptance criteria awal tersedia di `SPRINT_BACKLOG.md`. Jangan menganggap adanya folder sebagai fitur yang sudah selesai.


## Script template yang dihilangkan

Script `pass` seperti `CardManager`, `HandManager`, `DiscardManager`, `DrawingManager`, `PlayerController`, `RunManager`, `ProgressionManager`, serta beberapa controller enemy tidak dipertahankan sebagai placeholder. Tanggung jawabnya belum punya kontrak/implementasi yang nyata. Saat sprint pemiliknya dimulai, buat file yang spesifik dan langsung isi dengan behaviour yang dapat diuji; tidak perlu menghidupkan kembali nama manager lama secara otomatis.
