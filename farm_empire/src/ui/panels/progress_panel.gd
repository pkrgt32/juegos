class_name ProgressPanel
extends GamePanel
## Nivel, especialidades y habilidades.

var tab := 0

func _init() -> void: super("Tu experiencia")

func build() -> void:
	var p := Game.progress
	var top := UiKit.row(14)
	top.add_child(UiKit.icon("estrella", 48))
	top.add_child(UiKit.label("Nivel %d" % p.level(), 40))
	top.add_child(UiKit.grow(UiKit.bar(p.level_part(), Color("e6b83c"))))
	top.add_child(UiKit.label("%d puntos" % p.points() if p.points() != 1 else "1 punto", 40, UiKit.GREEN if p.points() > 0 else UiKit.BROWN))
	content.add_child(top)
	var ids := Data.skills.keys()
	tabs(ids.map(func(b: String) -> String: return "%s %d" % [Data.skills[b]["name"], p.branch_level(b)]), tab, func(i: int) -> void:
		tab = i
		rebuild())
	var b: String = ids[tab]
	var d: Dictionary = Data.skills[b]
	var r := UiKit.row(14)
	r.add_child(UiKit.icon(d["icon"], 48))
	r.add_child(UiKit.label("Nivel %d" % p.branch_level(b), 27))
	r.add_child(UiKit.grow(UiKit.bar(p.branch_part(b), Color("6cab42"))))
	r.add_child(UiKit.label(d["how"], 27, Color("8a5b40")))
	content.add_child(r)
	var v := UiKit.column(8)
	content.add_child(UiKit.scroll(v))
	for s: String in d["skills"]: v.add_child(_skill(s))
	if p.reset_cost() > 0:
		var again := UiKit.button("Repartir los puntos de nuevo: " + UiKit.money(p.reset_cost()), func() -> void:
			confirm("¿Recuperar todos tus puntos por %s?" % UiKit.money(p.reset_cost()), func() -> void:
				p.forget()
				rebuild()))
		again.disabled = Game.money < p.reset_cost()
		v.add_child(again)

func _skill(s: String) -> Control:
	var p := Game.progress
	var r := UiKit.row(14)
	var pips := UiKit.row(4)
	for k in p.max_rank(s):
		var star := UiKit.icon("estrella", 32)
		if k >= p.rank(s): star.modulate = Color(0.25, 0.2, 0.2, 0.35)
		pips.add_child(star)
	pips.custom_minimum_size.x = 108
	r.add_child(pips)
	var c := UiKit.column(0)
	c.add_child(UiKit.label(p.info(s)["name"], 40))
	var now := p.rank(s)
	var text := p.describe(s, maxi(1, now))
	if now > 0 and now < p.max_rank(s): text += "   Siguiente: " + p.describe(s, now + 1)
	var l := UiKit.label(text, 27, UiKit.GREEN if now > 0 else UiKit.BROWN)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	c.add_child(l)
	r.add_child(UiKit.grow(c))
	var no := p.why_not_learn(s)
	var b := UiKit.button("Aprender" if no == "" else no, func() -> void:
		if p.learn(s): Sfx.play("logro")
		rebuild(), true)
	b.disabled = no != ""
	b.custom_minimum_size.x = 210
	r.add_child(b)
	return UiKit.inset(r)
