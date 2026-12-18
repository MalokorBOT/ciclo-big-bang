# Il Ciclo del Big Bang

Simulazione cosmologica in Godot 4.7.2 (GDScript tipizzato), renderer Compatibility su PC e Web.
Godot: `Z:\Claude\tools\godot\Godot_v4.7.2-stable_win64.exe` (console: `..._console.exe`).

For any game-development task, load the `router` skill first and follow the skill it points to.

## Regole

- Procedere per task piccoli di M1; chiedere conferma prima di iniziare il task successivo.
- `systems/` contiene solo matematica (niente nodi grafici): la simulazione deve girare in headless e con seme fisso.
- Dichiarare prima dati (`Resource`), segnali, parametri shader e dati salvati dell'AI, poi collegare i moduli.
- Shader scritti per il renderer Compatibility (WebGL2). Niente thread nella build Web.
- Ogni task si chiude dopo la prova sulla build Web da iPhone.
- Asset definitivi (Blender, Tripo, Ludo) solo dopo la chiusura di M1.
- Multiplayer fuori scope finché non viene deciso esplicitamente.
