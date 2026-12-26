# Le bestie

Lo scheletro e i movimenti del cavallo e delle altre sedici bestie. Il gioco non ha bisogno di questi script per
girare: servono solo a rifare `assets/models/horse.res`, `beasts.res` e `beast_moves.res`.

```sh
# servono python3 con numpy, scipy e bpy
python3 tools/make_horse.py /tmp/horse.bin
python3 tools/make_beasts.py /tmp/beasts.bin
python3 tools/beasts/make_moves.py /tmp/bmoves.bin              # i movimenti: pochi secondi
godot --headless --path . --script res://tools/pack_models.gd -- /tmp/horse.bin res://assets/models/horse.res
godot --headless --path . --script res://tools/pack_models.gd -- /tmp/beasts.bin res://assets/models/beasts.res
godot --headless --path . --script res://tools/men/pack_moves.gd -- /tmp/bmoves.bin res://assets/models/beast_moves.res
```

| File | Che cosa fa |
|---|---|
| `rig.py` | dove stanno le 31 ossa di ogni bestia (bacino, lombi, petto, due di collo, testa, orecchie, tre di coda, quattro per zampa, quattro di proboscide o di gualdrappa) e a quali ossa va ogni punto della pelle; sella e finimenti prendono i pesi della pelle che hanno sotto |
| `gaits.py` | `MANNERS`: il carattere di ogni bestia (falcata, durata, molleggio, testa, coda); `Beast`: passo, trotto, galoppo con gli appoggi nell'ordine giusto e lo zoccolo che resta dove poggia, e poi stare, guardarsi intorno, pascolare, colpire, sussultare, inciampare, due morti, riposare |
| `make_moves.py` | scrive tutto in una texture: una riga per bestia (le carte dei movimenti, le ossa a riposo, la lunghezza delle falcate in colonna 43), poi i fotogrammi |

Una bestia nuova: la sagoma in `make_beasts.py`, una riga in `MANNERS`, il nome in `Beasts.SETS` (stesso ordine).
Per guardarla: `--units=DIR --only=stride:nome` (vedi `CLAUDE.md`).
