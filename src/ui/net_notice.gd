class_name NetNotice
extends CanvasLayer
## One line at the bottom of a networked match: who we wait for, who left, a bad line.

const SHOW := 4.0
const BAD_LINE := 0.6

var runner: MatchRunner

var _box: PanelContainer
var _words: Label
var _left := 0.0


static func make(for_runner: MatchRunner) -> NetNotice:
	var n := NetNotice.new()
	n.runner = for_runner
	return n


func _ready() -> void:
	layer = 30
	process_mode = Node.PROCESS_MODE_ALWAYS
	_box = UiStyle.panel(UiStyle.SLAB, 24, 10)
	_box.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_box.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_box.offset_top = -210
	_box.offset_bottom = -160
	_words = UiStyle.label("", 28)
	_box.add_child(_words)
	add_child(_box)
	_box.hide()
	Net.notice.connect(func(text: String) -> void: _show(text, SHOW))


func _show(text: String, seconds: float) -> void:
	_left = seconds
	if _words.text != text:
		_words.text = text
		_box.reset_size.call_deferred()
	_box.show()


func _process(dt: float) -> void:
	_left -= dt
	if Net.waiting_for != "":
		_show("Waiting for %s to load" % Net.waiting_for, 0.1)
	elif runner is GuestRunner and runner.quiet > BAD_LINE and not get_tree().paused:
		_show("Waiting for the host. The connection is slow", 0.3)
	if _left <= 0.0:
		_box.hide()
