class_name VfxPool
extends Node3D
## Lightweight pooled 3D VFX bursts optimized for mobile GL Compatibility renderer.

var _pool: Array[MeshInstance3D] = []
var _active: Array = [] # [{ node, vel, life, max_life, grow }]

func _ready() -> void:
	var sp := SphereMesh.new()
	sp.radius = 0.28
	sp.height = 0.56
	sp.radial_segments = 8
	sp.rings = 4
	for i in range(64):
		var m := MeshInstance3D.new()
		m.mesh = sp
		var mat := StandardMaterial3D.new()
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.material_override = mat
		m.visible = false
		add_child(m)
		_pool.append(m)

func burst(pos: Vector3, col: Color, count: int = 8, speed: float = 7.5, life: float = 0.48, scale_start: float = 0.9, grow: float = 1.8) -> void:
	var q := int(SaveSystem.data.get("effects_quality", 1))
	var eff_count := maxi(2, int(round(count * (0.5 if q == 0 else (1.0 if q == 1 else 1.35)))))
	for i in range(eff_count):
		var m := _take()
		if not m:
			return
		var mat: StandardMaterial3D = m.material_override
		mat.albedo_color = col
		m.global_position = pos
		m.scale = Vector3.ONE * scale_start
		m.visible = true
		var dir := Vector3(randf_range(-1, 1), randf_range(0.15, 1.2), randf_range(-1, 1)).normalized()
		_active.append({
			"node": m,
			"vel": dir * randf_range(speed * 0.45, speed),
			"life": life * randf_range(0.75, 1.15),
			"max_life": life,
			"grow": grow,
			"col": col,
		})

func explosion(pos: Vector3, col: Color = Color(1.0, 0.56, 0.14)) -> void:
	burst(pos, col, 14, 12.5, 0.55, 1.3, 3.2)
	burst(pos + Vector3(0, 0.3, 0), Color(1.0, 0.92, 0.42), 8, 8.0, 0.38, 1.5, 3.8)

func freeze_blast(pos: Vector3) -> void:
	burst(pos, Color(0.45, 0.92, 1.0), 14, 10.5, 0.65, 1.1, 2.4)

func hit_sparks(pos: Vector3) -> void:
	burst(pos, Color(1.0, 0.92, 0.28), 6, 7.2, 0.28, 0.55, 0.4)

func dust(pos: Vector3) -> void:
	burst(pos, Color(0.95, 0.94, 0.88, 0.72), 4, 3.4, 0.32, 0.6, 1.4)

func _take() -> MeshInstance3D:
	if _pool.is_empty():
		return null
	return _pool.pop_back()

func _process(dt: float) -> void:
	var i := _active.size() - 1
	while i >= 0:
		var a: Dictionary = _active[i]
		a["life"] = float(a["life"]) - dt
		var m: MeshInstance3D = a["node"]
		if float(a["life"]) <= 0.0:
			m.visible = false
			_pool.append(m)
			_active.remove_at(i)
		else:
			var vel: Vector3 = a["vel"]
			vel.y -= 9.5 * dt
			a["vel"] = vel
			m.global_position += vel * dt
			var k := float(a["life"]) / float(a["max_life"])
			var mat: StandardMaterial3D = m.material_override
			var c: Color = a["col"]
			mat.albedo_color = Color(c.r, c.g, c.b, clampf(k * c.a, 0.0, 1.0))
			var s := maxf(0.1, (1.0 + (1.0 - k) * float(a["grow"])) * (0.4 + 0.6 * k))
			m.scale = Vector3.ONE * s
		i -= 1
