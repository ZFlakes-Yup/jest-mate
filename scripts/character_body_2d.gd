extends CharacterBody2D

signal player_died
signal player_respawned(respawn_pos: Vector2)

enum State {
	IDLE,
	RUN,
	JUMP,
	FALLING,
	LAND,
	TURN,
	WALL_JUMP,
	DASH,
	IMPACT,
	DEAD
}

enum Facing {
	LEFT = -1,
	RIGHT = 1
}

@export var speed: float = 400.0
@export var jump_velocity: float = -700.0
@export var gravity_scale: float = 1.25
@export var friction: float = 2550.0
@export var land_duration: float = 0.1

@export_group("Corner Correction")
@export var corner_correction_enabled: bool = true
@export var ceiling_correction_max_px: float = 10.0
@export var ceiling_correction_step_px: float = 1.0
@export var wall_correction_max_px: float = 10.0
@export var wall_correction_step_px: float = 1.0

@export_group("Spikes & Checkpoint")
@export var spike_collision_layer: int = 3
@export var spikes_tiles_layer: TileMapLayer
@export var spikes_physics_layer_index: int = 0
@export var spike_hit_delay: float = 0.22
@export var respawn_travel_duration: float = 0.45
@export var respawn_fade_out_alpha: float = 0.35

@export_group("Spike Burst Particles")
@export var spike_burst_enabled: bool = true
@export var spike_burst_material: ParticleProcessMaterial
@export var spike_burst_texture: Texture2D
@export var spike_burst_amount: int = 24
@export var spike_burst_lifetime: float = 0.42
@export var spike_burst_color: Color = Color(1.0, 0.45, 0.2, 1.0)
@export var spike_burst_colors: PackedColorArray = PackedColorArray([
	Color(1.0, 0.45, 0.2, 1.0), # note: those colors are never used on game, but it's code from another game of mine, and i really dont want to rewrite 3 lines ;)
	Color(1.0, 0.85, 0.25, 1.0),
	Color(0.95, 0.2, 0.35, 1.0)
])
@export var spike_burst_offset: Vector2 = Vector2.ZERO

@export_group("Revive Burst Particles")
@export var revive_burst_enabled: bool = true
@export var revive_burst_material: ParticleProcessMaterial
@export var revive_burst_texture: Texture2D
@export var revive_burst_amount: int = 12
@export var revive_burst_lifetime: float = 0.28
@export var revive_burst_color: Color = Color(0.55, 0.92, 1.0, 1.0)
@export var revive_burst_offset: Vector2 = Vector2.ZERO
@export var revive_effect_frames: SpriteFrames
@export var revive_effect_animation: StringName = &"default"
@export var revive_particle_count: int = 10
@export var revive_particle_speed_min: float = 120.0
@export var revive_particle_speed_max: float = 230.0
@export var revive_particle_gravity: float = 720.0
@export var revive_particle_scale_min: float = 0.85
@export var revive_particle_scale_max: float = 1.35
@export var revive_particle_lifetime: float = 0.35
@export var revive_particle_offset: Vector2 = Vector2.ZERO

@export_group("Land Feel")
@export var land_squash_stretch_x: float = 1.22
@export var land_squash_y: float = 0.78
@export var land_squash_duration: float = 0.11

@export_group("Wall Jump")
@export var wall_jump_velocity: float = -500.0
@export var wall_jump_push_x: float = 500.0
@export var wall_jump_time: float = 0.1
@export var wall_jump_air_drag: float = 1400.0
@export var wall_jump_buffer_time: float = 0.08
@export var phase_exit_wall_jump_window: float = 0.05
@export var post_phase_jump_grace_time: float = 0.06
@export var wall_jump_effect_frames: SpriteFrames
@export var wall_jump_effect_animation: StringName = &"default"
@export var wall_jump_effect_offset: Vector2 = Vector2.ZERO

@export_group("Dash")
@export var dash_duration: float = 0.25
@export var dash_cooldown: float = 0.35
@export var phase_through_layer: int = 2
@export var phase_tiles_layer: TileMapLayer
@export var phase_physics_layer_index: int = 0
@export var dash_start_effect_frames: SpriteFrames
@export var dash_start_effect_animation: StringName = &"default"
@export var dash_start_effect_offset: Vector2 = Vector2.ZERO

@export_group("Dash & Phase Effects")
@export var visual_node: Node2D
@export var dash_scale_delay: float = 0.04
@export_range(1.0, 5.0, 0.5) var dash_scale_x_multiplier: float = 2.0
@export var dash_squash_y: float = 0.85
@export var dash_stretch_duration: float = 0.12
@export_range(0.05, 0.95, 0.05) var phase_alpha: float = 0.45
@export var afterimage_interval: float = 0.035
@export var afterimage_fade_duration: float = 0.22
@export var afterimage_wave_amplitude: float = 6.0
@export var afterimage_wave_frequency: float = 2.5
@export var afterimage_wave_tilt_deg: float = 6.0

@export_group("Jump Feel")
@export var coyote_time: float = 0.12
@export var jump_buffer_time: float = 0.06
@export var cut_jump_delay: float = 0.06
@export_range(0.0, 1.0, 0.05) var jump_cut_multiplier: float = 0.45

@export_group("Recollectables")
@export var coins_tiles_layer: TileMapLayer
@export var coins_physics_layer_index: int = 0
@export var coin_collect_frames: SpriteFrames
@export var coin_collect_animation: StringName = &"default"
@export var coin_collect_offset: Vector2 = Vector2.ZERO

@onready var collision_shape: CollisionShape2D = $CollisionShape2D

var state: State = State.IDLE
var facing: Facing = Facing.RIGHT
var gravity: float = ProjectSettings.get_setting("physics/2d/default_gravity")
var movement_locked: bool = false

var _warmup_done: bool = false
var _respawn_position: Vector2 = Vector2.ZERO
var _is_respawning: bool = false
var _hit_delay_timer: float = 0.0
var _waiting_hit_delay: bool = false
var _respawn_tween: Tween
var _fallback_particle_tex: ImageTexture
var _shrink_scale_curve_tex: CurveTexture

var _move_dir: float = 0.0
var _coyote_timer: float = 0.0
var _jump_buffer_timer: float = 0.0
var _wall_buffer_timer: float = 0.0
var _phase_wall_jump_timer: float = 0.0
var _post_phase_jump_grace_timer: float = 0.0
var _last_wall_normal: Vector2 = Vector2.ZERO
var _land_timer: float = 0.0
var _wall_jump_timer: float = 0.0
var _dash_timer: float = 0.0
var _dash_cooldown_timer: float = 0.0
var _dash_lock_y: float = 0.0
var _dash_scale_delay_timer: float = 0.0
var _pending_dash_scale: bool = false
var _afterimage_timer: float = 0.0
var _afterimage_index: int = 0
var _phase_dash_active: bool = false
var _base_visual_scale: Vector2 = Vector2.ONE
var _scale_tween: Tween
var _jump_held_time: float = 0.0
var _pending_jump_cut: bool = false
var _was_on_floor: bool = false

func _ready() -> void:
	_respawn_position = global_position
	_fallback_particle_tex = _create_pixel_burst_texture()
	_shrink_scale_curve_tex = _create_shrink_scale_curve_texture()

	# fallback to common sprite node names if not assigned in the inspector, i dunno lol
	if visual_node == null:
		visual_node = get_node_or_null("Sprite2D")
	if visual_node == null:
		visual_node = get_node_or_null("AnimatedSprite2D")

	if visual_node != null:
		_base_visual_scale = visual_node.scale
		if absf(_base_visual_scale.x) < 0.0001:
			_base_visual_scale.x = 1.0
		if absf(_base_visual_scale.y) < 0.0001:
			_base_visual_scale.y = 1.0

	# ensure collision mask starts active before the first dash
	_set_phase_through_walls(false)
	_warmup_spike_particles()


func set_checkpoint(new_position: Vector2) -> void:
	_respawn_position = new_position


func set_movement_locked(locked: bool) -> void:
	movement_locked = locked
	if locked:
		velocity = Vector2.ZERO
		_move_dir = 0.0
		_jump_buffer_timer = 0.0
		_wall_buffer_timer = 0.0
		_phase_wall_jump_timer = 0.0
		_dash_timer = 0.0
		_pending_dash_scale = false
		_pending_jump_cut = false


func _physics_process(delta: float) -> void:
	if movement_locked:
		velocity = Vector2.ZERO
		_move_dir = 0.0
		_sync_visual_facing()
		_update_state(0.0)
		return

	if _is_respawning:
		velocity = Vector2.ZERO
		_move_dir = 0.0
		if _waiting_hit_delay:
			state = State.IMPACT
			if visual_node != null:
				visual_node.scale.x = float(facing) * absf(_base_visual_scale.x)
			_hit_delay_timer = maxf(_hit_delay_timer - delta, 0.0)
			if _hit_delay_timer <= 0.0:
				_waiting_hit_delay = false
				state = State.DEAD
				_begin_respawn_motion()
		else:
			state = State.DEAD
			if visual_node != null:
				visual_node.scale.x = float(facing) * absf(_base_visual_scale.x)
		return

	if _touches_spike_layer_3():
		_start_spike_respawn()
		return

	var on_floor: bool = is_on_floor()
	var just_landed: bool = not _was_on_floor and on_floor

	# update timers
	_coyote_timer = coyote_time if (on_floor or (_was_on_floor and velocity.y >= 0.0)) else maxf(_coyote_timer - delta, 0.0)
	_land_timer = land_duration if just_landed else maxf(_land_timer - delta, 0.0)
	_wall_jump_timer = maxf(_wall_jump_timer - delta, 0.0)
	_phase_wall_jump_timer = maxf(_phase_wall_jump_timer - delta, 0.0)
	_dash_cooldown_timer = maxf(_dash_cooldown_timer - delta, 0.0)

	if _post_phase_jump_grace_timer > 0.0:
		_post_phase_jump_grace_timer = maxf(_post_phase_jump_grace_timer - delta, 0.0)
		if _post_phase_jump_grace_timer <= 0.0 and _dash_timer <= 0.0 and not _is_inside_tile_layer(phase_tiles_layer, phase_physics_layer_index):
			_set_phase_through_walls(false)

	# keep wall buffer active briefly when touching a wall in mid-air
	var current_wall_normal: Vector2 = get_wall_normal()
	if not on_floor and is_on_wall() and current_wall_normal.x != 0.0:
		_wall_buffer_timer = wall_jump_buffer_time
		_last_wall_normal = current_wall_normal
	else:
		_wall_buffer_timer = maxf(_wall_buffer_timer - delta, 0.0)

	if Input.is_action_just_pressed("jump"):
		_jump_buffer_timer = jump_buffer_time
		_pending_jump_cut = false
	else:
		_jump_buffer_timer = maxf(_jump_buffer_timer - delta, 0.0)

	# last pressed direction wins while opposing key stays held
	var prev_facing: Facing = facing
	var direction: float = _get_last_pressed_axis()
	if direction != 0.0:
		facing = Facing.LEFT if direction < 0.0 else Facing.RIGHT

	# if facing changed while a scale tween is running, cancel it and flip cleanly
	if facing != prev_facing and _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
		if visual_node != null:
			var current_mag_x: float = maxf(absf(visual_node.scale.x), absf(_base_visual_scale.x))
			visual_node.scale.x = float(facing) * current_mag_x
			visual_node.scale.y = _base_visual_scale.y

	# start vertical-hold dash, spawn start effect, and queue delayed x scale stretch
	if Input.is_action_just_pressed("dash") and _dash_timer <= 0.0 and _dash_cooldown_timer <= 0.0:
		var dash_dir_x: float = float(facing)
		var dash_start_pos: Vector2 = _get_dash_start_effect_position(dash_dir_x)

		_dash_timer = dash_duration
		_dash_cooldown_timer = dash_cooldown
		_dash_lock_y = global_position.y
		_post_phase_jump_grace_timer = 0.0
		_afterimage_timer = 0.0
		_phase_dash_active = false
		velocity.y = 0.0
		_pending_jump_cut = false
		_set_phase_through_walls(true)
		_spawn_dash_start_effect(dash_start_pos, dash_dir_x)

		if _scale_tween != null and _scale_tween.is_valid():
			_scale_tween.kill()

		if dash_scale_delay > 0.0:
			_dash_scale_delay_timer = dash_scale_delay
			_pending_dash_scale = true
		else:
			_pending_dash_scale = false
			_play_dash_stretch_tween()

	if _pending_dash_scale:
		_dash_scale_delay_timer = maxf(_dash_scale_delay_timer - delta, 0.0)
		if _dash_scale_delay_timer <= 0.0:
			_pending_dash_scale = false
			_play_dash_stretch_tween()

	if _dash_timer > 0.0:
		_dash_timer = maxf(_dash_timer - delta, 0.0)
		velocity.y = 0.0
		global_position.y = _dash_lock_y

		# hold dash briefly if still overlapping a phaseable tile when timer runs out
		if _dash_timer <= 0.0:
			if _is_inside_tile_layer(phase_tiles_layer, phase_physics_layer_index):
				_dash_timer = 0.02
			else:
				if _phase_dash_active and phase_exit_wall_jump_window > 0.0:
					_phase_wall_jump_timer = phase_exit_wall_jump_window
				if _post_phase_jump_grace_timer <= 0.0:
					_set_phase_through_walls(false)
	else:
		# track rise time and apply pending or immediate cut once delay passes
		if velocity.y < 0.0:
			_jump_held_time += delta
			if Input.is_action_just_released("jump"):
				_pending_jump_cut = true
			if _pending_jump_cut and _jump_held_time >= cut_jump_delay:
				velocity.y *= jump_cut_multiplier
				_pending_jump_cut = false
		else:
			_jump_held_time = 0.0
			_pending_jump_cut = false

		# gravity when not grounded
		if not on_floor:
			velocity.y += gravity * gravity_scale * delta

		# trigger wall jump if jump buffer overlaps wall contact or post-phase window
		var used_post_phase_window: bool = _wall_buffer_timer <= 0.0 and _phase_wall_jump_timer > 0.0
		var push_dir_x: float = _last_wall_normal.x
		if used_post_phase_window:
			# leap forward in the current facing direction unless holding the opposite input
			push_dir_x = direction if direction != 0.0 else float(facing)

		if _jump_buffer_timer > 0.0 and not on_floor and (_wall_buffer_timer > 0.0 or used_post_phase_window) and push_dir_x != 0.0:
			var effect_normal: Vector2 = _last_wall_normal if _last_wall_normal.x != 0.0 else Vector2(-push_dir_x, 0.0)
			var wall_effect_pos: Vector2 = _get_wall_jump_effect_position(effect_normal)
			velocity.y = wall_jump_velocity
			velocity.x = push_dir_x * wall_jump_push_x
			facing = Facing.LEFT if push_dir_x < 0.0 else Facing.RIGHT
			_wall_jump_timer = wall_jump_time
			_jump_buffer_timer = 0.0
			_wall_buffer_timer = 0.0
			_phase_wall_jump_timer = 0.0
			_coyote_timer = 0.0
			_land_timer = 0.0

			# keep phaseable tiles passable for a few milliseconds so the jump clears cleanly
			if used_post_phase_window and post_phase_jump_grace_time > 0.0:
				_post_phase_jump_grace_timer = post_phase_jump_grace_time
				_set_phase_through_walls(true)

			_spawn_wall_jump_effect(wall_effect_pos, push_dir_x)
			Audio.play_sfx_force(Audio.sfx_jump)
		elif _jump_buffer_timer > 0.0 and _coyote_timer > 0.0:
			velocity.y = jump_velocity
			_coyote_timer = 0.0
			_jump_buffer_timer = 0.0
			_jump_held_time = 0.0
			_pending_jump_cut = false
			_land_timer = 0.0
			Audio.play_sfx_force(Audio.sfx_jump)

	# horizontal movement stays responsive during dash so arrow keys control X freely
	var target_x: float = direction * speed
	if _wall_jump_timer > 0.0 and _dash_timer <= 0.0:
		if direction != 0.0 and signf(direction) != signf(velocity.x):
			velocity.x = move_toward(velocity.x, target_x, wall_jump_air_drag * delta)
		elif direction == 0.0:
			velocity.x = move_toward(velocity.x, 0.0, wall_jump_air_drag * 0.5 * delta)
	else:
		var is_stopping: bool = direction == 0.0
		var is_reversing: bool = direction != 0.0 and signf(velocity.x) != 0.0 and signf(velocity.x) != signf(direction)

		if is_stopping or is_reversing:
			velocity.x = move_toward(velocity.x, target_x, friction * delta)
		else:
			velocity.x = target_x

	var pre_slide_vel_y: float = velocity.y
	var pre_slide_vel_x: float = velocity.x

	_was_on_floor = on_floor
	move_and_slide()

	if corner_correction_enabled and _dash_timer <= 0.0:
		_apply_corner_correction(pre_slide_vel_x, pre_slide_vel_y, direction)

	_collect_tile_coins()
	if _dash_timer > 0.0:
		global_position.y = _dash_lock_y

	if _touches_spike_layer_3():
		_start_spike_respawn()
		return

	# trigger short landing squash right after touching ground
	if just_landed and is_on_floor() and _dash_timer <= 0.0 and not _pending_dash_scale:
		_play_land_squash_tween()

	_sync_visual_facing()
	_update_phase_visuals(delta)
	_update_state(direction)

func _apply_corner_correction(pre_vel_x: float, pre_vel_y: float, move_dir: float) -> void:
	if collision_shape == null or collision_shape.shape == null:
		return

	var step_x: float = maxf(ceiling_correction_step_px, 0.5)
	var max_ceil_px: float = maxf(ceiling_correction_max_px, 0.0)

	if pre_vel_y < 0.0 and is_on_ceiling() and max_ceil_px > 0.0:
		var preferred_sign: float = signf(move_dir) if move_dir != 0.0 else signf(pre_vel_x)
		var dirs_x := Array([], TYPE_FLOAT, &"", null)
		if preferred_sign != 0.0:
			dirs_x.append(preferred_sign)
			dirs_x.append(-preferred_sign)
		else:
			dirs_x.append(1.0)
			dirs_x.append(-1.0)

		var corrected_x: bool = false
		for d_x: float in dirs_x:
			var dist: float = step_x
			while dist <= max_ceil_px + 0.0001:
				var probe_motion: Vector2 = Vector2(d_x * dist, pre_vel_y * get_physics_process_delta_time())
				if not test_move(global_transform, probe_motion):
					global_position.x += d_x * dist
					velocity.y = pre_vel_y
					corrected_x = true
					break
				dist += step_x
			if corrected_x:
				break

	var step_y: float = maxf(wall_correction_step_px, 0.5)
	var max_wall_px: float = maxf(wall_correction_max_px, 0.0)
	if is_on_wall() and absf(pre_vel_x) > 1.0 and max_wall_px > 0.0:
		var wall_dir_x: float = signf(pre_vel_x)
		var dt: float = get_physics_process_delta_time()
		var dirs_y := Array([], TYPE_FLOAT, &"", null)
		if pre_vel_y <= 0.0:
			dirs_y.append(-1.0)
			dirs_y.append(1.0)
		else:
			dirs_y.append(1.0)
			dirs_y.append(-1.0)

		for d_y: float in dirs_y:
			var dist_y: float = step_y
			while dist_y <= max_wall_px + 0.0001:
				var probe_xform: Transform2D = global_transform.translated(Vector2(0.0, d_y * dist_y))
				var probe_motion: Vector2 = Vector2(wall_dir_x * maxf(absf(pre_vel_x) * dt, 2.0), 0.0)
				if not test_move(probe_xform, probe_motion):
					global_position.y += d_y * dist_y
					velocity.x = pre_vel_x
					return
				dist_y += step_y

func _collect_tile_coins() -> void:
	if coins_tiles_layer == null or collision_shape == null or collision_shape.shape == null:
		return

	var sample_points: Array[Vector2] = _get_player_shape_sample_points()
	var collected_cells: Dictionary = {}

	for world_pt: Vector2 in sample_points:
		var cell: Vector2i = coins_tiles_layer.local_to_map(coins_tiles_layer.to_local(world_pt))
		if collected_cells.has(cell):
			continue

		var tile_data: TileData = coins_tiles_layer.get_cell_tile_data(cell)
		if tile_data == null:
			continue

		if tile_data.get_collision_polygons_count(coins_physics_layer_index) <= 0:
			continue

		# remove the coin tile immediately so it cannot be collected twice on adjacent frames
		collected_cells[cell] = true
		_spawn_coin_collect_effect(cell)
		coins_tiles_layer.erase_cell(cell)
		Global.coins += 1
		Audio.play_sfx_force(Audio.sfx_pick)

func _spawn_coin_collect_effect(cell: Vector2i) -> void:
	if coins_tiles_layer == null or get_parent() == null or coin_collect_frames == null:
		return

	var anim_name: StringName = coin_collect_animation
	if not coin_collect_frames.has_animation(anim_name):
		var anim_names: PackedStringArray = coin_collect_frames.get_animation_names()
		if anim_names.is_empty():
			return
		anim_name = StringName(anim_names[0])

	var spawn_pos: Vector2 = coins_tiles_layer.to_global(coins_tiles_layer.map_to_local(cell)) + coin_collect_offset
	var effect: AnimatedSprite2D = AnimatedSprite2D.new()
	effect.sprite_frames = coin_collect_frames
	effect.animation = anim_name
	effect.z_index = z_index + 1

	get_parent().add_child(effect)
	effect.global_position = spawn_pos
	effect.play(anim_name)
	effect.animation_finished.connect(effect.queue_free, CONNECT_ONE_SHOT)

func _touches_spike_layer_3() -> bool:
	if _is_inside_tile_layer(spikes_tiles_layer, spikes_physics_layer_index):
		return true

	for i: int in range(get_slide_collision_count()):
		var col: KinematicCollision2D = get_slide_collision(i)
		var collider: Object = col.get_collider()
		if collider is CollisionObject2D:
			var co: CollisionObject2D = collider as CollisionObject2D
			if co.get_collision_layer_value(spike_collision_layer):
				return true

	if collision_shape != null and collision_shape.shape != null:
		var space_state: PhysicsDirectSpaceState2D = get_world_2d().direct_space_state
		var query: PhysicsShapeQueryParameters2D = PhysicsShapeQueryParameters2D.new()
		query.shape = collision_shape.shape
		query.transform = collision_shape.global_transform
		query.collision_mask = 1 << (spike_collision_layer - 1)
		query.exclude = [self.get_rid()]
		var hits: Array[Dictionary] = space_state.intersect_shape(query, 4)
		for hit: Dictionary in hits:
			var hit_collider: Object = hit.get("collider")
			if hit_collider == spikes_tiles_layer:
				if _collides_with_exact_tile_polygons(spikes_tiles_layer, spikes_physics_layer_index):
					return true
			elif hit_collider is CollisionObject2D and (hit_collider as CollisionObject2D).get_collision_layer_value(spike_collision_layer):
				return true

	return false

func _start_spike_respawn() -> void:
	if _is_respawning:
		return

	_is_respawning = true
	velocity = Vector2.ZERO
	_move_dir = 0.0
	_dash_timer = 0.0
	_pending_dash_scale = false
	_phase_dash_active = false
	_wall_jump_timer = 0.0
	_phase_wall_jump_timer = 0.0
	_post_phase_jump_grace_timer = 0.0
	_set_phase_through_walls(false)

	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()
	if _respawn_tween != null and _respawn_tween.is_valid():
		_respawn_tween.kill()

	if visual_node != null:
		visual_node.scale = Vector2(float(facing) * absf(_base_visual_scale.x), _base_visual_scale.y)
		visual_node.modulate.a = 1.0

	_spawn_spike_burst_particles()
	player_died.emit()

	if spike_hit_delay > 0.0:
		state = State.IMPACT
		_waiting_hit_delay = true
		_hit_delay_timer = spike_hit_delay
	else:
		state = State.DEAD
		_waiting_hit_delay = false
		_begin_respawn_motion()

func _begin_respawn_motion() -> void:
	if not _is_respawning:
		return

	state = State.DEAD
	velocity = Vector2.ZERO

	# smoothly move back to checkpoint after the hit animation and particle burst
	_respawn_tween = create_tween()
	_respawn_tween.set_parallel(true)
	_respawn_tween.set_trans(Tween.TRANS_QUART)
	_respawn_tween.set_ease(Tween.EASE_IN_OUT)
	_respawn_tween.tween_property(self, "global_position", _respawn_position, respawn_travel_duration)

	if visual_node != null:
		var half_dur: float = respawn_travel_duration * 0.5
		var fade_seq: Tween = create_tween()
		fade_seq.set_trans(Tween.TRANS_SINE)
		fade_seq.set_ease(Tween.EASE_OUT)
		fade_seq.tween_property(visual_node, "modulate:a", respawn_fade_out_alpha, half_dur)
		fade_seq.tween_property(visual_node, "modulate:a", 1.0, half_dur)

	_respawn_tween.chain().tween_callback(_finish_spike_respawn)

func _create_discrete_color_ramp(colors: PackedColorArray) -> GradientTexture1D:
	var grad: Gradient = Gradient.new()
	grad.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CONSTANT

	if colors.is_empty():
		grad.set_color(0, Color.WHITE)
		grad.add_point(1.0, Color.WHITE)
	elif colors.size() == 1:
		grad.set_color(0, colors[0])
		grad.add_point(1.0, colors[0])
	else:
		grad.set_color(0, colors[0])
		for i: int in range(1, colors.size()):
			var pos: float = float(i) / float(colors.size())
			grad.add_point(pos, colors[i])

	var tex: GradientTexture1D = GradientTexture1D.new()
	tex.gradient = grad
	return tex

func _build_spike_burst_particles() -> GPUParticles2D:
	var particles: GPUParticles2D = GPUParticles2D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = maxi(spike_burst_amount, 1)
	particles.lifetime = maxf(spike_burst_lifetime, 0.05)
	particles.modulate = Color(1.0, 1.0, 1.0, 1.0)
	particles.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	particles.z_index = z_index + 1

	var tex: Texture2D = spike_burst_texture if spike_burst_texture != null else _fallback_particle_tex
	if tex != null:
		particles.texture = tex

	var palette: PackedColorArray = spike_burst_colors if not spike_burst_colors.is_empty() else PackedColorArray([spike_burst_color])
	var ramp_tex: GradientTexture1D = _create_discrete_color_ramp(palette)

	if spike_burst_material != null:
		var custom_mat: ParticleProcessMaterial = spike_burst_material.duplicate() as ParticleProcessMaterial
		custom_mat.scale_curve = _shrink_scale_curve_tex
		# keep particle color opaque unless using a custom color ramp
		if custom_mat.color_ramp == null:
			custom_mat.color = Color.WHITE
			custom_mat.color_initial_ramp = ramp_tex
		particles.process_material = custom_mat
	else:
		# solid 360-degree radial explosion burst with varied discrete colors, spin, and shrink
		var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		mat.particle_flag_disable_z = true
		mat.direction = Vector3(0.0, -1.0, 0.0)
		mat.spread = 180.0
		mat.initial_velocity_min = 130.0
		mat.initial_velocity_max = 290.0
		mat.gravity = Vector3(0.0, 360.0, 0.0)
		mat.damping_min = 55.0
		mat.damping_max = 110.0
		mat.angle_min = -180.0
		mat.angle_max = 180.0
		mat.angular_velocity_min = -260.0
		mat.angular_velocity_max = 260.0
		mat.scale_min = 1.0
		mat.scale_max = 2.0
		mat.scale_curve = _shrink_scale_curve_tex
		mat.color = Color.WHITE
		mat.color_initial_ramp = ramp_tex
		particles.process_material = mat

	return particles

func _build_revive_burst_particles() -> GPUParticles2D:
	var particles: GPUParticles2D = GPUParticles2D.new()
	particles.emitting = false
	particles.one_shot = true
	particles.explosiveness = 1.0
	particles.amount = maxi(revive_burst_amount, 1)
	particles.lifetime = maxf(revive_burst_lifetime, 0.05)
	particles.modulate = Color(1.0, 1.0, 1.0, 1.0)
	particles.self_modulate = Color(1.0, 1.0, 1.0, 1.0)
	particles.z_index = z_index + 1

	var tex: Texture2D = revive_burst_texture if revive_burst_texture != null else _fallback_particle_tex
	if tex != null:
		particles.texture = tex

	if revive_burst_material != null:
		var custom_mat: ParticleProcessMaterial = revive_burst_material.duplicate() as ParticleProcessMaterial
		custom_mat.scale_curve = null
		if custom_mat.color_ramp == null:
			var c: Color = custom_mat.color
			custom_mat.color = Color(c.r, c.g, c.b, 1.0)
		particles.process_material = custom_mat
	else:
		# burst with gravity only (constant scale, no shrink over lifetime)
		var mat: ParticleProcessMaterial = ParticleProcessMaterial.new()
		mat.particle_flag_disable_z = true
		mat.direction = Vector3(0.0, -0.55, 0.0)
		mat.spread = 180.0
		mat.initial_velocity_min = 160.0
		mat.initial_velocity_max = 260.0
		mat.gravity = Vector3(0.0, 720.0, 0.0)
		mat.angle_min = -180.0
		mat.angle_max = 180.0
		mat.angular_velocity_min = -220.0
		mat.angular_velocity_max = 220.0
		mat.scale_min = 1.25
		mat.scale_max = 2.15
		mat.color = Color.WHITE if revive_burst_texture != null else Color(revive_burst_color.r, revive_burst_color.g, revive_burst_color.b, 1.0)
		particles.process_material = mat

	return particles

func _warmup_spike_particles() -> void:
	if _warmup_done or not spike_burst_enabled or get_parent() == null:
		return
	_warmup_done = true

	var dummy: GPUParticles2D = _build_spike_burst_particles()
	dummy.modulate.a = 0.0
	dummy.position = Vector2.ZERO
	get_parent().add_child.call_deferred(dummy)

	await get_tree().process_frame
	if is_instance_valid(dummy):
		dummy.emitting = true

	await get_tree().physics_frame
	if is_instance_valid(dummy):
		dummy.queue_free()

func _spawn_spike_burst_particles() -> void:
	if not spike_burst_enabled or get_parent() == null:
		return

	var particles: GPUParticles2D = _build_spike_burst_particles()
	var base_pos: Vector2 = collision_shape.global_position if collision_shape != null else global_position
	get_parent().add_child(particles)
	particles.global_position = base_pos + spike_burst_offset
	particles.modulate.a = 1.0
	particles.emitting = true

	var cleanup_delay: float = particles.lifetime + 0.15
	get_tree().create_timer(cleanup_delay).timeout.connect(particles.queue_free, CONNECT_ONE_SHOT)

func _spawn_revive_burst_particles() -> void:
	if not revive_burst_enabled or get_parent() == null:
		return

	if revive_effect_frames == null:
		_spawn_revive_gpu_fallback()
		return

	var anim_name: StringName = revive_effect_animation
	if not revive_effect_frames.has_animation(anim_name):
		var anim_names: PackedStringArray = revive_effect_frames.get_animation_names()
		if anim_names.is_empty():
			_spawn_revive_gpu_fallback()
			return
		anim_name = StringName(anim_names[0])

	if revive_effect_frames.get_frame_count(anim_name) <= 0:
		_spawn_revive_gpu_fallback()
		return

	var base_pos: Vector2 = (collision_shape.global_position if collision_shape != null else global_position) + revive_particle_offset
	var count: int = maxi(revive_particle_count, 1)
	var min_s: float = revive_particle_scale_min if revive_particle_scale_max > 0.0 else 0.85
	var max_s: float = revive_particle_scale_max if revive_particle_scale_max > 0.0 else 1.35
	if max_s < min_s:
		max_s = min_s
	var dur: float = revive_particle_lifetime if revive_particle_lifetime > 0.01 else 0.35

	for i: int in range(count):
		var sprite: AnimatedSprite2D = AnimatedSprite2D.new()
		sprite.top_level = true
		sprite.sprite_frames = revive_effect_frames
		sprite.animation = anim_name
		sprite.z_index = maxi(z_index, 0) + 5
		sprite.global_position = base_pos

		var s: float = randf_range(min_s, max_s)
		sprite.scale = Vector2(s, s)

		get_parent().add_child(sprite)
		sprite.play(anim_name)

		var angle: float = randf_range(-PI * 0.9, -PI * 0.1) if (i % 2 == 0) else randf_range(0.0, TAU)
		var spd: float = randf_range(maxf(revive_particle_speed_min, 40.0), maxf(revive_particle_speed_max, 120.0))
		var vel: Vector2 = Vector2(cos(angle), sin(angle)) * spd

		_animate_revive_sprite_particle(sprite, vel, dur)

func _animate_revive_sprite_particle(sprite: AnimatedSprite2D, initial_vel: Vector2, duration: float) -> void:
	var elapsed: float = 0.0
	var vel: Vector2 = initial_vel

	while is_instance_valid(sprite) and elapsed < duration:
		var dt: float = get_process_delta_time()
		elapsed += dt
		vel.y += revive_particle_gravity * dt
		sprite.global_position += vel * dt

		await get_tree().process_frame

	if is_instance_valid(sprite):
		sprite.queue_free()

func _spawn_revive_gpu_fallback() -> void:
	var particles: GPUParticles2D = _build_revive_burst_particles()
	var base_pos: Vector2 = collision_shape.global_position if collision_shape != null else global_position
	get_parent().add_child(particles)
	particles.global_position = base_pos + revive_burst_offset
	particles.modulate.a = 1.0
	particles.emitting = true
	
	var cleanup_delay: float = particles.lifetime + 0.15
	get_tree().create_timer(cleanup_delay).timeout.connect(particles.queue_free, CONNECT_ONE_SHOT)

func _create_pixel_burst_texture() -> ImageTexture:
	var img: Image = Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color.WHITE)
	return ImageTexture.create_from_image(img)

func _create_shrink_scale_curve_texture() -> CurveTexture:
	var curve: Curve = Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(1.0, 0.0))

	var curve_tex: CurveTexture = CurveTexture.new()
	curve_tex.curve = curve
	return curve_tex

func _finish_spike_respawn() -> void:
	global_position = _respawn_position
	velocity = Vector2.ZERO
	_move_dir = 0.0
	_coyote_timer = 0.0
	_jump_buffer_timer = 0.0
	_wall_buffer_timer = 0.0
	_land_timer = 0.0
	_waiting_hit_delay = false
	_is_respawning = false
	state = State.IDLE

	if visual_node != null:
		visual_node.modulate.a = 1.0
		visual_node.scale = Vector2(float(facing) * absf(_base_visual_scale.x), _base_visual_scale.y)

	_spawn_revive_burst_particles()
	player_respawned.emit(_respawn_position)

func _play_land_squash_tween() -> void:
	if visual_node == null:
		return

	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()

	var dir_sign: float = float(facing)
	var base_x: float = absf(_base_visual_scale.x)

	var restore_scale: Vector2 = Vector2(
		dir_sign * base_x,
		_base_visual_scale.y
	)
	var squashed_scale: Vector2 = Vector2(
		dir_sign * land_squash_stretch_x * base_x,
		_base_visual_scale.y * land_squash_y
	)

	visual_node.scale = squashed_scale

	_scale_tween = create_tween()
	_scale_tween.set_trans(Tween.TRANS_QUAD)
	_scale_tween.set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(visual_node, "scale", restore_scale, land_squash_duration)

func _get_dash_start_effect_position(dash_dir_x: float) -> Vector2:
	var base_pos: Vector2 = collision_shape.global_position if collision_shape != null else global_position
	return base_pos + Vector2(dash_start_effect_offset.x * dash_dir_x, dash_start_effect_offset.y)

func _spawn_dash_start_effect(spawn_pos: Vector2, dash_dir_x: float) -> void:
	if dash_start_effect_frames == null or get_parent() == null:
		return

	var anim_name: StringName = dash_start_effect_animation
	if not dash_start_effect_frames.has_animation(anim_name):
		var anim_names: PackedStringArray = dash_start_effect_frames.get_animation_names()
		if anim_names.is_empty():
			return
		anim_name = StringName(anim_names[0])

	var effect: AnimatedSprite2D = AnimatedSprite2D.new()
	effect.sprite_frames = dash_start_effect_frames
	effect.animation = anim_name
	effect.z_index = z_index + 1

	if dash_dir_x < 0.0:
		effect.scale.x = -absf(effect.scale.x)
	else:
		effect.scale.x = absf(effect.scale.x)

	get_parent().add_child(effect)
	effect.global_position = spawn_pos
	effect.play(anim_name)
	effect.animation_finished.connect(effect.queue_free, CONNECT_ONE_SHOT)

func _get_wall_jump_effect_position(wall_normal: Vector2) -> Vector2:
	# normal points away from the wall, so (-wall_normal.x, 0) points toward the wall surface
	var wall_dir_x: float = -signf(wall_normal.x)
	var half_width: float = 0.0

	if collision_shape != null and collision_shape.shape != null:
		var rect: Rect2 = collision_shape.shape.get_rect()
		half_width = rect.size.x * 0.5 * absf(collision_shape.global_scale.x)

	var base_pos: Vector2 = collision_shape.global_position if collision_shape != null else global_position
	var surface_pos: Vector2 = base_pos + Vector2(wall_dir_x * half_width, 0.0)
	return surface_pos + Vector2(wall_jump_effect_offset.x * wall_dir_x, wall_jump_effect_offset.y)

func _spawn_wall_jump_effect(spawn_pos: Vector2, wall_normal_x: float) -> void:
	if wall_jump_effect_frames == null or get_parent() == null:
		return
		
	var anim_name: StringName = wall_jump_effect_animation
	if not wall_jump_effect_frames.has_animation(anim_name):
		var anim_names: PackedStringArray = wall_jump_effect_frames.get_animation_names()
		if anim_names.is_empty():
			return
		anim_name = StringName(anim_names[0])

	var effect: AnimatedSprite2D = AnimatedSprite2D.new()
	effect.sprite_frames = wall_jump_effect_frames
	effect.animation = anim_name
	effect.z_index = z_index + 1

	# orient the effect away from the wall along the jump push direction
	if wall_normal_x < 0.0:
		effect.scale.x = -absf(effect.scale.x)
	else:
		effect.scale.x = absf(effect.scale.x)

	get_parent().add_child(effect)
	effect.global_position = spawn_pos
	effect.play(anim_name)
	effect.animation_finished.connect(effect.queue_free, CONNECT_ONE_SHOT)

func _sync_visual_facing() -> void:
	if _is_respawning:
		return
	if visual_node == null:
		return
	if _scale_tween != null and _scale_tween.is_valid():
		return
	if _pending_dash_scale:
		return

	var base_x: float = absf(_base_visual_scale.x)
	visual_node.scale.x = float(facing) * base_x

func _play_dash_stretch_tween() -> void:
	if visual_node == null:
		return

	if _scale_tween != null and _scale_tween.is_valid():
		_scale_tween.kill()

	var dir_sign: float = float(facing)
	var base_x: float = absf(_base_visual_scale.x)

	var restore_scale: Vector2 = Vector2(
		dir_sign * base_x,
		_base_visual_scale.y
	)
	var stretched_scale: Vector2 = Vector2(
		dir_sign * dash_scale_x_multiplier * base_x,
		_base_visual_scale.y * dash_squash_y
	)

	visual_node.scale = stretched_scale

	_scale_tween = create_tween()
	_scale_tween.set_trans(Tween.TRANS_QUAD)
	_scale_tween.set_ease(Tween.EASE_OUT)
	_scale_tween.tween_property(visual_node, "scale", restore_scale, dash_stretch_duration)

func _update_phase_visuals(delta: float) -> void:
	if _dash_timer > 0.0 and _is_inside_tile_layer(phase_tiles_layer, phase_physics_layer_index):
		_phase_dash_active = true
	elif _dash_timer <= 0.0:
		_phase_dash_active = false

	if visual_node != null:
		if _phase_dash_active:
			visual_node.modulate.a = phase_alpha
			_afterimage_timer -= delta
			if _afterimage_timer <= 0.0:
				_afterimage_timer = afterimage_interval
				_spawn_afterimage()
		else:
			visual_node.modulate.a = 1.0
			_afterimage_timer = 0.0

func _compute_afterimage_z_index() -> int:
	var player_z: int = z_index
	if visual_node != null:
		player_z = maxi(player_z, visual_node.z_index)

	if phase_tiles_layer != null:
		var front_of_tile_z: int = phase_tiles_layer.z_index + 1
		# if player is already above the tile layer, stay behind the player but ahead of the tile
		if player_z > front_of_tile_z:
			return mini(front_of_tile_z, player_z - 1)
		return front_of_tile_z

	return player_z - 1

func _spawn_afterimage() -> void:
	if visual_node == null or get_parent() == null:
		return

	var tex: Texture2D = _get_current_frame_texture()
	if tex == null:
		return

	var ghost_z: int = _compute_afterimage_z_index()
	if visual_node.z_index <= ghost_z:
		visual_node.z_index = ghost_z + 1

	var ghost: Sprite2D = Sprite2D.new()
	ghost.texture = tex
	ghost.modulate = Color(visual_node.modulate.r, visual_node.modulate.g, visual_node.modulate.b, phase_alpha)
	ghost.z_index = ghost_z

	if visual_node is Sprite2D:
		var src_sprite: Sprite2D = visual_node as Sprite2D
		ghost.centered = src_sprite.centered
		ghost.offset = src_sprite.offset
		ghost.flip_h = src_sprite.flip_h
		ghost.flip_v = src_sprite.flip_v
		ghost.region_enabled = src_sprite.region_enabled
		ghost.region_rect = src_sprite.region_rect
		ghost.hframes = src_sprite.hframes
		ghost.vframes = src_sprite.vframes
		ghost.frame = src_sprite.frame
	elif visual_node is AnimatedSprite2D:
		var anim_sprite: AnimatedSprite2D = visual_node as AnimatedSprite2D
		ghost.centered = anim_sprite.centered
		ghost.offset = anim_sprite.offset
		ghost.flip_h = anim_sprite.flip_h
		ghost.flip_v = anim_sprite.flip_v

	get_parent().add_child(ghost)
	ghost.global_transform = visual_node.global_transform

	var start_y: float = ghost.global_position.y
	var base_rot: float = ghost.rotation
	var wave_sign: float = 1.0 if (_afterimage_index % 2 == 0) else -1.0
	_afterimage_index += 1

	# animate little thingis
	var fade_tween: Tween = ghost.create_tween()
	fade_tween.set_parallel(true)
	fade_tween.set_trans(Tween.TRANS_SINE)
	fade_tween.set_ease(Tween.EASE_IN_OUT)

	fade_tween.tween_property(ghost, "modulate:a", 0.0, afterimage_fade_duration).set_trans(Tween.TRANS_LINEAR)
	fade_tween.tween_property(
		ghost,
		"global_position:y",
		start_y + wave_sign * afterimage_wave_amplitude,
		afterimage_fade_duration
	)
	fade_tween.tween_property(
		ghost,
		"rotation",
		base_rot + deg_to_rad(wave_sign * afterimage_wave_tilt_deg),
		afterimage_fade_duration
	)

	fade_tween.chain().tween_callback(ghost.queue_free)

func _get_current_frame_texture() -> Texture2D:
	if visual_node is Sprite2D:
		return (visual_node as Sprite2D).texture
	elif visual_node is AnimatedSprite2D:
		var anim_sprite: AnimatedSprite2D = visual_node as AnimatedSprite2D
		if anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(anim_sprite.animation):
			return anim_sprite.sprite_frames.get_frame_texture(anim_sprite.animation, anim_sprite.frame)
	return null

func _set_phase_through_walls(enabled: bool) -> void:
	set_collision_mask_value(phase_through_layer, not enabled)

func _is_inside_tile_layer(layer: TileMapLayer, physics_layer_idx: int) -> bool:
	if layer == null or collision_shape == null or collision_shape.shape == null:
		return false
	return _collides_with_exact_tile_polygons(layer, physics_layer_idx)

func _collides_with_exact_tile_polygons(layer: TileMapLayer, physics_layer_idx: int) -> bool:
	if layer == null or collision_shape == null or collision_shape.shape == null:
		return false

	var sample_points: Array[Vector2] = _get_player_shape_sample_points()
	var checked_cells: Dictionary = {}

	for world_pt: Vector2 in sample_points:
		var layer_pt: Vector2 = layer.to_local(world_pt)
		var cell: Vector2i = layer.local_to_map(layer_pt)
		if checked_cells.has(cell):
			continue
		checked_cells[cell] = true

		var tile_data: TileData = layer.get_cell_tile_data(cell)
		if tile_data == null:
			continue

		var poly_count: int = tile_data.get_collision_polygons_count(physics_layer_idx)
		if poly_count <= 0:
			continue

		var cell_origin_in_layer: Vector2 = layer.map_to_local(cell)
		var tile_transform: Transform2D = Transform2D(0.0, cell_origin_in_layer)

		for p_idx: int in range(poly_count):
			var poly_local: PackedVector2Array = tile_data.get_collision_polygon_points(physics_layer_idx, p_idx)
			if poly_local.size() < 3:
				continue

			var poly_in_layer: PackedVector2Array = PackedVector2Array()
			poly_in_layer.resize(poly_local.size())
			for v_idx: int in range(poly_local.size()):
				poly_in_layer[v_idx] = tile_transform * poly_local[v_idx]

			# check if any sample point of the player's shape lies inside this exact polygon
			for pt: Vector2 in sample_points:
				var pt_in_layer: Vector2 = layer.to_local(pt)
				if Geometry2D.is_point_in_polygon(pt_in_layer, poly_in_layer):
					return true

	return false

func _get_player_shape_sample_points() -> Array[Vector2]:
	var points: Array[Vector2] = []
	if collision_shape == null or collision_shape.shape == null:
		return points

	var xform: Transform2D = collision_shape.global_transform
	var shape: Shape2D = collision_shape.shape

	if shape is RectangleShape2D:
		var half: Vector2 = (shape as RectangleShape2D).size * 0.5
		var local_pts: Array[Vector2] = [
			Vector2.ZERO,
			Vector2(-half.x, -half.y),
			Vector2(half.x, -half.y),
			Vector2(-half.x, half.y),
			Vector2(half.x, half.y),
			Vector2(0.0, -half.y),
			Vector2(0.0, half.y),
			Vector2(-half.x, 0.0),
			Vector2(half.x, 0.0),
		]
		for lp: Vector2 in local_pts:
			points.append(xform * lp)
	elif shape is CircleShape2D:
		var r: float = (shape as CircleShape2D).radius
		points.append(xform * Vector2.ZERO)
		for i: int in range(8):
			var angle: float = (TAU * float(i)) / 8.0
			points.append(xform * Vector2(cos(angle) * r, sin(angle) * r))
	elif shape is CapsuleShape2D:
		var cap: CapsuleShape2D = shape as CapsuleShape2D
		var r: float = cap.radius
		var half_h: float = maxf(cap.height * 0.5 - r, 0.0)
		points.append(xform * Vector2.ZERO)
		points.append(xform * Vector2(0.0, -half_h - r))
		points.append(xform * Vector2(0.0, half_h + r))
		points.append(xform * Vector2(-r, -half_h))
		points.append(xform * Vector2(r, -half_h))
		points.append(xform * Vector2(-r, half_h))
		points.append(xform * Vector2(r, half_h))
		points.append(xform * Vector2(-r, 0.0))
		points.append(xform * Vector2(r, 0.0))
	else:
		var rect: Rect2 = shape.get_rect()
		var local_pts: Array[Vector2] = [
			rect.get_center(),
			rect.position,
			Vector2(rect.end.x, rect.position.y),
			Vector2(rect.position.x, rect.end.y),
			rect.end,
		]
		for lp: Vector2 in local_pts:
			points.append(xform * lp)

	return points

func _get_last_pressed_axis() -> float:
	if _is_respawning or movement_locked:
		_move_dir = 0.0
		return 0.0

	# update direction only on new key presses
	if Input.is_action_just_pressed("move_left"):
		_move_dir = -1.0
	elif Input.is_action_just_pressed("move_right"):
		_move_dir = 1.0

	# stop when the currently active key is released instead of falling back
	if _move_dir < 0.0 and not Input.is_action_pressed("move_left"):
		_move_dir = 0.0
	elif _move_dir > 0.0 and not Input.is_action_pressed("move_right"):
		_move_dir = 0.0

	return _move_dir

func _update_state(direction: float) -> void:
	if _is_respawning:
		state = State.IMPACT if _waiting_hit_delay else State.DEAD
		return

	# read post-slide state so floor and velocity checks match the actual position
	var grounded: bool = is_on_floor()
	var is_turning_on_ground: bool = grounded and direction != 0.0 and signf(velocity.x) != 0.0 and signf(velocity.x) != signf(direction) and absf(velocity.x) > 1.0

	if _dash_timer > 0.0:
		_land_timer = 0.0
		state = State.DASH
	elif _wall_jump_timer > 0.0 and not grounded:
		_land_timer = 0.0
		state = State.WALL_JUMP
	elif not grounded:
		_land_timer = 0.0
		if velocity.y < 0.0:
			state = State.JUMP
		else:
			state = State.FALLING
	elif is_turning_on_ground:
		_land_timer = 0.0
		state = State.TURN
	elif _land_timer > 0.0:
		state = State.LAND
	elif absf(velocity.x) > 1.0:
		state = State.RUN
	else:
		state = State.IDLE
