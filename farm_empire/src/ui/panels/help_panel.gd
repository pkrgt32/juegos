class_name HelpPanel
extends GamePanel
## Qué significa cada marca y cada color de tierra.

const NEEDS := [["agua", "Necesita agua", "Planta: usa la regadera. Animal: toca el bebedero con agua en la regadera."], ["maleza", "Tiene maleza", "Pasa la hoz. La maleza frena a la planta."],
	["enfermo", "Enfermedad", "Planta: remedio vegetal, de la Tienda. Animal: tócalo y dale medicina, del Rancho."], ["hambre", "Animal con hambre", "Toca el comedero y elige qué darles. Con cosechas dan más."], ["corazon", "Espera cría", "Cuídala bien hasta que nazca."], ["listo", "Listo", "Toca la planta para cosechar o el animal para recoger lo que da."], ["marchito", "Se marchitó", "Siembra encima o quítala con el azadón."]]
const SOILS := [[0, "Seca"], [4, "Húmeda"], [8, "Recién regada"]]

func _init() -> void: super("¿Qué necesitan?")

func build() -> void:
	var list := UiKit.column(8)
	content.add_child(UiKit.scroll(list))
	for n: Array in NEEDS:
		var r := UiKit.row(16)
		r.add_child(_picture(Art.tex("pin_" + str(n[0])), Vector2(60, 60)))
		var c := UiKit.column(0)
		c.add_child(UiKit.label(n[1], 40))
		c.add_child(UiKit.label(n[2], 27))
		r.add_child(UiKit.grow(c))
		list.add_child(UiKit.inset(r))
	list.add_child(UiKit.inset(UiKit.label("Con la regadera en la mano solo se marcan las que tienen sed. Con la hoz, las que tienen maleza o están listas.", 27)))
	var soils := UiKit.row(24)
	soils.add_child(UiKit.label("Tierra:", 40))
	for s: Array in SOILS:
		var t := AtlasTexture.new()
		t.atlas = Art.GROUND
		t.region = Rect2(s[0] * 32, WorldView.ROW_SOIL * 20, 32, 16)
		soils.add_child(_picture(t, Vector2(96, 48)))
		soils.add_child(UiKit.label(s[1], 27))
	list.add_child(UiKit.inset(soils))

func _picture(t: Texture2D, s: Vector2) -> TextureRect:
	var r := TextureRect.new()
	r.texture = t
	r.custom_minimum_size = s
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	return r
