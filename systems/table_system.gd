class_name TableSystem
extends RefCounted
## I sistemi solari tra cui sceglie chi vince il tiro iniziale. Ogni sistema ha un bioma che decide quante caselle
## dà ogni risorsa e quali approdi ci sono; i costi e le regole non cambiano mai. Solo matematica: stesso seme,
## stesse tre proposte.

enum Biome { NEBULA, FORGE, WRECKS, VOID }

const BIOME_NAMES: Array[String] = ["Nebulosa Viva", "Cintura di Fornace", "Anello dei Relitti", "Vuoto Criogenico"]
const BIOME_NOTES: Array[String] = [
	"Tanta Biomassa e Nutrienti: si cresce in fretta, ma Argilla e Metalli sono rari.",
	"Tanta Argilla e Metalli: città presto, pochi campi per espandersi.",
	"Tante Fibre e Metalli, e più approdi 2 a 1: conviene scambiare.",
	"Tre caselle vuote e meno numeri forti: partita tirata, ogni risorsa conta.",
]
## Caselle per terreno (Selva, Prateria, Bassopiano, Calanchi, Vette, Desolazione): sempre 19 in tutto.
const MIXES: Array = [
	[5, 4, 5, 2, 2, 1],
	[3, 2, 3, 5, 5, 1],
	[2, 5, 3, 3, 5, 1],
	[3, 4, 3, 3, 3, 3],
]
## Le stesse proporzioni sulla plancia grande per 5 e 6 giocatori: sempre 30 in tutto.
const BIG_MIXES: Array = [
	[8, 6, 8, 3, 3, 2],
	[5, 3, 4, 8, 8, 2],
	[3, 8, 5, 4, 8, 2],
	[5, 6, 5, 5, 4, 5],
]
## I numeri tolti nel Vuoto Criogenico: uno per ogni Desolazione in più (una sulla plancia classica, due sulla grande).
const VOID_DROP: Array = [6, 8]
const BIG_VOID_DROP: Array = [6, 8, 5]
## I colori dello spazio attorno al pianeta, per bioma.
const GLOWS: Array[Color] = [Color(0.3, 0.9, 0.5), Color(1.0, 0.5, 0.2), Color(0.7, 0.75, 0.85), Color(0.3, 0.6, 1.0)]
const AGES: Array[String] = ["Giovane", "Maturo", "Antico"]
const SYLLABLES: Array[String] = ["Ka", "Ve", "Lo", "Ri", "Sa", "Tu", "Me", "No", "Ae", "Zi", "Or", "Ul", "The", "Qua", "Ix"]


## Le tre proposte di una partita: tre biomi diversi su quattro.
## `big` = vero per la plancia grande (5 e 6 giocatori): cambiano solo caselle, approdi e numeri tolti.
static func offers(game_seed: int, big: bool = false) -> Array[Dictionary]:
	var rng := RandomNumberGenerator.new()
	rng.seed = game_seed * 104729 + 71
	var biomes: Array = [0, 1, 2, 3]
	TableBoard.shuffle(biomes, rng)
	var out: Array[Dictionary] = []
	for k: int in 3:
		out.append(make(int(biomes[k]), rng, big))
	return out


static func make(biome: int, rng: RandomNumberGenerator, big: bool = false) -> Dictionary:
	var mix: Array = ((BIG_MIXES if big else MIXES)[biome] as Array).duplicate()
	var name: String = "%s%s-%d" % [SYLLABLES[rng.randi_range(0, SYLLABLES.size() - 1)], SYLLABLES[rng.randi_range(0, SYLLABLES.size() - 1)].to_lower(), rng.randi_range(2, 99)]
	# Gli approdi: le due risorse più rare hanno sempre il loro 2 a 1, così nessuna resta fuori portata.
	var order: Array = [0, 1, 2, 3, 4]
	order.sort_custom(func(a: int, b: int) -> bool: return int(mix[a]) < int(mix[b]) or (int(mix[a]) == int(mix[b]) and a < b))
	var specific: int = 6 if biome == Biome.WRECKS else 5
	# Plancia grande: undici approdi, sei di risorsa (la più rara ne ha due), sette nell'Anello dei Relitti.
	if big:
		specific += 1
	var harbors: Array = []
	for i: int in specific:
		harbors.append(int(order[i % 5]))
	while harbors.size() < (TableBoard.BIG_HARBORS if big else TableBoard.HARBORS):
		harbors.append(TableBoard.ANY)
	# Nel Vuoto mancano due caselle: spariscono un 6 e un 8.
	var drop: Array = []
	if biome == Biome.VOID:
		drop = BIG_VOID_DROP.duplicate() if big else VOID_DROP.duplicate()
	var rich: int = int(order[4])
	return {
		"name": name, "biome": biome, "mix": mix, "harbors": harbors, "drop": drop,
		"summary": "%s · %s · tanti %s" % [BIOME_NAMES[biome], AGES[rng.randi_range(0, 2)], TableBoard.RES_NAMES[rich]] if biome != Biome.VOID
			else "%s · %s · risorse scarse" % [BIOME_NAMES[biome], AGES[rng.randi_range(0, 2)]],
	}
