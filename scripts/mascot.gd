class_name Mascot
extends Node3D
## "Pip", an original kawaii mascot who cheers you on.
## Idles (breathes, blinks, watches your aim), smiles and hops when you pop
## bubbles, giggles and spins on combos, gets worried near the danger line,
## cheers on a stage clear and is sad on game over.

const SH_MASCOT := preload("res://shaders/mascot.gdshader")
const SH_NEON := preload("res://shaders/neon.gdshader")
const BODY_R := 0.5

var font: Font = null
var danger: float = 0.0

var _root: Node3D          # squash/hop pivot at the feet
var _face_mat: ShaderMaterial
var _skin_mat: ShaderMaterial
var _ears: Array[Node3D] = []
var _arms: Array[Node3D] = []
var _tip: MeshInstance3D

# Expression (current values ease toward targets every frame)
var _happy := 0.0
var _smile := 0.35
var _mouth := 0.0
var _blush := 0.3
var _worry := 0.0
var _eye_open := 1.0
var _flash := 0.0
var _look := Vector2.ZERO
var _look_target := Vector2.ZERO
var _react_time := 0.0
var _react := {}           # target overrides while reacting
var _sad := false
var _blink_timer := 2.5
var _blink := 0.0
var _hop := 0.0
var _squash := Vector3.ONE
var _arm_wave := 0.0
var _t := 0.0

func _ready() -> void:
	_build()

func _build() -> void:
	var chrome := StandardMaterial3D.new()
	chrome.albedo_color = Color(0.1, 0.11, 0.16)
	chrome.metallic = 1.0
	chrome.roughness = 0.2
	var ped := CylinderMesh.new()
	ped.top_radius = 0.48
	ped.bottom_radius = 0.62
	ped.height = 0.25
	ped.radial_segments = 6
	ped.rings = 1
	var ped_mi := MeshInstance3D.new()
	ped_mi.mesh = ped
	ped_mi.material_override = chrome
	ped_mi.position = Vector3(0, -0.125, -0.15)
	add_child(ped_mi)

	_face_mat = ShaderMaterial.new()
	_face_mat.shader = SH_MASCOT
	_skin_mat = ShaderMaterial.new()
	_skin_mat.shader = SH_MASCOT
	_skin_mat.set_shader_parameter("draw_face", false)

	_root = Node3D.new()
	_root.scale = Vector3.ONE
	add_child(_root)
	scale = Vector3.ONE * 1.15

	var body := SphereMesh.new()
	body.radius = BODY_R
	body.height = BODY_R * 1.84
	body.radial_segments = 48
	body.rings = 24
	_add_mesh(body, _face_mat, Vector3(0, BODY_R * 0.92, 0), _root)

	# Bunny ears (with a pink inner patch)
	var inner_mat := StandardMaterial3D.new()
	inner_mat.albedo_color = Color(0.85, 0.42, 0.58)
	inner_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	for s in [-1.0, 1.0]:
		var pivot := Node3D.new()
		pivot.position = Vector3(s * 0.2, BODY_R * 1.7, -0.02)
		pivot.rotation.z = -s * 0.32
		_root.add_child(pivot)
		var ear := CapsuleMesh.new()
		ear.radius = 0.1
		ear.height = 0.46
		_add_mesh(ear, _skin_mat, Vector3(0, 0.2, 0), pivot)
		var inner := CapsuleMesh.new()
		inner.radius = 0.05
		inner.height = 0.3
		var im := _add_mesh(inner, inner_mat, Vector3(0, 0.21, 0.065), pivot)
		im.scale = Vector3(1, 1, 0.4)
		_ears.append(pivot)

	# Little arms and feet
	var nub := SphereMesh.new()
	nub.radius = 0.1
	nub.height = 0.2
	for s in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(s * 0.44, BODY_R * 0.8, 0.05)
		_root.add_child(arm)
		_add_mesh(nub, _skin_mat, Vector3(s * 0.07, -0.06, 0), arm)
		_arms.append(arm)
	var foot := SphereMesh.new()
	foot.radius = 0.13
	foot.height = 0.13
	for s in [-1.0, 1.0]:
		_add_mesh(foot, _skin_mat, Vector3(s * 0.2, 0.04, 0.2), _root)

	# Antenna with a glowing tip that takes the colour of your last pop
	var stalk := CylinderMesh.new()
	stalk.top_radius = 0.015
	stalk.bottom_radius = 0.02
	stalk.height = 0.22
	_add_mesh(stalk, _skin_mat, Vector3(0, BODY_R * 1.84 + 0.08, 0), _root)
	var tip := SphereMesh.new()
	tip.radius = 0.07
	tip.height = 0.14
	var tip_mat := ShaderMaterial.new()
	tip_mat.shader = SH_NEON
	_tip = _add_mesh(tip, tip_mat, Vector3(0, BODY_R * 1.84 + 0.22, 0), _root)
	_tip.set_instance_shader_parameter("neon_color", Color(1.0, 0.6, 0.85))
	_tip.set_instance_shader_parameter("neon_energy", 2.5)

func _add_mesh(mesh: Mesh, mat: Material, pos: Vector3, parent: Node) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

# ---------------------------------------------------------------- reactions

func reset() -> void:
	_sad = false
	_react_time = 0.0
	_react = {}
	rotation.y = 0.0

func look_at_world(target: Vector3) -> void:
	var d := target - (global_position + Vector3(0, BODY_R, 0))
	_look_target = Vector2(clampf(d.x / 4.0, -1.0, 1.0), clampf(d.y / 4.0, -1.0, 1.0))

func react_pop(popped: int, combo: int, col: Color) -> void:
	if _sad:
		return
	_tip.set_instance_shader_parameter("neon_color", col)
	_react = {"happy": 1.0, "smile": 1.0, "mouth": clampf(0.35 + combo * 0.25, 0.0, 1.0), "blush": 1.0, "worry": 0.0}
	_react_time = 1.1 + combo * 0.2
	_flash = 0.35
	_do_hop(0.28 + minf(combo, 4) * 0.06)
	_arm_wave = 1.0
	if combo >= 3:
		var tw := create_tween()
		tw.tween_property(self, "rotation:y", TAU, 0.45).from(0.0).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_spawn_hearts(clampi(1 + combo + popped / 6, 1, 5), col)
	get_tree().create_timer(0.07).timeout.connect(func(): AudioManager.play_happy(combo))

func react_drop(count: int) -> void:
	if _sad or count <= 0:
		return
	_react["mouth"] = 1.0
	_react_time = maxf(_react_time, 1.4)
	_spawn_hearts(mini(1 + count / 3, 4), Color(0.5, 1.0, 0.85), "✦")

func react_miss() -> void:
	if _sad or _react_time > 0.0:
		return
	_react = {"happy": 0.0, "smile": 0.05, "mouth": 0.0, "blush": 0.2}
	_react_time = 0.6

func react_win() -> void:
	_sad = false
	_react = {"happy": 1.0, "smile": 1.0, "mouth": 1.0, "blush": 1.0, "worry": 0.0}
	_react_time = 4.0
	_arm_wave = 3.0
	AudioManager.play_cheer()
	for i in range(3):
		get_tree().create_timer(i * 0.42).timeout.connect(func():
			_do_hop(0.42)
			_spawn_hearts(3, Color(1.0, 0.5, 0.75))
		)

func react_lose() -> void:
	_sad = true
	_react = {}
	_react_time = 0.0
	AudioManager.play_sad()
	_squash = Vector3(1.12, 0.86, 1.12)

func _do_hop(height: float) -> void:
	var tw := create_tween()
	tw.tween_property(self, "_squash", Vector3(1.18, 0.8, 1.18), 0.06)
	tw.tween_property(self, "_squash", Vector3(0.88, 1.15, 0.88), 0.08)
	tw.parallel().tween_property(self, "_hop", height, 0.18).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(self, "_hop", 0.0, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(self, "_squash", Vector3.ONE, 0.16)
	tw.tween_property(self, "_squash", Vector3(1.15, 0.85, 1.15), 0.05)
	tw.tween_property(self, "_squash", Vector3.ONE, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

func _spawn_hearts(n: int, col: Color, glyph: String = "♥") -> void:
	for i in range(n):
		var lbl := Label3D.new()
		lbl.text = glyph
		if font:
			lbl.font = font
		lbl.font_size = 72
		lbl.pixel_size = 0.004
		var heart_col := Color(1.0, 0.45, 0.7) if i % 2 == 0 else col.lightened(0.25)
		lbl.modulate = heart_col
		lbl.outline_modulate = Color(1, 1, 1, 0.9)
		lbl.outline_size = 10
		lbl.no_depth_test = true
		lbl.position = Vector3(randf_range(-0.3, 0.3), BODY_R * 1.6, 0.6)
		lbl.scale = Vector3.ONE * 0.2
		add_child(lbl)
		var end := lbl.position + Vector3(randf_range(-0.7, 0.7), randf_range(0.8, 1.3), 0)
		var tw := lbl.create_tween()
		tw.tween_interval(i * 0.08)
		tw.tween_property(lbl, "scale", Vector3.ONE * randf_range(0.9, 1.3), 0.15).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "position", end, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.4).set_delay(0.5)
		tw.parallel().tween_property(lbl, "outline_modulate:a", 0.0, 0.4).set_delay(0.5)
		tw.tween_callback(lbl.queue_free)

# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	_t += delta
	var k := 1.0 - exp(-delta * 12.0)

	# Idle mood depends on danger; reactions override it for a moment
	var t_happy := 0.0
	var t_smile := lerpf(0.4, -0.35, danger)
	var t_mouth := 0.2 * smoothstep(0.6, 1.0, danger)
	var t_blush := 0.3
	var t_worry := danger
	if _react_time > 0.0:
		_react_time -= delta
		t_happy = _react.get("happy", t_happy)
		t_smile = _react.get("smile", t_smile)
		t_mouth = _react.get("mouth", t_mouth)
		t_blush = _react.get("blush", t_blush)
		t_worry = _react.get("worry", t_worry)
	if _sad:
		t_happy = 0.0
		t_smile = -0.9
		t_mouth = 0.0
		t_blush = 0.15
		t_worry = 1.0
	_happy = lerpf(_happy, t_happy, k)
	_smile = lerpf(_smile, t_smile, k)
	_mouth = lerpf(_mouth, t_mouth, k)
	_blush = lerpf(_blush, t_blush, k)
	_worry = lerpf(_worry, t_worry, k)
	_flash = move_toward(_flash, 0.0, delta * 1.5)
	_look = _look.lerp(_look_target, 1.0 - exp(-delta * 6.0))

	# Blinking (not while making happy ^ ^ eyes)
	_blink_timer -= delta
	if _blink_timer <= 0.0:
		_blink = 0.14
		_blink_timer = randf_range(2.0, 4.5)
	_blink = maxf(_blink - delta, 0.0)
	var t_open := 0.0 if _blink > 0.0 else (0.55 if _sad else 1.0)
	_eye_open = lerpf(_eye_open, t_open, 1.0 - exp(-delta * 30.0))

	_face_mat.set_shader_parameter("happy", _happy)
	_face_mat.set_shader_parameter("smile", _smile)
	_face_mat.set_shader_parameter("mouth_open", _mouth)
	_face_mat.set_shader_parameter("blush", _blush)
	_face_mat.set_shader_parameter("worry", _worry)
	_face_mat.set_shader_parameter("eye_open", _eye_open)
	_face_mat.set_shader_parameter("look", _look)
	_face_mat.set_shader_parameter("flash", _flash)
	_skin_mat.set_shader_parameter("flash", _flash)

	# Body: breathing, nervous shiver near danger, droop when sad
	var breathe := sin(_t * 2.4) * 0.025
	var shiver := sin(_t * 47.0) * 0.012 * smoothstep(0.5, 1.0, danger)
	_root.position = Vector3(shiver, _hop, 0)
	_root.scale = _squash * Vector3(1.0 - breathe * 0.5, 1.0 + breathe, 1.0 - breathe * 0.5)
	_root.rotation.z = lerpf(_root.rotation.z, (-_look.x * 0.08) + (0.12 if _sad else 0.0), 1.0 - exp(-delta * 4.0))

	# Ears flop, perk up when happy; arms wave when cheering
	for i in range(_ears.size()):
		var s := -1.0 if i == 0 else 1.0
		var perk := lerpf(0.32, 0.12, _happy)
		if _sad:
			perk = 0.9
		_ears[i].rotation.z = -s * (perk + sin(_t * 3.0 + i) * 0.05)
	_arm_wave = maxf(_arm_wave - delta, 0.0)
	for i in range(_arms.size()):
		var s := -1.0 if i == 0 else 1.0
		var wave := 0.0
		if _arm_wave > 0.0:
			wave = (1.2 + sin(_t * 22.0 + i * PI) * 0.4) * minf(_arm_wave * 2.0, 1.0)
		_arms[i].rotation.z = s * (0.15 + wave)
