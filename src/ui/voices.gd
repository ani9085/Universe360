extends RefCounted
## 종족마다 다른 목소리. 글자 하나를 소리 내는 한 토막을 440Hz 에 맞춰 적어 두고, 말할 때 높낮이를 옮긴다.
## 층을 적는 법은 synth.gd 와 같다. 모두 자체 제작이다.

const BELL: Array = [[1.0, 1.0], [2.0, 0.34], [3.01, 0.13], [4.2, 0.07]]
const WOOD: Array = [[1.0, 1.0], [3.9, 0.22], [9.2, 0.05]]
const GLASS: Array = [[1.0, 1.0], [2.76, 0.34], [5.4, 0.12]]
const ROUND: Array = [[1.0, 1.0], [2.0, 0.16]]
const REED: Array = [[1.0, 1.0], [2.0, 0.5], [3.0, 0.34], [4.0, 0.16]]
const HOLLOW: Array = [[1.0, 1.0], [3.0, 0.3], [5.0, 0.1]]

const ALL := {
	"knock": [{"from": 440.0, "to": 330.0, "long": 0.11, "loud": 0.6, "fade": 5.0, "tones": WOOD}, {"noise": "low", "from": 700.0, "to": 260.0, "long": 0.05, "loud": 0.4, "fade": 5.0}],
	"clank": [{"from": 440.0, "long": 0.12, "loud": 0.4, "fade": 5.0, "tones": [[1.0, 1.0], [2.41, 0.5], [4.7, 0.2]]}, {"noise": "high", "from": 3600.0, "long": 0.02, "loud": 0.2, "fade": 4.0}],
	"deep": [{"from": 460.0, "to": 420.0, "long": 0.17, "loud": 0.5, "swell": true, "tones": HOLLOW, "wobble": [6.0, 0.02]}],
	"walk": [{"from": 420.0, "to": 450.0, "long": 0.12, "loud": 0.42, "fade": 3.0, "tones": REED}, {"noise": "low", "from": 500.0, "long": 0.04, "loud": 0.35, "fade": 5.0}],
	"spin": [{"from": 380.0, "to": 520.0, "bend": 0.7, "long": 0.14, "loud": 0.4, "swell": true, "tones": ROUND, "wobble": [17.0, 0.06]}],
	"bubble": [{"from": 300.0, "to": 760.0, "bend": 0.55, "long": 0.08, "loud": 0.45, "fade": 1.6, "tones": ROUND}, {"from": 520.0, "to": 980.0, "bend": 0.5, "at": 0.06, "long": 0.05, "loud": 0.2, "tones": ROUND}],
	"song": [{"from": 440.0, "long": 0.42, "loud": 0.36, "attack": 0.02, "fade": 2.6, "tones": GLASS, "wobble": [5.0, 0.008]}, {"from": 220.0, "long": 0.42, "loud": 0.14, "attack": 0.04, "fade": 2.2, "tones": ROUND}],
	"ice": [{"from": 440.0, "long": 0.3, "loud": 0.3, "fade": 5.0, "tones": GLASS}, {"from": 884.0, "at": 0.03, "long": 0.2, "loud": 0.1, "fade": 5.0, "tones": GLASS}],
	"wing": [{"from": 400.0, "to": 480.0, "long": 0.13, "loud": 0.3, "swell": true, "tones": ROUND, "throb": [28.0, 0.5]}, {"noise": "band", "from": 700.0, "to": 1300.0, "long": 0.1, "loud": 0.35, "swell": true}],
	"yawn": [{"from": 500.0, "to": 370.0, "bend": 0.8, "long": 0.22, "loud": 0.42, "swell": true, "tones": HOLLOW, "wobble": [4.0, 0.02]}],
	"whistle": [{"from": 400.0, "to": 470.0, "bend": 0.5, "long": 0.17, "loud": 0.34, "attack": 0.02, "fade": 1.2, "tones": [[1.0, 1.0]], "wobble": [6.0, 0.012]}, {"noise": "band", "from": 1500.0, "long": 0.15, "loud": 0.1, "swell": true}],
	"bow": [{"from": 500.0, "to": 390.0, "long": 0.13, "loud": 0.44, "fade": 2.6, "tones": REED}],
	"leaf": [{"noise": "band", "from": 1500.0, "to": 2600.0, "ring": 0.35, "long": 0.12, "loud": 0.6, "swell": true}, {"from": 440.0, "long": 0.08, "loud": 0.06, "swell": true, "tones": ROUND}],
	"howl": [{"from": 380.0, "to": 470.0, "bend": 0.6, "long": 0.26, "loud": 0.42, "swell": true, "tones": HOLLOW, "wobble": [5.5, 0.02]}],
	"radio": [{"from": 440.0, "long": 0.11, "loud": 0.26, "fade": 1.2, "tones": [[1.0, 1.0], [3.0, 0.4], [5.0, 0.22], [7.0, 0.12]]}, {"noise": "high", "from": 2600.0, "long": 0.1, "loud": 0.12, "throb": [44.0, 0.8]}],
	"moo": [{"from": 430.0, "to": 350.0, "bend": 0.8, "long": 0.2, "loud": 0.44, "swell": true, "tones": REED, "wobble": [7.0, 0.012]}],
	"string": [{"from": 440.0, "long": 0.34, "loud": 0.4, "attack": 0.002, "fade": 4.4, "tones": [[1.0, 1.0], [2.0, 0.6], [3.0, 0.36], [4.0, 0.2], [5.0, 0.12]]}],
	"bell": [{"from": 440.0, "long": 0.34, "loud": 0.3, "fade": 4.6, "tones": BELL}, {"from": 1762.0, "long": 0.12, "loud": 0.06, "fade": 5.0, "tones": GLASS}],
	"duet": [{"from": 440.0, "long": 0.14, "loud": 0.34, "fade": 2.0, "tones": REED}, {"from": 523.0, "at": 0.05, "long": 0.13, "loud": 0.18, "fade": 2.0, "tones": ROUND}],
	"choir": [{"from": 440.0, "long": 0.15, "loud": 0.26, "fade": 2.0, "tones": ROUND}, {"from": 446.0, "at": 0.012, "long": 0.15, "loud": 0.2, "fade": 2.0, "tones": ROUND}, {"from": 555.0, "at": 0.025, "long": 0.14, "loud": 0.14, "fade": 2.0, "tones": ROUND}],
	"needle": [{"from": 440.0, "long": 0.2, "loud": 0.32, "fade": 3.6, "tones": [[1.0, 1.0], [2.0, 0.2], [6.1, 0.12]], "throb": [15.0, 0.4]}],
	"breath": [{"from": 400.0, "to": 450.0, "long": 0.18, "loud": 0.4, "swell": true, "tones": HOLLOW}, {"noise": "band", "from": 600.0, "to": 1100.0, "long": 0.18, "loud": 0.3, "swell": true}],
	"tick": [{"from": 440.0, "long": 0.13, "loud": 0.34, "attack": 0.003, "fade": 0.4, "tones": [[1.0, 1.0], [2.0, 0.1]]}],
	"page": [{"from": 440.0, "to": 425.0, "long": 0.13, "loud": 0.32, "fade": 1.8, "tones": REED}, {"noise": "high", "from": 2400.0, "to": 3600.0, "long": 0.07, "loud": 0.16, "swell": true}],
	"spark": [{"from": 470.0, "to": 410.0, "long": 0.1, "loud": 0.42, "fade": 4.0, "tones": REED}, {"noise": "band", "from": 2600.0, "to": 1500.0, "long": 0.025, "loud": 0.55, "fade": 4.0}],
	"roll": [{"from": 440.0, "to": 470.0, "long": 0.13, "loud": 0.38, "fade": 1.6, "tones": REED, "throb": [27.0, 0.75]}],
	"stone": [{"from": 450.0, "to": 430.0, "long": 0.07, "loud": 0.6, "fade": 6.0, "tones": [[1.0, 1.0], [2.6, 0.4], [5.8, 0.16]]}, {"noise": "band", "from": 2200.0, "long": 0.015, "loud": 0.5, "fade": 4.0}],
	"hum": [{"from": 430.0, "to": 445.0, "long": 0.17, "loud": 0.46, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.3], [3.0, 0.05]]}],
	"owl": [{"from": 450.0, "to": 415.0, "long": 0.19, "loud": 0.42, "swell": true, "tones": [[1.0, 1.0], [2.0, 0.08]]}, {"noise": "band", "from": 560.0, "long": 0.16, "loud": 0.12, "swell": true}],
	"jelly": [{"from": 340.0, "to": 560.0, "bend": 0.5, "long": 0.14, "loud": 0.4, "fade": 1.4, "tones": ROUND, "wobble": [11.0, 0.07]}],
	"shiver": [{"from": 440.0, "long": 0.11, "loud": 0.32, "fade": 2.0, "tones": GLASS, "wobble": [24.0, 0.03]}, {"noise": "high", "from": 4200.0, "long": 0.03, "loud": 0.18, "fade": 5.0}],
	"cloud": [{"from": 420.0, "to": 455.0, "long": 0.2, "loud": 0.3, "swell": true, "tones": ROUND}, {"noise": "low", "from": 900.0, "to": 1500.0, "long": 0.2, "loud": 0.4, "swell": true}],
}
