class_name Bubble3D
extends Node3D

const SH_BUBBLE := preload("res://shaders/bubble.gdshader")

const COLORS := [
	Color(1.0, 0.22, 0.36),   # 0: Ruby Red
	Color(0.18, 0.72, 1.0),   # 1: Cyan Blue
	Color(0.22, 0.95, 0.48),  # 2: Emerald Green
	Color(1.0, 0.80, 0.16),   # 3: Solar Gold
	Color(0.72, 0.30, 1.0),   # 4: Neon Violet
	Color(1.0, 0.48, 0.12),   # 5: Tangerine
]

static var _shared_mesh: SphereMesh = null
static var _shared_mat: ShaderMaterial = null

var color_index: int = 0
var grid_row: int = -1
var grid_col: int = -1
var is_falling: bool = false
var is_popping: bool = false
var fall_velocity: Vector3 = Vector3.ZERO

var _mesh_instance: MeshInstance3D
var _seed: float = 0.0
var _display_color: Color = Color.WHITE
var _flash: float = 0.0
var _squash: Vector3 = Vector3.ONE
var _wobble: Vector3 = Vector3.ZERO
var _wobble_vel: Vector3 = Vector3.ZERO
var _bob_offset: float = 0.0
var _spin: Vector3 = Vector3.ZERO

static func _ensure_shared() -> void:
	if _shared_mesh != null:
		return
	_shared_mesh = SphereMesh.new()
	_shared_mesh.radius = 0.46
	_shared_mesh.height = 0.92
	_shared_mesh.radial_segments = 40
	_shared_mesh.rings = 20
	_shared_mat = ShaderMaterial.new()
	_shared_mat.shader = SH_BUBBLE

func _ready() -> void:
	_bob_offset = randf() * TAU
	_seed = randf()
	_build_visual()

func _build_visual() -> void:
	_ensure_shared()
	_mesh_instance = MeshInstance3D.new()
	_mesh_instance.mesh = _shared_mesh
	_mesh_instance.material_override = _shared_mat
	add_child(_mesh_instance)
	_display_color = get_color_value(color_index)
	_mesh_instance.set_instance_shader_parameter("seed", _seed)
	_apply_color()
	_apply_flash()

func _apply_color() -> void:
	if _mesh_instance:
		_mesh_instance.set_instance_shader_parameter("base_color", _display_color)

func _apply_flash() -> void:
	if _mesh_instance:
		_mesh_instance.set_instance_shader_parameter("flash", _flash)

func _set_display_color(c: Color) -> void:
	_display_color = c
	_apply_color()

func set_color_index(idx: int) -> void:
	color_index = idx
	if not _mesh_instance:
		return
	var tw := create_tween()
	tw.tween_method(_set_display_color, _display_color, get_color_value(idx), 0.14)
	flash(0.5)
	_squash = Vector3(0.8, 1.2, 1.0)
	var tw2 := create_tween()
	tw2.tween_property(self, "_squash", Vector3.ONE, 0.35).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

static func get_color_value(idx: int) -> Color:
	return COLORS[clampi(idx, 0, COLORS.size() - 1)]

func _set_flash(v: float) -> void:
	_flash = v
	_apply_flash()

func flash(amount: float) -> void:
	_flash = maxf(_flash, amount)
	_apply_flash()

func _process(delta: float) -> void:
	if _flash > 0.0:
		_flash = maxf(_flash - delta * 3.2, 0.0)
		_apply_flash()

	if is_falling:
		fall_velocity.y -= 24.0 * delta
		position += fall_velocity * delta
		rotation += _spin * delta
		if position.y < -6.9:
			PopEffect.burst(get_parent(), position, get_color_value(color_index), 0.55)
			queue_free()
		return

	# Visual-only spring wobble (gameplay position untouched)
	_wobble_vel += (-_wobble * 190.0 - _wobble_vel * 13.0) * delta
	_wobble += _wobble_vel * delta
	var t := Time.get_ticks_msec() * 0.002 + _bob_offset
	_mesh_instance.position = _wobble
	_mesh_instance.scale = _squash * (1.0 + sin(t) * 0.015)

func impact(dir: Vector3, strength: float) -> void:
	_wobble_vel += dir * strength * 10.0

func land(dir: Vector3) -> void:
	flash(0.8)
	impact(dir, 0.12)
	_squash = Vector3(1.22, 0.8, 1.1)
	var tw := create_tween()
	tw.tween_property(self, "_squash", Vector3.ONE, 0.45).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func appear(delay: float = 0.0) -> void:
	scale = Vector3.ONE * 0.01
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_callback(func(): flash(0.6))
	tw.tween_property(self, "scale", Vector3.ONE, 0.38).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func start_fall() -> void:
	if is_falling or is_popping:
		return
	is_falling = true
	flash(0.7)
	fall_velocity = Vector3(randf_range(-2.5, 2.5), randf_range(2.0, 5.0), randf_range(0.0, 2.0))
	_spin = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))

func pop_animate(delay: float = 0.0, power: float = 1.0) -> void:
	is_popping = true
	var tw := create_tween()
	if delay > 0.0:
		tw.tween_interval(delay)
	tw.tween_method(_set_flash, 0.0, 0.45, 0.05)
	tw.parallel().tween_property(self, "scale", Vector3.ONE * 1.22, 0.05)
	tw.tween_callback(func(): PopEffect.burst(get_parent(), position, get_color_value(color_index), power))
	tw.tween_property(self, "scale", Vector3.ONE * 0.01, 0.06)
	tw.tween_callback(queue_free)
