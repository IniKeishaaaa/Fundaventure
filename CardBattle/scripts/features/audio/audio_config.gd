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
## Layar judul (Start Game / Load Game)
@export var music_start_menu: AudioStream
## Main menu rak buku (setelah profil dipilih)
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

@export_group("Cerita & VN")
## Bunyi kecil saat huruf dialog muncul (pelan, beberapa huruf sekali)
@export var sfx_vn_blip: Array[AudioStream] = []
## Klik lanjut ke kalimat berikutnya
@export var sfx_vn_next: Array[AudioStream] = []
## Karakter baru muncul di layar
@export var sfx_vn_enter: Array[AudioStream] = []
## Ekspresi kaget (tanda "!")
@export var sfx_vn_emote: Array[AudioStream] = []
## Panduan tutorial menyorot sesuatu
@export var sfx_chime: Array[AudioStream] = []
## Transisi / kamera bergerak (intro)
@export var sfx_whoosh: Array[AudioStream] = []
## Gemuruh (Voura muncul, tempat runtuh)
@export var sfx_rumble: Array[AudioStream] = []
## Benda / orang berubah jadi bentuk sederhana
@export var sfx_sparkle: Array[AudioStream] = []
## Kilatan putih / dentuman
@export var sfx_impact: Array[AudioStream] = []
## Suasana gelap di latar intro
@export var sfx_drone: Array[AudioStream] = []

@export_group("Voura & UI")
## Erangan Voura (Mengamuk, alat hancur, VN, battle)
@export var sfx_voura_groan: Array[AudioStream] = []
## Voura kesakitan panjang (dikalahkan, outro)
@export var sfx_voura_agony: Array[AudioStream] = []
## Dengung Voura (latar intro saat Voura muncul)
@export var sfx_voura_ambience: Array[AudioStream] = []
## Kursor masuk ke tombol
@export var sfx_ui_hover: Array[AudioStream] = []

@export_group("Lagu cadangan (belum dipakai)")
@export var music_extra: Array[AudioStream] = []
