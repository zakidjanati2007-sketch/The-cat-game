extends Node3D

@onready var cube: RigidBody3D = $Cube
@onready var camera: Camera3D = $Camera3D
@onready var ui: CanvasLayer = $UI
@onready var btn_jump: Button = $UI/BtnJump
@onready var sprint_label: Label = $UI/SprintLabel

var joystick: VirtualJoystick

var walk_force := 18.0
var sprint_force := 36.0
var jump_impulse := 7.5
var sprint_threshold := 0.88
var forward_cone_dot := 0.55

# إعدادات الكاميرا والمتابعة
var cam_yaw := 0.0
var cam_pitch := -0.38
var cam_distance := 11.5
var cam_height_offset := 3.2
var cam_follow_speed := 8.0
var look_sensitivity := 0.0055

var camera_touch_index := -1
var last_camera_pos := Vector2.ZERO

func _ready() -> void:
	btn_jump.pressed.connect(_jump_cube)

	joystick = VirtualJoystick.new()
	joystick.name = "Joystick"
	ui.add_child(joystick)
	ui.move_child(joystick, 0)

func _unhandled_input(event: InputEvent) -> void:
	var vp_size := get_viewport().get_visible_rect().size
	if vp_size.x <= 0.0:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			# الجزء الأيمن فقط، وتجنب منطقة زر القفز الدائري
			var in_right_half := touch.position.x >= vp_size.x * 0.52
			var on_jump_btn := btn_jump.get_global_rect().grow(16.0).has_point(touch.position)
			if camera_touch_index == -1 and in_right_half and not on_jump_btn:
				camera_touch_index = touch.index
				last_camera_pos = touch.position
		elif touch.index == camera_touch_index:
			camera_touch_index = -1

	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		if drag.index == camera_touch_index:
			var delta := drag.position - last_camera_pos
			last_camera_pos = drag.position
			cam_yaw -= delta.x * look_sensitivity
			cam_pitch = clampf(cam_pitch - delta.y * look_sensitivity, -1.15, 0.25)

func _physics_process(delta: float) -> void:
	var vec := joystick.output
	if vec.length() > 0.05:
		# تحويل اتجاه العصا إلى محور الكاميرا الأفقي
		var forward := Vector3(-sin(cam_yaw), 0.0, -cos(cam_yaw)).normalized()
		var right := Vector3(cos(cam_yaw), 0.0, -sin(cam_yaw)).normalized()
		var move_dir := (right * vec.x + forward * (-vec.y)).normalized()

		var is_sprinting := _is_sprint_gesture(vec)
		var force := sprint_force if is_sprinting else walk_force
		cube.apply_central_force(move_dir * force * clampf(vec.length(), 0.2, 1.0))
		sprint_label.text = "ركض" if is_sprinting else ""
	else:
		sprint_label.text = ""

	_update_camera(delta)

func _update_camera(delta: float) -> void:
	var target := cube.global_position + Vector3(0.0, 1.0, 0.0)
	var offset := Vector3(
		sin(cam_yaw) * cos(cam_pitch) * cam_distance,
		-sin(cam_pitch) * cam_distance + cam_height_offset,
		cos(cam_yaw) * cos(cam_pitch) * cam_distance
	)
	var desired_pos := target + offset
	camera.global_position = camera.global_position.lerp(desired_pos, clampf(cam_follow_speed * delta, 0.0, 1.0))
	camera.look_at(target, Vector3.UP)

func _is_sprint_gesture(vec: Vector2) -> bool:
	var forward_alignment := -vec.normalized().y
	return vec.length() >= sprint_threshold and forward_alignment >= forward_cone_dot

func _jump_cube() -> void:
	if abs(cube.linear_velocity.y) < 0.35:
		cube.apply_central_impulse(Vector3.UP * jump_impulse)


class VirtualJoystick extends Control:
	var base_radius := 92.0
	var knob_radius := 38.0
	var deadzone := 0.12

	var origin := Vector2.ZERO
	var knob_offset := Vector2.ZERO
	var touch_index := -1
	var output := Vector2.ZERO

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_reset_origin()

	func _notification(what: int) -> void:
		if what == NOTIFICATION_RESIZED:
			_reset_origin()

	func _reset_origin() -> void:
		if size.x > 0.0 and size.y > 0.0:
			origin = Vector2(185.0, size.y - 185.0)
			queue_redraw()

	func _input(event: InputEvent) -> void:
		if event is InputEventScreenTouch:
			var touch := event as InputEventScreenTouch
			if touch.pressed:
				if touch_index == -1 and touch.position.x < size.x * 0.50:
					touch_index = touch.index
					origin = Vector2(
						clampf(touch.position.x, base_radius + 20.0, size.x * 0.45),
						clampf(touch.position.y, base_radius + 80.0, size.y - base_radius - 20.0)
					)
					_update_knob(touch.position)
			elif touch.index == touch_index:
				_release()
		elif event is InputEventScreenDrag:
			var drag := event as InputEventScreenDrag
			if drag.index == touch_index:
				_update_knob(drag.position)

	func _update_knob(pos: Vector2) -> void:
		var delta := pos - origin
		var dist := delta.length()
		var clamped_dist := minf(dist, base_radius)
		knob_offset = delta.normalized() * clamped_dist if dist > 0.001 else Vector2.ZERO

		var norm := clamped_dist / base_radius
		if norm < deadzone:
			output = Vector2.ZERO
		else:
			var scaled := (norm - deadzone) / (1.0 - deadzone)
			output = (delta.normalized() * scaled).limit_length(1.0)
		queue_redraw()

	func _release() -> void:
		touch_index = -1
		knob_offset = Vector2.ZERO
		output = Vector2.ZERO
		queue_redraw()

	func _draw() -> void:
		if origin == Vector2.ZERO:
			return
		var is_sprint_zone := output.length() >= 0.88 and (-output.normalized().y) >= 0.55
		var ring_color := Color(1.0, 0.78, 0.15, 0.85) if is_sprint_zone else Color(1.0, 1.0, 1.0, 0.35)

		draw_circle(origin, base_radius, Color(0.08, 0.1, 0.14, 0.38))
		draw_arc(origin, base_radius, 0.0, TAU, 48, ring_color, 4.0)
		draw_circle(origin + knob_offset, knob_radius, Color(0.95, 0.95, 0.95, 0.78))
