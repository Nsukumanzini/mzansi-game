extends Control

signal move_changed(value: Vector2)
signal look_changed(value: Vector2)
signal sprint_changed(value: bool)
signal jump_changed(value: bool)
signal interact_pressed

var stick_id := -1
var look_id := -1
var jump_id := -1
var sprint_id := -1
var stick_origin := Vector2.ZERO
var stick_delta := Vector2.ZERO
var driving := false

func reset() -> void:
	stick_id = -1
	look_id = -1
	jump_id = -1
	sprint_id = -1
	stick_delta = Vector2.ZERO
	move_changed.emit(Vector2.ZERO)
	jump_changed.emit(false)
	sprint_changed.emit(false)
	queue_redraw()

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if event is InputEventScreenTouch:
		var at: Vector2 = event.position
		if event.pressed:
			if at.y < 90:
				return
			if at.distance_to(jump_center()) < 48:
				jump_id = event.index
				jump_changed.emit(true)
			elif at.distance_to(interact_center()) < 43:
				interact_pressed.emit()
			elif not driving and at.distance_to(sprint_center()) < 42:
				sprint_id = event.index
				sprint_changed.emit(true)
			elif at.x < size.x * .43 and at.y > size.y * .45 and stick_id == -1:
				stick_id = event.index
				stick_origin = at
			elif at.x > size.x * .43 and look_id == -1:
				look_id = event.index
			else:
				return
		else:
			if event.index == stick_id:
				stick_id = -1
				stick_delta = Vector2.ZERO
				move_changed.emit(Vector2.ZERO)
			if event.index == look_id:
				look_id = -1
			if event.index == jump_id:
				jump_id = -1
				jump_changed.emit(false)
			if event.index == sprint_id:
				sprint_id = -1
				sprint_changed.emit(false)
		queue_redraw()
	elif event is InputEventScreenDrag:
		if event.index == stick_id:
			stick_delta = (event.position - stick_origin).limit_length(58)
			move_changed.emit(stick_delta / 58)
			queue_redraw()
		elif event.index == look_id:
			look_changed.emit(event.relative)

func jump_center() -> Vector2:
	return size - Vector2(79, 106)

func interact_center() -> Vector2:
	return size - Vector2(190, 75)

func sprint_center() -> Vector2:
	return size - Vector2(80, 218)

func _draw() -> void:
	var center := stick_origin if stick_id != -1 else Vector2(120, size.y - 113)
	draw_circle(center, 57, Color(0.07, .12, .13, .66))
	draw_arc(center, 57, 0, TAU, 42, Color(.89, .84, .74, .76), 2, true)
	draw_circle(center + stick_delta, 23, Color(.94, .74, .48, .90))
	badge(jump_center(), "BRAKE" if driving else "JUMP", jump_id != -1)
	badge(interact_center(), "EXIT" if driving else "ENTER", false)
	if not driving:
		badge(sprint_center(), "RUN", sprint_id != -1)

func badge(at: Vector2, title: String, active: bool) -> void:
	draw_circle(at, 40, Color(.43,.29,.16,.82) if active else Color(.07,.12,.13,.72))
	draw_arc(at, 40, 0, TAU, 40, Color(.89,.84,.74,.76), 2, true)
	var font := ThemeDB.fallback_font
	var width := font.get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15).x
	draw_string(font, at + Vector2(-width / 2, 5), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 15, Color("#fff0d4"))
