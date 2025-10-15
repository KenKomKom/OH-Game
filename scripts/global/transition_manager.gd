extends CanvasLayer

var circle_shader_material: ShaderMaterial
@onready var color_rect: ColorRect = $ColorRect
var transition_active = false

signal transition_halfway 
signal transition_complete  

func _ready() -> void:
	circle_shader_material = color_rect.material
	_update_size()
	get_tree().root.size_changed.connect(_update_size)

func _update_size():
	var viewport_size = get_viewport().get_visible_rect().size
	color_rect.size = viewport_size
	color_rect.position = Vector2.ZERO

func iris_transition(player_position: Vector2, callback: Callable):
	if transition_active:
		return
	
	transition_active = true
	var viewport_size = get_viewport().get_visible_rect().size
	
	var camera = get_viewport().get_camera_2d()
	var screen_pos: Vector2
	
	if camera:
		var canvas_transform = get_viewport().get_canvas_transform()
		screen_pos = canvas_transform * player_position
		screen_pos.x /= viewport_size.x
		screen_pos.y /= viewport_size.y
	else:
		screen_pos = Vector2(0.5, 0.5)
	
	circle_shader_material.set_shader_parameter("circle_position", screen_pos)
	
	var tween = create_tween()
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.set_trans(Tween.TRANS_CUBIC)
	
	circle_shader_material.set_shader_parameter("circle_size", 1.5)
	
	tween.tween_method(
		func(value): circle_shader_material.set_shader_parameter("circle_size", value),
		1.5,
		0.0,
		0.5  
	)
	
	tween.tween_callback(func(): transition_halfway.emit())
	tween.tween_callback(callback)  
	tween.tween_interval(0.5) 
	tween.tween_callback(func(): _update_player_position(player_position))
	
	tween.tween_method(
		func(value): circle_shader_material.set_shader_parameter("circle_size", value),
		0.0,
		1.5,
		0.5  
	)
	
	tween.tween_callback(func(): 
		transition_active = false
		transition_complete.emit()
	)

func _update_player_position(player_node_path):
	var viewport_size = get_viewport().get_visible_rect().size
	var camera = get_viewport().get_camera_2d()
	
	if camera and is_instance_valid(player_node_path):
		var player_pos = player_node_path
		if player_pos is Node2D:
			player_pos = player_pos.global_position
		
		var canvas_transform = get_viewport().get_canvas_transform()
		var screen_pos = canvas_transform * player_pos
		screen_pos.x /= viewport_size.x
		screen_pos.y /= viewport_size.y
		circle_shader_material.set_shader_parameter("circle_position", screen_pos)

func trigger_puddle_transition(player: Node2D):
	iris_transition(player.global_position, func():
		if player and player.has_method("reset"):
			player.reset()
		_update_player_position(player)
	)

func to_level_win_screen(num_of_star):
	#TODO
	pass
