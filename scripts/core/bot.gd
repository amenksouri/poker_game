class_name Bot
extends RefCounted
## Computer player. It sees exactly what a human in its seat would see.

const SIMS := 140

## Chance of winning against `others` random hands, ties shared.
static func equity(hand: Array, board: Array, others: int, sims := SIMS) -> float:
	var deck := range(52).filter(func(c): return not hand.has(c) and not board.has(c))
	var need := 5 - board.size()
	var draw := need + others * 2
	var total := 0.0
	for k in sims:
		for i in draw:                          # shuffle only the cards that are used
			var j := randi_range(i, deck.size() - 1)
			var t: int = deck[i]
			deck[i] = deck[j]
			deck[j] = t
		var full: Array = board + deck.slice(0, need)
		var mine := Rules.score(hand + full)
		var ties := 1
		var beaten := false
		for o in others:
			var at := need + o * 2
			var s := Rules.score([deck[at], deck[at + 1]] + full)
			if s > mine:
				beaten = true
				break
			if s == mine:
				ties += 1
		if not beaten:
			total += 1.0 / ties
	return total / sims

static func choose(v: Dictionary) -> Dictionary:
	if v.phase != "bet" or v.turn != v.you:
		return {}
	var me: int = v.you
	var others := 0
	for s in v.names.size():
		if s != me and not v.folded[s]:
			others += 1
	# each computer player has its own steady temperament
	var mood := absi(hash(v.names[me]))
	var loose := (mood % 7) / 6.0 * 0.07 - 0.03
	var bold := 0.35 + (mood / 7 % 5) * 0.1
	var e := equity(v.hand, v.board, others)
	var level := e * (others + 1)               # 1.0 is an average hand
	var call: int = v.to_call
	var pot: int = v.pot + v.bets.reduce(func(a, b): return a + b, 0)
	var stack: int = v.stacks[me]
	var r := randf()
	if call == 0:
		if v.can_raise and (level > 1.45 and r < bold + 0.25 or r < 0.07 * bold * 2):
			return _raise(v, pot * randf_range(0.45, 0.8), level)
		return {"do": "call"}
	var odds := float(call) / (pot + call)
	# a big bet usually means a real hand: random opponents flatter us
	var fear := 0.2 * clampf(float(call) / maxf(pot - call, 1), 0.0, 1.2) * (1.0 if v.street > 0 else 0.55)
	if call > stack * 0.4:
		fear += 0.05
	var real := e - fear + loose
	if v.can_raise and (level > 1.8 and real > odds + 0.12 and r < bold or r < 0.025):
		return _raise(v, (pot + call) * randf_range(0.55, 0.95), level)
	if real > odds + 0.02 or call <= v.blind / 2 and level > 0.75:
		return {"do": "call"}
	return {"do": "fold"}

static func _raise(v: Dictionary, size: float, level: float) -> Dictionary:
	var to: int = v.current + maxi(int(size), 0)
	if v.street == 0 and v.current <= v.blind:
		to = int(v.blind * randf_range(2.3, 3.3))
	var step: int = maxi(v.blind / 2, 1)
	to = maxi(roundi(float(to) / step) * step, v.min_to)
	if to > v.max_to * 0.55:                    # too deep to turn back
		if level < 1.9 and v.to_call == 0 and v.min_to < v.max_to * 0.4:
			to = v.min_to
		elif level < 1.7:
			return {"do": "call"}
		else:
			to = v.max_to
	return {"do": "raise", "to": clampi(to, v.min_to, v.max_to)}
