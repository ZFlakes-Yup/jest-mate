extends Area2D

@export var player: CharacterBody2D
@export var next_scene_path: String = ""

@export_group("Fade & Music")
@export var fade_rect: ColorRect
@export var fade_duration: float = 1.0
@export var stop_audio_loops_on_trigger: bool = true
@export var music_bus_name: String = "Music"

@export_group("Ending Video")
@export var ending_video: VideoStreamPlayer
@export var allow_skip_video: bool = true

var _triggered: bool = false
var _video_finished: bool = false
var _original_bus_db: float = 0.0
var _bus_idx: int = -1




func _ready() -> void:
	_bus_idx = AudioServer.get_bus_index(music_bus_name)
	if _bus_idx >= 0:
		_original_bus_db = AudioServer.get_bus_volume_db(_bus_idx)

	if fade_rect != null:
		fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		fade_rect.hide()

	if ending_video != null:
		ending_video.hide()

	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _triggered:
		return

	if player != null and body != player:
		return
	if player == null and not (body is CharacterBody2D):
		return

	_triggered = true
	_start_ending_sequence(body)

func _start_ending_sequence(body: Node2D) -> void:
	if body != null and body.has_method("set_movement_locked"):
		body.set_movement_locked(true)
	elif body is CharacterBody2D:
		(body as CharacterBody2D).velocity = Vector2.ZERO

	if stop_audio_loops_on_trigger and Engine.has_singleton("Audio"):
		Audio.stop_loop()

	if fade_rect != null:
		fade_rect.color = Color(0.0, 0.0, 0.0, 0.0)
		fade_rect.show()

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)

	if fade_rect != null:
		tween.tween_property(fade_rect, "color:a", 1.0, fade_duration)

	if _bus_idx >= 0:
		tween.tween_method(_set_music_volume_db, _original_bus_db, -80.0, fade_duration)
	elif Engine.has_singleton("Audio") and "music_player" in Audio and Audio.music_player != null:
		tween.tween_property(Audio.music_player, "volume_db", -80.0, fade_duration)

	if fade_duration > 0.0:
		await tween.finished

	if _bus_idx >= 0:
		AudioServer.set_bus_mute(_bus_idx, true)

	if ending_video != null and ending_video.stream != null:
		_video_finished = false
		ending_video.show()
		ending_video.finished.connect(_on_ending_video_finished, CONNECT_ONE_SHOT)
		ending_video.play()

		while not _video_finished and is_inside_tree():
			await get_tree().process_frame
			
	_go_to_next_scene()

func _unhandled_input(event: InputEvent) -> void:
	if not _triggered or not allow_skip_video:
		return
	if ending_video != null and ending_video.is_playing():
		if event.is_action_pressed("ui_accept") or event.is_action_pressed("ui_cancel"):
			ending_video.stop()
			_on_ending_video_finished()

func _on_ending_video_finished() -> void:
	if ending_video != null:
		ending_video.hide()
	_video_finished = true

func _set_music_volume_db(db: float) -> void:
	if _bus_idx >= 0:
		AudioServer.set_bus_volume_db(_bus_idx, db)

func _go_to_next_scene() -> void:
	if _bus_idx >= 0:
		AudioServer.set_bus_mute(_bus_idx, false)
		AudioServer.set_bus_volume_db(_bus_idx, _original_bus_db)
		
	if next_scene_path.strip_edges().is_empty():
		push_warning("next_scene_path está vacío en el Area2D.")
		return
		
	get_tree().change_scene_to_file(next_scene_path)
