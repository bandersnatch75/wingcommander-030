; proto.s - prototype du moteur du vol (docs/prototype.md) : la scene du pire ecran (cockpit
; avant, 6 vaisseaux mis a l'echelle dont un qui remplit la vue, 100 etoiles), rendue par trois
; moteurs a comparer :
;   -DMOTEUR=8  : 8 bits ; dessin dans un tampon chunky (1 octet = 1 pixel), puis conversion
;                 chunky -> plans entrelaces de la bande des vitres (c2p8.i) ;
;   -DMOTEUR=16 : true color 16 bits (RGB565) ; dessin direct dans l'ecran, index -> couleur par
;                 la palette (table de 256 mots) ;
;   -DMOTEUR=816 : dessin 8 bits dans le tampon chunky (comme MOTEUR=8), puis la bande convertie
;                 en 16 bits par la palette (coeur de rendu commun : plans sur TT, 16 bits sur Falcon).
; Seule la bande des vitres du cockpit (lignes BANDE_Y0 a BANDE_Y1) change d'une image a l'autre :
; effacee, etoiles, vaisseaux, puis les parties opaques du cockpit par-dessus ; le reste de l'ecran
; (cockpit) est pose une fois au depart.
; Logique : un pas tous les 2 ticks de 50 Hz (25 pas/s, docs/decisions.md 2026-10-21) ; le pas
; avance dans un scenario de PAS pas precalcule (tools-py/make_proto.py).
; Variantes : -DBENCH=1 (chaque etape mesuree sur les PAS pas, resultat sur la console),
; -DFIGE=n (le pas n, puis l'image reste : captures comparees a tools-py/proto_ref.py).
; Donnees : build/data/proto.bin (incbin : tirees de la copie GOG ; prototype jamais diffuse).
; Echap : quitter.

	ifnd	MOTEUR
MOTEUR		equ	8
	endc
FEN_X0		equ	0
FEN_LARG	equ	320
	ifeq	MOTEUR-8
ECRAN8		equ	1		; ecran 8 bits en plans (sinon 16 bits)
VSETMODE_MODE	equ	$23		; BPS8 | PAL : 320x200, 256 couleurs
SCR_SIZE	equ	320*200
	else
ECRAN8		equ	0		; (falcon.i : $24 = BPS16 | PAL, ecran de 128000 octets)
	endc
	ifeq	MOTEUR-16
CHUNKY		equ	0		; dessin direct dans l'ecran 16 bits
LIGNE		equ	640		; octets par ligne de la cible du dessin
	else
CHUNKY		equ	1		; dessin dans le tampon chunky
LIGNE		equ	320
	endc

	include	"falcon.i"
	include	"ikbd.i"
	include	"proto.i"

NLIGNES		equ	BANDE_Y1-BANDE_Y0+1
MAX_PAS		equ	4		; pas rattrapes au plus par image
PIRE		equ	125		; (BENCH) pas du pire ecran : vaisseau 0 a l'echelle 2,2
REPET		equ	100

main:
	bsr	installer_ikbd
	move.l	a6,ecran_avant
	move.l	#SCR_SIZE,d0		; second ecran (ST-RAM, meme marge VGA)
	move.l	vga_marge,d1
	bsr	alloc_marge
	beq	.memoire
	move.l	d0,ecran_arriere
	ifne	CHUNKY
	move.w	#3,-(sp)		; tampon chunky (320x200 octets, n'importe quelle memoire)
	move.l	#320*200,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq	.memoire
	move.l	d0,chunky
	endc
	ifne	ECRAN8
	move.l	adr_palette,a0		; palette : sauvee, puis celle du jeu (GAME.PAL)
	lea	pal_sauve,a1
	move.w	#255,d0
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	bsr	vsync
	lea	donnees+P_PAL8,a0
	move.l	adr_palette,a1
	move.w	#255,d0
.pp:	move.l	(a0)+,(a1)+
	dbra	d0,.pp
	endc
	move.l	ecran_avant,a1		; le cockpit entier dans les deux ecrans
	bsr	poser_cockpit
	move.l	ecran_arriere,a1
	bsr	poser_cockpit

	ifd	BENCH
	bsr	mesures
	bra	.fin
	endc

	ifd	FIGE			; le pas FIGE, puis l'image reste jusqu'a Echap
	move.w	#FIGE,pas
	move.l	ecran_arriere,a0
	bsr	rendu
	move.l	ecran_arriere,a0
	bsr	show_screen
.fige:	bsr	vsync
	tst.b	touches+TOUCHE_ECHAP
	beq.s	.fige
	bra	.fin
	endc

	bsr	horloge50
	move.l	d0,derniere
.boucle:
	bsr	horloge50		; ticks de 50 Hz ecoules (+ le reste) -> pas de 2 ticks
	move.l	d0,d1
	sub.l	derniere,d1
	move.l	d0,derniere
	add.l	reste,d1
	moveq	#1,d0
	and.l	d1,d0
	move.l	d0,reste
	lsr.l	#1,d1
	cmp.l	#MAX_PAS,d1
	bls.s	.np
	moveq	#MAX_PAS,d1
.np:	subq.w	#1,d1
	bmi.s	.rendu
.pas:	bsr	logique
	dbra	d1,.pas
	tst.b	touches+TOUCHE_ECHAP
	bne.s	.fin
.rendu:	move.l	ecran_arriere,a0
	bsr	rendu
	move.l	ecran_arriere,a0
	bsr	show_screen
	bsr	vsync
	move.l	ecran_avant,d0
	move.l	ecran_arriere,ecran_avant
	move.l	d0,ecran_arriere
	bra.s	.boucle

.memoire:
	move.l	#msg_memoire,exit_msg
	bra.s	.sortie
.fin:
	ifne	ECRAN8
	lea	pal_sauve,a0
	move.l	adr_palette,a1
	move.w	#255,d0
.pr:	move.l	(a0)+,(a1)+
	dbra	d0,.pr
	endc
.sortie:
	bsr	retirer_ikbd
	rts

; Un pas de logique : le pas suivant du scenario (en boucle).
logique:
	move.w	pas,d0
	addq.w	#1,d0
	cmp.w	#PAS,d0
	blo.s	.p
	moveq	#0,d0
.p:	move.w	d0,pas
	rts

; Rendu de l'etat (pas) dans l'ecran a0.
rendu:
	move.l	a0,ecran_dessin
	ifne	CHUNKY
	move.l	chunky,cible
	else
	move.l	a0,cible
	endc
	bsr	effacer_bande
	bsr	etoiles
	bsr	vaisseaux
	bsr	cockpit_bande
	ifne	ECRAN8
	bsr	c2p_bande
	endc
	ifeq	MOTEUR-816
	bsr	conv16_bande
	endc
	rts

; Bande des vitres au noir (index 0 ; RGB565 0).
effacer_bande:
	movem.l	d0-d7/a0-a4,-(sp)
	move.l	cible,a0
	add.l	#(BANDE_Y1+1)*LIGNE,a0
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	sub.l	a1,a1
	sub.l	a2,a2
	sub.l	a3,a3
	sub.l	a4,a4
	move.w	#NLIGNES*LIGNE/48-1,-(sp)
.e:	movem.l	d0-d7/a1-a4,-(a0)
	subq.w	#1,(sp)
	bpl.s	.e
	addq.l	#2,sp
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; Etoiles (fixes dans ce prototype) : NETOILES points x, y, couleur.
etoiles:
	movem.l	d0-d2/d7/a0-a1/a5,-(sp)
	lea	donnees+P_ETOILES,a0
	lea	donnees+P_PAL16,a5
	move.l	cible,a1
	moveq	#NETOILES-1,d7
.e:	movem.w	(a0)+,d0-d2
	mulu	#LIGNE,d1
	ifne	CHUNKY
	add.w	d0,d1
	move.b	d2,(a1,d1.l)
	else
	ext.l	d0			; (y * 640 depasse 65535 : addition sur 32 bits)
	add.l	d0,d1
	add.l	d0,d1
	move.w	(a5,d2.w*2),(a1,d1.l)
	endc
	dbra	d7,.e
	movem.l	(sp)+,d0-d2/d7/a0-a1/a5
	rts

; Les NV vaisseaux du pas courant (du dernier au premier : le vaisseau 0, le plus proche quand il
; remplit la vue, est dessine en dernier).
vaisseaux:
	movem.l	d0-d7/a0-a2,-(sp)
	move.w	pas,d0
	mulu	#NV*16,d0
	lea	donnees+P_SCENARIO,a2
	add.l	d0,a2
	lea	NV*16(a2),a2
	moveq	#NV-1,d7
.v:	lea	-16(a2),a2
	movem.w	(a2),d0-d1		; x, y
	move.l	4(a2),d2		; echelle
	move.l	8(a2),d3		; inverse
	move.w	12(a2),d4		; image
	lea	donnees+P_IMAGES,a0
	move.l	(a0,d4.w*4),d4
	lea	donnees,a0
	add.l	d4,a0
	bsr	dessiner_vaisseau
	dbra	d7,.v
	movem.l	(sp)+,d0-d7/a0-a2
	rts

; Vaisseau mis a l'echelle (plus proche voisin), decoupe a la bande et a l'ecran.
; a0 = image, d0.w = x, d1.w = y (point chaud a l'ecran), d2.l = echelle (16.16, ecran/image),
; d3.l = inverse (16.16, image/ecran). Lignes de l'ecran j : ligne de l'image = acc >> 16
; (acc += inverse) ; segment [sx, sx+n[ de l'image -> [x + (sx-gx)*e, x + (sx+n-gx)*e[ a l'ecran,
; pixels lus a l'index acc >> 16 (acc += inverse). Preserve les registres.
dessiner_vaisseau:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	d0,v_x
	move.l	d2,v_ech
	move.l	d3,v_inv
	move.w	4(a0),v_gx
	move.w	2(a0),v_h
	move.w	6(a0),d4		; haut = y - plancher(gy * e)
	ext.l	d4
	muls.l	d2,d4
	swap	d4
	move.w	d1,d5
	sub.w	d4,d5
	move.w	2(a0),d4		; lignes a l'ecran = plancher(h * e)
	ext.l	d4
	muls.l	d2,d4
	swap	d4
	tst.w	d4
	ble	.fin
	clr.l	v_racc
	cmp.w	#BANDE_Y0,d5		; decoupe en haut
	bge.s	.t1
	move.w	#BANDE_Y0,d6
	sub.w	d5,d6
	sub.w	d6,d4
	ble	.fin
	and.l	#$ffff,d6
	mulu.l	d3,d6
	move.l	d6,v_racc
	move.w	#BANDE_Y0,d5
.t1:	move.w	d5,d6			; decoupe en bas
	add.w	d4,d6
	subq.w	#1,d6
	cmp.w	#BANDE_Y1,d6
	ble.s	.t2
	move.w	#BANDE_Y1,d4
	sub.w	d5,d4
	addq.w	#1,d4
	ble	.fin
.t2:	move.w	d4,v_nl
	move.l	cible,a1
	mulu	#LIGNE,d5
	add.l	d5,a1			; a1 = premiere ligne
	lea	donnees+P_PAL16,a5

.ligne:	move.l	v_racc,d0		; ligne de l'image
	swap	d0
	cmp.w	v_h,d0
	blo.s	.lh
	move.w	v_h,d0
	subq.w	#1,d0
.lh:	add.w	d0,d0
	move.w	8(a0,d0.w),d0
	lea	(a0,d0.w),a2		; a2 = segments de la ligne
	move.w	(a2)+,d5
	subq.w	#1,d5
	bmi	.lf

.seg:	move.w	(a2)+,d0		; sx
	move.w	(a2)+,d4		; n
	move.l	a2,a3			; a3 = pixels
	move.w	d4,d1
	addq.w	#1,d1
	and.w	#-2,d1
	add.w	d1,a2
	sub.w	v_gx,d0
	move.w	d0,d1
	add.w	d4,d1
	ext.l	d0
	ext.l	d1
	muls.l	v_ech,d0
	muls.l	v_ech,d1
	swap	d0
	swap	d1
	add.w	v_x,d0			; d0 = X0, d1 = X1 (exclu)
	add.w	v_x,d1
	moveq	#0,d6			; acc de depart
	tst.w	d0
	bpl.s	.g
	move.w	d0,d6			; decoupe a gauche : acc = (-X0) * inverse
	neg.w	d6
	and.l	#$ffff,d6
	mulu.l	v_inv,d6
	moveq	#0,d0
.g:	cmp.w	#320,d1
	ble.s	.d
	move.w	#320,d1
.d:	move.w	d1,d7
	sub.w	d0,d7
	ble.s	.sf
	subq.w	#1,d7
	ifne	CHUNKY
	lea	(a1,d0.w),a4
	else
	lea	(a1,d0.w*2),a4
	endc
	move.w	d6,d1			; fraction
	swap	d6
	move.w	d6,d0			; index
	move.l	v_inv,d2		; d2.w = fraction du pas, d3.w = partie entiere
	move.l	d2,d3
	swap	d3
	ifne	CHUNKY
.px:	move.b	(a3,d0.w),(a4)+
	add.w	d2,d1
	addx.w	d3,d0
	dbra	d7,.px
	else
	moveq	#0,d6
.px:	move.b	(a3,d0.w),d6
	move.w	(a5,d6.w*2),(a4)+
	add.w	d2,d1
	addx.w	d3,d0
	dbra	d7,.px
	endc
.sf:	dbra	d5,.seg

.lf:	move.l	v_inv,d0
	add.l	d0,v_racc
	lea	LIGNE(a1),a1
	subq.w	#1,v_nl
	bne	.ligne
.fin:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Parties opaques du cockpit dans la bande, par-dessus l'espace : segments y, x, n, pixels.
cockpit_bande:
	movem.l	d0-d7/a0-a1/a5,-(sp)
	lea	donnees+P_COCK_BANDE,a0
	lea	donnees+P_PAL16,a5
	move.w	(a0)+,d7
	subq.w	#1,d7
.s:	movem.w	(a0)+,d0-d2		; y, x, n
	move.l	cible,a1
	mulu	#LIGNE,d0
	add.l	d0,a1
	ifne	CHUNKY
	add.w	d1,a1
	else
	add.w	d1,a1
	add.w	d1,a1
	endc
	moveq	#1,d3
	and.w	d2,d3			; octet de bourrage si n impair
	subq.w	#1,d2
	ifne	CHUNKY
.c:	move.b	(a0)+,(a1)+
	dbra	d2,.c
	else
	moveq	#0,d6
.c:	move.b	(a0)+,d6
	move.w	(a5,d6.w*2),(a1)+
	dbra	d2,.c
	endc
	add.w	d3,a0
	dbra	d7,.s
	movem.l	(sp)+,d0-d7/a0-a1/a5
	rts

; Cockpit entier (320x200, transparent = noir) dans l'ecran a1.
poser_cockpit:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	donnees+P_COCKPIT,a0
	ifne	ECRAN8
	move.w	#320*200/32,c2p_n
	bsr	c2p_bloc
	else
	lea	donnees+P_PAL16,a5
	move.l	#320*200-1,d7
	moveq	#0,d6
.c:	move.b	(a0)+,d6
	move.w	(a5,d6.w*2),(a1)+
	subq.l	#1,d7
	bpl.s	.c
	endc
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	ifne	ECRAN8
; Bande des vitres : tampon chunky -> plans de l'ecran en cours de dessin.
c2p_bande:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	cible,a0
	add.l	#BANDE_Y0*320,a0
	move.l	ecran_dessin,a1
	add.l	#BANDE_Y0*320,a1
	move.w	#NLIGNES*320/32,c2p_n
	bsr.s	c2p_bloc
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; c2p_n fois 32 pixels de a0 (chunky) -> 2 groupes de 16 pixels en a1 (plans entrelaces).
; Modifie d0-d7/a0-a1/a6.
c2p_bloc:
.l:
	include	"c2p8.i"
	lea	32(a1),a1
	subq.w	#1,c2p_n
	bne	.l
	rts
	endc

	ifeq	MOTEUR-816
; Bande des vitres : tampon chunky -> ecran 16 bits en cours de dessin (index -> RGB565).
conv16_bande:
	movem.l	d0-d7/a0-a1/a5,-(sp)
	move.l	cible,a0
	add.l	#BANDE_Y0*320,a0
	move.l	ecran_dessin,a1
	add.l	#BANDE_Y0*640,a1
	lea	donnees+P_PAL16,a5
	move.w	#NLIGNES*320/4-1,d7
	moveq	#0,d0
.c:	move.l	(a0)+,d1		; 4 pixels par lecture
	rol.l	#8,d1
	move.b	d1,d0
	move.w	(a5,d0.w*2),(a1)+
	rol.l	#8,d1
	move.b	d1,d0
	move.w	(a5,d0.w*2),(a1)+
	rol.l	#8,d1
	move.b	d1,d0
	move.w	(a5,d0.w*2),(a1)+
	rol.l	#8,d1
	move.b	d1,d0
	move.w	(a5,d0.w*2),(a1)+
	dbra	d7,.c
	movem.l	(sp)+,d0-d7/a0-a1/a5
	rts
	endc

	ifd	BENCH
; Chaque etape repetee sur les PAS pas du scenario (compteur a 200 Hz, $4ba), puis le rendu
; complet ; resultats (dixiemes de ms par image) dans le message de sortie (console).
mesures:
	move.w	#1,sortie_attente	; (vraie machine : le temps de lire le resultat)
	lea	texte,a0
	move.l	a0,exit_msg
	lea	t_titre,a1
	bsr	copier
	move.l	ecran_arriere,ecran_dessin
	ifne	CHUNKY
	move.l	chunky,cible
	else
	move.l	ecran_arriere,cible
	endc
	lea	etapes,a2
.e:	move.l	(a2)+,d0
	beq.s	.pire
	move.l	d0,a3			; routine
	move.l	(a2)+,a1		; nom
	bsr	copier
	move.l	a0,-(sp)		; (a0 : texte)
	clr.w	pas
	move.l	$4ba.w,d6
.p:	move.l	ecran_arriere,a0
	jsr	(a3)
	bsr	logique
	tst.w	pas
	bne.s	.p
	move.l	$4ba.w,d0
	move.l	(sp)+,a0
	sub.l	d6,d0
	mulu	#50,d0			; ticks de 5 ms -> dixiemes de ms par image
	divu	#PAS,d0
	and.l	#$ffff,d0
	divu	#10,d0
	move.l	d0,d5
	bsr	utoa
	move.b	#',',(a0)+
	swap	d5
	add.b	#'0',d5
	move.b	d5,(a0)+
	lea	t_ms,a1
	bsr	copier
	bra.s	.e
.pire:	lea	etapes_pire,a2		; le pire pas (vaisseau proche a l'echelle 2,2), REPET fois
.e2:	move.l	(a2)+,d0
	beq.s	.f
	move.l	d0,a3
	move.l	(a2)+,a1
	bsr	copier
	move.l	a0,-(sp)
	move.w	#REPET-1,d7
	move.l	$4ba.w,d6
.p2:	move.w	#PIRE,pas
	move.l	ecran_arriere,a0
	jsr	(a3)
	dbra	d7,.p2
	move.l	$4ba.w,d0
	move.l	(sp)+,a0
	sub.l	d6,d0
	mulu	#50,d0
	divu	#REPET,d0
	and.l	#$ffff,d0
	divu	#10,d0
	move.l	d0,d5
	bsr	utoa
	move.b	#',',(a0)+
	swap	d5
	add.b	#'0',d5
	move.b	d5,(a0)+
	lea	t_ms,a1
	bsr	copier
	bra.s	.e2
.f:	clr.b	(a0)
	rts

copier:	move.b	(a1)+,(a0)+
	bne.s	copier
	subq.l	#1,a0
	rts

	section	data
etapes:	dc.l	effacer_bande,t_eff
	dc.l	etoiles,t_eto
	dc.l	vaisseaux,t_vai
	dc.l	cockpit_bande,t_coc
	ifne	ECRAN8
	dc.l	c2p_bande,t_c2p
	endc
	ifeq	MOTEUR-816
	dc.l	conv16_bande,t_c16
	endc
	dc.l	rendu,t_tot
	dc.l	0
etapes_pire:
	dc.l	vaisseaux,t_vai_p
	dc.l	rendu,t_tot_p
	dc.l	0
	ifeq	MOTEUR-8
t_titre:	dc.b	"MESURE moteur 8 bits (chunky + c2p), ms par image :",13,10,0
	endc
	ifeq	MOTEUR-816
t_titre:	dc.b	"MESURE moteur chunky 8 bits + conversion 16 bits, ms par image :",13,10,0
	endc
	ifeq	MOTEUR-16
t_titre:	dc.b	"MESURE moteur 16 bits (true color), ms par image :",13,10,0
	endc
t_eff:	dc.b	"MESURE  effacement de la bande : ",0
t_eto:	dc.b	"MESURE  etoiles                : ",0
t_vai:	dc.b	"MESURE  vaisseaux              : ",0
t_coc:	dc.b	"MESURE  cockpit dans la bande  : ",0
t_c2p:	dc.b	"MESURE  chunky -> plans        : ",0
t_c16:	dc.b	"MESURE  chunky -> 16 bits      : ",0
t_tot:	dc.b	"MESURE  rendu complet          : ",0
t_vai_p:	dc.b	"MESURE  vaisseaux, pire pas    : ",0
t_tot_p:	dc.b	"MESURE  rendu complet, pire pas: ",0
t_ms:	dc.b	" ms",13,10,0
	section	bss
texte:	ds.b	1024
	endc

	section	data
msg_memoire:	dc.b	"Memoire insuffisante",13,10,0
	even
donnees:	incbin	"proto.bin"
	even

	section	bss
ecran_avant:	ds.l	1
ecran_arriere:	ds.l	1
ecran_dessin:	ds.l	1		; ecran en cours de dessin
cible:		ds.l	1		; ou l'on dessine : tampon chunky (8 bits) ou l'ecran (16 bits)
chunky:		ds.l	1
derniere:	ds.l	1
reste:		ds.l	1		; tick de 50 Hz pas encore consomme (pas de 2 ticks)
pas:		ds.w	1		; etat : pas du scenario
c2p_n:		ds.w	1
v_x:		ds.w	1		; (dessiner_vaisseau)
v_gx:		ds.w	1
v_h:		ds.w	1
v_nl:		ds.w	1
v_ech:		ds.l	1
v_inv:		ds.l	1
v_racc:		ds.l	1
pal_sauve:	ds.l	256
