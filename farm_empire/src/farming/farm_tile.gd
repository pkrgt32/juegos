class_name FarmTile
extends RefCounted
## Estado de una casilla arada.

const FIELDS: Array[String] = ["water", "fertility", "weeds", "crop", "growth", "health", "sick", "care", "hours"]

var water := 0.0
var fertility := 0.5
var weeds := 0.0
var crop := ""
var growth := 0.0
var health := 1.0
var sick := false
## Suma de buenas condiciones por hora: decide la calidad de la cosecha.
var care := 0.0
var hours := 0

func plant(id: String) -> void:
	crop = id
	growth = 0.0
	health = 1.0
	sick = false
	care = 0.0
	hours = 0

func is_dead() -> bool: return crop != "" and health <= 0.0
func is_ripe() -> bool: return crop != "" and growth >= 1.0 and health > 0.0
func stage() -> int: return 4 if growth >= 1.0 else mini(3, int(growth * 4.0))
func care_average() -> float: return care / hours if hours > 0 else 0.5

func to_dict() -> Dictionary:
	var d := {}
	for f in FIELDS: d[f] = get(f)
	return d

static func from_dict(d: Dictionary) -> FarmTile:
	var t := FarmTile.new()
	for f in FIELDS:
		if d.has(f): t.set(f, d[f])
	return t
