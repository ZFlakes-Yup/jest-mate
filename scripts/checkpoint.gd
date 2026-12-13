extends Area2D

@export var respawn_marker: Marker2D
@export var respawn_offset: Vector2 = Vector2.ZERO
@export var one_shot: bool = false

var _activated: bool = false

func _ready() -> void:
	if not body_entered.is_connected(_on_body_entered):
		body_entered.connect(_on_body_entered)

func get_checkpoint_position() -> Vector2:
	if respawn_marker != null:
		return respawn_marker.global_position + respawn_offset
	return global_position + respawn_offset

func _on_body_entered(body: Node2D) -> void:
	if one_shot and _activated:
		return
		
	if body.has_method("set_checkpoint"):
		body.set_checkpoint(get_checkpoint_position())
		_activated = true
