extends CharacterBody2D

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var timer: Timer = $Timer
@onready var stuck_timer: Timer = Timer.new()
@export var code_editor : Node2D
@export var mark_scene : PackedScene

@onready var area_2d: Area2D = $Area2D
@onready var raycast: RayCast2D = $RayCast2D

const STEP = 48
const STUCK_TIMEOUT = 5.0
enum DIRECTION {LEFT, RIGHT, UP, DOWN}

var reset_pos
var direction = DIRECTION.UP
var is_moving = false
var target_pos = Vector2.ZERO
var is_stuck = false
var movement_aborted = false
var is_aborting = false
var in_dialog := false

func _ready() -> void:
	reset_pos = global_position
	
	add_child(stuck_timer)
	stuck_timer.one_shot = true
	stuck_timer.timeout.connect(_on_stuck_timeout)

func move_up(steps: int = 1):
	if steps <= 0 or steps > 10 or is_stuck or movement_aborted:
		return
	_execute_movement(Vector2(0, -1), steps, "move_up", DIRECTION.UP)

func move_down(steps: int = 1):
	if steps <= 0 or steps > 10 or is_stuck or movement_aborted:
		return
	_execute_movement(Vector2(0, 1), steps, "move_down", DIRECTION.DOWN)

func move_left(steps: int = 1):
	if steps <= 0 or steps > 10 or is_stuck or movement_aborted:
		return
	_execute_movement(Vector2(-1, 0), steps, "move_left", DIRECTION.LEFT)

func move_right(steps: int = 1):
	if steps <= 0 or steps > 10 or is_stuck or movement_aborted:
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
	
	stuck_timer.start(STUCK_TIMEOUT)

func _process(delta: float) -> void:
	if is_moving and global_position.distance_to(target_pos) < 1:
		global_position = target_pos
		velocity = Vector2.ZERO
		is_moving = false
		movement_aborted = false
		stuck_timer.stop()
	elif not is_moving and not is_stuck:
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
				print("Collision detected - aborting movement")
				_abort_movement_forcefully()
	else:
		velocity = Vector2.ZERO

func _on_stuck_timeout():
	if is_moving:
		print("Movement timeout - aborting")
		_abort_movement()

func _abort_movement():
	if is_aborting:
		return
	
	is_aborting = true
	is_moving = false
	movement_aborted = true
	is_stuck = true
	velocity = Vector2.ZERO
	stuck_timer.stop()
	
	_play_idle_animation()
	
	if code_editor and code_editor.has_method("abort_execution"):
		code_editor.abort_execution()
	
	is_aborting = false

func _abort_movement_forcefully():
	if is_aborting:
		return
	
	is_aborting = true
	is_moving = false
	movement_aborted = true
	is_stuck = true
	velocity = Vector2.ZERO
	stuck_timer.stop()
	
	_play_idle_animation()
	
	if code_editor and code_editor.has_method("_on_player_collision"):
		code_editor._on_player_collision()
	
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
	is_stuck = false
	is_moving = false
	movement_aborted = false
	is_aborting = false
	velocity = Vector2.ZERO
	stuck_timer.stop()
	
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
			_abort_movement_forcefully()
			print("stepped in puddle")
			break
			
#func _on_area_2d_area_entered(area: Area2D) -> void:
	#print(area)
	#if area.is_in_group("puddles"):
		#_abort_movement()
		#global_position = reset_pos
#func _abort_movement_forcefully() -> void:
	#movement_aborted = true
	##reset()
	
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
