class_name Hud
extends Control
## Everything drawn over the table: name plates, betting controls, messages.

signal leave

var table: Table3D
var view := {}
var _plates: Array = []
var _bet_tags: Array = []
var _pot_tag: Label
var _status := Look.label("", 20)
var _info := Look.label("", 16, Look.GOLD)
var _best := Look.label("", 17, Look.GOLD)
var _panel := VBoxContainer.new()
var _sizes := HBoxContainer.new()
var _slider := HSlider.new()
var _amount := Look.label("", 22, Look.GOLD)
var _fold: Button
var _call: Button
var _raise: Button
var _next: Button
var _raise_to := 0
var _turn_key := ""
var _toasts := VBoxContainer.new()
var _end: Control
var _bubbles := {}
var _chat_button: Button
var _chat: ChatPanel
var _unread := 0


func _init(t: Table3D) -> void:
	table = t

func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	var top := HBoxContainer.new()
	top.position = Vector2(14, 12)
	top.add_theme_constant_override("separation", 14)
	add_child(top)
	top.add_child(Look.button(Loc.t("leave"), func(): leave.emit()))
	top.add_child(_info)
	var right := HBoxContainer.new()
	add_child(right)
	right.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT, PRESET_MODE_MINSIZE, 12)
	right.grow_horizontal = GROW_DIRECTION_BEGIN
	_chat_button = Look.button(Loc.t("chat"), toggle_chat)
	right.add_child(_chat_button)
	right.add_child(Look.button(Loc.t("rules"), func(): add_child(rules_panel())))
	right.add_child(Look.button(Loc.t("music"), func(): Loc.music = not Loc.music; Loc.save()))
	right.add_child(Look.button(Loc.t("sound"), func(): Loc.sound = not Loc.sound; Loc.save()))
	_pot_tag = Look.label("", 20)
	for l in [_status, _info, _best, _pot_tag]:
		l.add_theme_constant_override("outline_size", 8)
		l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	for n in [_pot_tag, _status, _best]:
		add_child(n)
	_build_controls()
	_toasts.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_toasts)
	Net.refused.connect(func(e): toast(Loc.t(e), true))
	Net.said.connect(_on_said)
	Net.notice.connect(func(k, who): toast(Loc.t(k) % who))
	_chat = ChatPanel.new()
	_chat.visible = false
	add_child(_chat)
	_fit_notch()
	get_viewport().size_changed.connect(_fit_notch)

func _build_controls() -> void:
	_panel.add_theme_constant_override("separation", 10)
	add_child(_panel)
	_sizes.alignment = BoxContainer.ALIGNMENT_END
	_amount.custom_minimum_size.x = 70
	_amount.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	for p in [["min", 0.0], ["half", 0.5], ["pot", 1.0], ["allin", -1.0]]:
		var b := Look.button(Loc.t(p[0]), func(): _pick(p[1]))
		b.add_theme_font_size_override("font_size", 15)
		_sizes.add_child(b)
	_panel.add_child(_sizes)
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 12)
	_slider.custom_minimum_size = Vector2(290, 40 if Look.phone else 30)
	_slider.size_flags_horizontal = SIZE_EXPAND_FILL
	_slider.focus_mode = Control.FOCUS_NONE
	_slider.value_changed.connect(func(x): _set_amount(int(x)))
	line.add_child(_slider)
	line.add_child(_amount)
	_panel.add_child(line)
	line.name = "Line"
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	_fold = Look.button(Loc.t("fold"), func(): Net.send({"do": "fold"}), 105)
	_call = Look.button("", func(): Net.send({"do": "call"}), 135)
	_raise = Look.button("", func(): Net.send({"do": "raise", "to": _raise_to}), 155)
	for b in [_fold, _call, _raise]:
		b.custom_minimum_size.y = 52
		b.add_theme_font_size_override("font_size", 19)
		row.add_child(b)
	for st in ["normal", "hover", "pressed"]:
		_call.add_theme_stylebox_override(st, Look.box(Color(0.1, 0.4, 0.27) * (1.2 if st == "hover" else 1.0), Look.GOLD.darkened(0.2), 1, 8, 8))
		_fold.add_theme_stylebox_override(st, Look.box(Color(0.24, 0.2, 0.2) * (1.25 if st == "hover" else 1.0), Look.GOLD.darkened(0.4), 1, 8, 8))
	_panel.add_child(row)
	_next = Look.button(Loc.t("next"), func(): Net.next_round(), 170)
	_next.visible = false
	add_child(_next)

## Keeps the interface clear of a phone's camera notch.
func _fit_notch() -> void:
	if not OS.has_feature("mobile"):
		return
	var safe := DisplayServer.get_display_safe_area()
	var win := Vector2(DisplayServer.window_get_size())
	var k := get_viewport_rect().size.x / win.x
	offset_left = maxf(0, safe.position.x * k)
	offset_right = -maxf(0, (win.x - safe.end.x) * k)

# ---------------------------------------------------------------- betting

func _pot_now() -> int:
	return view.pot + view.bets.reduce(func(a, b): return a + b, 0)

func _pick(part: float) -> void:
	var to: int = view.max_to if part < 0 else view.min_to
	if part > 0:
		to = view.current + int((_pot_now() + view.to_call) * part)
	_slider.value = clampi(to, view.min_to, view.max_to)
	_set_amount(clampi(to, view.min_to, view.max_to))

func _set_amount(to: int) -> void:
	if view.is_empty() or not table.my_turn():
		return
	var unit: int = maxi(view.blind / 2, 1)
	if to < view.max_to and to > view.min_to:       # whole chips, except at both ends
		to = clampi(roundi(float(to) / unit) * unit, view.min_to, view.max_to)
	_raise_to = to
	_amount.text = str(to)
	if to >= view.max_to:
		_raise.text = "%s %d" % [Loc.t("allin"), to]
	else:
		_raise.text = "%s %d" % [Loc.t("do_bet" if view.current == 0 else "do_raise"), to]

func _unhandled_key_input(e: InputEvent) -> void:
	if not e.is_pressed() or e.is_echo():
		return
	if e.keycode in [KEY_ENTER, KEY_KP_ENTER] and not _chat.visible or e.keycode == KEY_ESCAPE and _chat.visible:
		toggle_chat()
	elif table.my_turn() and not _chat.visible:
		match e.keycode:
			KEY_F: Net.send({"do": "fold"})
			KEY_C: Net.send({"do": "call"})
			KEY_R: if view.can_raise: Net.send({"do": "raise", "to": _raise_to})

# ---------------------------------------------------------------- messages

func toast(text: String, bad := false) -> void:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Look.box(Color(0.45, 0.08, 0.1, 0.92) if bad else Color(0.08, 0.06, 0.05, 0.88), Look.GOLD.darkened(0.3), 1, 9, 9))
	p.add_child(Look.label(text, 17))
	p.size_flags_horizontal = SIZE_SHRINK_CENTER
	_toasts.add_child(p)
	if _toasts.get_child_count() > 3:
		_toasts.get_child(0).queue_free()
	var tw := p.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.5)
	tw.tween_callback(p.queue_free)

func toggle_chat() -> void:
	_chat.visible = not _chat.visible
	_unread = 0
	_chat_button.text = Loc.t("chat")
	if _chat.visible:
		_chat.focus()

func _on_said(seat: int, _who: String, text: String) -> void:
	if not _chat.visible:
		_unread += 1
		_chat_button.text = "%s (%d)" % [Loc.t("chat"), _unread]
	Sfx.play("place", -14)
	if seat >= _plates.size():
		return
	if _bubbles.has(seat) and is_instance_valid(_bubbles[seat]):
		_bubbles[seat].queue_free()
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", Look.box(Look.CREAM, Look.RED, 2, 14, 10))
	p.add_child(Look.label(text if text.length() <= 42 else text.left(40) + "…", 17, Color(0.2, 0.08, 0.06)))
	add_child(p)
	_bubbles[seat] = p
	var tw := p.create_tween()
	tw.tween_interval(2.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.3)
	tw.tween_callback(p.queue_free)

# ---------------------------------------------------------------- views

func _tag(size_: int) -> Label:
	var l := Look.label("", size_)
	l.add_theme_constant_override("outline_size", 8)
	l.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	add_child(l)
	move_child(l, 0)
	return l

func set_view(v: Dictionary, events: Array) -> void:
	var was := view
	view = v
	if _plates.is_empty():
		for i in v.names.size():
			_plates.append(_make_plate())
			_bet_tags.append(_tag(18))
	for e in events:
		match e.type:
			"deal":
				Sfx.play("shuffle", -8)
				if not was.is_empty() and v.blind > was.blind:
					toast(Loc.t("ev_blinds") % [v.blind / 2, v.blind])
			"round_end":
				if e.gains[v.you] > 0:
					Sfx.play("win", -9, 0.9)
				for s in v.result.out:
					toast(Loc.t("ev_out") % v.names[s])
					if s == v.you and v.phase != "match_end":
						_finish_later(false)
	var key := "%d/%d/%d/%d" % [v.round, v.street, v.current, v.turn]
	if table.my_turn() and key != _turn_key:
		Sfx.play("turn", -10)
		_slider.min_value = v.min_to
		_slider.max_value = maxi(v.max_to, v.min_to)
		_slider.step = 1
		_slider.set_value_no_signal(v.min_to)
		_set_amount(v.min_to)
	_turn_key = key
	if v.phase == "match_end" and _end == null:
		_finish_later(true)
	refresh()

func _make_plate() -> Dictionary:
	var p := PanelContainer.new()
	p.mouse_filter = MOUSE_FILTER_IGNORE
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	p.add_child(box)
	var name_l := Look.label("", 17)
	var chips := Look.label("", 18, Look.GOLD)
	var act := Look.label("", 14)
	for l in [name_l, chips, act]:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(l)
	p.custom_minimum_size.x = 112
	add_child(p)
	move_child(p, 0)
	return {"root": p, "name": name_l, "chips": chips, "act": act}

static func hand_name(s: int) -> String:
	var c := Rules.category(s)
	if c == Rules.STRAIGHT_FLUSH and Rules.lead(s) == 14:
		return Loc.t("royal")
	var text := Loc.t("cat%d" % c)
	return text % Loc.t("v%d" % Rules.lead(s)) if text.contains("%s") else text

func refresh() -> void:
	if view.is_empty() or table.view.is_empty():
		return
	var v := view
	var over: bool = v.phase in ["round_end", "match_end"]
	_info.text = "%s    %s" % [Loc.t("round") % v.round, Loc.t("blinds") % [v.blind / 2, v.blind]] + ("    " + Loc.t("rises") % v.rises_in if v.rises_in > 0 else "")
	for i in _plates.size():
		var p: Dictionary = _plates[i]
		var on: bool = v.turn == i and v.phase == "bet"
		var won: bool = over and v.result.gains[i] > 0
		p.root.add_theme_stylebox_override("panel", Look.box(Color(0.3, 0.2, 0.05, 0.94) if on or won else Color(0.07, 0.05, 0.05, 0.85), Look.GOLD if on or won else Color(0.5, 0.4, 0.25, 0.5), 2 if on or won else 1, 10, 6))
		p.name.text = v.names[i]
		p.chips.text = str(v.stacks[i])
		var a: String = v.last[i]
		if over and v.result.show and not v.reveal[i].is_empty():
			p.act.text = hand_name(v.result.scores[i])
		else:
			p.act.text = Loc.t("act_" + a) if a != "" else ("" if not on else "…")
		var there: bool = v.active[i] or not v.folded[i]
		if not there:
			p.act.text = Loc.t("out")
		p.root.modulate.a = 1.0 if there and not v.folded[i] else 0.6
		p.root.reset_size()
		_bet_tags[i].text = str(v.bets[i]) if v.bets[i] > 0 else ""
		_bet_tags[i].reset_size()
	_pot_tag.text = Loc.t("pot_n") % v.pot if v.pot > 0 and not over else ""
	_pot_tag.reset_size()
	_best.text = hand_name(Rules.score(v.hand + v.board)) if not v.folded[v.you] and v.hand.size() == 2 else ""
	var mine := table.my_turn()
	_panel.visible = mine
	if mine:
		_sizes.visible = v.can_raise and v.min_to < v.max_to
		_panel.get_node("Line").visible = _sizes.visible
		_raise.visible = v.can_raise
		_fold.visible = v.to_call > 0
		_call.text = Loc.t("do_check") if v.to_call == 0 else ("%s %d" % [Loc.t("do_call"), v.to_call] if v.to_call < v.stacks[v.you] else "%s %d" % [Loc.t("allin"), v.to_call])
	_next.visible = v.phase == "round_end" and Net.is_host and _end == null
	var s := ""
	match v.phase:
		"bet": s = Loc.t("your_turn") if mine else Loc.t("turn_of") % v.names[v.turn]
		"runout": s = Loc.t("runout")
		"round_end", "match_end": s = _winner_text(v)
	_status.text = s

func _winner_text(v: Dictionary) -> String:
	var out := []
	var seen := []
	for p in v.result.pots:
		for w in p.seats:
			if seen.has(w):
				continue
			seen.append(w)
			var t: String = Loc.t("wins") % [v.names[w], v.result.gains[w]]
			if v.result.show:
				t += " – %s" % hand_name(v.result.scores[w])
			out.append(t)
	return "   ·   ".join(out.slice(0, 3))

func _spot(p: Vector3) -> Vector2:
	return table.cam.unproject_position(p) - position

func _process(_d: float) -> void:
	if view.is_empty() or table.view.is_empty():
		return
	for i in _plates.size():
		var r: Control = _plates[i].root
		var d := table.dir_of(i)
		if i == view.you:
			r.position = Vector2(size.x / 2 - r.size.x - (185 if Look.phone else 150), size.y - r.size.y - 14)
		else:
			var c := _spot(table.rim_point(i))
			r.position = (c + Vector2(d.x * 34, -14 if d.y < -0.5 else -40) - r.size / 2).clamp(Vector2(8, 58), size - r.size - Vector2(8, 8))
			if absf(d.x) < 0.1:
				r.position = Vector2(c.x + 130, 58)
		var b: Label = _bet_tags[i]
		var at := _spot(table.bet_point(i) + Vector3(0, 0, 0.42))
		b.position = at + Vector2(-b.size.x / 2, 0)
		if i == view.you:
			b.position = _spot(table.bet_point(i)) + Vector2(36, -12)
		elif d.y < -0.5:                 # keep clear of the shared cards
			b.position = _spot(table.bet_point(i)) + (Vector2(38, -14) if d.x < 0.1 else Vector2(-b.size.x - 38, -14))
		if _bubbles.has(i) and is_instance_valid(_bubbles[i]):
			var u: Control = _bubbles[i]
			u.position = (r.position + Vector2(r.size.x / 2 - u.size.x / 2, r.size.y + 6 if i != view.you else -u.size.y - 6)).clamp(Vector2(8, 8), size - u.size - Vector2(8, 8))
	_pot_tag.position = _spot(table.pot_point()) + Vector2(44, -16)
	_panel.reset_size()
	_panel.position = size - _panel.size - Vector2(14, 14)
	_next.position = size - _next.size - Vector2(14, 14)
	_status.reset_size()
	_status.position = Vector2(size.x / 2 - _status.size.x / 2, size.y * 0.695 - 14)
	_best.reset_size()
	_best.position = Vector2(_plates[view.you].root.position.x - _best.size.x - 14, size.y - 44)
	_chat.position = Vector2(size.x - _chat.size.x - 12, 62)
	_toasts.reset_size()
	_toasts.position = Vector2(size.x / 2 - _toasts.size.x / 2, size.y * 0.17)

# ---------------------------------------------------------------- end of the match

func _finish_later(done: bool) -> void:
	var tw := create_tween()
	tw.tween_interval(3.2)
	tw.tween_callback(_finish.bind(done))

func _finish(done: bool) -> void:
	if not done and view.phase == "match_end":
		return
	if _end != null and done:
		_end.queue_free()
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	var title := Look.label(Loc.t("match_won") % view.names[view.match_winner] if done else Loc.t("you_out"), 32, Look.GOLD)
	title.add_theme_font_override("font", Look.title_font())
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(title)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	if not done:
		row.add_child(Look.button(Loc.t("watch"), func(): _end.queue_free(); _end = null; refresh(), 170))
	row.add_child(Look.button(Loc.t("menu"), func(): leave.emit(), 170))
	col.add_child(row)
	if done:
		Sfx.play("open", -4)
	_end = centered(col)
	add_child(_end)
	refresh()

## Wraps content in a centred panel; blocking panels dim the table.
static func centered(content: Control) -> Control:
	var c := CenterContainer.new()
	c.set_anchors_preset(PRESET_FULL_RECT)
	c.mouse_filter = MOUSE_FILTER_IGNORE
	var p := PanelContainer.new()
	p.add_child(content)
	c.add_child(p)
	var dim := ColorRect.new()
	dim.color = Color(0, 0, 0, 0.5)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.add_child(c)
	return dim

static func rules_panel() -> Control:
	var col := VBoxContainer.new()
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.text = Loc.rules_text()
	r.custom_minimum_size = Vector2(820, 400 if Look.phone else 500)
	r.scroll_active = true
	col.add_child(r)
	var root := centered(col)
	var b := Look.button(Loc.t("back"), func(): root.queue_free(), 160)
	b.size_flags_horizontal = SIZE_SHRINK_CENTER
	col.add_child(b)
	return root
