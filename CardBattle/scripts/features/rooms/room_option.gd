@tool
class_name RoomOption
extends Resource
## Satu pilihan / hadiah di event room, safe room, dan isi peti treasure (GDD tab Breakdown Room).
## Dijalankan oleh RoomOptionRunner. Teks tombol bisa diubah di Inspector.

enum Effect {
	RANDOM_CARD,          # dapat `amount` kartu acak
	RANDOM_TOOL,          # dapat `amount` drawing tool acak
	PICK_CARD,            # pilih `picks` dari `choices` kartu
	PICK_TOOL,            # pilih `picks` dari `choices` drawing tool
	REMOVE_CARD,          # pilih 1 kartu di deck untuk dihapus
	REMOVE_CARD_GET_TWO,  # hapus 1 kartu, dapat `amount` kartu acak
	SWAP_TOOL,            # hapus 1 drawing tool, pilih 1 dari `choices` drawing tool
	REMOVE_TOOL,          # hapus 1 drawing tool
	REPLACE_ALL_CARDS,    # semua kartu ditukar kartu acak (jumlah sama)
	ADD_FUNDALIZED,       # 1 kartu acak jadi Fundalized
	ADD_REMAINED,         # 1 kartu acak jadi Remained
	GAIN_DROPLETS,        # + `amount` Ink Droplet
	LOSE_DROPLETS,        # - `amount` Ink Droplet
	HEAL_PERCENT,         # heal `amount` % Max HP
	RANDOM_EVOLVED_TOOL,  # dapat 1 drawing tool evolve acak
	LOSE_HP_PERCENT,      # kehilangan `amount` % Max HP (tidak sampai mati)
}

@export var effect: Effect = Effect.RANDOM_CARD
## Teks tombol / baris hadiah. Di event: teks cerita hasilnya. Kosong = teks otomatis
@export_multiline var text: String = ""
@export var amount: int = 1
@export var choices: int = 3
@export var picks: int = 1
## Opsi merugikan (event room: maksimal 1 per event)
@export var harmful: bool = false
## Kartu pilihan memakai rarity tinggi (Gold chest)
@export var high_rarity: bool = false
@export var weight: int = 10


func label() -> String:
	return text if text != "" else effect_label()


## Teks efek otomatis (tanpa cerita), contoh "Dapat 100 Ink Droplet".
func effect_label() -> String:
	match effect:
		Effect.RANDOM_CARD:
			return "Dapat %d kartu acak" % amount
		Effect.RANDOM_TOOL:
			return "Dapat %d drawing tool acak" % amount
		Effect.PICK_CARD:
			return "Pilih %d dari %d kartu%s" % [picks, choices, " (rarity tinggi)" if high_rarity else ""]
		Effect.PICK_TOOL:
			return "Pilih %d dari %d drawing tool" % [picks, choices]
		Effect.REMOVE_CARD:
			return "Hapus 1 kartu dari deck"
		Effect.REMOVE_CARD_GET_TWO:
			return "Hapus 1 kartu, dapat %d kartu acak" % amount
		Effect.SWAP_TOOL:
			return "Buang 1 drawing tool, pilih 1 dari %d drawing tool" % choices
		Effect.REMOVE_TOOL:
			return "Hapus 1 drawing tool"
		Effect.REPLACE_ALL_CARDS:
			return "Tukar SEMUA kartu dengan kartu acak"
		Effect.ADD_FUNDALIZED:
			return "1 kartu acak menjadi Fundalized"
		Effect.ADD_REMAINED:
			return "1 kartu acak menjadi Remained"
		Effect.GAIN_DROPLETS:
			return "Dapat %d Ink Droplet" % amount
		Effect.LOSE_DROPLETS:
			return "Kehilangan %d Ink Droplet" % amount
		Effect.HEAL_PERCENT:
			return "Pulihkan %d%% HP" % amount
		Effect.RANDOM_EVOLVED_TOOL:
			return "Dapat 1 drawing tool evolve acak"
		Effect.LOSE_HP_PERCENT:
			return "Kehilangan %d%% HP" % amount
	return "?"
