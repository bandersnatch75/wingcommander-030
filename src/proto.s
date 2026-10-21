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
; -DSALE=1 (16 bits : rectangles sales : on n'efface que les vitres des rectangles ou l'on a
; dessine la derniere fois dans cet ecran, et le cockpit n'est repose que dans les rectangles de
; l'image ; rendu identique), -DSUITE=1 avec FIGE (les pas 0 a FIGE rendus a la suite dans les
; deux ecrans, comme en jeu : verifie les rectangles sales),
; -DROT=1 (vaisseaux tournes d'un angle de roulis par src/echelle.i, comme l'original : en 16
; bits, reduits et agrandis ; en chunky, reduits seulement ; BENCH : aussi le pas PIRE_R,
; vaisseau 0 reduit le plus grand),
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
	ifd	ROT
ECH_BPP		equ	2-CHUNKY
ECH_LIGNE	equ	LIGNE
	include	"echelle.i"
	endc

NLIGNES		equ	BANDE_Y1-BANDE_Y0+1
MAX_PAS		equ	4		; pas rattrapes au plus par image
PIRE		equ	125		; (BENCH) pas du pire ecran : vaisseau 0 a l'echelle 2,2 (s = $233)
REPET		equ	100

main:
	bsr	installer_ikbd
	ifd	SANS_DISQUETTE		; (mesure : le TOS saute la gestion de la disquette a la VBL)
	move.w	#1,$43e.w		; flock
	endc
	ifd	VBL_NU			; (mesure : VBL reduite aux compteurs, comme le jeu TOS coupe ;
	move.l	$70.w,vbl_tos		;  l'ecran n'est plus change par le TOS : mesures seulement)
	move.l	#vbl_nue,$70.w
	endc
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
	ifd	ROT
	move.l	#donnees+P_TRIG,ech_trig
	move.l	#donnees+P_PAL16,ech_palette
	lea	ech_clip,a0		; decoupe : la bande des vitres
	clr.w	(a0)+
	move.w	#BANDE_Y0,(a0)+
	move.w	#319,(a0)+
	move.w	#BANDE_Y1,(a0)+
	clr.w	ech_etat
	clr.w	ech_drap
	endc
	move.l	ecran_avant,a1		; le cockpit entier dans les deux ecrans
	bsr	poser_cockpit
	move.l	ecran_arriere,a1
	bsr	poser_cockpit

	ifd	BENCH
	bsr	mesures
	bra	.fin
	endc

	ifd	PROFIL_PAS		; (profil : le pas PROFIL_PAS rendu sans fin)
.pp:	move.w	#PROFIL_PAS,pas
	move.l	ecran_arriere,a0
	bsr	rendu
	bra.s	.pp
	endc

	ifd	FIGE			; le pas FIGE, puis l'image reste jusqu'a Echap
	ifd	SUITE
	clr.w	pas			; (les pas 0 a FIGE, ecrans alternes)
.su:	move.l	ecran_arriere,a0
	bsr	rendu
	move.l	ecran_avant,d0
	move.l	ecran_arriere,ecran_avant
	move.l	d0,ecran_arriere
	cmp.w	#FIGE,pas
	beq.s	.vu
	bsr	logique
	bra.s	.su
.vu:	move.l	ecran_avant,a0
	else
	move.w	#FIGE,pas
	move.l	ecran_arriere,a0
	bsr	rendu
	move.l	ecran_arriere,a0
	endc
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
	ifne	ECRAN8			; (16 bits : .sortie suit directement)
	bra.s	.sortie
	endc
.fin:
	ifne	ECRAN8
	lea	pal_sauve,a0
	move.l	adr_palette,a1
	move.w	#255,d0
.pr:	move.l	(a0)+,(a1)+
	dbra	d0,.pr
	endc
.sortie:
	ifd	VBL_NU
	move.l	vbl_tos,$70.w
	endc
	ifd	SANS_DISQUETTE
	clr.w	$43e.w
	endc
	bsr	retirer_ikbd
	rts

	ifd	VBL_NU
vbl_nue:
	addq.l	#1,$462.w		; _vbclock
	addq.l	#1,$466.w		; _frlock
	rte
	endc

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
	ifd	SALE
	bsr	sale_slot
	bsr	effacer_sale
	move.l	sale_cour,a0
	clr.w	4(a0)			; (les rectangles de cette image vont remplacer les anciens)
	else
	bsr	effacer_bande
	endc
	bsr	etoiles
	bsr	vaisseaux
	ifd	SALE
	bsr	cockpit_sale
	else
	bsr	cockpit_bande
	endc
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
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	pas,d0
	mulu	#NV*8,d0
	lea	donnees+P_SCENARIO,a2
	add.l	d0,a2
	lea	NV*8(a2),a2
	moveq	#NV-1,d7
.v:	subq.l	#8,a2
	movem.w	(a2),d0-d3		; x, y, echelle (8.8), image
	ifd	ROT
	ifne	CHUNKY			; (agrandissement tourne : 16 bits seulement)
	cmp.w	#$100,d2
	bhs	.droit
	endc
	movem.l	d0-d7/a0-a5,-(sp)	; tourne (src/echelle.i)
	move.w	d0,ech_x
	move.w	d1,ech_y
	move.w	d2,ech_s
	move.l	a2,d0			; angle : entree de P_ANGLES parallele au scenario
	sub.l	#donnees+P_SCENARIO,d0
	lsr.l	#2,d0
	lea	donnees+P_ANGLES,a0
	move.w	(a0,d0.l),ech_angle
	ifd	ANGLE0
	clr.w	ech_angle		; (mesure : sans rotation, par rot_droit)
	endc
	move.l	cible,ech_cible
	lea	donnees+P_IMAGES_R,a0
	move.l	(a0,d3.w*4),d3
	lea	donnees,a0
	add.l	d3,a0
	bsr	ech_dessiner
	ifd	SALE
	tst.w	ech_nboite
	beq.s	.rv
	movem.w	ech_boite,d0-d3		; boite de l'original + 1 pixel (l'original peut en sortir
	subq.w	#1,d0			; d'un pixel ; en x = -1, il ecrit a la fin de la ligne
	bge.s	.r0			; precedente : bord de l'ecran -> toute la largeur)
	moveq	#0,d0
	move.w	#319,d2
.r0:	addq.w	#1,d2
	cmp.w	#319,d2
	ble.s	.r1
	moveq	#0,d0
	move.w	#319,d2
.r1:	subq.w	#1,d1
	cmp.w	#BANDE_Y0,d1
	bge.s	.r2
	move.w	#BANDE_Y0,d1
.r2:	addq.w	#1,d3
	cmp.w	#BANDE_Y1,d3
	ble.s	.r3
	move.w	#BANDE_Y1,d3
.r3:	bsr	noter_rect
.rv:
	endc
	movem.l	(sp)+,d0-d7/a0-a5
	bra.s	.suiv
.droit:
	endc
	lea	donnees+P_IMAGES,a0
	move.l	(a0,d3.w*4),d3
	lea	donnees,a0
	add.l	d3,a0
	bsr	dessiner_vaisseau
	ifd	SALE
	bsr	boite_droite
	endc
.suiv:	dbra	d7,.v
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Vaisseau mis a l'echelle comme l'original (SUPERTM.DRV, sans rotation : docs/analyse.md,
; tools-py/wc/echelle.py), decoupe a la bande et a l'ecran. a0 = image, d0.w = x, d1.w = y (point
; chaud a l'ecran), d2.w = echelle s (8.8). G, Ht : etendues gauche et haute (point chaud) ;
; X0 = x - (G*s >> 8), accx = -(G*s) & $ff ; Y0, accy de meme ; la colonne c couvre
; X0 + [(c*s + accx) >> 8, ((c+1)*s + accx) >> 8[, la ligne r de meme. Preserve les registres.
dessiner_vaisseau:
	movem.l	d0-d7/a0-a6,-(sp)
	move.w	d2,v_s
	move.w	4(a0),d4		; X0, accx
	mulu	d2,d4
	move.b	d4,d5
	neg.b	d5
	move.b	d5,v_accx
	lsr.l	#8,d4
	sub.w	d4,d0
	move.w	d0,v_x0
	move.w	6(a0),d4		; Y0, accy
	mulu	d2,d4
	moveq	#0,d5
	move.b	d4,d5
	neg.b	d5			; d5.l = accumulateur des lignes (r*s + accy)
	lsr.l	#8,d4
	sub.w	d4,d1			; d1 = Y0
	moveq	#0,d6			; d6 = r
	moveq	#0,d2
	move.w	v_s,d2			; d2.l = s
.ligne:	move.l	d5,d3			; ya = Y0 + acc >> 8
	lsr.l	#8,d3
	add.w	d1,d3
	add.l	d2,d5
	move.l	d5,d4			; yb = Y0 + (acc + s) >> 8
	lsr.l	#8,d4
	add.w	d1,d4
	cmp.w	#BANDE_Y1,d3		; (les lignes descendent : au-dela de la bande, fini)
	bgt.s	.fin
	cmp.w	#BANDE_Y0,d3
	bge.s	.y0
	move.w	#BANDE_Y0,d3
.y0:	cmp.w	#BANDE_Y1+1,d4
	ble.s	.y1
	move.w	#BANDE_Y1+1,d4
.y1:	sub.w	d3,d4			; lignes d'ecran de la ligne r
	ble.s	.lsuiv
	subq.w	#1,d4
.rep:	bsr.s	ligne_vaisseau		; (a0 image, d6 = r, d3 = y)
	addq.w	#1,d3
	dbra	d4,.rep
.lsuiv:	addq.w	#1,d6
	cmp.w	2(a0),d6
	blo.s	.ligne
.fin:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Ligne r (d6) de l'image a0 a la ligne d'ecran y (d3), avec v_x0, v_accx, v_s. Preserve les
; registres.
ligne_vaisseau:
	movem.l	d0-d7/a0-a5,-(sp)
	move.l	cible,a1
	mulu	#LIGNE,d3
	add.l	d3,a1			; a1 = ligne d'ecran
	lea	donnees+P_PAL16,a5
	add.w	d6,d6
	move.w	8(a0,d6.w),d6
	lea	(a0,d6.w),a2		; segments de la ligne
	move.w	(a2)+,d5
	subq.w	#1,d5
	bmi	.f
	move.b	v_s+1,d2		; d2.b = fraction de s, d3.w = partie entiere
	moveq	#0,d3
	move.b	v_s,d3
.seg:	move.w	(a2)+,d0		; sx
	move.w	(a2)+,d7		; n
	move.l	a2,a3			; pixels
	move.w	d7,d4
	addq.w	#1,d4
	and.w	#-2,d4
	add.w	d4,a2
	mulu	v_s,d0			; acc = sx*s + accx
	moveq	#0,d4
	move.b	v_accx,d4
	add.l	d4,d0
	move.b	d0,d1			; d1.b = fraction
	lsr.l	#8,d0
	add.w	v_x0,d0			; d0 = premiere colonne d'ecran
	subq.w	#1,d7
	bmi.s	.sf
	; fin du segment = d0 + ((n*s + fraction) >> 8) : dans l'ecran -> chemin rapide
	move.w	d7,d4
	addq.w	#1,d4
	mulu	v_s,d4
	moveq	#0,d6
	move.b	d1,d6
	add.l	d6,d4
	lsr.l	#8,d4
	add.w	d0,d4			; d4 = fin (exclue)
	tst.w	d0
	bmi.s	.lent
	cmp.w	#320,d4
	bgt.s	.lent
	ifne	CHUNKY
	lea	(a1,d0.w),a4
.px:	move.b	(a3)+,d6
	moveq	#0,d4
	add.b	d2,d1			; X = retenue de la fraction
	addx.w	d3,d4			; pixels a ecrire = partie entiere + retenue
	subq.w	#1,d4
	bmi.s	.pn
.pr:	move.b	d6,(a4)+
	dbra	d4,.pr
.pn:	dbra	d7,.px
	else
	lea	(a1,d0.w*2),a4
	moveq	#0,d6
.px:	move.b	(a3)+,d6
	moveq	#0,d4
	add.b	d2,d1
	addx.w	d3,d4
	subq.w	#1,d4
	bmi.s	.pn			; (pixel saute : couleur non convertie)
	move.w	(a5,d6.w*2),d0		; couleur
.pr:	move.w	d0,(a4)+
	dbra	d4,.pr
.pn:	dbra	d7,.px
	endc
.sf:	dbra	d5,.seg
.f:	movem.l	(sp)+,d0-d7/a0-a5
	rts
	; segment qui deborde de l'ecran : chaque pixel teste (d0 = colonne courante)
.lent:	moveq	#0,d6
.lp:	move.b	(a3)+,d6
	moveq	#0,d4
	add.b	d2,d1
	addx.w	d3,d4
	subq.w	#1,d4
	bmi.s	.ln
.lr:	cmp.w	#320,d0
	bhs.s	.lx			; (non signe : < 0 ou >= 320)
	ifne	CHUNKY
	move.b	d6,(a1,d0.w)
	else
	move.w	(a5,d6.w*2),(a1,d0.w*2)
	endc
.lx:	addq.w	#1,d0
	dbra	d4,.lr
.ln:	dbra	d7,.lp
	bra.s	.sf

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


	ifd	SALE
; Rectangles sales (-DSALE=1, 16 bits). Chaque ecran (deux emplacements, reconnus par leur
; adresse) garde les rectangles ou l'on a dessine des vaisseaux la derniere fois qu'il a servi.
; Hors de ces rectangles, la bande est deja juste (vitres noires, etoiles fixes, cockpit) : on
; n'efface que les vitres de ces rectangles (P_FENETRES), et l'on ne repose le cockpit (deja en
; RGB565, P_COCK16) que dans les rectangles de l'image courante. Rendu identique a l'effacement
; complet (scripts : SUITE + comparaison des captures). Etoiles sous le cockpit opaque : retirees
; des donnees (jamais visibles, mais plus recouvertes a chaque image).
SALE_MAX	equ	8
SLOT_T		equ	6+SALE_MAX*8

; -> sale_cour : emplacement de l'ecran cible (adresse.l, nombre.w, rectangles x0, y0, x1, y1)
sale_slot:
	lea	sale_slots,a0
	move.l	cible,d0
	cmp.l	(a0),d0
	beq.s	.ok
	cmp.l	SLOT_T(a0),d0
	beq.s	.o1
	tst.l	(a0)			; nouvel ecran (cockpit pose, vitres noires) : liste vide
	beq.s	.n
	lea	SLOT_T(a0),a0
.n:	move.l	d0,(a0)
	clr.w	4(a0)
	bra.s	.ok
.o1:	lea	SLOT_T(a0),a0
.ok:	move.l	a0,sale_cour
	rts

; d0-d3 = rectangle (x0, y0, x1, y1, dans la bande) -> liste de l'image courante ; un rectangle
; qui en chevauche un autre est fusionne avec lui (boite englobante), pour ne jamais effacer ni
; reposer deux fois les memes pixels. Modifie d0-d4, a0, a1.
noter_rect:
.re:	move.l	sale_cour,a0
	move.w	4(a0),d4
	lea	6(a0),a1
	bra.s	.c_
.c:	cmp.w	4(a1),d0		; chevauchement : r.x1 >= x0, r.x0 <= x1, r.y1 >= y0, r.y0 <= y1
	bgt.s	.n
	cmp.w	(a1),d2
	blt.s	.n
	cmp.w	6(a1),d1
	bgt.s	.n
	cmp.w	2(a1),d3
	blt.s	.n
	cmp.w	(a1),d0			; fusion : boite englobante
	ble.s	.f0
	move.w	(a1),d0
.f0:	cmp.w	2(a1),d1
	ble.s	.f1
	move.w	2(a1),d1
.f1:	cmp.w	4(a1),d2
	bge.s	.f2
	move.w	4(a1),d2
.f2:	cmp.w	6(a1),d3
	bge.s	.f3
	move.w	6(a1),d3
.f3:	subq.w	#1,4(a0)		; on retire r (remplace par le dernier), et on recommence
	move.w	4(a0),d4
	lsl.w	#3,d4
	move.l	6(a0,d4.w),(a1)
	move.l	10(a0,d4.w),4(a1)
	bra.s	.re
.n:	addq.l	#8,a1
.c_:	dbra	d4,.c
	move.w	4(a0),d4
	cmp.w	#SALE_MAX,d4
	bhs.s	.plein
	addq.w	#1,4(a0)
	lsl.w	#3,d4
	lea	6(a0,d4.w),a0
	movem.w	d0-d3,(a0)
	rts
.plein:	lea	6+(SALE_MAX-1)*8(a0),a0	; (trop de rectangles : le dernier devient la bande)
	clr.w	(a0)+
	move.w	#BANDE_Y0,(a0)+
	move.w	#319,(a0)+
	move.w	#BANDE_Y1,(a0)
	rts

; Boite d'un vaisseau droit (dessiner_vaisseau) : (a2) = x, y, echelle, image ; X0 = x - (G x s
; >> 8), largeur (L x s >> 8) + 1, de meme en y ; limitee a la bande. Garde les registres.
boite_droite:
	movem.l	d0-d7/a0,-(sp)
	movem.w	(a2),d0-d3
	lea	donnees+P_IMAGES,a0
	move.l	(a0,d3.w*4),d3
	lea	donnees,a0
	add.l	d3,a0
	move.w	4(a0),d4		; x0
	mulu	d2,d4
	lsr.l	#8,d4
	sub.w	d4,d0
	move.w	(a0),d5			; x1 = x0 + (L x s >> 8) + 1
	mulu	d2,d5
	lsr.l	#8,d5
	add.w	d0,d5
	addq.w	#1,d5
	move.w	6(a0),d4		; y0
	mulu	d2,d4
	lsr.l	#8,d4
	sub.w	d4,d1
	move.w	2(a0),d6		; y1
	mulu	d2,d6
	lsr.l	#8,d6
	add.w	d1,d6
	addq.w	#1,d6
	move.w	d5,d2
	move.w	d6,d3
	tst.w	d0
	bge.s	.c0
	moveq	#0,d0
.c0:	cmp.w	#BANDE_Y0,d1
	bge.s	.c1
	move.w	#BANDE_Y0,d1
.c1:	cmp.w	#319,d2
	ble.s	.c2
	move.w	#319,d2
.c2:	cmp.w	#BANDE_Y1,d3
	ble.s	.c3
	move.w	#BANDE_Y1,d3
.c3:	cmp.w	d0,d2
	blt.s	.f
	cmp.w	d1,d3
	blt.s	.f
	bsr	noter_rect
.f:	movem.l	(sp)+,d0-d7/a0
	rts

; Effacer les vitres des rectangles de l'emplacement (dessin precedent dans cet ecran).
effacer_sale:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	sale_cour,a6
	move.w	4(a6),d7
	addq.l	#6,a6
	moveq	#0,d6
	lea	donnees+P_FENETRES,a0
	move.l	cible,a5
	bra	.r_
.r:	movem.w	(a6)+,d0-d3		; x0, y0, x1, y1
	move.w	d1,d4
	mulu	#LIGNE,d4
	lea	(a5,d4.l),a2		; ligne y0
.y:	move.w	d1,d4
	sub.w	#BANDE_Y0,d4
	add.w	d4,d4
	move.w	(a0,d4.w),d4
	lea	(a0,d4.w),a1		; vitres de la ligne
	move.w	(a1)+,d5
	bra.s	.v_
.v:	movem.w	(a1)+,d4/a4		; x, n (a4 : n, etendu)
	add.w	d4,a4
	subq.w	#1,a4			; fin de la vitre
	cmp.w	d0,d4
	bge.s	.a
	move.w	d0,d4			; debut : max(x, x0)
.a:	exg	d4,a4			; (d4 = fin, a4 = debut)
	cmp.w	d2,d4
	ble.s	.b
	move.w	d2,d4			; fin : min(fin, x1)
.b:	sub.w	a4,d4			; nombre - 1
	bmi.s	.v_
	lea	(a2,a4.w*2),a3
	addq.w	#1,d4
	lsr.w	#1,d4
	bcc.s	.p
	move.w	d6,(a3)+
.p:	subq.w	#1,d4
	bmi.s	.v_
.l:	move.l	d6,(a3)+
	dbra	d4,.l
.v_:	dbra	d5,.v
	lea	LIGNE(a2),a2
	addq.w	#1,d1
	cmp.w	d3,d1
	ble.s	.y
.r_:	dbra	d7,.r
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Cockpit (RGB565) repose dans les rectangles de l'image courante.
cockpit_sale:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	sale_cour,a6
	move.w	4(a6),d7
	addq.l	#6,a6
	lea	donnees+P_COCK16,a0
	move.l	cible,a5
	bra	.r_
.r:	movem.w	(a6)+,d0-d3
	move.w	d1,d4
	mulu	#LIGNE,d4
	lea	(a5,d4.l),a2
.y:	move.w	d1,d4
	sub.w	#BANDE_Y0,d4
	add.w	d4,d4
	move.w	(a0,d4.w),d4
	lea	(a0,d4.w),a1		; segments de la ligne
	move.w	(a1)+,d5
	bra.s	.s_
.s:	move.w	(a1)+,d4		; x
	move.w	(a1)+,d6		; n
	move.l	a1,a3			; couleurs
	add.w	d6,a1
	add.w	d6,a1			; segment suivant
	add.w	d4,d6
	subq.w	#1,d6			; fin
	cmp.w	d2,d6
	ble.s	.b
	move.w	d2,d6			; min(fin, x1)
.b:	cmp.w	d0,d4
	bge.s	.a
	move.w	d0,a4			; debut < x0 : on avance dans les couleurs
	sub.w	d4,a4
	add.w	a4,a3
	add.w	a4,a3
	move.w	d0,d4
.a:	sub.w	d4,d6			; nombre - 1
	bmi.s	.s_
	lea	(a2,d4.w*2),a4
	addq.w	#1,d6
	lsr.w	#1,d6			; par mots longs
	bcc.s	.p
	move.w	(a3)+,(a4)+
.p:	subq.w	#1,d6
	bmi.s	.s_
.c:	move.l	(a3)+,(a4)+
	dbra	d6,.c
.s_:	dbra	d5,.s
	lea	LIGNE(a2),a2
	addq.w	#1,d1
	cmp.w	d3,d1
	ble.s	.y
.r_:	dbra	d7,.r
	movem.l	(sp)+,d0-d7/a0-a6
	rts
	endc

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
	ifd	SALE
	move.l	a0,-(sp)		; (a0 : texte)
	bsr	sale_slot		; (etapes isolees : rectangles de l'etape precedente)
	move.l	(sp)+,a0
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
	move.l	(a2)+,a4		; pas mesure
	bsr	copier
	move.l	a0,-(sp)
	move.w	#REPET-1,d7
	move.l	$4ba.w,d6
.p2:	move.w	a4,pas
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
	ifd	SALE
etapes:	dc.l	effacer_sale,t_eff
	else
etapes:	dc.l	effacer_bande,t_eff
	endc
	dc.l	etoiles,t_eto
	dc.l	vaisseaux,t_vai
	ifd	SALE
	dc.l	cockpit_sale,t_coc
	else
	dc.l	cockpit_bande,t_coc
	endc
	ifne	ECRAN8
	dc.l	c2p_bande,t_c2p
	endc
	ifeq	MOTEUR-816
	dc.l	conv16_bande,t_c16
	endc
	dc.l	rendu,t_tot
	dc.l	0
etapes_pire:
	dc.l	vaisseaux,t_vai_p,PIRE
	dc.l	rendu,t_tot_p,PIRE
	ifd	ROT
	dc.l	vaisseaux,t_vai_r,PIRE_R
	dc.l	rendu,t_tot_r,PIRE_R
	endc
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
t_vai_r:	dc.b	"MESURE  vaisseaux, pas PIRE_R  : ",0
t_tot_r:	dc.b	"MESURE  rendu complet, PIRE_R  : ",0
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
cible:		ds.l	1
	ifd	VBL_NU
vbl_tos:	ds.l	1
	endc
	ifd	SALE
sale_cour:	ds.l	1
sale_slots:	ds.b	2*SLOT_T
	endc		; ou l'on dessine : tampon chunky (8 bits) ou l'ecran (16 bits)
chunky:		ds.l	1
derniere:	ds.l	1
reste:		ds.l	1		; tick de 50 Hz pas encore consomme (pas de 2 ticks)
pas:		ds.w	1		; etat : pas du scenario
c2p_n:		ds.w	1
v_s:		ds.w	1		; (dessiner_vaisseau) echelle 8.8
v_x0:		ds.w	1
v_accx:		ds.b	1
		even
pal_sauve:	ds.l	256
