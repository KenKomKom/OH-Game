extends Node

var _level = 1

# Other function call this function when player wins
signal player_win_level(num_of_commands)

# All export have to be 3 elements long
# Each element is the lowest lines of codes available (inclusize) to achieve the star
@export var level_1_benchmark := [5,7,100]
@export var level_2_benchmark := [5,7,100]
@export var level_3_benchmark := [5,7,100]

func _ready() -> void:
	player_win_level.connect(get_points)

func get_points(num_of_commands: int) -> void:
	var star := 0
	if _level == 1:
		for minimum in level_1_benchmark:
			if num_of_commands < minimum:
				star+=1
	elif _level == 2:
		for minimum in level_2_benchmark:
			if num_of_commands < minimum:
				star+=1
	elif _level == 3:
		for minimum in level_3_benchmark:
			if num_of_commands < minimum:
				star+=1
	_show_points_screen(star)

func _show_points_screen(star) -> void:
	_level += 1
	TransitionManager.to_level_win_screen(star)
