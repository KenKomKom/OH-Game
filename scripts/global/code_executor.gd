extends Node

var player_methods = ["move_up", "move_down", "move_left", "move_right"]
var is_executing = false

var thread: Thread = null
var mutex: Mutex = Mutex.new()
var is_thread_done = false
var thread_result = null
const TIMEOUT_SECONDS = 2.0

func execute_code(code: String, world_state: Dictionary = {}) -> Dictionary:
	var result = {
		"success": false,
		"movements": [],
		"error": "",
		"truncated": false,
		"valid_code": code
	}
	
	if is_executing:
		result.error = "invalid code"
		return result
	
	var truncate_result = scan_and_truncate_code(code)
	var clean_code = truncate_result.code
	result.truncated = truncate_result.truncated
	result.valid_code = clean_code
	
	if clean_code.strip_edges() == "":
		result.error = "invalid code"
		return result
	
	var safety_check = validate_code(clean_code)
	if not safety_check.valid:
		result.error = safety_check.error
		return result
		
	is_thread_done = false
	thread_result = null

	thread = Thread.new()
	var thread_error = thread.start(_thread_execute.bind(clean_code, world_state))
	
	if thread_error != OK:
		result.error = "invalid code"
		return result
	
	var start_time = Time.get_ticks_msec()
	var timeout_ms = TIMEOUT_SECONDS * 1000
	
	while not is_thread_done:
		await get_tree().process_frame
		
		var elapsed = Time.get_ticks_msec() - start_time
		if elapsed > timeout_ms:
			thread = null
			result.error = "invalid code"
			return result

	thread.wait_to_finish()
	thread = null
	
	mutex.lock()
	var exec_result = thread_result
	mutex.unlock()
	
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

func scan_and_truncate_code(code: String) -> Dictionary:
	var result = {
		"code": code,
		"truncated": false,
		"error_line": -1
	}
	
	var lines = code.split("\n")
	
	if is_code_valid(code):
		return result
	
	print("Full code has syntax error, finding error line...")
	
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
			print("Syntax error detected at line ", i, ", executing lines 0-", i-1)
			return result
			
	result.code = ""
	result.truncated = true
	result.error_line = 0
	
	return result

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
""" % indent_code(code, 1)
	
	var script = GDScript.new()
	script.source_code = wrapped_test
	var reload_error = script.reload()
	
	return reload_error == OK

func _thread_execute(code: String, world_state: Dictionary):
	var has_func = code.contains("func ")
	var annotated_code = _annotate_code_with_lines(code)
	
	var script = GDScript.new()
	var wrapped_code = ""

	if has_func:
		var indented_code = indent_code(annotated_code, 1)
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
	
	func _check_iterations():
		iteration_count += 1
		if iteration_count > max_iterations:
			has_error = true
			error_message = "invalid code"
		
	func interact():
		movements.append({"method": "interact"})
		
	func _validate_steps(steps: int, method_name: String) -> bool:
		if typeof(steps) != TYPE_INT:
			has_error = true
			error_message = "Invalid code"
			return false
		if steps < 0:
			has_error = true
			error_message = "Invalid code"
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
		var indented_code = indent_code(annotated_code, 1)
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
	
	func _check_iterations():
		iteration_count += 1
		if iteration_count > max_iterations:
			has_error = true
			error_message = "invalid code"
		
	func interact():
		movements.append({"method": "interact"})
		
	func _validate_steps(steps: int, method_name: String) -> bool:
		if typeof(steps) != TYPE_INT:
			has_error = true
			error_message = "Invalid code"
			return false
		if steps < 0:
			has_error = true
			error_message = "Invalid code"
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
		mutex.lock()
		thread_result = {"has_error": true, "error": "invalid code"}
		is_thread_done = true
		mutex.unlock()
		return
	
	var instance = Node.new()
	instance.set_script(script)
	
	if not instance.has_method("execute"):
		instance.free()
		mutex.lock()
		thread_result = {"has_error": true, "error": "invalid code"}
		is_thread_done = true
		mutex.unlock()
		return

	var exec_result = instance.call("execute")
	instance.free()
	
	mutex.lock()
	thread_result = exec_result
	is_thread_done = true
	mutex.unlock()

func _annotate_code_with_lines(code: String) -> String:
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
