extends RefCounted

# Keep the previous verified file until a complete replacement is on disk.
const VERSION := 1
const LIMIT := 32 * 1024 * 1024
var root := "user://"

func _path(slot:int) -> String:
	return root.path_join("habitat-%d.aaf" % slot)

static func _digest(data:PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	hash.start(HashingContext.HASH_SHA256)
	hash.update(data)
	return hash.finish()

func _read(path:String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if not file or file.get_length() <= 40 or file.get_length() > LIMIT:
		return {}
	if file.get_buffer(4).get_string_from_ascii() != "AAFW":
		return {}
	var version := file.get_32()
	if version != VERSION:
		return {} # Dispatch future migrations here, before passing to the simulation.
	var checksum := file.get_buffer(32)
	var payload := file.get_buffer(file.get_length() - 40)
	if checksum != _digest(payload):
		return {}
	var snapshot = bytes_to_var(payload)
	if snapshot is Dictionary and snapshot.get("world") is Dictionary:
		return snapshot
	return {}

func read(slot:int) -> Dictionary:
	var data := _read(_path(slot))
	if data.is_empty():
		return _read(_path(slot) + ".bak")
	return data

func occupied(slot:int) -> bool:
	return FileAccess.file_exists(_path(slot)) or FileAccess.file_exists(_path(slot)+".bak")

func write(slot:int, snapshot:Dictionary) -> bool:
	var path := _path(slot)
	var tmp := path + ".tmp"
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if not file:
		return false
	var payload := var_to_bytes(snapshot)
	file.store_buffer("AAFW".to_ascii_buffer())
	file.store_32(VERSION)
	file.store_buffer(_digest(payload))
	file.store_buffer(payload)
	file.close()
	if _read(tmp).is_empty():
		return false
	if not _read(path).is_empty():
		if DirAccess.rename_absolute(path,path+".bak") != OK:
			return false
	return DirAccess.rename_absolute(tmp,path) == OK
