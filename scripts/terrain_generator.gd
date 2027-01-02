@tool
extends Terrain3D

@export var generate_now: bool = false:
	set(value):
		generate_now = value
		if value and OS.has_feature("editor"):
			generate_terrain()

@export var generate_if_empty: bool = true
@export var save_generated_data: bool = true
@export var world_seed: int = 4242
@export var min_x: float = -4096.0
@export var max_x: float = 4096.0
@export var min_z: float = -4096.0
@export var max_z: float = 4096.0
@export var runway_blend: float = 180.0
@export var runway_clearance: float = 55.0
@export var hill_height: float = 65.0
@export var assets_path: String = "res://map/kenny_assets.tres"
@export var data_path: String = "res://map"
@export var suburban_house_count: int = 260
@export var commercial_building_count: int = 100
@export var skyscraper_count: int = 30
@export var low_detail_building_count: int = 80
@export var tree_count: int = 2000
@export var shrub_count: int = 400
@export var cliff_count: int = 80
@export var vehicle_count: int = 100
@export var airports: Array[Dictionary] = [
	{
		"name": "Main",
		"center_x": 0.0, "center_z": 1000.0,
		"heading_deg": 0.0, "length": 2000.0, "half_width": 90.0,
		"existing_strip": true,
	},
	{
		"name": "Westfield",
		"center_x": -2600.0, "center_z": -1700.0,
		"heading_deg": 32.0, "length": 1400.0, "half_width": 70.0,
		"existing_strip": false,
	},
	{
		"name": "Highland",
		"center_x": 2400.0, "center_z": 2300.0,
		"heading_deg": -52.0, "length": 1600.0, "half_width": 80.0,
		"existing_strip": false,
	},
	{
		"name": "Eastport",
		"center_x": 2700.0, "center_z": -1600.0,
		"heading_deg": 90.0, "length": 1200.0, "half_width": 65.0,
		"existing_strip": false,
	},
]

const KENNY_DIRS := {
	"suburban": "res://kenny's assets/kenney_city-kit-suburban_20/Models/GLB format",
	"commercial": "res://kenny's assets/kenney_city-kit-commercial_2.1/Models/GLB format",
	"retro": "res://kenny's assets/kenney_retro-urban-kit/Models/GLB format",
}


func _ready() -> void:
	if generate_if_empty and data != null and data.get_region_count() == 0:
		generate_terrain()


func generate_terrain() -> void:
	var kenny_assets := _build_asset_resource()
	assets = kenny_assets
	_generate_heightmap()
	_clear_generated_marking_nodes()
	_build_airport_markings()
	_scatter_all(kenny_assets)
	if save_generated_data and OS.has_feature("editor"):
		ResourceSaver.save(kenny_assets, assets_path)
		_clear_stale_regions()
		data.save_directory(data_path)
		_save_scene_if_editor()


func _build_asset_resource() -> Terrain3DAssets:
	var result: Terrain3DAssets = load(assets_path) if ResourceLoader.exists(assets_path) else null
	if result == null:
		result = assets.duplicate(true) if assets != null else Terrain3DAssets.new()
	var mesh_list: Array[Terrain3DMeshAsset] = []
	var existing := result.get("mesh_list") as Array[Terrain3DMeshAsset]
	for ma in existing:
		if ma != null and ma.generated_type != Terrain3DMeshAsset.TYPE_NONE:
			mesh_list.append(ma)
	var next_id := 1
	for ma in mesh_list:
		next_id = maxi(next_id, ma.id + 1)
	for kit in KENNY_DIRS.keys():
		var dir := DirAccess.open(KENNY_DIRS[kit])
		if dir == null:
			continue
		var files := dir.get_files()
		files.sort()
		for file in files:
			if not file.ends_with(".glb"):
				continue
			var path: String = KENNY_DIRS[kit].path_join(file)
			var scene := load(path) as PackedScene
			if scene == null:
				continue
			var ma := Terrain3DMeshAsset.new()
			ma.call("set_asset_name", "%s/%s" % [kit, file.trim_suffix(".glb")])
			ma.call("set_id", next_id)
			ma.call("set_scene_file", scene)
			ma.call("set_density", 5.0)
			ma.call("set_height_offset", 0.0)
			mesh_list.append(ma)
			next_id += 1
	result.set("mesh_list", mesh_list)
	result.update_mesh_list()
	return result


func _generate_heightmap() -> void:
	var width := int(ceil(max_x - min_x))
	var height := int(ceil(max_z - min_z))
	var step := 4
	var gw := ceili(float(width) / step) + 2
	var gh := ceili(float(height) / step) + 2
	var grid := PackedFloat32Array()
	grid.resize(gw * gh)
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = 0.0014
	noise.fractal_octaves = 5
	noise.fractal_gain = 0.52
	noise.fractal_lacunarity = 2.1
	var detail := FastNoiseLite.new()
	detail.seed = world_seed + 97
	detail.frequency = 0.009
	detail.fractal_octaves = 2
	for gy in range(gh):
		var wz := min_z + gy * step
		for gx in range(gw):
			var wx := min_x + gx * step
			var broad := noise.get_noise_2d(wx, wz)
			var fine := detail.get_noise_2d(wx, wz)
			grid[gy * gw + gx] = (broad * 0.82 + fine * 0.18 + 0.28) * hill_height
	var pixels := PackedFloat32Array()
	pixels.resize(width * height)
	for z in range(height):
		var fy := float(z) / step
		var gy := int(fy)
		var ty := fy - gy
		var wz := min_z + z
		var row := gy * gw
		var next_row := (gy + 1) * gw
		var out_row := z * width
		for x in range(width):
			var fx := float(x) / step
			var gx := int(fx)
			var tx := fx - gx
			var wx := min_x + x
			var n00: float = grid[row + gx]
			var n10: float = grid[row + gx + 1]
			var n01: float = grid[next_row + gx]
			var n11: float = grid[next_row + gx + 1]
			var n: float = lerp(lerp(n00, n10, tx), lerp(n01, n11, tx), ty)
			pixels[out_row + x] = maxf(n, -6.0) * _flatten_mask(wx, wz)
	var img := Image.create_from_data(width, height, false, Image.FORMAT_RF, pixels.to_byte_array())
	for loc in data.get_region_locations():
		data.remove_regionl(loc, false)
	data.import_images([img, null, null], Vector3(min_x, 0.0, min_z), 0.0, 1.0)
	data.update_maps()


func _flatten_mask(wx: float, wz: float) -> float:
	var mask := 1.0
	for ap in airports:
		mask = minf(mask, smoothstep(0.0, runway_blend, _runway_distance(wx, wz, ap)))
	return mask


func _near_any_runway(wx: float, wz: float, margin: float) -> bool:
	for ap in airports:
		if _runway_distance(wx, wz, ap) < margin:
			return true
	return false


func _runway_distance(wx: float, wz: float, ap: Dictionary) -> float:
	var yaw := deg_to_rad(float(ap["heading_deg"]))
	var s := sin(yaw)
	var c := cos(yaw)
	var dx := wx - float(ap["center_x"])
	var dz := wz - float(ap["center_z"])
	var along := dx * s + dz * c
	var across := dx * c - dz * s
	var half_len := float(ap["length"]) * 0.5
	var half_wid := float(ap["half_width"])
	var da := maxf(absf(along) - half_len, 0.0)
	var dw := maxf(absf(across) - half_wid, 0.0)
	return Vector2(da, dw).length()


func _clear_generated_marking_nodes() -> void:
	var parent := get_parent()
	if parent == null:
		return
	for child in parent.get_children():
		if child.name.begins_with("GenRunway_"):
			parent.remove_child(child)
			child.free()


func _build_airport_markings() -> void:
	var parent := get_parent()
	if parent == null:
		return
	var owner_node: Node = get_tree().edited_scene_root
	if owner_node == null:
		owner_node = parent
		while owner_node.get_parent() != null and owner_node.get_parent() != get_tree().root:
			owner_node = owner_node.get_parent()
	for ap in airports:
		if bool(ap.get("existing_strip", false)):
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		var box := BoxMesh.new()
		box.size = Vector3(0.5, 0.02, 2.0)
		mm.mesh = box
		var yaw := deg_to_rad(float(ap["heading_deg"]))
		var basis := Basis().rotated(Vector3.UP, yaw)
		var dir := Vector2(sin(yaw), cos(yaw))
		var perp := Vector2(cos(yaw), -sin(yaw))
		var center := Vector2(float(ap["center_x"]), float(ap["center_z"]))
		var length := float(ap["length"])
		var half_wid := float(ap["half_width"])
		var dash_step := 7.0
		var dash_count := int(length / dash_step) - 2
		var edge_scale := Vector3(0.7, 1.0, length / 2.0)
		mm.instance_count = dash_count + 2
		var buffer := PackedFloat32Array()
		buffer.resize(mm.instance_count * 12)
		for i in range(dash_count):
			var along := -length * 0.5 + dash_step * (i + 1.0)
			var p := center + dir * along
			var h := data.get_height(Vector3(p.x, 0.0, p.y))
			_write_mm_transform(buffer, i, Transform3D(basis, Vector3(p.x, h + 0.12, p.y)))
		for side in [-1.0, 1.0]:
			var p: Vector2 = center + perp * (float(side) * (half_wid - 4.0))
			var h := data.get_height(Vector3(p.x, 0.0, p.y))
			var b := basis.scaled(edge_scale)
			_write_mm_transform(buffer, dash_count + (0 if side < 0.0 else 1), Transform3D(b, Vector3(p.x, h + 0.12, p.y)))
		mm.buffer = buffer
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "GenRunway_%s" % String(ap["name"])
		mmi.multimesh = mm
		parent.add_child(mmi)
		mmi.owner = owner_node


func _write_mm_transform(buffer: PackedFloat32Array, index: int, t: Transform3D) -> void:
	var o := index * 12
	buffer[o + 0] = t.basis.x.x
	buffer[o + 1] = t.basis.x.y
	buffer[o + 2] = t.basis.x.z
	buffer[o + 3] = t.basis.y.x
	buffer[o + 4] = t.basis.y.y
	buffer[o + 5] = t.basis.y.z
	buffer[o + 6] = t.basis.z.x
	buffer[o + 7] = t.basis.z.y
	buffer[o + 8] = t.basis.z.z
	buffer[o + 9] = t.origin.x
	buffer[o + 10] = t.origin.y
	buffer[o + 11] = t.origin.z


func _scatter_all(kenny_assets: Terrain3DAssets) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = world_seed
	var by_name: Dictionary = {}
	var count := kenny_assets.get_mesh_count()
	for id in range(count):
		var ma := kenny_assets.get_mesh_asset(id)
		if ma != null:
			by_name[ma.call("get_asset_name")] = id
	var groups: Dictionary = {
		"house": _ids_by(by_name, "suburban/building-type-"),
		"commercial": _ids_by(by_name, "commercial/building-", ["skyscraper", "low-detail"]),
		"skyscraper": _ids_by(by_name, "commercial/building-skyscraper-"),
		"low_detail": _ids_by(by_name, "commercial/low-detail-building-"),
		"tree": _ids_by(by_name, "tree", ["shrub"]),
		"shrub": _ids_by(by_name, "shrub"),
		"cliff": _ids_by(by_name, "retro/cliff-"),
		"vehicle": _ids_by(by_name, "retro/truck-"),
	}
	var placements: Dictionary = {}
	_add_group(placements, groups["house"], suburban_house_count, rng, {
		"spacing": 24.0, "scale_min": 8.5, "scale_max": 11.5, "min_normal_y": 0.96,
		"clearance": 75.0, "snap_sink": 0.4,
	})
	_add_group(placements, groups["commercial"], commercial_building_count, rng, {
		"spacing": 28.0, "scale_min": 12.0, "scale_max": 17.0, "min_normal_y": 0.965,
		"clearance": 90.0, "snap_sink": 0.5, "downtown": true,
	})
	_add_group(placements, groups["skyscraper"], skyscraper_count, rng, {
		"spacing": 48.0, "scale_min": 22.0, "scale_max": 32.0, "min_normal_y": 0.975,
		"clearance": 110.0, "snap_sink": 0.8, "downtown": true,
	})
	_add_group(placements, groups["low_detail"], low_detail_building_count, rng, {
		"spacing": 30.0, "scale_min": 11.0, "scale_max": 16.0, "min_normal_y": 0.95,
		"clearance": 80.0, "snap_sink": 0.5,
	})
	_add_group(placements, groups["tree"], tree_count, rng, {
		"spacing": 9.0, "scale_min": 7.0, "scale_max": 13.0, "min_normal_y": 0.87,
		"clearance": runway_clearance, "snap_sink": 0.2,
	})
	_add_group(placements, groups["shrub"], shrub_count, rng, {
		"spacing": 7.0, "scale_min": 4.0, "scale_max": 8.0, "min_normal_y": 0.84,
		"clearance": runway_clearance, "snap_sink": 0.1,
	})
	_add_group(placements, groups["cliff"], cliff_count, rng, {
		"spacing": 20.0, "scale_min": 9.0, "scale_max": 16.0, "min_normal_y": 0.72,
		"max_normal_y": 0.95, "clearance": 110.0, "snap_sink": 1.5,
	})
	_add_group(placements, groups["vehicle"], vehicle_count, rng, {
		"spacing": 18.0, "scale_min": 6.0, "scale_max": 8.0, "min_normal_y": 0.965,
		"clearance": runway_clearance + 5.0, "snap_sink": 0.1,
	})
	_scatter_airport_buildings(placements, groups, rng)
	var instancer := get("instancer") as Terrain3DInstancer
	for id in placements.keys():
		var entry: Dictionary = placements[id]
		instancer.clear_by_mesh(id)
		instancer.add_transforms(id, entry["transforms"], entry["colors"], false)
	instancer.update_mmis()


func _scatter_airport_buildings(placements: Dictionary, groups: Dictionary, rng: RandomNumberGenerator) -> void:
	var hangar_ids: Array[int] = groups["low_detail"]
	if hangar_ids.is_empty():
		hangar_ids = groups["commercial"]
	if hangar_ids.is_empty():
		return
	var vehicle_ids: Array[int] = groups["vehicle"]
	for ap in airports:
		var yaw := deg_to_rad(float(ap["heading_deg"]))
		var dir := Vector2(sin(yaw), cos(yaw))
		var perp := Vector2(cos(yaw), -sin(yaw))
		var center := Vector2(float(ap["center_x"]), float(ap["center_z"]))
		var half_len := float(ap["length"]) * 0.5
		var side := 1.0 if rng.randf() > 0.5 else -1.0
		for i in range(9):
			var id: int = hangar_ids[rng.randi_range(0, hangar_ids.size() - 1)]
			if not placements.has(id):
				placements[id] = {"transforms": ([] as Array[Transform3D]), "colors": ([] as Array[Color])}
			var entry: Dictionary = placements[id]
			var along := -half_len * 0.75 + (i / 8.0) * half_len * 1.5
			var across := side * (float(ap["half_width"]) + rng.randf_range(38.0, 68.0))
			var p := center + dir * along + perp * across
			var h := data.get_height(Vector3(p.x, 0.0, p.y))
			var s := rng.randf_range(13.0, 18.0)
			var b := Basis().rotated(Vector3.UP, yaw).scaled(Vector3(s, s, s))
			entry["transforms"].append(Transform3D(b, Vector3(p.x, h - 0.5, p.y)))
			entry["colors"].append(Color.WHITE)
		if not vehicle_ids.is_empty():
			var vid: int = vehicle_ids[rng.randi_range(0, vehicle_ids.size() - 1)]
			if not placements.has(vid):
				placements[vid] = {"transforms": ([] as Array[Transform3D]), "colors": ([] as Array[Color])}
			var ventry: Dictionary = placements[vid]
			for i in range(4):
				var along := rng.randf_range(-half_len * 0.5, half_len * 0.5)
				var across := -side * (float(ap["half_width"]) + rng.randf_range(15.0, 35.0))
				var p := center + dir * along + perp * across
				var h := data.get_height(Vector3(p.x, 0.0, p.y))
				var s := rng.randf_range(6.0, 8.0)
				var b := Basis().rotated(Vector3.UP, yaw).scaled(Vector3(s, s, s))
				ventry["transforms"].append(Transform3D(b, Vector3(p.x, h - 0.1, p.y)))
				ventry["colors"].append(Color.WHITE)


func _ids_by(by_name: Dictionary, prefix: String, excludes: PackedStringArray = []) -> Array[int]:
	var out: Array[int] = []
	for name in by_name.keys():
		var s := String(name)
		if not s.begins_with(prefix):
			continue
		var skip := false
		for ex in excludes:
			if ex in s:
				skip = true
				break
		if not skip:
			out.append(int(by_name[name]))
	out.sort()
	return out


func _add_group(placements: Dictionary, mesh_ids: Array[int], total: int, rng: RandomNumberGenerator, opts: Dictionary) -> void:
	if mesh_ids.is_empty() or total <= 0:
		return
	var spacing := float(opts["spacing"])
	var cell := maxf(spacing, 6.0)
	var occupied: Dictionary = {}
	var clearance := float(opts["clearance"])
	for _i in range(total):
		var id: int = mesh_ids[rng.randi_range(0, mesh_ids.size() - 1)]
		if not placements.has(id):
			placements[id] = {"transforms": ([] as Array[Transform3D]), "colors": ([] as Array[Color])}
		var entry: Dictionary = placements[id]
		for _attempt in range(60):
			var x: float
			var z: float
			if opts.has("downtown"):
				x = rng.randf_range(250.0, 1750.0)
				z = rng.randf_range(400.0, 2600.0)
			else:
				x = rng.randf_range(min_x + 40.0, max_x - 40.0)
				z = rng.randf_range(min_z + 40.0, max_z - 40.0)
			if _near_any_runway(x, z, clearance):
				continue
			if not _cell_free(occupied, x, z, cell, spacing):
				continue
			var pos := Vector3(x, 0.0, z)
			var normal := data.get_normal(pos)
			if normal.y < float(opts["min_normal_y"]):
				continue
			if opts.has("max_normal_y") and normal.y > float(opts["max_normal_y"]):
				continue
			var h := data.get_height(pos)
			if not is_finite(h):
				continue
			var s := rng.randf_range(float(opts["scale_min"]), float(opts["scale_max"]))
			var yaw := deg_to_rad(rng.randf_range(0.0, 360.0))
			var basis := Basis().rotated(Vector3.UP, yaw).scaled(Vector3(s, s, s))
			var t := Transform3D(basis, Vector3(x, h - float(opts["snap_sink"]), z))
			var tint := rng.randf_range(0.85, 1.0)
			entry["transforms"].append(t)
			entry["colors"].append(Color(tint, tint, tint, 1.0))
			_mark_cell(occupied, x, z, cell)
			break


func _cell_key(x: float, z: float, cell: float) -> Vector2i:
	return Vector2i(floori(x / cell), floori(z / cell))


func _cell_free(occupied: Dictionary, x: float, z: float, cell: float, spacing: float) -> bool:
	var key := _cell_key(x, z, cell)
	var target := Vector2(x, z)
	for dx in range(-1, 2):
		for dz in range(-1, 2):
			var list: Array = occupied.get(key + Vector2i(dx, dz), [])
			for p in list:
				if target.distance_squared_to(p as Vector2) < spacing * spacing:
					return false
	return true


func _mark_cell(occupied: Dictionary, x: float, z: float, cell: float) -> void:
	var key := _cell_key(x, z, cell)
	var list: Array = occupied.get(key, [])
	list.append(Vector2(x, z))
	occupied[key] = list


func _clear_stale_regions() -> void:
	var dir := DirAccess.open(data_path)
	if dir == null:
		return
	for file in dir.get_files():
		if file.begins_with("terrain3d-") and file.ends_with(".res"):
			dir.remove(file)


func _save_scene_if_editor() -> void:
	var owner := get_tree().edited_scene_root if Engine.is_editor_hint() else null
	if owner == null:
		return
	var packed := PackedScene.new()
	if packed.pack(owner) == OK:
		ResourceSaver.save(packed, owner.scene_file_path)
