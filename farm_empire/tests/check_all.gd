extends Node
## Compila todos los scripts para detectar errores de análisis.
func _ready() -> void:
	var bad := 0
	bad = _scan("res://src", bad)
	print("SCRIPTS_CON_ERROR=", bad)
	get_tree().quit(1 if bad > 0 else 0)
func _scan(dir: String, bad: int) -> int:
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".gd"):
			var s: GDScript = load(dir + "/" + f)
			if s == null or not s.can_instantiate(): bad += 1; print("MAL ", dir, "/", f)
	for d in DirAccess.get_directories_at(dir): bad = _scan(dir + "/" + d, bad)
	return bad
