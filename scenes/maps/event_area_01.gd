extends Area2D

@export var king: Sprite2D

var _activated: bool = false

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node2D) -> void:
	if _activated:
		return
	if not body.is_in_group("player"):
		return
		
	_activated = true
	var tween := create_tween()
	tween.tween_property(king, "position", Vector2(-700, -1715.0), 11.0)
