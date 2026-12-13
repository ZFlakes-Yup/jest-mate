extends CanvasLayer

signal intro_finished

@export var skip_intro_debug: bool = false
@export var allow_skip_input: bool = true

@onready var video_player: VideoStreamPlayer = $VideoStreamPlayer

func _ready() -> void:
	if skip_intro_debug:
		_finish_intro()
		return
		
	video_player.finished.connect(_finish_intro)
	video_player.play()

func _finish_intro() -> void:
	if video_player != null and video_player.is_playing():
		video_player.stop()
	hide()
	intro_finished.emit()
	queue_free()
