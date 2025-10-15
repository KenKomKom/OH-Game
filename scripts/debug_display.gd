extends Panel

@onready var scroll_container: ScrollContainer = $MarginContainer/VBoxContainer/ScrollContainer
@onready var log_label: RichTextLabel = $MarginContainer/VBoxContainer/ScrollContainer/LogLabel
@onready var title_label: Label = $MarginContainer/VBoxContainer/TitleLabel

const MAX_LOGS = 100

func _ready() -> void:
	var style = StyleBoxFlat.new()
	style.bg_color = Color(0.15, 0.15, 0.15, 1.0)
	style.border_color = Color(0.4, 0.4, 0.4, 1.0)
	style.border_width_left = 2
	style.border_width_right = 2
	style.border_width_top = 2
	style.border_width_bottom = 2
	style.corner_radius_top_left = 4
	style.corner_radius_top_right = 4
	style.corner_radius_bottom_left = 4
	style.corner_radius_bottom_right = 4
	add_theme_stylebox_override("panel", style)
	
	if title_label:
		title_label.text = "Debug Console"
		title_label.add_theme_color_override("font_color", Color(0.9, 0.9, 0.9))
		title_label.add_theme_font_size_override("font_size", 16)
	
	if log_label:
		log_label.bbcode_enabled = true
		log_label.scroll_following = true
		log_label.fit_content = true
		
		var log_style = StyleBoxFlat.new()
		log_style.bg_color = Color(0.08, 0.08, 0.08, 1.0)
		log_label.add_theme_stylebox_override("normal", log_style)
		
		log_label.add_theme_color_override("default_color", Color(0.95, 0.95, 0.95))
		log_label.add_theme_font_size_override("normal_font_size", 13)
		
		log_label.add_theme_constant_override("text_highlight_h_padding", 4)
	
	clear_logs()

func log_info(message: String):
	_add_log("[color=#5096D4] INFO:[/color] " + message)

func log_success(message: String):
	_add_log("[color=#66D9EF] SUCCESS:[/color] " + message)

func log_error(message: String):
	_add_log("[color=#F92672] ERROR:[/color] " + message)

func log_warning(message: String):
	_add_log("[color=#E29D39] WARNING:[/color] " + message)

func log_executing(movement_index: int, total: int, method: String, steps: int, line: int):
	var msg = "Executing [%d/%d]: %s(%d) at line %d" % [movement_index + 1, total, method, steps, line+1]
	_add_log("[color=#AE81FF][/color] " + msg)

func log_collision():
	_add_log("[color=#F92672] COLLISION:[/color] collision detected, player stuck")

func clear_logs():
	if log_label:
		log_label.clear()
		log_label.append_text("[color=#666666]Debug Console[/color]\n")

func _add_log(message: String):
	if not log_label:
		return
	
	var timestamp = Time.get_time_string_from_system()
	var formatted_message = "[color=#666666][%s][/color] %s\n" % [timestamp, message]
	
	log_label.append_text(formatted_message)

	await get_tree().process_frame
	if scroll_container:
		scroll_container.scroll_vertical = int(scroll_container.get_v_scroll_bar().max_value)
