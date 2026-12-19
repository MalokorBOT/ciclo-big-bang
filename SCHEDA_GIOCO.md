# BIG Katan BENG! — scheda del gioco (versione 0.49.0, 19 dicembre 2026)

Gioco da tavolo di coloni con i dadi, ambientato nello spazio, da giocare tra amici. Nomi, testi e grafica sono nostri.
Si gioca nel browser: https://malokorbot.github.io/ciclo-big-bang/ (dopo ogni aggiornamento ricaricare la pagina).

## 1. Come si gioca

- **Da soli:** «Nuova partita» → «Configurazione partita», contro 3, 4 o 5 bot.
- **Online:** «Con gli amici, online». Si crea una stanza e si manda il codice di 4 lettere o il link «Invita un amico»
  (chi lo apre trova il codice già scritto). I posti vuoti li giocano i bot. Se cade il collegamento si continua contro i bot.
- **Server delle stanze:** `wss://big-katan-bang-stanze.onrender.com` (Render, piano gratuito). Dorme dopo 15 minuti
  senza giocatori: la prima connessione può metterci circa un minuto.
- **Sala d'attesa:** lista dei giocatori, scelta del colore (sei colori; chi entra prende il primo libero in ordine, un
  colore preso non si può rubare), chat, regole decise da chi guida la stanza.

## 2. Inizio partita

1. Animazione del Big Bang.
2. Ognuno tira i dadi per decidere chi comincia.
3. Chi vince sceglie tra tre sistemi solari, presi dai quattro biomi: Nebulosa Viva, Cintura di Fornace, Anello dei
   Relitti, Vuoto Criogenico. Il sistema decide quante caselle ha ogni risorsa, gli approdi e i numeri tolti; costi e
   regole non cambiano.
4. La mappa si monta (un tocco salta l'animazione) e parte la fondazione a serpente: due avamposti e due rotte a testa.

## 3. Regole base

| Cosa | Nel gioco |
|---|---|
| Risorse | Biomassa, Fibre, Nutrienti, Argilla, Metalli |
| Terreni | Selva, Prateria, Bassopiano, Calanchi, Vette, Desolazione |
| Costruzioni | Rotta, Avamposto, Città, Carta |
| Il 7 | chi ha più di 7 carte ne scarta metà, si sposta il Razziatore, si ruba una carta a chi tocca la casella |
| Carte | Guardiano, Scoperta, Due sentieri, Abbondanza, Monopolio, punti vittoria |
| Scambi | con la riserva 4:1, con gli approdi 3:1 e 2:1, con gli altri giocatori (proposta e risposta) |
| Premi | Rotta più lunga, Guardia più grande (2 punti ciascuno) |
| Vittoria | 10 punti, oppure la meta scelta da 5 a 20 |

## 4. Opzioni prima della partita

- **Meta in punti:** classica della variante o da 5 a 20.
- **Eventi cosmici sul 7:** un evento casuale ogni volta che esce il 7 (solo gioco base, facoltativi).
- **Giocatori:** 4, 5 o 6. Con 5-6 la plancia è più grande (30 caselle, 11 approdi), dopo ogni turno c'è la costruzione
  straordinaria e non si usano espansioni.
- **Espansione:** una sola alla volta, solo con 4 giocatori.

Online le opzioni le sceglie chi guida la stanza e arrivano a tutti all'avvio.

## 5. Le tre espansioni

| Espansione | Cosa aggiunge | Meta |
|---|---|---|
| 1. Navigatori | il Vuoto tra i frammenti di pianeta, Navette, Corsaro, Giacimenti, +2 punti per il primo avamposto su ogni nuovo frammento | 13 |
| 2. Città e Cavalieri | Merci, Sviluppi in tre rami (Scienza, Commercio, Difesa), Metropoli, Sentinelle, Mura, tre dadi, la Flotta che attacca, 54 carte progresso | 13 |
| 3. Pirati ed Esploratori | settori da scoprire, Spazioporti, Navette con carichi (pionieri, equipaggio, plasma, spezie), Crediti, Corsaro, missioni Covi, Plasma e Spezie | 17 |

## 6. Durante la partita

- La mappa si sposta col dito e si ingrandisce con due dita, la rotella o la lente.
- Un tocco vale quando il dito si alza senza aver trascinato.
- Chat in partita e nella sala d'attesa. Su iPhone si scrive con la finestra del browser.
- Musica e suoni; registro delle mosse; pannello «?» con l'aiuto della variante giocata.
- Fine partita: punteggio dettagliato e dadi usciti, poi «Stesso seme» o «Rivincita». Online chi guida porta tutti
  «Alla stanza» per la rivincita.

## 7. Cose da sapere

- **Salvataggi:** le partite non si salvano. Se chiudi la pagina la partita è persa. Il gioco ricorda solo le opzioni
  (volume, nome, regole, numero di giocatori).
- **Rete:** passano solo le mosse, mai lo stato. Tutti i telefoni calcolano la stessa partita dallo stesso seme; i test lo
  verificano a ogni modifica. Il server fa solo da tramite e non conosce le regole.
- **Server:** dopo ogni modifica a `server/` va premuto «Manual Deploy» nel pannello di Render.
- **Nome:** «Katan» è vicino a un marchio registrato. Va bene tra amici, non per venderlo.
- **Universo condiviso:** dietro il tavolo c'è ancora la galassia simulata da guardare, raggiungibile dal menu.
- **Voxel:** provati e tolti il 19 dicembre. Le caselle sono illustrazioni 2D, in attesa degli asset cel-shaded.

## 8. Agganci per gli asset

Tutte le misure sono in lati di esagono, quindi restano uguali quando la mappa si sposta o si ingrandisce.

| Cosa | Dove poggia | Misura |
|---|---|---|
| Avamposto | sull'angolo | largo 0,8 lati |
| Città / Spazioporto | sull'angolo | largo 1,08 lati |
| Metropoli | sull'angolo | larga 1,3 lati |
| Rotta | dal centro del lato, girata lungo il lato | lunga il lato meno il 17% per parte, spessa 0,3 lati |

- Il punto dell'immagine della pedina che cade sull'angolo sta a metà larghezza e a 2/3 dell'altezza: lì va disegnata
  la base dell'edificio. Se gli asset hanno un'altra base si cambia un solo numero (`PIECE_PIVOT`).
- Le estremità delle rotte finiscono sotto le pedine degli angoli: niente buchi. Una prova automatica lo controlla.
- Le pedine sono immagini chiare che il gioco tinge del colore del giocatore: vanno fatte in grigio chiaro o bianco.

## 9. Pulizia per il nuovo HUD (fatta, v0.50.0)

Tolti, con forme semplici al loro posto finché non arrivano i file nuovi: sfondo del menu (`keyart.webp`),
lastre di metallo (`metal.webp`), cornice delle carte (`cardframe.png`), logo (`logo.png`), dadi (`die.png`), blocchi
(`block.png`), contenitori delle risorse (`res0..4.png`), gettone dei numeri (`token.png`).

Restano: illustrazioni delle caselle (`tile*.webp`), pedine, Navette, Razziatore, splash «Rokolam's Lab», suoni e musiche.

## 10. Cosa è provato e cosa no

| Provato | Come |
|---|---|
| Regole di base ed espansioni | 693 test automatici |
| Tocchi sullo schermo | 4339 prove senza schermo |
| Partite intere | partite a tocchi casuali su ogni variante, anche con 5 e 6 giocatori |
| Online | due copie del gioco collegate al server pubblico: Razziatore, furti, scambi tra persone, chat, partita identica sui due dispositivi |

Da provare a mano: due iPhone veri in partita online e l'audio.
