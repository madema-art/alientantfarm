extends SceneTree

# The gzip contains a genuine First Light (7358c2d) slot, seed 3141 after 400 ticks.
func _init() -> void:
	var vault := preload("res://vault.gd").new()
	var world := preload("res://sim/world.gd").new()
	var fixture := FileAccess.get_file_as_bytes("res://tests/fixtures/first-light.aaf.gz")
	var original := fixture.decompress_dynamic(2000000,FileAccess.COMPRESSION_GZIP)
	vault.root = OS.get_cache_dir().path_join("aaf-upgrade-%d"%Time.get_ticks_usec())
	if DirAccess.make_dir_recursive_absolute(vault.root) != OK:
		quit(2)
		return
	var path := vault._path(0)
	var file := FileAccess.open(path,FileAccess.WRITE)
	file.store_buffer(original)
	file.close()
	var old := vault.read(0)
	var id:int = old.stars.front()
	var traits:Array = old.world.creatures[0].genes
	assert(traits.size()==6)
	world.restore(old.world)
	assert(world.tick==400 and world.seed_id==3141)
	var c:Dictionary = world.find_creature(id)
	assert(c.genes.size()==8 and c.genes.slice(0,6)==traits)
	assert(c.name==old.keepsakes[id].name and c.words.size()==4 and c.pos==old.view[0])
	assert(world.archive[id].genes==c.genes)
	assert(world.sites.is_empty())
	var clone := preload("res://sim/world.gd").new()
	clone.restore(old.world)
	assert(world.dump()==clone.dump())
	for i in 300: world.step()
	old.world = world.dump()
	assert(vault.write(0,old))
	assert(FileAccess.get_file_as_bytes(path+".bak")==original)
	assert(vault.read(0)==old)
	clone.restore(vault.read(0).world)
	assert(clone.dump()==world.dump())
	assert(vault.write(0,old))
	assert(FileAccess.get_file_as_bytes(path+".v1")==original)
	for name in DirAccess.get_files_at(vault.root):
		DirAccess.remove_absolute(vault.root.path_join(name))
	DirAccess.remove_absolute(vault.root)
	print("First Light migration passed")
	quit()
