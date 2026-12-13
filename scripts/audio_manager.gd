extends Node

@export var sfx_bus: StringName = &"SFX"
@export var music_bus: StringName = &"Music"
@export var max_sfx_players: int = 12

const mus_jestmate: AudioStream = preload("res://music/JestMate.ogg")
const mus_check: AudioStream = preload("res://music/Check.ogg")
const mus_intro: AudioStream = preload("res://music/Intro.ogg")

const sfx_dash: AudioStream = preload("res://sounds/snd_edited_dash_by_cat-fox_and_woodbetweenstudio.ogg")
const sfx_walk: AudioStream = preload("res://sounds/snd_edited_footsteps_by_shaunhillyard.ogg")
const sfx_impact: AudioStream = preload("res://sounds/snd_edited_impact_by_oliberes_lucasbackground_packsmithy_and_qvantor.ogg")
const sfx_sansport: AudioStream = preload("res://sounds/snd_edited_transport_by_qvantor_cat-fox_and_oddwaveaudio.ogg")
const sfx_pick: AudioStream = preload("res://sounds/snd_pick-up_by_matustrm.wav")
const sfx_jump: AudioStream = preload("res://sounds/snd_jump.ogg")

var _sfx_players: Array[AudioStreamPlayer] = []
var _named_sfx_players: Dictionary = {} # StringName -> AudioStreamPlayer
var _last_sfx_id: StringName = &""
var _last_sfx_stream: AudioStream = null
var _active_loop_id: StringName = &""
var _active_loop_player: AudioStreamPlayer
var _music_player: AudioStreamPlayer

func _ready() -> void:
	for i: int in range(maxi(max_sfx_players, 1)):
		var p: AudioStreamPlayer = AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		p.bus = sfx_bus
		add_child(p)
		_sfx_players.append(p)

	_active_loop_player = AudioStreamPlayer.new()
	_active_loop_player.name = "LoopSfxPlayer"
	_active_loop_player.bus = sfx_bus
	add_child(_active_loop_player)

	_music_player = AudioStreamPlayer.new()
	_music_player.name = "MusicPlayer"
	_music_player.bus = music_bus
	add_child(_music_player)

func play_sfx(stream: AudioStream, id: StringName = &"", volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if stream == null:
		return

	var same_as_last: bool = false
	if id != &"":
		same_as_last = (_last_sfx_id == id)
	else:
		same_as_last = (_last_sfx_id == &"" and _last_sfx_stream == stream)

	if same_as_last:
		if id != &"" and is_playing(id):
			return
		if id == &"":
			for p: AudioStreamPlayer in _sfx_players:
				if p.playing and p.stream == stream:
					return

	_last_sfx_id = id
	_last_sfx_stream = stream

	var player: AudioStreamPlayer = _acquire_sfx_player(id)
	_configure_loop_flag(stream, false)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()

func play_sfx_force(stream: AudioStream, id: StringName = &"", volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if stream == null:
		return

	var player: AudioStreamPlayer = _acquire_sfx_player(id)
	_configure_loop_flag(stream, false)
	player.stream = stream
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()

func play_loop(id: StringName, stream: AudioStream, volume_db: float = 0.0, pitch_scale: float = 1.0) -> void:
	if id == &"" or stream == null:
		return

	if _active_loop_id == id and _active_loop_player.playing and _active_loop_player.stream == stream:
		_active_loop_player.volume_db = volume_db
		_active_loop_player.pitch_scale = pitch_scale
		return

	if _active_loop_player.playing:
		_active_loop_player.stop()

	_active_loop_id = id
	_configure_loop_flag(stream, true)
	_active_loop_player.stream = stream
	_active_loop_player.volume_db = volume_db
	_active_loop_player.pitch_scale = pitch_scale
	_active_loop_player.play()

func stop(id: StringName) -> void:
	if id == &"":
		return

	if _active_loop_id == id:
		_active_loop_player.stop()
		_active_loop_id = &""

	if _named_sfx_players.has(id):
		var p: AudioStreamPlayer = _named_sfx_players[id]
		if is_instance_valid(p):
			p.stop()
		_named_sfx_players.erase(id)

func stop_loop() -> void:
	_active_loop_player.stop()
	_active_loop_id = &""

func is_playing(id: StringName) -> bool:
	if id == &"":
		return false
	if _active_loop_id == id and _active_loop_player.playing:
		return true
	if _named_sfx_players.has(id) and is_instance_valid(_named_sfx_players[id]):
		return (_named_sfx_players[id] as AudioStreamPlayer).playing
	return false

func stop_all_sfx() -> void:
	stop_loop()
	for p: AudioStreamPlayer in _sfx_players:
		p.stop()
	_named_sfx_players.clear()

func play_music(stream: AudioStream, volume_db: float = 0.0, restart_if_same: bool = false) -> void:
	if stream == null:
		return
	if not restart_if_same and _music_player.stream == stream and _music_player.playing:
		_music_player.volume_db = volume_db
		return

	_configure_loop_flag(stream, true)
	_music_player.stream = stream
	_music_player.volume_db = volume_db
	_music_player.play()

func stop_music() -> void:
	_music_player.stop()

func pause_music(paused: bool = true) -> void:
	_music_player.stream_paused = paused

func _acquire_sfx_player(id: StringName) -> AudioStreamPlayer:
	if id != &"":
		if _named_sfx_players.has(id) and is_instance_valid(_named_sfx_players[id]):
			return _named_sfx_players[id]
		var named_player: AudioStreamPlayer = _get_free_sfx_player()
		_named_sfx_players[id] = named_player
		return named_player
	return _get_free_sfx_player()

func _get_free_sfx_player() -> AudioStreamPlayer:
	for p: AudioStreamPlayer in _sfx_players:
		if not p.playing:
			return p
	return _sfx_players[0]

func _configure_loop_flag(stream: AudioStream, should_loop: bool) -> void:
	if stream is AudioStreamWAV:
		(stream as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD if should_loop else AudioStreamWAV.LOOP_DISABLED
	elif stream is AudioStreamOggVorbis:
		(stream as AudioStreamOggVorbis).loop = should_loop
	elif stream is AudioStreamMP3:
		(stream as AudioStreamMP3).loop = should_loop
