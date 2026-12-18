extends Node3D

@onready var cube: RigidBody3D = $Cube
@onready var camera: Camera3D = $Camera3D
@onready var joy_base: Panel = $UI/JoyBase
@onready var joy_knob: Panel = $UI/JoyBase/JoyKnob
@onready var btn_jump: Button = $UI/BtnJump
@onready var sprint_label: Label = $UI/SprintLabel

var walk_force := 18.0
var sprint_force := 38.0
var jump_impulse := 7.5

# عتبة الجري: شد قريب من الحافة القصوى + اتجاه واضح للأعلى
var sprint_pull_threshold := 0.86
var sprint_up_dot := 0.65

var joy_touch_index := -1
var joy_radius := 72.0
var joy_output := Vector2.ZERO
var knob_home := Vector2(72.0, 72.0)

# كاميرا أقرب للمكعب مع تتبع من الأعلى قليلًا
var cam_yaw := 0.0
var cam_pitch := -0.34
var cam_distance := 7.2
var cam_height_offset := 2.2
var cam_follow_speed := 9.0
var look_sensitivity := 0.0055

var camera_touch_index := -1
var last_camera_pos := Vector2.ZERO

var base_style_normal: StyleBoxFlat
var base_style_sprint: StyleBoxFlat

func _ready() -> void:
	btn_jump.pressed.connect(_jump_cube)
	joy_knob.position = knob_home

	var existing := joy_base.get_theme_stylebox("panel")
	if existing is StyleBoxFlat:
		base_style_normal = existing.duplicate()
		base_style_sprint = existing.duplicate()
		base_style_sprint.border_color = Color(1.0, 0.82, 0.12, 1.0)
		base_style_sprint.border_width_left = 6
		base_style_sprint.border_width_top = 6
		base_style_sprint.border_width_right = 6
		base_style_sprint.border_width_bottom = 6

func _input(event: InputEvent) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			if joy_touch_index == -1 and touch.position.x < vp_size.x * 0.50:
				joy_touch_index = touch.index
				_update_joystick(touch.position)
				return

			var on_jump_btn := btn_jump.get_global_rect().grow(24.0).has_point(touch.position)
			if camera_touch_index == -1 and touch.position.x >= vp_size.x * 0.50 and not on_jump_btn:
				camera_touch_index = touch.index
				last_camera_pos = touch.position
		else:
			if touch.index == joy_touch_index:
				_release_joystick()
			if touch.index == camera_touch_index:
				camera_touch_index = -1

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == joy_touch_index:
			_update_joystick(drag.position)
		elif drag.index == camera_touch_index:
			var delta := drag.position - last_camera_pos
			last_camera_pos = drag.position
			cam_yaw -= delta.x * look_sensitivity
			cam_pitch = clampf(cam_pitch - delta.y * look_sensitivity, -1.10, 0.25)

func _update_joystick(touch_pos: Vector2) -> void:
	var base_center := joy_base.global_position + (joy_base.size * 0.5)
	var delta := touch_pos - base_center
	var dist := delta.length()
	var clamped_dist := minf(dist, joy_radius)
	var dir := delta.normalized() if dist > 0.001 else Vector2.ZERO

	var offset := dir * clamped_dist
	joy_knob.position = knob_home + offset
	joy_output = (offset / joy_radius).limit_length(1.0)
	_update_sprint_visual()

func _release_joystick() -> void:
	joy_touch_index = -1
	joy_output = Vector2.ZERO
	joy_knob.position = knob_home
	sprint_label.text = ""
	if base_style_normal != null:
		joy_base.add_theme_stylebox_override("panel", base_style_normal)

func _is_sprinting() -> bool:
	if joy_output.length() < sprint_pull_threshold:
		return false
	var up_alignment := -joy_output.normalized().y
	return up_alignment >= sprint_up_dot

func _update_sprint_visual() -> void:
	var sprinting := _is_sprinting()
	sprint_label.text = "جري" if sprinting else ""
	if sprinting and base_style_sprint != null:
		joy_base.add_theme_stylebox_override("panel", base_style_sprint)
	elif base_style_normal != null:
		joy_base.add_theme_stylebox_override("panel", base_style_normal)

func _physics_process(delta: float) -> void:
	if joy_output.length() > 0.12:
		var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)).normalized()
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw)).normalized()
		var move_dir := (right * joy_output.x + forward * (-joy_output.y)).normalized()

		var force := sprint_force if _is_sprinting() else walk_force
		cube.apply_central_force(move_dir * force * clampf(joy_output.length(), 0.2, 1.0))

	_update_camera(delta)

func _update_camera(delta: float) -> void:
	var target := cube.global_position + Vector3(0.0, 0.9, 0.0)
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch) * cam_distance,
		-sin(cam_pitch) * cam_distance + cam_height_offset,
		cos(cam_yaw) * cos(cam_pitch) * cam_distance
	)
	var desired_pos := target + offset
	camera.global_position = camera.global_position.lerp(desired_pos, clampf(cam_follow_speed * delta, 0.0, 1.0))
	camera.look_at(target, Vector3.UP)

func _jump_cube() -> void:
	if abs(cube.linear_velocity.y) < 0.35:
		cube.apply_central_impulse(Vector3.UP * jump_impulse)
