extends Node

var player_methods = ["move_up", "move_down", "move_left", "move_right"]
var is_executing = false

const MAX_LOOP_ITERATIONS = 1000

# ============================================================
# = MAIN EXECUTION FUNCTION
# ============================================================
func execute_code(code: String, world_state: Dictionary = {}) -> Dictionary:
	var result = {
		"success": false,
		"movements": [],
		"error": "",
		"truncated": false,
		"valid_code": code,
		"error_line": -1
	}
	
	if is_executing:
		result.error = "invalid code"
		return result
	
	var truncate_result = scan_and_truncate_code(code)
	var clean_code = truncate_result.code
	result.truncated = truncate_result.truncated
	result.valid_code = clean_code
	result.error_line = truncate_result.error_line
	
	if clean_code.strip_edges() == "":
		result.error = "invalid code"
		return result
	
	var safety_check = validate_code(clean_code)
	if not safety_check.valid:
		result.error = safety_check.error
		return result
	
	var annotated_code = _highlighter_lines(clean_code)
	
	var protected_code = loop_protection(annotated_code)
	
	var exec_result = _execute_sync(protected_code, world_state)
	
	if exec_result == null:
		result.error = "invalid code"
		return result
	
	if exec_result.has("has_error") and exec_result.has_error:
		result.success = false
		result.error = exec_result.get("error", "invalid code")
	else:
		result.success = true
		result.movements = exec_result.movements

		if result.movements.size() > 1000:
			result.success = false
			result.error = "too many movements"
	
	return result

# ============================================================
# = LOOP PROTECTION
# ============================================================
func loop_protection(code: String) -> String:
	var lines = code.split("\n")
	var result = []
	var loop_counter_id = 0
	
	for i in range(lines.size()):
		var line = lines[i]
		var stripped = line.strip_edges()
		var indent = _get_indent(line)
		
		if stripped.begins_with("for "):
			var counter_var = "__loop_counter_" + str(loop_counter_id)
			loop_counter_id += 1
			
			result.append(indent + "var " + counter_var + " = 0")
			result.append(line)
			result.append(indent + "\t" + counter_var + " += 1")
			result.append(indent + "\tif " + counter_var + " > " + str(MAX_LOOP_ITERATIONS) + ":")
			result.append(indent + "\t\tbreak")
			continue
		
		if stripped.begins_with("while "):
			var counter_var = "__loop_counter_" + str(loop_counter_id)
			loop_counter_id += 1
			
			result.append(indent + "var " + counter_var + " = 0")
			result.append(line)
			result.append(indent + "\t" + counter_var + " += 1")
			result.append(indent + "\tif " + counter_var + " > " + str(MAX_LOOP_ITERATIONS) + ":")
			result.append(indent + "\t\tbreak")
			continue
		
		result.append(line)
	
	return "\n".join(result)

# ============================================================
# = HELPER: GET INDENTATION LEVEL
# ============================================================
func _get_indent(line: String) -> String:
	var indent = ""
	for c in line:
		if c == ' ' or c == '\t':
			indent += c
		else:
			break
	return indent

# ============================================================
# = CORE: EXECUTE USER CODE
# ============================================================
func _execute_sync(code: String, world_state: Dictionary = {}) -> Dictionary:
	var has_func = code.contains("func ")
	
	var script = GDScript.new()
	var wrapped_code = ""

	if has_func:
		var indented_code = indent_code(code, 1)
		wrapped_code = """
extends Node

class PlayerProxy:
	var movements = []
	var has_error = false
	var error_message = ""
	var iteration_count = 0
	var max_iterations = 10000
	var world_state = {}
	
	func move_up(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_up"):
			return
		movements.append({"method": "move_up", "steps": steps, "line": _line})
	
	func move_down(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_down"):
			return
		movements.append({"method": "move_down", "steps": steps, "line": _line})
	
	func move_left(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_left"):
			return
		movements.append({"method": "move_left", "steps": steps, "line": _line})
	
	func move_right(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_right"):
			return
		movements.append({"method": "move_right", "steps": steps, "line": _line})
	
	func interact():
		movements.append({"method": "interact"})
	
	func _check_iterations():
		iteration_count += 1
		if iteration_count > max_iterations:
			has_error = true
			error_message = "invalid code"
	
	func _validate_steps(steps: int, method_name: String) -> bool:
		if typeof(steps) != TYPE_INT:
			has_error = true
			error_message = "Invalid code: steps must be an integer"
			return false
		if steps < 1 or steps > 10:
			has_error = true
			error_message = "Invalid parameter: " + method_name + " only accepts steps between 1-10"
			return false
		return true
	
	func is_puddle_ahead() -> bool:
		return world_state.get("is_puddle_ahead", false)

class UserCode:
	var player
	
	func _init(player_proxy):
		player = player_proxy
	
%s

func execute():
	var player_proxy = PlayerProxy.new()
	player_proxy.world_state = %s 
	var user_code = UserCode.new(player_proxy)
	var result_data = {"movements": [], "error": "", "has_error": false}
	
	if user_code.has_method("main"):
		user_code.main()
	
	if player_proxy.has_error:
		result_data.has_error = true
		result_data.error = player_proxy.error_message
	else:
		result_data.movements = player_proxy.movements
	
	return result_data
""" 
		wrapped_code = wrapped_code % [indented_code, str(world_state)]

	else:
		var indented_code = indent_code(code, 1)
		wrapped_code = """
extends Node

class PlayerProxy:
	var movements = []
	var has_error = false
	var error_message = ""
	var iteration_count = 0
	var max_iterations = 10000
	var world_state = {}

	func move_up(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_up"):
			return
		movements.append({"method": "move_up", "steps": steps, "line": _line})
	
	func move_down(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_down"):
			return
		movements.append({"method": "move_down", "steps": steps, "line": _line})
	
	func move_left(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_left"):
			return
		movements.append({"method": "move_left", "steps": steps, "line": _line})
	
	func move_right(steps: int = 1, _line: int = -1):
		_check_iterations()
		if not _validate_steps(steps, "move_right"):
			return
		movements.append({"method": "move_right", "steps": steps, "line": _line})
	
	func interact():
		movements.append({"method": "interact"})
	
	func _check_iterations():
		iteration_count += 1
		if iteration_count > max_iterations:
			has_error = true
			error_message = "invalid code"
	
	func _validate_steps(steps: int, method_name: String) -> bool:
		if typeof(steps) != TYPE_INT:
			has_error = true
			error_message = "Invalid code: steps must be an integer"
			return false
		if steps < 1 or steps > 10:
			has_error = true
			error_message = "Invalid parameter: " + method_name + " only accepts steps between 1-10"
			return false
		return true
	
	func is_puddle_ahead() -> bool:
		return world_state.get("is_puddle_ahead", false)

func execute():
	var player = PlayerProxy.new()
	player.world_state = %s
	var result_data = {"movements": [], "error": "", "has_error": false}
	
%s
	
	if player.has_error:
		result_data.has_error = true
		result_data.error = player.error_message
	else:
		result_data.movements = player.movements
	
	return result_data
""" 
		wrapped_code = wrapped_code % [str(world_state), indented_code]
	
	script.source_code = wrapped_code
	var reload_error = script.reload()
	
	if reload_error != OK:
		return {"has_error": true, "error": "invalid code"}
	
	var instance = Node.new()
	instance.set_script(script)
	
	if not instance.has_method("execute"):
		instance.free()
		return {"has_error": true, "error": "invalid code"}

	var exec_result = instance.call("execute")
	instance.free()
	
	return exec_result

# ============================================================
# = CODE SCANNING & TRUNCATION
# ============================================================
func scan_and_truncate_code(code: String) -> Dictionary:
	var result = {
		"code": code,
		"truncated": false,
		"error_line": -1
	}
	
	var lines = code.split("\n")
	
	if is_code_valid(code):
		return result
	
	for i in range(lines.size(), 0, -1):
		var test_lines = []
		for j in range(i):
			test_lines.append(lines[j])
		
		var test_code = "\n".join(test_lines)
		
		if test_code.strip_edges() == "":
			continue
		
		if is_code_valid(test_code):
			result.code = test_code
			result.truncated = true
			result.error_line = i
			print("invalid code detected at line ", i+1, ", executing lines 0-", i-1)
			return result
			
	result.code = ""
	result.truncated = true
	result.error_line = 0
	
	return result

# ============================================================
# = CODE VALIDATION
# ============================================================
func is_code_valid(code: String) -> bool:
	if code.strip_edges() == "":
		return false

	var wrapped_test = """
extends Node

func test_syntax():
	var player = PlayerProxy.new()
%s

class PlayerProxy:
	func move_up(steps: int = 1):
		pass
	func move_down(steps: int = 1):
		pass
	func move_left(steps: int = 1):
		pass
	func move_right(steps: int = 1):
		pass
	func interact():
		pass
	func is_puddle_ahead() -> bool:
		return false
""" % indent_code(code, 1)
	
	var script = GDScript.new()
	script.source_code = wrapped_test
	var reload_error = script.reload()
	
	return reload_error == OK

# ============================================================
# = ANNOTATION: ADD LINE NUMBERS TO MOVE COMMANDS
# ============================================================
func _highlighter_lines(code: String) -> String:
	var lines = code.split("\n")
	var result = []
	
	for i in range(lines.size()):
		var line = lines[i]
		var stripped = line.strip_edges()
		
		if stripped.begins_with("#") or stripped == "":
			result.append(line)
			continue
		
		if stripped.contains("player.move_"):
			var move_methods = ["player.move_up", "player.move_down", "player.move_left", "player.move_right"]
			var found_method = false
			
			for method in move_methods:
				if stripped.contains(method):
					var modified_line = line
					
					if modified_line.contains("(") and modified_line.contains(")"):
						var before_paren = modified_line.find("(")
						var close_paren = modified_line.rfind(")")
						var inside_parens = modified_line.substr(before_paren + 1, close_paren - before_paren - 1).strip_edges()
						
						if inside_parens == "":
							modified_line = modified_line.substr(0, close_paren) + "1, " + str(i) + modified_line.substr(close_paren)
						else:
							modified_line = modified_line.substr(0, close_paren) + ", " + str(i) + modified_line.substr(close_paren)
					
					result.append(modified_line)
					found_method = true
					break
			
			if not found_method:
				result.append(line)
		else:
			result.append(line)
	
	return "\n".join(result)

# ============================================================
# = UTILITY: INDENT CODE
# ============================================================
func indent_code(code: String, tab_count: int = 1) -> String:
	var lines = code.split("\n")
	var indented_lines = []
	var base_indent = ""
	
	for i in range(tab_count):
		base_indent += "\t"
	
	for line in lines:
		if line.strip_edges() == "":
			indented_lines.append("")
		else:
			indented_lines.append(base_indent + line)
	
	return "\n".join(indented_lines)

# ============================================================
# = VALIDATION: BLOCK UNSAFE CODE (SANDBOXING)
# ============================================================
func validate_code(code: String) -> Dictionary:
	var validation = {
		"valid": true,
		"error": ""
	}
	
	if code.strip_edges() == "":
		validation.valid = false
		validation.error = "invalid code"
		return validation
	
	var sus_patterns = [
		"OS.",
		"File.",
		"DirAccess.",
		"FileAccess.",
		"get_tree()",
		"queue_free()",
		"free()",
		"ProjectSettings.",
		"Engine.",
		"ResourceLoader.",
		"load(",
		"preload(",
		"ResourceSaver.",
		"IP.",
		"JavaScriptBridge.",
		"DisplayServer.",
		"RenderingServer.",
		"AudioServer.",
		"PhysicsServer",
		"NavigationServer",
		"Time.get_ticks",
		"ClassDB.",
		"GDScript.new()",
		".new_script",
		".set_script",
		"Thread.new()",
		"Mutex.new()",
		"Semaphore.new()",
		"UserCode",
		"PlayerProxy"
	]
	
	for pattern in sus_patterns:
		if code.contains(pattern):
			validation.valid = false
			validation.error = "Invalid code"
			return validation
	
	return validation
