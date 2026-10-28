# Build des programmes Falcon / TT (.PRG) avec vasm (atari-port-kit)
# build/ : le programme principal et les donnees generees (data/) ; build/tests/ : variantes de
# test, prototypes, outils. Tous copies dans emu/hd/ (disque C: de Hatari, a plat : les
# programmes y lisent leurs .DAT).
VASM   := tools/bin/vasmm68k_mot
VFLAGS := -m68030 -Ftos -nosym -quiet -I src -I build/data
PY     := tools/venv/bin/python

# Programme principal (a remplacer par le jeu) et variantes de test (build/tests/)
JEU   := DEMO
TESTS := DEMOT BANCMEM RASTEST PROTO8 PROTO16 PROTO816 PROTO8B PROTO16B PROT816B PROT16R PROT16RB PROT16S PROT16SB ECHT ECHT16 ECHB VOLT VOLO IAT VOL VOLA VOLAC VOLAS VOLAU VOLMO VOLEJ VOLAN VOLBR VOLB VOLD BORDT VOLB8 VOLBD VOLP VOLAP VOLBP DSPT VOLG VOLAG VOLBG RELVOLG VOLRG

all: build/$(JEU).PRG $(TESTS:%=build/tests/%.PRG)

build/%.PRG:
	@mkdir -p $(@D) emu/hd
	$(VASM) $(VFLAGS) $(OPTS) -o $@ $<
	cp $@ emu/hd/

# Une variante = le meme source avec d'autres options (-D...) : OPTS propre a la cible
DEMO_DEPS := src/demo.s src/falcon.i src/ikbd.i src/lzb.i build/data/demo.i
build/DEMO.PRG: $(DEMO_DEPS)
build/tests/DEMOT.PRG: OPTS := -DAUTOTEST=1
build/tests/DEMOT.PRG: $(DEMO_DEPS)

# Donnees : generees par Python (constantes partagees dans build/data/*.i), compressees par
# build/lzb, ecrites dans emu/hd/*.DAT
build/data/demo.i: tools-py/make_demo.py build/lzb
	$(PY) tools-py/make_demo.py

# Compresseur des .DAT (tools-c/lzb.c ; decompression : src/lzb.i)
build/lzb: tools-c/lzb.c
	@mkdir -p build
	cc -O2 -Wall -o $@ $<

# Prototype du moteur du vol (docs/prototype.md) : 8 bits + c2p, ou true color 16 bits ; B = mesure.
# Donnees tirees de la copie GOG (orig/gog) : build/data/proto.bin, inclus (jamais diffuse).
ECH_SRC := src/echelle.i src/echelle_agr.i src/echelle_dec.i src/echelle_droit.i
PROTO_DEPS := src/proto.s src/falcon.i src/ikbd.i build/data/proto.i build/data/c2p8.i
build/tests/PROTO8.PRG: OPTS := -DMOTEUR=8 $(PROTO_OPTS)
build/tests/PROTO16.PRG: OPTS := -DMOTEUR=16 $(PROTO_OPTS)
build/tests/PROTO816.PRG: OPTS := -DMOTEUR=816 $(PROTO_OPTS)
build/tests/PROTO8B.PRG: OPTS := -DMOTEUR=8 -DBENCH=1
build/tests/PROT816B.PRG: OPTS := -DMOTEUR=816 -DBENCH=1
build/tests/PROTO16B.PRG: OPTS := -DMOTEUR=16 -DBENCH=1
build/tests/PROT16R.PRG: OPTS := -DMOTEUR=16 -DROT=1 $(PROTO_OPTS)
build/tests/PROT16RB.PRG: OPTS := -DMOTEUR=16 -DROT=1 -DBENCH=1
build/tests/PROT16S.PRG: OPTS := -DMOTEUR=16 -DROT=1 -DSALE=1 $(PROTO_OPTS)
build/tests/PROT16SB.PRG: OPTS := -DMOTEUR=16 -DROT=1 -DSALE=1 -DBENCH=1
build/tests/PROTO8.PRG build/tests/PROTO16.PRG build/tests/PROTO816.PRG build/tests/PROTO8B.PRG build/tests/PROTO16B.PRG build/tests/PROT816B.PRG build/tests/PROT16R.PRG build/tests/PROT16RB.PRG build/tests/PROT16S.PRG build/tests/PROT16SB.PRG: $(PROTO_DEPS) $(ECH_SRC)
	@mkdir -p $(@D) emu/hd
	$(VASM) $(VFLAGS) $(OPTS) -o $@ $<
	cp $@ emu/hd/
build/data/proto.i: tools-py/make_proto.py tools-py/wc/images.py tools-py/wc/conteneur.py tools-py/wc/test_echelle.py
	$(PY) tools-py/make_proto.py build/data

# Test de src/echelle.i contre le modele Python (scripts/echelle_test.sh) : cas tires de la copie
# GOG (build/data/echt.bin, jamais diffuse) ; ECHT16 : sortie 16 bits ; ECHB : mesure.
ECHT_DEPS := src/echt.s $(ECH_SRC) src/falcon.i build/data/echt.bin
build/tests/ECHT.PRG: $(ECHT_DEPS)
build/tests/ECHT16.PRG: OPTS := -DECH_BPP=2
build/tests/ECHT16.PRG: $(ECHT_DEPS)
build/tests/ECHB.PRG: OPTS := -DECH_BPP=2 -DBENCH=1
build/tests/ECHB.PRG: $(ECHT_DEPS)
build/data/echt.bin:
	$(PY) tools-py/wc/test_echelle.py cas $(ECHT_N) $(ECHT_GRAINE)

# Test de src/vol.i (logique du vol, 68030) contre le modele Python (scripts/vol68_test.sh) : cas
# et tables tires du WC.EXE de la copie GOG (build/data/volt.bin, jamais diffuse).
build/tests/VOLT.PRG: src/volt.s src/vol.i src/falcon.i build/data/volt.bin
build/data/volt.bin:
	$(PY) tools-py/wc/test_vol68.py cas 500 1
# Etude du DSP en coprocesseur (scripts/geom_test.sh, docs/dsp_geometrie.md) : geom.a56 contre le
# modele et vol.i (temps de chacun)
build/tests/DSPT.PRG: src/dspt.s src/vol.i src/falcon.i build/data/volt.bin build/data/dspt.bin \
	build/data/geom.dsp build/data/chargeur.boot
build/data/dspt.bin:
	$(PY) tools-py/wc/test_geom.py cas 3000 1
# Programmes DSP56001 (a56) -> binaire de Dsp_ExecProg + constantes (build/data/<nom>_dsp.i) ;
# image .boot pour Dsp_ExecBoot (programme en P sous 512 mots, ou chargeur.a56)
build/data/%.dsp: src/%.a56 tools-py/dsp.py
	@mkdir -p build/data
	$(PY) tools-py/dsp.py $< $@
build/data/%.boot: build/data/%.dsp	# (ecrite par dsp.py avec le .dsp)
	@test -f $@
# Fonctions d'un objet sur des etats de parties reelles (scripts/vol68_objet.sh)
build/tests/VOLO.PRG: src/volo.s src/vol.i src/falcon.i build/data/volo.bin
build/data/volo.bin:
	$(PY) tools-py/wc/test_objet68.py etats 6
	$(PY) tools-py/wc/test_objet68.py cas 1
# IA et combats sur des etats de parties reelles (scripts/ia68_test.sh)
build/tests/IAT.PRG: OPTS := $(IAT_OPTS)
build/tests/IAT.PRG: src/iat.s src/vol.i src/ia.i src/combat.i src/boucle.i src/mission.i src/asteroides.i src/falcon.i \
	build/data/iat.bin build/data/mission.bin
build/data/mission.bin: tools-py/wc/make_mission.py tools-py/wc/etat68.py tools-py/wc/mission.py tools-py/wc/briefing.py
	$(PY) tools-py/wc/make_mission.py
# Boucle du vol (25 pas/s, commandes, rendu minimal) depuis un etat capture (VOL_ETAT : numero) ;
# VOLA : commandes simulees (captures)
VOL_DEPS := src/voljeu.s src/vol.i src/ia.i src/combat.i src/boucle.i src/mission.i src/asteroides.i src/entrees.i \
	src/ikbd.i src/falcon.i build/data/vol_etat.bin build/data/mission.bin $(ECH_SRC) src/pilotes.i \
	src/texte.i src/cockpit.i src/instruments.i src/depart.i src/carte.i src/briefing.i src/autopilote.i src/mort.i src/ejection.i src/appontage.i src/debriefing.i src/fin_mission.i src/funerailles.i src/afficher.i build/data/images.bin \
	build/data/c2p8.i
build/tests/VOL.PRG: $(VOL_DEPS)
build/tests/VOLA.PRG: OPTS := -DAUTOTEST=1
build/tests/VOLA.PRG: $(VOL_DEPS)
# VOLAC : premiere mission de la campagne (Enyo 1), commandes simulees
build/tests/VOLAC.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1
build/tests/VOLAC.PRG: $(VOL_DEPS)
# VOLAS : la meme, joueur place au point suivant au tour 350 : champ d'asteroides
build/tests/VOLAS.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1 -DCHAMP=1
build/tests/VOLAS.PRG: $(VOL_DEPS)
# VOLAU : la meme, touche A (pilote automatique) au tour 30
build/tests/VOLAU.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1 -DAUTOPILOTE=1
build/tests/VOLAU.PRG: $(VOL_DEPS)
# VOLMO : la meme, joueur mort au tour 200 (AE = 4 force) : cinematique de la mort (mort.i)
build/tests/VOLMO.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1 -DMORT=200
build/tests/VOLMO.PRG: $(VOL_DEPS)
# VOLEJ : la meme, ejection au tour 200 (AE = 2 force) : ejection, pilote perdu ou recupere (ejection.i)
build/tests/VOLEJ.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1 -DEJECTION=200
build/tests/VOLEJ.PRG: $(VOL_DEPS)
# VOLAN : la meme, au tour 200 joueur place devant le porte-avions : appontage (appontage.i)
build/tests/VOLAN.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1 -DAPPONTAGE=200
build/tests/VOLAN.PRG: $(VOL_DEPS)
# VOLBR : la meme, avec le briefing (commandes simulees)
build/tests/VOLBR.PRG: OPTS := -DAUTOTEST=1 -DCAMPAGNE=1 -DBRIEFING=1
build/tests/VOLBR.PRG: $(VOL_DEPS)
build/tests/VOLB.PRG: OPTS := -DBENCH=1
build/tests/VOLB.PRG: $(VOL_DEPS)
build/tests/VOLD.PRG: OPTS := -DAUTOTEST=1 -DDIAG=1
build/tests/VOLB8.PRG: OPTS := -DBENCH=1 -DECRAN8=1
build/tests/VOLBD.PRG: OPTS := -DBENCH=1 -DDIAG=1
build/tests/VOLBD.PRG: $(VOL_DEPS) src/diag.i src/diag_code.i
build/tests/VOLB8.PRG: $(VOL_DEPS)
build/tests/VOLD.PRG: $(VOL_DEPS) src/diag.i src/diag_code.i
# projection sur le DSP (-DDSP_GEOM, docs/dsp_geometrie.md)
GEOM_DEPS := $(VOL_DEPS) build/data/geom.dsp build/data/chargeur.boot build/data/geom_tab.bin
build/tests/VOLG.PRG: OPTS := -DDSP_GEOM=1
build/tests/VOLG.PRG: $(GEOM_DEPS)
build/tests/VOLAG.PRG: OPTS := -DAUTOTEST=1 -DDSP_GEOM=1
build/tests/VOLAG.PRG: $(GEOM_DEPS)
build/tests/VOLBG.PRG: OPTS := -DBENCH=1 -DDSP_GEOM=1
build/tests/VOLBG.PRG: $(GEOM_DEPS)
build/tests/RELVOLG.PRG: src/outils/relance.s
build/tests/VOLRG.PRG: OPTS := -DAUTOTEST=1 -DDSP_GEOM=1 -DSANS_ATTENTE=1
build/tests/VOLRG.PRG: $(GEOM_DEPS)
build/data/geom_tab.bin: tools-py/wc/test_geom.py
	$(PY) tools-py/wc/test_geom.py tables
# variante Performance : score du TrainSim hors de la vue (-DSCORE_ECRAN)
build/tests/VOLP.PRG: OPTS := -DSCORE_ECRAN=1
build/tests/VOLP.PRG: $(VOL_DEPS)
build/tests/VOLAP.PRG: OPTS := -DAUTOTEST=1 -DSCORE_ECRAN=1
build/tests/VOLAP.PRG: $(VOL_DEPS)
build/tests/VOLBP.PRG: OPTS := -DBENCH=1 -DSCORE_ECRAN=1
build/tests/VOLBP.PRG: $(VOL_DEPS)
# BORDT : couleur du bord en true color sur vrai Falcon (test V5)
build/tests/BORDT.PRG: src/bordt.s src/falcon.i
build/data/images.bin: tools-py/wc/make_images.py tools-py/wc/etat68.py
	$(PY) tools-py/wc/make_images.py
build/data/vol_etat.bin: tools-py/wc/make_vol.py tools-py/wc/etat68.py tools-py/wc/etat_depart.py
	$(PY) tools-py/wc/make_vol.py $(VOL_ETAT)
build/data/iat.bin: | build/data/etats_combat.npz
	$(PY) tools-py/wc/test_ia68.py cas 1
	cp build/data/iat_lots/LOT0.BIN $@
build/data/etats_combat.npz:
	$(PY) tools-py/wc/capture_combat.py 8 1000

# Outils de test sur vraie machine (docs/tests-materiel.md, sections M et R)
build/data/c2p8.i: tools-py/c2p_gen.py
	@mkdir -p build/data
	$(PY) tools-py/c2p_gen.py $@
build/tests/BANCMEM.PRG: src/outils/bancmem.s src/falcon.i build/data/c2p8.i
build/tests/RASTEST.PRG: src/outils/rastest.s src/falcon.i

# Programmes DSP56001 (a56) -> binaire pour Dsp_ExecProg + constantes (build/data/<nom>_dsp.i)
build/data/%.dsp: src/%.a56 tools-py/dsp.py
	@mkdir -p build/data
	$(PY) tools-py/dsp.py $< $@

clean:
	rm -rf build emu/hd/*.PRG emu/hd/*.DAT

.PHONY: all clean
