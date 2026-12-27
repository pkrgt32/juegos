class_name SaveFile
extends RefCounted
## Escritura segura: se escribe un temporal, se verifica y solo entonces reemplaza a la partida,
## que queda como .bak. Un corte de energía a mitad de guardado no destruye el progreso.

const VERSION := 1

static func write(path: String, data: Dictionary) -> bool: return write_bytes(path, pack(data))

## Copia inmutable de la partida: se puede escribir desde otro hilo mientras el juego sigue.
static func pack(data: Dictionary) -> PackedByteArray: return var_to_bytes({"version": VERSION, "data": data})

static func write_bytes(path: String, bytes: PackedByteArray) -> bool:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return false
	# Mismo formato que store_var.
	f.store_32(bytes.size())
	f.store_buffer(bytes)
	f.close()
	if _read_one(tmp).is_empty(): return false
	var dir := DirAccess.open(path.get_base_dir())
	if dir.file_exists(path) and not _read_one(path).is_empty():
		dir.rename(path, path + ".bak")
	return dir.rename(tmp, path) == OK

static func read(path: String) -> Dictionary:
	var d := _read_one(path)
	return d if not d.is_empty() else _read_one(path + ".bak")

static func exists(path: String) -> bool:
	return FileAccess.file_exists(path) or FileAccess.file_exists(path + ".bak")

static func _read_one(path: String) -> Dictionary:
	if not FileAccess.file_exists(path): return {}
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 8: return {}
	var v: Variant = f.get_var()
	if v is Dictionary and int(v.get("version", 0)) in range(1, VERSION + 1) and v.get("data") is Dictionary:
		return v["data"]
	return {}
