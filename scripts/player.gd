extends CharacterBody2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var timer: Timer = $Timer
@export var code_editor : Node2D
@export var mark_scene : PackedScene

@onready var area_2d: Area2D = $Area2D
@onready var raycast: RayCast2D = $RayCast2D

const STEP = 48
enum DIRECTION {LEFT, RIGHT, UP, DOWN}

var reset_pos
var direction = DIRECTION.UP
var is_moving = false
var target_pos = Vector2.ZERO
var movement_aborted = false
var is_aborting = false
var in_dialog := false


func set_movement(command: String):
	is_moving = true
	velocity = Vector2.ZERO
	var steps = 1
	
	var directions = {
		"up": {"offset": 15, "vec": Vector2(0, -1), "anim": "move_up"},
		"left": {"offset": 17, "vec": Vector2(-1, 0), "anim": "move_left"},
		"right": {"offset": 18, "vec": Vector2(1, 0), "anim": "move_right"},
		"down": {"offset": 17, "vec": Vector2(0, 1), "anim": "move_down"},
	}
	
	for dir in directions.keys():
		if command.contains(dir):
			var start = directions[dir]["offset"]
			var step_str = command.substr(start, command.length() - (start + 1))
			if step_str != "":
				steps = int(step_str)
			
			match dir:
				"up": direction = DIRECTION.UP
				"left": direction = DIRECTION.LEFT
				"right": direction = DIRECTION.RIGHT
				"down": direction = DIRECTION.DOWN
			
			var dir_vec: Vector2 = directions[dir]["vec"]
			velocity = dir_vec * STEP * steps
			sprite.play(directions[dir]["anim"])
			AudioManager.play_walk_audio()
			break
	
	target_pos = global_position + velocity
	create_mark(target_pos)

func _ready() -> void:
	reset_pos = global_position

func move_up(steps: int = 1):
	if steps <= 0 or steps > 10 or movement_aborted:
		return
	_execute_movement(Vector2(0, -1), steps, "move_up", DIRECTION.UP)

func move_down(steps: int = 1):
	if steps <= 0 or steps > 10 or movement_aborted:
		return
	_execute_movement(Vector2(0, 1), steps, "move_down", DIRECTION.DOWN)

func move_left(steps: int = 1):
	if steps <= 0 or steps > 10 or movement_aborted:
		return
	_execute_movement(Vector2(-1, 0), steps, "move_left", DIRECTION.LEFT)

func move_right(steps: int = 1):
	if steps <= 0 or steps > 10 or movement_aborted:
		return
	_execute_movement(Vector2(1, 0), steps, "move_right", DIRECTION.RIGHT)

func _execute_movement(dir_vec: Vector2, steps: int, anim_name: String, dir: DIRECTION):
	is_moving = true
	movement_aborted = false
	direction = dir
	velocity = dir_vec * STEP * steps
	sprite.play(anim_name)
	target_pos = global_position + velocity
	create_mark(target_pos)

func _process(delta: float) -> void:
	if is_moving and global_position.distance_to(target_pos) < 1:
		global_position = target_pos
		velocity = Vector2.ZERO
		is_moving = false
		movement_aborted = false
	elif not is_moving:
		match direction:
			DIRECTION.UP:
				sprite.play("idle_up")
			DIRECTION.LEFT:
				sprite.play("idle_left")	
			DIRECTION.RIGHT:
				sprite.play("idle_right")
			DIRECTION.DOWN:
				sprite.play("idle_down")

func _physics_process(delta: float) -> void:
	match direction:
		DIRECTION.UP:
			raycast.target_position = Vector2(0, -STEP / 3) #TODO ini bagi 3 karna scale 3, karna temp asset char 16px
		DIRECTION.DOWN:
			raycast.target_position = Vector2(0, STEP / 3)
		DIRECTION.LEFT:
			raycast.target_position = Vector2(-STEP / 3, 0 / 3)
		DIRECTION.RIGHT:
			raycast.target_position = Vector2(STEP / 3, 0 / 3)

	raycast.force_raycast_update()
	if is_moving and not movement_aborted:
		var move_dir = (target_pos - global_position).normalized()
		velocity = move_dir * STEP * 3
		var collision = move_and_slide()
		
		if get_slide_collision_count() > 0:
			var current_pos = global_position
			await get_tree().process_frame
			if is_moving and global_position.distance_to(current_pos) < 0.5:
				if code_editor and code_editor.has_method("_on_player_collision"):
					code_editor._on_player_collision()
	else:
		velocity = Vector2.ZERO

func abort_movement():
	if is_aborting:
		return
	
	is_aborting = true
	is_moving = false
	movement_aborted = true
	velocity = Vector2.ZERO
	
	_play_idle_animation()
	
	is_aborting = false

func _play_idle_animation():
	match direction:
		DIRECTION.UP:
			sprite.play("idle_up")
		DIRECTION.LEFT:
			sprite.play("idle_left")	
		DIRECTION.RIGHT:
			sprite.play("idle_right")
		DIRECTION.DOWN:
			sprite.play("idle_down")

func reset():
	global_position = reset_pos
	clear_marks()
	is_moving = false
	movement_aborted = false
	is_aborting = false
	velocity = Vector2.ZERO
	
	_play_idle_animation()
	
func create_mark(target_pos):
	var mark = mark_scene.instantiate()
	mark.global_position = target_pos
	get_parent().find_child("Marks").add_child(mark)

func clear_marks():
	var marks = get_parent().find_child("Marks")
	for mark in marks.get_children():
		mark.queue_free()

func is_movement_aborted() -> bool:
	return movement_aborted

func check_ahead() -> String:
	if raycast.is_colliding():
		var collider = raycast.get_collider()
		if collider.is_in_group("puddles"):
			return "puddle"
	return "clear"
	
func is_puddle_ahead() -> bool:
	return check_ahead() == "puddle"

func check_overlapping_areas():
	var areas = area_2d.get_overlapping_areas()
	for area in areas:
		if area.is_in_group("puddles"):
			TransitionManager.trigger_puddle_transition(self)
			print("stepped in puddle")
			break
			
	
func interact():
	if raycast.is_colliding():
		var collider = raycast.get_collider()
		if collider is Interactable:
			print("a")
			collider.interact()
			in_dialog = true
			await Dialogic.timeline_ended
			in_dialog = false
		else:
			print("Tidak ada yang bisa diajak interaksi di depan.")
