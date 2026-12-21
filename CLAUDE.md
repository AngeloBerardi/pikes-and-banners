# Pikes & Banners

(Ex «Crossroads Chronicles»; il repository è `pikes-and-banners`. L'id del pacchetto Android, `io.github.angeloberardi.crossroads`, resta quello vecchio di proposito: così l'APK nuovo aggiorna l'app già installata invece di affiancarla.) Gioco **Godot 4.5** (GDScript, renderer Compatibility) per Android e per browser (GitHub Pages), nato dalla «Compagnia di ventura» della Taverna dei Giochi. Compagnie di ventura, battaglie a plotoni in stile grande strategia, un mondo di regni che cambiano. Telefono in orizzontale (1280×720 di base).

## Comandi
| Comando | Cosa fa |
|---|---|
| `godot --headless --path . --import` | prima volta dopo il clone (registra le `class_name`) |
| `godot --headless --path . --script res://tests/test_runner.gd` | test dei motori (battaglia, IA, scala): **prima di ogni commit** |
| `godot --headless --path . -- --smoke` | passa per ogni schermata; deve stampare `smoke: done` senza `SCRIPT ERROR` |
| `godot --headless --path . -- --playtest [=battle\|campaign] [--runs=N] [--seed=S]` | **prova rapida senza grafica** (`scripts/tools/playtest.gd`): un giocatore finto gioca battaglie vere dalla schermata di battaglia (schieramento, ordini, abilità, capitano) e un pezzo di campagna (città, luoghi, libri, giorni di marcia, scontri) a molte volte la velocità; stampa durata, ordini, perdite, colle, momenti. Circa 15 s per quattro battaglie. Non tocca il salvataggio (`Game.no_save`). Da usare al posto degli scatti per provare il ritmo e la giocabilità |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --shots=/tmp/shots` | screenshot di menu, schieramento, battaglia, mappa, città (solo a fine lavoro); stampa triangoli e chiamate di disegno |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --beauty=/tmp/b [--only=menu,battle,map,extra,census,split]` | scatti rapidi e mirati delle scene 3D (ore, meteo, assedio) e conto dei triangoli (`scripts/tools/beauty.gd`); `--quality=0..2` sceglie il livello da misurare |
| `... -- --beauty=/tmp/z --only=zoom` (o `zoom,places`, `costs`, `pace`) | la mappa a ogni distanza (colonne, campo, città, villaggio, monti), cosa pesa ogni parte, il passo del tempo (anche headless). Con il rendering software servono molti minuti: lanciarlo in sottofondo |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --ui=/tmp/ui [--only=menu,town,albero,clan,talenti,…] [--lang=en]` | solo i menu, in pochi secondi (`scripts/tools/look_ui.gd`); con `--resolution 1600x720` il formato largo dei telefoni |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --portraits=/tmp/p` | foglio di tutti i ritratti 3D (`scripts/tools/look_portraits.gd`) |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --units=/tmp/units` | primi piani di soldati, cavalli e alberi (`scripts/tools/look_units.gd`) |
| `xvfb-run godot --path . --rendering-driver opengl3 -- --world=/tmp/w [--only=near,high,lands,sea,atlas,porto] [--seed=11]` | la mappa vicina e lontana, le altre terre, la nave in mare, l'atlante e il globo, il porto (`scripts/tools/look_world.gd`); ogni scatto col rendering software vuole circa due minuti: in sottofondo |
| `... -- --portraits=/tmp/p --only=troops`, `--units=/tmp/u --only=troops` | solo le truppe delle culture: tre fogli di ritratti, primi piani per cultura |
| `... -- --units=/tmp/u --only=men` (o `men:knight,cav`), `--only=beasts` | figure da vicino in ogni gesto (fermo, marcia, colpo, guardia, esulta, caduto) e tutti gli animali: meno di un minuto |
| `... -- --beauty=/tmp/b --only=melee` | la mischia vista da vicino |
| `... -- --hud=DIR`, `--siege=DIR`, `--duel=DIR`, `--lessons=DIR` | scatti dei comandi di battaglia, degli assedi, del duello, delle lezioni (`scripts/tools/look_*.gd`) |
| `... -- --lang=de` (con qualunque strumento) | lo stesso nella lingua scelta |
| `godot --headless --path . -- --smoke --audit=/tmp/audit.txt` | scritte a schermo che non passano da `L.t()`, e in `audit.txt.keys` le chiavi senza traduzione (`scripts/tools/pseudo_audit.gd`) |
Il nome e le immagini del marchio (titolo, emblema, icona, sfondo di caricamento) sono in `assets/art/brand/`, costruiti da `tools/make_brand.py` a partire dagli originali in `docs/brand/`; `Brand` (`scripts/ui/brand.gd`) li mostra.
La versione web si esporta col preset «Web» (`godot --headless --path . --export-release "Web" build/web/index.html`; servono i template web di Godot 4.5.1) e la pubblica `.github/workflows/pages.yml` a ogni unione in `main`; i thread del browser richiedono una pagina «cross-origin isolated»: lo fa il service worker dell'export (la prima visita ricarica la pagina una volta). Da browser il mouse emula il tocco (`emulate_touch_from_mouse`).
L'APK lo compila GitHub Actions (`.github/workflows/build.yml`, immagine `barichello/godot-ci`) e lo pubblica nella release `android` a ogni unione in `main`.

## Dove si mette mano
| Compito | File |
|---|---|
| Numeri delle truppe, regni, culture | `scripts/core/data.gd` (`DB`, statico: usabile nei test) |
| Battaglia (regole) | `scripts/sim/battle_sim.gd` (`BattleSim`), `regiment.gd`, `battle_terrain.gd`, IA `ai_general.gd` (otto dottrine, quattro gradi) |
| Comandi di battaglia sul telefono (tasti, barra degli ordini, capitano) | `scripts/battle/touch_key.gd`, `command_bar.gd`, `captain_pad.gd` |
| Assedi: regole di campo e campagna; resa e pagina d'assedio | `scripts/sim/assedi.gd` (`Assedi`), mura e macchine in `battle_sim.gd`; `scripts/battle/siege_view.gd`, `scripts/world/siege_page.gd` |
| Duello (regole, resa, comandi) | `scripts/sim/duel_sim.gd` (`DuelSim`), `scripts/battle/duel_screen.gd`, `fighter_rig.gd`, `duel_rose.gd` |
| Forma del mondo: pianeta a cilindro (est e ovest si ricongiungono, i poli sono ghiacci), continenti e grandi isole, climi (`Mappa.biome`), regni, strade; tutto dal seme, mai salvato | `scripts/sim/mappa.gd` (`Mappa`) |
| Mare: porti, passaggio a pagamento e nave propria, rotte (anche dietro il mondo), tempeste, pirati, viveri di bordo, carte e terre viste (`c.voyage`, `c.ship`, `c.seen`) | `scripts/sim/mare.gd` (`Mare`, statico) |
| Eserciti del mondo, fortuna del capitano, ambizioni | `scripts/sim/schiere.gd`, `sorte.gd`, `ambizioni.gd` |
| Il capitano creato dal giocatore | `scripts/core/aspetto.gd` (`Aspetto`), `scripts/battle/hero_figure.gd`, `scripts/ui/look_editor.gd`, `coat.gd` |
| Alberi (quercia, castagno, abete, cipresso, pino domestico, ulivo, betulla, pioppo, salice, da frutto), vigne, grano, canne, fiori, erba, sassi | `scripts/battle/flora.gd` (`Flora`; per i climi anche larice, palma, cactus, acacia, baobab, bambù, giungla, sterpaglia, latifoglia) + `shaders/foliage.gdshader` (vento, tinta per istanza, ombra nella chioma) |
| Animali selvatici dei climi (cervi, cinghiali, lupi, capre, alci, orsi, renne, foche, cavalli selvatici, bisonti, cammelli, avvoltoi, gazzelle, elefanti, leoni, pappagalli, scimmie, tigri): forme, mandrie per clima, andatura | `scripts/battle/fauna.gd` (`Fauna`) + `shaders/fauna.gdshader`, `fauna_ink.gdshader`, `fauna_move.gdshaderinc` |
| Persone e animali a forme arrotondate (volti, capelli e barbe variabili, elmi torniti, cavalli, contadini, pecore, mucche) | `scripts/battle/figures.gd` (`Figures`); colori per uomo in `shaders/soldier.gdshader` |
| Mesh morbide (superfici lofted, snodi per l'animazione) e cavallo modellato | `scripts/battle/sculpt.gd` (`Sculpt`), `model_pack.gd`; il cavallo si rifà con `tools/make_horse.py` (modulo `bpy`) e `tools/pack_models.gd` → `assets/models/horse.res`; andature in `shaders/soldier_anim.gdshaderinc` |
| **Di che cosa è fatta una figura**: piastra che specchia il cielo, anelli della maglia, pieghe della stoffa, venature, pelo, strisce. `Sculpt` scrive il materiale nell'alfa del colore (passi di 4/255 sotto 1, o sotto 0,5 per i colori definitivi del capitano); lo sceglie dal colore, oppure lo impone `st.mat` | `scripts/battle/sculpt.gd` (`matter`, `_made`), `shaders/matter.gdshaderinc` (soldati, ritratti, duello, animali) |
| Animazioni di chi combatte: `INSTANCE_CUSTOM.b` = stile del colpo (0 affondo, 1 fendente, 2 colpo dall'alto, 3 tiro e ricarica) + avanzamento 0..1; `.a` = parte + 2 scelto + 4 in guardia o + 8 esulta; `.g` da 0 a -1 = cade. `UV.y` tra 0 e 0,5 = stoffa che sventola | `shaders/soldier_anim.gdshaderinc`, `BattleView.blow_style`, `BattleView._fall` |
| Bestie scolpite (18, comprese le cavalcature esotiche): sagome in `tools/make_beasts.py` (modulo `bpy`), impacchettate con `tools/pack_models.gd` → `assets/models/beasts.res`; pelli saldate, colori punto per punto, tre livelli, passo con ginocchia. UV negativo = perno dell'arto | `scripts/battle/beasts.gd` (`Beasts.put`), `beast_anim` in `soldier_anim.gdshaderinc`, passeggio e pascolo in `fauna_move.gdshaderinc` |
| Case con travature, abbaini, balconi, tende, lanterne, edera, mattoni a vista e finestre accese la sera; `Arch.spare` (qualità Leggera) le lascia spoglie | `scripts/battle/arch.gd`, `shaders/building.gdshader` |
| Polvere, fumo, scintille e zolle dipinte; frecce che restano piantate; farfalle | `shaders/puff.gdshader`, `BattleView.burst/stuck`, `shaders/butterfly.gdshader` in `meadow.gd` |
| Mappa da vicino: colonne in marcia, soste e accampamenti; erba, cespugli e sassi; strade | `scripts/world/columns.gd` (`WorldColumns`), `world_grass.gd` (`WorldGrass`), `shaders/road.gdshader`. Un'unità di mappa è circa 3 m, gli uomini sono disegnati a 0,31 |
| Tempo che segue lo zoom (da passo d'uomo a pieno) | `world_screen.gd` (`pace`, `_simulate` a passi fissi). La vista disegna le compagnie in `where(p)`, tra un passo e l'altro, non in `p["x"]` |
| Edifici (pareti, tetti, torri, cupole, merli; i dettagli li disegna lo shader) | `scripts/battle/arch.gd` (`Arch`) + `shaders/building.gdshader` (conci, coppi, finestre, legno, mattoni, paglia) |
| Luoghi della mappa (città, rocche, villaggi, abbazie, locande, rovine, covi, compagnie in marcia), vicino e lontano; disposizione dei campi uguale allo shader (`Places.field_at`) | `scripts/world/places.gd` (`Places`) |
| Suolo, mappa, acqua | `shaders/ground.gdshader` (campo), `shaders/land.gdshader` (campagna: campi, roccia, neve), `shaders/water.gdshader` (mare con fondali, fiumi), rumore in `shaders/noise.gdshaderinc` |
| Battaglia (resa e comandi) | `scripts/battle/battle_view.gd` (MultiMesh, bandiere, frecce), `battle_screen.gd` (camera, gesti, HUD), `mesh_kit.gd` (modelli a blocchi), `shaders/` |
| Campagna (regole) | `scripts/sim/campaign.gd` (`Campaign`: mappa, città, signori, condotte, capitano e livelli, difficoltà, assedi, salvataggio JSON) |
| Cronache (tutto il resto del mondo) | `scripts/sim/cronache.gd` (`Cronache`, statico: stagioni e meteo, viveri, merci, bottega del capitano, compagni, villaggi/monasteri/locande/rovine, tornei, feudi, diplomazia, eventi di strada) |
| Mondo vivo | `scripts/sim/mondo.gd` (`Mondo`, statico: signori con carattere e dialoghi, carovane e contadini, prigionieri, promozioni, incarichi, botteghe, marescialli, regni che cadono) |
| Signoria | `scripts/sim/regno.gd` (`Regno`, statico: feudi con edifici/tasse/lealtà/governatore, signoria tua, clan e squadre, carovane tue, feste e matrimonio, taglie, razzie, covi) |
| Eroe (mestieri derivati, tratti, ruoli; `practice` dà esperienza; `Eroe.fx` e `Eroe.sk` sono l'unico punto da cui le regole leggono il capitano) | `scripts/sim/eroe.gd` (`Eroe`, statico) |
| Albero unico dei talenti (sei rami, sei righe, bivi che si escludono; ogni effetto ha la sua frase in `FX_TEXT`) | `scripts/sim/capitano.gd` (`Capitano`, statico) |
| Truppe delle sette culture (nord, steppa, monti, deserto, savana, foresta, isole; 7 unità ciascuna, più 15 truppe di gloria dei regni): numeri, reclutatori, descrizioni | `scripts/core/data.gd` (`DB.UNITS`, `DB.CULTURES`, `DB.RECRUITS`, `DB.UNIQUE`, `DB.UNIT_ABOUT`), alberi in `Truppe.TREE` |
| Modelli 3D delle truppe nuove: elmi, armi, scudi, cavalcature (cavallo, cammello, elefante con torre, bufalo) | `scripts/battle/troop_specs.gd` (`TroopSpecs.SPECS`, dati) e `troop_models.gd` (`TroopModels`, disegno); `Figures.soldier` li usa per gli id sconosciuti. Colori: evitare i rapporti della pelle (g/r 0,74-0,84 e b/r 0,55-0,66) in `soldier_colors.gdshaderinc` |
| Uomini della compagnia: pile per tipo, tetto di uomini, albero a cinque gradi, promozioni | `scripts/sim/truppe.gd` (`Truppe`, statico); in battaglia i blocchi per tipo li fa `BattleSim.setup` |
| Armi, armature, cavalli, armaiolo, bottino, fucina | `scripts/sim/armeria.gd` (`Armeria`, statico) |
| Influenza, leggi, decisioni del consiglio, eserciti, rango del clan, conti | `scripts/sim/politica.gd` (`Politica`, statico) |
| Nobiltà: signori, clan, famiglie, prigionieri, persuasione, trattativa | `scripts/sim/nobili.gd` (`Nobili`, statico) |
| Insediamenti: notabili e reclute, favori, prosperità, edifici, villaggi, mercato a scorte, botteghe | `scripts/sim/borghi.gd` (`Borghi`, statico) |
| Strade, ponti, porti, velocità di marcia | `scripts/sim/strade.gd` (`Strade`, statico) |
| Commercio: specialità, dazi, libro dei prezzi, gilda e commesse, banco, navi, fondaci, luoghi di lavoro, contrabbando; eventi del mondo | `scripts/sim/commercio.gd` (`Commercio`), `scripts/sim/eventi.gd` (`Eventi`) |
| Mappa grande: rilievo e riquadri caricati a pezzi (WorkerThreadPool), atlante (carta e globo che ruota), colori dei regni sulla terra | `scripts/world/relief.gd`, `world_tiles.gd`, `atlas.gd`, `shaders/wash.gdshader`, `shaders/globe.gdshader`; pagine di commercio `trade_ui.gd`, libro `libro_mercante.gd` |
| Campagna (vista) | `scripts/world/world_screen.gd` (mappa, barra, menu delle città) e `scripts/world/libro.gd` (i libri del capitano) |
| Pagine del libro: albero delle truppe, talenti a costellazione, clan | `scripts/world/troop_tree.gd` (`TroopTree`), `talent_sky.gd` (`TalentSky`), `clan_page.gd` (`ClanPage`); barra in alto `scripts/ui/top_bar.gd` |
| Vista 3D di un luogo dietro i menu (città, rocca, villaggio, abbazia, locanda, rovine, covo, miniera; menu principale e preparativi) | `scripts/world/vista.gd` (`Vista`; mentre è aperta la mappa non tocca la luce, `Vista.holding`) |
| Ritratti 3D dei nostri modelli (soldati, busti di capitano, compagni e signori; tondi con `Portraits.round_of`) | `scripts/ui/portraits.gd` (`Portraits`), `shaders/portrait.gdshader`, colori degli uomini in comune `shaders/soldier_colors.gdshaderinc` |
| Schermate e stile | `scripts/ui/` (`UI` legno e ottone, animazioni `juice`/`pop_in`/`slide_in`/`pulse`; `Icons` le icone dipinte di `assets/icons/` (128 px, ritagliate da un foglio con `tools/slice_icons.py`, nomi in `tools/icon_names.txt`), con il disegno SVG scritto nel codice dove manca il file, `Glyph` le disegna; `Medal` medaglione; `Ornate` cornici in ottone, pergamene, barre; `Pager` pagine al posto dello scorrimento: nei menu non si usa `ScrollContainer`), font in `assets/fonts/` (OFL), flusso in `scripts/core/game.gd` |
| HUD della mappa | `scripts/world/hud.gd` (`Hud`: stemma e risorse, tempo, minimappa, barra, avvisi, destinazione), `day_dial.gd`, `minimap.gd`, `world_life.gd` (uccelli, fumo, marcia, nuvole); targhe dei nomi in `world_screen.gd` (`_plate`) |
| **Grafica del gioco: valle dipinta come un fondale d'animazione.** Una sola luce per tutto il 3D: ogni colore ha un tono di luce e un tono d'ombra suo (più profondo e un po' più ricco, mai grigio) con un solo scalino netto e corto in mezzo; bordo acceso sottile in controluce, ombre delle nuvole, foschia di distanza scritta in `FOG` | `shaders/air.gdshaderinc` (macro `AIR_VERTEX`/`AIR_FRAGMENT`; chi la include usa `ambient_light_disabled` e non capovolge le normali dei retro; `AIR_EDGE`/`AIR_SOFT` per materiale: il terreno ha lo scalino basso, così col sole radente le piane restano in luce) |
| Finitura dipinta (`Settings.paint`, accesa; tasto P in battaglia): un piccolo passaggio alla Kuwahara che arrotonda l'immagine in pennellate; lascia intatti i punti fitti (plotoni, stendardi) e l'inchiostro delle figure. Leggera (9 letture) su qualità bassa e media, piena (25) su alta | `shaders/grade.gdshader` (`paint`), `PixelArt.finish_material/toggle_paint`; anche dietro i menu (`Vista`) |
| Inchiostro: solo sulle figure (uomini, cavalli, animali, comparse della mappa), mai sugli edifici né sul paesaggio; largo sullo schermo più o meno uguale da vicino e da lontano (`px`), tra un terzo di `width` e `width`; i plotoni lontani non lo disegnano (`BattleView.soldier_far`) | `shaders/ink.gdshader`, `soldier_ink.gdshader`, `fauna_ink.gdshader`; `Settings.outline` (acceso) |
| Pennellate: sul prato e sulla campagna corrono giù per il pendio (in piano, di traverso al vento), lontano restano solo i toni larghi; roccia tagliata a facce piatte (rilievi, rive, sassi); monti del cielo a facce di luce e d'ombra che si aprono sotto ogni vetta; nuvole dal bordo netto, cima bianca, ombra fredda e pancia calda | `shaders/ground.gdshader`, `land.gdshader`, `grass.gdshader`, `Flora._rock`, `shaders/sky.gdshader` |
| Ore del giorno da tastiera in battaglia: T passa tra mezzogiorno, pomeriggio, ora d'oro e tramonto; col sole basso le ombre si allungano e si fanno nette (`Look.apply`, `shadow_blur`) | `battle_screen.gd` (`HOURS`, `_next_hour`), `BattleView.set_hour` |
| Ora del giorno e meteo (sole, ombra, cielo, nuvole, foschia, vento): tutto passa dai parametri globali dello shader | `scripts/battle/look.gd` (`Look.apply/environment/sun/finish`), `shaders/sky.gdshader` (nuvole, tre catene di monti, stelle), `[shader_globals]` in `project.godot`, ritocco finale `shaders/grade.gdshader` |
| Prati: fili d'erba e fiori che seguono la camera, mossi dalle raffiche, schiacciati sotto le truppe | `scripts/battle/meadow.gd` (`Meadow`), `shaders/grass.gdshader`, colori comuni a terreno ed erba in `shaders/meadow.gdshaderinc` |
| Alberi che fanno posto: spariscono sopra i plotoni, tra l'occhio e il punto guardato, intorno alla compagnia in mappa (`clears` sul materiale; globali `presence_tex`, `sight`, `focus`) | `shaders/foliage.gdshader` (chiome fatte di ciuffi di foglie rivolti alla camera), `BattleView.follow`, `world_screen.gd` |
| Texture di rumore e foglie (generate, non disegnate a mano) | `tools/make_textures.py` → `assets/art/` |
| Finitura pixel art (facoltativa, spenta: `Settings.pixel_art`) | `scripts/battle/pixel_art.gd` (`PixelArt.apply/snap/to_view/to_screen/shrink`), `shaders/pixel_post.gdshader`. Da schermo a vista 3D sempre con `PixelArt.to_view/to_screen` |
| Alberi che non si compenetrano; segnaposto d'ottone sulla compagnia in mappa | `Flora.space_out` (battaglia e `world_tiles.gd`); `world_screen.gd` |
| Testi | `scripts/core/lang.gd`: chiave = testo italiano; le altre lingue in `scripts/i18n/{en,es,fr,de,pt}.gd` (qualche voce inglese è ancora in `EN`). Ogni testo visibile passa da `L.t()`, che riconosce anche le frasi già composte dai motori (schema con `%s`/`%d`, pezzi uniti da `  ·  ` o virgole). **Un testo nuovo va aggiunto a tutte le tabelle**: il test `_tongues` lo pretende; stessi segnaposto, nello stesso ordine |
| Guida in gioco: lezioni di battaglia e di duello, giro della mappa | `scripts/ui/guide.gd` (`Guide`), `scripts/battle/lessons.gd` (`Lessons`) |
| Schermata di attesa (bussola e tappe) e immagine d'avvio; il passaggio di schermata la mostra da sé (`Game.goto`), non negli strumenti | `scripts/ui/loading.gd` (`Loading`), `tools/make_boot.gd` → `assets/art/boot.png` |
| Suoni e musica | `scripts/core/sfx.gd` (effetti); musica in `scripts/core/score.gd` (`Score`, sintesi nota per nota, resa in un thread) |
| Interfaccia di battaglia: una sola fila di carte (Tutti + reparti; doppio tocco = tutti quelli dello stesso genere), sopra una sola barra di ordini (Carica, Tieni, Formazione, Arretra, Altro + abilità e ordini d'assedio, `CommandBar` è figlia di `QuickBar`), capitano in basso a destra; nastro dei grandi momenti con rallentatore (`MomentBanner`, `_moment`, `Settings.drama`) | `scripts/battle/battle_screen.gd` (`_build_hud`, `_on_event`), `moment_banner.gd`, `quick_bar.gd`, `command_bar.gd` |
| Ritmo e colle: zone di schieramento a ~90 m, marcia svelta lontano dal nemico (`Regiment.far`, `FAR_PACE`), il colle al centro (`obj`, `obj_hold`, evento `objective`; l'IA manda un reparto a prenderlo, `AiGeneral.hill_guard`), evento `flank` | `scripts/sim/battle_sim.gd`, `ai_general.gd` |
| Comandi comodi di battaglia (barra rapida, scheda reparto, schieramenti pronti) | `scripts/battle/quick_bar.gd`, `reg_info.gd`, `deploy_panel.gd`; schieramenti in `BattleSim.preset_deploy`; schema mouse/tocco in `battle_screen.gd` (`_on_field_input`, `_key`) |

## Regole (vincolanti)
- I motori (`scripts/sim/`) sono puri: niente nodi, niente autoload tranne `DB`, niente `randf()` globale (solo il loro `rng` con seme). Stessa partenza = stessa battaglia.
- Mai nomi di marchi di giochi commerciali nei testi visibili, nel README o nei commenti pubblici; niente grafica o testi copiati. Ispirarsi sì, copiare no.
- Niente emoji: le icone sono `Glyph`. Un solo bottone d'ottone (`UI.primary`) per schermata. Bersagli di almeno 44 px.
- Costo zero: nessun servizio a pagamento.
- `Settings.max_per_side` decide quante figure per lato: oltre, ogni figura vale più uomini (`Regiment.ratio`). Mai un tetto fisso nel codice.
- Il piano a fasi è in `docs/PIANO.md` (la 0.5 in `docs/PIANO_0.5.md`); il perché delle scelte in `docs/DESIGN.md`; le funzioni prese a modello e il loro stato in `docs/FUNZIONI.md`.

## Git
Rami `feat/…`, `fix/…`, `art/…`; commit brevi in italiano all'imperativo; PR verso `main` (l'unione la fa l'utente). Un push alla volta.

## Risparmio di token
- `grep -n` e lettura a pezzi; i file grandi sono `battle_sim.gd`, `battle_screen.gd`, `world_screen.gd`, `campaign.gd`.
- Test mirati: il runner è unico e rapido (~1 min). Per provare come si gioca usare `--playtest` (secondi, senza grafica), non gli scatti. Screenshot solo a fine lavoro e solo delle schermate toccate (`--ui --only=…`, `--hud`).
- I diagnostici di battaglia (file scritto a ogni fotogramma) sono spenti: si accendono da soli dopo un crash o con `Settings.diagnostics`.
- Skill Godot in `.claude/skills/` (licenza Apache 2.0, vedi i file NOTICE lì): caricale solo se servono.
