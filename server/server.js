// Server delle stanze del gioco da tavolo. Fa solo da tramite: tiene le stanze, decide il seme e l'ordine
// dei comandi, e li rimanda a tutti. Le regole le applica ogni dispositivo, uguali per tutti.
const http = require('http');
const { WebSocketServer } = require('ws');

const PORT = process.env.PORT || 8787;
// Posti a tavola: almeno 4 (i vuoti li gioca un bot), fino a 6 persone (solo gioco base).
const SEATS = 4;
const MAX_SEATS = 6;
const COLORS = 6;
const BOT_NAMES = ['Vael', 'Orin', 'Sita', 'Nemi', 'Kaan', 'Mira'];
const LETTERS = 'ABCDEFGHJKLMNPQRSTUVWXYZ';
const rooms = new Map();

function send(ws, message) {
  if (ws && ws.readyState === 1) ws.send(JSON.stringify(message));
}

function newCode() {
  for (;;) {
    let code = '';
    for (let i = 0; i < 4; i++) code += LETTERS[Math.floor(Math.random() * LETTERS.length)];
    if (!rooms.has(code)) return code;
  }
}

function cleanName(name) {
  const text = String(name || '').replace(/[^\p{L}\p{N} _-]/gu, '').trim().slice(0, 12);
  return text || 'Giocatore';
}

// Due persone con lo stesso nome nella stessa stanza: la seconda diventa «Nome 2».
function uniqueName(room, name) {
  const taken = room ? room.members.map((m) => m.name) : [];
  if (!taken.includes(name)) return name;
  for (let n = 2; ; n++) {
    const other = name.slice(0, 10) + ' ' + n;
    if (!taken.includes(other)) return other;
  }
}

// Un comando della partita porta solo numeri, testi brevi, sì/no e liste di questi: niente oggetti annidati.
function cleanCmd(cmd) {
  if (typeof cmd !== 'object' || cmd === null || Array.isArray(cmd)) return null;
  const out = {};
  const keys = Object.keys(cmd);
  if (keys.length > 16) return null;
  for (const key of keys) {
    const value = cmd[key];
    const plain = (v) => typeof v === 'number' ? Number.isFinite(v) : (typeof v === 'boolean' || (typeof v === 'string' && v.length <= 120));
    if (plain(value)) out[key] = value;
    else if (Array.isArray(value) && value.length <= 16 && value.every((v) => typeof v === 'number' && Number.isFinite(v))) out[key] = value;
    else return null;
  }
  return typeof out.verb === 'string' ? out : null;
}

// Chi comanda la stanza: in sala d'attesa il primo entrato, in partita il posto più basso con una persona.
function hostOf(room) {
  if (!room.playing) return room.members[0] || null;
  return room.seats.find((member) => member) || null;
}

// Il primo colore che nessuno nella stanza ha già.
function freeColor(room, taken) {
  for (let c = 0; c < COLORS; c++) if (!taken.includes(c)) return c;
  return 0;
}

function tellRoom(room) {
  const host = hostOf(room);
  room.members.forEach((member, index) => {
    send(member.ws, { t: 'room', code: room.code, players: room.members.map((m) => m.name), colors: room.members.map((m) => m.color), you: index, options: room.options,
      host: member === host, playing: room.playing });
  });
}

function startGame(room) {
  room.playing = true;
  room.seats = [];
  const names = [];
  const count = Math.min(MAX_SEATS, Math.max(SEATS, room.members.length));
  const colors = room.members.slice(0, count).map((m) => m.color);
  // In 5 o 6 si gioca solo il gioco base.
  const options = count > SEATS ? { ...room.options, expansion: 0 } : room.options;
  for (let seat = 0; seat < count; seat++) {
    const member = room.members[seat] || null;
    room.seats.push(member);
    names.push(member ? member.name : BOT_NAMES[seat - room.members.length] || 'Bot');
    if (member) member.seat = seat;
    else colors.push(freeColor(room, colors));
  }
  const seed = 1 + Math.floor(Math.random() * 2000000000);
  const bots = room.seats.map((member) => !member);
  room.members.forEach((member) => {
    send(member.ws, { t: 'start', seed, names, colors, seat: member.seat, bots, host: member === hostOf(room), options });
  });
}

function leave(member) {
  const room = member.room;
  if (!room) return;
  member.room = null;
  room.members = room.members.filter((m) => m !== member);
  if (room.members.length === 0) {
    rooms.delete(room.code);
    return;
  }
  if (room.playing && member.seat >= 0 && room.seats[member.seat] === member) {
    // Il suo posto lo gioca un bot, guidato da chi comanda la stanza.
    room.seats[member.seat] = null;
    const host = hostOf(room);
    room.members.forEach((m) => send(m.ws, { t: 'left', seat: member.seat, host: m === host }));
  }
  tellRoom(room);
}

function onMessage(member, message) {
  const room = member.room;
  switch (message.t) {
    case 'create': {
      if (room) leave(member);
      member.name = cleanName(message.name);
      const created = { code: newCode(), members: [member], seats: [], playing: false, options: { points: 0, events: false, expansion: 0 } };
      rooms.set(created.code, created);
      member.room = created;
      member.seat = -1;
      member.color = 0;
      tellRoom(created);
      break;
    }
    case 'join': {
      if (room) leave(member);
      const target = rooms.get(String(message.code || '').toUpperCase().trim());
      if (!target) return send(member.ws, { t: 'error', text: 'Stanza non trovata. Controlla il codice.' });
      if (target.playing) return send(member.ws, { t: 'error', text: 'La partita è già cominciata.' });
      if (target.members.length >= MAX_SEATS) return send(member.ws, { t: 'error', text: 'La stanza è piena.' });
      member.name = uniqueName(target, cleanName(message.name));
      member.room = target;
      member.seat = -1;
      member.color = freeColor(target, target.members.map((m) => m.color));
      target.members.push(member);
      tellRoom(target);
      break;
    }
    case 'color': {
      // Un colore già preso da un altro resta suo.
      const wanted = Number(message.color);
      if (!room || room.playing || !Number.isInteger(wanted) || wanted < 0 || wanted >= COLORS) return;
      if (room.members.some((m) => m !== member && m.color === wanted)) return;
      member.color = wanted;
      tellRoom(room);
      break;
    }
    case 'options': {
      // Le regole della partita le sceglie chi ha creato la stanza, prima di cominciare.
      if (!room || room.playing || hostOf(room) !== member) return;
      const points = Number(message.points);
      const expansion = Number(message.expansion);
      const chosen = Number.isInteger(expansion) && expansion >= 0 && expansion <= 3 ? expansion : 0;
      // Con Città e Cavalieri e con Pirati ed Esploratori gli eventi cosmici sul 7 non ci sono.
      room.options = { points: Number.isInteger(points) && (points === 0 || (points >= 5 && points <= 20)) ? points : 0,
        events: message.events === true && chosen < 2, expansion: chosen };
      tellRoom(room);
      break;
    }
    case 'start':
      // Un doppio tocco su «Inizia» non deve far partire due partite.
      if (room && !room.playing && hostOf(room) === member) startGame(room);
      break;
    case 'lobby':
      // Finita la partita, chi guida riporta tutti nella sala d'attesa per la rivincita.
      if (room && room.playing && hostOf(room) === member) {
        room.playing = false;
        room.seats = [];
        room.members.forEach((m) => { m.seat = -1; });
        tellRoom(room);
      }
      break;
    case 'cmd': {
      const cmd = cleanCmd(message.cmd);
      if (!room || !room.playing || !cmd) return;
      const seat = Number(cmd.p);
      if (!Number.isInteger(seat) || seat < 0 || seat >= room.seats.length) return;
      // Ognuno comanda il suo posto; i posti dei bot li comanda solo chi guida la stanza.
      const owner = room.seats[seat];
      if (owner ? owner !== member : hostOf(room) !== member) return;
      room.members.forEach((m) => send(m.ws, { t: 'cmd', cmd }));
      break;
    }
    case 'chat': {
      // La chat della stanza: passa a tutti, non entra nel registro della partita.
      const text = String(message.text || '').replace(/[\u0000-\u001f]/g, ' ').trim().slice(0, 120);
      if (!room || !text) return;
      room.members.forEach((m) => send(m.ws, { t: 'chat', name: member.name, color: member.color, text }));
      break;
    }
    case 'leave':
      leave(member);
      break;
  }
}

const server = http.createServer((request, response) => {
  response.writeHead(200, { 'Content-Type': 'text/plain; charset=utf-8' });
  response.end('Stanze aperte: ' + rooms.size + '\n');
});
const sockets = new WebSocketServer({ server, maxPayload: 4096 });

sockets.on('connection', (ws) => {
  const member = { ws, name: 'Giocatore', room: null, seat: -1, color: 0, count: 0, since: Date.now(), alive: true };
  ws.on('pong', () => { member.alive = true; });
  ws.on('message', (data) => {
    member.alive = true;
    // Un limite semplice: al massimo 60 messaggi al secondo per collegamento.
    const now = Date.now();
    if (now - member.since > 1000) { member.since = now; member.count = 0; }
    if (++member.count > 60) {
      if (member.count === 61) send(ws, { t: 'notice', text: 'Troppi messaggi in un secondo: l\'ultima mossa non è arrivata.' });
      return;
    }
    let message;
    try { message = JSON.parse(data.toString()); } catch (error) { return; }
    if (message && typeof message === 'object') onMessage(member, message);
  });
  ws.on('close', () => leave(member));
  ws.on('error', () => leave(member));
});

// Un telefono che si spegne senza chiudere il collegamento: dopo 30 secondi senza risposta si lascia la stanza.
setInterval(() => {
  sockets.clients.forEach((ws) => {
    if (ws.isDead) return ws.terminate();
    ws.isDead = true;
    ws.ping();
  });
}, 30000);
sockets.on('connection', (ws) => {
  ws.on('pong', () => { ws.isDead = false; });
  ws.on('message', () => { ws.isDead = false; });
});

server.listen(PORT, () => console.log('Stanze in ascolto sulla porta ' + PORT));
