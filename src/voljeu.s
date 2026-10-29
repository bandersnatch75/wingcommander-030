; voljeu.s - boucle du vol de Wing Commander sur le Falcon (VOL.PRG) : la logique 68030 (vol.i,
; ia.i, combat.i, boucle.i, au bit pres comme l'original) tourne a 25 pas par seconde sur
; horloge50 (un tour de boucle 0x6ec3 tous les deux ticks de 50 Hz, 4 au plus rattrapes), avec
; les commandes du joueur (clavier, souris : entrees.i, a la maniere du module 0xcfc). Depart :
; la tete d'une etape du TrainSim construite depuis le WC.EXE du joueur (build/data/vol_etat.bin,
; make_vol.py ; donnees de la mission : mission.bin, make_mission.py) ; adversaire choisi par les
; touches 1 a 4 dans les deux premieres secondes (1 Salthi, 2 Dralthi, 3 Krant, 4 Gratha), ou 5 :
; premiere mission de la campagne (Enyo 1 ; -DCAMPAGNE : forcee) ; puis preparation de la mission
; et lancement (TrainSim : 40 pas, "Get Ready" ; campagne : 25 pas, tube) (mission.i), un pas par
; tour.
; Affichage (par defaut) : celui de l'original, au pixel pres, en 68030 (echelle.i,
; pilotes.i, texte.i, cockpit.i, instruments.i, depart.i : vue, cockpit, textes, instruments,
; "Get Ready") dans un ecran en index comme le VGA du PC, converti en true color (afficher.i : les
; pixels changes) ; images, polices et tables tirees des fichiers du joueur (images.bin,
; make_images.py) ; flammes des reacteurs : sans effet (R4).
; -DSANS_AFFICHAGE : rendu minimal, separe de la logique : les objets projetes par le tour
; (ECRAN_X ACC4, AD44, echelle B8F6) en carres colores, le curseur de la souris, le temps du
; TrainSim (9D96), le nom de la mission (barre) pendant le lancement.
; Ecran true color 320x200 (falcon.i par defaut).
; -DBENCH=1 (VOLB) : commandes simulees, BENCH_TOURS tours d'affilee sans attendre la VBL ; temps
; moyen d'un tour (logique et dessin en index) et de la conversion, sur la console (MESURE).
;
; Commandes (celles de l'original, codes PC) : fleches / pave numerique = manche, Espace = tir,
; Entree = leurre, + / - = vitesse, Retour arriere = vitesse 0, Tab = postcombustion, souris =
; manche (bouton gauche : tir, droit : roulis), Echap = fin.
; Sortie : message (fin du vol et AE, ou branche non modelisee et son code ; nombre de tours).
; -DAUTOTEST=1 (VOLT... ) : commandes simulees (captures sans intervention), Echap au tour 400
; (-DPROFIL : sans fin, scripts/profil_vol.sh).

	ifnd	SANS_AFFICHAGE
AFFICHAGE	equ	1
	ifnd	SCORE_VUE		; TrainSim score and time on the wall above the view, only the
SCORE_ECRAN	equ	1		; changed ends redrawn (Performance way, cockpit.i) ; -DSCORE_VUE :
	endc				; in the view, as the original
ECH_BPP		equ	1		; (echelle.i : un octet par pixel, lignes de 320 octets)
ECH_LIGNE	equ	320
	ifd	ECRAN8			; (-DECRAN8 : ecran 8 bits en plans, afficher.i ; mesure : pas
VSETMODE_MODE	equ	$23		;  plus rapide, vrai 68030 84,8 ms par tour contre 81,4 en true
SCR_SIZE	equ	320*200		;  color, 68060 ~28 ms pour les deux ; 2026-10-24)
	else
ECRAN16		equ	1		; ecran true color (defaut)
	endc
	endc
	ifd	BENCH
AUTOTEST	equ	1
BENCH_TOURS	equ	300
	endc

	include	"falcon.i"
	include	"ikbd.i"
	include	"diag.i"

TOURS_MAX	equ	8		; tours rattrapes au plus par image (tous sans image sauf le
					;  dernier : aff_sauter ; 68030 : logique ~30 ms par tour)
CX		equ	160		; centre de la vue a l'ecran
CY		equ	90

main:
	cmp.w	#60,type_cpu		; (multiplication et division 64 bits du 68030 / 68040 : vol.i)
	slo	vol_rapide
	ifd	DIAG
	move.l	sp,diag_pile		; (pieges : retour de main)
	endc
	bsr	installer_ikbd
	bsr	activer_souris
	move.l	a6,ecran_avant		; deux ecrans true color
	ifd	ECRAN8
	move.l	adr_palette,a0		; palette du systeme gardee, rendue a la sortie (comme Beast,
	lea	pal_sauve,a1		; qui revient au bureau sur le vrai Falcon : registres ecrits
	move.w	#256-1,d0		; directement, jamais VsetRGB / VgetRGB)
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	endc
	ifd	ECRAN16
	move.l	adr_palette,a0		; bord de l'ecran au noir (bord_noir) ; registres du bureau
	move.l	(a0),bord_ancien	; gardes, rendus a la sortie
	tst.w	machine_tt
	bne.s	.bt
	move.w	$ffff8240.w,bord_st
.bt:	bsr	bord_noir
	endc
	ifd	DIAG
	bsr	diag_debut
	else
	ifd	AFFICHAGE
	move.l	a6,a0			; notre ecran au Videl des le debut (vrai Falcon : apres
	bsr	show_screen		; VsetScreen, il montrait encore celui du TOS ; VOLDIAG.TXT,
	bsr	vsync			; 2026-10-24), pris a la VBL suivante
	bsr	vsync
	endc
	endc
	move.l	#SCR_SIZE,d0
	move.l	vga_marge,d1
	bsr	alloc_marge_tt
	beq	.memoire
	move.l	d0,ecran_arriere
	lea	donnees,a0		; etat de depart
	lea	travail,a1
	move.w	#$10000/16-1,d0
.cp:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d0,.cp
	lea	travail,a5		; table des facteurs (vol.i, tables de l'arbre dans l'etat)
	bsr	vol_facteurs_prets
	ifd	DSP_GEOM
	tst.w	machine_tt		; projection sur le DSP (Falcon, CT60 ; pas le TT)
	bne.s	.pas_dsp
	bsr	dg_charger
	st	dsp_geom
.pas_dsp:
	endc
	move.l	#c_son,crochet_son
	ifd	AFFICHAGE
	move.l	#aff_crochet,crochet_affichage
	move.l	#aff_crochet_r,crochet_rapide
	move.l	#image_cine,crochet_image
	move.l	#attente_db,crochet_attente	; (debriefing : debriefing.i)	; (pilote automatique : autopilote.i ; mort : mort.i)
	move.l	#fondu_ecran,crochet_fondu	; (mort : mort.i)
	move.l	#images_bin,aff_images
	move.l	#ecran_idx,aff_ecran
	move.l	#vue_idx,aff_vue
	move.l	#tas_loin,aff_tas
	move.l	#carte_pc,aff_carte
	ifd	ECRAN16
	move.l	ecran_avant,aff_tc	; (recopie de la vue directement en true color : pilotes.i)
	move.l	#aff_pal565,aff_tc_pal
	endc
	else
	move.l	#c_affichage,crochet_affichage
	endc
	move.l	#ent_crochet,crochet_entree
	move.w	#CX,ent_x		; (souris au centre)
	move.w	#CY,ent_y
	move.w	#CX,ent_px
	move.w	#CY,ent_py
	ifd	CAMPAGNE
	st	campagne		; (-DCAMPAGNE : premiere mission de la campagne)
	endc
	ifnd	AUTOTEST
	ifnd	AFFICHAGE		; (with the display : the title menu, below)
	moveq	#100-1,d4		; adversaire : touches 1 a 4 (2 secondes) ; 5 : campagne
.ch:	bsr	vsync
	lea	touches+2,a0
	moveq	#5-1,d0
.ct:	tst.b	(a0,d0.w)
	bne.s	.cc
	dbra	d0,.ct
	dbra	d4,.ch
	bra.s	.cf
.cc:	cmp.w	#4,d0
	bne.s	.ca
	st	campagne
	bra.s	.cf
.ca:	lea	travail,a5
	move.w	d0,$3079(a5)
.cf:
	endc
	endc
	ifd	AFFICHAGE
	move.l	ecran_avant,a0		; marges du VGA au noir (le TOS a pu les ecrire au changement
	move.l	vga_marge,d0		; de mode)
	beq.s	.mg2
	move.l	a0,a1
	sub.l	d0,a1
	lea	SCR_SIZE(a0),a0
	lsr.l	#2,d0
.mg:	clr.l	(a1)+
	clr.l	(a0)+
	subq.l	#1,d0
	bne.s	.mg
.mg2:	lea	travail,a5		; ecran du jeu au demarrage (monde.init_ecran)
	bsr	init_affichage
	bsr	init_ecran
	ifd	DIAG
	bsr	diag_etat
	endc
	move.w	$8501(a5),si_6e29
	ifnd	AUTOTEST
	ifd	START_BARRACKS
	move.w	#1,$300c(a5)		; (test : the barracks first, a game loaded)
	bra.s	.brk
	endc
	ifd	START_MISSION
	move.w	#1,$300c(a5)		; (test : the first mission at once : briefing, flight)
	st	campagne
	bra	.tm2
	endc
	ifd	START_BAR
	move.w	#1,$300c(a5)		; (test : the bar first, the mouse on Shotglass ; series 1,
	move.b	#1,$c256(a5)		;  mission 0)
	clr.b	$c255(a5)
	bra	.bar
	endc
	bsr	title_menu		; title menu : Start Vega Campaign, or keys 1 to 4 : TrainSim
	lea	travail,a5
	tst.w	d0
	bmi	.fin2			; (Esc : quit)
	bne.s	.tm
	bsr	new_campaign		; (new campaign : the TrainSim forced, its Game Over, the name, the
	lea	travail,a5		;  high scores)
	tst.l	d0
	bne	.fin
.bar:	bsr	bar_play		; the bar : the door -> the barracks, the TrainSim -> a training
	lea	travail,a5		;  flight (its choice of enemy : not yet)
	tst.l	d0
	bmi	.fin2			; (Esc : quit)
	cmp.w	#BAR_TRAINSIM,d0
	beq.s	.tm2
.brk:	bsr	barracks_play		; the barracks : "Mission Hangar" -> the mission, "Return to the
	lea	travail,a5		;  Bar"
	cmp.l	#BR_BACK,d0
	beq.s	.bar
	cmp.l	#BR_MISSION,d0
	bne	.fin2			; (Esc, "Exit to DOS" : quit)
	st	campagne
	bra.s	.tm2
.tm:	and.w	#3,d0			; ($100 + opponent)
	move.w	d0,$3079(a5)
.tm2:	move.w	$8501(a5),si_6e29
	endc
	tst.b	campagne		; (campagne : briefing d'abord ; AUTOTEST : -DBRIEFING)
	beq.s	.nb
	ifd	AUTOTEST
	ifd	BRIEFING
	bsr	briefing_jouer
	endc
	else
	ifnd	START_MISSION		; (test : no briefing)
	bsr	briefing_jouer
	endc
	endc
.nb:
	endc
	lea	F_etape_debut,a0	; preparation de la mission, debut du lancement
	move.l	#F_3b4ee_pas,lance_pas
	move.l	#F_etape_fin,lance_fin
	move.w	#LANCEMENT_PAS,d0
	tst.b	campagne
	beq.s	.lt
	lea	mission_debut,a0	; (campagne : mission 1 d'Enyo, lancement de 25 pas)
	move.l	#F_3c0bb_pas,lance_pas
	move.l	#F_mission_fin,lance_fin
	move.w	#LANCEMENT_C,d0
.lt:	move.w	d0,lancement
	bsr	logique
	cmp.l	#-1,d0
	beq	.fin
	ifd	BENCH
	bsr	mesurer
	bra	.sortie
	endc
	bsr	fly
	bra	.fin


.fin:
	ifd	AFFICHAGE
	tst.b	campagne
	beq	.fm
	move.w	#1,aff_dac_change	; (cinematique : premiere image convertie en entier ; l'ombre
					;  de la conversion peut differer de l'ecran montre)
	cmp.l	#1,d0			; campagne, appontage (AE = 1 : 0x3f459, 0x3c22e, appontage.i)
	bne.s	.fej
	bsr	horloge50
	move.l	d0,derniere
	lea	F_appontage,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.fin2
	bsr	debriefing_cdt		; (debriefing du commandant)
	moveq	#1,d0
	bra	.fin2
.fej:	cmp.l	#2,d0			; campagne, ejection (AE = 2 : 0x3b960, ejection.i), puis le
	bne.s	.fmo			;  pilote recupere ou perdu (0x249ea : AE = 3 -> 0x3be82)
	bsr	horloge50
	move.l	d0,derniere
	lea	F_3b960,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.fin2
	bsr	.ecran
	lea	F_249ea,a0
	bsr	logique
	lea	travail,a5
	moveq	#2,d0
	cmp.w	#3,$ae(a5)
	bne	.fin2
	bsr	horloge50
	move.l	d0,derniere
	lea	F_3be82,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.fin2
	bsr	.ecran
	moveq	#3,d0
	bra	.fin2
.fmo:	cmp.l	#4,d0			; campagne, joueur mort (AE = 4) : cinematique de la mort
	bne.s	.fm			; (0x3b300, mort.i), jusqu'a l'ecran noir
	bsr	horloge50
	move.l	d0,derniere
	lea	F_3b300,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.fin2
	lea	.f3f(pc),a0		; fin de la mission (0x3f63c), funerailles du joueur (0x3a385(1))
	bsr	logique
	moveq	#1,d0
	bsr	funerailles
	cmp.l	#-1,d0
	beq	.fin2
	bsr	.ecran
	moveq	#4,d0
	bra	.fin2
.f3f:	bsr	F_3f63c
	moveq	#0,d0
	rts
.ecran:	move.l	ecran_avant,a0		; (ecran rempli, palette rendue)
	bsr	aff_convertir
	move.l	ecran_avant,a0
	bsr	show_screen
	bsr	vsync
	ifd	ECRAN8
	bsr	aff_palette_ecrire
	endc
	rts
.fm:
	endc
.fin2:	lea	msg,a0			; message de sortie
	lea	msg_nm(pc),a1
	cmp.l	#-1,d0
	beq.s	.m1
	lea	msg_ae(pc),a1
	move.w	d0,nm_code
.m1:	bsr	copier
	move.w	nm_code,d0
	bsr	utoa
	lea	msg_tours(pc),a1
	bsr	copier
	move.l	tours,d0
	bsr	utoa
	ifd	VERIF_TC
	lea	msg_vt(pc),a1
	bsr	copier
	move.l	verif_tc,d0
	cmp.l	#$ffff,d0
	bls.s	.vt
	move.l	#$ffff,d0
.vt:	bsr	utoa
	endc
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	clr.b	(a0)
	ifd	SOMME_ETAT
	clr.w	-(sp)			; Fcreate("SOMME.BIN"), Fwrite, Fclose
	pea	nom_somme
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.sf
	move.w	d0,-(sp)
	pea	sommes
	move.l	sommes_n,d1
	lsl.l	#2,d1
	move.l	d1,-(sp)
	move.w	d0,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.sf:
	endc
	move.l	#msg,exit_msg
	ifnd	SANS_ATTENTE		; (-DSANS_ATTENTE : test de relance, RELVOLG.PRG)
	move.w	#1,sortie_attente	; (message lu avant le retour au bureau)
	endc
	bra.s	.sortie
.memoire:
	move.l	#msg_memoire,exit_msg
.sortie:
	ifd	DSP_GEOM
	tst.b	dsp_geom		; DSP au repos (commande 8 : interruptions du port hote
	beq.s	.sd			;  coupees, attente) ; le prochain programme le recharge par
	moveq	#8,d0			;  Dsp_ExecBoot (relance : RELVOLG.PRG)
	bsr	dg_ecrire
	sf	dsp_geom
.sd:
	endc
	ifd	ECRAN8
	lea	pal_sauve,a0		; (palette du systeme rendue)
	move.l	adr_palette,a1
	move.w	#256-1,d0
.pr:	move.l	(a0)+,(a1)+
	dbra	d0,.pr
	endc
	ifd	ECRAN16
	move.l	adr_palette,a0		; (couleur 0 du bureau rendue)
	move.l	bord_ancien,(a0)
	tst.w	machine_tt
	bne.s	.st
	move.w	bord_st,$ffff8240.w
.st:
	endc
	ifd	DIAG
	NOTE	"fin : nm_code",nm_code
	NOTE	"  tours",tours
	bsr	pieges_rendre
	endc
	NOTE	"sortie : palette rendue",d0
	bsr	retirer_ikbd
	rts

copier:	move.b	(a1)+,(a0)+		; chaine a1 -> a0 (sans le 0)
	bne.s	copier
	subq.l	#1,a0
	rts

	ifd	AFFICHAGE
; Briefing de la mission (briefing.i) : repliques jouees pas a pas (brief_pas : un pas de l'original
; = un retour de balayage du VGA, 70 Hz ; ici 7 pas tous les 5 VBL de 50 Hz, horloge50) ; apres les
; pas d'une VBL, l'ecran est montre s'il a change (le dernier etat ; les pas sans image comptent
; aussi : gestes du commandant). Espace : replique suivante, Echap : fin.
briefing_jouer:
	lea	travail,a5
	moveq	#1,d0
	moveq	#0,d1
	bsr	brief_mission
	move.l	a0,brief_m
	beq.s	.f
	clr.w	brief_k
	lea	brief_un,a0
	bra.s	repliques_boucle
.f:	rts
; Boucle des repliques (briefing, debriefing du commandant) : a0 = replique brief_k prete (logique ;
; -> d0 = 1, 0 a la fin), puis ses pas (brief_pas) ; Espace : replique suivante, Echap : fin.
repliques_boucle:
	move.l	a0,rb_un
	clr.l	brief_credit
	clr.w	brief_vu
	bsr	horloge50
	move.l	d0,derniere
.l:	move.l	rb_un,a0
	bsr	logique
	tst.l	d0
	ble	.f			; (fin, ou branche non modelisee)
.p:	cmp.l	#5,brief_credit		; (pas dus)
	blt.s	.m
	subq.l	#5,brief_credit
	lea	brief_pas,a0
	bsr	logique
	tst.l	d0
	bmi	.f
	beq	.s			; (replique finie)
	cmp.l	#BR_IMAGE,d0
	bne.s	.p
	st	brief_vu
	bra.s	.p
.m:	tst.b	brief_vu
	beq.s	.w
	clr.b	brief_vu
	move.l	ecran_avant,a0
	bsr	aff_convertir
	move.l	ecran_avant,a0
	bsr	show_screen
	ifd	ECRAN16
	bsr	bord_noir
	endc
.w:	bsr	vsync
	bsr	horloge50
	move.l	d0,d1
	sub.l	derniere,d1
	move.l	d0,derniere
	cmp.l	#10,d1			; (retard : 10 VBL rattrapees au plus)
	bls.s	.w2
	moveq	#10,d1
.w2:	mulu	#7,d1
	add.l	d1,brief_credit
	lea	touches,a0
	tst.b	TOUCHE_ECHAP(a0)
	bne.s	.f
	tst.b	TOUCHE_ESPACE(a0)
	beq	.p
.r:	bsr	vsync			; (Espace relache)
	lea	touches,a0
	tst.b	TOUCHE_ESPACE(a0)
	bne.s	.r
	bsr	horloge50
	move.l	d0,derniere
.s:	addq.w	#1,brief_k
	bra	.l
.f:	bsr	vsync			; (Echap relache : il terminerait le vol)
	lea	touches,a0
	tst.b	TOUCHE_ECHAP(a0)
	bne.s	.f
	rts

; Image d'une cinematique (crochet_image : pilote automatique, 120 pas montres pendant un tour de
; boucle) : ecran converti et montre, puis attente de son tick (un pas tous les deux ticks de 50 Hz,
; comme les tours) ; la boucle repart ensuite de maintenant (derniere).
image_cine:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	ecran_avant,a0
	bsr	aff_convertir
	move.l	ecran_avant,a0
	bsr	show_screen
	ifd	ECRAN16
	bsr	bord_noir
	endc
	ifd	ECRAN8
	bsr	aff_palette_ecrire
	endc
.w:	bsr	horloge50
	move.l	d0,d1
	sub.l	derniere,d1
	cmp.l	#2,d1
	bge.s	.ok
	bsr	vsync
	bra.s	.w
.ok:	move.l	d0,derniere
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Attente du debriefing (crochet_attente, 0x7adb) : d0.w = ticks de 60 Hz, ou une touche nouvellement
; appuyee (les touches deja tenues, ou celles de l'autotest, ne comptent pas) ; image montree d'abord.
attente_db:
	movem.l	d0-d7/a0-a6,-(sp)
	mulu	#5,d0			; (ticks de 50 Hz)
	divu	#6,d0
	and.l	#$ffff,d0
	move.l	d0,d4
	lea	touches,a0		; touches tenues au debut
	lea	at_tenues,a1
	moveq	#128/4-1,d1
.c:	move.l	(a0)+,(a1)+
	dbra	d1,.c
	bsr	image_cine
	bsr	horloge50
	move.l	d0,d5
.w:	bsr	vsync
	lea	touches,a0
	lea	at_tenues,a1
	moveq	#128-1,d1
.k:	move.b	(a1)+,d2
	not.b	d2
	and.b	(a0)+,d2
	bne.s	.f
	dbra	d1,.k
	bsr	horloge50
	sub.l	d5,d0
	cmp.l	d4,d0
	blt.s	.w
.f:	bsr	horloge50
	move.l	d0,derniere
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Fondu de la mort (crochet_fondu, 0xee9b) : d0 = couleur cible ; un pas par VBL de 70 Hz comme
; l'original (attente du retour de balayage, port 3DA) : 7 pas tous les 5 ticks de 50 Hz, ecran
; converti et montre apres ceux de chaque tick.
fondu_ecran:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	fondu_debut
	bsr	horloge50
	move.l	d0,fd_t
	clr.w	fd_credit
.l:	bsr	horloge50
	move.l	d0,d1
	sub.l	fd_t,d1
	move.l	d0,fd_t
	mulu	#7,d1
	add.w	d1,fd_credit
	moveq	#0,d5			; (fini ?)
.p:	cmp.w	#5,fd_credit
	blt.s	.m
	subq.w	#5,fd_credit
	bsr	fondu_pas
	bne.s	.p
	moveq	#1,d5
.m:	move.l	ecran_avant,a0
	bsr	aff_convertir
	move.l	ecran_avant,a0
	bsr	show_screen
	ifd	ECRAN16
	bsr	bord_noir
	endc
	bsr	vsync
	ifd	ECRAN8
	bsr	aff_palette_ecrire
	endc
	tst.w	d5
	beq.s	.l
	bsr	horloge50
	move.l	d0,derniere
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	section	bss
fd_t:		ds.l	1		; horloge50 du dernier pas
fd_credit:	ds.w	1		; pas de 70 Hz dus, x 5
	section	text

; Debriefing du commandant apres le bilan (0x406e0 : promotion, 0x35cf8 ; briefing.i, fin_mission.i).
debriefing_cdt:
	lea	fm_avant_debrief,a0
	bsr	logique
	move.w	d0,db_joue
	ble.s	.f
	lea	.debut,a0
	bsr	logique
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	repliques_boucle
	lea	debrief_fin,a0
	bsr	logique
.f:	lea	.apres,a0
	bsr	logique
	lea	travail,a5		; ailier mort (9E42), campagne pas finie : ses funerailles
	tst.w	$9e42(a5)		; (0x3a385(0) ; serie et mission de celle qui vient de finir)
	beq.s	.s
	cmp.b	#-1,fm_ns
	beq.s	.s
	moveq	#0,d0
	bsr	funerailles
.s:	lea	.suiv,a0		; serie et mission suivantes (0x4082a)
	bra	logique
.suiv:	bsr	fm_suivante
	moveq	#0,d0
	rts
.debut:	move.b	fm_a,d0
	ext.w	d0
	move.b	fm_b,d1
	ext.w	d1
	bsr	debrief_debut
	moveq	#0,d0
	rts
.apres:	move.w	db_joue,d0
	bsr	fm_apres_debrief
	moveq	#0,d0
	rts

; Title menu (title_menu.i), interactive : mouse (relative moves of ikbd.i, left button : click),
; new key presses (S, C, Enter, Space ; 1 to 4 : the TrainSim against that opponent, a test until
; the bar is done ; Esc : quit) ; the cursor drawn over a clean copy of the screen, shown when it
; changes. No saved game yet : two buttons ; Secret Missions not installed (9A8A = 0) : their
; message until a new key or click. -> d0.w = 0 Start Vega Campaign, $100 + n : TrainSim against
; opponent n (0 to 3), -1 : Esc.
title_menu:
	movem.l	d2-d7/a2-a4,-(sp)
	lea	travail,a5
	moveq	#0,d0			; (no saved game)
	bsr	tm_start
	bsr	.clean
	bsr	.held
	clr.l	souris_dx
.l:	bsr	vsync
	lea	travail,a5
	move.w	souris_dx,d0		; mouse : cursor moved, kept on the screen
	move.w	souris_dy,d1
	clr.l	souris_dx
	move.w	d0,d2
	or.w	d1,d2
	beq.s	.b
	add.w	$84a4(a5),d0
	bpl.s	.x1
	moveq	#0,d0
.x1:	cmp.w	#319,d0
	ble.s	.x2
	move.w	#319,d0
.x2:	add.w	$84a6(a5),d1
	bpl.s	.y1
	moveq	#0,d1
.y1:	cmp.w	#199,d1
	ble.s	.y2
	move.w	#199,d1
.y2:	move.w	d0,$84a4(a5)
	move.w	d1,$84a6(a5)
	st	tmn_show
.b:	move.b	souris_boutons,d0	; left button pressed : a click
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	btst	#0,d0
	beq.s	.k
	moveq	#TM_CLICK,d0
	moveq	#0,d1
	bsr	.event
	bne	.r
.k:	lea	.keys(pc),a2		; keys newly pressed
.k1:	moveq	#0,d1
	move.b	(a2)+,d1
	beq.s	.k3
	lea	touches,a0
	lea	tmn_held,a1
	tst.b	(a0,d1.w)
	bne.s	.kp
	clr.b	(a1,d1.w)		; (released)
	bra.s	.k1
.kp:	tst.b	(a1,d1.w)		; (held before : not a new press)
	bne.s	.k1
	st	(a1,d1.w)
	cmp.w	#1,d1			; Esc
	bne.s	.k2
	moveq	#-1,d0
	bra	.r
.k2:	cmp.w	#5,d1			; 1 to 4 (codes 2 to 5) : TrainSim
	bgt.s	.k4
	move.w	d1,d0
	sub.w	#2-$100,d0
	bra	.r
.k4:	moveq	#TM_KEY,d0
	bsr	.event
	bne	.r
	bra.s	.k1
.k3:	tst.b	tmn_show
	beq	.l
	bsr	.show
	bra	.l
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.keys:	dc.b	1,2,3,4,5,$1f,$2e,$1c,$39,0
	even

; event d0 (kind), d1 (key) at the mouse -> Z = 0 and d0 = choice when one is made (screen faded)
.event:
	move.w	$84a4(a5),d2
	move.w	$84a6(a5),d3
	bsr	tm_event
	tst.w	d0
	bmi.s	.e0
	cmp.w	#TM_MESSAGE,d0
	beq.s	.em
	move.w	d0,-(sp)
	bsr	tm_finish
	move.w	(sp)+,d0
	moveq	#-1,d1			; (Z = 0)
	rts
.em:	bsr	tm_message		; Secret Missions : their message until a new key or click
	bsr	.screen
.w:	bsr	vsync
	move.b	souris_boutons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	bne.s	.w2
	lea	touches,a0
	lea	tmn_held,a1
	move.w	#128-1,d1
.wk:	move.b	(a0,d1.w),d0
	beq.s	.wz
	tst.b	(a1,d1.w)
	beq.s	.w2
	bra.s	.wn
.wz:	clr.b	(a1,d1.w)
.wn:	dbra	d1,.wk
	bra.s	.w
.w2:	bsr	.held
	lea	travail,a5
	bsr	tm_redraw
	bsr	.clean
.e0:	moveq	#0,d0			; (Z = 1)
	rts

; clean copy of the screen (without the cursor) ; to be shown
.clean:
	lea	ecran_idx,a0
	lea	tmn_clean,a1
	move.w	#64000/16-1,d0
.c:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d0,.c
	st	tmn_show
	rts

; keys held now : marked held (a key counts when pressed again)
.held:
	lea	touches,a0
	lea	tmn_held,a1
	move.w	#128-1,d0
.h:	tst.b	(a0,d0.w)
	sne	(a1,d0.w)
	dbra	d0,.h
	move.b	souris_boutons,tmn_buttons
	rts

; the clean screen, the cursor (image tm_cursor of [84F7]) at the mouse, shown
.show:
	clr.b	tmn_show
	lea	tmn_clean,a0
	lea	ecran_idx,a1
	move.w	#64000/16-1,d0
.s:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d0,.s
	move.w	#TM_SCREEN,p_desc	; (copied : every line to be converted again, the old cursor
	clr.w	p_dclip			;  with them)
	bsr	surface
	moveq	#0,d0
	move.w	#199,d1
	bsr	marquer_lignes
	bsr	tm_cursor
	move.w	#TM_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$84a4(a5),p_x
	move.w	$84a6(a5),p_y
	move.l	$84f7(a5),p_img
	move.w	d0,p_idx
	bsr	tm_image
.screen:
	move.l	ecran_avant,a0
	bsr	aff_convertir
	move.l	ecran_avant,a0
	bsr	show_screen
	ifd	ECRAN16
	bsr	bord_noir
	endc
	ifd	ECRAN8
	bsr	aff_palette_ecrire
	endc
	rts

; Funerailles (0x3a385, funerailles.i) : d0.w = p (1 : le joueur, 0 : un ailier) ; eloges joues par
; repliques_boucle (debrief_un) -> d0 = -1 si une branche n'est pas modelisee.
funerailles:
	move.w	d0,fu_arg
	bsr	horloge50
	move.l	d0,derniere
	lea	.debut(pc),a0
	bsr	logique
	tst.l	d0
	bmi.s	.f
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	repliques_boucle
	lea	fu_ceremonie,a0
	bsr	logique
	tst.l	d0
	bmi.s	.f
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	repliques_boucle
	lea	fu_salves,a0
	bra	logique
.f:	rts
.debut:	move.w	fu_arg,d0
	bra	fu_debut

; (logique) replique du debriefing a partir de brief_k (conditions : debrief_replique) prete -> d0 = 1
; (brief_k = la replique jouee), 0 a la fin
debrief_un:
	move.w	brief_k,d0
	bsr	debrief_replique
	tst.w	d0
	bmi.s	.f
	move.w	d0,brief_k
	moveq	#1,d0
	rts
.f:	moveq	#0,d0
	rts

; (logique) replique brief_k prete (brief_jouer) ; avant la premiere : mission, points de navigation,
; ecran efface -> d0 = 1, 0 a la fin
brief_un:
	tst.w	brief_k			; (avant la premiere replique : mission et points de navigation)
	bne.s	.m
	moveq	#1,d0
	moveq	#0,d1
	bsr	brief_preparer
.m:	move.l	brief_m,a0
	move.w	brief_k,d0
	bsr	brief_replique
	cmp.b	#BR_FIN,(a1)
	beq.s	.fin
	tst.w	brief_k
	bne.s	.s
	bsr	brief_debut
.s:	move.l	brief_m,a0
	move.w	brief_k,d0
	bsr	brief_jouer
	moveq	#1,d0
	rts
.fin:	moveq	#0,d0
	rts
	endc

; Mission de la campagne jouee (serie 1, numero 0 : Enyo 1) : preparation, debut du lancement.
mission_debut:
	moveq	#1,d0
	moveq	#0,d1
	bra	F_mission_debut

; The flight loop (0x6e29's turns) until its end -> d0.l = AE, or -1 (a branch not done : its code in
; nm_code) : a turn every two ticks of 50 Hz (TOURS_MAX caught up at most), the image after them.
fly:
	bsr	horloge50
	move.l	d0,derniere
.boucle:
	bsr	horloge50		; un tour tous les deux ticks de 50 Hz
	move.l	d0,d1
	sub.l	derniere,d1
	lsr.l	#1,d1
	beq.s	.rendu
	cmp.l	#TOURS_MAX,d1
	bls.s	.n
	move.l	d0,derniere		; (trop de retard : on repart de maintenant)
	moveq	#TOURS_MAX,d1
	bra.s	.t0
.n:	move.l	d1,d0
	add.l	d0,d0
	add.l	d0,derniere
.t0:	subq.w	#1,d1
.tour:
	ifd	AFFICHAGE
	ifd	IMAGE_SUR		; (test : -DIMAGE_SUR=n, une image tous les n tours, imposee)
	move.l	tours,d0
	addq.l	#1,d0
	divu	#IMAGE_SUR,d0
	swap	d0
	cmp.w	#IMAGE_SUR-1,d0
	sne	aff_sauter
	else
	tst.w	d1			; (d'autres tours suivent : celui-ci sans image ; le
	sne	aff_sauter		;  dernier dessine : cockpit.i, aff_crochet)
	endc
	endc
	bsr	un_tour
	tst.l	d0
	bne	.end
	dbra	d1,.tour
.rendu:
	ifd	AFFICHAGE
	move.l	ecran_avant,a0		; (un seul ecran, comme le VGA)
	bsr	aff_convertir
	ifd	VERIF_TC
	move.l	ecran_avant,a0		; (verification : image = ecran en index)
	bsr	aff_verifier
	endc
	move.l	ecran_avant,a0		; adresse redonnee au Videl a chaque image : le TOS 4.04 d'un
	bsr	show_screen		; vrai Falcon ne garde pas celle de VsetScreen (ecran blanc,
	bsr	vsync			; 2026-10-24 ; Hatari la garde)
	ifd	ECRAN16
	bsr	bord_noir
	endc
	ifd	ECRAN8
	bsr	aff_palette_ecrire	; (palette du jeu redite apres chaque VBL : le TOS 4.04 peut
	endc				;  y remettre la sienne)
	ifd	DIAG
	addq.l	#1,diag_img		; etat apres les images 1, 2, 50 et 200
	move.l	diag_img,d0
	cmp.l	#2,d0
	bls.s	.dg
	cmp.l	#50,d0
	beq.s	.dg
	cmp.l	#200,d0
	bne.s	.dg2
.dg:	bsr	diag_etat
.dg2:
	endc
	bra	.boucle
	endc
	move.l	ecran_arriere,a0
	bsr	dessiner
	move.l	ecran_arriere,a0
	bsr	show_screen
	bsr	vsync
	move.l	ecran_avant,d0
	move.l	ecran_arriere,ecran_avant
	move.l	d0,ecran_arriere
	bra	.boucle
.end:	rts

; New campaign (0x404c3 with 0x419ee and [3004]) : reset (0x37869) ; the TrainSim from stage 2 with
; 4 000 points, the wave forced (mission.i, ts_forced_wave), each stage launched and flown (fly) :
; won, "Victory" after the third, else the next ; lost (the time out) : "Game Over" ; then the end of
; the stages (0x30cea, 0x3f459, 0x3f63c), the score placed, the name and callsign entered, the high
; score screen until a key ; [3004] = 0, series 0 (9D90, C282), 9D92 = -1. -> d0.l = 0, AE (Esc in
; flight : 5) or -1 (a branch not done).
new_campaign:
	movem.l	d2-d7/a2-a4,-(sp)
	lea	.reset(pc),a0
	bsr	logique
	tst.l	d0
	bne	.r
	lea	travail,a5
	move.w	$c282(a5),nc_c282
	move.w	$9d90(a5),nc_9d90
	clr.w	$c282(a5)
	clr.w	$9d90(a5)
.st:	lea	F_etape_debut,a0	; a stage : launched (40 steps), flown
	move.l	#F_3b4ee_pas,lance_pas
	move.l	#F_etape_fin,lance_fin
	move.w	#LANCEMENT_PAS,lancement
	bsr	logique
	cmp.l	#-1,d0			; (F_etape_debut leaves d0 : only -1 counts)
	beq	.r
	bsr	fly
	lea	travail,a5
	cmp.l	#1,d0
	beq.s	.won
	cmp.l	#4,d0
	bne	.r			; (Esc, a branch not done)
	move.w	#4,$ae(a5)		; lost : "Game Over"
	bsr	horloge50
	move.l	d0,derniere
	lea	ts_game_over,a0
	bsr	logique
	tst.l	d0
	bne	.r
	lea	travail,a5
	move.w	#4,$3079(a5)
	bra.s	.nx
.won:	cmp.w	#3,$3079(a5)
	bge.s	.vic
	clr.w	$307b(a5)
	bra.s	.inc
.vic:	bsr	horloge50
	move.l	d0,derniere
	lea	ts_victory,a0
	bsr	logique
	tst.l	d0
	bne	.r
	lea	travail,a5
.inc:	addq.w	#1,$3079(a5)
.nx:	cmp.w	#4,$3079(a5)
	blt	.st
	move.w	nc_c282,$c282(a5)
	move.w	nc_9d90,$9d90(a5)
	lea	.end(pc),a0		; end of the stages, the score placed
	bsr	logique
	tst.l	d0
	bne	.r
	lea	ts_ne_start,a0		; the name and callsign
	bsr	.logic0
	bne	.r
	move.w	#1,aff_dac_change	; (screen converted whole : the cinematic's view was shown
	bsr	screen_show		;  straight in true color)
	bsr	kb_reset
.k:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	beq.s	.k
	bsr	kb_ascii
	tst.w	d0
	beq.s	.k
	move.w	d0,nc_key
	lea	.key(pc),a0
	bsr	logique
	move.l	d0,d7
	bmi	.r
	bsr	screen_show
	tst.l	d7
	beq.s	.k
	lea	ts_hs_start,a0		; high scores : the table 12 s, then the strip scrolled up (a step
	bsr	.logic0			;  every 3 ticks of 60 Hz), again, until a key
	bne	.r
	move.w	#1,aff_dac_change
	bsr	kb_reset
.t:	lea	ts_hs_table,a0
	bsr	.logic0
	bne	.r
	bsr	screen_show
	bsr	horloge50
	move.l	d0,d6
.tw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.e
	bsr	horloge50
	sub.l	d6,d0
	cmp.l	#600,d0			; (720 ticks of 60 Hz)
	blt.s	.tw
	lea	ts_hs_scroll_start,a0
	bsr	.logic0
	bne	.r
	bsr	horloge50
	mulu.l	#6,d0
	move.l	d0,d6			; (ticks of 60 Hz x 5)
.sw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.e
	bsr	horloge50
	mulu.l	#6,d0
	move.l	d0,d1
	sub.l	d6,d1
	cmp.l	#15,d1			; (3 ticks of 60 Hz)
	blt.s	.sw
	add.l	#15,d6
	lea	ts_hs_scroll_step,a0
	bsr	logique
	move.l	d0,d7
	bmi	.r
	bsr	screen_show
	tst.l	d7
	bne.s	.sw
	bra	.t
.e:	lea	travail,a5		; [3004] = 0, series 0
	clr.w	$3077(a5)
	clr.w	$3004(a5)
	clr.w	$c282(a5)
	clr.w	$9d90(a5)
	move.w	#-1,$9d92(a5)
	clr.w	$1bb6(a5)
	moveq	#0,d0
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.logic0:			; (logique for a routine that leaves d0 : Z = 1 when done)
	move.l	a0,nc_call
	lea	.call(pc),a0
	bsr	logique
	tst.l	d0
	rts
.call:	move.l	nc_call,a0
	jsr	(a0)
	moveq	#0,d0
	rts
.reset:	move.w	#1,$300c(a5)		; 0x404c3 : a game (the barracks : "Mission Hangar")
	bsr	ts_37869		; 0x37869 ; 0x419ee : stage 2, 4 000 points, the TrainSim cockpit
	move.w	#$10,$c178(a5)		; (as the title leaves it, 0x30e9f(0x10) : the forced wave finds
	move.w	#1,$3004(a5)		;  no wave of its own, the time runs out, as in the original)
	clr.w	$307b(a5)
	move.w	#2,$3079(a5)
	move.l	#$fa0,$9d98(a5)
	clr.w	$c4(a5)
	move.b	#4,$bff4(a5)
	move.b	#$15,$9d64(a5)
	moveq	#0,d0
	rts
.end:	bsr	F_30cea			; (0x419ee after the stages)
	bsr	F_3f459
	bsr	F_3f63c
	move.l	$9d98(a5),d0
	bsr	ts_score_place
	moveq	#0,d0
	rts
.key:	move.w	nc_key,d0
	bsr	ts_ne_key
	ext.l	d0
	rts

; The bar (bar.i), interactive : a step every 9 ticks of 60 Hz (scene_play). -> d0.l = BAR_DOOR,
; BAR_TRAINSIM, or -1 (Esc, or a branch not done).
bar_play:
	lea	.tab(pc),a0
	bra	scene_play
.tab:	dc.l	bar_start,bar_step,bar_status,bar_click,bar_finish
	dc.w	45			; (9 ticks of 60 Hz)
	dc.l	bar_talk		; (clicks 0-2 : a conversation, 3 : the killboard)

; The barracks (barracks.i), interactive : a step every 2 ticks of 60 Hz. -> d0.l = BR_MISSION,
; BR_BACK, BR_QUIT, or -1 (Esc, or a branch not done).
barracks_play:
	lea	.tab(pc),a0
	bra	scene_play
.tab:	dc.l	barracks_start,barracks_step,barracks_status,barracks_click,.fin
	dc.w	10			; (2 ticks of 60 Hz)
	dc.l	0
.fin:	rts

; d0.w = k : the bar's conversation k (bar_talk_start ; replies played by repliques_boucle, with
; their conditions : debrief_un ; bar_talk_end), or 3 : the killboard (bar_killboard, shown until a
; new key or click : 0x79fe ; bar_killboard_end) -> d0.l = -1 if a branch is not done.
bar_talk:
	cmp.w	#BAR_KILLBOARD,d0
	beq.s	.kb
	move.w	d0,bt_k
	lea	.start(pc),a0
	bsr	logique
	tst.l	d0
	bmi.s	.f
	move.w	#1,aff_dac_change	; (screen converted whole)
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	repliques_boucle
	lea	bar_talk_end,a0
	bsr	logique
	move.w	#1,aff_dac_change
.f:	rts
.start:	move.w	bt_k,d0
	bra	bar_talk_start
.kb:	lea	bar_killboard,a0
	bsr	logique
	tst.l	d0
	ble.s	.kf			; (not shown : too soon ; or a branch not done)
	move.w	#1,aff_dac_change
	bsr	screen_show
	bsr	kb_reset
	move.b	souris_boutons,tmn_buttons
.kw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.ke
	move.b	souris_boutons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	beq.s	.kw
.ke:	lea	bar_killboard_end,a0
	bsr	logique
	move.w	#1,aff_dac_change
.kf:	rts

; A scene with zones, interactive (a0 = its routines : start, step, status line, click (d0.w = x, d1.w
; = y -> d0.w = a result, or -1), finish ; then the step's period in units of 1/300 s ; then a routine
; for the results 0-3, after which the scene goes on : d0.w = the result, or 0 : none) : a step each
; period (the clock 84B4 : ticks of 60 Hz) ; the mouse (relative moves of ikbd.i) : status line and
; cursor (bar_cursor) ; a click (left button), Enter or Space on a zone ; Esc : quit. -> d0.l = the
; click's result, or -1 (Esc).
scene_play:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	a0,scene_tab
	lea	.start(pc),a0
	bsr	logique
	tst.l	d0
	bne	.err
	lea	travail,a5
	ifd	START_BAR
	move.w	#112,$84ee(a5)
	move.w	#77,$84f0(a5)
	ifd	START_BOARD
	move.w	#215,$84ee(a5)		; (the mouse on the killboard)
	move.w	#62,$84f0(a5)
	endc
	endc
	move.w	#1,aff_dac_change	; (screen converted whole)
	bsr	kb_reset
	clr.l	souris_dx
	move.b	souris_boutons,tmn_buttons
	bsr	horloge50
	mulu.l	#6,d0
	move.l	d0,d6			; (ticks of 60 Hz x 5) of the next step
	st	d7			; (a step due now)
.l:	tst.b	d7
	beq.s	.m
	bsr	horloge50		; (the clock 84B4)
	mulu.l	#6,d0
	divu.l	#5,d0
	move.l	d0,$84b4(a5)
	move.l	scene_tab,a0
	move.l	4(a0),a0
	bsr	.logic0
	bne	.err
	bsr	.show
	sf	d7
.m:	bsr	vsync
	lea	travail,a5
	bsr	mouse_poll		; moved : the status line and the cursor
	tst.w	d0
	beq.s	.b
	move.l	scene_tab,a0
	move.l	8(a0),a0
	bsr	.logic0
	bne	.err
	bsr	.show
.b:	move.b	souris_boutons,d0	; left button pressed : a click
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	btst	#0,d0
	bne.s	.c
	bsr	kb_next
	cmp.w	#1,d0			; Esc
	beq	.q
	cmp.w	#$1c,d0			; Enter, Space : as a click
	beq.s	.c
	cmp.w	#$39,d0
	beq.s	.c
	bsr	horloge50
	mulu.l	#6,d0
	cmp.l	d6,d0
	blt	.l
	move.l	scene_tab,a0
	add.w	20(a0),d6		; (the period)
	st	d7
	bra	.l
.c:	lea	travail,a5
	move.w	$84ee(a5),d0
	move.w	$84f0(a5),d1
	move.l	scene_tab,a0
	move.l	12(a0),a0
	jsr	(a0)
	tst.w	d0
	bmi	.l
	cmp.w	#4,d0			; (0-3 : the scene's routine, then on)
	bge.s	.c2
	move.l	scene_tab,a0
	move.l	22(a0),d1
	beq.s	.c2
	move.l	d1,a0
	jsr	(a0)
	tst.l	d0
	bmi	.err
	lea	travail,a5
	bsr	kb_reset
	clr.l	souris_dx
	move.b	souris_boutons,tmn_buttons
	bsr	horloge50
	mulu.l	#6,d0
	move.l	d0,d6
	st	d7
	bra	.l
.c2:	move.w	d0,d7
	lea	.fin(pc),a0
	bsr	logique
	ext.l	d7
	move.l	d7,d0
	bra.s	.r
.q:	moveq	#-1,d0
	bra.s	.r
.err:	moveq	#-1,d0
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.start:	move.l	scene_tab,a0
	move.l	(a0),a0
	jsr	(a0)
	moveq	#0,d0
	rts
.fin:	move.l	scene_tab,a0
	move.l	16(a0),a0
	jsr	(a0)
	moveq	#0,d0
	rts
.logic0:			; (logique for a routine that leaves d0 : Z = 1 when done)
	move.l	a0,nc_call
	lea	.call(pc),a0
	bsr	logique
	tst.l	d0
	rts
.call:	move.l	nc_call,a0
	jsr	(a0)
	moveq	#0,d0
	rts
.show:	movem.l	d2-d7,-(sp)		; the screen with the cursor (bar_cursor) shown, then its lines
	lea	travail,a5		;  put back (and converted again)
	move.l	$84f7(a5),p_img
	move.w	bar_cursor,p_idx
	moveq	#0,d6			; (lines y0 d6 to y1 d7 : none)
	moveq	#-1,d7
	bsr	etendues		; (d4 top, d5 bottom)
	beq.s	.s0
	move.w	$84f0(a5),d6
	move.w	d6,d7
	sub.w	d4,d6
	bpl.s	.y0
	moveq	#0,d6
.y0:	add.w	d5,d7
	cmp.w	#199,d7
	ble.s	.s0
	move.w	#199,d7
.s0:	bsr	.lines
	bra.s	.s1
.s2:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
.s1:	dbra	d0,.s2
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.w	$84ee(a5),p_x
	move.w	$84f0(a5),p_y
	move.l	$84f7(a5),p_img
	move.w	bar_cursor,p_idx
	bsr	tm_image
	bsr	screen_show
	bsr	.lines
	exg	a0,a1
	bra.s	.s3
.s4:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
.s3:	dbra	d0,.s4
	cmp.w	d6,d7
	blt.s	.s5
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	bsr	surface
	move.w	d6,d0
	move.w	d7,d1
	bsr	marquer_lignes
.s5:	movem.l	(sp)+,d2-d7
	rts
.lines:	lea	travail,a5		; (a0 : line y0 of the screen, a1 : of the copy, d0.w : blocks of
	move.w	d6,d0			;  16 bytes in lines y0-y1, 0 if none)
	mulu	#320,d0
	lea	ecran_idx,a0
	add.l	d0,a0
	lea	tmn_clean,a1
	add.l	d0,a1
	move.w	d7,d0
	sub.w	d6,d0
	addq.w	#1,d0
	bgt.s	.l1
	moveq	#0,d0
.l1:	mulu	#320/16,d0
	rts

; The mouse : relative moves of ikbd.i, the cursor kept on the screen (84EE, 84F0 ; 84A4, 84A6) ->
; d0.w = 1 if it moved, else 0. Modifies d1-d2.
mouse_poll:
	move.w	souris_dx,d0
	move.w	souris_dy,d1
	clr.l	souris_dx
	move.w	d0,d2
	or.w	d1,d2
	beq.s	.n
	add.w	$84ee(a5),d0
	bpl.s	.x1
	moveq	#0,d0
.x1:	cmp.w	#319,d0
	ble.s	.x2
	move.w	#319,d0
.x2:	add.w	$84f0(a5),d1
	bpl.s	.y1
	moveq	#0,d1
.y1:	cmp.w	#199,d1
	ble.s	.y2
	move.w	#199,d1
.y2:	move.w	d0,$84ee(a5)
	move.w	d1,$84f0(a5)
	move.w	d0,$84a4(a5)
	move.w	d1,$84a6(a5)
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; The screen shown now (index screen converted).
screen_show:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	ecran_avant,a0
	bsr	aff_convertir
	move.l	ecran_avant,a0
	bsr	show_screen
	ifd	ECRAN16
	bsr	bord_noir
	endc
	ifd	ECRAN8
	bsr	aff_palette_ecrire
	endc
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Keys : kb_reset (the keys held now count once released), kb_next -> d0.w = a key newly pressed
; (its code), or 0 ; kb_ascii : d0.w = code -> d0.w = its character (the TOS keyboard tables,
; Keytbl : shifted with a Shift key), or 0.
kb_reset:
	movem.l	d0/a0-a1,-(sp)
	lea	touches,a0
	lea	kb_held,a1
	move.w	#128-1,d0
.h:	tst.b	(a0,d0.w)
	sne	(a1,d0.w)
	dbra	d0,.h
	movem.l	(sp)+,d0/a0-a1
	rts
kb_next:
	movem.l	d1/a0-a1,-(sp)
	lea	touches,a0
	lea	kb_held,a1
	moveq	#1,d1
.l:	tst.b	(a0,d1.w)
	bne.s	.p
	clr.b	(a1,d1.w)
	bra.s	.n
.p:	tst.b	(a1,d1.w)
	bne.s	.n
	st	(a1,d1.w)
	move.w	d1,d0
	bra.s	.f
.n:	addq.w	#1,d1
	cmp.w	#128,d1
	blt.s	.l
	moveq	#0,d0
.f:	movem.l	(sp)+,d1/a0-a1
	rts
kb_ascii:
	movem.l	d1-d2/a0-a2,-(sp)
	move.w	d0,-(sp)
	tst.l	kb_tables
	bne.s	.t
	moveq	#-1,d0			; Keytbl(-1, -1, -1) : its tables
	move.l	d0,-(sp)
	move.l	d0,-(sp)
	move.l	d0,-(sp)
	move.w	#16,-(sp)
	trap	#14
	lea	14(sp),sp
	move.l	d0,kb_tables
.t:	move.w	(sp)+,d1
	move.l	kb_tables,a0
	move.l	(a0),a1			; unshifted
	tst.b	touches+$2a
	bne.s	.s
	tst.b	touches+$36
	beq.s	.u
.s:	move.l	4(a0),a1		; shifted
.u:	and.w	#$7f,d1
	moveq	#0,d0
	move.b	(a1,d1.w),d0
	movem.l	(sp)+,d1-d2/a0-a2
	rts

; Un tour : pendant le lancement, un pas de lancement (puis la fin de l'etape), ensuite un tour de
; la boucle du vol -> d0 = 0, AE (fin du vol), ou -1 (branche non modelisee : code dans
; nm_code). Garde d1.
un_tour:
	move.l	d1,-(sp)
	ifd	AUTOTEST
	bsr	autotest
	endc
	addq.l	#1,tours
	move.l	tours,d0		; horloge de l'original (84B4, ticks de 60 Hz : clignotements des
	mulu.l	#12,d0			; messages) : 2,4 par tour (25 tours/s)
	divu.l	#5,d0
	lea	travail,a0
	move.l	d0,$84B4(a0)
	tst.w	lancement
	beq.s	.b
	move.l	lance_pas,a0
	bsr	logique
	cmp.l	#-1,d0
	beq.s	.f
	subq.w	#1,lancement
	bne.s	.z
	move.l	lance_fin,a0
	bsr	logique
	cmp.l	#-1,d0
	beq.s	.f
.z:	moveq	#0,d0
	bra.s	.f
.b:	lea	tour_de_boucle,a0
	bsr	logique
.f:
	ifd	SOMME_ETAT		; (test : somme du DGROUP apres chaque tour -> SOMME.BIN)
	movem.l	d0-d2/a0-a1,-(sp)
	lea	travail,a0
	moveq	#0,d0
	move.w	#$10000/4-1,d1
.so:	rol.l	#1,d0
	add.l	(a0)+,d0
	dbra	d1,.so
	move.l	tours,d1
	cmp.l	#2000,d1
	bhs.s	.so2
	lea	sommes,a1
	move.l	d0,-4(a1,d1.l*4)
	move.l	d1,sommes_n
.so2:	movem.l	(sp)+,d0-d2/a0-a1
	endc
	move.l	(sp)+,d1
	rts

; a0 = routine de la logique -> d0 (0 si rien), -1 pour une branche non modelisee.
logique:
	move.l	sp,nm_sp
	move.l	#.nm,nm_retour
	lea	travail,a5
	jsr	(a0)
	ext.l	d0
	rts
.nm:	moveq	#-1,d0
	rts

	ifd	AUTOTEST
; Commandes simulees, selon le tour : rien, haut, tir, droite + vitesse, roulis, Echap (400).
autotest:
	ifd	CAMPAGNE		; (VOLAC : message radio de l'ailier au tour 100 ; au tour 300, joueur
	move.l	tours,d0		; place pres du point de navigation choisi : arrivee)
	lea	travail,a1
	cmp.l	#100,d0
	bne.s	.r
	clr.b	$D236+1(a1)
.r:
	ifd	MORT			; (VOLMO : joueur mort au tour MORT, AE = 4 force : mort.i)
	cmp.l	#MORT,d0
	bne.s	.mo
	move.w	#4,$AE(a1)
.mo:
	endc
	ifd	APPONTAGE		; (VOLAN : au tour APPONTAGE, joueur devant le porte-avions, B8 / C9C =
	cmp.l	#APPONTAGE,d0		;  1 : appontage, appontage.i)
	bne.s	.an
	move.l	a5,-(sp)
	move.l	a1,a5
	bsr	ap_placer
	move.l	(sp)+,a5
.an:
	endc
	ifd	EJECTION		; (VOLEJ : ejection au tour EJECTION, AE = 2 force : ejection.i)
	cmp.l	#EJECTION,d0
	bne.s	.ej
	move.w	#2,$AE(a1)
.ej:
	endc
	ifd	AUTOPILOTE		; (VOLAU : touche A au tour 30, pilote automatique ; pas d'arrivee
	lea	touches,a0		;  forcee)
	cmp.l	#30,d0
	seq	$1e(a0)
	bra.s	.n
	endc
	cmp.l	#300,d0
	ifd	CHAMP			; (VOLAS : au tour 350, joueur place au point suivant : la vague de
	beq.s	.p			;  Nav 2 et son champ d'asteroides)
	cmp.l	#350,d0
	endc
	bne.s	.n
.p:	move.b	$660D(a1),d0
	ext.w	d0
	mulu	#$19,d0
	lea	$D263(a1,d0.l),a0
	move.l	(a0)+,$A9C2(a1)
	move.l	(a0)+,$A9C6(a1)
	move.l	(a0),d0
	sub.l	#800,d0
	move.l	d0,$A9CA(a1)
.n:
	endc
	lea	touches,a0
	move.l	tours,d0
	sf	TOUCHE_HAUT(a0)
	sf	TOUCHE_ESPACE(a0)
	sf	TOUCHE_DROITE(a0)
	sf	$4e(a0)
	sf	$53(a0)
	ifnd	PROFIL
	ifnd	BENCH
	ifd	CHAMP
	cmp.l	#700,d0
	else
	cmp.l	#400,d0
	endc
	blo.s	.a
	st	TOUCHE_ECHAP(a0)
	rts
	endc
	endc
.a:	cmp.l	#50,d0
	blo.s	.f
	cmp.l	#100,d0
	bhs.s	.b
	st	TOUCHE_HAUT(a0)
	rts
.b:	cmp.l	#150,d0
	bhs.s	.c
	st	TOUCHE_ESPACE(a0)
	rts
.c:	cmp.l	#250,d0
	bhs.s	.d
	st	TOUCHE_DROITE(a0)
	st	$4e(a0)			; + (pave)
	rts
.d:	cmp.l	#300,d0
	bhs.s	.f
	st	$53(a0)			; Suppr : roulis
.f:	rts
	endc

	ifd	BENCH
; BENCH_TOURS tours d'affilee (lancement compris) : Timer C (200 Hz) cumule pendant les tours et
; pendant les conversions -> msg (MESURE, centiemes de ms par tour). d0 = 0 (ou fin du vol).
mesurer:
	move.l	ecran_avant,a0		; (adresse donnee au Videl : voir .rendu de main)
	bsr	show_screen
	bsr	vsync
	ifd	ECRAN16
	bsr	bord_noir
	endc
	ifd	ECRAN8
	bsr	aff_palette_ecrire
	endc
	clr.l	b_tour
	clr.l	b_conv
	move.w	#BENCH_TOURS-1,b_n
.t:	move.l	$4ba.w,b_t0
	bsr	un_tour
	move.l	$4ba.w,d1
	sub.l	b_t0,d1
	add.l	d1,b_tour
	tst.l	d0
	bne.s	.f
	move.l	$4ba.w,b_t0
	move.l	ecran_avant,a0
	bsr	aff_convertir
	move.l	$4ba.w,d1
	sub.l	b_t0,d1
	add.l	d1,b_conv
	subq.w	#1,b_n
	bpl.s	.t
	move.l	tours,b_div		; puis BENCH_TOURS tours sans image (logique seule, rattrapage)
	move.l	tours,b_n1
	clr.l	b_saut
	st	aff_sauter
	move.w	#BENCH_TOURS-1,b_n
.s:	move.l	$4ba.w,b_t0
	bsr	un_tour
	move.l	$4ba.w,d1
	sub.l	b_t0,d1
	add.l	d1,b_saut
	tst.l	d0
	bne.s	.f
	subq.w	#1,b_n
	bpl.s	.s
.f:	sf	aff_sauter
	lea	msg,a0
	lea	msg_b1(pc),a1
	bsr	copier
	move.l	b_div,d0
	bsr	utoa
	lea	msg_b2(pc),a1
	bsr	copier
	move.l	b_tour,d0
	bsr	.cms
	lea	msg_b3(pc),a1
	bsr	copier
	move.l	b_conv,d0
	bsr	.cms
	lea	msg_b4(pc),a1
	bsr	copier
	move.b	#13,(a0)+		; tours sans image
	move.b	#10,(a0)+
	lea	msg_b5(pc),a1
	bsr	copier
	move.l	tours,d0
	sub.l	b_div,d0
	move.l	d0,-(sp)
	bsr	utoa
	lea	msg_b6(pc),a1
	bsr	copier
	move.l	(sp)+,d0
	beq.s	.s0
	move.l	d0,b_div
	move.l	b_saut,d0
	bsr	.cms
.s0:	lea	msg_b4(pc),a1
	bsr	copier
	move.l	b_n1,b_div		; (temps des affichages : sur les tours dessines)
	lea	aff_table,a2		; temps de chaque affichage (offset de l'original : ms)
	lea	aff_prof,a3
.p:	move.l	(a2),d0
	beq.s	.pf
	move.l	(a3),d2
	addq.l	#8,a2
	addq.l	#8,a3
	tst.l	d2
	beq.s	.p
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copier
	bsr	hex
	move.b	#' ',(a0)+
	move.l	d2,d0
	bsr	.cms
	bra.s	.p
.pf:	move.b	#13,(a0)+
	move.b	#10,(a0)+
	clr.b	(a0)
	move.l	#msg,exit_msg
	move.w	#1,sortie_attente	; (vraie machine : chiffres lus avant le retour au bureau)
	rts
.cms:	mulu.l	#500,d0			; ticks de 5 ms -> centiemes de ms par tour (b_div tours)
	divu.l	b_div,d0
	divu	#100,d0			; ms, puis 2 decimales
	move.l	d0,-(sp)
	bsr	utoa
	move.b	#'.',(a0)+
	move.l	(sp)+,d0
	swap	d0
	cmp.w	#10,d0
	bhs.s	.c2
	move.b	#'0',(a0)+
.c2:	bra	utoa
; d0.l -> chiffres hexadecimaux en a0 (sans les zeros de tete)
hex:	movem.l	d1-d3,-(sp)
	moveq	#8-1,d1
	moveq	#0,d3
.h:	rol.l	#4,d0
	moveq	#$f,d2
	and.w	d0,d2
	bne.s	.e
	tst.w	d3
	bne.s	.e
	tst.w	d1
	bne.s	.s
.e:	moveq	#1,d3
	move.b	.chif(pc,d2.w),(a0)+
.s:	dbra	d1,.h
	movem.l	(sp)+,d1-d3
	rts
.chif:	dc.b	"0123456789ABCDEF"
msg_b1:	dc.b	"MESURE ",0
msg_b2:	dc.b	" : tour ",0		; (lignes courtes : bureau en 40 colonnes)
msg_b3:	dc.b	" conv ",0
msg_b4:	dc.b	0
msg_b5:	dc.b	"MESURE ",0
msg_b6:	dc.b	" sans image ",0
	even
	endc

	ifd	DIAG
; Debut (VOLD) : VOLDIAG.TXT vide, pieges ; ecran, marge, adresse du Videl, Physbase, mode ;
; trois bandes rouge, vert, bleu dans notre ecran, montrees 3 s (le Videl affiche-t-il notre
; ecran en true color ?).
diag_debut:
	bsr	diag_vider
	bsr	pieges_poser
	NOTE	"debut : ecran (a6)",a6
	NOTE	"  vga_marge",vga_marge
	NOTE	"  vbl_60",vbl_60
	NOTE	"  mode_videl",mode_videl
	bsr	diag_videl
	move.l	d0,diag_v
	NOTE	"  Videl (adresse affichee)",diag_v
	move.w	#2,-(sp)		; Physbase
	trap	#14
	addq.l	#2,sp
	move.l	d0,diag_v
	NOTE	"  Physbase",diag_v
	move.w	#-1,-(sp)		; VsetMode(-1)
	move.w	#88,-(sp)
	trap	#14
	addq.l	#4,sp
	move.l	d0,diag_v
	NOTE	"  VsetMode(-1)",diag_v
	move.l	ecran_avant,a0		; bandes
	move.w	#200-1,d1
.y:	moveq	#107-1,d0
.r:	move.w	#$f800,(a0)+
	dbra	d0,.r
	moveq	#106-1,d0
.v:	move.w	#$07e0,(a0)+
	dbra	d0,.v
	moveq	#107-1,d0
.b:	move.w	#$001f,(a0)+
	dbra	d0,.b
	dbra	d1,.y
	move.l	ecran_avant,a0
	bsr	show_screen
	move.w	#150-1,d7
.w:	bsr	vsync
	dbra	d7,.w
	bsr	diag_videl
	move.l	d0,diag_v
	NOTE	"bandes montrees : Videl",diag_v
	move.w	#2,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,diag_v
	NOTE	"  Physbase",diag_v
	rts

; etat de l'affichage : image, tours, Videl, sommes du DAC, de la palette RGB565, de l'ecran en
; index et de l'ecran true color, premieres couleurs
diag_etat:
	NOTE	"image",diag_img
	NOTE	"  tours",tours
	bsr	diag_videl
	move.l	d0,diag_v
	NOTE	"  Videl",diag_v
	lea	aff_dac,a0
	move.l	#768,d1
	bsr	diag_somme
	move.l	d0,diag_v
	NOTE	"  somme DAC",diag_v
	NOTE	"  DAC 0-3",aff_dac
	ifd	ECRAN16
	lea	aff_pal565,a0
	move.l	#512,d1
	bsr	diag_somme
	move.l	d0,diag_v
	NOTE	"  somme RGB565",diag_v
	NOTE	"  RGB565 0-1",aff_pal565
	else
	lea	aff_pal_v,a0
	move.l	#1024,d1
	bsr	diag_somme
	move.l	d0,diag_v
	NOTE	"  somme palette (Videl)",diag_v
	NOTE	"  palette 0",aff_pal_v
	endc
	move.l	aff_ecran,a0
	move.l	#64000,d1
	bsr	diag_somme
	move.l	d0,diag_v
	NOTE	"  somme index",diag_v
	move.l	aff_ecran,a0
	move.l	100*320+160(a0),diag_v
	NOTE	"  index (160,100)",diag_v
	move.l	ecran_avant,a0
	move.l	#SCR_SIZE,d1
	bsr	diag_somme
	move.l	d0,diag_v
	NOTE	"  somme ecran",diag_v
	move.l	ecran_avant,a0
	move.l	(100*320+160)*2(a0),diag_v
	NOTE	"  ecran (160,100)",diag_v
	NOTE	"  aff_dac_change",aff_dac_change
	rts
	endc

	ifd	ECRAN16
; Bord de l'ecran au noir : en true color, le Videl le prend dans son registre de couleur 0
; ($ff9800 : BORDT.PRG sur vrai Falcon, 2026-10-24 ; Hatari --borders on). Ecrit apres chaque
; VBL (le TOS 4.04 le remet au blanc du bureau), avec le registre 0 de la palette du ST ($ff8240 :
; sans effet dans BORDT, mais c'est avec les deux que le bord de VOLA est devenu noir sur le vrai
; Falcon). Garde les registres.
bord_noir:
	move.l	a0,-(sp)
	move.l	adr_palette,a0
	clr.l	(a0)
	tst.w	machine_tt
	bne.s	.f
	clr.w	$ffff8240.w
.f:	move.l	(sp)+,a0
	rts

	endc

; Crochets hors modele : sons (poignee 0), affichages (sans effet, rendent 0).
c_son:
c_affichage:
	moveq	#0,d0
	rts

; --- rendu (true color 320x200) : a0 = ecran --------------------------------------------------
dessiner:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,a6
	lea	SCR_SIZE(a0),a1		; effacer
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	sub.l	a2,a2
	move.w	#SCR_SIZE/32-1,d0
.e:	movem.l	d1-d7/a2,-(a1)		; (a2 : 0)
	dbra	d0,.e
	lea	travail,a5
	move.w	$9d96(a5),d2		; temps du TrainSim : barre en haut (1 px pour 16)
	asr.w	#4,d2
	ble.s	.o
	cmp.w	#320,d2
	ble.s	.t
	move.w	#320,d2
.t:	moveq	#0,d0
	moveq	#2,d1
	moveq	#2,d3
	move.w	#$4208,d4		; gris
	bsr	carre
.o:	move.w	#CX-6,d0		; reticule au centre
	move.w	#CY,d1
	moveq	#13,d2
	moveq	#1,d3
	move.w	#$07e0,d4		; vert
	bsr	carre
	move.w	#CX,d0
	move.w	#CY-6,d1
	moveq	#1,d2
	moveq	#13,d3
	bsr	carre
	moveq	#0,d5			; objets 0 a 60 projetes par le tour
.obj:	move.w	d5,d6
	add.w	d6,d6
	move.w	O_ECRAN_X(a5,d6.w),d0
	cmp.w	#-$7fff,d0
	beq	.os
	move.w	O_TYPE(a5,d6.w),d7
	beq	.os
	move.w	$ad44(a5,d6.w),d1
	move.w	$b8f6(a5,d6.w),d2	; echelle -> cote 2 a 12
	lsr.w	#8,d2
	addq.w	#2,d2
	cmp.w	#12,d2
	bls.s	.c
	moveq	#12,d2
.c:	move.w	d2,d3
	lsr.w	#1,d3
	add.w	#CX,d0
	sub.w	d3,d0
	add.w	#CY,d1
	sub.w	d3,d1
	move.w	d2,d3
	and.w	#15,d7			; couleur selon le type
	add.w	d7,d7
	move.w	couleurs(pc,d7.w),d4
	cmp.w	#12*2,d7		; vaisseaux : selon la classe (adversaires du TrainSim)
	blt.s	.k
	move.w	O_CLASSE(a5,d6.w),d7
	sub.w	#9,d7
	cmp.w	#3,d7
	bhi.s	.k
	add.w	d7,d7
	lea	couleurs_adv(pc),a0
	move.w	(a0,d7.w),d4
.k:	bsr	carre
.os:	addq.w	#1,d5
	cmp.w	#$3d,d5
	blt	.obj
	move.w	#20,d0			; manche : cadre, crans lacet / tangage (point), roulis (barre)
	move.w	#150,d1
	moveq	#41,d2
	moveq	#41,d3
	move.w	#$2104,d4
	bsr	carre
	move.w	MANCHE_L(a5),d0
	add.w	d0,d0
	add.w	#20+20-1,d0
	move.w	MANCHE_T(a5),d1
	add.w	d1,d1
	add.w	#150+20-1,d1
	moveq	#3,d2
	moveq	#3,d3
	move.w	#$ffff,d4
	bsr	carre
	move.w	MANCHE_R(a5),d2
	move.w	#40,d0
	tst.w	d2
	bpl.s	.r
	add.w	d2,d0
	add.w	d2,d0
	neg.w	d2
.r:	add.w	d2,d2
	addq.w	#1,d2
	move.w	#194,d1
	moveq	#2,d3
	move.w	#$f800,d4
	bsr	carre
	move.w	$3079(a5),d0		; adversaire choisi : carre de sa couleur en haut a droite
	cmp.w	#3,d0
	bhi.s	.na
	add.w	d0,d0
	lea	couleurs_adv(pc),a0
	move.w	(a0,d0.w),d4
	move.w	#300,d0
	moveq	#8,d1
	moveq	#12,d2
	moveq	#12,d3
	bsr	carre
.na:	tst.w	lancement		; lancement : nom de la mission (barre de sa taille)
	beq.s	.nl
	move.w	lancement_taille,d2
	lsr.w	#1,d2
	move.w	#CX,d0
	move.w	d2,d1
	lsr.w	#1,d1
	sub.w	d1,d0
	moveq	#30,d1
	moveq	#6,d3
	move.w	#$ffff,d4
	bsr	carre
.nl:	move.w	ent_x,d0		; curseur de la souris
	subq.w	#1,d0
	move.w	ent_y,d1
	subq.w	#1,d1
	moveq	#3,d2
	moveq	#3,d3
	move.w	#$ffe0,d4		; jaune
	bsr	carre
	movem.l	(sp)+,d0-d7/a0-a6
	rts

couleurs_adv:				; Salthi (rouge), Dralthi (orange), Krant (vert), Gratha (violet)
	dc.w	$f800,$fc00,$07e0,$f81f
couleurs:				; RGB565 par type d'objet (0-15)
	dc.w	$ffff,$ffff,$841f,$841f,$8410,$f800,$fc00,$ffff
	dc.w	$ffe0,$f81f,$ffff,$07ff,$07ff,$07ff,$ffff,$ffff

; Carre plein decoupe a l'ecran : a6 = ecran, d0.w = x, d1.w = y, d2.w = largeur, d3.w =
; hauteur, d4.w = couleur. Garde les registres.
carre:
	movem.l	d0-d3/d5/a0,-(sp)
	tst.w	d0			; decoupe
	bge.s	.x0
	add.w	d0,d2
	moveq	#0,d0
.x0:	tst.w	d1
	bge.s	.y0
	add.w	d1,d3
	moveq	#0,d1
.y0:	move.w	d0,d5
	add.w	d2,d5
	sub.w	#SCR_W,d5
	ble.s	.x1
	sub.w	d5,d2
.x1:	move.w	d1,d5
	add.w	d3,d5
	sub.w	#SCR_H,d5
	ble.s	.y1
	sub.w	d5,d3
.y1:	tst.w	d2
	ble.s	.f
	tst.w	d3
	ble.s	.f
	mulu.w	#SCR_W*2,d1
	move.l	a6,a0
	add.l	d1,a0
	ext.l	d0
	add.l	d0,a0
	add.l	d0,a0
	subq.w	#1,d3
.l:	move.w	d2,d5
	subq.w	#1,d5
	move.l	a0,-(sp)
.p:	move.w	d4,(a0)+
	dbra	d5,.p
	move.l	(sp)+,a0
	lea	SCR_W*2(a0),a0
	dbra	d3,.l
.f:	movem.l	(sp)+,d0-d3/d5/a0
	rts

msg_nm:		dc.b	"Branche non modelisee ",0
msg_ae:		dc.b	"Fin du vol : AE = ",0
msg_tours:	dc.b	", tours : ",0
	ifd	VERIF_TC
msg_vt:		dc.b	", pixels faux : ",0
	endc
	even

	include	"vol.i"
	include	"ia.i"
	include	"combat.i"
	include	"boucle.i"
	include	"mission.i"
	include	"asteroides.i"
	include	"entrees.i"
	ifd	AFFICHAGE
	include	"echelle.i"
	include	"pilotes.i"
	include	"texte.i"
	include	"cockpit.i"
	include	"instruments.i"
	include	"radio.i"
	include	"carte.i"
	include	"briefing.i"
	include	"autopilote.i"
	include	"mort.i"
	include	"ejection.i"
	include	"appontage.i"
	include	"debriefing.i"
	include	"fin_mission.i"
	include	"funerailles.i"
	include	"title_menu.i"
	include	"trainsim.i"
	include	"bar.i"
	include	"barracks.i"
	include	"depart.i"
	include	"afficher.i"
	endc
	include	"diag_code.i"
	ifd	DSP_GEOM
; DSP : chargeur par Dsp_ExecBoot (remet le DSP a zero), geom.a56 par le port hote, type 3 (fin),
; puis les tables des facteurs (commande 4 ; docs/dsp_geometrie.md)
dg_charger:
	movem.l	d0-d2/a0-a2,-(sp)
	clr.w	-(sp)
	move.l	#DSP_CHARGEUR_BOOT_MOTS,-(sp)
	pea	dg_chargeur
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	lea	dg_code,a0		; (apres un appel au systeme : registres recharges)
	move.w	#DSP_GEOM_MOTS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	dg_ecrire
	dbra	d1,.c
	moveq	#3,d0
	bsr	dg_ecrire
	moveq	#4,d0
	bsr	dg_ecrire
	lea	dg_tables,a0
	move.w	(a0)+,d1
	subq.w	#1,d1
.t:	move.l	(a0)+,d0
	bsr	dg_ecrire
	dbra	d1,.t
	movem.l	(sp)+,d0-d2/a0-a2
	rts
	include	"chargeur_dsp.i"
	include	"geom_dsp.i"
	endc

	section	data
msg_memoire:	dc.b	"Memoire insuffisante",13,10,0
	ifd	SOMME_ETAT
nom_somme:	dc.b	"SOMME.BIN",0
	endc
	even
donnees:
	incbin	"vol_etat.bin"
	even
donnees_mission:
	incbin	"mission.bin"
	ifd	AFFICHAGE
	cnop	0,4
images_bin:
	incbin	"images.bin"		; (make_images.py : fichiers du joueur)
	endc
	ifd	DSP_GEOM
	even
dg_chargeur:	incbin	"chargeur.boot"
	even
dg_code:	incbin	"geom.dsp"
	even
dg_tables:	incbin	"geom_tab.bin"
	even
	endc

	section	bss
	ifd	SOMME_ETAT
sommes:		ds.l	2000
sommes_n:	ds.l	1
	endc
ecran_avant:	ds.l	1		; affiche
rb_un:		ds.l	1		; replique suivante prete (repliques_boucle : brief_un, debrief_un)
db_joue:	ds.w	1		; debriefing du commandant joue (fm_avant_debrief)
fu_arg:		ds.w	1		; funerailles : 1 le joueur, 0 un ailier (funerailles)
tmn_held:	ds.b	128		; title menu : keys held (a press counts once)
kb_held:	ds.b	128		; keys held (kb_next)
kb_tables:	ds.l	1		; TOS keyboard tables (Keytbl), 0 : not read yet
nc_call:	ds.l	1		; new campaign : routine called by .logic0
scene_tab:	ds.l	1		; scene_play : the scene's routines
bt_k:		ds.w	1		; bar_talk : the conversation
nc_c282:	ds.w	1		; C282, 9D90 kept during the stages
nc_9d90:	ds.w	1
nc_key:		ds.w	1		; key given to ts_ne_key
tmn_buttons:	ds.b	1		; mouse buttons last seen
tmn_show:	ds.b	1		; cursor moved or screen changed : to be shown
	even
tmn_clean:	ds.b	64000		; the menu screen without the cursor
at_tenues:	ds.b	128		; touches tenues au debut de l'attente du debriefing (attente_db)
ecran_arriere:	ds.l	1		; en cours de dessin
derniere:	ds.l	1		; horloge50 du dernier tour (pas de 2 ticks)
tours:		ds.l	1		; tours joues (lancement compris)
lance_pas:	ds.l	1		; pas du lancement (TrainSim : F_3b4ee_pas ; campagne : F_3c0bb_pas)
lance_fin:	ds.l	1		; fin du lancement et de l'etape (F_etape_fin, F_mission_fin)
brief_m:	ds.l	1		; briefing : donnees de la mission, replique en cours
brief_k:	ds.w	1
brief_credit:	ds.l	1		; pas de 70 Hz dus, x 5
brief_vu:	ds.w	1		; (image a montrer)
campagne:	ds.b	1		; premiere mission de la campagne (touche 5, -DCAMPAGNE)
	even
lancement:	ds.w	1		; pas de lancement restants
msg:		ds.b	1024
	even
	ifd	ECRAN8
pal_sauve:	ds.l	256		; palette du systeme (registres du Videl) du bureau
	endc
	ifd	ECRAN16
bord_ancien:	ds.l	1		; registre de couleur 0 du bureau
bord_st:	ds.w	1		; registre 0 de la palette du ST ($ff8240) du bureau
	endc
travail:	ds.b	$10000		; segment des donnees de l'original (ordre 68000), a5
	ifd	AFFICHAGE
ecran_idx:	ds.b	64000		; ecran du jeu en index (VGA du PC)
vue_idx:	ds.b	320*200		; tampon de la vue (lignes de 320 octets ; Hornet : 105 lignes ; plein
					;  ecran du pilote automatique : 128, de la mort : 200 ; table FE70)
tas_loin:	ds.b	$10000		; tas lointain (segments $8000-$8FFF)
carte_pc:	ds.w	$10000		; place de chaque octet du PC dans a5 (pc_mot)
	endc
	ifd	DIAG
diag_v:		ds.l	1
diag_img:	ds.l	1
	endc
	ifd	BENCH
b_tour:		ds.l	1
b_saut:		ds.l	1
b_div:		ds.l	1
b_n1:		ds.l	1
b_conv:		ds.l	1
b_t0:		ds.l	1
b_n:		ds.w	1
	endc
