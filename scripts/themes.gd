class_name Themes
## Art direction: grounded neo-noir. Each area has real materials, practical
## light colours and exactly one bold accent; blood is the other loud colour.
##   floor     concrete | wood | tile | carpet | marble
##   wall      brick | panel | plaster
##   props     furniture drawn for 'X' (big) and 'O' (small) tiles

const DATA := {
	"docks": {
		"floor": "concrete", "f1": "#3d3b37", "f2": "#36342f",
		"wall": "brick", "face": "#5a3e33", "top": "#1b1918", "edge": "#9c8a76",
		"accent": "#e8412c", "light": ["#ffb15e", "#ffc27a"], "ambient": "#5b5866",
		"exterior": "#0b0d10", "X": "crate", "O": "barrel", "rug": "",
	},
	"club": {
		"floor": "wood", "f1": "#3a2a22", "f2": "#2f221c",
		"wall": "panel", "face": "#2c1d24", "top": "#120c10", "edge": "#7d5a66",
		"accent": "#ff2e7a", "light": ["#ff8a5c", "#c86bff", "#ff5c8a"], "ambient": "#4c4058",
		"exterior": "#0a070c", "X": "booth", "O": "table", "rug": "#2a1016",
	},
	"tower": {
		"floor": "carpet", "f1": "#2c3038", "f2": "#272a31",
		"wall": "plaster", "face": "#6b6e72", "top": "#1a1b1e", "edge": "#c9c9c4",
		"accent": "#e8412c", "light": ["#e8eefc", "#d6e2ff"], "ambient": "#565c6c",
		"exterior": "#0a0c11", "X": "desk", "O": "plant", "rug": "",
	},
	"penthouse": {
		"floor": "marble", "f1": "#4a4540", "f2": "#423d38",
		"wall": "panel", "face": "#3a2c20", "top": "#15110d", "edge": "#c9a66b",
		"accent": "#ffc94a", "light": ["#ffd9a0", "#ffe6bd"], "ambient": "#5e5650",
		"exterior": "#0c0a08", "X": "couch", "O": "plant", "rug": "#3a1812",
	},
}


static func get_theme(name: String) -> Dictionary:
	return DATA.get(name, DATA["docks"])
