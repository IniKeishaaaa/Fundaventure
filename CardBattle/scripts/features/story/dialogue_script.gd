class_name DialogueScript
extends Resource
## Naskah dialog gaya visual novel. Isinya teks biasa (bisa diedit langsung di Inspector Godot),
## satu baris = satu kalimat:
##
##   nira:surprised: Hah? Ini di mana?
##   morren:happy: Akhirnya ada yang bangun!
##   voura: ...Masih ada yang punya warna.
##   narrator: (teks tanpa pembicara, mis. narasi)
##   @shake            -> layar bergetar
##   @wait 0.6         -> jeda (detik)
##   @sfx hit          -> efek suara (nama di data/audio_config.tres)
##   @focus hand       -> tutorial: sorot bagian layar (lihat VNOverlay). "@focus" kosong = selesai
##   # komentar        -> diabaikan
##
## Pembicara: nira, morren, voura, shopkeeper (Tuan Folio), narrator. Ekspresi (opsional):
##   nira       : neutral, speaking, surprised, scared
##   morren     : neutral, happy, point, surprised (wajah biasa) / worried, think (wajah berpikir)
##   shopkeeper : unknown = nama tampil "???"
##   (kosong = ekspresi standar pembicara itu)

@export_multiline var text: String = ""


## Hasil: Array of Dictionary {"kind": "line"/"shake"/"wait"/"sfx", "speaker", "expr", "text", "value"}
func parse() -> Array:
	return DialogueScript.parse_text(text)


static func parse_text(src: String) -> Array:
	var out: Array = []
	for raw in src.replace("\r", "").split("\n"):
		var line := raw.strip_edges()
		if line == "" or line.begins_with("#"):
			continue
		if line.begins_with("@"):
			var parts := line.substr(1).split(" ", false, 1)
			out.append({"kind": parts[0].to_lower(), "value": parts[1] if parts.size() > 1 else ""})
			continue
		var speaker := "narrator"
		var expr := ""
		var body := line
		var first := line.find(":")
		if first > 0 and first < 12:
			speaker = line.substr(0, first).strip_edges().to_lower()
			body = line.substr(first + 1)
			var second := body.find(":")
			if second >= 0 and second < 12 and not body.substr(0, second).contains(" "):
				expr = body.substr(0, second).strip_edges().to_lower()
				body = body.substr(second + 1)
		out.append({"kind": "line", "speaker": speaker, "expr": expr, "text": body.strip_edges()})
	return out


## Naskah berdasarkan id: data/story/<id>.tres
static func by_id(id: String) -> DialogueScript:
	var path := "res://data/story/%s.tres" % id
	if not ResourceLoader.exists(path):
		push_warning("DialogueScript: naskah '%s' tidak ada" % id)
		return null
	return load(path) as DialogueScript
