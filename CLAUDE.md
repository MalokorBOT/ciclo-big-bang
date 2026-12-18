# Il Ciclo del Big Bang

Simulazione cosmologica in Godot 4.7.2 (GDScript tipizzato), renderer Compatibility su PC e Web.
Godot: `Z:\Claude\tools\godot\Godot_v4.7.2-stable_win64.exe` (console: `..._console.exe`).

For any game-development task, load the `router` skill first and follow the skill it points to.
Regola fissa per tutto il progetto: ogni task usa le skill di awesome-gamedev-agent-skills (plugin `gamedev`).
Prima di scrivere codice si apre `gamedev:router`, poi la skill indicata (es. `godot-gdscript`,
`godot-gdscript-headless-testing`, `godot-shaders`, `godot-3d-essentials`, `godot-resources`, `godot-export`),
e si dice in una riga quali skill si stanno usando.

Tempo: 1 secondo reale = 1000 anni simulati (`SimClock.BASE_YEARS_PER_SECOND`). Unità: anni.
Single player contro i bot: Pausa, x1, x4, x16. Universo condiviso online: tempo dall'ora reale, uguale per tutti.

## Regole

- Procedere per task piccoli di M1; ogni task si chiude con test, controllo di compilazione e push.
- `systems/` contiene solo matematica (niente nodi grafici): la simulazione deve girare in headless e con seme fisso.
- Dichiarare prima dati (`Resource`), segnali, parametri shader e dati salvati dell'AI, poi collegare i moduli.
- Shader scritti per il renderer Compatibility (WebGL2). Niente thread nella build Web.
- Ogni task si chiude dopo la prova sulla build Web da iPhone.
- Asset definitivi (Blender, Tripo, Ludo) solo dopo la chiusura di M1.
- Multiplayer fuori scope finché non viene deciso esplicitamente.

## Mappa del codice (M1)

- `data/` Resource: `StarData`, `PlanetData`, `CycleConfig`, `SystemData`, `Genome`, `RaiderMemory`; valori in `data/systems/*.tres`.
- `systems/` matematica pura: `OrbitMath`, `RadiationMath`, `PlateTopology`, `ClimateSystem`, `PlateStressSystem`,
  `AbiogenesisSystem`, `GenomeSystem`, `RaiderAISystem`, `SolarSystemSim` (un sistema per un ciclo, con i segnali).
- `core/` autoload: `Sim` (orologio), `Cosmos` (ciclo cosmico, memoria AI, salvataggio), `DisplayAdapter`.
- `entities/`, `world/`, `ui/` solo grafica: leggono lo stato, non lo calcolano.
- Controlli: `tests/run_tests.gd` (test), `tests/compile_shaders.gd`, `tests/balance_report.gd -- 100` (bilanciamento su 100 semi),
  `tests/visual_tour.tscn` (cattura video di un ciclo intero con `--write-movie`).
- Universo condiviso: lo stato si ricava dall'ora reale e dal seme (stesso risultato su ogni dispositivo); gli interventi
  del giocatore lì non sono sincronizzati (serve un server: fuori scope).
