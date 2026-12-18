extends SceneTree
## Partite a carte tra soli bot. Uso: --script res://tests/match_report.gd -- <partite> [seme] [cicli di fila]
## Stampa, per ogni partita, eventi, carte giocate, allarmi dell'IA e classifica; in fondo il riassunto.

func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	var games: int = int(args[0]) if args.size() > 0 else 5
	var first_seed: int = int(args[1]) if args.size() > 1 else 1
	var cycles: int = int(args[2]) if args.size() > 2 else 1
	var config: GalaxyConfig = load("res://data/galaxy/galassia_m2.tres")
	var pruned: int = 0
	var with_life: int = 0
	var wins: Dictionary[String, int] = {}
	var peak: Array[int] = [0, 0, 0, 0]
	for n: int in games:
		var legacy: Array[Dictionary] = []
		for cycle: int in cycles:
			var g := GalaxySim.new(config, first_seed + n, cycle, RaiderMemory.new())
			for name: String in ["Tu", "Vael", "Orin", "Sita"]:
				g.add_gardener(name, true, Color.WHITE)
			var m := MatchSim.new(g, legacy)
			var started: int = Time.get_ticks_msec()
			m.play_headless()
			var rows: Array[Dictionary] = m.ranking()
			print("--- seme %d, ciclo %d (%d ms) ---" % [first_seed + n, cycle + 1, Time.get_ticks_msec() - started])
			if n == 0:
				for line: String in m.log:
					print(line)
			var line: PackedStringArray = []
			for row: Dictionary in rows:
				line.append("%s %d (firma %.1f, navi %d%s%s)" % [row["name"], roundi(row["score"]), row["signature"], row["ships"], ", potato" if row["pruned"] else "", ", arca" if row["ark"] else ""])
			print("Classifica: ", "; ".join(line))
			print("IA: picco %s, indice finale %.1f; specie nate %d" % [MatchSim.ALERT_NAMES[m.peak_alert], m.threat_index, g.species_born])
			pruned += 1 if m.pruned_gardener >= 0 else 0
			with_life += 1 if rows[0]["score"] > 0.0 else 0
			peak[m.peak_alert] += 1
			wins[rows[0]["name"]] = wins.get(rows[0]["name"], 0) + 1
			legacy = m.legacy_out()
	print("=== %d partite: con vita %d, finite con Potatura %d; picco IA %s; vittorie %s ===" % [games * cycles, with_life, pruned, peak, wins])
	quit(0)
