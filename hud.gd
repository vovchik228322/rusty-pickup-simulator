extends CanvasLayer

var hud: Control
var overlay: ColorRect
var content: VBoxContainer
var title: Label
var location: Label
var details: Label
var objective: Label
var prompt: Label
var message: Label
var crosshair: Label
var guide_panel: PanelContainer
var guide_title: Label
var guide_text: Label
var navigation: Label
var mode := ""
var time_left := 0.0

func build() -> void:
	hud = Control.new()
	hud.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud)
	var top := VBoxContainer.new()
	top.position = Vector2(30, 25)
	hud.add_child(top)
	location = label("", 17, Color("#ffd097"))
	top.add_child(location)
	details = label("", 22)
	top.add_child(details)
	objective = label("", 17)
	top.add_child(objective)
	navigation = centered(43, "", 18)
	crosshair = centered(359, "·", 28)
	prompt = centered(408, "", 19)
	message = centered(589, "", 21)
	guide_panel=PanelContainer.new()
	guide_panel.position=Vector2(28,153)
	guide_panel.custom_minimum_size.x=316
	guide_panel.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var paper:=StyleBoxFlat.new()
	paper.bg_color=Color("#162321df")
	paper.border_width_left=3
	paper.border_color=Color("#e2b277")
	paper.content_margin_left=12
	paper.content_margin_right=12
	paper.content_margin_top=8
	paper.content_margin_bottom=10
	guide_panel.add_theme_stylebox_override("panel",paper)
	hud.add_child(guide_panel)
	var guide_copy:=VBoxContainer.new()
	guide_panel.add_child(guide_copy)
	guide_title=label("",15,Color("#efc28b"))
	guide_copy.add_child(guide_title)
	guide_text=label("",17)
	guide_text.custom_minimum_size.x=285
	guide_text.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	guide_copy.add_child(guide_text)
	guide_panel.hide()
	var footer := label("E действие   Q положить   F транспорт   I зажигание   M карта   P кубок   N доходы   Tab рюкзак   B выпить   C курить   U удерживать   Esc пауза", 15)
	footer.position = Vector2(30, 677)
	hud.add_child(footer)

	overlay = ColorRect.new()
	overlay.color = Color("#171d1ce9")
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(overlay)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 130)
	margin.add_theme_constant_override("margin_right", 130)
	margin.add_theme_constant_override("margin_top", 59)
	margin.add_theme_constant_override("margin_bottom", 42)
	overlay.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	margin.add_child(column)
	column.add_child(label("СОСНОВЫЙ КРАЙ   /   РАЙОННЫЙ ГАРАЖ", 17, Color("#efad73")))
	title = label("", 48)
	column.add_child(title)
	var rule := HSeparator.new()
	column.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 9)
	scroll.add_child(content)
	hide_menu()

func label(value: String, size: int, color := Color("#fff1da")) -> Label:
	var item := Label.new()
	item.text = value
	item.add_theme_font_size_override("font_size", size)
	item.add_theme_color_override("font_color", color)
	item.add_theme_color_override("font_outline_color", Color("#151b19"))
	item.add_theme_constant_override("outline_size", 6)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item

func centered(height: float, value: String, size: int) -> Label:
	var item := label(value, size)
	item.position = Vector2(0, height - 19)
	item.size.x = 1280
	item.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud.add_child(item)
	return item

func open(which: String, caption: String) -> void:
	mode = which
	overlay.show()
	hud.hide()
	content.get_parent().scroll_vertical=0
	title.text = caption
	for child in content.get_children():
		content.remove_child(child)
		child.queue_free()
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func hide_menu() -> void:
	mode = ""
	overlay.hide()
	hud.show()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func paragraph(value: String) -> void:
	var item := label(value, 18)
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(item)

func action_row() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation",10)
	content.add_child(row)
	return row

func button(caption: String, action: Callable, disabled := false, row: HBoxContainer = null) -> void:
	var item := Button.new()
	item.text = caption
	item.disabled = disabled
	item.custom_minimum_size.y = 42
	item.alignment = HORIZONTAL_ALIGNMENT_LEFT
	item.add_theme_font_size_override("font_size", 18)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var style := StyleBoxFlat.new()
		style.bg_color = {"normal": Color("#313b36"), "hover": Color("#654c36"), "pressed": Color("#77563c"), "disabled": Color("#292f2c")}[state]
		style.content_margin_left = 17
		style.content_margin_right = 17
		style.corner_radius_bottom_right = 7
		item.add_theme_stylebox_override(state, style)
	item.pressed.connect(action)
	if row:
		row.add_child(item)
	else:
		content.add_child(item)

func toast(value: String) -> void:
	message.text = value
	time_left = 4.0

func _process(delta: float) -> void:
	time_left = maxf(time_left - delta, 0)
	message.visible = time_left > 0
