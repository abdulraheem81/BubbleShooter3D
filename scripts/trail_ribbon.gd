class_name TrailRibbon
extends MeshInstance3D
## Smooth tapered ribbon that follows its parent in world space.

const SH_RIBBON := preload("res://shaders/ribbon.gdshader")
static var _mat: ShaderMaterial = null

var color: Color = Color.WHITE
var width: float = 0.7
var lifetime: float = 0.18
var emitting: bool = true
var _points: Array[Vector3] = []
var _times: Array[float] = []
var _clock: float = 0.0
var _imesh: ImmediateMesh

func _ready() -> void:
	top_level = true
	global_transform = Transform3D.IDENTITY
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if _mat == null:
		_mat = ShaderMaterial.new()
		_mat.shader = SH_RIBBON
	material_override = _mat
	_imesh = ImmediateMesh.new()
	mesh = _imesh

func stop() -> void:
	emitting = false

func _process(delta: float) -> void:
	_clock += delta
	if emitting and get_parent() is Node3D:
		var p := (get_parent() as Node3D).global_position + Vector3(0, 0, -0.05)
		if _points.is_empty() or _points[0].distance_to(p) > 0.02:
			_points.push_front(p)
			_times.push_front(_clock)
	while not _times.is_empty() and _clock - _times[_times.size() - 1] > lifetime:
		_points.pop_back()
		_times.pop_back()
	_imesh.clear_surfaces()
	if _points.size() < 2:
		if not emitting:
			queue_free()
		return
	_imesh.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var n := _points.size()
	for i in range(n):
		var a := _points[maxi(i - 1, 0)]
		var b := _points[mini(i + 1, n - 1)]
		var tangent := (a - b)
		tangent.z = 0.0
		if tangent.length() < 0.0001:
			tangent = Vector3.UP
		var side := Vector3(-tangent.y, tangent.x, 0.0).normalized()
		var u := float(i) / float(n - 1)
		var w := width * (1.0 - u * 0.85)
		_imesh.surface_set_color(color)
		_imesh.surface_set_uv(Vector2(u, 0.0))
		_imesh.surface_add_vertex(_points[i] + side * w * 0.5)
		_imesh.surface_set_color(color)
		_imesh.surface_set_uv(Vector2(u, 1.0))
		_imesh.surface_add_vertex(_points[i] - side * w * 0.5)
	_imesh.surface_end()
