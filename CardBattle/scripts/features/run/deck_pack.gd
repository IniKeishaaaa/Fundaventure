@tool
class_name DeckPack
extends Resource
## Paket deck tambahan yang bisa dicentang di menu sebelum run (data/decks/*.tres).
## Deck Dasar (run_config.tres -> starter_deck) selalu ikut. Tiap paket yang dicentang menambah kartunya.
## Menambah paket baru: duplikat salah satu file di data/decks, ganti id & kartu, lalu daftarkan di
## run_config.tres -> deck_packs.

@export var id: String = ""
@export var display_name: String = ""
@export_multiline var description: String = ""
## Kartu yang ditambahkan ke deck awal kalau paket ini dicentang
@export var cards: Array[CardData] = []
## Terbuka tanpa dibeli. Nanti (sistem beli) set false dan isi harga.
@export var unlocked_by_default: bool = true
## Harga Pure Ink (belum dipakai; untuk sistem beli nanti)
@export var price_pure_ink: int = 0
