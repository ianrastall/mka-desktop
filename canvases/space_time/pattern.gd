extends RefCounted
## The lights before us: which squares are lit at each half beat, how strongly and in what color.
##
## They are there to carry the feeling of the music on. Each kind of section has patterns and colors of its own, chosen by how full
## it is, so that a part that returns is known again. The fuller the music, the wider the way of light. The drums strike in it.
## Before a part that is fuller it closes in, then widens and quickens, and where that part begins it bursts from edge to edge.
## Where nothing plays there is nothing.

const ACROSS := 8               # Squares from the left to the right.
const EACH := 2                 # Rows for a beat.
const MEASURE := 4 * EACH
const PHRASE := 4 * MEASURE     # A pattern goes on for so long, then turns round or gives way to its partner.

const TURQUOISE := Vector3(0.0, 0.80, 0.78)
const VIOLET := Vector3(0.40, 0.07, 1.0)
const BLUE := Vector3(0.03, 0.22, 1.0)
const GREEN := Vector3(0.05, 0.85, 0.16)
const PINK := Vector3(1.0, 0.03, 0.42)
const RED := Vector3(1.0, 0.03, 0.03)
const ORANGE := Vector3(1.0, 0.26, 0.01)
const GOLD := Vector3(1.0, 0.50, 0.03)
const ICE := Vector3(0.40, 0.75, 1.0)
# The first color, the second, and the one of the drums.
const CALM := [[BLUE, TURQUOISE, ICE], [VIOLET, BLUE, ICE], [TURQUOISE, GREEN, ICE]]
const EVEN := [[TURQUOISE, VIOLET, GOLD], [VIOLET, PINK, GOLD], [GREEN, TURQUOISE, GOLD], [BLUE, PINK, ICE]]
const FULL := [[PINK, ORANGE, GOLD], [RED, ORANGE, GOLD], [VIOLET, RED, GOLD], [ORANGE, PINK, ICE]]

var map: SongMap
var drama: RefCounted
var beats := PackedFloat64Array()       # When each beat begins, also where nothing beats for a while.
var rows := PackedByteArray()           # For each half beat its squares, red, green, blue and strength.


func _init(song: SongMap, how_full: RefCounted) -> void:
	map = song
	drama = how_full
	count_beats()
	lay_out()


func count_beats() -> void:
	var usual := 0.6
	for k in map.beats.size():
		if k:                          # Where the beat rests, its length goes on.
			var gap := map.beats[k] - map.beats[k - 1]
			var parts := maxi(1, roundi(gap / usual)) if gap > usual * 1.7 else 1
			for p in range(1, parts):
				beats.append(map.beats[k - 1] + gap * p / parts)
			usual = lerpf(usual, clampf(gap / parts, 0.3, 1.2), 0.2)
		beats.append(map.beats[k])
	if beats.size() < 2:
		beats = PackedFloat64Array([0.0, 0.5])
		usual = 0.5
	while beats[-1] < map.length + 2.0:
		beats.append(beats[-1] + usual)
	while beats[0] > 0.0:
		beats.insert(0, beats[0] - usual)


## Which beat it is, and how much of it has gone.
func beat_at(t: float) -> float:
	var k := clampi(beats.bsearch(t, false) - 1, 0, beats.size() - 2)
	return k + (t - beats[k]) / (beats[k + 1] - beats[k])


func time_of(b: float) -> float:
	var k := clampi(int(floorf(b)), 0, beats.size() - 2)
	return lerpf(beats[k], beats[k + 1], b - k)


func row_of(t: float) -> int:
	return roundi(beat_at(t) * EACH)


## How full the music is here. Where the drums play it is never as calm as a drift, even if the rest of the song is much fuller.
func fullness(t: float) -> float:
	var hits := 0.0
	var k := SongMap.first(map.drums, t - 2.0)
	while k < map.drums.size() and map.drums[k].time < t + 2.0:
		hits += map.drums[k].strength
		k += 1
	return maxf(drama.at(t), 0.42 * smoothstep(1.0, 5.0, hits))


## The patterns. Each says how much of a square is lit, by the row since the section began, the square, and how far the square is
## from the middle: 0 for the two in the middle, 3 for the ones at the edges.
static func pattern(which: String, r: int, c: int, high: float) -> float:
	var off := absi(2 * c - 7) / 2
	match which:
		"wander":                        # One light, from side to side, or where the melody is.
			var at := 0.5 + 6.0 * high if high >= 0 else 3.5 + 3.0 * sin(r * TAU / 32)
			return clampf(1.9 - absf(c - at), 0, 1)
		"breath":                        # Two that part and meet.
			return clampf(1.5 - absf(off - 1.5 + 1.5 * cos(r * TAU / 32)), 0, 1)
		"weave":                         # Two strands that cross.
			var at := 3.0 * cos(r * TAU / 16)
			return maxf(clampf(1.3 - absf(c - 3.5 - at), 0, 1), clampf(1.3 - absf(c - 3.5 + at), 0, 1))
		"sweep":                         # A stripe that runs across, over and over.
			return 1.0 if posmod(c - r, 8) < 2 else 0.0
		"answer":                        # One side for a measure, then the other.
			var here := c if (r / MEASURE) % 2 == 0 else 7 - c
			return 1.0 if here < 4 and (here == r % 4 or here == (r + 1) % 4) else 0.0
		"arrows":                        # They point the way we go.
			return 1.0 if posmod(r + off, 4) < 2 else 0.0
		"blocks":                        # Two by two, by turns.
			return 1.0 if (r / 2 + c / 2) % 2 == 0 else 0.0
		"ladder":                        # The edges all along, and a rung on each beat.
			return 1.0 if off == 3 or r % 4 == 0 else (0.8 if off == 1 and r % 4 == 2 else 0.0)
		"burst":                         # From the middle outwards, within two beats.
			return 1.0 if off == r % 4 else (0.55 if off == posmod(r - 1, 4) else 0.0)
	return 0.0


func lay_out() -> void:
	var many := beats.size() * EACH
	rows.resize(many * ACROSS * 4)
	var starts := PackedInt32Array()
	for s in map.sections:
		starts.append(row_of(s.start))
	var kinds := {}                      # What each kind of section looks like.
	var songs := []
	var last := 0
	for n in map.sections.size():
		var s := map.sections[n]
		if s.name not in songs:
			songs.append(s.name)
		if not kinds.has(s.alike):
			var middle := 0.0
			for k in 12:
				middle += fullness(lerpf(s.start, s.end, (k + 0.5) / 12)) / 12
			var pairs: Array = [["wander", "breath"]] if middle < 0.30 else [["weave", "sweep"], ["answer", "weave"], ["sweep", "breath"]] if middle < 0.58 else [["arrows", "blocks"], ["ladder", "burst"], ["blocks", "sweep"], ["burst", "arrows"]]
			var tints: Array = CALM if middle < 0.30 else EVEN if middle < 0.58 else FULL
			kinds[s.alike] = {two = pairs[(kinds.size() + songs.size()) % pairs.size()], tints = tints[(kinds.size() * 2 + songs.size()) % tints.size()]}
		var look: Dictionary = kinds[s.alike]
		var end := starts[n + 1] if n + 1 < starts.size() else many
		var kicks_in := clampf(drama.change(s.start) * 2.5, 0, 1) if n else 0.0
		var rises := 0.0
		if n + 1 < starts.size():
			rises = clampf(drama.change(map.sections[n + 1].start) * 3.0, 0, 1)
		for row in range(maxi(starts[n], last), mini(end, many)):
			light(row, row - starts[n], end - row, look, kicks_in, rises)
		last = end


func light(row: int, r: int, left: int, look: Dictionary, kicks_in: float, rises: float) -> void:
	var from := time_of(float(row) / EACH)
	var to := time_of(float(row + 1) / EACH)
	if from > map.length:
		return
	var middle := (from + to) / 2
	var full := fullness(middle)
	var plays: float = 1.0 - drama.dark(middle)
	if plays < 0.02:
		return
	var kick := 0.0
	var snare := 0.0
	var k := SongMap.first(map.drums, from - 0.05)
	while k < map.drums.size() and map.drums[k].time < to - 0.05:
		var d := map.drums[k]
		if d.kind == "kick":
			kick = maxf(kick, d.strength)
		else:
			snare = maxf(snare, d.strength * (0.6 if d.kind == "fill" else 1.0))
		k += 1
	var tune := -1.0                      # How high the melody is.
	k = SongMap.first(map.notes, from - 0.03)
	while k < map.notes.size() and map.notes[k].time < to - 0.03:
		tune = maxf(tune, map.notes[k].pitch)
		k += 1
	# Every other phrase the partner has its turn, and every fourth is the mirror of the first.
	var phrase := maxi(r, 0) / PHRASE
	var which: String = look.two[1 if phrase % 4 == 2 else 0]
	var wide := lerpf(2.4, 4.4, smoothstep(0.1, 0.70, full))
	var builds := rises * smoothstep(2.0 * MEASURE, 0.0, left)      # The two measures before a fuller part.
	if builds > 0:
		wide = lerpf(wide, lerpf(0.6, 4.4, 1.0 - left / (2.0 * MEASURE)), rises)
	var bursts := kicks_in * smoothstep(5.0, 0.0, r)
	var struck := maxf(kick, snare)
	for c in ACROSS:
		var here := 7 - c if phrase % 2 == 1 else c
		var off := absi(2 * c - 7) / 2
		var lit := pattern(which, maxi(r, 0), here, tune)
		if builds > 0.05:                    # All of it by turns, twice as quick in the last measure.
			lit = maxf(lit * (1.0 - builds), builds * (1.0 if left <= MEASURE or row % 2 == 0 else 0.25))
		lit *= smoothstep(wide + 0.9, wide - 0.1, off + 0.5) * lerpf(0.75, 1.0, struck)
		var tint: Vector3 = look.tints[0].lerp(look.tints[1], clampf(off / 3.0 + 0.25 * sin(r * TAU / PHRASE), 0, 1))
		var hit := 0.0                       # The kick strikes in the middle, the snare at the edges of the way.
		if kick > 0.5 and off < 1:
			hit = kick
		if snare > 0.5 and kick < 0.5 and absf(off + 0.5 - minf(wide, 3.5)) < 0.55:
			hit = maxf(hit, snare)
		hit *= smoothstep(0.12, 0.45, full)
		if bursts > 0.05:
			hit = maxf(hit, bursts)
			lit = maxf(lit, bursts)
		tint = tint.lerp(look.tints[2], maxf(0.55 * hit, 0.8 * bursts))
		lit = clampf(maxf(lit, hit * 0.8) * plays, 0, 1)
		var i := (row * ACROSS + c) * 4
		rows[i] = int(255 * clampf(tint.x, 0, 1))
		rows[i + 1] = int(255 * clampf(tint.y, 0, 1))
		rows[i + 2] = int(255 * clampf(tint.z, 0, 1))
		rows[i + 3] = int(255 * lit)
