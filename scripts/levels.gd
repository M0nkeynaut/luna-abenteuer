extends RefCounted
## Leveldaten fuer "Lunas grosses Abenteuer".
##
## Jede Karte ist 20 x 12 Felder gross. Zeichen:
##   #  Wand              .  Holzboden          ~  Badezimmerfliesen
##   _  Teppich           b  Gitterbett          o  Moebel (Kommode, Sofa)
##   t  Spielzeug         D  Tuer (zu)           d  Tuer (offen)
##   E  Eingangstuer      G  Treppengitter       T  Treppenstufe
##   X  Ausgang           Z  Kuschelplatz (Ziel) 1/2  Mama/Papa sitzend
##   L  Luna              H  Hocker (schiebbar)
##   F  Flaeschchen       S  Schnuller           R  Rassel
##   w  Windel            W  Stinkewindel        K  Windelkoenig
##   M  Mama (patrouilliert)  P  Papa (patrouilliert)

const LEVELS := [
	{
		"name": "Das Kinderzimmer",
		"intro": "Mama und Papa haben Luna ins Bettchen gebracht. Gute Nacht! Aber Luna ist kein bisschen müde. Sie klettert aus dem Gitterbett ... doch die Tür ist zu, und die Klinke hängt viel zu hoch.",
		"tips": [
			"Pfeiltasten oder WASD: krabbeln",
			"Gegen den Hocker krabbeln schiebt ihn. Schieb ihn an die Tür!",
			"Der Bauch wird leer. Fläschchen machen ihn wieder voll.",
			"Eine Windel? Dagegen krabbeln und wegstrampeln!",
		],
		"rug": "rosa",
		"map": [
			"####################",
			"#bb.....#..........#",
			"#bbL....#...w......#",
			"#.......#..........#",
			"#..F....#......t...#",
			"#...H...D..........#",
			"#.......#.....S....#",
			"#__.....#..........X",
			"#__...o.#....t.....#",
			"#.......#..........#",
			"#...t...#.....F....#",
			"####################",
		],
	},
	{
		"name": "Der lange Flur",
		"intro": "Im Flur räumt Mama noch die Wäsche weg. Wenn sie Luna entdeckt, heisst es: zurück ins Bett!",
		"tips": [
			"Der gelbe Schein zeigt, wohin Mama schaut.",
			"Direkt neben Mama hört sie dich auch.",
			"Leertaste: still warten. Hinter Möbeln sieht Mama dich nicht.",
			"Im Bad liegt Lunas Rassel. Damit strampelt sie doppelt so stark.",
		],
		"rug": "rosa",
		"dirs": {"M": Vector2i(1, 0)},
		"map": [
			"####################",
			"#~~~~~~#...........#",
			"#~R~~~~#..w.....F..#",
			"#~~~~S~#...........#",
			"#~~~~~~#...o...o...#",
			"####D#######.#######",
			"#...H..............#",
			"#......o.....M.....#",
			"EL.................#",
			"#######.####.####.##",
			"#F..w...#......W..X#",
			"####################",
		],
	},
	{
		"name": "Die grosse Treppe",
		"intro": "Vor der Treppe ist das Gitter zu. Aber Luna weiss: Wer lange genug rüttelt, kommt durch. Unten passt Papa auf.",
		"tips": [
			"Dreimal gegen das Gitter krabbeln, dann geht es auf. Papa hört das Rütteln!",
			"Treppenstufen sind anstrengend und machen hungrig.",
			"Unten geht Papa hin und her. Warte, bis er wegschaut.",
		],
		"rug": "blau",
		"dirs": {"P": Vector2i(1, 0)},
		"map": [
			"####################",
			"#.....#..o...#.....#",
			"E.L...D......#..S..#",
			"#..H..#..w...d.....#",
			"#.....#......#..F..#",
			"#########GG#########",
			"#......##TT##.....X#",
			"#..F...##TT##..w...#",
			"#......##TT##......#",
			"#..o..............o#",
			"#P.................#",
			"####################",
		],
	},
	{
		"name": "Das Wohnzimmer",
		"intro": "Da ist er, der Spielteppich! Mama und Papa sitzen schon drauf. Aber der Windelkönig lässt Luna nicht einfach durch.",
		"tips": [
			"Der Windelkönig braucht drei Treffer, mit Rassel nur zwei.",
			"Krabbel zum leuchtenden Herz zwischen Mama und Papa.",
		],
		"rug": "puzzle",
		"map": [
			"####################",
			"EL....t......oooo..#",
			"#.....t..........w.#",
			"#..F..t...______...#",
			"#.....t...__1Z2_...#",
			"#..tttt...______...#",
			"#.........______...#",
			"#...w.........K....#",
			"#oo.....tt.........#",
			"#.......tt....w..F.#",
			"#..S...............#",
			"####################",
		],
	},
]
