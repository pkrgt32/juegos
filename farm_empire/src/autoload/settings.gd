extends Node
## Preferencias del jugador, independientes de la partida.

const PATH := "user://settings.cfg"
const ZOOMS := [2.0, 3.0, 4.0]
const DAY_LENGTHS := [240, 360, 600, 900]

var zoom := 3.0
var day_seconds := 360
var music := true
var sounds := true
## Modo desarrollador: atajos de prueba. infinite solo cuenta con el modo encendido.
var dev := false
var infinite := false

func _ready() -> void:
	day_seconds = int(Data.config["day_seconds"])
	var f := ConfigFile.new()
	if f.load(PATH) == OK:
		zoom = clampf(float(f.get_value("s", "zoom", zoom)), 2.0, 4.0)
		day_seconds = clampi(int(f.get_value("s", "day_seconds", day_seconds)), 60, 3600)
		music = bool(f.get_value("s", "music", music))
		sounds = bool(f.get_value("s", "sounds", sounds))
		dev = bool(f.get_value("s", "dev", dev))
		infinite = bool(f.get_value("s", "infinite", infinite))

func save() -> void:
	var f := ConfigFile.new()
	for k: String in ["zoom", "day_seconds", "music", "sounds", "dev", "infinite"]:
		f.set_value("s", k, get(k))
	f.save(PATH)
	Sfx.refresh()
