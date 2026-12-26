class_name GameState
extends RefCounted
## No-limit Texas Hold'em tournament table. Only the host owns one; players see view_for().

signal event(e: Dictionary)

const LEVEL_HANDS := 8                     # hands before the blinds go up

var names: Array
var options: Dictionary
var rng := RandomNumberGenerator.new()
var n := 0
var stacks: Array = []
var active: Array = []                     # still has chips in the match
var phase := "idle"                        # bet, runout, round_end, match_end
var round_no := 0
var button := -1
var sb_seat := -1
var bb_seat := -1
var big := 20
var street := 0                            # 0 preflop, 1 flop, 2 turn, 3 river
var deck: Array = []
var hands: Array = []
var board: Array = []
var bets: Array = []                       # this street
var put: Array = []                        # whole hand
var folded: Array = []
var acted_at: Array = []                   # price when the seat last acted, -1 = not yet
var last: Array = []                       # last action shown on the plate
var current := 0
var min_raise := 0
var turn := -1
var result := {}
var match_winner := -1
var next_deck: Array = []                  # tests: fixed deck for the next hand


func _init(player_names: Array, opts: Dictionary) -> void:
	names = player_names
	options = Rules.DEFAULTS.duplicate()
	options.merge(opts, true)
	n = names.size()
	stacks = range(n).map(func(_i): return options.stack)
	active = range(n).map(func(_i): return true)
	rng.randomize()

func _next(from: int, ok: Callable) -> int:
	for k in range(1, n + 1):
		var s := (from + k) % n
		if ok.call(s):
			return s
	return -1

func in_hand(s: int) -> bool:
	return active[s] and not folded[s]

func _with_chips() -> Array:
	return range(n).filter(func(s): return in_hand(s) and stacks[s] > 0)

# ---------------------------------------------------------------- dealing

func start_round() -> void:
	round_no += 1
	big = options.blind
	if options.rising:
		big = options.blind << mini((round_no - 1) / LEVEL_HANDS, 10)
	if button < 0:
		button = rng.randi_range(0, n - 1)
	button = _next(button, func(s): return active[s])
	deck = range(52)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	if not next_deck.is_empty():
		deck = next_deck
		next_deck = []
	var zero := func(v): return range(n).map(func(_i): return v)
	bets = zero.call(0)
	put = zero.call(0)
	acted_at = zero.call(-1)
	last = zero.call("")
	folded = active.map(func(a): return not a)
	hands = range(n).map(func(_i): return [])
	board = []
	street = 0
	result = {}
	phase = "bet"
	event.emit({"type": "deal", "button": button})
	var s := button
	for k in 2 * active.count(true):
		s = _next(s, func(x): return active[x])
		hands[s].append(deck.pop_back())
	# heads-up, the dealer posts the small blind
	sb_seat = button if active.count(true) == 2 else _next(button, func(x): return active[x])
	bb_seat = _next(sb_seat, func(x): return active[x])
	_pay(sb_seat, big / 2, "small")
	_pay(bb_seat, big, "big")
	current = big
	min_raise = big
	_advance(bb_seat)

func _pay(s: int, amount: int, kind: String) -> void:
	amount = mini(amount, stacks[s])
	stacks[s] -= amount
	bets[s] += amount
	put[s] += amount
	last[s] = kind if stacks[s] > 0 or kind in ["small", "big"] else "allin"
	event.emit({"type": "bet", "seat": s, "amount": amount, "kind": last[s]})

# ---------------------------------------------------------------- betting

## What the seat to act must add to stay in.
func to_call(s: int) -> int:
	return clampi(current - bets[s], 0, stacks[s])

func can_raise(s: int) -> bool:
	if stacks[s] <= current - bets[s] or not _with_chips().any(func(x): return x != s):
		return false
	# an all-in smaller than a full raise does not reopen the betting
	return acted_at[s] < 0 or current - acted_at[s] >= min_raise

func min_to(s: int) -> int:
	return mini(current + min_raise, stacks[s] + bets[s])

func act(s: int, a: Dictionary) -> String:
	if phase != "bet" or s != turn:
		return "err_turn"
	match a.get("do", ""):
		"fold":
			folded[s] = true
			last[s] = "fold"
			event.emit({"type": "fold", "seat": s})
		"call":
			if to_call(s) == 0:
				last[s] = "check"
				event.emit({"type": "check", "seat": s})
			else:
				_pay(s, to_call(s), "call")
		"raise":
			var to: int = a.get("to", 0)
			if not can_raise(s):
				return "err_raise"
			if to < min_to(s) or to > stacks[s] + bets[s]:
				return "err_amount"
			var opening := current == 0
			_pay(s, to - bets[s], "bet" if opening else "raise")
			if to - current >= min_raise:
				min_raise = to - current
			current = to
		_:
			return "err_turn"
	acted_at[s] = current
	_advance(s)
	return ""

func _needs_action(s: int) -> bool:
	if not in_hand(s) or stacks[s] == 0:
		return false
	if _with_chips().size() == 1:            # everyone else is all-in: only a real call is left
		for o in n:
			if o != s and in_hand(o) and bets[o] > bets[s]:
				return true
		return false
	return acted_at[s] < 0 or bets[s] < current

func _advance(from: int) -> void:
	if range(n).filter(in_hand).size() > 1:
		turn = _next(from, _needs_action)
		if turn >= 0:
			return
	turn = -1
	_collect()
	if range(n).filter(in_hand).size() == 1 or street == 3:
		_finish()
	elif _with_chips().size() <= 1:
		phase = "runout"                       # the host reveals the rest card by card
	else:
		_street()
		_advance(button)

## Ends a betting round: an uncalled part goes back, the rest joins the pot.
func _collect() -> void:
	var order := range(n)
	order.sort_custom(func(a, b): return bets[a] > bets[b])
	var extra: int = bets[order[0]] - bets[order[1]]
	if extra > 0:
		var s: int = order[0]
		stacks[s] += extra
		bets[s] -= extra
		put[s] -= extra
		event.emit({"type": "refund", "seat": s, "amount": extra})
	if bets.max() > 0:
		event.emit({"type": "collect", "bets": bets.duplicate()})
	for s in n:
		bets[s] = 0
		acted_at[s] = -1
	current = 0
	min_raise = big

func _street() -> void:
	street += 1
	deck.pop_back()                           # burn
	var fresh := []
	for i in (3 if street == 1 else 1):
		fresh.append(deck.pop_back())
	board.append_array(fresh)
	for s in n:
		if in_hand(s) and stacks[s] > 0:
			last[s] = ""
	event.emit({"type": "street", "cards": fresh})

## All-in: one more street. The host calls this on a timer.
func step() -> void:
	if phase != "runout":
		return
	if street < 3:
		_street()
	else:
		_finish()

# ---------------------------------------------------------------- showdown

## Main pot and side pots: [{amount, seats}]
func pots() -> Array:
	var levels := {}
	for s in n:
		if in_hand(s) and put[s] > 0:
			levels[put[s]] = true
	var steps := levels.keys()
	steps.sort()
	var out := []
	var done := 0
	for i in steps.size():
		var amount := 0
		for s in n:
			var top: int = put[s] if i == steps.size() - 1 else mini(put[s], steps[i])
			amount += maxi(0, top - done)
		var seats := range(n).filter(func(s): return in_hand(s) and put[s] >= steps[i])
		if not out.is_empty() and out[-1].seats == seats:
			out[-1].amount += amount
		else:
			out.append({"amount": amount, "seats": seats})
		done = steps[i]
	return out

func _finish() -> void:
	var left := range(n).filter(in_hand)
	var show := left.size() > 1
	var gains := range(n).map(func(_i): return 0)
	var scores := range(n).map(func(s): return Rules.score(hands[s] + board) if show and in_hand(s) else -1)
	var won := []
	for p in pots():
		var best: int = p.seats.map(func(s): return scores[s]).max()
		var w: Array = p.seats.filter(func(s): return scores[s] == best)
		w.sort_custom(func(a, b): return posmod(a - button - 1, n) < posmod(b - button - 1, n))
		var share: int = p.amount / w.size()
		for i in w.size():                       # odd chips go left of the dealer
			gains[w[i]] += share + (1 if i < p.amount % w.size() else 0)
		won.append({"amount": p.amount, "seats": w})
	for s in n:
		stacks[s] += gains[s]
	var out := []
	for s in n:
		if active[s] and stacks[s] == 0:
			active[s] = false
			out.append(s)
	var top: int = won[0].seats[0]
	result = {"show": show, "pots": won, "gains": gains, "scores": scores, "out": out,
		"five": Rules.best_five(hands[top] + board) if show else []}
	phase = "round_end"
	if active.count(true) == 1:
		phase = "match_end"
		match_winner = active.find(true)
	event.emit({"type": "round_end", "gains": gains})

func next_round() -> void:
	if phase == "round_end":
		start_round()

# ---------------------------------------------------------------- views

## Everything seat s may know, and nothing more.
func view_for(s: int) -> Dictionary:
	var open: bool = phase == "runout" or phase in ["round_end", "match_end"] and result.show
	var reveal := range(n).map(func(i): return hands[i].duplicate() if open and not folded[i] else [])
	var mine := phase == "bet" and turn == s
	return {"you": s, "names": names, "stacks": stacks.duplicate(), "active": active.duplicate(), "folded": folded.duplicate(),
		"bets": bets.duplicate(), "last": last.duplicate(), "hand": hands[s].duplicate(), "board": board.duplicate(), "reveal": reveal,
		"pot": put.reduce(func(a, b): return a + b, 0) - bets.reduce(func(a, b): return a + b, 0),
		"phase": phase, "street": street, "turn": turn, "button": button, "blind": big, "round": round_no, "current": current,
		"to_call": to_call(s) if mine else 0, "can_raise": mine and can_raise(s), "min_to": min_to(s) if mine else 0,
		"max_to": stacks[s] + bets[s] if mine else 0, "result": result.duplicate(true), "match_winner": match_winner,
		"rises_in": LEVEL_HANDS - (round_no - 1) % LEVEL_HANDS if options.rising else 0}
