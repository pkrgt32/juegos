extends Node
## Sonido: efectos con voces reutilizadas y ambiente según hora y clima.

const NAMES: Array[String] = ["paso", "azada", "agua", "siembra", "cosecha", "golpe", "caida", "moneda", "clic", "error", "logro", "gallina", "oveja", "cerdo", "vaca", "pato", "cabra", "conejo", "caballo", "galope", "cuervo"]
const LOOPS: Array[String] = ["musica", "dia", "noche", "lluvia", "motor"]

var _streams := {}
var _voices: Array[AudioStreamPlayer] = []
var _loops := {}
var _next := 0

func _ready() -> void:
	for n in NAMES: _streams[n] = load("res://assets/audio/%s.wav" % n)
	for i in 10:
		var v := AudioStreamPlayer.new()
		add_child(v)
		_voices.append(v)
	for n in LOOPS:
		var p := AudioStreamPlayer.new()
		var s: AudioStreamOggVorbis = load("res://assets/audio/%s.ogg" % n)
		s.loop = true
		p.stream = s
		add_child(p)
		_loops[n] = p
	Events.hour_passed.connect(func(_h: int) -> void: refresh())
	Events.weather_changed.connect(func(_w: String) -> void: refresh())
	Events.game_loaded.connect(refresh)
	Events.machine_changed.connect(refresh)

func play(id: String, db := 0.0, pitch := 1.0) -> void:
	if not Settings.sounds or not _streams.has(id): return
	var v := _voices[_next]
	_next = (_next + 1) % _voices.size()
	v.stream = _streams[id]
	v.pitch_scale = pitch * randf_range(0.94, 1.06)
	v.volume_db = db + Settings.LEVEL_DB[Settings.sound_level]
	v.play()

func refresh() -> void:
	var on := Settings.sounds and Game.running
	var rain := Game.weather.is_raining()
	_loop("musica", Settings.music)
	_loop("lluvia", on and rain)
	_loop("motor", on and Game.machines.driving)
	_loop("dia", on and not rain and not Game.clock.is_night())
	_loop("noche", on and not rain and Game.clock.is_night())

func _loop(id: String, on: bool) -> void:
	var p: AudioStreamPlayer = _loops[id]
	p.volume_db = {"musica": -6.0, "noche": -10.0, "motor": -14.0}.get(id, -4.0) + Settings.LEVEL_DB[Settings.music_level if id == "musica" else Settings.sound_level]
	if on and not p.playing: p.play()
	elif not on and p.playing: p.stop()
