@tool
extends Terrain3D

@export var generate_now: bool = false:
	set(value):
		if value and Engine.is_editor_hint() and is_node_ready():
			generate_terrain()

@export var generate_if_empty: bool = true
@export var save_generated_data: bool = true
@export var world_seed: int = 4242
@export var min_x: float = -512.0
@export var max_x: float = 512.0
@export var min_z: float = -256.0
@export var max_z: float = 2304.0
@export var runway_half_width: float = 90.0
@export var runway_start_z: float = -160.0
@export var runway_end_z: float = 2160.0
@export var runway_blend: float = 150.0
@export var hill_height: float = 52.0
@export var assets_path: String = "res://map/kenny_assets.tres"
@export var data_path: String = "res://map"
@export var suburban_house_count: int = 160
@export var commercial_building_count: int = 60
@export var skyscraper_count: int = 12
@export var low_detail_building_count: int = 50
@export var tree_count: int = 700
@export var shrub_count: int = 250
@export var cliff_count: int = 60
@export var vehicle_count: int = 30
@export var building_view_distance: float = 2500.0
@export var tree_view_distance: float = 1000.0

const KENNY_DIRS := {
	"suburban": "res://kenny's assets/kenney_city-kit-suburban_20/Models/GLB format",
	"commercial": "res://kenny's assets/kenney_city-kit-commercial_2.1/Models/GLB format",
	"retro": "res://kenny's assets/kenney_retro-urban-kit/Models/GLB format",
}


func _ready() -> void:
	if generate_if_empty and data != null and data.get_region_count() == 0:
		generate_terrain()
	_apply_view_distance()

func _apply_view_distance() -> void:
	if assets == null:
		return
	for id in range(assets.get_mesh_count()):
		var ma := assets.get_mesh_asset(id)
		if ma == null:
			continue
		var asset_name: String = ma.call("get_asset_name")
		var is_building := asset_name.begins_with("commercial/") or asset_name.begins_with("suburban/building")
		var distance := building_view_distance if is_building else tree_view_distance
		var last: int = ma.get("last_lod")
		ma.set("lod%d_range" % last, distance)

func generate_terrain() -> void:
	var kenny_assets := _build_asset_resource()
	assets = kenny_assets
	_generate_heightmap()
	_scatter_all(kenny_assets)
	if save_generated_data and OS.has_feature("editor"):
		ResourceSaver.save(kenny_assets, assets_path)
		_clear_stale_regions()
		data.save_directory(data_path)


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
	var coarse_step := 4
	var cw := ceili(float(width) / coarse_step) + 2
	var ch := ceili(float(height) / coarse_step) + 2
	var coarse := PackedFloat32Array()
	coarse.resize(cw * ch)
	var noise := FastNoiseLite.new()
	noise.seed = world_seed
	noise.frequency = 0.0022
	noise.fractal_octaves = 4
	noise.fractal_gain = 0.5
	noise.fractal_lacunarity = 2.0
	var detail := FastNoiseLite.new()
	detail.seed = world_seed + 97
	detail.frequency = 0.011
	detail.fractal_octaves = 2
	for cy in range(ch):
		for cx in range(cw):
			var wx := min_x + cx * coarse_step
			var wz := min_z + cy * coarse_step
			var broad := noise.get_noise_2d(wx, wz)
			var fine := detail.get_noise_2d(wx, wz)
			coarse[cy * cw + cx] = (broad * 0.8 + fine * 0.2 + 0.25) * hill_height
	var pixels := PackedFloat32Array()
	pixels.resize(width * height)
	for z in range(height):
		var fy := float(z) / coarse_step
		var cy0 := int(fy)
		var ty := fy - cy0
		var wz := min_z + z
		for x in range(width):
			var fx := float(x) / coarse_step
			var cx0 := int(fx)
			var tx := fx - cx0
			var wx := min_x + x
			var h00: float = coarse[cy0 * cw + cx0]
			var h10: float = coarse[cy0 * cw + cx0 + 1]
			var h01: float = coarse[(cy0 + 1) * cw + cx0]
			var h11: float = coarse[(cy0 + 1) * cw + cx0 + 1]
			var n: float = lerp(lerp(h00, h10, tx), lerp(h01, h11, tx), ty)
			var h := maxf(n, -4.0) * _runway_mask(wx, wz)
			pixels[z * width + x] = h
	var img := Image.create_from_data(width, height, false, Image.FORMAT_RF, pixels.to_byte_array())
	for loc in data.get_region_locations():
		data.remove_regionl(loc, false)
	data.import_images([img, null, null], Vector3(min_x, 0.0, min_z), 0.0, 1.0)
	data.update_maps()


func _runway_mask(wx: float, wz: float) -> float:
	var dx := maxf(absf(wx) - runway_half_width, 0.0)
	var dz := maxf(maxf(runway_start_z - wz, wz - runway_end_z), 0.0)
	return smoothstep(0.0, runway_blend, Vector2(dx, dz).length())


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
		"x_min": -470.0, "x_max": 470.0, "z_min": -120.0, "z_max": 2020.0,
		"spacing": 22.0, "scale_min": 8.5, "scale_max": 11.5, "min_normal_y": 0.965,
		"avoid_runway": 105.0, "snap_sink": 0.4,
	})
	_add_group(placements, groups["commercial"], commercial_building_count, rng, {
		"x_min": 130.0, "x_max": 470.0, "z_min": 350.0, "z_max": 1550.0,
		"spacing": 26.0, "scale_min": 12.0, "scale_max": 17.0, "min_normal_y": 0.97,
		"avoid_runway": 110.0, "snap_sink": 0.5,
	})
	_add_group(placements, groups["skyscraper"], skyscraper_count, rng, {
		"x_min": 200.0, "x_max": 440.0, "z_min": 600.0, "z_max": 1250.0,
		"spacing": 45.0, "scale_min": 22.0, "scale_max": 32.0, "min_normal_y": 0.975,
		"avoid_runway": 130.0, "snap_sink": 0.8,
	})
	_add_group(placements, groups["low_detail"], low_detail_building_count, rng, {
		"x_min": -470.0, "x_max": 470.0, "z_min": -100.0, "z_max": 2050.0,
		"spacing": 28.0, "scale_min": 11.0, "scale_max": 16.0, "min_normal_y": 0.95,
		"avoid_runway": 115.0, "snap_sink": 0.5,
	})
	_add_group(placements, groups["tree"], tree_count, rng, {
		"x_min": min_x + 20.0, "x_max": max_x - 20.0, "z_min": min_z + 20.0, "z_max": max_z - 20.0,
		"spacing": 8.0, "scale_min": 7.0, "scale_max": 13.0, "min_normal_y": 0.88,
		"avoid_runway": 100.0, "snap_sink": 0.2,
	})
	_add_group(placements, groups["shrub"], shrub_count, rng, {
		"x_min": min_x + 20.0, "x_max": max_x - 20.0, "z_min": min_z + 20.0, "z_max": max_z - 20.0,
		"spacing": 6.0, "scale_min": 4.0, "scale_max": 8.0, "min_normal_y": 0.85,
		"avoid_runway": 98.0, "snap_sink": 0.1,
	})
	_add_group(placements, groups["cliff"], cliff_count, rng, {
		"x_min": min_x + 30.0, "x_max": max_x - 30.0, "z_min": min_z + 30.0, "z_max": max_z - 30.0,
		"spacing": 18.0, "scale_min": 9.0, "scale_max": 16.0, "min_normal_y": 0.75,
		"max_normal_y": 0.96, "avoid_runway": 150.0, "snap_sink": 1.5,
	})
	_add_group(placements, groups["vehicle"], vehicle_count, rng, {
		"x_min": -150.0, "x_max": 150.0, "z_min": -80.0, "z_max": 2050.0,
		"spacing": 16.0, "scale_min": 6.0, "scale_max": 8.0, "min_normal_y": 0.97,
		"avoid_runway": 92.0, "snap_sink": 0.1,
	})
	var instancer := get("instancer") as Terrain3DInstancer
	for id in placements.keys():
		var entry: Dictionary = placements[id]
		var transforms: Array[Transform3D] = entry["transforms"]
		var colors: Array[Color] = entry["colors"]
		instancer.clear_by_mesh(id)
		instancer.add_transforms(id, transforms, colors, false)
	instancer.update_mmis()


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
	for i in range(total):
		var id: int = mesh_ids[rng.randi_range(0, mesh_ids.size() - 1)]
		if not placements.has(id):
			placements[id] = {"transforms": ([] as Array[Transform3D]), "colors": ([] as Array[Color])}
		var entry: Dictionary = placements[id]
		var found := false
		for _attempt in range(60):
			var x := rng.randf_range(float(opts["x_min"]), float(opts["x_max"]))
			var z := rng.randf_range(float(opts["z_min"]), float(opts["z_max"]))
			if z >= runway_start_z - 40.0 and z <= runway_end_z + 40.0 and absf(x) < float(opts["avoid_runway"]):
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
			found = true
			break
		if not found:
			continue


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
