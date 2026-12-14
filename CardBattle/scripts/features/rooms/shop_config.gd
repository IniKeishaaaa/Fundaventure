@tool
class_name ShopConfig
extends Resource
## Shop room (res://data/rooms/shop_room.tres). Harga mengikuti rarity (run_config.tres / harga item).

@export_multiline var greeting: String = "Selamat datang! Ink Droplet-mu bisa ditukar dengan kartu dan drawing tool."
@export var card_count: int = 6
@export var tool_count: int = 3
## Pengali harga semua item (1.0 = harga normal)
@export var price_multiplier: float = 1.0
