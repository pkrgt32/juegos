class_name FoodList
extends RefCounted
## Lista de comida de la mochila para echar a un comedero o silo.

static func fill(parent: Control, box: Dictionary, key: String, cap: float, species: Array[String], done: Callable) -> void:
	var v := UiKit.column(8)
	parent.add_child(UiKit.scroll(v))
	var foods := Feed.foods(species)
	if foods.is_empty():
		var l := UiKit.label("No llevas comida. Trae cosechas de tu campo, corta hierba con la hoz o compra pienso a Fermín.", 27)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		v.add_child(l)
	for id in foods:
		var r := UiKit.row(12)
		r.add_child(UiKit.icon(id, 48))
		var c := UiKit.column(0)
		var have := Game.inventory.count(id)
		c.add_child(UiKit.label("%s x%d" % [Data.item_name(id), have], 27))
		c.add_child(UiKit.label(_effect(id, species), 27, UiKit.GREEN if Feed.is_crop(id) else Color("8a5b40")))
		r.add_child(UiKit.grow(c))
		var n := mini(have, Feed.fits(box, key, cap, id))
		for k: int in [5, n]:
			if k == 5 and n <= 5: continue
			var b := UiKit.button("Lleno" if n == 0 else "Echar %d" % k, func() -> void:
				if Feed.add(box, key, cap, id, k) > 0: Sfx.play("siembra")
				Events.herd_changed.emit()
				done.call(), true)
			b.custom_minimum_size.x = 150
			b.disabled = n == 0
			r.add_child(b)
		v.add_child(UiKit.inset(r))

static func _effect(id: String, species: Array[String]) -> String:
	if not Feed.is_crop(id): return "Solo quita el hambre"
	var fans := species.filter(func(s: String) -> bool: return id in Data.animals[s]["likes"]).map(func(s: String) -> String: return str(Data.animals[s]["name"]).to_lower())
	if fans.is_empty(): return "Mejora: +%d%%" % int(Feed.BONUS * 100)
	return "Favorito de %s: +%d%%" % [" y ".join(fans), int(Feed.FAVORITE * 100)]
