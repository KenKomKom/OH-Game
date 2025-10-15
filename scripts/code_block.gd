
extends Node2D

@onready var code_label: Label = $CodeLabel
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@export var code_text := "" 
var code_editor
var grabbed = false
var original_pos: Vector2
var is_hovered := false
func _ready() -> void:
	original_pos = global_position
	code_label.text = code_text
func _input(event: InputEvent) -> void:
	if Input.is_action_just_released("click") and code_editor != null and grabbed:
		grabbed = false
		GlobalVar.is_grabbing = false
		write_code()
		animation_player.play("write_code")
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and not event.pressed and grabbed:
		grabbed = false
		GlobalVar.is_grabbing = false
		
func _on_input_event(viewport: Node, event: InputEvent, shape_idx: int) -> void:
	if Input.is_action_just_pressed("click") and not GlobalVar.is_grabbing:
		grabbed = true
		GlobalVar.is_grabbing = true
		
func _physics_process(delta: float) -> void:
	if animation_player.is_playing():
		return
	if grabbed:
		global_position = lerp(global_position, get_global_mouse_position(), 25 * delta)
	elif code_editor == null or not grabbed:
		global_position = lerp(global_position, original_pos, 10 * delta)

	if not grabbed and not is_hovered:
		shrink()
	


func _on_mouse_entered() -> void:
	is_hovered = true
	if not GlobalVar.is_grabbing:
		expand()
func _on_mouse_exited() -> void:
	is_hovered = false

func shrink():
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE, 0.1).set_trans(Tween.TRANS_SINE)

func expand():
	var tween = create_tween()
	tween.tween_property(self, "scale", Vector2.ONE * 1.2, 0.1).set_trans(Tween.TRANS_SINE)


func _on_area_entered(area: Area2D) -> void:
	code_editor = area.get_parent()
	var code_box = code_editor.find_child("CodeBox")
	code_box.selecting_enabled = false


func _on_area_exited(area: Area2D) -> void:
	if area.get_parent() == code_editor:
		var code_box = code_editor.find_child("CodeBox")
		code_editor = null
		code_box.selecting_enabled = true
		
func write_code():
	if code_editor != null:
		var code_box = code_editor.code_box
		if (code_box != null):
			var indentation = get_required_indentation(code_box.text)
			
			var text_to_write = indentation + code_text
			
			code_editor.write_code(text_to_write)
			code_editor = null

func reset_pos():
	global_position = original_pos
	animation_player.play("reset")

func get_required_indentation(current_code: String):
	if current_code.strip_edges().is_empty():
		return ""

	var lines = current_code.split("\n")
	var last_line = ""

	for i in range(lines.size() - 1, -1, -1):
		if not lines[i].strip_edges().is_empty():
			last_line = lines[i]
			break
	
	if last_line.is_empty():
		return ""

	var base_indent = ""
	for char in last_line:
		if char == ' ' or char == '\t':
			base_indent += char
		else:
			break 
	
	var trimmed_line = last_line.strip_edges()
	if trimmed_line.ends_with(":") and not code_text == "else:":
		return base_indent + "\t" 
	return base_indent
	
