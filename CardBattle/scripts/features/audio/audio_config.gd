@tool
class_name AudioConfig
extends Resource
## Setting musik & sound effect (res://data/audio_config.tres). Ganti file / volume di Inspector.
## Musik per room: kosongkan = hening di room itu. SFX: isi beberapa file = dipilih acak (variasi).

@export_group("Volume (dB, 0 = normal, -6 = setengah)")
@export_range(-40.0, 6.0, 0.5) var music_volume_db: float = -8.0
@export_range(-40.0, 6.0, 0.5) var sfx_volume_db: float = -4.0
## Lama crossfade antar lagu (detik)
@export_range(0.0, 5.0, 0.1) var music_fade: float = 1.2

@export_group("Musik per room")
@export var music_main_menu: AudioStream
@export var music_map: AudioStream
@export var music_normal_battle: AudioStream
@export var music_elite_battle: AudioStream
@export var music_boss_battle: AudioStream
@export var music_event: AudioStream
@export var music_shop: AudioStream
@export var music_treasure: AudioStream
@export var music_safe: AudioStream

@export_group("Sound effect")
## Serangan kena (Nira atau musuh)
@export var sfx_hit: Array[AudioStream] = []
## Dapat shield / serangan tertahan shield
@export var sfx_shield: Array[AudioStream] = []
## Kartu dimainkan / diambil dari hadiah
@export var sfx_card: Array[AudioStream] = []
## Buku dibuka / halaman dibalik
@export var sfx_page: Array[AudioStream] = []
## Suara goresan selama jari / mouse menggambar (diputar berulang sampai goresan selesai)
@export var sfx_draw_loop: Array[AudioStream] = []
## Dapat Ink Droplet / membeli di shop
@export var sfx_coin: Array[AudioStream] = []
## Membuka hadiah (popup hadiah muncul)
@export var sfx_reward: Array[AudioStream] = []
