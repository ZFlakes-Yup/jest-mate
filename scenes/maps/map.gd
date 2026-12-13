extends Node2D

signal input_device_changed(device: String) # keyboard o gamepad

@export var player_rigid: CharacterBody2D
@export var player_sprite: AnimatedSprite2D

@export_group("Camera Intro Pan")
@export var camera: Camera2D
@export var camera_pan_up_offset: float = 90.0
@export var camera_pan_duration: float = 1.0

@export_group("Intro Video")
@export var intro_video: VideoStreamPlayer
@export var skip_intro_debug: bool = false

var current_input_device: String = "keyboard"
var _intro_active: bool = false
var _base_camera_offset: Vector2 = Vector2.ZERO
var _camera_tween: Tween

func _ready() -> void:
	if camera == null:
		camera = get_viewport().get_camera_2d()
	if camera != null:
		_base_camera_offset = camera.offset

	input_device_changed.emit(current_input_device)

	if intro_video != null and not skip_intro_debug and intro_video.stream != null:
		_start_intro_video()
	else:
		if intro_video != null:
			intro_video.hide()
		_start_level_sequence()

func _input(event: InputEvent) -> void:
	var detected_device: String = ""

	if event is InputEventKey and event.pressed and not event.echo:
		detected_device = "keyboard"
	elif (
		event is InputEventJoypadButton and event.pressed
	) or (
		event is InputEventJoypadMotion and absf(event.axis_value) > 0.35
	):
		detected_device = "gamepad"

	if detected_device != "" and detected_device != current_input_device:
		current_input_device = detected_device
		input_device_changed.emit(current_input_device)

func _unhandled_input(_event: InputEvent) -> void:
	if _intro_active:
		get_viewport().set_input_as_handled()

func _start_intro_video() -> void:
	if player_rigid != null:
		player_rigid.set_movement_locked(true)

	_intro_active = true
	intro_video.show()
	intro_video.finished.connect(_on_intro_video_finished, CONNECT_ONE_SHOT)
	intro_video.play()

func _on_intro_video_finished() -> void:
	if not _intro_active:
		return
	_intro_active = false

	if intro_video != null:
		if intro_video.is_playing():
			intro_video.stop()
		intro_video.hide()

	_start_level_sequence()

func _start_level_sequence() -> void:
	if camera != null:
		if _camera_tween != null and _camera_tween.is_valid():
			_camera_tween.kill()

		# coloca la camara un poco arriba y la devuelve suave a su offset normal
		camera.offset = Vector2(_base_camera_offset.x, _base_camera_offset.y - absf(camera_pan_up_offset))
		_camera_tween = create_tween()
		_camera_tween.set_trans(Tween.TRANS_SINE)
		_camera_tween.set_ease(Tween.EASE_OUT)
		_camera_tween.tween_property(camera, "offset", _base_camera_offset, camera_pan_duration)

	if player_rigid != null:
		player_rigid.set_movement_locked(false)

	await get_tree().create_timer(0.5).timeout
	Audio.play_music(Audio.mus_check)

func _process(_delta: float) -> void:
	if player_rigid == null or player_sprite == null:
		return

	var player_state: int = player_rigid.state
	var is_dashing: bool = player_state == 7

	if "player_dashing" in player_sprite:
		player_sprite.player_dashing = is_dashing

	match player_state:
		0:
			animate_player("idle")
			Audio.stop_loop()
		1:
			animate_player("run")
		2:
			animate_player("jump")
			Audio.stop_loop()
		3:
			animate_player("land")
			Audio.stop_loop()
		4:
			animate_player("land_ground")
		5:
			animate_player("turn")
		6:
			animate_player("jump")
		7:
			animate_player("dash")
			Audio.play_sfx(Audio.sfx_dash)
		8:
			animate_player("impact")
			Audio.play_sfx(Audio.sfx_impact)
			player_sprite.scale.x = 1
		9:
			animate_player("death")
			Audio.play_sfx(Audio.sfx_sansport)
			player_sprite.scale.x = 1

func animate_player(animation: String) -> void:
	if player_sprite.animation != animation:
		player_sprite.play(animation)
