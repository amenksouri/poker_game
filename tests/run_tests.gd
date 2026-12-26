extends SceneTree
## godot --headless --path . -s tests/run_tests.gd -- [matches] [seed]
const R := preload("res://scripts/core/rules.gd")
const G := preload("res://scripts/core/game_state.gd")
const B := preload("res://scripts/core/bot.gd")
var fails := 0
var checks := 0

func ok(c: bool, what: String) -> void:
	checks += 1
	if not c:
		fails += 1
		print("FAIL ", what)

func cards(t: String) -> Array:
	return Array(t.split(" ")).map(func(x): return "shdc".find(x[-1]) * 13 + "A23456789TJQK".find(x[0]))

## Brute force reference: classify exactly five cards the slow, obvious way.
func slow5(c: Array) -> Array:
	var vs := c.map(R.value); vs.sort(); vs.reverse()
	var groups := {}
	for v in vs: groups[v] = groups.get(v, 0) + 1
	var ks := groups.keys(); ks.sort_custom(func(a, b): return groups[a] > groups[b] or groups[a] == groups[b] and a > b)
	var shape := ks.map(func(k): return groups[k])
	var fl := c.all(func(x): return R.suit(x) == R.suit(c[0]))
	var st: int = vs[0] if ks.size() == 5 and vs[0] - vs[4] == 4 else (5 if vs == [14, 5, 4, 3, 2] else 0)
	if st and fl: return [8, st]
	if shape == [4, 1]: return [7] + ks
	if shape == [3, 2]: return [6] + ks
	if fl: return [5] + ks
	if st: return [4, st]
	if shape == [3, 1, 1]: return [3] + ks
	if shape == [2, 2, 1]: return [2] + ks
	if shape == [2, 1, 1, 1]: return [1] + ks
	return [0] + ks

func slow7(c: Array) -> Array:
	var best := []
	for i in 7: for j in range(i + 1, 7):
		var five := []
		for k in 7: if k != i and k != j: five.append(c[k])
		var s := slow5(five)
		if best.is_empty() or s > best: best = s
	return best

func rank_tests() -> void:
	var order := ["2s 4h 7d 9c Js 3h Kd", "2s 2h 7d 9c Js 3h Kd", "2s 2h 7d 7c Js 3h Kd", "2s 2h 2d 9c Js 4h Kd", "As 2h 3d 4c 5s 9h Kd", "9s Th Jd Qc Ks 2h 3d", "2s 5s 9s Js Ks Ah Ad", "3s 3h 3d 9c 9s Ah Kd", "4s 4h 4d 4c Js Jh Jd", "As 2s 3s 4s 5s Kh Kd", "Ts Js Qs Ks As 2h 3d"]
	for i in order.size() - 1:
		ok(R.score(cards(order[i])) < R.score(cards(order[i + 1])), "%s < %s" % [order[i], order[i + 1]])
	ok(R.score(cards("As Kh 9d 9c 5s 3h 2d")) == R.score(cards("Ad Kc 9s 9h 5c 4d 2c")), "sixth card never breaks a tie")
	ok(R.score(cards("As Ah Kd Kc Qs Qh 2d")) > R.score(cards("Ad Ac Ks Kh Js Jh 2c")), "three pairs keep the best kicker")
	var rng := RandomNumberGenerator.new(); rng.seed = 5
	var bad := 0
	for t in 1500:
		var a := []; var b := []
		while a.size() < 7:
			var c := rng.randi_range(0, 51)
			if not a.has(c): a.append(c)
		b = a.slice(0, 5)
		while b.size() < 7:
			var c := rng.randi_range(0, 51)
			if not b.has(c): b.append(c)
		var fa := R.score(a); var fb := R.score(b); var sa := slow7(a); var sb := slow7(b)
		if signi(fa - fb) != (1 if sa > sb else (-1 if sa < sb else 0)) or R.category(fa) != sa[0]: bad += 1
		if R.best_five(a).size() != 5 or R.score(R.best_five(a)) != fa: bad += 1
	ok(bad == 0, "1500 random hands agree with the brute-force ranking (%d differ)" % bad)

func table(k: int, st := []) -> GameState:
	var g := G.new(range(k).map(func(i): return "P%d" % i), {"stack": 1000, "blind": 20, "rising": false})
	if not st.is_empty(): g.stacks = st.duplicate()
	g.button = k - 1                              # next hand: seat 0 deals
	return g

## Deck dealing the given hole cards (seat order from the small blind) and board.
func rig(holes: Array, board: String) -> Array:
	var seq := []
	for k in 2: for h in holes: seq.append(cards(h)[k])
	var b := cards(board)
	var used := seq + b
	var free := range(52).filter(func(c): return not used.has(c))
	seq += [free[0]] + b.slice(0, 3) + [free[1], b[3], free[2], b[4]]
	var d := range(52).filter(func(c): return not seq.has(c))
	seq.reverse()
	return d + seq

func bet_tests() -> void:
	var g := table(3); g.start_round()
	ok(g.sb_seat == 1 and g.bb_seat == 2 and g.turn == 0, "three players: dealer acts first before the flop")
	ok(g.act(1, {"do": "call"}) == "err_turn", "out of turn refused")
	ok(g.act(0, {"do": "raise", "to": 30}) == "err_amount", "raise below the minimum refused")
	ok(g.act(0, {"do": "raise", "to": 1001}) == "err_amount", "raise above the stack refused")
	ok(g.act(0, {"do": "raise", "to": 60}) == "" and g.min_to(1) == 100, "minimum re-raise follows the last raise")
	g.act(1, {"do": "fold"}); g.act(2, {"do": "call"})
	ok(g.street == 1 and g.turn == 2 and g.board.size() == 3 and g.view_for(0).pot == 130, "flop: first seat after the dealer acts, pot 130")
	g.act(2, {"do": "call"}); g.act(0, {"do": "raise", "to": 20}); g.act(2, {"do": "fold"})
	ok(g.phase == "round_end" and g.stacks == [1070, 990, 940] and not g.result.show, "uncalled bet returns, no cards shown: %s" % [g.stacks])
	ok(g.view_for(1).reveal == [[], [], []], "folded win reveals nothing")
	g = table(2); g.start_round()
	ok(g.sb_seat == 0 and g.turn == 0, "heads-up: dealer is small blind and acts first")
	g.act(0, {"do": "call"}); ok(g.turn == 1 and g.street == 0, "big blind keeps the option")
	g.act(1, {"do": "call"}); ok(g.street == 1 and g.turn == 1, "heads-up after the flop: big blind first")
	# short all-in does not reopen the raise
	g = table(3, [1000, 1000, 130]); g.start_round()
	g.act(0, {"do": "raise", "to": 100}); g.act(1, {"do": "call"}); g.act(2, {"do": "raise", "to": 130})
	ok(g.turn == 0 and not g.can_raise(0) and g.to_call(0) == 30, "short all-in: call or fold only")
	ok(g.act(0, {"do": "raise", "to": 400}) == "err_raise", "raise refused after a short all-in")
	# side pots: seat 1 short with the best hand, seat 2 middle, seat 0 deep
	g = table(3, [1000, 100, 400]); g.next_deck = rig(["As Ah", "Ks Kh", "Qs Qh"], "2c 7d 9h 3s 4c"); g.start_round()
	g.act(0, {"do": "raise", "to": 1000}); g.act(1, {"do": "call"}); g.act(2, {"do": "call"})
	ok(g.phase == "runout" and g.view_for(0).reveal[1].size() == 2, "all-in: hands are shown while the board runs out")
	while g.phase == "runout": g.step()
	ok(g.stacks == [600, 300, 600] and g.result.pots.size() == 2, "side pot: %s" % [g.stacks])
	# split with an odd chip
	g = table(3, [1000, 1000, 1000]); g.next_deck = rig(["As Kd", "Ah Kc", "2h 7d"], "Qc Jd Ts 3s 4c"); g.start_round()
	g.act(0, {"do": "raise", "to": 45}); g.act(1, {"do": "call"}); g.act(2, {"do": "call"})
	for k in 3:
		for x in 3: if g.phase == "bet": g.act(g.turn, {"do": "call"})
	ok(g.stacks == [955, 1023, 1022], "split pot, odd chip left of the dealer: %s" % [g.stacks])
	# blind bigger than the stack
	g = table(2, [1995, 5]); g.start_round()
	ok(g.phase == "runout" and g.put == [5, 5], "big blind all-in for less needs no more betting: %s %s" % [g.phase, g.put])

func hidden_tests() -> void:
	var g := table(4); g.start_round()
	var s := JSON.stringify(g.view_for(1))
	var v := g.view_for(1)
	ok(v.reveal == [[], [], [], []] and v.hand == g.hands[1] and not s.contains("deck"), "a view holds only that player's cards")

func matches(count: int, seed_: int) -> void:
	seed(seed_)
	var hands := 0; var shows := 0; var wins := {}
	for m in count:
		var k := 2 + m % 5
		var g := G.new(range(k).map(func(i): return ["Sami", "Leïla", "Hédi", "Salma", "Mongi", "Rim"][i]), {"stack": 1000, "blind": 20, "rising": true})
		g.rng.seed = seed_ * 1000 + m
		g.start_round()
		var steps := 0
		while g.phase != "match_end" and steps < 6000:
			steps += 1
			if g.phase == "round_end":
				hands += 1; shows += int(g.result.show); g.next_round()
			elif g.phase == "runout": g.step()
			else:
				var a := B.choose(g.view_for(g.turn))
				var e := g.act(g.turn, a)
				if e != "": ok(false, "bot move refused %s %s" % [e, a]); return
			var sum: int = g.stacks.reduce(func(x, y): return x + y, 0) + (0 if g.phase in ["round_end", "match_end"] else g.put.reduce(func(x, y): return x + y, 0))
			if sum != k * 1000 or g.stacks.min() < 0: ok(false, "chips changed: %d of %d" % [sum, k * 1000]); return
			var seen := g.board.duplicate()
			for h in g.hands: seen.append_array(h)
			for c in seen: if seen.count(c) > 1: ok(false, "card dealt twice"); return
		ok(g.phase == "match_end" and g.stacks[g.match_winner] == k * 1000, "match %d of %d players ends (%d steps)" % [m, k, steps])
	print("%d matches, %d hands, %d%% went to showdown" % [count, hands, 100 * shows / maxi(hands, 1)])

func _init() -> void:
	var a := OS.get_cmdline_user_args()
	var sd := int(a[1]) if a.size() > 1 else 1
	if sd == 1:
		rank_tests(); bet_tests(); hidden_tests()
		var e := B.equity(cards("As Ah"), [], 1, 1500); ok(absf(e - 0.852) < 0.04, "aces heads-up win about 85%%: %.3f" % e)
		var t := Time.get_ticks_msec(); B.equity(cards("As Kh"), [], 5); print("one bot decision: %d ms" % (Time.get_ticks_msec() - t))
	matches(int(a[0]) if a.size() > 0 else 5, sd)
	print("%d checks, %d failed" % [checks, fails])
	quit(1 if fails else 0)
