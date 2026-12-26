class_name Rules
extends RefCounted
## Cards and Texas Hold'em hand ranking. A card is 0..51: suit * 13 + rank - 1.

const DEFAULTS := {"stack": 1000, "blind": 20, "rising": true}
enum {HIGH, PAIR, TWO_PAIR, TRIPS, STRAIGHT, FLUSH, FULL, QUADS, STRAIGHT_FLUSH}

static func suit(c: int) -> int:           # spades hearts diamonds clubs
	return c / 13

static func value(c: int) -> int:          # 2..14, ace high
	var r := c % 13 + 1
	return 14 if r == 1 else r

static func texture_name(c: int) -> String:
	return "%s%02d" % ["shdc"[suit(c)], c % 13 + 1]

static func _straight(mask: int) -> int:
	if mask & (1 << 14):
		mask |= 2                          # the ace also plays low
	for hi in range(14, 4, -1):
		if (mask >> (hi - 4)) & 31 == 31:
			return hi
	return 0

static func _pack(cat: int, vals: Array) -> int:
	var s := cat
	for i in 5:
		s = s * 16 + (vals[i] if i < vals.size() else 0)
	return s

static func _top(mask: int, n: int, skip := 0) -> Array:
	var out := []
	for v in range(14, 1, -1):
		if out.size() == n:
			break
		if mask & (1 << v) and not skip & (1 << v):
			out.append(v)
	return out

## Strength of the best five cards among any number: higher is better, equal is a tie.
static func score(cards: Array) -> int:
	var n := PackedInt32Array()
	n.resize(15)
	var suits := [0, 0, 0, 0]
	var have := [0, 0, 0, 0]
	var mask := 0
	for c: int in cards:
		var v := value(c)
		var s := c / 13
		n[v] += 1
		mask |= 1 << v
		suits[s] |= 1 << v
		have[s] += 1
	var flush := -1
	for s in 4:
		if have[s] >= 5:
			flush = s
	if flush >= 0:
		var hi := _straight(suits[flush])
		if hi:
			return _pack(STRAIGHT_FLUSH, [hi])
	var quad := 0
	var trips := []
	var pairs := []
	for v in range(14, 1, -1):
		match n[v]:
			4: quad = maxi(quad, v)
			3: trips.append(v)
			2: pairs.append(v)
	if quad:
		return _pack(QUADS, [quad] + _top(mask, 1, 1 << quad))
	if trips.size() > 1 or trips.size() == 1 and not pairs.is_empty():
		var second: int = pairs[0] if not pairs.is_empty() else 0
		if trips.size() > 1:
			second = maxi(second, trips[1])
		return _pack(FULL, [trips[0], second])
	if flush >= 0:
		return _pack(FLUSH, _top(suits[flush], 5))
	var st := _straight(mask)
	if st:
		return _pack(STRAIGHT, [st])
	if not trips.is_empty():
		return _pack(TRIPS, [trips[0]] + _top(mask, 2, 1 << trips[0]))
	if pairs.size() > 1:
		return _pack(TWO_PAIR, [pairs[0], pairs[1]] + _top(mask, 1, 1 << pairs[0] | 1 << pairs[1]))
	if pairs.size() == 1:
		return _pack(PAIR, [pairs[0]] + _top(mask, 3, 1 << pairs[0]))
	return _pack(HIGH, _top(mask, 5))

static func category(s: int) -> int:
	return s >> 20

## Highest card value that names the hand ("pair of kings").
static func lead(s: int) -> int:
	return (s >> 16) & 15

## The five cards that make the best hand.
static func best_five(cards: Array) -> Array:
	if cards.size() <= 5:
		return cards.duplicate()
	var goal := score(cards)
	for i in cards.size():
		var rest := cards.duplicate()
		rest.remove_at(i)
		if score(rest) == goal:
			return best_five(rest)
	return cards
