class_name PausePanel
extends GamePanel
## Pausa y ajustes.

signal quit_to_title
signal help
signal dev

func _init() -> void:
	super("Pausa")
	panel_size = Vector2(960, 640)

func build() -> void:
	_choice("Zoom de cámara", ["Lejos", "Normal", "Cerca"], Settings.ZOOMS.find(Settings.zoom), func(i: int) -> void: Settings.zoom = Settings.ZOOMS[i])
	_choice("Duración del día", Settings.DAY_LENGTHS.map(func(s: int) -> String: return "%d min" % (s / 60)), Settings.DAY_LENGTHS.find(Settings.day_seconds), func(i: int) -> void: Settings.day_seconds = Settings.DAY_LENGTHS[i])
	_choice("Música", ["Sí", "No"], 0 if Settings.music else 1, func(i: int) -> void: Settings.music = i == 0)
	_choice("Sonidos", ["Sí", "No"], 0 if Settings.sounds else 1, func(i: int) -> void: Settings.sounds = i == 0)
	_choice("Fluidez", ["Ahorra batería", "Normal"], 0 if Settings.fps == 30 else 1, func(i: int) -> void: Settings.fps = [30, 60][i])
	_choice("Modo desarrollador", ["Sí", "No"], 0 if Settings.dev else 1, func(i: int) -> void:
		if i == 0 and not Settings.dev:
			# Se guarda una copia para poder volver a la partida de antes de las pruebas.
			DevTools.keep_copy()
			Events.toast.emit("Guardé una copia de tu partida", "estrella")
		Settings.dev = i == 0
		if i == 1 and Game.clock.speed > 4: Game.clock.speed = 1
		Events.money_changed.emit(Game.money))
	var gap := Control.new()
	gap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(gap)
	var r := UiKit.row(14)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	r.add_child(UiKit.button("Seguir jugando", close, true))
	if Settings.dev: r.add_child(UiKit.button("Pruebas", func() -> void: dev.emit(), true))
	r.add_child(UiKit.button("Ayuda", func() -> void: help.emit()))
	r.add_child(UiKit.button("Guardar", func() -> void:
		if Game.save_game(): Events.toast.emit("Partida guardada", "estrella")))
	r.add_child(UiKit.button("Salir al inicio", func() -> void: quit_to_title.emit()))
	content.add_child(r)

func _choice(name_: String, options: Array, current: int, pick: Callable) -> void:
	var r := UiKit.row(10)
	r.add_child(UiKit.grow(UiKit.label(name_, 40)))
	for i in options.size():
		var b := UiKit.button(options[i], func() -> void:
			pick.call(i)
			Settings.save()
			rebuild(), i == current)
		b.custom_minimum_size.x = 110
		r.add_child(b)
	content.add_child(r)
