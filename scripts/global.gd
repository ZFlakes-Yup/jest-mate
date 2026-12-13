extends Node

func _input(event):
	if event.is_action_pressed("Fullscreen"):
		var os_name = OS.get_name()
		if os_name in ["Windows", "Linux", "macOS", "FreeBSD", "NetBSD", "OpenBSD", "BSD"]:
			if DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
			else:
				DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN)

signal coins_changed(new_amount: int)

var coins: int = 0:
	set(value):
		coins = maxi(value, 0)
		coins_changed.emit(coins)

func add_coin(amount: int = 1) -> void:
	coins += amount
