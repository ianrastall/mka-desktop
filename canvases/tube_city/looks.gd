extends RefCounted
## The looks of Tube City. A song that brings none of its own gets one of these, always the same one.
##
## tones: ten colors for the ten parts of the tube. wall: the pattern in it. tints: what the sections of a song are dipped in, 0.5 being none.

const WALLS := ["shards", "honeycomb", "plates", "blades", "waves", "scales"]

# From the Rush video, one for each of its last eleven songs.
const SETS: Array[Dictionary] = [
	{looks = [["8c1f2b d8482e f08a3c f4c95a 5a1630 b03a5e 3b1c4a e8d8c0 c8503c 7a2438", "blades"], ["2a4a7c 5f9fd0 b8dcf0 e8f4fa 27355f 4a7ab8 1c2348 d0e0f0 7fb0e0 3a5590", "shards"]],
		tints = "1.6 .75 .5, 1.5 1.0 .5, .6 .8 1.7, 1.35 .6 1.0, .5 1.0 1.5, 1.7 .9 .35, .8 .7 1.6", depth = 1.05, turn = 1.0, low = 1.0},
	{looks = [["1f8f5a 5fe08a d8f060 f4b83a 145a44 3fc8a0 1c3f58 f0f0d0 f08a2a a8d048", "plates"], ["f0a030 f8d060 e86030 f0f0e0 7a3a18 d08030 2a2a4a ffe8b0 f07048 b05828", "honeycomb"]],
		tints = ".5 1.5 .7, 1.5 1.1 .45, .5 1.15 1.4, 1.1 1.4 .5, 1.5 .75 .7, .6 .85 1.6", depth = 0.85, turn = 1.1, low = 1.2},
	{looks = [["4a2fa8 7f5fe8 b89af8 f0c040 2a1c6a 5a48d0 18124a e8e0ff d060d8 8a3fc0", "honeycomb"], ["d02848 f06a40 f8c050 fff0d0 681838 b83868 301040 f0d0e0 e84878 903058", "blades"]],
		tints = ".85 .65 1.7, 1.5 1.05 .45, .5 .9 1.6, 1.4 .6 1.35, .55 1.25 1.2, 1.6 .75 .55", depth = 0.95, turn = 1.0, low = 1.1},
	{looks = [["b01828 e84030 f8a040 f8e0a0 500c20 902038 1c1030 f0e8e0 d83050 701828", "shards"], ["d8a030 f0d070 a83028 f8f0d0 603018 c07028 281838 ffe8a0 e06830 88481c", "plates"],
			["2f7f8f 70c8b8 a8e8c0 f0e0a0 1c4860 48a0a8 182848 e8f8e8 78b8e0 3c7078", "waves"], ["3a3aa0 7878e8 c0b0f8 f0f0ff 201c58 5048c0 100c30 e0d8f8 e03848 6830a0", "scales"]],
		tints = "1.7 .65 .5, .6 .75 1.7, 1.55 1.1 .45, 1.35 .55 1.1, .5 1.2 1.35, 1.1 1.1 .8, .75 .6 1.75", depth = 1.05, turn = 0.9, low = 1.0},
	{looks = [["2080d8 50b8f8 a0e0f8 f8e048 1850a0 40d0c8 283890 f8f8f0 f060a8 6880f0", "waves"], ["f05890 f8a050 f8e060 fff8e0 902868 d84898 402878 f8d8e8 40c0e0 a040b0", "scales"]],
		tints = ".5 1.0 1.6, 1.5 1.25 .4, 1.35 .6 1.35, .45 1.35 1.25, 1.6 .9 .6, .7 .8 1.7", depth = 0.9, turn = 1.3, low = 0.9},
	{looks = [["c81820 f04028 f8a848 e8e8e8 781018 a83038 384858 fff8f0 e06030 902028", "blades"], ["3f8f48 90c850 e8e070 f8f8e0 205838 58a868 20485a e0f0d8 e03030 6aa040", "waves"]],
		tints = "1.65 .7 .5, .55 1.35 .7, 1.5 1.15 .45, .5 .95 1.5, 1.1 1.35 .5, 1.5 .8 .85", depth = 0.8, turn = 0.9, low = 1.5},
	{looks = [["34208c 6040d8 a080f8 e0d0ff 180c50 4830b0 080420 d0c8f8 4080f0 7030b8", "scales"], ["1878a8 40c8e8 a8f8ff ffffff 0c3858 2898c8 081830 d8f8ff b060f0 2070a0", "shards"], ["e04020 f89030 f8e080 ffffff 601020 b83040 180818 fff0d0 f060a0 902838", "blades"]],
		tints = ".7 .55 1.8, .45 1.05 1.6, 1.2 .5 1.6, .5 1.35 1.2, 1.6 .7 .6, .6 .65 1.9", depth = 1.3, turn = 1.2, low = 0.9},
	{looks = [["b8c020 e8e840 f86028 f0f0e8 586018 909820 283038 f8f8d8 e02828 787830", "honeycomb"], ["5088a8 88c0d8 d02838 f0f4f8 284860 6098b0 182430 d8e8f0 f87848 486880", "plates"]],
		tints = "1.25 1.35 .4, .55 .95 1.45, 1.65 .65 .5, .5 1.3 1.15, 1.4 1.05 .6, .75 .8 1.6", depth = 0.9, turn = 1.1, low = 1.0},
	{looks = [["e87028 f8a840 f8d870 fff0d0 984020 d05838 482858 ffe8c0 f05878 b04830", "scales"], ["189088 48d0b8 b0f0c8 fff8d8 105060 30a8a8 203868 e0fff0 f8a058 288080", "waves"]],
		tints = "1.6 .95 .5, .45 1.3 1.2, 1.45 1.25 .45, 1.4 .65 1.05, .55 .9 1.55, 1.0 1.4 .6", depth = 0.95, turn = 1.2, low = 1.2},
	{looks = [["3048a0 6080e0 f0a040 f8e8b8 1c2860 4860c0 101838 e0e8f8 e84890 5038a0", "plates"], ["b03090 f060b0 f8b8d8 f8f0ff 581860 9038a8 201040 f0d8f8 50b8f0 702888", "honeycomb"]],
		tints = ".6 .8 1.65, 1.5 1.0 .5, 1.35 .55 1.4, .5 1.15 1.4, 1.6 .85 .65, .75 .7 1.7", depth = 0.85, turn = 1.0, low = 1.0},
	{looks = [["b05820 e08838 f0c068 f0e8d8 602c18 984828 283038 f8f0e0 c83828 785038", "plates"], ["4870a0 80b0d8 f0d080 ffffff 243858 5888b8 181c30 e8f0f8 f07830 406090", "shards"]],
		tints = "1.55 .95 .5, .6 .9 1.5, 1.6 .7 .5, 1.2 1.2 .6, .55 1.15 1.3, 1.45 1.1 .45", depth = 1.0, turn = 1.2, low = 1.3},
]


## One look for a song, in the words of the cue file, by its name and length.
static func of(map: SongMap) -> Dictionary:
	var sum := int(map.length)
	for letter in map.title.to_utf8_buffer():
		sum = (sum * 31 + letter) % 1000003
	return read(SETS[sum % SETS.size()])


static func read(given: Dictionary) -> Dictionary:
	var looks := []
	for l: Array in given.looks:
		var tones := []
		for hex: String in l[0].split(" "):
			var c := Color.html(hex)
			tones.append([c.r, c.g, c.b])
		looks.append({wall = l[1], tones = tones})
	var tints := []
	for m: String in given.tints.split(", "):
		tints.append(Array(m.split_floats(" ")).map(func(x): return x / 2.0))
	return {looks = looks, tints = tints, depth = given.depth, turn = given.turn, low = given.low}
