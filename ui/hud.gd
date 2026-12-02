extends CanvasLayer

signal pause_requested
signal play_requested
signal save_requested
signal quality_changed(level: int)

const Map := preload("res://ui/minimap.gd")
const Touch := preload("res://ui/touch.gd")
var mobile := OS.has_feature("android") or OS.has_feature("web_android") or OS.has_feature("web_ios")
var root := Control.new()
var touch := Touch.new()
var minimap := Map.new()
var overlay := ColorRect.new()
var panel := VBoxContainer.new()
var title := Label.new()
var description := Label.new()
var action := Button.new()
var save_button := Button.new()
var graphics := OptionButton.new()
var graphics_label := Label.new()
var speed := Label.new()
var prompt := Label.new()
var toast := Label.new()
var gameplay := Control.new()
var motion := Vector2.ZERO
var sprint := false
var jump_held := false
var jump_edge := false
var interaction := false
var look_delta := Vector2.ZERO
var message_id := 0

func _ready() -> void:
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var style := Theme.new()
	style.default_font_size = 20
	style.set_color("font_color", "Label", Color("#eee6d5"))
	style.set_stylebox("panel", "Panel", box(Color("#dc172226"), Color("#778580")))
	style.set_stylebox("normal", "Button", box(Color("#203337"), Color("#71847e")))
	style.set_stylebox("hover", "Button", box(Color("#33474a"), Color("#f2b66d")))
	style.set_stylebox("pressed", "Button", box(Color("#77522e"), Color("#f2b66d")))
	style.set_stylebox("disabled", "Button", box(Color("#222b2d"), Color("#455153")))
	root.theme = style
	add_child(root)
	root.add_child(gameplay)
	gameplay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gameplay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	gameplay.add_child(touch)
	touch.visible = mobile
	if mobile:
		touch.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		touch.mouse_filter = Control.MOUSE_FILTER_IGNORE
		touch.move_changed.connect(func(value: Vector2): motion = value)
		touch.look_changed.connect(func(value: Vector2): look_delta += value)
		touch.sprint_changed.connect(func(value: bool): sprint = value)
		touch.jump_changed.connect(func(value: bool):
			jump_held = value
			jump_edge = jump_edge or value)
		touch.interact_pressed.connect(func(): interaction = true)
	gameplay.add_child(minimap)
	minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	minimap.position = Vector2(23, 22)
	minimap.size = Vector2(160, 159)
	var pause_button := Button.new()
	pause_button.text = "Pause"
	gameplay.add_child(pause_button)
	pause_button.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	pause_button.offset_left = -139
	pause_button.offset_right = -24
	pause_button.offset_top = 22
	pause_button.offset_bottom = 68
	pause_button.focus_mode = Control.FOCUS_NONE
	pause_button.pressed.connect(func(): pause_requested.emit())
	for label in [speed, prompt]:
		gameplay.add_child(label)
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		label.add_theme_color_override("font_shadow_color", Color("#101719"))
		label.add_theme_constant_override("shadow_offset_x", 2)
		label.add_theme_constant_override("shadow_offset_y", 2)
	speed.position = Vector2(25, 189)
	prompt.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM)
	prompt.offset_left = -260
	prompt.offset_right = 260
	prompt.offset_top = -55
	prompt.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	overlay.color = Color("#eb111c20")
	root.add_child(overlay)
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center := CenterContainer.new()
	overlay.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.add_child(panel)
	panel.custom_minimum_size.x = 442
	panel.add_theme_constant_override("separation", 12)
	for control in [title, description, action, graphics_label, graphics, save_button]:
		panel.add_child(control)
	title.add_theme_font_size_override("font_size", 49)
	title.add_theme_color_override("font_color", Color("#f2b66d"))
	description.add_theme_font_size_override("font_size", 17)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	description.custom_minimum_size.x = 442
	action.custom_minimum_size.y = 48
	save_button.custom_minimum_size.y = 46
	save_button.text = "Save progress"
	graphics_label.text = "Graphics quality"
	for label in ["Low", "Balanced", "High"]:
		graphics.add_item(label)
	graphics.item_selected.connect(func(level: int): quality_changed.emit(level))
	action.pressed.connect(func():
		if action.text == "Resume":
			pause_requested.emit()
		else:
			play_requested.emit())
	save_button.pressed.connect(func(): save_requested.emit())
	root.add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.offset_left = -300
	toast.offset_right = 300
	toast.offset_top = 30
	toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	toast.add_theme_color_override("font_color", Color("#f2b66d"))
	toast.mouse_filter = Control.MOUSE_FILTER_IGNORE
	show_loading(true)

func box(background: Color, border: Color) -> StyleBoxFlat:
	var result := StyleBoxFlat.new()
	result.bg_color = background
	result.border_color = border
	result.set_border_width_all(1)
	result.set_corner_radius_all(7)
	result.content_margin_left = 12
	result.content_margin_right = 12
	return result

func show_loading(value: bool) -> void:
	overlay.visible = value
	gameplay.visible = not value
	title.text = "Mzansi Underground"
	description.text = "Preparing the district"
	action.text = "Explore the district"
	action.disabled = true
	for control in [graphics_label, graphics, save_button]:
		control.hide()

func enable_play() -> void:
	description.text = "OPTIMAL GROWTH TECHNOLOGIES SA\n\nDrag to look. Use the left stick to move." if mobile else "OPTIMAL GROWTH TECHNOLOGIES SA\n\nWASD to move  ·  Mouse to look  ·  Shift to run\nSpace to jump or brake  ·  E to enter or exit"
	action.disabled = false
	action.grab_focus()

func show_pause(value: bool) -> void:
	overlay.visible = value
	gameplay.visible = not value
	touch.reset()
	look_delta = Vector2.ZERO
	jump_edge = false
	interaction = false
	title.text = "Paused"
	description.text = "District session"
	action.text = "Resume"
	action.disabled = false
	for control in [graphics_label, graphics, save_button]:
		control.show()
	if value:
		action.grab_focus()

func select_quality(level: int) -> void:
	graphics.select(level)

func update_world(at: Vector3, heading: float, kmh: float, driving: bool, available: bool) -> void:
	minimap.position_metres = at
	minimap.heading = heading
	minimap.queue_redraw()
	speed.text = "%03d km/h" % roundi(kmh) if driving else ""
	prompt.text = "" if mobile or not available else ("E  Exit vehicle" if driving else "E  Enter vehicle")
	if touch.driving != driving:
		touch.driving = driving
		touch.queue_redraw()

func pull_look() -> Vector2:
	var delta := look_delta
	look_delta = Vector2.ZERO
	return delta

func pull_jump() -> bool:
	var value := jump_edge
	jump_edge = false
	return value

func pull_interact() -> bool:
	var value := interaction
	interaction = false
	return value

func notice(message: String) -> void:
	message_id += 1
	var id := message_id
	toast.text = message
	await get_tree().create_timer(2.5).timeout
	if id == message_id:
		toast.text = ""
