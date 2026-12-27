extends Node
## Preferencias del jugador, independientes de la partida.

const PATH := "user://settings.cfg"
const ZOOMS := [2.0, 3.0, 4.0]
const DAY_LENGTHS := [240, 360, 600, 900]

var zoom := 3.0
var day_seconds := 360
var music := true
var sounds := true
## Volumen de 1 a 3 cuando están encendidos.
var music_level := 3
var sound_level := 3
const LEVEL_DB := [-60.0, -16.0, -7.0, 0.0]
## 60 se ve más fluido; 30 gasta menos batería y va mejor en teléfonos sencillos.
var fps := 60
## En computadora no hay palanca ni botón grande: se juega con teclado y ratón, o con control.
var touch := OS.has_feature("mobile") or "tactil" in OS.get_cmdline_user_args()
var fullscreen := OS.has_feature("escritorio")
const FPS: Array[int] = [30, 60, 144]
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
		fps = int(f.get_value("s", "fps", fps))
		if not fps in FPS or touch and fps > 60: fps = 60
		fullscreen = bool(f.get_value("s", "fullscreen", fullscreen))
		sounds = bool(f.get_value("s", "sounds", sounds))
		music_level = clampi(int(f.get_value("s", "music_level", 3)), 1, 3)
		sound_level = clampi(int(f.get_value("s", "sound_level", 3)), 1, 3)
		dev = bool(f.get_value("s", "dev", dev))
		infinite = bool(f.get_value("s", "infinite", infinite))
	Engine.max_fps = fps
	if not touch: _apply_window()

func _apply_window() -> void:
	if DisplayServer.get_name() == "headless": return
	get_window().min_size = Vector2i(960, 540)
	var want := Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED
	if get_window().mode != want and not (not fullscreen and get_window().mode == Window.MODE_MAXIMIZED): get_window().mode = want

func set_fullscreen(on: bool) -> void:
	fullscreen = on
	_apply_window()
	save()

## Los textos hablan de tocar con el dedo; en computadora se dice con el ratón.
func say(text: String) -> String:
	if touch: return text
	for w: Array in [["Toca para", "Haz clic para"], ["Toca ", "Haz clic en "], [" toca ", " haz clic en "], ["el dedo", "el ratón"]]: text = text.replace(w[0], w[1])
	return text.replace(" en al ", " en el ")

func save() -> void:
	var f := ConfigFile.new()
	for k: String in ["zoom", "day_seconds", "music", "sounds", "music_level", "sound_level", "fps", "fullscreen", "dev", "infinite"]:
		f.set_value("s", k, get(k))
	f.save(PATH)
	Engine.max_fps = fps
	Sfx.refresh()
