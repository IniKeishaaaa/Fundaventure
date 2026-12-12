# Gameplay Contracts (berdasarkan GDD Fundaventure 2026)

## Identitas game

Single-player, turn-based roguelike deckbuilder untuk PC Windows. Setiap kartu yang dimainkan meminta pemain menggambar salah satu fundamental: garis, kotak, segitiga, atau lingkaran. Akurasi gambar mengubah kekuatan efek kartu.

## Aturan battle yang harus tetap konsisten

- Ink Point dasar: 3 per turn.
- Tangan maksimal: 15 kartu.
- Jika end turn, kartu non-Remained di tangan masuk discard pile; Remained tetap di tangan.
- Saat draw pile habis atau tersisa 5 kartu, discard pile dikocok kembali ke draw pile.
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

Jangan menyatukan dua currency tersebut dalam satu saldo. `LootStore` saat ini adalah penyimpanan prototype untuk hasil battle/loot; wallet dan profile permanen masih backlog.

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

**Ada sebagai logic prototype:** battle satu musuh, turn manager, deck/card database, drawing book/pad, akurasi, status effects, drawing tool logic, loot popup/store.

**Belum menjadi vertical slice end-to-end:** procedural dungeon/map, room graph, multi-enemy battle, elite/boss encounter orchestration, event/shop/treasure/safe rooms, Pure Ink/meta progression, save profile yang menyatukan seluruh run, story unlocks, automated gameplay tests.
