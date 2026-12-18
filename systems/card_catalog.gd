class_name CardCatalog
extends RefCounted
## L'elenco delle carte. I numeri del bilanciamento stanno tutti qui.

const B_EXP: int = CardData.Branch.EXPANSION
const B_BIO: int = CardData.Branch.BIOLOGY
const B_TEC: int = CardData.Branch.TECHNOLOGY
const B_ANO: int = CardData.Branch.ANOMALY

## id, titolo, ramo, tier, [materia, biomassa, energia, dati], firma, testo, bandiere (p = debole, s = cicatrice, c = maledetta).
const TACTICAL: Array[Array] = [
	[&"raccolto", "Raccolto", B_BIO, 1, [0, 0, 0, 0], 0, "+1 Materia, +2 Biomassa.", "p"],
	[&"seme", "Seme", B_BIO, 1, [1, 0, 0, 0], 0, "Il sistema che curi ha quattro volte più occasioni di accendere la vita in quest'Epoca. Se la vita c'è già, cresce.", ""],
	[&"pressione", "Pressione", B_BIO, 1, [0, 1, 0, 0], 1, "La tua stirpe passa alla direttiva Crescita.", ""],
	[&"nicchia", "Nicchia", B_BIO, 2, [0, 2, 0, 0], 1, "Ogni tuo sistema guadagna popolazione; direttiva Equilibrio.", ""],
	[&"adattamento", "Adattamento", B_BIO, 2, [0, 1, 0, 1], 0, "L'evento di quest'Epoca e della prossima non ti danneggia.", ""],
	[&"scudo", "Scudo", B_TEC, 2, [0, 0, 2, 0], -1, "Niente danni da evento o sabotaggio in quest'Epoca; la Potatura ti colpisce la metà.", ""],
	[&"sonda", "Sonda", B_TEC, 2, [0, 0, 1, 0], 1, "+3 Dati. Vedi quanto è vicina l'IA.", ""],
	[&"studio", "Studio", B_TEC, 2, [0, 0, 0, 2], 2, "Direttiva Scienza; lo sviluppo dei tuoi sistemi sale.", ""],
	[&"silenzio", "Silenzio", B_ANO, 2, [0, 0, 0, 1], 0, "La tua firma scende di 4.", ""],
	[&"rotta", "Rotta", B_EXP, 3, [2, 0, 1, 0], 2, "Una nave parte verso un sistema libero entro 2 caselle dai tuoi: lo scegli sulla mappa.", ""],
	[&"porto", "Porto", B_EXP, 3, [1, 0, 0, 0], 1, "+2 alla risorsa che hai di meno, +1 Dati; i vicini ti guardano meglio.", ""],
	[&"sabotaggio", "Sabotaggio", B_ANO, 3, [0, 0, 1, 2], 3, "Il rivale in testa perde popolazione nel suo sistema migliore e 2 risorse.", ""],
	[&"deviazione", "Deviazione", B_TEC, 4, [0, 0, 3, 2], -1, "Se la Potatura cade su di te in quest'Epoca, la devii.", ""],
	[&"arca", "Arca", B_EXP, 4, [4, 0, 3, 0], 2, "Lanci un'arca verso il prossimo Big Bang: +20% di eredità e un tratto in più.", ""],
	[&"fornace", "Fornace maledetta", B_ANO, 2, [0, 0, 0, 0], 5, "+4 Energia, +2 Materia. L'IA la sente da lontano.", "c"],
	[&"cicatrice_fuga", "Cicatrice: la fuga", B_EXP, 3, [0, 0, 0, 0], 4, "Una nave parte senza costo.", "s"],
	[&"cicatrice_furia", "Cicatrice: la furia", B_ANO, 3, [0, 0, 0, 1], 5, "Sabotaggio più duro: il rivale in testa perde il doppio.", "s"],
	[&"cicatrice_memoria", "Cicatrice: la memoria", B_TEC, 1, [0, 0, 0, 0], 3, "+2 a ogni risorsa.", "s"],
]

## id, titolo, primo e ultimo Atto in cui può uscire (0..3), testo.
const EVENTS: Array[Array] = [
	[&"quiete", "Quiete", 0, 3, "Un'Epoca tranquilla: +1 a ogni risorsa."],
	[&"comete", "Pioggia di comete", 0, 1, "Dove la finestra di vita è aperta arrivano volatili: +2 Biomassa. Altrove solo detriti: +1 Materia."],
	[&"nube", "Transito in una nube", 0, 1, "Meno luce: -1 Energia. La polvere porta materia nuova: la vita ha più occasioni di accendersi."],
	[&"maree", "Maree", 0, 2, "Chi vive attorno a un resto stellare prende +2 Energia."],
	[&"brillamento", "Brillamento UV", 0, 3, "I sistemi con la finestra di vita stretta perdono popolazione e non danno Biomassa. Gli altri: +1 Energia."],
	[&"supernova", "Supernova vicina", 1, 3, "I sistemi vicini alla stella che muore perdono popolazione. Tutti: +2 Materia."],
	[&"inversione", "Inversione magnetica", 1, 3, "Chi è molto sviluppato perde 1 Dati e un po' di popolazione."],
	[&"congiunzione", "Congiunzione", 2, 3, "+1 Materia, e Rotta costa 1 Materia in meno."],
]

## Tratti ereditati da un ciclo all'altro: id, titolo, testo. Uno per ramo, secondo come si è giocato.
const IMPRINTS: Array[Array] = [
	[&"spore_viaggianti", "Spore viaggianti", "Rotta costa 1 Materia in meno."],
	[&"metabolismo_frugale", "Metabolismo frugale", "+1 Biomassa a ogni Epoca."],
	[&"resistenza_uv", "Resistenza UV", "Brillamenti e inversioni magnetiche non ti danneggiano."],
	[&"mimetismo", "Mimetismo", "La tua firma cresce un quinto in meno."],
]

## Che cosa fa la carta, in poche parole: è quello che si legge sulla carta stessa.
const SHORT: Dictionary[StringName, String] = {
	&"raccolto": "Raccogli risorse", &"seme": "Accendi la vita", &"pressione": "Cresci più in fretta",
	&"nicchia": "Più popolazione", &"adattamento": "Resisti agli eventi", &"scudo": "Proteggi i tuoi sistemi",
	&"sonda": "Studia l'IA", &"studio": "Più sviluppo", &"silenzio": "Nasconditi all'IA",
	&"rotta": "Manda una nave", &"porto": "Scambia risorse", &"sabotaggio": "Colpisci chi è primo",
	&"deviazione": "Ferma la Potatura", &"arca": "Salva la tua eredità", &"fornace": "Tante risorse, tanto rumore",
	&"cicatrice_fuga": "Nave gratis", &"cicatrice_furia": "Colpo durissimo", &"cicatrice_memoria": "Risorse in regalo",
}

const START_DECK: Array[StringName] = [&"raccolto", &"raccolto", &"raccolto", &"seme", &"seme", &"pressione", &"scudo", &"sonda", &"studio", &"rotta"]
## Bottino di fine Atto: da qui si pescano le tre carte tra cui scegliere.
const LOOT: Array[Array] = [
	[&"nicchia", &"adattamento", &"silenzio", &"sonda", &"scudo"],
	[&"rotta", &"porto", &"sabotaggio", &"studio", &"nicchia", &"silenzio"],
	[&"deviazione", &"arca", &"sabotaggio", &"rotta", &"scudo"],
]

static var _cards: Dictionary[StringName, CardData] = {}


static func card(id: StringName) -> CardData:
	if _cards.is_empty():
		for row: Array in TACTICAL:
			var c := CardData.new()
			c.id = row[0]
			c.title = row[1]
			c.deck = CardData.Deck.TACTICAL
			c.branch = row[2]
			c.tier = row[3]
			c.cost = PackedInt32Array(row[4] as Array)
			c.signature_delta = row[5]
			c.text = row[6]
			var flags: String = row[7]
			c.purge = flags.contains("p")
			c.scar = flags.contains("s")
			c.cursed = flags.contains("c")
			if c.scar:
				c.deck = CardData.Deck.IMPRINT
			_cards[c.id] = c
	return _cards.get(id)


static func all_cards() -> Array[CardData]:
	card(&"raccolto")
	return _cards.values()


static func short(id: StringName) -> String:
	return SHORT.get(id, "")


static func event_title(id: StringName) -> String:
	for row: Array in EVENTS:
		if row[0] == id:
			return row[1]
	return ""


static func event_text(id: StringName) -> String:
	for row: Array in EVENTS:
		if row[0] == id:
			return row[4]
	return ""


static func imprint_title(id: StringName) -> String:
	for row: Array in IMPRINTS:
		if row[0] == id:
			return row[1]
	return ""
