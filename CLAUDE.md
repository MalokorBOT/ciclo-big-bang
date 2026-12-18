# Il Ciclo del Big Bang

Simulazione cosmologica in Godot 4.7.2 (GDScript tipizzato), renderer Compatibility su PC e Web.
Godot: `Z:\Claude\tools\godot\Godot_v4.7.2-stable_win64.exe` (console: `..._console.exe`).

For any game-development task, load the `router` skill first and follow the skill it points to.
Regola fissa per tutto il progetto: ogni task usa le skill di awesome-gamedev-agent-skills (plugin `gamedev`).
Prima di scrivere codice si apre `gamedev:router`, poi la skill indicata (es. `godot-gdscript`,
`godot-gdscript-headless-testing`, `godot-shaders`, `godot-3d-essentials`, `godot-resources`, `godot-export`),
e si dice in una riga quali skill si stanno usando.

Tempo: 1 secondo reale = 1000 anni di gioco (`SimClock.BASE_YEARS_PER_SECOND`) = 10 milioni di anni veri
(`SimClock.REAL_YEARS_PER_YEAR = 10000`): un ciclo dura 9,6 miliardi di anni veri e a schermo si mostrano gli anni veri
(`SimClock.format_years`). Un passo della simulazione = 100 anni di gioco = 1 milione di anni veri.
Single player contro i bot: partita a Epoche (vedi "Partita a carte"), niente più Pausa/x1/x4/x16. Universo condiviso online: tempo dall'ora reale, uguale per tutti.

## Regole

- Procedere per task piccoli di M1; ogni task si chiude con test, controllo di compilazione e push.
- `systems/` contiene solo matematica (niente nodi grafici): la simulazione deve girare in headless e con seme fisso.
- Dichiarare prima dati (`Resource`), segnali, parametri shader e dati salvati dell'AI, poi collegare i moduli.
- Shader scritti per il renderer Compatibility (WebGL2). Niente thread nella build Web.
- Ogni task si chiude dopo la prova sulla build Web da iPhone.
- Asset definitivi (Blender, Tripo, Ludo) solo dopo la chiusura di M1.
- Multiplayer: le regole sono già quelle di una partita a più giocatori (giardinieri, comandi, registro), ma la rete
  (server, stanze, scambio dei comandi) non esiste e non si costruisce finché non viene deciso esplicitamente.

## Mappa del codice (M1 + M2)

- `data/` Resource: `StarData`, `PlanetData`, `CycleConfig`, `SystemData`, `Genome`, `RaiderMemory`, `GalaxyConfig`;
  valori in `data/systems/*.tres` (sistema di prova M1) e `data/galaxy/galassia_m2.tres`.
- `systems/` matematica pura. Scala del sistema: `OrbitMath`, `RadiationMath`, `PlateTopology`, `ClimateSystem`,
  `PlateStressSystem`, `AbiogenesisSystem`, `GenomeSystem`, `AtmosphereSystem`, `RaiderAISystem`, `SolarSystemSim`.
  Scala galattica: `GalaxySim` (22 sistemi a basso dettaglio: specie, regioni, scambi, guerre, sonde, ibridi,
  Razziatore galattico) con `StarSystemState` e `SpeciesState`. I pianeti di ogni sistema si ricostruiscono dal seme.
- `core/` autoload: `Sim` (orologio), `Cosmos` (ciclo cosmico: galassia + simulazione di dettaglio del solo sistema
  osservato, viaggio, vincolo, memoria AI, salvataggio), `DisplayAdapter`.
- Vincolo: il giocatore viaggia libero tra sistemi sterili; se una specie nasce nel sistema che osserva resta lì
  finché la specie di quel sistema si estingue, la stella collassa o arriva il Big Bang.
- `entities/`, `world/`, `ui/` solo grafica: leggono lo stato, non lo calcolano. `ui/galaxy_map` è la mappa galattica.
- Controlli: `tests/run_tests.gd` (test), `tests/compile_shaders.gd`, `tests/balance_report.gd -- 100` (un sistema),
  `tests/galaxy_report.gd -- 10 4` (galassia senza giocatore), `tests/galaxy_bot.tscn -- 4 giardiniere` (gioco intero
  su più cicli), `tests/galaxy_tour.tscn -- cartella` (catture), `tests/visual_tour.tscn` (video).
- Universo condiviso: lo stato si ricava dall'ora reale e dal seme (stesso risultato su ogni dispositivo); lì si
  osserva soltanto: gli interventi del giocatore non sono sincronizzati (serve un server: fuori scope).
- Pianeti voxel: `entities/planet/voxel_planet_builder.gd` genera dal seme i cubetti e ne tiene solo le facce visibili,
  unite in una mesh sola (raggio 14 da lontano, 34 da vicino, costruito a pezzi per fotogramma). Dati per vertice:
  `CUSTOM0` = quota, regione, due numeri a caso; `CUSTOM1` = centro del cubetto. `shaders/voxel.gdshader` decide
  ghiacci, lava, vita, fondali e sgretolamento leggendo lo stato delle 20 regioni (le "placche" restano solo
  matematica). Il mare è una sfera liscia a parte (`shaders/planet_sea.gdshader`: onde, riflesso, lastre di ghiaccio,
  colore secondo il liquido), visibile solo nelle regioni bagnate. `shaders/atmosphere.gdshader`: aria azzurra di
  giorno, rossa al tramonto, nubi con ombra. Da vicino (meno di 3 raggi) si aggiunge una zona fine sotto la camera
  (raggio 96). `entities/creature/creature_builder.gd` costruisce gli esseri in cubetti dal genoma.
  `tests/planet_shot.tscn -- cartella` fa i primi piani e stampa i triangoli.
- Stelle: `systems/star_catalog.gd` (nane rosse, arancioni, gialle, stelle bianche, giganti blu e rosse, nane bianche,
  stelle di neutroni, buchi neri): massa, luce, durata, radiazione. I resti stellari non collassano più.
- Vita non solo ad acqua: `systems/life_chemistry.gd`. Ogni genoma ha mezzo (acqua, metano, lava, aria, cristallo),
  energia (luce, calore, fulmini, radiazioni, maree) e materia (carbonio, silicio, metallo, diamante), scelti a caso
  alla nascita tra ciò che il pianeta offre. `GenomeSystem.update_mind` unisce le colonie connesse in una mente
  collettiva. `tests/chemistry_report.gd -- 3` dice che vita nasce attorno a quali stelle.
- Big Bang: `systems/big_bang_sim.gd` simula la nascita della galassia (520 frammenti). Dove sono più fitti nascono le stelle: posizione, tipo (dalla massa raccolta) e materia
  dei pianeti (`StarSystemState.matter`) vengono da lì. `ui/big_bang/big_bang_view.gd` lo mostra a inizio ciclo.
  `tests/big_bang_shot.gd -- cartella` fa le catture.
- Fisica vera: `systems/astro.gd` raccoglie le formule (massa-luminosità, durata delle stelle, Sole giovane più debole,
  raggio dei pianeti dalla massa, fuga dei gas, effetto serra da spessore ottico calibrato su Terra, Marte, Venere e
  Titano, linea della neve, sfera di Hill, limite di Roche, calore di marea). Ogni numero nuovo passa da lì e ha un
  controllo in `test_real_physics`. `systems/system_formation.gd` forma i sistemi da quelle leggi: da 0 a 6 pianeti
  (il caso e la polvere di stelle raccolta decidono se il disco dura; i sistemi vuoti hanno a volte una fascia di
  detriti, `SystemData.debris_belt_au`; `StarSystemState.planet_count`),
  rocciosi dentro la linea della neve, giganti gassosi e di ghiaccio fuori, Giove caldi, lune (stanno dopo i pianeti
  nell'elenco, con `PlanetData.parent`), anelli, oceani nascosti scaldati dalle maree. `AtmosphereSystem` ha il
  termostato del carbonio. I giganti non hanno regioni solide: solo vita nell'aria. A schermo: `shaders/gas_giant.gdshader`,
  `shaders/planet_ring.gdshader`, orbite in scala logaritmica. `tests/formation_report.gd -- 7`, `tests/system_shot.tscn`.
- Big Bang con gravità: `BigBangSim` parte da solo gas (idrogeno ed elio), espande lo spazio come t^(2/3) e addensa il
  gas con la gravità calcolata su griglia (particle-mesh, equazione di Poisson con il fondo uniforme sottratto). Le
  prime stelle esplodono nei grumi e fabbricano ghiaccio, carbonio, silicio e metallo (`YIELDS`); `MIXING` rimescola.
  L'idoneità alla vita si ricalcola ogni `SolarSystemSim.ABIOGENESIS_EVERY` passi (era il costo più grosso).
- Ecosistema: `systems/ecosystem_system.gd` aggiunge a ogni colonia pascolatori e predatori (`Colony.grazers`,
  `Colony.hunters`, con il loro genoma) secondo il modello preda-predatore di Rosenzweig-MacArthur; compaiono per
  evoluzione quando c'è cibo da abbastanza tempo. Ha un suo flusso di numeri casuali (`_rng_eco`).
- Superficie: `world/surface/surface_view.gd` è la vista di una regione (pulsante "Superficie"): terreno da mappa di
  altezze generata dal seme, con mare, ghiaccio e lava nelle percentuali della simulazione, e l'ecosistema in MultiMesh
  (produttori fermi, pascolatori che vagano, predatori che inseguono). Sta su un livello di rendering a parte (2), con
  camera, luce e cielo suoi. `tests/surface_shot.tscn -- cartella` fa le catture. I cubetti sulla sfera restano per la
  vista dall'orbita.
- Corpi della galassia: `systems/galaxy_features.gd` (`GalaxySim.features`) ricava dal Big Bang simulato nebulose a
  emissione, nubi fredde e di polvere (la materia rimasta libera), ammassi aperti (dove è caduta tanta materia), il
  buco nero centrale (nel baricentro) e le stelle di fondo; solo gli ammassi globulari sono messi a caso. La galassia
  ha 22 sistemi. La mappa (`ui/galaxy_map`) si trascina, si allarga con due dita o con la rotella, e ogni corpo si
  tocca per leggerne la scheda. Le fasce di asteroidi stanno appena dentro l'orbita del primo gigante gassoso.
- Sistema di partenza: dopo "Gioca" e a ogni nuovo ciclo la mappa si apre in pausa (`Hud.begin_start_choice`,
  `GalaxyMap.choosing_start`) e il giocatore sceglie da dove cominciare; `_home_system()` resta il consigliato.
  `Hud.ask_start` è falso finché una persona non preme Gioca, così test e catture non si fermano.
- Distanze vere: un'unità di mappa = 500 anni luce (`Astro.LIGHT_YEARS_PER_MAP_UNIT`; il disco ha raggio 48.000 anni
  luce). Le specie non si spostano all'istante: partono navi (`GalaxySim.ships`, segnali `ship_launched`/`ship_lost`)
  che viaggiano a 0,0003-0,003 c secondo la tecnologia (`Astro.ship_speed_c`) e arrivano dopo distanza / velocità
  (milioni di anni); se all'arrivo la stella è collassata o il mondo è occupato il viaggio è perso. Mai più veloci
  della luce. Il giocatore è un osservatore: il suo cambio di sistema resta immediato.
- Pericoli dallo spazio: `systems/hazard_system.gd` (brillamenti, impatti, supernove vicine, crollo del campo
  magnetico) con un suo flusso di numeri casuali (`_rng_hazard`); ogni pericolo è annunciato in anticipo
  (`SolarSystemSim.hazards`, segnali `hazard_warned/struck/averted`). Interventi del giocatore, un intervento l'uno:
  `nudge_orbit`, `purify` (Proteggi: scudo di 240 passi), `deflect` (Devia l'impatto), `send_comet` (porta acqua).
  Nei sistemi non osservati `GalaxySim._disasters` riassume tutto in un colpo alla popolazione.
  `SolarSystemSim.log` è il registro delle cause (`note()`), mostrato con il pulsante Registro.
- Chimiche: i mezzi sono metano, ammoniaca, cristallo, acqua, aria, acido solforico, lava (in ordine di temperatura);
  le materie silicio, metallo, carbonio, boro, diamante. `PlanetData.ammonia` e `.sulfur` dicono quanto ce n'è.
  `LifeChemistry.indicators(genome)` dà Termica, Reattività, Fragilità, Stranezza (0..1), mostrati sul pannello.
- Aspetto dell'interfaccia: `ui/theme/ui_theme.gd` (`UiTheme.make()`) è l'unico Theme, costruito in codice; `Hud` lo dà a
  ogni suo pannello di primo livello (un CanvasLayer non lo passa ai figli). Varianti: `Title`, `DimLabel`,
  `ActionButton` (interventi), `SelectedButton`. Il pannello del pianeta mostra barre; i numeri stanno sotto "Dettagli".
- Giardinieri: `GalaxySim.gardeners` (`systems/gardener_state.gd`). Il giocatore è il numero 0, più tre bot rivali
  (`Cosmos.RIVALS`); ognuno cura un sistema (`home`) e la specie che ci nasce è la sua stirpe (`SpeciesState.gardener`).
  Una stirpe guidata non si espande da sola: il giardiniere le dà una direttiva (`GalaxySim.Doctrine`: equilibrio,
  crescita, scienza, difesa, espansione) e decide dove mandare ogni nave. I bot usano le stesse regole (`_bots`).
  Ogni azione passa da `GalaxySim.command(cmd)` (verbi `home`, `ship`, `doctrine`, `contact`) e finisce in
  `command_log` con il passo: stesso seme + stesso registro = stessa galassia (`replay_command`, `test_gardeners`).
  È lo schema per il multiplayer: si scambiano i comandi, non lo stato. Limiti noti: gli interventi dentro il sistema
  osservato (orbite, Devia, Proteggi, Cometa) non sono ancora comandi del registro, e la simulazione di dettaglio gira
  solo per il sistema che guarda il giocatore locale. Classifica: `GalaxySim.ranking()`, a schermo "Stirpi".
- Eventi a schermo: `world/effects/hazard_fx.gd` (`HazardFx`, creato da `world/solar_system.gd`) ascolta i segnali
  dei pericoli e mostra asteroide e cometa in arrivo, lampo e onda dell'impatto, corpo deviato, brillamento, supernova
  vicina, campo magnetico che cede, bolla dello scudo, cometa del giocatore. Poche mesh e shader `shaders/fx_*.gdshader`
  senza texture (niente GPUParticles: su WebGL2 costano e non hanno scie); suoni `assets/audio/fx_*.mp3`.
- Partita a carte (documento di specifica, sezioni 8 e 9): `systems/match_sim.gd` (`MatchSim`) mette sopra la galassia
  una partita di 8 Epoche in 4 Atti (`EPOCH_SHARE`: metà del ciclo nelle prime due Epoche, poi sempre meno). Ogni
  Epoca: evento cosmico uguale per tutti e produzione di Materia, Biomassa, Energia, Dati; una carta a testa scelta
  insieme (`choose`, `pass_turn`, `purge`); `resolve()`; la galassia avanza fino a `epoch_end_step()`; `close_epoch()`
  aggiorna l'IA Equilibratrice (`threat_index` dalla firma più alta: Invisibile, Osservazione, Allarme con quarantena,
  Potatura su chi è in testa alla firma) e a fine Atto offre il bottino (1 carta su 3, a volte una maledetta).
  `legacy_out()` dà tratti, cicatrici ed echi di materia per il ciclo dopo. Carte: `data/card_data.gd`, elenco e numeri
  in `systems/card_catalog.gd`, posto al tavolo in `systems/match_seat.gd`. Le carte agiscono con `GalaxySim.command`;
  con `MatchSim` i bot non agiscono più da soli (`GalaxySim.bots_enabled = false`).
  `tests/match_report.gd -- 12 1 2` gioca partite tra soli bot (partite, seme, cicli di fila).
- La partita È il gioco (deciso il 18 dic 2026: sostituisce il tempo reale). `Cosmos.card_match` nasce a ogni ciclo;
  il tempo scorre solo mentre un'Epoca si svolge (`Cosmos.epoch_running`, da 4 a 10 secondi a schermo secondo
  `epoch_pace()`), poi aspetta la carta del giocatore: `Cosmos.play_card`, `pass_epoch`, `purge_card`, `take_loot`,
  segnale `match_changed`. Finché nessuno preme Gioca (`Cosmos.autoplay`, tolto da `take_seat()`) il posto del
  giocatore lo gioca un bot, così test e catture scorrono da soli. A schermo `ui/match_bar/match_bar.gd` (`MatchBar`)
  ha preso il posto dei pulsanti Pausa/x1/x4/x16: Epoca e Atto, evento, risorse, firma, mano, bottino. Sulla mappa
  direttive e navi non si danno più a mano. L'eredità della partita si salva in `legacy["match"]`.
  `MatchBar` resta solo quando nessuno gioca (prove automatiche, universo condiviso): vedi "Plancia come schermo".
  Non ancora carte: gli interventi dentro il sistema (orbita, Devia, Proteggi, Cometa) e la risposta ai contatti.
- Carte disegnate: `ui/match_bar/card_view.gd` (`CardView`) disegna il fronte (fascia con Atto e ramo, illustrazione,
  nome, effetto breve da `CardCatalog.SHORT`, tondi dei costi, rumore per l'IA) e il retro (sigillo, Atto in cui si
  rivela). `MatchBar` la usa per la mano e, ingrandita sopra la plancia, per la carta toccata. Illustrazioni in
  `assets/cards/card_<ramo>_<id>_front.webp` (Ludo, origine in `assets/cards/ORIGINE.md`); senza file la carta mostra
  una sfumatura del colore del ramo. Dopo ogni Epoca `Cosmos.epoch_report` dice che cosa è cambiato.
- Menu principale: `ui/main_menu/main_menu.gd` (`MainMenu`, a pagine: casa, nuova partita, come si gioca, opzioni) ha
  preso il posto della schermata iniziale (`Hud._intro`; `open_intro`/`close_intro` restano). Chiede con i segnali
  `play_requested`, `resume_requested`, `watch_requested`, `reset_requested`; Hud esegue. Sfondo
  `ui/main_menu/menu_background.gd` (`MenuBackground`): galassia di cubetti, ogni tocco è un Big Bang (solo grafica).
  Volume salvato in `user://opzioni.cfg`. "Con gli amici" è spento finché non si decide la rete.
  `Cosmos.restart_cycle()` ricomincia il ciclo in corso. `tests/menu_shot.tscn -- cartella` fa le catture.
- Plancia a esagoni (alla Catan): `systems/hex_grid.gd` (`HexGrid`, coordinate assiali, punta in alto, 4 anelli = 61
  caselle). Ogni sistema va nella casella libera più vicina al suo posto vero (`hex_of`, `system_at`) e dà una risorsa
  (`resource_of`: resti stellari Dati, stelle grandi Energia, nane metà Biomassa e metà Materia secondo la polvere).
  `ui/galaxy_map` la disegna durante la partita (`board()`, `_spos`); nell'universo condiviso restano le posizioni vere.
  Distanze in anni luce e tempi di viaggio restano quelli veri. Un giardiniere cura un sistema, non un pianeta.
- Regole di Catan nella partita (`MatchSim.board`): ogni Epoca cade 1 Materia dal cielo, una stirpe sviluppata (tech > 0,3)
  si fa 1 Energia, e le caselle rendono (`yield_of`): 1 il sistema curato finché è sterile, 1 ogni sistema abitato dalla stirpe, 2 se è
  sviluppato (`CITY_TECH`). In quarantena non rendono (il brigante). Una nave arriva solo a un sistema libero entro
  `ROUTE_RANGE` = 2 caselle da uno della stirpe (`route_targets`); il giocatore lo sceglie toccandolo sulla mappa
  (`choose(g, carta, bersaglio)`, `Cosmos.play_card(i, bersaglio)`, `MatchBar.route_pick`, `GalaxyMap.picking_route`),
  bot e scelta mancata vanno al più vicino. Non ancora: scambi tra vicini e con la banca. Divisione decisa: Catan dentro
  la partita, Dead Cells tra un ciclo e l'altro (sblocco carte con gli Echi, difficoltà a gradini: da fare).
- Plancia come schermo di gioco (deciso il 18 dic 2026 dopo tre prove "non si capisce nulla"): quando gioca una persona
  (`Hud.board_mode()`: non `autoplay`, non universo condiviso) lo schermo è `ui/board/board_view.gd` (`BoardView`): plancia
  a esagoni a tutto schermo, quattro risorse con forma e colore, occhio dell'IA, cinque mosse grandi (Accendi/Cresci,
  Studia, Espandi, Nasconditi, Raccogli: `MatchSim.MOVES`, carte del catalogo giocate per nome con `choose_move` /
  `Cosmos.play_move`, senza mano). Un tocco arma la mossa, il secondo conferma; Espandi accende le caselle e si tocca la
  destinazione. La mossa consigliata lampeggia (`suggested_move`). I premi di fine Atto diventano mosse speciali da usare
  una volta (`MatchSeat.specials`). Si vedono: risorse che volano dalle caselle (`tile_yields`), vita che riempie la
  casella, navi in viaggio, onde su nascite ed estinzioni. "Sistema" mostra il sistema solare (`Hud._peek`), con il 3D
  spento mentre la plancia è aperta (`Viewport.disable_3d`). La casella di partenza si sceglie sulla plancia.
  `tests/board_shot.tscn -- cartella` gioca una partita dalla plancia e fa le catture. Tutorial: `Cosmos.tutorial` (prima
  partita, o pulsante Tutorial del menu; fatto = `gioco/tutorial_fatto` in `user://opzioni.cfg`): la plancia mostra un
  fumetto con freccia (`BoardView._coach`), due schede iniziali e una sull'occhio, e Accendi riesce quasi sempre (solo lì
  il caso è aiutato: `care = 40`). `tests/board_shot.tscn -- cartella tutorial` ne fa le catture. I bot usano ancora la mano di carte.
- Gioco da tavolo sul pianeta (deciso il 19 dic 2026: è IL gioco; la partita a Epoche, le carte e la vecchia plancia
  sono superate). Meccaniche da gioco di coloni con dadi, ma nome, termini e grafica nostri. `systems/table_board.gd`
  (`TableBoard`: 19 caselle, 54 angoli, 72 lati, 9 approdi; terreni Selva, Prateria, Bassopiano, Calanchi, Vette,
  Desolazione; risorse Biomassa, Fibre, Nutrienti, Argilla, Metalli), `systems/table_game.gd` (`TableGame`: fondazioni
  a serpente, dadi, 7 con scarto e Razziatore, sentieri, avamposti, città, carte Guardiano/Scoperta/Due sentieri/
  Abbondanza/Monopolio, scambi con riserva, approdi e rivali, sentiero più lungo, guardia più grande, 10 punti; ogni
  azione passa da `command()` e va in `record`: stesso seme + stesso registro = stessa partita, `replay`),
  `systems/table_bot.gd` (`TableBot.next_command`, `accepts`, `play_out`), `ui/table/table_view.gd` (`TableView`: tutto
  disegnato in `_draw`, pulsanti come rettangoli in `_hits`). Hud lo apre da "Nuova partita" (`_start_match`) e ferma
  l'universo dietro. `tests/table_report.gd -- 40 1` (partite tra bot), `tests/table_shot.tscn -- cartella seme`.
  Da fare, in ordine: plancia e aspetto dal pianeta vero, Big Bang e scelta di sistema e pianeta, stanze online,
  espansioni una alla volta secondo il tipo di pianeta.
- Razziatore in pausa: `RaiderAISystem.enabled = false` (i test lo accendono). Non riaccenderlo senza decisione.

## GodotPrompter

Prima di costruire un sistema Godot nuovo (non per lavorare dentro un sistema che il progetto ha già) si controlla se
esiste una skill `godot-prompter:*` adatta e la si apre; vale anche per i subagenti. Prima di scrivere codice si dice
quale schema si è scelto, quale si è scartato e perché. Indice delle skill:
`~/.claude/plugins/cache/skillsmith/godot-prompter/<versione>/skills/using-godot-prompter/references/skill-index.md`.
Le skill `gamedev:*` restano la regola fissa del progetto: GodotPrompter si aggiunge, non le sostituisce.
