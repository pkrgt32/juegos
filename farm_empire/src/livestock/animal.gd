class_name Animal
extends RefCounted
## Un individuo: dos copias de cada gen, salud, peso y estado.

const FIELDS: Array[String] = ["id", "species", "sex", "name", "age", "genes", "color", "weight", "health", "fed", "watered",
	"sick", "timer", "ready", "preg", "mate", "rest", "sire", "dam", "generation", "corral", "born", "used", "mood", "petted"]

var id := 0
var species := "gallina"
var sex := "h"
var name := ""
## Edad en horas.
var age := 0
## Gen -> [copia de un progenitor, copia del otro], de 0 a 1.
var genes := {}
## Dos copias del color. Manda la de número menor: la dorada (2) solo se ve si las dos lo son.
var color: Array = [0, 0]
var weight := 1.0
var health := 1.0
var fed := 1.0
var watered := 1.0
var sick := false
var timer := 0.0
var ready := false
## Horas que faltan para el parto (0 = no espera cría).
var preg := 0
## Copia de los genes del padre, por si se vende antes del parto.
var mate := {}
## Hembra: horas de descanso antes de volver a cruzarse. Macho: horas para recuperar una cruza.
var rest := 0
## Cruzas gastadas del macho.
var used := 0
var sire := 0
var dam := 0
var generation := 1
var corral := -1
## Ánimo de 0 a 1: comida, compañía, buena dieta, refugio y cariño. Contento produce más y mejor.
var mood := 0.6
## Horas que dura el efecto de una caricia.
var petted := 0
## Corral donde nació (-2 = vino de fuera).
var born := -2

func info() -> Dictionary: return Data.animals[species]
func gene(k: String) -> float: return (float(genes[k][0]) + float(genes[k][1])) * 0.5
func coat() -> int: return mini(int(color[0]), int(color[1]))
func adult_hours() -> int: return int(float(info()["adult_days"]) * 24)
func is_adult() -> bool: return age >= adult_hours()
func is_old() -> bool: return age > int(info()["old_days"]) * 24
func gives_product() -> bool: return info().has("product") and is_adult() and (sex == "h" or info().get("both", false))
func kind_name() -> String: return info()[sex] if is_adult() else info()["baby"]
func sprite(frame := 0) -> String: return "%s_%s_%d_%d" % [species, sex, coat(), frame]
func growth() -> float: return minf(1.0, float(age) / adult_hours())
func full_weight() -> float: return float(info()["weight"][1]) * (0.7 + 0.6 * gene("tamano"))

## Lo que pide, de lo más a lo menos urgente.
func needs() -> Array[String]:
	var out: Array[String] = []
	if sick: out.append("enfermo")
	if fed < 0.4: out.append("hambre")
	if watered < 0.4: out.append("agua")
	if ready: out.append("listo")
	if preg > 0: out.append("corazon")
	return out

func title() -> String: return "%s · %s %s" % [name, kind_name(), info()["breeds"][coat()]]

func mood_text() -> String: return "feliz" if mood > 0.75 else "contento" if mood > 0.5 else "aburrido" if mood > 0.3 else "triste"
func can_ride() -> bool: return info().has("ride") and is_adult() and not sick
func ride_speed() -> float: return float(info()["ride"]) * (0.8 + 0.2 * gene("resistencia") + 0.2 * mood)

func status() -> String:
	var out: Array[String] = []
	if sick: out.append("con enfermedad")
	if fed < 0.4: out.append("con hambre")
	if watered < 0.4: out.append("con sed")
	if preg > 0: out.append("espera cría (%d h)" % preg)
	if ready: out.append(Data.item_name(info()["product"]).to_lower() + " para recoger")
	if out.is_empty(): out.append("creciendo %d%%" % int(growth() * 100) if not is_adult() else "mayor, produce menos" if is_old() else "está bien")
	return ", ".join(out)

func value() -> int:
	var g := 0.0
	for k: String in genes: g += gene(k)
	var v := weight * float(info()["kg"]) * (0.7 + 0.6 * g / genes.size()) * float(Data.coats[coat()]["value"])
	return maxi(1, int(v * (0.4 + 0.6 * health) * (0.6 if is_old() else 1.0)))

func to_dict() -> Dictionary:
	var d := {}
	for f in FIELDS: d[f] = get(f)
	return d

static func from_dict(d: Dictionary) -> Animal:
	var a := Animal.new()
	for f in FIELDS:
		if d.has(f): a.set(f, d[f])
	return a
