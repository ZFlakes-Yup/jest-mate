extends AnimatedSprite2D

var player_dashing: bool = false

func _unhandled_input(event: InputEvent) -> void:
	if player_dashing:
		return
	if event.is_action_pressed("move_left"):
		scale.x = -absf(scale.x) if absf(scale.x) > 0.0 else -1.0
	elif event.is_action_pressed("move_right"):
		scale.x = absf(scale.x) if absf(scale.x) > 0.0 else 1.0
