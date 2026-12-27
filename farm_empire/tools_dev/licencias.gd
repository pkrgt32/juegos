extends SceneTree
## Junta las licencias que deben acompañar al juego. Uso: godot --headless --script res://tools_dev/licencias.gd -- salida.txt
func _init() -> void:
	var t := "FARM EMPIRE\nEste juego usa Godot Engine (godotengine.org) y la letra Jersey 15.\nVoces de vaca (felix.blume) y oveja (odilonmarcenaro): freesound.org, CC0.\n\n=== Godot Engine ===\n" + Engine.get_license_text()
	t += "\n\n=== Jersey 15 ===\n" + FileAccess.get_file_as_string("res://assets/fonts/OFL.txt") + "\n\n=== Componentes de Godot ===\n"
	for c: Dictionary in Engine.get_copyright_info():
		for p: Dictionary in c["parts"]: t += "\n%s\n  %s\n  Licencia: %s\n" % [c["name"], "\n  ".join(PackedStringArray(p["copyright"])), p["license"]]
	var all := Engine.get_license_info()
	for k: String in all: t += "\n--- %s ---\n%s\n" % [k, all[k]]
	FileAccess.open(OS.get_cmdline_user_args()[0], FileAccess.WRITE).store_string(t)
	quit()
