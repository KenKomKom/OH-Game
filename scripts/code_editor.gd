extends Node2D

var player: CharacterBody2D
var is_executing = false
var should_abort = false
var current_movement_index = 0
var current_highlighted_line = -1
var line_mapping = []

@onready var code_box: CodeEdit = $CodeBox
@onready var debug_display: Panel = $DebugDisplay
@onready var run_button: Button = $RunButton
@onready var abort_button: Button = $AbortButton
@onready var clear_button: Button = $ClearButton

func _ready() -> void:
	player = get_parent().find_child("Player")
	print("player: ", player != null)
	
	if run_button:
		run_button.disabled = false
	
	if abort_button:
		abort_button.disabled = true
	
	if debug_display:
		debug_display.clear_logs()

	if clear_button:
		clear_button.disabled = false
func _on_run_button_pressed() -> void:
	if is_executing:
		if debug_display:
			debug_display.log_error("Still executing previous code")
		return

	reset()
	clear_all_highlights()
	
	if debug_display:
		debug_display.clear_logs()
		debug_display.log_info("Starting code execution...")
	
	if run_button:
		run_button.disabled = true
	
	if abort_button:
		abort_button.disabled = false
	
	if clear_button:
		clear_button.disabled = true
	var full_code = _get_code_from_editor()
	
	var validation = CodeExecutor.validate_code(full_code)
	if not validation.valid:
		print("code failed: ", validation.error)
		if debug_display:
			debug_display.log_error(validation.error)
		_enable_run_button()
		return
	
	await _execute_user_code(full_code)
	
	_enable_run_button()
	clear_all_highlights()

func _get_code_from_editor() -> String:
	var full_code = ""
	line_mapping.clear()
	
	for i in range(code_box.get_line_count()):
		var line = code_box.get_line(i)
		if not line.strip_edges().begins_with("#") and line.strip_edges() != "":
			full_code += line + "\n"
		else:
			full_code += line + "\n"
	
	return full_code

func _execute_user_code(code: String):
	should_abort = false
	current_movement_index = 0
	
	var result = await _safe_execute(code)
	
	if result.truncated and result.has("error_line"):
		var error_line = result.error_line
		if error_line < code_box.get_line_count():
			code_box.set_line_background_color(error_line, Color(0.8, 0.2, 0.2, 0.4))
			
			if debug_display:
				debug_display.log_error("invalid code at line " + str(error_line + 1))
				if error_line > 0:
					debug_display.log_warning("Executing valid code up to line " + str(error_line))
	
	if should_abort:
		if debug_display:
			debug_display.log_warning("Execution aborted by user")
		return
	
	if not result.success:
		if debug_display:
			debug_display.log_error(result.error)
		return
	
	if result.movements.size() == 0:
		if debug_display:
			debug_display.log_warning("No movements detected")
		return
	
	if debug_display:
		debug_display.log_info("Found " + str(result.movements.size()) + " movements to execute")
	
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
			if debug_display:
				debug_display.log_warning("Execution aborted")
			break
			
		current_movement_index = i
		var movement = movements[i]
		var method = movement.get("method", "")
		var steps = movement.get("steps", 1)
		var line_num = movement.get("line", -1)
		
		if not is_instance_valid(player):
			should_abort = true
			if debug_display:
				debug_display.log_error("Player instance is invalid")
			break
		
		if player.is_movement_aborted():
			should_abort = true
			if debug_display:
				debug_display.log_error("Movement was aborted")
			break
		
		if line_num >= 0:
			highlight_line(line_num)
		
		if debug_display:
			debug_display.log_executing(i, movements.size(), method, steps, line_num)
		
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
			if debug_display:
				debug_display.log_warning("Execution stopped")
			break
		
		if line_num >= 0:
			clear_highlight(line_num)
			
		await get_tree().create_timer(0.1).timeout
	
	is_executing = false
	print("executed ", current_movement_index + 1, " movements")
	
	if not should_abort:
		if debug_display:
			debug_display.log_success("All movements completed successfully!")

func wait_for_movement_complete():
	var max_wait = 10.0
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

func _on_player_collision():
	if is_executing and debug_display:
		debug_display.log_collision()

func abort_execution():
	print("abort exec by user")
	should_abort = true
	is_executing = false
	
	if is_instance_valid(player):
		player.abort_movement()
	
	if debug_display:
		debug_display.log_warning("Execution aborted by user")

func reset():
	if is_instance_valid(player):
		player.reset()
	is_executing = false
	should_abort = false
	current_movement_index = 0

func _enable_run_button():
	if run_button:
		run_button.disabled = false
	if abort_button:
		abort_button.disabled = true
	if clear_button:
		clear_button.disabled = false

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

func _on_abort_button_pressed() -> void:
	abort_execution()

func _on_clear_button_pressed() -> void:
	code_box.text = ""
