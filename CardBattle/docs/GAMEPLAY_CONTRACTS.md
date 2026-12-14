# Gameplay Contracts (berdasarkan GDD Fundaventure 2026)

## Identitas game

Single-player, turn-based roguelike deckbuilder untuk PC Windows. Setiap kartu yang dimainkan meminta pemain menggambar salah satu fundamental: garis, kotak, segitiga, atau lingkaran. Akurasi gambar mengubah kekuatan efek kartu.

## Aturan battle yang harus tetap konsisten

- Ink Point dasar: 3 per turn.
- Tangan maksimal: 15 kartu.
- Jika end turn, kartu non-Remained di tangan masuk discard pile; Remained tetap di tangan.
- Saat draw pile habis, discard pile dikocok kembali ke draw pile (tab Breakdown; `reshuffle_threshold` di `run_config.tres`).
- Ink di bawah 3 di-reset ke 3 tiap turn; kelebihan ink terbawa ke turn berikutnya.
- Status effect mengikuti tab Breakdown status effect (lihat `docs/BATTLE_UPDATE.md`).
- Kartu memiliki tipe Offensive, Defensive, Buff, Debuff.
- Kartu normal yang dimainkan masuk discard pile; Fundalized hanya sekali per room dan masuk pile tersendiri.
- Pemain dan musuh bergantian; pemain dapat mengakhiri turn.

## Akurasi gambar → efek kartu

| Tier | Akurasi | Multiplier |
|---|---:|---:|
| Perfect! | 90–100% | 100% |
| Keep it up! | 80–89% | 90% |
| Good! | 60–79% | 80% |
| Nice! | 35–59% | 70% |
| Di bawah 35% | <35% | 60% |

Khusus kartu Buff, akurasi 35–100% tidak mengubah efek; di bawah 35% buff MISS. Implementasi angka tunggal berada di `DrawingRules`.

## Currency dan item

- `Ink Droplet`: currency sementara di dungeon; digunakan untuk membeli kartu dan drawing tool.
- `Pure Ink`: currency permanen; digunakan untuk deck tier dan permanent stat upgrade.
- Drawing Tool: efek sementara dalam dungeon.

Jangan menyatukan dua currency tersebut dalam satu saldo. `RunInventory` (lewat `RunState`) menyimpan kartu, 5 slot drawing tool, dan Ink Droplet selama satu run; wallet Pure Ink dan profile permanen masih backlog.

## Room types dari GDD

- Battle: musuh normal; reward kartu dan drawing tool acak; Ink Droplet drop rate 100%.
- Elite Battle: elite + musuh normal; Ink Droplet, kartu, dan drawing tool dijamin.
- Event: pilihan acak, dapat memberi Ink Droplet/kartu/tool/buff/debuff.
- Shop: menjual kartu dan drawing tool.
- Treasure: chest copper/silver/gold dengan reward meningkat mengikuti tier.
- Safe: pilihan recovery atau reward mengikuti flow GDD.
- Boss: room wajib pada akhir dungeon; kemenangan menyelesaikan game/cerita.

## Cerita dan progression

Pemain berperan sebagai Nira. Kolaris adalah boss pertama yang disebut dalam GDD; Voura adalah boss akhir. Stickman/NPC membantu Nira dan terkait dengan progression cerita. Sistem NPC/story belum termasuk core battle slice.

## Status implementasi saat rebase arsitektur

**Sudah jalan:** battle multi-musuh dengan target, intent & AI normal/elite/boss (7 monster), status effect pemain & musuh, rarity kartu & drawing tool, inventory run (5 slot tool, stack, evolve), reward normal/elite, pilihan room sementara, menu start + difficulty, reset run, test aturan + simulasi balancing (`tests/battle_sim.gd`).

**Belum:** procedural dungeon/map, room graph, event/shop/treasure/safe rooms, Pure Ink/meta progression, save profile, story unlocks, stat final boss Voura.
