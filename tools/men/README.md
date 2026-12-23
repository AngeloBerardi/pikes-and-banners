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
python3 tools/men/make_men.py parts /tmp/men.bin       # un minuto
python3 tools/men/make_men.py moves /tmp/moves.bin     # pochi secondi
godot --headless --path . --script res://tools/pack_models.gd -- /tmp/men.bin res://assets/models/men.res
godot --headless --path . --script res://tools/men/pack_moves.gd -- /tmp/moves.bin res://assets/models/moves.res
```

## Che cosa fa ogni file
| File | Che cosa fa |
|---|---|
| `body.py` | la figura di base: uomo o donna, in metri, i pugni chiusi, i pesi sulle 22 ossa |
| `rig.py` | porta un'animazione sulle nostre ossa |
| `moves.py` | i modi di essere armato (`SETS`) e le azioni (`SLOTS`): taglia, mescola e corregge le animazioni, con le mani portate sull'arma. Un movimento nuovo si aggiunge qui |
| `parts.py` | pelle, vestiti, armature, elmi, capelli: ritagli del corpo gonfiati, lisciati e orlati |
| `mesh.py`, `vis.c` | tagliare, lisciare, sfoltire, ombre nelle pieghe |
| `make_men.py` | la tabella delle parti con i triangoli di ogni livello (vicino, medio, lontano, ritratti) e la scrittura dei due file |
| `skel.py`, `glb.py` | lettura delle animazioni |
