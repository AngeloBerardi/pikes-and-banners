# Gli uomini

Questi script costruiscono le persone del gioco: i corpi, i vestiti, le armature e i capelli
(`assets/models/men.res`) e i loro movimenti (`assets/models/moves.res`). Il gioco non ne ha bisogno per
girare: servono solo a rifare quei due file.

## Da dove vengono
- **Corpo**: la figura di base e le sue varianti di [MakeHuman](https://github.com/makehumancommunity/makehuman) (materiali CC0, pubblico dominio).
- **Movimenti**: le animazioni di [Mesh2Motion](https://github.com/Mesh2Motion/mesh2motion-app) (materiali CC0, pubblico dominio).
- Tutto il resto (vestiti, armature, elmi, capelli, barbe, mantelli) è ricavato dal corpo da `parts.py`; le armi e gli scudi sono in `scripts/battle/gear.gd`.

## Rifarli
```sh
export MEN_SRC=~/men-src && mkdir -p $MEN_SRC && cd $MEN_SRC
git clone --depth 1 https://github.com/makehumancommunity/makehuman
git clone --depth 1 https://github.com/Mesh2Motion/mesh2motion-app
# le animazioni sono compresse: si aprono con Node (@gltf-transform/core, /extensions, /functions, meshoptimizer)
node decode.mjs mesh2motion-app/static/assets/human clips
# servono anche: python3 con numpy, scipy e bpy; gcc
cd <repository>
# 1. le parti
python3 tools/men/make_men.py parts /tmp/men.bin       # due minuti
godot --headless --path . --script res://tools/pack_models.gd -- /tmp/men.bin res://assets/models/men.res
# 2. la sagoma vera dei soldati vestiti e armati (da rifare se cambiano parti, armi, scudi o chi porta che cosa)
godot --headless --path . --script res://tools/men/check/export_figures.gd -- /tmp/figures
python3 tools/men/envelope.py /tmp/figures             # scrive tools/men/envelope.npz
# 3. i movimenti, tenuti fuori da quelle sagome
MEN_CACHE=/tmp/mc python3 tools/men/make_men.py moves /tmp/moves.bin     # una decina di minuti con due processori
godot --headless --path . --script res://tools/men/pack_moves.gd -- /tmp/moves.bin res://assets/models/moves.res
```
L'ordine conta: i movimenti si calcolano sulle sagome, le sagome sulle parti. Con `MEN_CACHE` (una cartella che
esiste già) ogni modo di essere armato resta da parte: `make_men.py moves /tmp/moves.bin lancer,rider` rifà solo quelli.

## Che cosa fa ogni file
| File | Che cosa fa |
|---|---|
| `body.py` | la figura di base: uomo o donna, in metri, i pugni chiusi, i pesi sulle ossa (`BONES`: 22 del corpo, arma, scudo, e quelle di gonna, mantello e fodero) |
| `rig.py` | porta un'animazione sulle nostre ossa |
| `moves.py` | i modi di essere armato (`SETS`) e le azioni (`SLOTS`): taglia, mescola e corregge le animazioni, con le mani portate sull'arma. Un movimento nuovo si aggiunge qui |
| `parts.py` | pelle, vestiti, armature, elmi, capelli: ritagli del corpo gonfiati, lisciati e orlati |
| `mesh.py`, `vis.c` | tagliare, lisciare, sfoltire, ombre nelle pieghe |
| `make_men.py` | la tabella delle parti con i triangoli di ogni livello (vicino, medio, lontano, ritratti) e la scrittura dei due file |
| `skel.py`, `glb.py` | lettura delle animazioni |
| `layers.py` | gli strati: per ogni punto di ogni parte, quali altre parti lo coprono (`RANK`, `COVERS`). In gioco `Men.tuck` toglie quello che resta sotto. **Una parte nuova va aggiunta qui** |
| `envelope.py`, `envelope.npz` | la sagoma misurata dei soldati veri, per ogni modo di essere armati: tronco, braccia, gambe, gonna, mantello, fodero, arma, scudo; e il cavallo (di cui `clear.py` usa solo la faccia esterna) |
| `clear.py` | tiene ogni cosa fuori dalle altre in ogni fotogramma: braccia, arma e scudo fuori dal corpo, dalle vesti, dal cavallo e dal terreno; le mani sull'asta; gonna, mantello e fodero sulle gambe; chi cade o siede poggia davvero a terra (`laid`), con l'arma accanto (`sprawl`, `beside` in `moves.py`) |
| `anatomy.py` | che cosa può fare un corpo: il gomito a cerniera, l'avambraccio che gira la mano, il polso, la spalla. `clear.py` lo usa per ogni braccio (`posture`: dove va il gomito e come sta il pugno, lungo tutto il movimento) |
| `check/` | la misura: `export_figures.gd` veste tutti i soldati ai tre livelli, `solid.py` guarda **ogni fotogramma di ogni movimento** e dice quale oggetto passa dentro quale altro, dove si vede; `clash.py` (con `clash.c`) disegna una posa da quattro lati e conta i centimetri, cuciture comprese |

## Controllare
```sh
godot --headless --path . --script res://tools/men/check/export_figures.gd -- /tmp/figures
python3 tools/men/check/solid.py /tmp/figures --step 2 --top 60               # oggetto contro oggetto, tutti i movimenti (cinque minuti)
python3 tools/men/check/solid.py /tmp/figures --level 0 --sets lancer         # solo i lancieri, con le figure viste da vicino
MEN_CACHE=/tmp/mc python3 tools/men/check/joints.py [sword,pike] [--slot=run]    # articolazioni oltre i loro limiti, per modo e movimento
python3 tools/men/check/clash.py /tmp/figures --frames 2                      # tutti, da vicino
python3 tools/men/check/clash.py /tmp/figures --kinds sword --top 20          # uno solo, le coppie peggiori
python3 tools/men/check/clash.py /tmp/figures --show /tmp/a.png sword actA 6  # vedere un fotogramma
```
Un numero che resta non è per forza un difetto: conta anche le cuciture naturali (collo, spalle, cintura) e una stoffa
che poggia su una gamba. Per giudicare si guarda: `--units=DIR --only=round:sword,cav` (vedi `CLAUDE.md`) fotografa un
soldato da sei lati in sedici momenti.
