extends Node2D

var player: CharacterBody2D
var is_executing = false
var should_abort = false
var current_movement_index = 0
var current_highlighted_line = -1

const STUCK_TIMEOUT = 5.0

@onready var code_box: CodeEdit = $CodeBox
@onready var debug_label: Label = $DebugLabel
@onready var run_button: Button = $RunButton
@onready var clear_button: Button = $ClearButton

func _ready() -> void:
	player = get_parent().find_child("Player")
	print("player: ", player != null)
	
	if debug_label:
		debug_label.visible = false
	
	if run_button:
		run_button.disabled = false
	if clear_button:
		clear_button.disabled = false
func _on_run_button_pressed() -> void:
	if is_executing:
		show_error("Still executing previous code")
		return

	hide_error()
	reset()
	clear_all_highlights()
	
	if run_button:
		run_button.disabled = true
	if clear_button:
		clear_button.disabled = true
	var full_code = _get_code_from_editor()
	
	var validation = CodeExecutor.validate_code(full_code)
	if not validation.valid:
		print("code failed: ", validation.error)
		show_error(validation.error)
		_enable_run_button()
		return
	
	await _execute_user_code(full_code)
	
	_enable_run_button()
	clear_all_highlights()

func _get_code_from_editor() -> String:
	var full_code = ""
	for i in range(code_box.get_line_count()):
		var line = code_box.get_line(i)
		if not line.strip_edges().begins_with("#") and line.strip_edges() != "":
			full_code += line + "\n"
	return full_code

func _execute_user_code(code: String):
	should_abort = false
	current_movement_index = 0
	
	var result = await _safe_execute(code)
	
	if should_abort:
		show_error("stuck")
		return
	
	if not result.success:
		show_error(result.error)
		return
	
	if result.movements.size() == 0:
		show_error("no movements")
		return
	
	show_success()
	
	await execute_movements(result.movements)

func _safe_execute(code: String) -> Dictionary:
	var current_world_state = {
		"is_puddle_ahead": player.is_puddle_ahead()
	}
	
	var result = await CodeExecutor.execute_code(code, current_world_state)
	await get_tree().process_frame
	return result

func highlight_line(line_number: int):
	if code_box and line_number >= 0 and line_number < code_box.get_line_count():
		if current_highlighted_line >= 0:
			code_box.set_line_background_color(current_highlighted_line, Color.TRANSPARENT)
		
		current_highlighted_line = line_number
		code_box.set_line_background_color(line_number, Color(1.0, 0.84, 0.0, 0.3))

func clear_highlight(line_number: int):
	if code_box and line_number >= 0 and line_number < code_box.get_line_count():
		code_box.set_line_background_color(line_number, Color(0.2, 0.8, 0.2, 0.2))

func clear_all_highlights():
	if code_box:
		for i in range(code_box.get_line_count()):
			code_box.set_line_background_color(i, Color.TRANSPARENT)
		current_highlighted_line = -1

func execute_movements(movements: Array):
	is_executing = true
	should_abort = false
	
	for i in range(movements.size()):
		if should_abort:
			print("aborting exec", i)
			show_error("stuck")
			break
			
		current_movement_index = i
		var movement = movements[i]
		var method = movement.get("method", "")
		var steps = movement.get("steps", 1)
		var line_num = movement.get("line", -1)
		
		if not is_instance_valid(player):
			should_abort = true
			show_error("stuck")
			break
		
		if player.is_movement_aborted():
			should_abort = true
			show_error("stuck")
			break
		
		if line_num >= 0:
			highlight_line(line_num)
		
		print("executing movement ", i + 1, "/", movements.size(), ": ", method, "(", steps, ") at line ", line_num)
		
		match method:
			"move_up":
				player.move_up(steps)
			"move_down":
				player.move_down(steps)
			"move_left":
				player.move_left(steps)
			"move_right":
				player.move_right(steps)
			"interact":
				player.interact()
			_:
				continue
		
		await wait_for_movement_complete()
		
		if is_instance_valid(player) and is_instance_valid(player.area_2d):
			var area = player.area_2d
			var temp = []
			if (area.get_overlapping_areas().size() > 0):
				player.check_overlapping_areas()
		if should_abort or (is_instance_valid(player) and player.is_movement_aborted()):
			should_abort = true
			print("aborted")
			show_error("stuck")
			break
		
		if line_num >= 0:
			clear_highlight(line_num)
			
		await get_tree().create_timer(0.1).timeout
	
	is_executing = false
	print("executed ", current_movement_index + 1, " movements")
	
	if not should_abort:
		show_success()

func wait_for_movement_complete():
	var max_wait = STUCK_TIMEOUT + 2.0
	var elapsed = 0.0
	var check_interval = 0.1
	if is_instance_valid(player) and player.in_dialog:
		await Dialogic.timeline_ended
	
	while (is_instance_valid(player) and 
		   player.is_moving and 
		   not player.is_movement_aborted() and 
		   elapsed < max_wait and 
		   not should_abort):
		
		await get_tree().create_timer(check_interval).timeout
		elapsed += check_interval
		
		if player.is_movement_aborted():
			should_abort = true
			break
	
	if elapsed >= max_wait:
		should_abort = true
		if is_instance_valid(player):
			player._abort_movement_forcefully()

func _on_player_collision():
	if is_executing:
		should_abort = true
		is_executing = false
		show_error("collision detected")

func abort_execution():
	print("abort exec")
	should_abort = true
	is_executing = false

func reset():
	if is_instance_valid(player):
		player.reset()
	is_executing = false
	should_abort = false
	current_movement_index = 0

func show_error(error_message: String):
	print("ERROR: ", error_message)
	
	if debug_label:
		debug_label.text = "❌ ERROR: " + error_message
		debug_label.visible = true
		var tween = create_tween()
		tween.tween_property(debug_label, "modulate:a", 1.0, 0.2).from(0.0)

func hide_error():
	if debug_label:
		debug_label.visible = false

func _enable_run_button():
	if run_button:
		run_button.disabled = false
	if clear_button:
		clear_button.disabled = false
func show_success():
	print("SUCCESS: Code executed successfully")
	
	if debug_label:
		debug_label.text = "✅ SUCCESS: Code executed!"
		debug_label.visible = true
		var tween = create_tween()
		tween.tween_property(debug_label, "modulate:a", 1.0, 0.2).from(0.0)

func write_code(code_text: String):
	if code_box.text !=  "":
		code_box.text += "\n"
	code_box.text += code_text
	code_box.selecting_enabled = true
	move_caret_to_end()
	
func move_caret_to_end():
	var texts = code_box.text.split("\n")
	code_box.set_caret_line(texts.size())
	var last_line = texts[texts.size() - 1]
	code_box.set_caret_column(last_line.length())



func _on_clear_button_pressed() -> void:
	code_box.text = ""
