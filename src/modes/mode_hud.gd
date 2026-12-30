class_name ModeHud
extends CanvasLayer
## What the modes say on screen: the job's goal and clock, practice laps, tutorial steps.
## Scores, tags and piece badges stay with Hud.

const DARK := Color(0.08, 0.09, 0.1, 0.88)
const DIM := Color(1, 1, 1, 0.72)
const ACCENT := Color("ffc414")
const ALARM := Color("ff3b24")
const EDGE := 70.0

var runner: FreeRunner

var _root: Control
var _panel: PanelContainer
var _title: Label
var _main: Label
var _sub: Label
var _bar: ProgressBar
var _hint: Label
var _hint_box: PanelContainer
var _bold: FontVariation
var _plain: FontVariation


func _ready() -> void:
	_bold = Hud.make_font(110.0, 860.0)
	_plain = Hud.make_font(100.0, 600.0)
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.draw.connect(_draw_marks)
	add_child(_root)
	_panel = PanelContainer.new()
	_panel.add_theme_stylebox_override("panel", _box(24, 14))
	_root.add_child(_panel)
	var rows := VBoxContainer.new()
	rows.add_theme_constant_override("separation", 4)
	_panel.add_child(rows)
	_title = _label(_bold, 34, Color.WHITE)
	_main = _label(_bold, 44, ACCENT)
	_sub = _label(_plain, 26, DIM)
	_bar = ProgressBar.new()
	_bar.show_percentage = false
	_bar.max_value = 1.0
	_bar.step = 0.0
	_bar.custom_minimum_size.y = 8
	_bar.add_theme_stylebox_override("background", _flat(Color(1, 1, 1, 0.18), 4))
	_bar.add_theme_stylebox_override("fill", _flat(ACCENT, 4))
	for row: Control in [_title, _main, _sub, _bar]:
		rows.add_child(row)
	_hint_box = PanelContainer.new()
	_hint_box.add_theme_stylebox_override("panel", _box(18, 8))
	_hint = _label(_plain, 24, DIM)
	_hint_box.add_child(_hint)
	_root.add_child(_hint_box)
	_refresh()


## The name of a key or button, as the player has it bound.
static func key_text(device: int, action: StringName) -> String:
	var names := "res://src/ui/key_names.gd"
	if ResourceLoader.exists(names):
		return (load(names) as GDScript).call(&"text", device, action)
	var code: int = Saves.bindings_for(device).get(String(action), -1)
	return OS.get_keycode_string(code as Key) if device < 0 else String(action).replace("_", " ")


static func _flat(colour: Color, radius: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(radius)
	return s


static func _box(pad_x: int, pad_y: int) -> StyleBoxFlat:
	var s := _flat(DARK, 8)
	s.content_margin_left = pad_x
	s.content_margin_right = pad_x
	s.content_margin_top = pad_y
	s.content_margin_bottom = pad_y
	return s


static func _label(font: Font, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	return l


func _process(_dt: float) -> void:
	_refresh()
	_root.queue_redraw()


func _refresh() -> void:
	_title.text = ""
	_main.text = ""
	_sub.text = ""
	_hint.text = ""
	_bar.visible = false
	_main.add_theme_color_override("font_color", ACCENT)
	var centred := false
	if runner is JobRunner:
		_show_job(runner as JobRunner)
	elif runner is PracticeRunner:
		_show_practice(runner as PracticeRunner)
	elif runner is TutorialRunner:
		_show_tutorial(runner as TutorialRunner)
		centred = true
	for l: Label in [_title, _main, _sub]:
		l.visible = l.text != ""
	_panel.visible = _title.visible or _main.visible or _sub.visible
	_panel.reset_size()
	_panel.position = Vector2((_root.size.x - _panel.size.x) * 0.5 if centred else 34.0, 30.0)
	_hint_box.visible = _hint.text != ""
	_hint_box.reset_size()
	_hint_box.position = Vector2(34.0, _root.size.y - _hint_box.size.y - 30.0)


func _show_job(r: JobRunner) -> void:
	var job := r.job
	_title.text = job.title
	if job.car == null or r.phase == MatchRunner.Phase.COUNTDOWN:
		_sub.text = "%s\nGold: %s" % [job.goal, job.score_text(job.targets[2])]
		return
	if job.state == SoloJob.State.FAILED:
		_main.text = job.why
		_main.add_theme_color_override("font_color", ALARM)
		return
	if job.time_limit > 0.0:
		var left := maxf(job.time_limit - job.elapsed, 0.0)
		_main.text = "%.1f" % left
		if left < JobRunner.TICKS_FROM:
			_main.add_theme_color_override("font_color", ALARM)
	else:
		_main.text = "%.1f" % job.elapsed
	var lines: PackedStringArray = []
	if job.steps_total > 0:
		lines.append("%d of %d" % [job.steps_done, job.steps_total])
	if job.chase_s > -INF:
		lines.append("%d m clear" % maxi(roundi(job.chase_gap()), 0))
	_sub.text = "\n".join(lines)


func _show_practice(r: PracticeRunner) -> void:
	_title.text = "Practice"
	var lines: PackedStringArray = []
	for c in r.people:
		var p := c.player
		if r.lap_time[p] < 0.0 and r.last_lap[p] < 0.0:
			continue
		var who := "%s  " % GameConfig.PLAYER_TAGS[p] if r.people.size() > 1 else ""
		lines.append("%sLap %s   Last %s" % [who, _seconds(r.lap_time[p]), _seconds(r.last_lap[p])])
	if r.best.has(r.map.mask()):
		lines.append("Best %s" % _seconds(r.best[r.map.mask()]))
	_sub.text = "\n".join(lines)
	var on_pad := r.config.humans().any(func(p: int) -> bool: return r.config.devices[p] >= 0)
	_hint.text = (
		"D-pad left, up, right: drop or raise A, B, C.  Down: back to the road" if on_pad
		else "1, 2, 3: drop or raise A, B, C.  R: back to the road"
	)


static func _seconds(t: float) -> String:
	return "%.1f" % t if t >= 0.0 else "-"


func _show_tutorial(r: TutorialRunner) -> void:
	if r.step_id() == &"":
		return
	_title.text = r.title()
	_sub.text = r.words()
	_bar.visible = r.step_id() != &"plant" and r.step_id() != &"out" and r.step_id() != &"fall"
	_bar.value = clampf(r.done_share, 0.0, 1.0)


## Rings on whatever the job wants, or arrows at the edge of the screen toward it.
func _draw_marks() -> void:
	if not runner is JobRunner or runner.phase != MatchRunner.Phase.RACING:
		return
	var area := Rect2(Vector2.ZERO, _root.size).grow(-EDGE)
	for at: Vector3 in (runner as JobRunner).job.marks():
		var local := runner.camera.global_transform.affine_inverse() * at
		var p := runner.camera.unproject_position(at)
		if local.z < 0.0 and area.has_point(p):
			_root.draw_circle(p, 26.0, DARK, false, 11.0, true)
			_root.draw_circle(p, 26.0, ACCENT, false, 6.0, true)
			continue
		# Screen direction from the camera's own axes; it also holds for points behind it.
		var way := Vector2(local.x, -local.y + maxf(local.z, 0.0)).normalized()
		var mid := area.get_center()
		var reach := minf(
			area.size.x * 0.5 / maxf(absf(way.x), 0.001), area.size.y * 0.5 / maxf(absf(way.y), 0.001)
		)
		var tip := mid + way * reach
		var side := way.orthogonal() * 17.0
		_root.draw_colored_polygon(
			PackedVector2Array([tip, tip - way * 30.0 + side, tip - way * 30.0 - side]), ACCENT
		)
