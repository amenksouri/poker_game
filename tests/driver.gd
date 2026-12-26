extends Node
## Development helper, active only with arguments after "--":
##   solo|host|join=IP|join=CODE  online|local  demo (play my seat like a bot)  fast  click  shots=DIR  for=SECONDS  size=N  humans=N
var main: Node
var shots := ""
var n := 0
var limit := 60.0
var demo := false
var fast := false
var busy := false
var humans := 2

func _ready() -> void:
	var a := OS.get_cmdline_user_args()
	Loc.music = false
	for x in a:
		if x.begins_with("shots="): shots = x.trim_prefix("shots=")
		if x.begins_with("for="): limit = float(x.trim_prefix("for="))
		if x.begins_with("name="): Loc.player_name = x.trim_prefix("name=")
		if x.begins_with("lang="): Loc.lang = x.trim_prefix("lang=")
		if x.begins_with("size="): main.size_pick = int(x.trim_prefix("size="))
		if x.begins_with("humans="): humans = int(x.trim_prefix("humans="))
	demo = "demo" in a
	Loc.online = "online" in a
	fast = "fast" in a
	if fast: Net.bot_delay = 0.01
	Net.view_received.connect(_view)
	Net.refused.connect(func(e): print("REFUSED ", e))
	Net.closed.connect(func(r): print("CLOSED ", r))
	Net.notice.connect(func(k, w): print("NOTICE ", k, " ", w))
	Net.said.connect(func(_s, w, t): print("CHAT ", w, ": ", t))
	await wait(0.6)
	await shot("menu")
	if "solo" in a: main._start(false)
	elif "host" in a:
		main._start(true)
		if Loc.online:
			while Net.room_code == "": await wait(0.1)
			print("ROOM ", Net.room_code)
		while Net.lobby.seats.filter(func(s): return not s.bot).size() < humans: await wait(0.1)
		Net.chat("Asslema"); await wait(0.3); Net.start_match()
	for x in a:
		if x.begins_with("join="): main._connect(x.trim_prefix("join="))
	if "click" in a: await click_test(); get_tree().quit()
	elif shots != "":
		while true: await wait(2.5); await shot("play")

func wait(t: float) -> void: await get_tree().create_timer(t).timeout
func shot(tag: String) -> void:
	if shots == "": return
	await RenderingServer.frame_post_draw
	n += 1
	get_viewport().get_texture().get_image().save_png("%s/%02d_%s.png" % [shots, n, tag])
func _process(d: float) -> void:
	limit -= d
	if limit < 0: print("TIME UP fps %d" % Engine.get_frames_per_second()); get_tree().quit()

func _view(v: Dictionary, ev: Array) -> void:
	if v.phase == "match_end":
		print("%s sees match end after %d hands, winner %s %s" % [Loc.player_name, v.round, v.names[v.match_winner], v.stacks])
		await wait(1); get_tree().quit(); return
	if not demo or busy: return
	busy = true
	await wait(0.01 if fast else 0.8)
	busy = false
	var a := Bot.choose(main.table.view) if not main.table.view.is_empty() else {}
	if not a.is_empty(): Net.send(a)

func expect(ok: bool, what: String) -> void: print("ok   " if ok else "FAIL ", what)
func press(b: Control) -> void:
	await click(b.global_position + b.size / 2)
func click(at: Vector2) -> void:
	for down in [true, false]:
		var m := InputEventMouseMotion.new(); m.position = at; m.global_position = at; get_viewport().push_input(m, true)
		var b := InputEventMouseButton.new(); b.button_index = MOUSE_BUTTON_LEFT; b.pressed = down; b.position = at; b.global_position = at
		get_viewport().push_input(b, true); await wait(0.05)
	await wait(0.15)
func cards(t: String) -> Array: return Array(t.split(" ")).map(func(x): return "shdc".find(x[-1]) * 13 + "A23456789TJQK".find(x[0]))

## Real mouse clicks on a rigged five-player hand; the others are played by the script.
func click_test() -> void:
	var g := Net.state; var h: Hud = main.hud; Net.bot_delay = 9999; Net._bot_timer.stop()
	var seq := []; var holes := [cards("Qs Jd"), cards("9c 9d"), cards("2h 7c"), cards("As Kd"), cards("Ah Kh")]   # seats 1 2 3 4 0
	for k in 2: for x in holes: seq.append(x[k])
	seq += cards("3c Kc 8h 5h 4c 2s 6d Th")
	var d := range(52).filter(func(c): return not seq.has(c)); seq.reverse()
	g.next_deck = d + seq; g.button = 4; g.round_no = 0; g.active = [true, true, true, true, true]; g.stacks = [1000, 1000, 1000, 1000, 1000]
	Net._events = []; g.start_round(); Net._broadcast(); Net._bot_timer.stop()
	await wait(2.4); await shot("dealt")
	var other := func(a: Dictionary): Net._apply(g.turn, a); Net._bot_timer.stop()
	other.call({"do": "fold"}); await wait(0.4); other.call({"do": "raise", "to": 60}); await wait(0.6)
	expect(main.table.my_turn() and h._panel.visible and g.view_for(0).hand == cards("Ah Kh"), "my turn with ace king")
	await press(h._sizes.get_child(2)); expect(h._raise_to == 210, "pot button: %d" % h._raise_to)
	await click(h._slider.global_position + Vector2(h._slider.size.x * 0.5, h._slider.size.y / 2)); expect(h._raise_to > 400 and h._raise_to < 700, "slider sets the raise: %d" % h._raise_to)
	await press(h._sizes.get_child(0)); expect(h._raise_to == 100, "min button: %d" % h._raise_to)
	await shot("betting"); await press(h._raise); await wait(0.6)
	expect(g.bets[0] == 100 and g.turn == 1, "raise button raises to 100")
	other.call({"do": "call"}); await wait(0.3); other.call({"do": "call"}); await wait(0.3); other.call({"do": "call"}); await wait(1.8)
	expect(g.street == 1 and main.table._pot.amount == 400, "flop, 400 in the pot: %d" % main.table._pot.amount)
	await shot("flop"); other.call({"do": "call"}); await wait(0.2); other.call({"do": "raise", "to": 200}); await wait(0.2); other.call({"do": "call"}); await wait(0.6)
	await press(h._call); await wait(0.6); expect(g.bets[0] == 200, "call button calls 200")
	other.call({"do": "fold"}); await wait(2.0); await shot("turn")
	other.call({"do": "raise", "to": 700}); await wait(0.2); other.call({"do": "call"}); await wait(0.6)
	expect(not h._raise.visible and h._call.text.contains("700"), "only an all-in call is left: %s" % h._call.text); await shot("allin_call")
	await press(h._call); await wait(0.8); expect(g.phase == "runout" and not g.view_for(0).reveal[4].is_empty(), "all-in: hands are shown"); await shot("runout")
	while g.phase == "runout": g.step(); Net._broadcast(); Net._bot_timer.stop(); await wait(1.0)
	await wait(3.0); await shot("showdown")
	expect(g.stacks[0] == 3100 and main.table._stacks[0].amount == 3100 and main.table._pot.amount == 0, "I win the pot: %s" % [g.stacks])
	expect(h._next.visible, "next hand button"); await press(h._next); await wait(2.5); expect(g.round_no == 2, "next hand is dealt"); await shot("next")
	main.show_menu(); await wait(0.2); main.show_setup(true); await wait(0.2); await shot("setup")
	for on in [true, false]:
		await press(main.screen.find_child("Mode", true, false).get_child(1 if on else 0)); await wait(0.2)
		expect(Loc.online == on, "host screen: %s" % ("online" if on else "local"))
		main.show_join(); await wait(0.3); await shot("join_online" if on else "join_local")
		expect((Net._listener == null) == on, "only local mode searches the network"); main.show_setup(true); await wait(0.2)
	Loc.online = true; main.show_join(); main._connect("AB2"); expect(main.where == "join" and not Net.online, "short code refused")
	Loc.lang = "en"; main.show_menu(); await wait(0.2); main.screen.add_child(Hud.rules_panel()); await wait(0.3); await shot("rules")
