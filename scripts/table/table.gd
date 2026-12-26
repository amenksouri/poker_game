class_name Table3D
extends Node3D
## The poker table in 3D. It only shows a view of the game; the host decides everything.

const A := 6.3                       # half width and depth of the felt
const B := 3.55
const HAND_DEPTH := 6.2
const PLACES := {2: [Vector2(0, -1)], 3: [Vector2(-.8, -.62), Vector2(.8, -.62)], 4: [Vector2(-1, -.05), Vector2(0, -1), Vector2(1, -.05)],
	5: [Vector2(-.99, .16), Vector2(-.6, -.86), Vector2(.6, -.86), Vector2(.99, .16)],
	6: [Vector2(-.98, .26), Vector2(-.76, -.76), Vector2(0, -1), Vector2(.76, -.76), Vector2(.98, .26)]}

var view := {}
var cam: Camera3D
var board_size := 1.75 if Look.phone else 1.6
var seat_size := 1.3 if Look.phone else 1.05
var _root := Node3D.new()
var _board: Array = []
var _hole: Array = []                # per seat: its two cards
var _stacks: Array = []
var _bets: Array = []
var _pot: Chips
var _button: MeshInstance3D
var _ring: MeshInstance3D
var _clock := 0.0
var _busy_until := 0.0               # the current animation ends here


func _ready() -> void:
	_build_room()
	add_child(_root)
	get_viewport().size_changed.connect(_resized)
	_resized()

func _resized() -> void:
	var s := get_viewport().get_visible_rect().size
	cam.fov = rad_to_deg(2 * atan(tan(deg_to_rad(17.3)) * maxf(1.0, 1.7 / (s.x / s.y))))
	if not view.is_empty():
		_place_hand()

# ---------------------------------------------------------------- room

func _surface(n: String, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://assets/surfaces/%s.jpg" % n)
	m.roughness = rough
	m.metallic_specular = 0.2 if rough > 0.9 else 0.5
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return m

func _plain(c: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	return m

func _part(mesh: Mesh, at: Vector3, mat: Material, parent: Node3D = self) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = mesh
	i.position = at
	i.material_override = mat
	parent.add_child(i)
	return i

## Outline of a racetrack table grown outwards by g.
func _outline(g: float, steps := 40) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in steps * 2 + 2:
		var right := i <= steps
		var a := -PI / 2 + PI * i / steps if right else PI / 2 + PI * (i - steps - 1) / steps
		out.append(Vector2((A - B) * (1 if right else -1) + cos(a) * (B + g), sin(a) * (B + g)))
	return out

## Sweeps a profile (outward offset, height) around the table.
func _sweep(profile: Array, uv := 0.5) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := profile.map(func(p): return _outline(p.x))
	var n: int = rings[0].size()
	var along := 0.0
	for i in n:
		var j := (i + 1) % n
		var step: float = rings[0][i].distance_to(rings[0][j]) * uv
		for k in profile.size() - 1:
			var q := []
			for e in [[i, k], [j, k], [j, k + 1], [i, k], [j, k + 1], [i, k + 1]]:
				var p: Vector2 = rings[e[1]][e[0]]
				q.append([Vector3(p.x, profile[e[1]].y, p.y), Vector2(along + (step if e[0] == j else 0.0), float(e[1]) / profile.size() * 0.6)])
			for v in q:
				st.set_smooth_group(0)
				st.set_uv(v[1])
				st.add_vertex(v[0])
		along += step
	st.index()
	st.generate_normals()
	return st.commit()

func _felt() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var o := _outline(0.05)
	for i in o.size():
		for p in [Vector2.ZERO, o[i], o[(i + 1) % o.size()]]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(p.x / 14.0 + 0.5, p.y / 8.4 + 0.5) * 0.86 + Vector2(0.07, 0.07))
			st.add_vertex(Vector3(p.x, 0, p.y))
	return st.commit()

func _build_room() -> void:
	cam = Camera3D.new()
	add_child(cam)
	cam.look_at_from_position(Vector3(0, 12.2, 9.0), Vector3(0, 0, 0.55))
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.02, 0.02)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1.0, 0.92, 0.82)
	env.ambient_light_energy = 0.4
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var lamp := SpotLight3D.new()
	lamp.light_color = Color(1.0, 0.89, 0.72)
	lamp.light_energy = 0.75
	lamp.spot_range = 20
	lamp.spot_angle = 50
	lamp.spot_attenuation = 0.6
	lamp.spot_angle_attenuation = 1.3
	add_child(lamp)
	lamp.look_at_from_position(Vector3(0.4, 9.5, -1.4), Vector3(0, 0, 0.2), Vector3.FORWARD)
	var key := DirectionalLight3D.new()
	key.rotation_degrees = Vector3(-62, -28, 0)
	key.light_energy = 0.42
	key.light_color = Color(1.0, 0.94, 0.84)
	key.shadow_enabled = true
	key.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	key.directional_shadow_max_distance = 26
	key.shadow_bias = 0.03
	key.shadow_normal_bias = 0.8
	add_child(key)
	var front := DirectionalLight3D.new()  # lights only the hand held towards the camera
	front.light_cull_mask = 2
	front.light_energy = 0.1
	add_child(front)
	front.global_transform.basis = cam.global_transform.basis
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(60, 60)
	var tiles := _surface("tiles", 0.5)
	tiles.uv1_scale = Vector3(23, 23, 1)
	tiles.albedo_color = Color(0.22, 0.2, 0.2)
	_part(floor_mesh, Vector3(0, -6, 0), tiles)
	var felt := _surface("felt", 0.97)
	felt.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(_felt(), Vector3.ZERO, felt)
	var line := _plain(Color(0.86, 0.7, 0.36), 0.8)
	line.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(_sweep([Vector2(-1.32, 0.004), Vector2(-1.28, 0.004)]), Vector3.ZERO, line)
	var wood := _surface("wood", 0.35)
	wood.cull_mode = BaseMaterial3D.CULL_DISABLED
	_part(_sweep([Vector2(0.0, 0.0), Vector2(0.0, 0.05), Vector2(0.22, 0.06)], 0.25), Vector3.ZERO, wood)
	var leather := _plain(Color(0.17, 0.085, 0.06), 0.45)       # padded armrest
	leather.cull_mode = BaseMaterial3D.CULL_DISABLED
	var pad := []
	for i in 13:
		var a := PI * i / 12.0
		pad.append(Vector2(0.52 - cos(a) * 0.32, 0.04 + sin(a) * 0.26))
	pad.append(Vector2(0.84, -0.5))
	_part(_sweep(pad), Vector3.ZERO, leather)
	_ring = _part(TorusMesh.new(), Vector3.ZERO, _plain(Color(1, 0.8, 0.3), 0.5))
	_ring.mesh.inner_radius = 0.95
	_ring.mesh.outer_radius = 1.0
	_ring.material_override.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ring.material_override.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_ring.visible = false

# ---------------------------------------------------------------- places

## Direction of a seat, my own at the bottom, then clockwise.
func dir_of(seat: int) -> Vector2:
	var n: int = view.names.size()
	var rel: int = posmod(seat - view.you, n)
	return Vector2(0, 1) if rel == 0 else PLACES[n][rel - 1]

func _on_felt(d: Vector2, k: float) -> Vector3:
	return Vector3(d.x * A * k, 0, d.y * B * k)

func rim_point(seat: int) -> Vector3:
	return _on_felt(dir_of(seat), 1.12) + Vector3(0, 0.3, 0)

func cards_point(seat: int) -> Vector3:
	return _on_felt(dir_of(seat), 0.79)

func bet_point(seat: int) -> Vector3:
	var d := dir_of(seat)
	if d.y == 1:
		return Vector3(0, 0, 1.75)
	if absf(d.x) < 0.1:
		return Vector3(0, 0, -1.62)
	return Vector3(d.x * A * 0.56, 0, d.y * B * 0.5)

func stack_point(seat: int) -> Vector3:
	var d := dir_of(seat)
	if d.y == 1:
		return Vector3(-3.1, 0, 2.5)
	if absf(d.x) < 0.1:
		return Vector3(-1.05, 0, -2.85)
	return cards_point(seat) + Vector3(0.1 * signf(d.x), 0, 1.15 if d.y > -0.5 else 0.0) + (Vector3(-1.5 * signf(d.x), 0, -0.1) if d.y <= -0.5 else Vector3.ZERO)

func pot_point() -> Vector3:
	return Vector3(0, 0, 0.92)

func _button_point(seat: int) -> Vector3:
	var d := dir_of(seat)
	if d.y == 1:
		return Vector3(-1.45, 0, 2.2)
	if absf(d.x) < 0.1:
		return Vector3(1.15, 0, -2.6)
	return cards_point(seat) + (Vector3(-1.05 * signf(d.x), 0, 0.35) if d.y > -0.5 else Vector3(0.3 * signf(d.x), 0, 1.05))

func _flat(p: Vector3, size: float, yaw := 0.0, down := false) -> Transform3D:
	var b := Basis(Vector3.UP, yaw)
	if down:
		b = b * Basis(Vector3.BACK, PI)
	return Transform3D(b * Basis.from_scale(Vector3(size, 1, size)), p + Vector3(0, 0.008, 0))

func _hole_at(seat: int, i: int, open: bool) -> Transform3D:
	if seat == view.you:
		var vs := get_viewport().get_visible_rect().size
		var c := cam.project_position(Vector2(vs.x / 2, vs.y * 0.855), HAND_DEPTH)
		var cb := cam.global_transform.basis
		var b := Basis(cb.x, cb.z, -cb.y)
		var u := i - 0.5
		return Transform3D(b * Basis(Vector3.UP, -u * 0.1), c + b.x * u * 0.7 + b.y * i * 0.012)
	var p := cards_point(seat)
	if open:                         # shown hands stand clear of each other
		return _flat(p + Vector3((i - 0.5) * 0.66 * seat_size * 1.15, 0.01 * i, 0), seat_size * 1.15)
	return _flat(p + Vector3((i - 0.5) * 0.4, 0.01 * i, 0), seat_size, (0.5 - i) * 0.16, true)

func _board_at(i: int, up := 0.0) -> Transform3D:
	return _flat(Vector3((i - 2) * (Card3D.W * board_size + 0.1), 0, -0.42 - up), board_size)

func board_point() -> Vector3:
	return Vector3(0, 0, -0.42)

# ---------------------------------------------------------------- views

func reset() -> void:
	for c in _root.get_children():
		c.queue_free()
	_board = []
	_hole = []
	_stacks = []
	_bets = []
	view = {}
	_ring.visible = false
	_busy_until = 0.0

func my_turn() -> bool:
	return not view.is_empty() and view.turn == view.you and view.phase == "bet"

func _pile(at: Vector3) -> Chips:
	var c := Chips.new()
	c.position = at
	_root.add_child(c)
	return c

## Chips sliding from one place to another; the table settles when they land.
func _slide(from: Vector3, to: Vector3, amount: int, wait: float, dur := 0.38, sound := "chip") -> void:
	if amount <= 0:
		return
	var c := _pile(from)
	c.amount = amount
	c.visible = false
	var tw := c.create_tween()
	tw.tween_interval(maxf(wait, 0.001))
	tw.tween_callback(func(): c.visible = true)
	tw.tween_property(c, "position", to, dur).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func(): Sfx.play(sound, -7); c.queue_free(); _settle())
	_busy_until = maxf(_busy_until, _clock + wait + dur)

## Runs f after a delay, unless the node it concerns is gone by then.
func _later(node: Node, wait: float, f: Callable) -> void:
	var tw := node.create_tween()
	tw.tween_interval(maxf(wait, 0.001))
	tw.tween_callback(f)

func _settle() -> void:
	if view.is_empty() or _clock < _busy_until - 0.05:
		return
	var over: bool = view.phase in ["round_end", "match_end"]
	for s in view.names.size():
		_stacks[s].amount = view.stacks[s]
		_bets[s].amount = view.bets[s]
	_pot.amount = 0 if over else view.pot

func set_view(v: Dictionary, events: Array) -> void:
	var n: int = v.names.size()
	var fresh := view.is_empty()
	var dealt := fresh or events.any(func(e): return e.type == "deal")
	view = v
	if fresh:
		_pot = _pile(pot_point())
		for s in n:
			_stacks.append(_pile(stack_point(s)))
			_bets.append(_pile(bet_point(s)))
			_stacks[s].amount = v.stacks[s]
			_hole.append([])
		_button = _part(Chips.shape(0.24, 0.06), _button_point(v.button) + Vector3(0, 0.03, 0), Chips.paint("dealer"), _root)
	var at := 0.0                             # when the next thing happens
	if dealt:
		_clear_cards()
		_pot.amount = 0
		create_tween().tween_property(_button, "position", _button_point(v.button) + Vector3(0, 0.03, 0), 0.4).set_trans(Tween.TRANS_CUBIC)
		at = _deal(v)
	for e in events:
		match e.type:
			"bet":
				if not dealt:
					_stacks[e.seat].amount = maxi(0, _stacks[e.seat].amount - e.amount)
				_slide(stack_point(e.seat), bet_point(e.seat), e.amount, 0.0 if dealt else at)
				if not dealt: at += 0.4
			"check":
				Sfx.play("knock", -8)
			"fold":
				_muck(e.seat)
			"refund":
				_slide(bet_point(e.seat), stack_point(e.seat), e.amount, at)
			"collect":
				_later(_pot, at, func(): for b in _bets: b.amount = 0)
				for s in n:
					_slide(bet_point(s), pot_point(), e.bets[s], at + 0.05, 0.4, "chips" if s == e.bets.find(e.bets.max()) else "chip")
				at += 0.5
			"round_end":
				at += 0.7 if v.result.show else 0.1
				_later(_pot, at, _show_winner.bind(v.round))
				for s in n:
					_slide(pot_point(), stack_point(s), e.gains[s], at + 0.35, 0.55, "chips")
				_later(_pot, at + 0.35, func(): _pot.amount = 0)
	_place_board(at)
	_reveal()
	# hands of players who left the hand, after a reconnection for instance
	for s in n:
		if v.folded[s] and not _hole[s].is_empty() and s != v.you:
			_muck(s)
	_settle()

func _clear_cards() -> void:
	for c in _board:
		c.queue_free()
	_board = []
	for h in _hole:
		for c in h:
			c.queue_free()
		h.clear()

func _deal(v: Dictionary) -> float:
	var n: int = v.names.size()
	var from := _flat(_button_point(v.button) + Vector3(0, 0.15, 0), 1.0, 0.0, true)
	var k := 0
	for i in 2:
		for r in range(1, n + 1):
			var s: int = (v.button + r) % n
			if not v.active[s] or v.folded[s] and s != v.you:
				continue
			var c := Card3D.new(v.hand[i] if s == v.you else -1)
			_root.add_child(c)
			c.snap(from)
			c.visible = false
			var wait := 0.15 + k * 0.11
			_later(c, wait, c.show)
			c.fly(_hole_at(s, i, false), 0.38, 0.5, wait)
			if s == v.you:
				c.layers = 3
				c.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			_hole[s].append(c)
			k += 1
	return k * 0.11

func _place_hand() -> void:
	for i in _hole[view.you].size() if not _hole.is_empty() else 0:
		_hole[view.you][i].fly(_hole_at(view.you, i, true), 0.2)

func _place_board(wait: float) -> void:
	for i in view.board.size():
		if i < _board.size():
			continue
		var c := Card3D.new(view.board[i])
		c.big = Look.phone
		_root.add_child(c)
		c.snap(_flat(_button_point(view.button) + Vector3(0, 0.15, 0), board_size, 0.0, true))
		c.visible = false
		var w: float = wait + (i * 0.16 if view.board.size() == 3 else 0.0)
		_later(c, w, c.show)
		c.sound = "place"
		c.fly(_board_at(i), 0.5, 0.8, w)
		_board.append(c)

func _muck(s: int) -> void:
	if s == view.you:
		for c in _hole[s]:
			c.tint = Color(0.45, 0.43, 0.42)
		Sfx.play("slide", -8)
		return
	for c in _hole[s]:
		c.fly(_flat(Vector3(0, 0, -1.5), 0.6, 1.0, true), 0.45, 0.2)
		c.free_on_arrival = true
	_hole[s].clear()

func _reveal() -> void:
	for s in view.names.size():
		if s == view.you or view.reveal[s].is_empty() or _hole[s].size() != 2 or _hole[s][0].id >= 0:
			continue
		for i in 2:
			var old: Card3D = _hole[s][i]
			var c := Card3D.new(view.reveal[s][i])
			c.big = Look.phone
			_root.add_child(c)
			c.snap(old.transform)
			old.queue_free()
			c.sound = "place"
			c.fly(_hole_at(s, i, true), 0.45, 0.6)
			_hole[s][i] = c

## Lifts the winning five cards and dims the others.
func _show_winner(round_no: int) -> void:
	if view.is_empty() or view.round != round_no or view.result.is_empty() or not view.result.show:
		return
	var five: Array = view.result.five
	for i in _board.size():
		var on := five.has(_board[i].id)
		_board[i].tint = Color(1.0, 0.93, 0.68) if on else Color(0.55, 0.53, 0.52)
		_board[i].fly(_board_at(i, 0.14 if on else 0.0), 0.25)
	for h in _hole:
		for c in h:
			c.tint = Color(1.0, 0.93, 0.68) if five.has(c.id) else Color(0.55, 0.53, 0.52)

func _process(d: float) -> void:
	_clock += d
	if view.is_empty():
		return
	_ring.visible = view.turn >= 0 and view.turn != view.you and view.phase == "bet"
	if _ring.visible:
		_ring.position = cards_point(view.turn) + Vector3(0, 0.01, 0)
		_ring.scale = Vector3(1, 0.15, 1) * (1.0 + 0.05 * sin(_clock * 5))
		_ring.material_override.albedo_color.a = 0.6 + 0.3 * sin(_clock * 5)
