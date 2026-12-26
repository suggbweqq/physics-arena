class_name MapBuilder
extends Node3D
## Builds vibrant, detailed stylized 3D environments for Sky Islands, Volcano Arena & Cloud Kingdom
## directly from MapDB so visuals match ArenaCollision 1:1.

var _moving_nodes: Array = [] # [{ node, data }]
var _bumper_nodes: Array = [] # [{ node, data }]
var _hazard_mat: StandardMaterial3D
var _hazard_uv_speed: Vector2 = Vector2.ZERO
var _ambient_props: Array = [] # [{ node, base_y, phase }]
var _king_ring: Node3D
var _soccer_goals: Node3D
var _textures: Dictionary = {}

func _load_tex(key: String) -> Texture2D:
	if _textures.has(key):
		return _textures[key]
	var path := "res://assets/textures/tex_%s.png" % key
	if ResourceLoader.exists(path):
		var t: Texture2D = load(path)
		_textures[key] = t
		return t
	return null

func build_map(map_id: String, collision: ArenaCollision, world_env: WorldEnvironment, sun: DirectionalLight3D) -> void:
	for c in get_children():
		c.queue_free()
	_moving_nodes.clear()
	_bumper_nodes.clear()
	_ambient_props.clear()

	var m := MapDB.get_map(map_id)
	var shadows_on := bool(SaveSystem.data.get("shadows_enabled", true))

	# Upgraded Stylized Skybox & Balanced GL Compatibility Lighting
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = m["sky_top"]
	sky_mat.sky_horizon_color = m["sky_horizon"]
	sky_mat.sky_curve = 0.22
	sky_mat.sky_energy_multiplier = 0.88
	sky_mat.ground_horizon_color = m["sky_horizon"].darkened(0.24)
	sky_mat.ground_bottom_color = m["sky_top"].darkened(0.52)
	sky_mat.ground_curve = 0.14
	sky_mat.sun_angle_max = 18.0
	sky_mat.sun_curve = 0.08
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = m["ambient_color"]
	env.ambient_light_energy = clampf(float(m["ambient_energy"]), 0.24, 0.42)
	env.fog_enabled = false
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.72
	world_env.environment = env

	sun.light_color = m["sun_color"]
	sun.light_energy = clampf(float(m["sun_energy"]), 0.62, 0.88)
	sun.shadow_enabled = shadows_on
	sun.rotation_degrees = Vector3(-42, 34, 0)

	# Stylized celestial body (sun/moon/ringed planet) for rich sky depth
	_build_sky_backdrop(m["theme"])

	# 1. Static platforms matching ArenaCollision
	for plat in collision.platforms:
		_create_platform_mesh(plat, m["theme"])

	# 2. Moving platforms
	for mp in collision.moving_platforms:
		var node := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = mp["size"]
		node.mesh = bm
		var mtex: String = str(mp.get("tex", "moving"))
		var mat := _tex_mat(mtex, Vector3(2, 1, 2), 0.78)
		node.material_override = mat
		node.position = mp["base"]
		add_child(node)
		_moving_nodes.append({"node": node, "data": mp})

	# 3. Jump pads
	for pad in collision.jump_pads:
		var pnode := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = float(pad["radius"])
		cm.bottom_radius = float(pad["radius"]) * 1.12
		cm.height = 0.22
		pnode.mesh = cm
		var pmat := _tex_mat("jumppad", Vector3(1, 1, 1), 0.25)
		pmat.emission_enabled = true
		pmat.emission = Color(1.0, 0.52, 0.72)
		pmat.emission_energy_multiplier = 0.45
		pnode.material_override = pmat
		pnode.position = pad["pos"] + Vector3(0, 0.08, 0)
		add_child(pnode)

	# 4. Bumpers (glowing orbs or giant pink donut bumper matching ref #1!)
	for b in collision.bumpers:
		var bnode := Node3D.new()
		var br: float = float(b["radius"])
		var bm_inst := MeshInstance3D.new()
		if b.get("visual", "") == "donut":
			var tm := TorusMesh.new()
			tm.inner_radius = br * 0.42
			tm.outer_radius = br
			bm_inst.mesh = tm
			bm_inst.rotation_degrees = Vector3(25, 0, 0)
			var dmat := StandardMaterial3D.new()
			dmat.albedo_color = Color(1.0, 0.36, 0.72)
			dmat.roughness = 0.22
			dmat.emission_enabled = true
			dmat.emission = Color(1.0, 0.25, 0.62)
			dmat.emission_energy_multiplier = 0.32
			bm_inst.material_override = dmat
		else:
			var sm := SphereMesh.new()
			sm.radius = br
			sm.height = br * 2.0
			bm_inst.mesh = sm
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(1.0, 0.46, 0.16)
			smat.emission_enabled = true
			smat.emission = Color(1.0, 0.32, 0.08)
			smat.emission_energy_multiplier = 0.45
			bm_inst.material_override = smat
		bnode.add_child(bm_inst)
		bnode.position = b["pos"]
		add_child(bnode)
		_bumper_nodes.append({"node": bnode, "data": b})

	# 5. Wind zone visual swirls
	for wz in collision.wind_zones:
		var wn := MeshInstance3D.new()
		var wt := TorusMesh.new()
		wt.inner_radius = float(wz["radius"]) * 0.72
		wt.outer_radius = float(wz["radius"]) * 0.92
		wn.mesh = wt
		var wmat := StandardMaterial3D.new()
		wmat.albedo_color = Color(0.75, 0.96, 1.0, 0.42)
		wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		wmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wn.material_override = wmat
		wn.position = wz["pos"]
		add_child(wn)
		_ambient_props.append({"node": wn, "base_y": wn.position.y, "phase": randf() * TAU})

	# 6. Hazard sea / lava / cloud bed
	_build_hazard(m)

	# 7. Map-specific rich decorative scenery for all 10 maps
	match m["theme"]:
		"sunny": _decorate_sky_islands()
		"volcano": _decorate_volcano()
		"sunset": _decorate_cloud_kingdom()
		"ice": _decorate_ice_fortress()
		"neon": _decorate_neon_city()
		"pirate": _decorate_pirate_ship()
		"desert": _decorate_desert_temple()
		"space": _decorate_space_station()
		"jungle": _decorate_jungle_ruins()
		"toy": _decorate_toy_factory()

	# 8. King of the Arena glowing control beacon ring + floating crown diamond (no tilted tall tube!)
	_king_ring = Node3D.new()
	var kr_mesh := MeshInstance3D.new()
	var ktm := TorusMesh.new()
	ktm.inner_radius = 2.75
	ktm.outer_radius = 3.25
	ktm.rings = 24
	ktm.ring_segments = 6
	kr_mesh.mesh = ktm
	var kmat := StandardMaterial3D.new()
	kmat.albedo_color = Color(1.0, 0.84, 0.16)
	kmat.emission_enabled = true
	kmat.emission = Color(1.0, 0.78, 0.12)
	kmat.emission_energy_multiplier = 1.4
	kmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	kr_mesh.material_override = kmat
	kr_mesh.scale = Vector3(1, 0.32, 1)
	_king_ring.add_child(kr_mesh)
	# Subtle flat ground halo disc
	var halo_disc := MeshInstance3D.new()
	var hd_m := CylinderMesh.new(); hd_m.top_radius = 2.8; hd_m.bottom_radius = 2.8; hd_m.height = 0.05; hd_m.radial_segments = 24
	halo_disc.mesh = hd_m
	var hd_mat := StandardMaterial3D.new()
	hd_mat.albedo_color = Color(1.0, 0.86, 0.24, 0.22)
	hd_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	hd_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	halo_disc.material_override = hd_mat
	halo_disc.position = Vector3(0, 0.04, 0)
	_king_ring.add_child(halo_disc)
	# Floating spinning golden crown gem above zone center
	var crown_gem := MeshInstance3D.new()
	var cg_m := BoxMesh.new(); cg_m.size = Vector3(0.85, 0.85, 0.85)
	crown_gem.mesh = cg_m
	crown_gem.material_override = kmat
	crown_gem.position = Vector3(0, 2.2, 0)
	crown_gem.rotation_degrees = Vector3(35, 0, 45)
	_king_ring.add_child(crown_gem)
	_king_ring.visible = false
	add_child(_king_ring)

	# 9. Soccer Chaos goals (Cyan vs Coral glowing arches on East/West ends)
	_soccer_goals = Node3D.new()
	for side in [-1.0, 1.0]:
		var gcol := Color(0.18, 0.84, 1.0) if side > 0.0 else Color(1.0, 0.36, 0.36)
		var gmat := StandardMaterial3D.new()
		gmat.albedo_color = gcol
		gmat.emission_enabled = true
		gmat.emission = gcol
		gmat.emission_energy_multiplier = 0.85
		for pz in [-4.5, 4.5]:
			var post := MeshInstance3D.new()
			var pm_c := CylinderMesh.new(); pm_c.top_radius = 0.25; pm_c.bottom_radius = 0.28; pm_c.height = 4.2
			post.mesh = pm_c; post.material_override = gmat
			post.position = Vector3(side * 10.6, 2.1, pz)
			_soccer_goals.add_child(post)
		var bar := MeshInstance3D.new()
		var bm_g := BoxMesh.new(); bm_g.size = Vector3(0.45, 0.45, 9.4)
		bar.mesh = bm_g; bar.material_override = gmat
		bar.position = Vector3(side * 10.6, 4.2, 0)
		_soccer_goals.add_child(bar)
	_soccer_goals.visible = false
	add_child(_soccer_goals)

func _create_platform_mesh(plat: Dictionary, theme: String) -> void:
	var shape: String = plat["shape"]
	var tex_key: String = plat.get("tex", "cobble")
	var inst := MeshInstance3D.new()
	if shape == "cylinder":
		var r: float = float(plat["radius"])
		var h: float = float(plat["height"])
		var cm := CylinderMesh.new()
		cm.top_radius = r
		cm.bottom_radius = r * 0.88
		cm.height = h
		cm.radial_segments = 24
		inst.mesh = cm
		inst.material_override = _tex_mat(tex_key, Vector3(r * 0.35, r * 0.35, 1), 0.72)
		inst.position = plat["pos"]
		add_child(inst)
		# Crisp platform edge rim for premium silhouette readability
		var rim := MeshInstance3D.new()
		var rtm := TorusMesh.new(); rtm.inner_radius = r * 0.94; rtm.outer_radius = r * 1.01
		rtm.rings = 24; rtm.ring_segments = 6
		rim.mesh = rtm
		var rcol := Color(0.24, 0.92, 1.0) if theme == "neon" else (Color(0.95, 0.76, 0.28) if theme == "desert" else (Color(0.48, 0.88, 1.0) if theme == "ice" else Color(0.18, 0.14, 0.10)))
		var rmat := StandardMaterial3D.new()
		rmat.albedo_color = rcol
		rmat.roughness = 0.78
		if theme == "neon":
			rmat.emission_enabled = true; rmat.emission = rcol; rmat.emission_energy_multiplier = 0.65
		rim.material_override = rmat
		rim.scale = Vector3(1, 0.24, 1)
		rim.position = plat["pos"] + Vector3(0, h * 0.5 - 0.04, 0)
		add_child(rim)
		# Cliff/grass decorative skirt underneath for floating island charm
		var skirt := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = r * 0.90
		sm.bottom_radius = r * 0.32
		sm.height = h * 1.65
		sm.radial_segments = 16
		skirt.mesh = sm
		var skirt_tex: String = plat.get("trim_tex", "cliff")
		if theme == "sunset":
			skirt_tex = "rune_stone"
		skirt.material_override = _tex_mat(skirt_tex, Vector3(2, 2, 1), 0.85)
		skirt.position = plat["pos"] + Vector3(0, -h * 1.25, 0)
		add_child(skirt)
	else:
		var sz: Vector3 = plat["size"]
		var bm := BoxMesh.new()
		bm.size = sz
		inst.mesh = bm
		inst.material_override = _tex_mat(tex_key, Vector3(sz.x * 0.25, sz.z * 0.25, 1), 0.72)
		inst.position = plat["pos"]
		add_child(inst)
		# Subtle dark chamfered base band for grounded depth
		var band := MeshInstance3D.new()
		var bbm := BoxMesh.new(); bbm.size = Vector3(sz.x + 0.16, 0.22, sz.z + 0.16)
		band.mesh = bbm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.14, 0.90, 1.0) if theme == "neon" else (Color(0.32, 0.20, 0.12) if theme == "pirate" else Color(0.18, 0.18, 0.24))
		bmat.roughness = 0.85
		if theme == "neon":
			bmat.emission_enabled = true; bmat.emission = bmat.albedo_color; bmat.emission_energy_multiplier = 0.55
		band.material_override = bmat
		band.position = plat["pos"] + Vector3(0, -sz.y * 0.5 + 0.11, 0)
		add_child(band)

func _build_hazard(m: Dictionary) -> void:
	var htype: String = m.get("hazard_type", "water")
	var hy: float = float(m.get("hazard_y", -3.5))
	var plane := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(220, 220)
	plane.mesh = pm
	_hazard_mat = StandardMaterial3D.new()
	if htype == "lava":
		_hazard_mat.albedo_texture = _load_tex("lava")
		_hazard_mat.emission_enabled = true
		_hazard_mat.emission_texture = _load_tex("lava")
		_hazard_mat.emission_energy_multiplier = 0.95
		_hazard_mat.uv1_scale = Vector3(14, 14, 1)
		_hazard_uv_speed = Vector2(0.06, 0.04)
	elif htype == "water":
		_hazard_mat.albedo_texture = _load_tex("water")
		_hazard_mat.roughness = 0.72
		_hazard_mat.uv1_scale = Vector3(18, 18, 1)
		_hazard_uv_speed = Vector2(0.06, 0.03)
	elif htype == "neon":
		_hazard_mat.albedo_color = Color(0.06, 0.08, 0.20)
		_hazard_mat.emission_enabled = true
		_hazard_mat.emission = Color(0.16, 0.10, 0.36)
		_hazard_mat.emission_energy_multiplier = 0.45
		_hazard_uv_speed = Vector2(0.02, 0.02)
	elif htype == "sand":
		_hazard_mat.albedo_texture = _load_tex("sand")
		_hazard_mat.roughness = 0.95
		_hazard_mat.uv1_scale = Vector3(18, 18, 1)
		_hazard_uv_speed = Vector2(0.0, 0.0)
	elif htype == "space":
		_hazard_mat.albedo_color = Color(0.02, 0.03, 0.08)
		_hazard_mat.roughness = 1.0
		_hazard_uv_speed = Vector2(0.0, 0.0)
	else:
		_hazard_mat.albedo_color = Color(0.82, 0.56, 0.28)
		_hazard_mat.emission_enabled = true
		_hazard_mat.emission = Color(0.76, 0.42, 0.18)
		_hazard_mat.emission_energy_multiplier = 0.22
		_hazard_uv_speed = Vector2(0.02, 0.01)
	plane.material_override = _hazard_mat
	plane.position = Vector3(0, hy, 0)
	add_child(plane)

func _decorate_sky_islands() -> void:
	# Stylized palm trees on outer petals
	var tree_spots := [
		Vector3(13.8, 0.0, 2.2), Vector3(-13.8, 0.0, -2.2),
		Vector3(7.6, 0.0, -11.8), Vector3(-7.6, 0.0, 11.8),
	]
	for tp in tree_spots:
		_add_palm_tree(tp)
	# Fluffy softer sky clouds drifting in background
	for i in range(10):
		var ang := i * TAU / 10.0
		_add_cloud_puff(Vector3(cos(ang) * 34.0, randf_range(5.0, 13.0), sin(ang) * 34.0), Color(0.90, 0.93, 0.97, 0.92), randf_range(2.6, 4.4))
	# Cute wooden corner posts around center dais
	for i in range(6):
		var a := i * TAU / 6.0 + 0.3
		var post := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.16; cm.bottom_radius = 0.18; cm.height = 0.85
		post.mesh = cm
		post.material_override = _tex_mat("wood", Vector3(1, 1, 1), 0.8)
		post.position = Vector3(cos(a) * 8.1, 0.42, sin(a) * 8.1)
		add_child(post)

func _decorate_volcano() -> void:
	# Distant jagged volcanic rock spires glowing around the caldera
	for i in range(12):
		var ang := i * TAU / 12.0
		var r := randf_range(24.0, 36.0)
		var spire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = randf_range(1.2, 2.8)
		cm.bottom_radius = randf_range(4.2, 7.0)
		cm.height = randf_range(12.0, 26.0)
		cm.radial_segments = 7
		spire.mesh = cm
		spire.material_override = _tex_mat("basalt", Vector3(2, 3, 1), 0.9)
		spire.position = Vector3(cos(ang) * r, randf_range(1.0, 4.0), sin(ang) * r)
		add_child(spire)

func _decorate_cloud_kingdom() -> void:
	# Golden sunset clouds floating around the spire
	for i in range(14):
		var ang := i * TAU / 14.0
		_add_cloud_puff(Vector3(cos(ang) * randf_range(22.0, 34.0), randf_range(-2.5, 9.5), sin(ang) * randf_range(22.0, 34.0)), Color(1.0, 0.86, 0.62, 0.88), randf_range(3.0, 5.2))
	# Floating audience banners/stands in background (inspired by ref #3!)
	for sx in [-1.0, 1.0]:
		var stand := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(8.5, 1.8, 3.6)
		stand.mesh = bm
		stand.material_override = _tex_mat("wood", Vector3(2, 1, 1), 0.78)
		stand.position = Vector3(sx * 20.0, 5.5, -14.0)
		stand.rotation_degrees = Vector3(0, sx * -22, 0)
		add_child(stand)
		_ambient_props.append({"node": stand, "base_y": stand.position.y, "phase": sx * 1.2})

func _add_palm_tree(pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.22; cm.bottom_radius = 0.36; cm.height = 3.8
	trunk.mesh = cm
	trunk.material_override = _tex_mat("wood", Vector3(1, 3, 1), 0.85)
	trunk.position = Vector3(0, 1.9, 0)
	trunk.rotation_degrees = Vector3(0, 0, 8)
	tree.add_child(trunk)
	var leaf_mat := StandardMaterial3D.new()
	leaf_mat.albedo_color = Color(0.24, 0.78, 0.28)
	leaf_mat.roughness = 0.55
	for i in range(5):
		var leaf := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.2, 0.14, 0.68)
		leaf.mesh = bm
		leaf.material_override = leaf_mat
		var a := i * TAU / 5.0
		leaf.position = Vector3(cos(a) * 0.9 - 0.25, 3.7, sin(a) * 0.9)
		leaf.rotation = Vector3(0, -a, -0.35)
		tree.add_child(leaf)
	add_child(tree)

func _build_sky_backdrop(theme: String) -> void:
	# Glowing distant sun / moon / ringed planet positioned cleanly in background sky
	var body := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 5.2 if theme == "space" else 4.2
	sp.height = sp.radius * 2.0
	sp.radial_segments = 16
	sp.rings = 8
	body.mesh = sp
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	match theme:
		"volcano": bmat.albedo_color = Color(1.0, 0.42, 0.16)
		"neon": bmat.albedo_color = Color(0.84, 0.48, 1.0)
		"ice": bmat.albedo_color = Color(0.84, 0.93, 1.0)
		"space": bmat.albedo_color = Color(0.46, 0.66, 0.98)
		"sunset": bmat.albedo_color = Color(1.0, 0.78, 0.34)
		_: bmat.albedo_color = Color(1.0, 0.90, 0.56)
	body.material_override = bmat
	body.position = Vector3(-28.0, 24.0, -56.0)
	add_child(body)
	if theme == "space":
		var pring := MeshInstance3D.new()
		var ptm := TorusMesh.new(); ptm.inner_radius = 6.8; ptm.outer_radius = 9.0
		pring.mesh = ptm
		var prmat := StandardMaterial3D.new(); prmat.albedo_color = Color(0.88, 0.72, 0.48, 0.85)
		prmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		prmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		pring.material_override = prmat
		pring.position = body.position
		pring.rotation_degrees = Vector3(68, 22, 18)
		add_child(pring)
	# Distant low-poly horizon mountain/island silhouettes on open-air maps
	if theme in ["sunny", "pirate", "jungle", "desert", "ice"]:
		var hcol := Color(0.24, 0.46, 0.48) if theme in ["sunny", "pirate"] else (Color(0.18, 0.38, 0.28) if theme == "jungle" else (Color(0.54, 0.40, 0.26) if theme == "desert" else Color(0.40, 0.56, 0.74)))
		var hmat := StandardMaterial3D.new()
		hmat.albedo_color = hcol
		hmat.roughness = 0.95
		for i in range(10):
			var a := i * TAU / 10.0 + 0.18
			var mt := MeshInstance3D.new()
			var mc := CylinderMesh.new()
			mc.top_radius = randf_range(0.8, 2.4)
			mc.bottom_radius = randf_range(7.0, 12.0)
			mc.height = randf_range(8.0, 16.0)
			mc.radial_segments = 6
			mc.rings = 1
			mt.mesh = mc; mt.material_override = hmat
			mt.position = Vector3(cos(a) * 62.0, 0.5, sin(a) * 62.0)
			add_child(mt)

func _add_cloud_puff(pos: Vector3, col: Color, s: float) -> void:
	var cloud := Node3D.new()
	cloud.position = pos
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.roughness = 0.94
	var under_mat := StandardMaterial3D.new()
	under_mat.albedo_color = col.darkened(0.16)
	under_mat.roughness = 0.96
	for off in [Vector3(0, 0, 0), Vector3(-s * 0.55, -0.22, 0.2), Vector3(s * 0.55, -0.22, -0.1), Vector3(0.15, 0.32, 0.0)]:
		var puff := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = s * 0.50
		sm.height = s * 0.72
		sm.radial_segments = 8
		sm.rings = 4
		puff.mesh = sm
		puff.material_override = under_mat if off.y < 0.0 else mat
		puff.position = off
		cloud.add_child(puff)
	add_child(cloud)
	_ambient_props.append({"node": cloud, "base_y": pos.y, "phase": randf() * TAU})

func _decorate_ice_fortress() -> void:
	for i in range(8):
		var a := i * TAU / 8.0
		var spire := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.2; cm.bottom_radius = 1.8; cm.height = randf_range(7.0, 14.0); cm.radial_segments = 6
		spire.mesh = cm
		spire.material_override = _tex_mat("ice", Vector3(1, 2, 1), 0.78)
		spire.position = Vector3(cos(a) * 26.0, 2.0, sin(a) * 26.0)
		add_child(spire)

func _decorate_neon_city() -> void:
	for i in range(10):
		var a := i * TAU / 10.0
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(randf_range(4.0, 6.5), randf_range(16.0, 32.0), randf_range(4.0, 6.5))
		b.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.08, 0.09, 0.20)
		mat.emission_enabled = true
		mat.emission = Color(0.22, 0.72, 1.0) if i % 2 == 0 else Color(1.0, 0.24, 0.72)
		mat.emission_energy_multiplier = 0.28
		b.material_override = mat
		b.position = Vector3(cos(a) * 29.0, 2.0, sin(a) * 29.0)
		add_child(b)

func _decorate_pirate_ship() -> void:
	var mast := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.35; cm.bottom_radius = 0.48; cm.height = 11.0
	mast.mesh = cm
	mast.material_override = _tex_mat("wood", Vector3(1, 3, 1), 0.88)
	mast.position = Vector3(0, 5.5, 0)
	add_child(mast)
	var sail := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.25, 5.2, 7.6)
	sail.mesh = bm
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.92, 0.86, 0.72)
	smat.roughness = 0.92
	sail.material_override = smat
	sail.position = Vector3(0.5, 7.8, 0)
	add_child(sail)

func _decorate_desert_temple() -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			var pil := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(1.8, 6.2, 1.8)
			pil.mesh = bm
			pil.material_override = _tex_mat("sand", Vector3(1, 3, 1), 0.92)
			pil.position = Vector3(sx * 11.2, 3.1, sz * 11.2)
			add_child(pil)

func _decorate_space_station() -> void:
	for i in range(6):
		var a := i * TAU / 6.0
		var ring := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(3.2, 0.8, 8.5)
		ring.mesh = bm
		ring.material_override = _tex_mat("space", Vector3(1, 2, 1), 0.75)
		ring.position = Vector3(cos(a) * 24.0, sin(a) * 3.0, sin(a) * 24.0)
		ring.rotation.y = -a
		add_child(ring)
		_ambient_props.append({"node": ring, "base_y": ring.position.y, "phase": a})
	# Crisp distant starfield orbs for unmistakable space feel
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.95, 0.98, 1.0)
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for i in range(28):
		var st := MeshInstance3D.new()
		var sp := SphereMesh.new(); sp.radius = randf_range(0.16, 0.34); sp.height = sp.radius * 2.0
		st.mesh = sp; st.material_override = smat
		var a := randf() * TAU
		var r := randf_range(28.0, 48.0)
		st.position = Vector3(cos(a) * r, randf_range(-4.0, 18.0), sin(a) * r)
		add_child(st)

func _decorate_jungle_ruins() -> void:
	for tp in [Vector3(12.2, 0, 8.2), Vector3(-12.2, 0, 8.2), Vector3(12.2, 0, -8.2), Vector3(-12.2, 0, -8.2)]:
		_add_palm_tree(tp)

func _decorate_toy_factory() -> void:
	for i in range(6):
		var a := i * TAU / 6.0
		var blk := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(4.2, randf_range(6.0, 12.0), 4.2)
		blk.mesh = bm
		blk.material_override = _tex_mat("toy", Vector3(1, 2, 1), 0.82)
		blk.position = Vector3(cos(a) * 26.0, 2.0, sin(a) * 26.0)
		add_child(blk)

func _tex_mat(key: String, uv_scale: Vector3, rough: float) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	var tex := _load_tex(key)
	if tex:
		mat.albedo_texture = tex
	mat.uv1_scale = uv_scale
	mat.roughness = maxf(0.76, rough)
	return mat

func set_king_zone(active: bool, pos: Vector3) -> void:
	if not _king_ring:
		return
	_king_ring.visible = active
	_king_ring.position = pos

func set_soccer_goals(active: bool) -> void:
	if _soccer_goals:
		_soccer_goals.visible = active

func update_visuals(collision: ArenaCollision, t: float, dt: float) -> void:
	for mn in _moving_nodes:
		mn["node"].position = collision.get_moving_platform_pos(mn["data"], t)
	for bn in _bumper_nodes:
		bn["node"].position = collision.get_bumper_pos(bn["data"], t)
		bn["node"].rotation.y += dt * 2.2
	if _hazard_mat and _hazard_uv_speed.length_squared() > 0.0:
		_hazard_mat.uv1_offset += Vector3(_hazard_uv_speed.x, _hazard_uv_speed.y, 0.0) * dt
	for ap in _ambient_props:
		var p: Node3D = ap["node"]
		p.position.y = float(ap["base_y"]) + sin(t * 1.0 + float(ap["phase"])) * 0.24
		if p is MeshInstance3D and p.mesh is TorusMesh:
			p.rotation.y += dt * 2.2
	if _king_ring and _king_ring.visible:
		_king_ring.rotation.y += dt * 1.6
