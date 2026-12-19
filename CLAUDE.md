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
Il gioco è il gioco da tavolo sul pianeta (vedi "Gioco da tavolo sul pianeta"); l'universo simulato sta dietro e scorre con
l'orologio (`Sim`), senza pulsanti di velocità a schermo. Universo condiviso online: tempo dall'ora reale, uguale per tutti.

## Regole

- Procedere per task piccoli di M1; ogni task si chiude con test, controllo di compilazione e push.
- `systems/` contiene solo matematica (niente nodi grafici): la simulazione deve girare in headless e con seme fisso.
- Dichiarare prima dati (`Resource`), segnali, parametri shader e dati salvati dell'AI, poi collegare i moduli.
- Shader scritti per il renderer Compatibility (WebGL2). Niente thread nella build Web.
- Ogni task si chiude dopo la prova sulla build Web da iPhone.
- Asset definitivi (Blender, Tripo, Ludo) solo dopo la chiusura di M1.
- Multiplayer (deciso il 19 dic 2026: si costruisce): i dispositivi si scambiano i comandi, mai lo stato. Il server
  (`server/server.js`, Node + ws) fa solo da tramite: stanze con codice di 4 lettere, seme, ordine dei comandi; non
  conosce le regole. Va ospitato fuori da GitHub Pages (serve `wss://`); l'indirizzo si dà con `?server=wss://...`
  nel browser, `server=...` da riga di comando o `rete/server` in `user://opzioni.cfg`.
  Server pubblico: `wss://big-katan-bang-stanze.onrender.com` (Render, piano gratuito, `render.yaml`; dorme dopo
  15 minuti senza giocatori e si risveglia in circa un minuto). È il predefinito (`TableNet.DEFAULT_URL`).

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
  `Hud.ask_start` lo accende chi vuole la scelta: oggi nessuno (Gioca apre il tavolo), quindi test e catture non si fermano.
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
  Fuori dal tavolo i rivali agiscono da soli a ogni passo (`GalaxySim.bots_enabled`, vero) e il giocatore dà direttive e
  navi dalla scheda della mappa.
- Eventi a schermo: `world/effects/hazard_fx.gd` (`HazardFx`, creato da `world/solar_system.gd`) ascolta i segnali
  dei pericoli e mostra asteroide e cometa in arrivo, lampo e onda dell'impatto, corpo deviato, brillamento, supernova
  vicina, campo magnetico che cede, bolla dello scudo, cometa del giocatore. Poche mesh e shader `shaders/fx_*.gdshader`
  senza texture (niente GPUParticles: su WebGL2 costano e non hanno scie); suoni `assets/audio/fx_*.mp3`.
- Menu principale: `ui/main_menu/main_menu.gd` (`MainMenu`, a pagine: casa, nuova partita, come si gioca, opzioni) ha
  preso il posto della schermata iniziale (`Hud._intro`; `open_intro`/`close_intro` restano). Chiede con i segnali
  `play_requested`, `resume_requested`, `watch_requested`, `reset_requested`; Hud esegue. Sfondo
  `ui/main_menu/menu_background.gd` (`MenuBackground`): galassia di cubetti, ogni tocco è un Big Bang (solo grafica).
  Volume salvato in `user://opzioni.cfg`. "Con gli amici, online" apre la sala d'attesa.
  "Nuova partita" apre il gioco da tavolo (`Hud._start_match`), "Universo condiviso" mostra la galassia da guardare.
  `tests/menu_shot.tscn -- cartella` fa le catture.
- Gioco da tavolo sul pianeta (deciso il 19 dic 2026: è IL gioco; la partita a Epoche, le carte e la vecchia plancia
  galattica sono state tolte dal progetto il 19 dic 2026). Meccaniche da gioco di coloni con dadi, ma nome, termini e grafica nostri. `systems/table_board.gd`
  (`TableBoard`: 19 caselle, 54 angoli, 72 lati, 9 approdi; terreni Selva, Prateria, Bassopiano, Calanchi, Vette,
  Desolazione; risorse Biomassa, Fibre, Nutrienti, Argilla, Metalli), `systems/table_game.gd` (`TableGame`: tiro iniziale di ogni giocatore per decidere chi comincia, fondazioni
  a serpente, dadi, 7 con scarto e Razziatore, sentieri, avamposti, città, carte Guardiano/Scoperta/Due sentieri/
  Abbondanza/Monopolio, scambi con riserva, approdi e rivali, sentiero più lungo, guardia più grande, 10 punti; ogni
  azione passa da `command()` e va in `record`: stesso seme + stesso registro = stessa partita, `replay`),
  `systems/table_bot.gd` (`TableBot.next_command`, `accepts`, `play_out`), `ui/table/table_view.gd` (`TableView`: tutto
  disegnato in `_draw`, pulsanti come rettangoli in `_hits`). Sotto la plancia `shaders/table_board.gdshader` (un ColorRect dietro, `show_behind_parent`): spazio, atmosfera, mare con onde e i 19 terreni dal rumore; riceve la griglia 5x5 dei terreni (`grid`) e la casella del Razziatore. Hud lo apre da "Nuova partita" (`_start_match`) e ferma
  l'universo dietro (velocità 0 finché il tavolo è aperto). `systems/hex_grid.gd` (`HexGrid`) è solo la geometria
  delle caselle (distanza, vicini, centro, vertici). `tests/table_report.gd -- 40 1` (partite tra bot), `tests/table_shot.tscn -- cartella seme`.
  Online: `ui/table/table_net.gd` (`TableNet`, WebSocket) crea o raggiunge una stanza; `TableView.start_online` gioca
  in rete (ogni comando va al server e si applica quando torna; i posti vuoti sono bot mossi da chi guida la stanza;
  se cade il collegamento si continua contro i bot). Sala d'attesa nel menu (pagine `friends` e `room`).
  `tests/net_test.gd -- server=ws://localhost:8787` (con `node server/server.js` avviato) gioca una partita tra due
  giocatori collegati e confronta le due copie.
  Sistema solare: dopo il tiro iniziale chi ha vinto sceglie tra tre sistemi (`TableGame.Phase.SYSTEM`, verbo
  `system`); `systems/table_system.gd` (`TableSystem`) li ricava dal seme: quattro biomi (Nebulosa Viva, Cintura di
  Fornace, Anello dei Relitti, Vuoto Criogenico) che decidono caselle per risorsa, approdi e numeri tolti; costi e
  regole non cambiano. La plancia nasce alla scelta (`TableBoard.make(seed, mix, approdi, numeri tolti)`).
  Invito: «Invita un amico» in stanza dà il link `…?stanza=ABCD` (`MainMenu.invite_link`, `_check_invite`); chi lo apre
  trova il codice già scritto. A inizio partita `TableView._draw_bang` mostra il Big Bang (2,6 s); il badge accanto al
  titolo dice la scala (ORIGIN prima della scelta del sistema, poi SYS). Pannelli e carte: `_open_panel`, `_draw_cards`.
  Colori: sei in `TableView.PALETTE`, scelti in sala d'attesa (il server blocca i doppioni).
  Documento di riferimento del proprietario: "Catan Spaziale Mobile" (biomi, eventi sul 7, pedine, HUD in vetro,
  scale cosmiche per le espansioni). Gioco tra amici, non in vendita.
  Arte (dal 19 dic 2026 il proprietario vuole arte vera, non forme disegnate a tratti): `assets/table/` contiene logo,
  sfondo del menu (`keyart.webp`), pedine chiare da tingere (`outpost.png`, `city.png`), nave del Razziatore e sei
  pianeti (`planet0..5.png`, uno per terreno), generati con Ludo. Caselle: stile «Pianeti» predefinito
  (`TableView.tile_style = 1`, lo shader disegna solo la cornice, `style` = 2), «Terreni» resta in Opzioni
  (`grafica/caselle2`). Invito nel browser: riquadro HTML con pulsanti veri (`MainMenu.INVITE_JS`).
  Da fare, in ordine: plancia e aspetto dal pianeta vero, Big Bang e scelta di sistema e pianeta, stanze online,
  espansioni una alla volta secondo il tipo di pianeta.
  Stile definitivo (dal 19 dic 2026, documento «Catan Spaziale Mobile» da 13 pagine): Retro-Futuristic / NASA-punk, HUD
  «concept 05» con i dadi in basso; nome a schermo «BIG Katan BENG!»; il Sentiero si chiama Rotta. `assets/table/`:
  `tile0..5.webp` (settori illustrati, ritagliati a esagono in `_draw_board`), `res0..4.png` (contenitori delle risorse,
  `draw_res`), `token.png`, `die.png`, `block.png`, `port.png`, `route.png`, `cardframe.png` (tre fette), `metal.webp`
  (lastre di `_glass`), `splash.png` (avvio «Rokolam's Lab») e `icon.png`. Accento unico ambra (`LAMP`, `AMBER`).
  Montaggio della mappa dopo la scelta del sistema (`BUILD_SECS`, un tocco lo salta, i bot aspettano). Suoni
  `assets/audio/tb_*.mp3` (Ludo), musica `tb_music` in partita e `tb_menu` nel menu. Eventi cosmici sul 7 (facoltativi,
  verbo `events` prima del primo tiro; `TableGame.EVENT_NAMES`, `last_event`, `closed_harbor`, `banned_hex`,
  `trail_cost`, `raider_allowed`). Fine partita: `points_detail`, `roll_counts`, «Stesso seme». Chat della stanza
  (solo online): messaggi `chat` del server, fuori dal registro; `TableNet.send_chat`, `TableView.receive_chat`.
  Menu (dal 19 dic 2026, modello del proprietario): parete di metallo, `MenuScreen` (schermo con `MenuBackground.framed`:
  sistema solare animato, ogni tocco un Big Bang con le forme buffe), pulsanti `MenuPlate` (targa, figurina, spia),
  pagina «Configurazione partita». Regole a scelta prima del primo tiro, tutte nel registro: `goal` (punti per vincere,
  5..20, `TableGame.goal`), `events`, `expansion`. Da soli vengono da `TableView.match_points/match_events/
  match_expansion` (salvati in `partita/*` di opzioni.cfg); online le sceglie chi guida la stanza (messaggio `options`
  del server, arrivano nello `start`). Render non si aggiorna sempre da solo: dopo aver cambiato `server/` serve
  «Manual Deploy» dal pannello di Render.
  Espansione 1 «Navigatori» (regole in `systems/`, `test_table_navigatori`, `table_report.gd -- 60 1 navigatori`):
  plancia a 37 caselle con il Vuoto (`TableBoard.sea`, `island`, terreni `GOLD` = Giacimento e `VOID`), Navette
  (`build_ship`, `ship`, `move_ship`, `edge_ship`, `COST_SHIP`), Corsaro (`pirate`, `pirate_hex`), Giacimenti
  (`gold_due`, verbo `gold`), +2 punti per il primo avamposto su ogni Frammento (`island_bonus`). In `TableView`:
  `need()` dà anche `ship`, `move`, `gold`; lo shader della plancia con l'espansione disegna solo lo spazio.
  `tests/table_shot.tscn -- cartella seme 1 1` gioca con l'espansione.
  Espansione 2 «Città e Cavalieri» (`systems/table_knights.gd` = `TableKnights`, regole e tabelle statiche che
  prendono la partita; `systems/table_knights_bot.gd`; `test_table_cavalieri`; `table_report.gd -- 60 1 cavalieri`):
  Merci (indici di carta 5..7 dopo le cinque risorse), Sviluppi in tre rami (Scienza, Commercio, Difesa), Metropoli,
  Sentinelle (arruola, promuovi, attiva, sposta o scaccia, caccia il Razziatore), Mura, tre dadi (`red_die`,
  `event_die`), Flotta in sette passi (`fleet`, `last_attack`), 54 carte progresso al posto delle carte di gioco,
  meta 13. Le scelte fuori turno stanno in `TableGame.pending` (si guarda prima della fase; il verbo è il tipo).
  Niente eventi cosmici con questa espansione. In `TableView`: `need()` dà `p_<tipo>` per le scelte in sospeso,
  `card` mentre si gioca una carta progresso (`_card`, `_card_next`, `_card_advance`), i modi `knight`, `promote`,
  `activate`, `kmove`, `chase`, `wall`; pannelli `improve`, `troops`, `progress`; `_draw_knights`, `_draw_fleet`.
  Le espansioni si escludono (un solo valore `expansion`). `tests/table_shot.tscn -- cartella seme 1 2` la gioca;
  `tests/net_test.gd -- server=... [navigatori|cavalieri]` la prova in rete (il server accetta 60 messaggi al
  secondo per collegamento: la prova resta sotto; un comando senza risposta per 10 s non ferma più la partita).
  Espansione 3 «Pirati ed Esploratori» (`systems/table_explorers.gd` = `TableExplorers`, statiche che prendono la
  partita; `systems/table_explorers_bot.gd`; `test_table_esploratori`; `table_report.gd -- 60 1 esploratori
  [missioni0..3]`): plancia a 37 caselle con la terra di casa a ovest, il Vuoto e due regioni di Settori inesplorati
  (`TableBoard.hidden`, `shown_terrain()`: chi disegna non legge mai `nature`; terreni `UNKNOWN`, `LAIR`, `COLONY`,
  `PLASMA`; `council_hex`, `perk`). Niente città, carte, Razziatore, sentiero più lungo. Spazioporto
  (`vertex_level` 2, verbo `spaceport`), Navette con indice stabile in `xship_owner/edge/moves/cargo` (non in
  `edge_ship`; più Navette sullo stesso lato; verbi `build_ship`, `sail` un passo alla volta con `tribute`),
  carichi Pioniere, Equipaggio, Plasma, Spezia (`settler`, `crew`, `land`, `load`, `deliver`, `unload_crew`,
  `trade_crew`), scoperta dei settori (`reveal_serial`, `last_reveal`), Crediti (`credits`, `credit_buy`; 1 a chi
  non riceve niente), Corsaro sul 7 (`pirate`, tributo, `fight`, `last_fight`), tre missioni Covi, Plasma, Spezie
  (`missions` 0..3, `mission_points`, `encomio()`), meta 17. `TableExplorers.ship_actions(g, p, nave)` dice tutto
  quello che una Navetta può fare. In `TableView`: modi `port` e `xship`; a turno aperto un tocco sul lato sceglie
  la Navetta (`_ship_sel`, `tap_sea`), un tocco su un lato verde la muove (`_sail_queue`, un passo per volta anche
  in rete), il dock diventa quello della Navetta (`_draw_explorer_dock`, `ship_do`); pannelli `credits` e
  `missions`; `_draw_sector`, `_draw_ships`. `tests/tap_test.gd` prova questi tocchi senza schermo;
  `tests/table_shot.tscn -- cartella seme 1 3` la gioca; `tests/net_test.gd -- server=... esploratori` in rete.
- Partita da 5-6 giocatori (solo gioco base, `TableGame.big()`, `TableBoard.make_big`: 30 caselle, 11 approdi; dopo
  ogni turno la costruzione straordinaria `Phase.EXTRA`, verbo `pass`, dock `_draw_extra_dock`). Da soli si sceglie in
  «Configurazione partita» (`TableView.match_seats`, `partita/giocatori`); online il server dà fino a 6 posti.
  Meta: `match_points` 0 = classica della variante (10, 10, 13, 17; `MainMenu.CLASSIC`).
  Plancia: si sposta sempre col dito, si ingrandisce con due dita, rotella o lente (`_zoom`, `_pan`, `_area`); i tocchi
  valgono quando il dito si alza senza trascinare (`_tap_at`).
  Rete: con il server vecchio (senza `options`) `TableNet.legacy` manda regole e chat come comandi (`net_rules`,
  `net_chat`). Il server nuovo: nomi doppi, comandi puliti, `lobby` (rivincita «Alla stanza»), `notice`, ping.
  Prove: `tests/monkey_test.gd -- <espansione> <semi> [giocatori] [ricca]` (tocchi a caso, blocchi, replay);
  `tests/net_test.gd -- server=... tocchi` gioca in rete dai tocchi (Razziatore, vittima, scambi, chat).
- Plancia: i voxel sono stati provati e tolti il 19 dic 2026 (il proprietario prepara asset cel-shaded per le
  tessere). Le caselle si disegnano in 2D con `_tile_art` (oggi `tile0..5.webp`); `_point`/`_unpoint`/`_hex_ring`
  sono i soli punti dove passa il piano della plancia. Agganci degli asset: `vertex_anchor`, `edge_anchor`,
  `PIECE_WIDTH`, `PIECE_PIVOT`, `ROUTE_THICK`, `ROUTE_GAP`. Il 19 dic 2026 sono stati tolti keyart, metal, cardframe,
  logo, die, block, res0..4, token: al loro posto segnaposto disegnati (`_draw_block`, tasselli con l'iniziale) in
  attesa del nuovo HUD. `SCHEDA_GIOCO.md` è la scheda del gioco per il proprietario.
  Pipeline degli asset cel-shaded (dal 19 dic 2026): `scripts/blender/setup_scene.py` costruisce in Blender la scena
  (idempotente, `--background`; lato di esagono = 1.0, collezione `Base_Ref`, materiale `Toon_SpacePunk` con Shader to
  RGB, contorni Solidify a normali invertite; modelli chiari da tingere con le misure della Sezione 8 e Action in NLA:
  `build`, `connect`, `idle`, `enter`/`idle_warp`/`exit`); `scripts/blender/render_sprites.py` li renderizza con EEVEE e
  camera ortografica in fogli `assets/table/sprites/*.png` più `manifest.json` (fotogrammi, larghezza in lati, pivot).
  `ui/table/sprite_set.gd` (`SpriteSet`) li disegna sugli agganci in base al tempo trascorso: solo grafica; se manca un
  foglio si torna alle immagini di prima. Il `.blend` non va nel repo (`assets/blender/`, `.gdignore`).
  `tests/asset_check.gd` controlla manifest, misure, Action, pivot e rotte senza buchi (anche in CI).
  Dalla stessa scena escono anche i pezzi dell'HUD (`die` con Action `faces`/`roll`, `token`, `block`, `res0..4`),
  disegnati in un riquadro con `SpriteSet.draw_fit` al posto dei segnaposto di `draw_res`, `_draw_block`, gettoni e dadi.
  Comandi: `blender --background --factory-startup --python scripts/blender/setup_scene.py -- --save
  assets/blender/pieces.blend`, poi `blender --background --factory-startup assets/blender/pieces.blend --python
  scripts/blender/render_sprites.py -- --out assets/table/sprites [--only city,route]`. Chat anche nella sala d'attesa (`MainMenu._room_chat`).
- Razziatore in pausa: `RaiderAISystem.enabled = false` (i test lo accendono). Non riaccenderlo senza decisione.

## GodotPrompter

Prima di costruire un sistema Godot nuovo (non per lavorare dentro un sistema che il progetto ha già) si controlla se
esiste una skill `godot-prompter:*` adatta e la si apre; vale anche per i subagenti. Prima di scrivere codice si dice
quale schema si è scelto, quale si è scartato e perché. Indice delle skill:
`~/.claude/plugins/cache/skillsmith/godot-prompter/<versione>/skills/using-godot-prompter/references/skill-index.md`.
Le skill `gamedev:*` restano la regola fissa del progetto: GodotPrompter si aggiunge, non le sostituisce.
