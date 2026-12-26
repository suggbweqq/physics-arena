class_name CharacterModel
extends Node3D
## Stylized glossy 3D chibi-hero character model with distinct silhouettes, accessories,
## player ring indicator, floating name badge, class VFX, and procedural physics-reactive animations.

var body_pivot: Node3D
var head_node: Node3D
var torso_mesh: MeshInstance3D
var arm_l: Node3D
var arm_r: Node3D
var leg_l: Node3D
var leg_r: Node3D
var ring_mesh: MeshInstance3D
var shield_mesh: MeshInstance3D
var frost_ring: MeshInstance3D
var name_label: Label3D
var _anim_t: float = 0.0
var _body_mat: StandardMaterial3D
var _head_mat: StandardMaterial3D
var _base_body_col: Color
var _base_head_col: Color
var _is_local: bool = false
var _vis_initialized: bool = false
var _vis_pos: Vector3 = Vector3.ZERO
var _vis_yaw: float = 0.0

func build(char_id: String, color_index: int, accessory_id: String, ring_col: Color, display_name: String, is_local: bool = false) -> void:
	_is_local = is_local
	for c in get_children():
		c.queue_free()

	var info := CharacterDB.get_character(char_id)
	_base_body_col = CharacterDB.get_tinted(info["body_color"], color_index)
	_base_head_col = CharacterDB.get_tinted(info["head_color"], color_index)
	var trim_col: Color = info["trim_color"]

	_body_mat = _gloss_mat(_base_body_col, 0.35, 0.05)
	_head_mat = _gloss_mat(_base_head_col, 0.28, 0.04)
	var trim_mat := _gloss_mat(trim_col, 0.4, 0.15)
	var dark_mat := _gloss_mat(Color(0.09, 0.10, 0.16), 0.18, 0.08)
	var eye_glow := StandardMaterial3D.new()
	eye_glow.albedo_color = Color(0.75, 0.98, 1.0)
	eye_glow.emission_enabled = true
	eye_glow.emission = Color(0.55, 0.95, 1.0)
	eye_glow.emission_energy_multiplier = 1.4

	# Soft contact drop-shadow disc for crisp spatial depth & landing readability
	var shadow := MeshInstance3D.new()
	var sh_cyl := CylinderMesh.new()
	sh_cyl.top_radius = 0.56
	sh_cyl.bottom_radius = 0.56
	sh_cyl.height = 0.02
	shadow.mesh = sh_cyl
	var sh_mat := StandardMaterial3D.new()
	sh_mat.albedo_color = Color(0.02, 0.04, 0.08, 0.42)
	sh_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	sh_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	shadow.material_override = sh_mat
	shadow.position = Vector3(0, 0.048, 0)
	add_child(shadow)

	# Player color ring on floor (raised cleanly above platform top to prevent Z-fighting!)
	ring_mesh = MeshInstance3D.new()
	var rt := TorusMesh.new()
	rt.inner_radius = 0.56
	rt.outer_radius = 0.74
	rt.rings = 16
	rt.ring_segments = 8
	ring_mesh.mesh = rt
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = ring_col
	rmat.emission_enabled = true
	rmat.emission = ring_col
	rmat.emission_energy_multiplier = 0.95
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mesh.material_override = rmat
	ring_mesh.position = Vector3(0, 0.08, 0)
	ring_mesh.scale = Vector3(1, 0.32, 1)
	add_child(ring_mesh)

	body_pivot = Node3D.new()
	add_child(body_pivot)

	# Torso (distinct silhouette per character style)
	torso_mesh = MeshInstance3D.new()
	var style: String = info.get("style", "round")
	if style == "boxy":
		var bm := BoxMesh.new()
		bm.size = Vector3(0.72, 0.62, 0.52)
		torso_mesh.mesh = bm
	elif style == "sleek" or style == "slim":
		var cm := CapsuleMesh.new()
		cm.radius = 0.28
		cm.height = 0.78
		torso_mesh.mesh = cm
	else:
		var sm := SphereMesh.new()
		sm.radius = 0.39
		sm.height = 0.72
		torso_mesh.mesh = sm
	torso_mesh.material_override = _body_mat
	torso_mesh.position = Vector3(0, 0.62, 0)
	body_pivot.add_child(torso_mesh)

	# Belt / trim sash
	var belt := MeshInstance3D.new()
	var belt_m := CylinderMesh.new()
	belt_m.top_radius = 0.36
	belt_m.bottom_radius = 0.36
	belt_m.height = 0.14
	belt.mesh = belt_m
	belt.material_override = trim_mat
	belt.position = Vector3(0, 0.50, 0)
	body_pivot.add_child(belt)

	# Head (chunky cute chibi proportions)
	head_node = Node3D.new()
	head_node.position = Vector3(0, 1.18, 0)
	body_pivot.add_child(head_node)

	var head_mesh := MeshInstance3D.new()
	var hm := SphereMesh.new()
	hm.radius = 0.44
	hm.height = 0.80
	head_mesh.mesh = hm
	head_mesh.material_override = _head_mat
	head_node.add_child(head_mesh)

	# Expressive cartoon eyes + shiny pupils
	for sx in [-1.0, 1.0]:
		var eye := MeshInstance3D.new()
		var em := SphereMesh.new()
		em.radius = 0.105
		em.height = 0.21
		eye.mesh = em
		eye.material_override = dark_mat
		eye.position = Vector3(sx * 0.17, 0.04, 0.37)
		eye.scale = Vector3(1.0, 1.18, 0.62)
		head_node.add_child(eye)

		var glint := MeshInstance3D.new()
		var gm := SphereMesh.new()
		gm.radius = 0.042
		gm.height = 0.084
		glint.mesh = gm
		glint.material_override = eye_glow
		glint.position = Vector3(sx * 0.15, 0.08, 0.43)
		head_node.add_child(glint)

	# Cute rosy cheeks + happy smile
	var cheek_mat := _gloss_mat(Color(1.0, 0.48, 0.56), 0.5, 0.0)
	for sx in [-1.0, 1.0]:
		var ck := MeshInstance3D.new()
		var ckm := SphereMesh.new()
		ckm.radius = 0.068; ckm.height = 0.09
		ck.mesh = ckm
		ck.material_override = cheek_mat
		ck.position = Vector3(sx * 0.25, -0.07, 0.34)
		ck.scale = Vector3(1.1, 0.72, 0.45)
		head_node.add_child(ck)

	var smile := MeshInstance3D.new()
	var sm_t := TorusMesh.new()
	sm_t.inner_radius = 0.055; sm_t.outer_radius = 0.078
	smile.mesh = sm_t
	smile.material_override = dark_mat
	smile.position = Vector3(0, -0.10, 0.39)
	smile.rotation_degrees = Vector3(82, 0, 0)
	smile.scale = Vector3(1.15, 0.55, 0.55)
	head_node.add_child(smile)

	# Class-specific silhouette flair (shoulder pads, scarf, antenna, collar, hover tail!)
	var cls_id: String = str(info.get("class_id", "titan"))
	match cls_id:
		"titan":
			for sx in [-1.0, 1.0]:
				var pad := MeshInstance3D.new()
				var pm := SphereMesh.new(); pm.radius = 0.19; pm.height = 0.26
				pad.mesh = pm; pad.material_override = trim_mat
				pad.position = Vector3(sx * 0.42, 0.84, 0.0)
				body_pivot.add_child(pad)
		"ninja":
			var scarf := MeshInstance3D.new()
			var scm := BoxMesh.new(); scm.size = Vector3(0.26, 0.08, 0.62)
			scarf.mesh = scm; scarf.material_override = trim_mat
			scarf.position = Vector3(0, 0.86, -0.34)
			scarf.rotation_degrees = Vector3(-22, 0, 0)
			body_pivot.add_child(scarf)
		"engineer":
			var pack := MeshInstance3D.new()
			var pkm := BoxMesh.new(); pkm.size = Vector3(0.42, 0.44, 0.24)
			pack.mesh = pkm; pack.material_override = trim_mat
			pack.position = Vector3(0, 0.66, -0.34)
			body_pivot.add_child(pack)
			var ant := MeshInstance3D.new()
			var anm := CylinderMesh.new(); anm.top_radius = 0.025; anm.bottom_radius = 0.03; anm.height = 0.36
			ant.mesh = anm; ant.material_override = dark_mat
			ant.position = Vector3(0.12, 1.02, -0.34)
			body_pivot.add_child(ant)
		"frost":
			var collar := MeshInstance3D.new()
			var colm := TorusMesh.new(); colm.inner_radius = 0.28; colm.outer_radius = 0.42
			collar.mesh = colm; collar.material_override = _gloss_mat(Color(0.90, 0.96, 1.0), 0.72, 0.0)
			collar.position = Vector3(0, 0.90, 0)
			collar.scale = Vector3(1.0, 0.45, 1.0)
			body_pivot.add_child(collar)
		"phantom":
			var core := MeshInstance3D.new()
			var crm := SphereMesh.new(); crm.radius = 0.16; crm.height = 0.32
			core.mesh = crm; core.material_override = eye_glow
			core.position = Vector3(0, 0.66, -0.38)
			body_pivot.add_child(core)

	# Cute rosy cheeks / hood rim
	if style == "hood":
		var hood := MeshInstance3D.new()
		var hd := TorusMesh.new()
		hd.inner_radius = 0.30
		hd.outer_radius = 0.46
		hood.mesh = hd
		hood.material_override = _gloss_mat(Color(0.95, 0.98, 1.0), 0.7, 0.0)
		hood.rotation_degrees = Vector3(90, 0, 0)
		hood.position = Vector3(0, 0.02, 0.18)
		head_node.add_child(hood)

	# Accessory
	var eff_acc := accessory_id
	if eff_acc == "" or eff_acc == "default":
		eff_acc = info.get("default_acc", "none")
	_build_accessory(eff_acc, trim_mat)

	# Stubby arms with boxing gloves
	arm_l = _make_limb(Vector3(-0.44, 0.74, 0), _body_mat, trim_mat, true)
	arm_r = _make_limb(Vector3(0.44, 0.74, 0), _body_mat, trim_mat, true)
	body_pivot.add_child(arm_l)
	body_pivot.add_child(arm_r)

	# Stubby bouncy legs
	leg_l = _make_limb(Vector3(-0.18, 0.32, 0), trim_mat, dark_mat, false)
	leg_r = _make_limb(Vector3(0.18, 0.32, 0), trim_mat, dark_mat, false)
	body_pivot.add_child(leg_l)
	body_pivot.add_child(leg_r)

	# Titan Aegis Dome bubble (matching uploaded ref #3!)
	shield_mesh = MeshInstance3D.new()
	var shs := SphereMesh.new()
	shs.radius = 1.08
	shs.height = 2.16
	shield_mesh.mesh = shs
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.28, 0.86, 1.0, 0.28)
	smat.emission_enabled = true
	smat.emission = Color(0.28, 0.86, 1.0)
	smat.emission_energy_multiplier = 0.9
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.cull_mode = BaseMaterial3D.CULL_DISABLED
	shield_mesh.material_override = smat
	shield_mesh.position = Vector3(0, 0.85, 0)
	shield_mesh.visible = false
	add_child(shield_mesh)

	# Frost slow aura indicator
	frost_ring = MeshInstance3D.new()
	var fr := CylinderMesh.new()
	fr.top_radius = 0.82
	fr.bottom_radius = 0.82
	fr.height = 0.08
	frost_ring.mesh = fr
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color(0.55, 0.92, 1.0, 0.55)
	fmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frost_ring.material_override = fmat
	frost_ring.position = Vector3(0, 0.14, 0)
	frost_ring.visible = false
	add_child(frost_ring)

	# Floating name tag
	if display_name != "":
		name_label = Label3D.new()
		name_label.text = display_name
		name_label.font_size = 34
		name_label.outline_size = 8
		name_label.modulate = Color(1, 0.96, 0.72) if is_local else Color.WHITE
		name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		name_label.position = Vector3(0, 2.05, 0)
		name_label.pixel_size = 0.008
		add_child(name_label)

func _make_limb(pos: Vector3, limb_mat: StandardMaterial3D, end_mat: StandardMaterial3D, is_arm: bool) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	var m := MeshInstance3D.new()
	if is_arm:
		var sp := SphereMesh.new()
		sp.radius = 0.14
		sp.height = 0.34
		m.mesh = sp
		m.material_override = limb_mat
		m.position = Vector3(0, -0.06, 0.12)
		n.add_child(m)
		var glove := MeshInstance3D.new()
		var gs := SphereMesh.new()
		gs.radius = 0.15
		gs.height = 0.28
		glove.mesh = gs
		glove.material_override = end_mat
		glove.position = Vector3(0, -0.08, 0.24)
		n.add_child(glove)
	else:
		var cap := CapsuleMesh.new()
		cap.radius = 0.12
		cap.height = 0.36
		m.mesh = cap
		m.material_override = limb_mat
		m.position = Vector3(0, -0.14, 0)
		n.add_child(m)
		var shoe := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.24, 0.14, 0.34)
		shoe.mesh = bm
		shoe.material_override = end_mat
		shoe.position = Vector3(0, -0.26, 0.06)
		n.add_child(shoe)
	return n

func _build_accessory(acc_id: String, trim_mat: StandardMaterial3D) -> void:
	match acc_id:
		"crown":
			var gold := _gloss_mat(Color(1.0, 0.84, 0.16), 0.25, 0.65)
			var base := MeshInstance3D.new()
			var bm := CylinderMesh.new()
			bm.top_radius = 0.26
			bm.bottom_radius = 0.22
			bm.height = 0.16
			base.mesh = bm
			base.material_override = gold
			base.position = Vector3(0, 0.42, 0)
			head_node.add_child(base)
			for i in range(4):
				var spike := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.01
				cm.bottom_radius = 0.08
				cm.height = 0.18
				spike.mesh = cm
				spike.material_override = gold
				var a := i * PI * 0.5
				spike.position = Vector3(cos(a) * 0.18, 0.56, sin(a) * 0.18)
				head_node.add_child(spike)
		"headband":
			var band := MeshInstance3D.new()
			var bm := TorusMesh.new()
			bm.inner_radius = 0.38
			bm.outer_radius = 0.47
			band.mesh = bm
			band.material_override = _gloss_mat(Color(0.98, 0.22, 0.34), 0.4, 0.1)
			band.position = Vector3(0, 0.18, 0)
			band.scale = Vector3(1, 0.55, 1)
			head_node.add_child(band)
		"goggles":
			var gmat := _gloss_mat(Color(0.22, 0.92, 1.0), 0.15, 0.4)
			for sx in [-1.0, 1.0]:
				var lens := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.14
				cm.bottom_radius = 0.14
				cm.height = 0.12
				lens.mesh = cm
				lens.material_override = gmat
				lens.rotation_degrees = Vector3(90, 0, 0)
				lens.position = Vector3(sx * 0.17, 0.24, 0.32)
				head_node.add_child(lens)
		"horns":
			for sx in [-1.0, 1.0]:
				var h := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.01
				cm.bottom_radius = 0.08
				cm.height = 0.28
				h.mesh = cm
				h.material_override = _gloss_mat(Color(0.95, 0.95, 1.0), 0.3, 0.1)
				h.position = Vector3(sx * 0.28, 0.42, 0)
				h.rotation_degrees = Vector3(0, 0, sx * -28)
				head_node.add_child(h)
		"halo":
			var halo := MeshInstance3D.new()
			var tm := TorusMesh.new()
			tm.inner_radius = 0.26
			tm.outer_radius = 0.33
			halo.mesh = tm
			var hmat := StandardMaterial3D.new()
			hmat.albedo_color = Color(1.0, 0.92, 0.32)
			hmat.emission_enabled = true
			hmat.emission = Color(1.0, 0.88, 0.25)
			hmat.emission_energy_multiplier = 1.6
			halo.material_override = hmat
			halo.position = Vector3(0, 0.58, 0)
			head_node.add_child(halo)
		"stars":
			var smat := StandardMaterial3D.new()
			smat.albedo_color = Color(1.0, 0.90, 0.18)
			smat.emission_enabled = true
			smat.emission = Color(1.0, 0.82, 0.14)
			smat.emission_energy_multiplier = 1.0
			for i in range(3):
				var s := MeshInstance3D.new()
				var sp := SphereMesh.new()
				sp.radius = 0.10
				sp.height = 0.20
				s.mesh = sp
				s.material_override = smat
				s.position = Vector3((i - 1) * 0.26, 0.48 + (0.08 if i == 1 else 0.0), 0)
				head_node.add_child(s)

func _gloss_mat(col: Color, rough: float, metallic: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metallic
	return m

## Drives silky interpolated visuals & procedural animations from PlayerPhysics state
func update_from_physics(p: PlayerPhysics, dt: float) -> void:
	var cdt := clampf(dt, 0.001, 0.05)
	_anim_t += cdt
	visible = p.alive
	if not p.alive:
		_vis_initialized = false
		return

	# Exponential visual smoothing eliminates physics-vs-render beat stutter & flicker!
	if not _vis_initialized or _vis_pos.distance_to(p.pos) > 4.5:
		_vis_pos = p.pos
		_vis_yaw = p.yaw
		_vis_initialized = true
	else:
		var p_alpha := 1.0 - exp(-22.0 * cdt)
		_vis_pos = _vis_pos.lerp(p.pos, p_alpha)
		_vis_yaw = lerp_angle(_vis_yaw, p.yaw, 1.0 - exp(-18.0 * cdt))

	global_position = _vis_pos
	rotation.y = _vis_yaw

	var horiz_speed := Vector2(p.vel.x, p.vel.z).length()
	var ragdoll := p.ragdoll_timer > 0.0
	var sliding := p.slide_timer > 0.0

	shield_mesh.visible = p.shield_timer > 0.0
	if shield_mesh.visible:
		var pulse := 1.0 + sin(_anim_t * 10.0) * 0.04
		shield_mesh.scale = Vector3(pulse, pulse, pulse)

	frost_ring.visible = p.slow_timer > 0.0

	# Smooth hit flash / phantom glow tint (no harsh 1-frame strobe flicker!)
	if p.hit_flash_timer > 0.0:
		var fk := clampf(p.hit_flash_timer / 0.22, 0.0, 1.0) * 0.65
		_body_mat.albedo_color = _base_body_col.lerp(Color.WHITE, fk)
		_head_mat.albedo_color = _base_head_col.lerp(Color(1.0, 0.88, 0.88), fk)
	elif p.phantom_timer > 0.0:
		_body_mat.albedo_color = _base_body_col.lerp(Color(0.68, 0.48, 1.0), 0.50)
		_head_mat.albedo_color = _base_head_col.lerp(Color(0.45, 0.96, 1.0), 0.42)
	else:
		_body_mat.albedo_color = _base_body_col
		_head_mat.albedo_color = _base_head_col

	if ragdoll:
		# Hilarious active ragdoll tumble!
		body_pivot.rotation.x += dt * 11.5
		body_pivot.rotation.z += dt * 6.5
		body_pivot.position.y = 0.52 + absf(sin(_anim_t * 12.0)) * 0.14
		arm_l.rotation.x = -1.6
		arm_r.rotation.x = 1.4
		leg_l.rotation.x = 1.2
		leg_r.rotation.x = -1.1
		return

	# Smoothly recover orientation out of ragdoll
	body_pivot.rotation.x = lerp_angle(body_pivot.rotation.x, 0.0, clampf(14.0 * dt, 0.0, 1.0))
	body_pivot.rotation.z = lerp_angle(body_pivot.rotation.z, 0.0, clampf(14.0 * dt, 0.0, 1.0))

	if sliding:
		body_pivot.rotation.x = -0.68
		body_pivot.position.y = -0.14
		leg_l.rotation.x = -1.1
		leg_r.rotation.x = -0.9
		arm_l.rotation.x = 0.6
		arm_r.rotation.x = 0.6
	elif not p.grounded:
		body_pivot.position.y = 0.0
		var air_tilt := clampf(-p.vel.y * 0.025, -0.25, 0.30)
		body_pivot.rotation.x = lerp_angle(body_pivot.rotation.x, air_tilt, 10.0 * dt)
		arm_l.rotation.x = -1.35
		arm_r.rotation.x = -1.35
		leg_l.rotation.x = 0.45
		leg_r.rotation.x = -0.45
	elif horiz_speed > 0.6:
		var freq := clampf(horiz_speed * 1.45, 5.0, 14.0)
		var swing := sin(_anim_t * freq)
		var anim_a := 1.0 - exp(-16.0 * cdt)
		body_pivot.position.y = lerpf(body_pivot.position.y, absf(swing) * 0.11, anim_a)
		body_pivot.rotation.x = lerp_angle(body_pivot.rotation.x, clampf(horiz_speed * 0.028, 0.0, 0.28), anim_a)
		leg_l.rotation.x = lerp_angle(leg_l.rotation.x, swing * 0.85, anim_a)
		leg_r.rotation.x = lerp_angle(leg_r.rotation.x, -swing * 0.85, anim_a)
		arm_l.rotation.x = lerp_angle(arm_l.rotation.x, -swing * 0.72, anim_a)
		arm_r.rotation.x = lerp_angle(arm_r.rotation.x, swing * 0.72, anim_a)
	else:
		# Idle happy bounce
		body_pivot.position.y = sin(_anim_t * 3.6) * 0.035
		leg_l.rotation.x = lerp(leg_l.rotation.x, 0.0, 10.0 * dt)
		leg_r.rotation.x = lerp(leg_r.rotation.x, 0.0, 10.0 * dt)
		arm_l.rotation.x = sin(_anim_t * 2.8) * 0.10
		arm_r.rotation.x = -sin(_anim_t * 2.8) * 0.10

	# Squash & stretch on landing
	if p.land_timer > 0.0:
		body_pivot.scale = Vector3(1.18, 0.82, 1.18)
	else:
		body_pivot.scale = body_pivot.scale.lerp(Vector3.ONE, clampf(12.0 * dt, 0.0, 1.0))

	# Punch / Throw arm pose override
	if p.attack_anim_timer > 0.0:
		arm_r.rotation.x = -1.55
		arm_r.position.z = 0.28
		torso_mesh.rotation.y = 0.35
	elif p.throw_anim_timer > 0.0:
		arm_l.rotation.x = -1.9
		arm_r.rotation.x = -1.9
		arm_r.position.z = 0.0
		torso_mesh.rotation.y = 0.0
	else:
		arm_r.position.z = 0.0
		torso_mesh.rotation.y = 0.0

func play_victory_dance(dt: float) -> void:
	_anim_t += dt
	body_pivot.rotation = Vector3.ZERO
	body_pivot.position.y = absf(sin(_anim_t * 6.5)) * 0.28
	arm_l.rotation.x = -2.2 + sin(_anim_t * 9.0) * 0.3
	arm_r.rotation.x = -2.2 - sin(_anim_t * 9.0) * 0.3
	leg_l.rotation.x = sin(_anim_t * 6.5) * 0.35
	leg_r.rotation.x = -sin(_anim_t * 6.5) * 0.35
