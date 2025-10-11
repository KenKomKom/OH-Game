extends CodeEdit

var colorText = CodeHighlighter.new()

func _ready():
	text_changed.connect(code_request_code_completion)
	syntax_highlighter = colorText
	
	colorText.number_color = Color("#D7437E")
	colorText.function_color = Color("#E29D39")
	colorText.member_variable_color = Color("#5096D4")
	colorText.symbol_color = Color.WHITE
	
	colorText.add_keyword_color("player", Color.MEDIUM_PURPLE)
	
	colorText.add_keyword_color("if", Color("#F92672"))
	colorText.add_keyword_color("elif", Color("#F92672"))
	colorText.add_keyword_color("else", Color("#F92672"))
	colorText.add_keyword_color("for", Color("#F92672"))
	colorText.add_keyword_color("while", Color("#F92672"))
	colorText.add_keyword_color("match", Color("#F92672"))
	colorText.add_keyword_color("when", Color("#F92672"))
	colorText.add_keyword_color("break", Color("#F92672"))
	colorText.add_keyword_color("continue", Color("#F92672"))
	colorText.add_keyword_color("pass", Color("#F92672"))
	colorText.add_keyword_color("return", Color("#F92672"))
	
	colorText.add_keyword_color("var", Color("#66D9EF"))
	colorText.add_keyword_color("const", Color("#66D9EF"))
	colorText.add_keyword_color("func", Color("#66D9EF"))
	colorText.add_keyword_color("class", Color("#66D9EF"))
	colorText.add_keyword_color("class_name", Color("#66D9EF"))
	colorText.add_keyword_color("extends", Color("#66D9EF"))
	colorText.add_keyword_color("enum", Color("#66D9EF"))
	
	colorText.add_keyword_color("true", Color("#AE81FF"))
	colorText.add_keyword_color("false", Color("#AE81FF"))
	colorText.add_keyword_color("null", Color("#AE81FF"))
	
	colorText.add_keyword_color("and", Color("#F92672"))
	colorText.add_keyword_color("or", Color("#F92672"))
	colorText.add_keyword_color("not", Color("#F92672"))
	colorText.add_keyword_color("in", Color("#F92672"))
	colorText.add_keyword_color("is", Color("#F92672"))
	colorText.add_keyword_color("as", Color("#F92672"))

	colorText.add_color_region("\"", "\"", Color("#489E7C"))
	colorText.add_color_region("'", "'", Color("#489E7C"))
	colorText.add_color_region("#", "", Color(0.5, 0.5, 0.5))

func _process(delta):
	if GlobalVar.is_grabbing:
		selecting_enabled = false
	else:
		selecting_enabled = true

func code_request_code_completion():
	var line = get_caret_line()
	var text = get_line(line).strip_edges()

	if text.begins_with("#"):
		return
	
	add_code_completion_option(CodeEdit.KIND_FUNCTION, "player.move_up(steps)", "player.move_up()")
	add_code_completion_option(CodeEdit.KIND_FUNCTION, "player.move_right(steps)", "player.move_right()")
	add_code_completion_option(CodeEdit.KIND_FUNCTION, "player.move_left(steps)", "player.move_left()")
	add_code_completion_option(CodeEdit.KIND_FUNCTION, "player.move_down(steps)", "player.move_down()")
	
	update_code_completion_options(true)
