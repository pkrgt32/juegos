class_name StoryPanel
extends GamePanel
## La historia del rancho: lo que dice doña Carmen, la casa por reparar y los capítulos.

signal replay

func _init() -> void: super("El rancho de don Francisco")

func build() -> void:
	var s := Game.story
	s.news = false
	Events.story_changed.emit.call_deferred()
	var top := UiKit.row(18)
	top.add_child(_picture(Art.tex("carmen_s_0"), Vector2(78, 108)))
	var said := UiKit.label("Doña Carmen: \"%s\"" % s.carmen(), 27)
	said.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	said.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top.add_child(UiKit.grow(said))
	var again := UiKit.button("Ver historia", func() -> void: replay.emit())
	again.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	top.add_child(again)
	content.add_child(top)
	if s.house == StorySystem.House.RUIN: content.add_child(_house())
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	var all: Array = Data.story["chapters"]
	if not s.current().is_empty(): v.add_child(_chapter(s.chapter, all[s.chapter]))
	for i in range(s.chapter + 1, all.size()): v.add_child(_chapter(i, all[i]))
	for i in range(s.chapter - 1, -1, -1): v.add_child(_chapter(i, all[i]))

func _house() -> Control:
	var c: Dictionary = Data.story["house"]
	var no := Game.story.why_not_restore()
	var r := UiKit.row(18)
	r.add_child(_picture(Art.tex("farmhouse_ruin"), Vector2(150, 96)))
	var t := UiKit.column(0)
	t.add_child(UiKit.label("Reparar la casa", 40))
	t.add_child(UiKit.label("%s y %d de madera. Tienes %d de madera" % [UiKit.money(int(c["money"])), int(c["madera"]), Game.builds.material("madera")], 27))
	if no != "": t.add_child(UiKit.label(no + ". Con el hacha, recoge las tablas viejas del terreno", 27, UiKit.RED))
	r.add_child(UiKit.grow(t))
	var b := UiKit.button("Reparar", func() -> void:
		if Game.story.repair(): close(), true)
	b.disabled = no != ""
	r.add_child(b)
	return UiKit.inset(r)

func _chapter(i: int, c: Dictionary) -> Control:
	var s := Game.story
	var done := i < s.chapter
	var r := UiKit.row(16)
	r.add_child(UiKit.icon("estrella" if done else "libro" if i == s.chapter else "candado", 48))
	var t := UiKit.column(2)
	t.add_child(UiKit.label("%d. %s" % [i + 1, c["title"]], 40, UiKit.GREEN if done else UiKit.BROWN))
	t.add_child(UiKit.label(str(c["goal"]) + ("" if int(c["money"]) == 0 else "  ·  Premio: " + UiKit.money(int(c["money"]))), 27))
	if i == s.chapter:
		var b := UiKit.bar(clampf(float(s.measure(c["measure"])) / float(c["n"]), 0.0, 1.0), Color("6cab42"))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t.add_child(b)
	r.add_child(UiKit.grow(t))
	r.add_child(UiKit.label("Cumplido" if done else s.progress_text() if i == s.chapter else "", 40, UiKit.GREEN if done else UiKit.BROWN))
	return UiKit.inset(r)

func _picture(t: Texture2D, s: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = s
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return r
