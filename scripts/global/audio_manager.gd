# This script is used on a global scene
# Use AudioManager.methodName to use the functions here
extends Node

@onready var _dedicated_walk_audio_player = $dedicated_walk
@onready var _dedicated_background_audio_player = $dedicated_background
@onready var _usable_audios = $Node

# decible normally is 0
# pitch normally is 1
func play_audio(path_to_file: String, decible := 0.0 , pitch := 1.0):
	var usable_audios_children = _usable_audios.get_children()
	var audio_resource := load(path_to_file)
	for speaker in usable_audios_children:
		if not speaker.playing:
			speaker.pitch_scale = pitch
			speaker.volume_db = decible
			speaker.stream = audio_resource
			speaker.play()

# Call on player move
# enable_shift is used to make walking sound not monotonous
func play_walk_audio(enable_shift := true):
	if _dedicated_walk_audio_player.playing:
		return
	if enable_shift:
		_dedicated_walk_audio_player.pitch_scale = randf_range(0.7,1.3)
		_dedicated_walk_audio_player.volume_db = randf_range(-0.8, 0.8)
	_dedicated_walk_audio_player.play()

# Use this to play background audios
func play_background_audio(path_to_file: String, decible := 0.0):
	var audio_resource := load(path_to_file)
	if _dedicated_walk_audio_player.playing:
		# fade out audio
		var tween := create_tween()
		tween.tween_property(_dedicated_background_audio_player, "volume_db", -30.0, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tween.finished
		_dedicated_walk_audio_player.volume_db = decible
		_dedicated_background_audio_player.stream = audio_resource
		_dedicated_background_audio_player.play()
		tween = create_tween()
		#fade in audio
		tween.tween_property(_dedicated_background_audio_player, "volume_db", decible, 0.7).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
		await tween.finished
		return
	_dedicated_walk_audio_player.volume_db = decible
	_dedicated_background_audio_player.stream = audio_resource
	_dedicated_background_audio_player.play()
