extends Node3D

@onready var cube: RigidBody3D = $Cube
@onready var btn_left: Button = $UI/BtnLeft
@onready var btn_right: Button = $UI/BtnRight
@onready var btn_forward: Button = $UI/BtnForward
@onready var btn_back: Button = $UI/BtnBack
@onready var btn_jump: Button = $UI/BtnJump

var push_force := 18.0
var jump_impulse := 7.5
var move_dir := Vector3.ZERO

func _ready() -> void:
	btn_left.button_down.connect(func(): move_dir.x = -1.0)
	btn_left.button_up.connect(func(): if move_dir.x < 0.0: move_dir.x = 0.0)

	btn_right.button_down.connect(func(): move_dir.x = 1.0)
	btn_right.button_up.connect(func(): if move_dir.x > 0.0: move_dir.x = 0.0)

	btn_forward.button_down.connect(func(): move_dir.z = -1.0)
	btn_forward.button_up.connect(func(): if move_dir.z < 0.0: move_dir.z = 0.0)

	btn_back.button_down.connect(func(): move_dir.z = 1.0)
	btn_back.button_up.connect(func(): if move_dir.z > 0.0: move_dir.z = 0.0)

	btn_jump.pressed.connect(_jump_cube)

func _physics_process(_delta: float) -> void:
	if move_dir != Vector3.ZERO:
		var dir := move_dir.normalized()
		cube.apply_central_force(dir * push_force)

func _jump_cube() -> void:
	if abs(cube.linear_velocity.y) < 0.35:
		cube.apply_central_impulse(Vector3.UP * jump_impulse)
