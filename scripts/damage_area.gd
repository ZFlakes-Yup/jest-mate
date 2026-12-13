extends Area2D

func _on_body_entered(body: Node2D) -> void:
	if body.has_method("trigger_spike_death"):
		body.trigger_spike_death()
