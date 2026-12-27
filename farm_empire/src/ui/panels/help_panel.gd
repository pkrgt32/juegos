class_name HelpPanel
extends GamePanel
## Qué significa cada marca y cada color de tierra.

const NEEDS := [["agua", "Necesita agua", "Planta: usa la regadera. Animal: toca el bebedero con agua en la regadera."], ["maleza", "Tiene maleza", "Pasa la hoz. La maleza frena a la planta."],
	["enfermo", "Enfermedad", "Planta: remedio vegetal, de la Tienda. Animal: tócalo y dale medicina, del Rancho."], ["hambre", "Animal con hambre", "Toca el comedero y elige qué darles. Con cosechas dan más."], ["corazon", "Espera cría", "Cuídala bien hasta que nazca."], ["listo", "Listo", "Toca la planta para cosechar o el animal para recoger lo que da."], ["marchito", "Se marchitó", "Siembra encima o quítala con el azadón."]]
const SOILS := [[0, "Seca"], [4, "Húmeda"], [8, "Recién regada"]]

const GUIDE := [
	["libro", "La historia", "Don Francisco tuvo aquí el mejor rancho. Repara la casa, recupera sus 9 tierras y hazte multimillonario. Al comprar una se abren las que la tocan; cada una ayuda en algo."],
	["azadon", "Cultivar", "Ara, siembra, riega y cosecha. Mira la estación en la semilla. Dentro del invernadero siempre es temporada y el aspersor riega solo."],
	["pajaro", "Pájaros", "A veces bajan a comerse las semillas recién sembradas. Acércate para espantarlos, o pon un espantapájaros: tócalo para moverlo o mejorarlo."],
	["kit_corral", "Animales", "Un tipo y un macho por corral. Con cosechas, compañía, refugio y caricias están felices y producen más. Los caballos se montan."],
	["moneda", "Vender", "Al pueblo se va por el letrero de la carretera o con el botón del mapa. Vende ahí o cumple pedidos con la libreta. Vender mucho de lo mismo baja su precio por unos días."],
	["construir", "Construir", "El botón de la casa. El granero guarda todo; molino, lechería, fábrica e hilandería convierten tus cosechas en productos más caros."],
	["piso_asfalto", "Pisos y carreteras", "Con la herramienta Pisos pones tierra, grava, madera, piedra, ladrillo, cemento o asfalto. Toca el mismo piso para quitarlo. Ahí avanzas más rápido."],
	["harina", "Fabricar", "Entra al edificio y elige qué hacer. Con Repetir sigue solo mientras haya ingredientes en el granero."],
	["tractor", "Tractor", "Lo vende Ulises, en la Herrería. Súbete, engancha un implemento con la llave y toca el botón grande para bajarlo y trabajar."],
	["estrella", "Experiencia", "Todo lo que haces da experiencia. Con cada nivel ganas un punto: gástalo en la estrella."],
	["sube", "Herramientas", "Se mejoran con Ulises cuando las usas mucho."]]
var tab := 0

func _init() -> void: super("Ayuda")

func build() -> void:
	tabs(["Marcas", "Cómo se juega"] + ([] if Settings.touch else ["Teclas", "Control"]), tab, func(i: int) -> void:
		tab = i
		rebuild())
	if tab == 0: _marks()
	elif tab == 1: _guide()
	else: _controls(KEYS if tab == 2 else PAD)

const KEYS := [["WASD o flechas", "Caminar"], ["Clic", "Usar la herramienta en esa casilla, o entrar a un lugar"], ["Clic y arrastrar", "Trabajar varias casillas seguidas"], ["Clic derecho", "Caminar hasta ahí"], ["Espacio", "Usar la herramienta enfrente"], ["E, R, F", "Botones amarillos: hablar, entrar, recoger"], ["1 a 6 o rueda", "Cambiar de herramienta"], ["+ y - o Ctrl + rueda", "Acercar y alejar"],
	["I", "Mochila"], ["C", "Construir y pisos"], ["H", "Historia"], ["K", "Experiencia"], ["L", "Pedidos"], ["M", "Mapa"], ["P", "Precios"], ["T", "Velocidad del tiempo"], ["Enter", "Confirmar al construir"], ["Esc", "Cerrar, cancelar o pausa"], ["F11", "Pantalla completa"]]
const PAD := [["Palanca izquierda", "Caminar. En los menús mueve la flecha"], ["Palanca derecha", "Mover la flecha para señalar"], ["A", "Usar la herramienta. En los menús, elegir"], ["B", "Cerrar o cancelar"], ["X, Y, hundir palanca derecha", "Botones amarillos: hablar, entrar, recoger"], ["LB y RB", "Cambiar de herramienta"], ["LT y RT", "Alejar y acercar"], ["Cruceta arriba", "Mochila"], ["Cruceta derecha", "Construir"], ["Cruceta abajo", "Historia"], ["Cruceta izquierda", "Pedidos"], ["Select", "Mapa"], ["Start", "Pausa"]]

func _controls(rows: Array) -> void:
	var list := GridContainer.new()
	list.columns = 2
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list.add_theme_constant_override("h_separation", 40)
	list.add_theme_constant_override("v_separation", 10)
	for r: Array in rows:
		list.add_child(UiKit.label(r[0], 40, UiKit.GREEN))
		var t := UiKit.label(r[1], 27)
		t.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		list.add_child(t)
	content.add_child(UiKit.scroll(list))

func _guide() -> void:
	var list := UiKit.column(8)
	content.add_child(UiKit.scroll(list))
	for g: Array in GUIDE:
		var r := UiKit.row(16)
		r.add_child(UiKit.icon(g[0], 48))
		var c := UiKit.column(0)
		c.add_child(UiKit.label(g[1], 40))
		var t := UiKit.label(g[2], 27)
		t.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		c.add_child(t)
		r.add_child(UiKit.grow(c))
		list.add_child(UiKit.inset(r))

func _marks() -> void:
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
