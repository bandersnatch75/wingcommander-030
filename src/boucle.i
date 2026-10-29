; boucle.i - boucle du vol de Wing Commander en 68030, au bit pres comme l'original (modele :
; tools-py/wc/ia.py, memes noms F_xxxxx) : commandes du joueur (0x6347 : file d'evenements, manche,
; tir, consigne, postcombustion), rendu minimal (0x6b06 : projection 0x28d7b, vues des vaisseaux,
; decor qui suit la camera 0x2a9a6 / 0x2a893, temps du TrainSim 0x6bfa / 0x6ca0) et tour de
; boucle (0x6ec3). A inclure apres vol.i, ia.i, combat.i (memes conventions).
; Hors modele, par crochets du programme : module d'entrees (crochet_entree : d0 = genre, d1 / d2
; = arguments, a0 = evenement a remplir (8 mots : classe, code, ecart y, temps (mot long),
; boutons, x, y) -> d0), dessin et cockpit (crochet_affichage), sons (crochet_son). Flammes des
; moteurs (0x2f8ea, 0x2fab7) : appels d'affichage, a faire avec le vrai rendu (la poussiere
; d'espace, 0x2a9a6, tire au hasard : modelisee).

ENT_CLAVIER	equ	0		; -> octets 0, 1, 2 de l'evenement : Ctrl, Alt, Maj
ENT_PEEK	equ	1		; etat courant (0xcfc:0x7d0) -> d0 = classe, evenement
ENT_POLL	equ	2		; evenement suivant (0xd8e:0xa) -> d0 = classe (0 : plus rien)
ENT_ETAT	equ	3		; d1 = n -> d0 = etat de la commande n (0xcfc:0x795)
ENT_D8D		equ	4		; (0xd8d:0 : classe, code, ecart y)
ENT_CURSEUR	equ	5		; curseur replace : d1 = x, d2 = y (0xb87:6)
MANCHE_T	equ	$C3AA		; crans du manche, -9..9
MANCHE_L	equ	$C3AC
MANCHE_R	equ	$C3AE
TOUCHE		equ	$6609		; touche du pas (octet ; 660A : celle du pas precedent)
CLASSE_JOUEUR	equ	$C242
CAMERA_HAUT	equ	O_HAUT+12*CAMERA_OBJET
OBJ63		equ	$3f		; objet de travail des vues

; d0 = genre, d1 / d2 = arguments -> d0 (mot, etendu) ; evenement dans bc_ev. Garde d1-d7/a1-a6.
appel_entree:
	movem.l	d1-d3/a1,-(sp)
	lea	bc_ev,a0
	move.l	crochet_entree,a1
	jsr	(a1)
	ext.l	d0
	movem.l	(sp)+,d1-d3/a1
	rts

; --- commandes du joueur (03BE, 1135) -----------------------------------------------------------
; Manche au clavier (0x5725, vol.manche_clavier) : fleches, . , Suppr Inser (roulis), pave 7 9 1
; 3 (diagonales), pave 5 (au centre, curseur replace) ; Maj : cran 9 ; a 9 le cran oscille 8 / 9
; tant que la touche reste enfoncee.
F_5725:
	ENTREE
	moveq	#1,d7			; rendu
	move.b	TOUCHE(a5),d5
	ext.w	d5
	moveq	#0,d6			; deuxieme touche
	lea	.diag(pc),a0
.dg:	move.b	(a0)+,d0
	beq	.une
	cmp.b	d5,d0
	beq	.dg1
	addq.l	#2,a0
	bra	.dg
.dg1:	move.b	(a0)+,d5
	move.b	(a0)+,d6
.une:	move.w	d5,d0
	bsr	.axe
	tst.w	d6
	beq	.f
	move.w	d6,d0
	bsr	.axe
.f:	move.w	d7,d0
	ext.l	d0
	SORTIE
.axe:	cmp.w	#$4c,d0			; pave 5
	bne	.a0
	move.w	$a816(a5),d1
	add.w	$a81a(a5),d1
	ext.l	d1
	divs.w	#2,d1
	move.w	$a81c(a5),d2
	add.w	$a818(a5),d2
	ext.l	d2
	divs.w	#2,d2
	moveq	#ENT_CURSEUR,d0
	bsr	appel_entree
	clr.w	MANCHE_R(a5)
	clr.w	MANCHE_T(a5)
	clr.w	MANCHE_L(a5)
	rts
.a0:	lea	.axes(pc),a0
.a1:	move.b	(a0)+,d1
	beq	.inc
	moveq	#0,d2
	move.b	(a0)+,d2		; adresse du cran (bas)
	move.b	(a0)+,d3		; sens
	cmp.b	d0,d1
	bne	.a1
	ext.w	d3
	or.w	#MANCHE_T&$ff00,d2
	and.l	#$ffff,d2
	clr.w	$c6(a5)
	move.w	(a5,d2.l),d4
	muls.w	d3,d4			; v
	tst.w	d4
	bpl	.a2
	moveq	#0,d4
	bra	.a5
.a2:	tst.b	bc_clavier+2		; Maj
	beq	.a3
	moveq	#9,d4
.a3:	cmp.w	#9,d4
	blt	.a4
	tst.b	TOUCHE+1(a5)		; (precedente : bit 7 = relachee)
	bmi	.a4
	subq.w	#1,d4
	bra	.a5
.a4:	addq.w	#1,d4
.a5:	muls.w	d3,d4
	move.w	d4,(a5,d2.l)
	rts
.inc:	subq.w	#1,d7			; touche inconnue
	rts
.diag:	dc.b	$47,$48,$4b, $49,$48,$4d, $4f,$50,$4b, $51,$50,$4d, 0
.axes:	dc.b	$48,MANCHE_T&$ff,1, $50,MANCHE_T&$ff,-1, $4d,MANCHE_L&$ff,1
	dc.b	$4b,MANCHE_L&$ff,-1, $34,MANCHE_R&$ff,1, $53,MANCHE_R&$ff,1
	dc.b	$33,MANCHE_R&$ff,-1, $52,MANCHE_R&$ff,-1, 0
	even
; Vitesses de rotation du joueur depuis le manche (0x5a2e, vol.rotations_joueur) : maximums de sa
; classe (+0x22 tangage, +0x20 lacet, +0x24 roulis) x cran / 8 ; etat 8 : sortie si les trois
; maximums depassent les vitesses, sinon le manche freine.
F_5a2e:
	move.w	CLASSE_JOUEUR(a5),d0
	bsr	fiche_classe
	cmp.w	#8,O_ETAT(a5)
	bne	.n
	cmp.w	#-1,O_BB8E(a5)
	bne	.f
	move.w	$20(a0),d0
	cmp.w	O_LACET(a5),d0
	ble	.fr
	move.w	$22(a0),d0
	cmp.w	O_TANGAGE(a5),d0
	ble	.fr
	move.w	$24(a0),d0
	cmp.w	O_ROULIS(a5),d0
	ble	.fr
	move.w	#-1,O_ETAT(a5)
	rts
.fr:	move.w	MANCHE_L(a5),d0
	sub.w	d0,O_LACET(a5)
	move.w	MANCHE_T(a5),d0
	sub.w	d0,O_TANGAGE(a5)
.f:	rts
.n:	move.w	$22(a0),d0
	move.w	MANCHE_T(a5),d1
	muls.w	d1,d0
	ext.l	d0
	divs.w	#8,d0
	move.w	d0,O_TANGAGE(a5)
	move.w	$20(a0),d0
	move.w	MANCHE_L(a5),d1
	muls.w	d1,d0
	neg.w	d0
	ext.l	d0
	divs.w	#8,d0
	move.w	d0,O_LACET(a5)
	move.w	$24(a0),d0
	move.w	MANCHE_R(a5),d1
	muls.w	d1,d0
	neg.w	d0
	ext.l	d0
	divs.w	#8,d0
	move.w	d0,O_ROULIS(a5)
	rts
; d0.w = i : tir de toutes les armes pretes de categorie 8 (0x2f726) ; d0 = -1 si un tir echoue.
F_2f726:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5			; k
.k:	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_ARMES(a5,d0.l),a2
	move.b	(a2),d0
	ext.w	d0
	cmp.w	d0,d5
	bge	.f
	move.w	d5,d0
	muls.w	#5,d0
	lea	(a2,d0.l),a3
	move.w	1(a3),d0
	bsr	fiche_classe
	cmp.w	#8,2(a0)
	bne	.n
	tst.b	5(a3)
	bne	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2f228
	cmp.w	#-1,d0
	beq	.r
.n:	addq.w	#1,d5
	bra	.k
.f:	moveq	#0,d0
.r:	ext.l	d0
	SORTIE
; Tir du joueur (0x59ea) : delai ecoule et energie des canons ; affichage de la cible.
F_59ea:
	cmp.w	#-1,O_BB8E(a5)
	bne	.f
	tst.w	O_BE3A(a5)
	ble	.f
	moveq	#0,d0
	bsr	F_2f726
	cmp.b	#-1,O_CIBLE(a5)
	beq	.f
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	bne	.f
	move.l	#$24c6d,d0
	bsr	appel_affichage
.f:	rts
; d0.w = d : consigne du joueur + d x 256 (0x2fe2e ; commande en panne : d - 2, un son un pas
; sur trois).
F_2fe2e:
	move.l	d4,-(sp)
	move.w	d0,d4
	moveq	#0,d0
	bsr	F_222c0
	tst.w	d0
	beq	.c
	subq.w	#2,d4
	move.w	G_PAS(a5),d0
	ext.l	d0
	divs.w	#3,d0
	swap	d0
	tst.w	d0
	bne	.c
	bsr	son_panne
.c:	move.w	d4,d1
	ext.l	d1
	asl.l	#8,d1
	moveq	#0,d0
	bsr	o_consigne
	move.l	(sp)+,d4
	rts
son_panne:				; (son de la commande en panne, 0x18:0x7a5)
	move.w	#$52e,d0
	moveq	#-1,d1
	moveq	#0,d2
	moveq	#$7f,d3
	bra	appel_son
; Tab : postcombustion du joueur (0x2fe88).
F_2fe88:
	tst.l	O_ENERGIE(a5)
	ble	.f
	moveq	#0,d0
	bsr	F_222c0
	tst.w	d0
	bne	son_panne
	moveq	#8,d1
	cmp.w	#1,O_ETAT(a5)
	bne	.p
	tst.w	O_MINUTEUR(a5)
	beq	.p
	cmp.w	#2,O_MINUTEUR(a5)
	bgt	.f
	moveq	#2,d1
.p:	moveq	#0,d0
	bsr	F_2f80d
	tst.l	G_SON_PC(a5)
	beq	.s
	tst.w	G_PAS(a5)
	bne	.f
.s:	move.w	#$576,d0		; son de la postcombustion
	moveq	#-1,d1
	moveq	#0,d2
	moveq	#$7f,d3
	bsr	appel_son
	move.l	d0,G_SON_PC(a5)
.f:	rts
; d0 = x, d1 = y (curseur) -> d0 = cran x, d1 = cran y (vol.manche_souris : seuils DGROUP:00D1
; et 00DD, +-8 a 4 pixels des bords de la vue, bornes a +-8).
manche_souris:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4			; x
	move.w	d1,d5			; y
	move.w	$a81a(a5),d0		; dx = x - (x1 - x0) / 2 + 1
	sub.w	$a816(a5),d0
	ext.l	d0
	divs.w	#2,d0
	move.w	d4,d6
	sub.w	d0,d6
	addq.w	#1,d6
	move.w	$a81c(a5),d0		; dy = y - (y1 - y0) / 2
	sub.w	$a818(a5),d0
	ext.l	d0
	divs.w	#2,d0
	move.w	d5,d7
	sub.w	d0,d7
	move.w	d6,d0
	move.w	#$d1,d1
	bsr	.cran
	move.w	d0,d6			; cran x
	move.w	d7,d0
	move.w	#$dd,d1
	bsr	.cran
	move.w	d0,d7			; cran y
	move.w	d4,d0
	subq.w	#4,d0
	cmp.w	$a816(a5),d0
	bgt	.b1
	moveq	#-8,d6
.b1:	move.w	d4,d0
	addq.w	#4,d0
	cmp.w	$a81a(a5),d0
	blt	.b2
	moveq	#8,d6
.b2:	move.w	d5,d0
	subq.w	#4,d0
	cmp.w	$a818(a5),d0
	bgt	.b3
	moveq	#-8,d7
.b3:	move.w	d5,d0
	addq.w	#4,d0
	cmp.w	$a81c(a5),d0
	blt	.b4
	moveq	#8,d7
.b4:	move.w	d6,d0
	bsr	.borne
	move.w	d0,d6
	move.w	d7,d0
	bsr	.borne
	move.w	d0,d1
	move.w	d6,d0
	movem.l	(sp)+,d4-d7
	rts
.cran:	move.w	d0,d2			; d0 = ecart, d1 = table -> d0 = cran
	bpl	.c0
	neg.w	d2
.c0:	moveq	#0,d3
	and.l	#$ffff,d1
.c1:	cmp.w	(a5,d1.l),d2
	blt	.c2
	addq.w	#1,d3
	addq.w	#2,d1
	bra	.c1
.c2:	tst.w	d0
	bpl	.c3
	neg.w	d3
.c3:	move.w	d3,d0
	rts
.borne:	cmp.w	#9,d0
	blt	.o1
	moveq	#8,d0
.o1:	cmp.w	#-9,d0
	bgt	.o2
	moveq	#-8,d0
.o2:	rts
; Souris (0x5aed, classe 13) : d4 = boutons au debut du pas ; evenement dans bc_ev.
p_souris:
	movem.l	d4-d7,-(sp)
	moveq	#0,d6			; roulis (bouton droit)
	btst	#2,d4
	beq	.a
	cmp.w	#1,O_ETAT(a5)
	beq	.a
	moveq	#1,d6
.a:	tst.w	$c6(a5)
	bne	.b
	bsr	curseur_centre
	move.w	#1,$c6(a5)
	move.w	#2,$84fb(a5)
.b:	move.w	bc_ev+12,d0		; x
	move.w	bc_ev+14,d1		; y
	move.w	d0,$84ee(a5)
	move.w	d1,$84f0(a5)
	bsr	manche_souris
	move.w	d0,d4			; cran x
	move.w	d1,d5			; cran y
	tst.w	d6
	beq	.c
	move.w	#1,$cf(a5)
	move.w	d4,$ef(a5)
	move.w	d4,MANCHE_R(a5)
	neg.w	d5
	move.w	d5,$f1(a5)
	move.w	d5,d0
	ext.l	d0
	divs.w	#2,d0
	bsr	F_2fe2e
	bra	.f
.c:	cmp.w	#1,$cf(a5)
	bne	.d
	clr.w	$cf(a5)
	clr.w	MANCHE_R(a5)
	clr.w	$ef(a5)
	clr.w	MANCHE_L(a5)
	clr.w	$f1(a5)
	clr.w	MANCHE_T(a5)
	bsr	curseur_centre
	bra	.f
.d:	clr.w	MANCHE_R(a5)
	move.w	d4,$ef(a5)
	move.w	d4,MANCHE_L(a5)
	move.w	d5,$f1(a5)
	move.w	d5,MANCHE_T(a5)
.f:	movem.l	(sp)+,d4-d7
	rts
curseur_centre:				; curseur au centre de la vue (0xb87:6)
	move.w	$a816(a5),d1
	add.w	$a81a(a5),d1
	ext.l	d1
	divs.w	#2,d1
	move.w	$a81c(a5),d2
	add.w	$a818(a5),d2
	ext.l	d2
	divs.w	#2,d2
	moveq	#ENT_CURSEUR,d0
	bra	appel_entree
; Manette (0x5aed, classe 6) : axes C9, CB, boutons CD.
p_manette:
	clr.w	$cf(a5)
	clr.w	$c6(a5)
	move.w	$cd(a5),d0
	and.w	#3,d0
	cmp.w	#3,d0
	bne	.a
	cmp.w	#1,O_ETAT(a5)
	beq	.feu
	move.b	#$1c,TOUCHE(a5)
	bra	.b
.a:	btst	#0,$cd+1(a5)
	beq	.b
.feu:	bsr	F_59ea
.b:	btst	#1,$cd+1(a5)
	beq	.nr
	cmp.w	#1,O_ETAT(a5)
	beq	.nr
	move.w	$c9(a5),MANCHE_R(a5)	; roulis et consigne
	move.w	$cb(a5),d0
	neg.w	d0
	ext.l	d0
	divs.w	#2,d0
	bsr	F_2fe2e
	bra	.t
.nr:	tst.w	MANCHE_R(a5)
	beq	.c
	tst.b	$ed(a5)
	bne	.c
	clr.w	MANCHE_R(a5)
	move.w	#-1,$89b6(a5)
.c:	move.w	$c9(a5),d0
	cmp.w	$89b6(a5),d0
	bne	.m
	move.w	$cb(a5),d0
	cmp.w	$89b8(a5),d0
	beq	.t
.m:	move.w	$c9(a5),MANCHE_L(a5)
	move.w	$cb(a5),d0
	neg.w	d0
	move.w	d0,MANCHE_T(a5)
.t:	moveq	#0,d0
	move.w	$76d6(a5),d0
	add.w	d0,d0
	add.w	#$80bc,d0
	tst.w	(a5,d0.l)
	beq	.u
	move.b	#$f,TOUCHE(a5)
.u:	cmp.b	#$f,TOUCHE+1(a5)
	bne	.v
	btst	#1,$cd+1(a5)
	beq	.v
	move.b	#$f,TOUCHE(a5)
.v:	rts
; Boutons de la souris (0x5aed, classe 2) : 1 tir (Espace), 3 Entree, 2 au double clic Tab.
p_boutons:
	move.w	bc_ev+2,d0		; code
	cmp.w	#1,d0
	bne	.a
	move.b	#$39,TOUCHE(a5)
	btst	#2,bc_ev+11
	beq	.a
	cmp.w	#1,O_ETAT(a5)
	bne	.e
	bsr	F_59ea
	bra	.a
.e:	move.b	#$1c,TOUCHE(a5)
.a:	cmp.w	#3,bc_ev+2
	bne	.b
	move.b	#$1c,TOUCHE(a5)
.b:	cmp.w	#2,bc_ev+2
	bne	.c
	tst.b	$ee(a5)
	bne	.c
	bsr	temps_ev
	sub.l	$e9(a5),d0
	cmp.l	$84c0(a5),d0
	bhi	.b1
	move.b	#$f,TOUCHE(a5)
.b1:	move.b	#1,$ee(a5)
.c:	cmp.b	#$f,TOUCHE+1(a5)
	bne	.d
	cmp.w	#2,bc_ev+2
	bne	.d
	move.b	#$f,TOUCHE(a5)
.d:	bsr	temps_ev
	move.l	d0,$e9(a5)
	rts
temps_ev:				; -> d0 = temps de l'evenement (mot bas, puis mot haut)
	move.w	bc_ev+8,d0
	swap	d0
	move.w	bc_ev+6,d0
	rts
; File d'evenements -> manche, touche du pas (0x5aed).
F_5aed:
	movem.l	d4-d5,-(sp)
	move.b	TOUCHE(a5),TOUCHE+1(a5)
	move.w	MANCHE_L(a5),$d19c(a5)
	move.w	MANCHE_T(a5),$d19a(a5)
	move.w	MANCHE_R(a5),$d19e(a5)
	moveq	#ENT_PEEK,d0
	bsr	appel_entree
	move.w	bc_ev+10,d4		; boutons au debut du pas
	move.w	d4,$84da(a5)
	moveq	#ENT_D8D,d0
	bsr	appel_entree
	moveq	#ENT_ETAT,d0
	moveq	#6,d1
	bsr	appel_entree
	move.w	d0,$89c4(a5)
	moveq	#ENT_ETAT,d0
	moveq	#$d,d1
	bsr	appel_entree
	move.w	d0,$89bc(a5)
	moveq	#ENT_ETAT,d0
	moveq	#3,d1
	bsr	appel_entree
	move.w	d0,d5
	moveq	#ENT_ETAT,d0
	moveq	#5,d1
	bsr	appel_entree
	or.w	d0,d5
	move.w	d5,$89be(a5)
	moveq	#ENT_ETAT,d0
	moveq	#2,d1
	bsr	appel_entree
	move.w	d0,$89c0(a5)
	tst.w	$89bc(a5)
	bne	.a
	or.b	#$80,TOUCHE(a5)
.a:	tst.w	d5
	bne	.b
	or.b	#$80,TOUCHE(a5)
	tst.w	$89c4(a5)
	bne	.b
	tst.w	$c6(a5)
	bne	.b
	clr.b	$ed(a5)
	clr.w	MANCHE_R(a5)
	clr.w	MANCHE_T(a5)
	clr.w	MANCHE_L(a5)
.b:	tst.w	$89c0(a5)
	bne	.ev
	clr.b	$ee(a5)
.ev:	moveq	#ENT_POLL,d0
	bsr	appel_entree
	tst.w	d0
	beq	.fin
	cmp.w	#13,d0
	bne	.e6
	bsr	p_souris
	bra	.ev
.e6:	cmp.w	#6,d0
	bne	.e2
	bsr	p_manette
	bra	.ev
.e2:	cmp.w	#2,d0
	bne	.e3
	bsr	p_boutons
	bra	.ev
.e3:	cmp.w	#3,d0
	beq	.t
	cmp.w	#5,d0
	bne	.ev
.t:	clr.w	$cf(a5)
	move.b	bc_ev+3,TOUCHE(a5)
	bsr	F_5725
	bra	.ev
.fin:	lea	$c9(a5),a0		; (6 octets : C9..CE -> 89B6..89BB)
	lea	$89b6(a5),a1
	moveq	#6-1,d0
.cp:	move.b	(a0)+,(a1)+
	dbra	d0,.cp
	movem.l	(sp)+,d4-d5
	rts
; Commandes du pas (0x6347 ; TrainSim, et campagne sans ses touches propres) -> d0 = 0, ou -1
; (Echap : fin).
F_6347:
	ENTREE
	moveq	#ENT_CLAVIER,d0
	bsr	appel_entree
	move.l	bc_ev,bc_clavier	; Ctrl, Alt, Maj
	bsr	F_5aed
	bsr	F_5a2e
	moveq	#0,d4			; si : touche nouvelle
	move.b	TOUCHE+1(a5),d0
	cmp.b	TOUCHE(a5),d0
	beq	.s
	moveq	#1,d4
.s:	cmp.w	#8,$6624(a5)
	bne	.v
	NONMOD	100
.v:	tst.w	G_TRAINSIM(a5)		; touches de la campagne (table de saut 0x6392 ; sans
	bne	.ts			; nouvel appui : rien, sauf F7 et F12)
	move.b	TOUCHE(a5),d0
	ext.w	d0
	bmi	.ts
	cmp.w	#$41,d0
	beq	.tc
	cmp.w	#$58,d0
	beq	.tc
	tst.w	d4
	beq	.ts
	cmp.w	#$12,d0			; Ctrl E : ejection (0x64c0), si le siege (systeme 7, D253) n'est
	bne.s	.tk0			;  pas detruit : tirage, 0 -> AE = 2 ; sinon son de l'echec
	tst.b	bc_clavier		;  (0x2229e)
	beq	.ts
	cmp.b	#4,$d253(a5)
	beq	.ts
	move.b	$d253(a5),d0
	ext.w	d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	bne.s	.ej
	move.w	#2,$ae(a5)
	bra	.ts
.ej:	tst.w	$654(a5)
	beq	.ts
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	bsr	appel_son
	bra	.ts
.tk0:
	ifd	AFFICHAGE
	cmp.w	#2,d0			; 1-9 : the radio's option (0x6607 ; radio.i)
	blt.s	.tc0
	cmp.w	#$a,d0
	bgt.s	.tc0
	move.w	d0,d5
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	bne	.ts
	tst.w	$6624(a5)
	bne	.ts
	move.w	$AD8(a5),d0
	addq.w	#2,d0
	cmp.w	d0,d5
	bgt	.ts
	move.w	d5,d0
	subq.w	#2,d0
	bsr	rd_25ed8
	bra	.ts
.tc0:	cmp.w	#$2e,d0			; C : the radio (0x647d)
	bne.s	.tc1
	tst.w	$8D96(a5)
	ble.s	.tc2
	bsr	radio_26004
	bra	.ts
.tc2:	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	beq.s	.tc3
	bsr	rd_24c6d
	bra	.ts
.tc3:	bsr	rd_close
	bra	.ts
.tc1:
	endc
	lea	.campagne(pc),a0
.tk:	move.b	(a0)+,d1
	beq	.ts
	cmp.b	d1,d0
	bne	.tk
.tc:	NONMOD	101			; touche de la campagne
.ts:	move.b	TOUCHE(a5),d5
	ext.w	d5
	lea	.cockpit(pc),a0
.ck:	move.b	(a0)+,d0
	beq	.k1
	cmp.b	d0,d5
	bne	.ck
	tst.w	d4
	beq	.b6
	move.l	#$24c6d,d0
	bsr	appel_affichage
	bra	.b6
.k1:	cmp.w	#1,d5			; Echap
	bne	.k2
	moveq	#-1,d0
	bra	.f
.k2:	lea	.cons(pc),a0
.cs:	move.b	(a0)+,d0
	beq	.k3
	move.b	(a0)+,d1
	cmp.b	d0,d5
	bne	.cs
	tst.b	bc_clavier
	beq	.cs1
	NONMOD	102
.cs1:	move.b	d1,d0
	ext.w	d0
	bsr	F_2fe2e
	bra	.b6
.k3:	cmp.w	#$e,d5			; Retour arriere : consigne 0
	bne	.k4
	clr.l	O_CONSIGNE(a5)
	bra	.b6
.k4:	cmp.w	#$f,d5			; Tab, pave * : postcombustion
	beq	.pc
	cmp.w	#$37,d5
	bne	.k5
.pc:	bsr	F_2fe88
	bra	.b6
.k5:	cmp.w	#$19,d5
	bne	.k6
	NONMOD	103			; pause
.k6:	cmp.w	#$1c,d5			; Entree : missile ou leurre
	bne	.k7
	tst.w	d4
	beq	.b6
	move.w	$6632(a5),d0
	cmp.w	#-1,d0
	beq	.b6
	muls.w	#5,d0
	cmp.w	#$21,O_ARMES+1(a5,d0.l)
	bne	.k6b
	NONMOD	104			; missile du joueur
.k6b:	cmp.w	#-1,$6626(a5)
	bne	.b6
	moveq	#0,d0
	bsr	F_2f67e			; leurre du joueur
	move.w	d0,$6626(a5)
	cmp.w	#1,$6643(a5)
	bne	.b6
	cmp.w	#-1,d0
	beq	.b6
	NONMOD	108			; camera sur le leurre (0x2a1bd)
.k7:	cmp.w	#$26,d5
	bne	.k8
	tst.w	d4
	beq	.b6
	NONMOD	105
.k8:	cmp.w	#$2f,d5
	beq	.k8a
	cmp.w	#$32,d5
	bne	.k9
.k8a:	tst.w	d4
	beq	.b6
	tst.b	bc_clavier
	beq	.b6
	NONMOD	106
.k9:	cmp.w	#$39,d5			; Espace : tir
	bne	.k10
	bsr	F_59ea
	bra	.b6
.k10:
	ifd	AFFICHAGE
	cmp.w	#$1e,d5			; A : pilote automatique (ecran de droite : navigation)
	bne	.b6
	tst.w	G_TRAINSIM(a5)
	bne	.b6
	tst.w	d4
	beq	.b6
	clr.w	$c6(a5)
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	beq.s	.k10b
	move.l	#$24c6d,d0
	bsr	appel_affichage
.k10b:	bsr	F_210be
	endc
.b6:	tst.w	$b6(a5)			; touches de mise au point
	beq	.z
	cmp.w	#$32,d5
	beq	.nm
	cmp.w	#$24,d5
	beq	.nm
	cmp.w	#$2c,d5
	beq	.nm
	cmp.w	#$53,d5
	bne	.z
.nm:	NONMOD	107
.z:	moveq	#0,d0
.f:	ext.l	d0
	SORTIE
.cockpit:
	dc.b	$11,$14,$20,$22,0
	ifd	AFFICHAGE
AP_TOUCHE	equ	$7f		; (A : pilote automatique, autopilote.i ; code jamais lu)
	else
AP_TOUCHE	equ	$1e
	endc
.campagne:				; (1-9, E, A, S, H, C, V, B, N, M, F1-F9, F12)
	dc.b	2,3,4,5,6,7,8,9,10,$12,AP_TOUCHE,$1f,$23,$2e,$2f,$30,$31,$32
	dc.b	$3b,$3c,$3d,$3e,$3f,$40,$41,$42,$43,$58,0
.cons:	dc.b	$c,-1,$4a,-1,$d,1,$4e,1,0
	even

; --- rendu minimal : projection (110B), temps du TrainSim (03BE) ----------------------------------
m_tourner:				; d0.w = angle, a0, a1 = vecteurs, d1.w = lacet
	movem.l	d4-d7,-(sp)
	bsr	vol_tourner
	movem.l	(sp)+,d4-d7
	rts
; d0.w = i, a0 = vecteur (vers l'objet, repere de la camera non encore applique) : angle d'un
; objet de type 3 vu de la camera (0x29178).
p_vue_objet:
	ENTREE_L 24
	move.w	d0,d4
	move.l	a0,a1			; V = -v
	lea	-12(a6),a2
	move.l	(a1)+,d0
	neg.l	d0
	move.l	d0,(a2)+
	move.l	(a1)+,d0
	neg.l	d0
	move.l	d0,(a2)+
	move.l	(a1),d0
	neg.l	d0
	move.l	d0,(a2)
	lea	-12(a6),a0
	bsr	p_spherique
	tst.l	d0
	bne	.a
	NONMOD	110
.a:	move.w	d1,d5			; azimut
	move.w	d2,d6			; elevation
	moveq	#OBJ63,d0
	bsr	F_27ae2
	moveq	#OBJ63,d0
	move.w	d5,d1
	neg.w	d1
	moveq	#1,d2
	bsr	p_tourner_objet
	moveq	#OBJ63,d0
	move.w	d6,d1
	neg.w	d1
	moveq	#0,d2
	bsr	p_tourner_objet
	lea	CAMERA_HAUT(a5),a0
	lea	O_DROITE+12*OBJ63(a5),a1
	bsr	m_scal
	move.l	d0,-24(a6)
	lea	CAMERA_HAUT(a5),a0
	lea	O_HAUT+12*OBJ63(a5),a1
	bsr	m_scal
	move.l	d0,-20(a6)
	clr.l	-16(a6)
	lea	-24(a6),a0
	bsr	m_norm
	move.l	-20(a6),d0
	bsr	m_acos
	ext.l	d0
	divs.w	#360,d0
	swap	d0			; reste
	tst.l	-24(a6)
	bmi	.b
	neg.w	d0
	add.w	#360,d0
.b:	OWS	$beb2,d4,d0,d1
	OWS	$b8f6,d4,#$ff,d1
	SORTIE_L
; d0.w = i, a0 = vecteur (camera -> objet, monde) : vue d'un vaisseau (0x29246) : image BB02,
; drapeaux B7CA, angle BEB2 ; type 13 : non modelise.
F_29246:
	ENTREE_L 72
	move.w	d0,d4
	lea	-12(a6),a1		; V = -v
	moveq	#3-1,d1
.n:	move.l	(a0)+,d0
	neg.l	d0
	move.l	d0,(a1)+
	dbra	d1,.n
	lea	$c74(a5),a0		; A, B, C
	lea	-24(a6),a1
	bsr	v_copie
	lea	$c80(a5),a0
	lea	-36(a6),a1
	bsr	v_copie
	lea	$c8c(a5),a0
	lea	-48(a6),a1
	bsr	v_copie
	lea	-12(a6),a0
	bsr	p_spherique
	tst.l	d0
	bne	.a
	NONMOD	111
.a:	move.w	d2,d6			; elevation
	move.w	d1,d0			; lacet -azimut : A, C
	neg.w	d0
	moveq	#1,d1
	lea	-24(a6),a0
	lea	-48(a6),a1
	bsr	m_tourner
	move.w	d6,d0			; tangage -elevation : B, C
	neg.w	d0
	moveq	#0,d1
	lea	-36(a6),a0
	lea	-48(a6),a1
	bsr	m_tourner
	lea	-36(a6),a0
	bsr	m_norm
	lea	-48(a6),a0
	bsr	m_norm
	move.w	d4,d0			; w1 = C dans le repere de i
	lea	-48(a6),a0
	lea	-60(a6),a1
	bsr	v_repere
	move.w	d4,d0			; w2 = haut de la camera dans le repere de i
	lea	CAMERA_HAUT(a5),a0
	lea	-72(a6),a1
	bsr	v_repere
	lea	-60(a6),a0
	bsr	p_spherique
	tst.l	d0
	bne	.b
	NONMOD	112
.b:	move.w	d2,d0			; bande d'elevation
	ext.l	d0
	divs.w	#30,d0
	move.w	d0,d6
	addq.w	#3,d6
	swap	d0
	cmp.w	#15,d0
	ble	.b1
	addq.w	#1,d6
	cmp.w	#6,d6
	ble	.b3
	moveq	#6,d6
	bra	.b3
.b1:	cmp.w	#-15,d0
	bge	.b3
	subq.w	#1,d6
	bpl	.b3
	moveq	#0,d6
.b3:	move.w	d1,d0			; direction
	ext.l	d0
	divs.w	#30,d0
	move.w	d0,d7
	swap	d0
	move.w	d0,d3			; reste
	moveq	#12,d0
	sub.w	d7,d0
	ext.l	d0
	divs.w	#12,d0
	swap	d0
	move.w	d0,d7			; direction
	cmp.w	#15,d3
	ble	.d1
	add.w	#11,d7
	bra	.d2
.d1:	cmp.w	#-15,d3
	bge	.d3
	addq.w	#1,d7
.d2:	ext.l	d7
	divs.w	#12,d7
	swap	d7
.d3:	moveq	#0,d5			; vue
	tst.w	d6
	beq	.e
	moveq	#$3d,d5
	cmp.w	#6,d6
	beq	.e
	move.w	d6,d5
	subq.w	#1,d5
	mulu.w	#12,d5
	add.w	d7,d5
	addq.w	#1,d5
.e:	move.w	d5,d0			; angle : tables des vues 9F5A / A242
	mulu.w	#12,d0
	lea	-72(a6),a0
	lea	$9f5a(a5,d0.l),a1
	bsr	m_scal
	move.l	d0,-24(a6)		; (A n'est plus utile)
	move.w	d5,d0
	mulu.w	#12,d0
	lea	-72(a6),a0
	lea	$a242(a5,d0.l),a1
	bsr	m_scal
	move.l	d0,-20(a6)
	clr.l	-16(a6)
	lea	-24(a6),a0
	bsr	m_norm
	move.l	-20(a6),d0
	bsr	m_acos
	move.w	d0,d6			; angle
	tst.l	-24(a6)
	bmi	.g
	neg.w	d6
	add.w	#360,d6
.g:	OW	O_TYPE,d4,d7		; t
	cmp.w	#11,d7
	beq	.g1
	OW	O_CLASSE,d4,d0
	cmp.w	#$1b,d0
	beq	.g1
	cmp.w	#$15,d0
	bne	.h
	add.w	#$7c,d5
	bra	.h
.g1:	add.w	#$3e,d5
.h:	move.b	$4174(a5,d5.w),d3	; image
	ext.w	d3
	bne	.h1
	add.w	#$5a,d6
.h1:	cmp.w	#$24,d3
	bne	.h2
	cmp.w	#11,d7
	beq	.h2
	sub.w	#$5a,d6
.h2:	move.b	$422e(a5,d5.w),d0
	ext.w	d0
	lsl.w	#4,d0
	OWS	O_B7CA,d4,d0,d1
	move.w	d6,d0
	ext.l	d0
	divs.w	#360,d0
	swap	d0
	tst.w	d0
	bpl	.h3
	add.w	#360,d0
.h3:	OWS	O_BEB2,d4,d0,d1
	cmp.w	#13,d7
	bne	.i
	move.w	d4,d0
	move.w	d3,d1
	bsr	images_type13
	SORTIE_L
.i:	OWS	O_IMAGE,d4,d3,d1
	SORTIE_L

; d0.w = i, d1.w = image : grand vaisseau (0x294c0) : quand son image change (BFE0), pointeur de la
; nouvelle (C754 + 4 i) pris dans le cache de sa classe (D94 + 0x94 k, k : place C13A + 0xD k de la
; classe, 1 ou 2), ou lu dans le fichier 0x16 + classe ; memoire, ecran : hors modele.
images_type13:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OW	O_CLASSE,d4,d6
	OW	O_BFE0,d4,d0
	cmp.w	d5,d0
	beq	.f
	moveq	#1,d2			; k
.k:	move.w	d2,d0
	mulu.w	#$d,d0
	move.b	$c13a(a5,d0.l),d0
	ext.w	d0
	cmp.w	d6,d0
	beq	.kf
	addq.w	#1,d2
	cmp.w	#3,d2
	blt	.k
.kf:	OWS	O_IMAGE,d4,#0,d0
	OWS	O_BFE0,d4,d5,d0
	move.w	d4,d1
	lsl.w	#2,d1
	tst.w	$a812(a5)
	beq	.p
	move.b	O_C754(a5,d1.w),d0	; (0x9a66 : pointeur pagine ?)
	and.b	#$c0,d0
	cmp.b	#$c0,d0
	beq	.p
	move.l	#$5363,d0
	bsr	appel_affichage
.p:	clr.l	O_C754(a5,d1.w)		; (0x70c4 : memoire rendue)
	mulu.w	#$94,d2
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	d0,d2
	add.w	#$d94,d2
	and.l	#$ffff,d2
	move.l	(a5,d2.l),d0
	bne	.m
	tst.w	$a812(a5)
	beq	.l
	move.l	#$5363,d0
	bsr	appel_affichage
.l:	move.w	d6,d0
	add.w	#$16,d0
	move.b	d0,$914a(a5)
	poignee	d0,d5,d2
	move.l	d2,d0
.m:	move.l	d0,O_C754(a5,d1.w)
	move.l	#$5386,d0
	bsr	appel_affichage
.f:	movem.l	(sp)+,d4-d6
	rts
; Projection des objets 0-60 (0x28d7b) : CE9A (repere de la camera), ACC4 / AD44 (ecran ; 0x8001 :
; non dessine), B862 (profondeur ; C8C2 : la precedente), B8F6 (echelle) ; vues des types 3, 4,
; 11-13. Debut : verrouillage de la cible du cockpit (0x23aa2, crochet).
F_28d7b:
	ifd	DSP_GEOM
	tst.b	dsp_geom
	bne	F_28d7b_dsp
	endc
	ENTREE_L 20
	move.w	#-1,$662a(a5)
	move.l	#$23aa2,d0
	bsr	appel_affichage
	move.w	$3be0(a5),d7
	asr.w	#1,d7			; l2 (demi-largeur de la vue)
	moveq	#0,d4			; i
.s:	OW	O_TYPE,d4,d5		; t
	tst.w	d5
	beq	.n
	cmp.w	#7,d5
	beq	.n
	cmp.w	$7a6(a5),d4
	beq	.n
	move.w	d4,d6
	add.w	d6,d6			; (index mot)
	move.w	$b862(a5,d6.w),$c8c2(a5,d6.w)
	clr.w	$b862(a5,d6.w)
	cmp.w	#1,d5
	beq	.cache
	OV	O_POS,d4,a0,d0		; v (-12) : position, moins la camera (ac9e) sauf types 2, 3
	cmp.w	#2,d5			; (v_copie, v_moins de l'original, ecrits sur place)
	beq.s	.v0
	cmp.w	#3,d5
	beq.s	.v0
	lea	$ac9e(a5),a1
	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,-12(a6)
	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,-8(a6)
	move.l	(a0),d0
	sub.l	(a1),d0
	move.l	d0,-4(a6)
	bra.s	.v
.v0:	move.l	(a0)+,-12(a6)
	move.l	(a0)+,-8(a6)
	move.l	(a0),-4(a6)
.v:	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,a2			; d
	move.w	$c42a(a5),d0
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,a3			; lim
	cmp.l	a2,d0
	bgt	.cache
	cmp.w	#4,d5
	bne	.c
	cmp.l	#$57800,a2
	bgt	.cache
.c:	OV	G_CAMERA,d4,a4,d0	; repere de la camera
	moveq	#CAMERA_OBJET,d0
	lea	-12(a6),a0
	move.l	a4,a1
	bsr	v_repere
	cmp.l	8(a4),a3
	bgt	.cache
	move.l	8(a4),d0
	move.l	a2,d1
	bsr	m_fdiv
	cmp.l	#$94,d0
	blt	.cache
	move.w	O_RAYON(a5,d6.w),d0	; r
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-16(a6)
	cmp.l	a2,d0
	blt	.r
	addq.l	#1,d0
	move.l	d0,a2
.r:	cmp.w	#5,d5
	blt	.p
	move.w	d7,d0			; echelle
	ext.l	d0
	swap	d0
	clr.w	d0
	move.l	a2,d1
	sub.l	-16(a6),d1
	bsr	m_fdiv
	moveq	#0,d1
	move.w	O_TAILLE(a5,d6.w),d1
	bsr	m_fmul
	asr.l	#8,d0
	cmp.w	#$2000,d0
	ble	.e1
	move.w	#$2000,d0
.e1:	tst.w	d0
	bpl	.e2
	moveq	#0,d0
.e2:	move.w	d0,$b8f6(a5,d6.w)
	cmp.w	#4,d0
	bls	.cache
.p:	move.l	a2,d0			; profondeur, position a l'ecran
	asr.l	#8,d0
	move.w	d0,$b862(a5,d6.w)
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-20(a6)
	move.l	(a4),d1
	bsr	m_fmul
	move.l	8(a4),d1
	bsr	m_fdiv
	asr.l	#8,d0
	move.w	d0,O_ECRAN_X(a5,d6.w)
	move.l	-20(a6),d0
	move.l	4(a4),d1
	bsr	m_fmul
	move.l	8(a4),d1
	bsr	m_fdiv
	asr.l	#8,d0
	move.w	d0,$ad44(a5,d6.w)
	cmp.w	#3,d5			; vues
	bne	.t4
	cmp.w	#$ff,$b8f6(a5,d6.w)
	bne	.n
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	p_vue_objet
	bra	.n
.t4:	cmp.w	#4,d5
	bne	.t11
	move.w	$c42a(a5),d0		; image d'un eclat selon la distance
	ext.l	d0
	asl.l	#8,d0
	move.l	a2,d1
	bsr	m_fdiv
	move.l	#$900,d1
	bsr	m_fmul
	asr.l	#8,d0
	cmp.w	#3,d0
	ble	.t4a
	moveq	#3,d0
.t4a:	moveq	#3,d1
	sub.w	d0,d1
	lsl.w	#2,d1
	move.w	O_BEB2(a5,d6.w),d0
	and.w	#$10,d0
	add.w	d1,d0
	move.w	O_BB8E(a5,d6.w),d1
	add.w	G_PAS(a5),d1
	and.w	#3,d1
	add.w	d1,d0
	move.w	d0,O_IMAGE(a5,d6.w)
	bra	.n
.t11:	cmp.w	#11,d5
	blt	.n
	cmp.w	#13,d5
	bgt	.n
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_29246
	bra	.n
.cache:	move.w	#SANS_ECRAN,O_ECRAN_X(a5,d6.w)
.n:	addq.w	#1,d4
	cmp.w	#$3d,d4
	blt	.s
	SORTIE_L
;
	ifd	DSP_GEOM
; F_28d7b avec la projection sur le DSP (commande 7 de geom.a56, docs/dsp_geometrie.md) : passe A
; (objet par objet, memes tests que l'original) : type, v, rayon, taille envoyes ; passe B (dans
; l'ordre des objets, entrelacee avec A des qu'un resultat est arrive) : toutes les ecritures de
; l'original, dans le meme ordre (F_29246 et p_vue_objet n'ecrivent que dans l'objet i et l'objet
; 63 : les entrees des objets suivants, lues plus tot par la passe A, sont les memes).
; Entree de la liste : i, type, sur le DSP (0 : type 1, cache), 0, v (3 mots longs).
PL_T	equ	20
DGE	macro
.\@:	btst	#1,HOTE_ISR.w
	beq.s	.\@
	move.l	d0,HOTE_DATA.w
	endm
DGL	macro
.\@:	btst	#0,HOTE_ISR.w
	beq.s	.\@
	move.l	HOTE_DATA.w,\1
	endm
F_28d7b_dsp:
	ENTREE_L 0
	move.w	#-1,$662a(a5)
	move.l	#$23aa2,d0
	bsr	appel_affichage
	move.w	$3be0(a5),d7
	asr.w	#1,d7			; l2 (demi-largeur de la vue)
	moveq	#7,d0			; tour : LIM, K, L16, axes de la camera
	bsr	dg_ecrire
	move.w	$c42a(a5),d0
	ext.l	d0
	asl.l	#8,d0
	bsr	dg_ecrire32
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	bsr	dg_ecrire32
	move.w	d7,d0
	ext.l	d0
	swap	d0
	clr.w	d0
	bsr	dg_ecrire32
	lea	O_DROITE+12*CAMERA_OBJET(a5),a0
	bsr	dg_ecrire_v
	lea	O_HAUT+12*CAMERA_OBJET(a5),a0
	bsr	dg_ecrire_v
	lea	O_AVANT+12*CAMERA_OBJET(a5),a0
	bsr	dg_ecrire_v
	lea	pl_liste,a3		; a3 : ecriture, a4 : lecture (passe B)
	move.l	a3,a4
	moveq	#0,d4			; i
.s:	OW	O_TYPE,d4,d5		; t
	tst.w	d5
	beq	.n
	cmp.w	#7,d5
	beq	.n
	cmp.w	$7a6(a5),d4
	beq	.n
	move.w	d4,(a3)
	move.w	d5,2(a3)
	clr.l	4(a3)
	cmp.w	#1,d5
	beq	.e
	move.w	#1,4(a3)
	move.w	d4,d6			; objet (empaquete) : type << 16 | taille, 24 bits bas de v0,
	add.w	d6,d6			;  v1, v2, leurs octets hauts, rayon
	moveq	#0,d0
	move.w	d5,d0
	swap	d0
	move.w	O_TAILLE(a5,d6.w),d0
	DGE
	OV	O_POS,d4,a0,d0		; v : position, moins la camera (ac9e) sauf types 2, 3
	cmp.w	#2,d5
	beq.s	.v0
	cmp.w	#3,d5
	beq.s	.v0
	lea	$ac9e(a5),a2
	move.l	(a0)+,d1
	sub.l	(a2)+,d1
	move.l	(a0)+,d2
	sub.l	(a2)+,d2
	move.l	(a0),d3
	sub.l	(a2),d3
	bra.s	.v
.v0:	movem.l	(a0),d1-d3
.v:	movem.l	d1-d3,8(a3)
	move.l	d1,d0			; (le port ne prend que les 24 bits bas)
	DGE
	move.l	d2,d0
	DGE
	move.l	d3,d0
	DGE
	moveq	#0,d0
	move.b	8(a3),d0
	lsl.w	#8,d0
	move.b	12(a3),d0
	lsl.l	#8,d0
	move.b	16(a3),d0
	DGE
	move.w	O_RAYON(a5,d6.w),d0
	ext.l	d0
	DGE
.e:	lea	PL_T(a3),a3
.b:	cmp.l	a3,a4			; passe B des objets dont le resultat est la
	beq.s	.n
	tst.w	4(a4)
	beq.s	.b1
	btst	#0,HOTE_ISR.w
	beq.s	.n
.b1:	bsr	dg_objet
	lea	PL_T(a4),a4
	bra.s	.b
.n:	addq.w	#1,d4
	cmp.w	#$3d,d4
	blt	.s
	moveq	#-1,d0			; fin du tour
	DGE
.r:	cmp.l	a3,a4			; passe B des derniers
	beq.s	.f
	bsr	dg_objet
	lea	PL_T(a4),a4
	bra.s	.r
.f:	SORTIE_L

; passe B de l'entree a4 (resultat du DSP lu si elle y est passee). Garde d4-d7/a2-a4.
; Reponse : etat | echelle << 8 ; repere : 24 bits bas de chaque valeur, puis leurs octets hauts ;
; visible : profondeur << 8 | x >> 8, (x & $ff) << 16 | y ; eclat : son mot.
dg_objet:
	movem.l	d4-d7,-(sp)
	move.w	(a4),d4			; i
	move.w	2(a4),d5		; t
	move.w	d4,d6
	add.w	d6,d6
	move.w	$b862(a5,d6.w),$c8c2(a5,d6.w)
	clr.w	$b862(a5,d6.w)
	tst.w	4(a4)
	beq	.cache			; (type 1)
	DGL	d7			; etat
	btst	#1,d7			; repere de la camera
	beq.s	.a
	DGL	d1
	DGL	d2
	DGL	d3
	DGL	d0
	rol.l	#8,d3			; octet haut (bits 24-31 lus : quelconques) remplace
	move.b	d0,d3
	ror.l	#8,d3
	lsr.l	#8,d0
	rol.l	#8,d2
	move.b	d0,d2
	ror.l	#8,d2
	lsr.l	#8,d0
	rol.l	#8,d1
	move.b	d0,d1
	ror.l	#8,d1
	move.w	d6,a0			; G_CAMERA + 12 i
	add.w	d6,a0
	add.w	d6,a0
	add.l	a0,a0
	lea	G_CAMERA(a5,a0.l),a0
	movem.l	d1-d3,(a0)
.a:	btst	#2,d7			; echelle
	beq.s	.b
	move.l	d7,d0
	lsr.l	#8,d0
	move.w	d0,$b8f6(a5,d6.w)
.b:	btst	#0,d7
	beq	.cache
	DGL	d1			; profondeur, position a l'ecran
	DGL	d2
	move.l	d1,d0
	lsr.l	#8,d0
	move.w	d0,$b862(a5,d6.w)
	move.b	d1,d0
	lsl.w	#8,d0
	swap	d2
	move.b	d2,d0
	swap	d2
	move.w	d0,O_ECRAN_X(a5,d6.w)
	move.w	d2,$ad44(a5,d6.w)
	cmp.w	#3,d5			; vues
	bne.s	.t4
	cmp.w	#$ff,$b8f6(a5,d6.w)
	bne	.f
	move.w	d4,d0
	lea	8(a4),a0
	bsr	p_vue_objet
	bra	.f
.t4:	cmp.w	#4,d5
	bne.s	.t11
	DGL	d0			; image d'un eclat selon la distance
	cmp.w	#3,d0
	ble.s	.t4a
	moveq	#3,d0
.t4a:	moveq	#3,d1
	sub.w	d0,d1
	lsl.w	#2,d1
	move.w	O_BEB2(a5,d6.w),d0
	and.w	#$10,d0
	add.w	d1,d0
	move.w	O_BB8E(a5,d6.w),d1
	add.w	G_PAS(a5),d1
	and.w	#3,d1
	add.w	d1,d0
	move.w	d0,O_IMAGE(a5,d6.w)
	bra.s	.f
.t11:	cmp.w	#11,d5
	blt.s	.f
	cmp.w	#13,d5
	bgt.s	.f
	move.w	d4,d0
	lea	8(a4),a0
	bsr	F_29246
	bra.s	.f
.cache:	move.w	#SANS_ECRAN,O_ECRAN_X(a5,d6.w)
.f:	movem.l	(sp)+,d4-d7
	rts

; port hote du DSP (le 68030 attend : interruptions du DSP de son cote) ; DGE : d0 emis (24
; bits bas), DGL : mot recu -> \1 (bits 24-31 quelconques), sur place
HOTE_ISR	equ	$ffffa202	; bit 0 mot recu, bit 1 emetteur libre
HOTE_DATA	equ	$ffffa204	; (mot long : octets 1-3 = le mot de 24 bits)
dg_ecrire:
	btst	#1,HOTE_ISR.w
	beq.s	dg_ecrire
	move.l	d0,HOTE_DATA.w
	rts
dg_ecrire32:				; bits 24-31 (signe etendu), puis 0-23
	move.l	d0,-(sp)
	asr.l	#8,d0
	asr.l	#8,d0
	asr.l	#8,d0
	bsr.s	dg_ecrire
	move.l	(sp)+,d0
	and.l	#$ffffff,d0
	bra.s	dg_ecrire
dg_ecrire_v:				; vecteur a0 (3 mots longs)
	move.l	(a0)+,d0
	bsr.s	dg_ecrire32
	move.l	(a0)+,d0
	bsr.s	dg_ecrire32
	move.l	(a0),d0
	bra.s	dg_ecrire32
dg_lire:
	btst	#0,HOTE_ISR.w
	beq.s	dg_lire
	move.l	HOTE_DATA.w,d0
	and.l	#$ffffff,d0
	rts
dg_lire32:
	move.l	d1,-(sp)
	bsr.s	dg_lire
	move.l	d0,d1
	lsl.l	#8,d1
	lsl.l	#8,d1
	lsl.l	#8,d1
	bsr.s	dg_lire
	or.l	d1,d0
	move.l	(sp)+,d1
	rts
	endc

; Secousse de l'ecran (0x556c).
F_556c:
	tst.w	$9efc(a5)
	beq	.f
	move.w	$80f8(a5),d0
	cmp.w	#9,d0
	beq	.a
	cmp.w	#$d,d0
	bne	.b
.a:	move.l	#$7a5e,d0
	bsr	appel_affichage
	move.w	#1,$b4(a5)
	clr.w	$9efc(a5)
	rts
.b:	cmp.w	#$13,d0
	bne	.f
	subq.w	#4,$9efc(a5)
	move.l	#$7a46,d0
	bra	appel_affichage
.f:	rts
; Rendu, une image sur [B2] (0x6b06) -> d0 = 1 si l'image est rendue.
F_6b06:
	bsr	F_556c
	subq.w	#1,$b0(a5)
	tst.w	$b0(a5)
	bgt	.non
	move.w	$b2(a5),$b0(a5)
	addq.w	#1,$c752(a5)
	bsr	F_28d7b
	bsr	F_2a9a6
	lea	.aff(pc),a0
.a:	move.l	(a0)+,d0
	beq	.b
	move.l	a0,-(sp)
	bsr	appel_affichage
	move.l	(sp)+,a0
	bra	.a
.b:	tst.w	$6624(a5)
	bne	.oui
	move.l	#$23c9e,d0
	bsr	appel_affichage
.oui:	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
.aff:	dc.l	$2f8ea,$2fab7,$8818,$8939,0	; flammes, tri, dessin

; --- decor qui suit la camera (objets 0x22-0x30) -------------------------------------------------
B_POINT		equ	$be1a		; point de reference de l'image (B856 : le precedent)
DROITE63	equ	O_DROITE+12*$3f	; axes de l'objet de travail 63
HAUT63		equ	O_HAUT+12*$3f
AVANT63		equ	O_AVANT+12*$3f

; d0.w = s, a0 = point p, d1.w = d, d2.l = r2, d3.l = r1 : objet de decor s (classe 0x3B) en
; p + d x avant + r2 x droite + r1 x haut de la camera, + AC9E ; vitesse et angle au hasard
; (0x2a78b).
F_2a78b:
	ENTREE_L 12
	move.w	d0,d4
	move.w	d1,d5
	move.l	d2,d6
	move.l	d3,d7
	lea	-12(a6),a1
	bsr	v_copie
	move.w	d4,d0
	moveq	#$3b,d1
	moveq	#-1,d2
	bsr	F_2cacc
	lea	-12(a6),a0
	lea	O_AVANT+12*CAMERA_OBJET(a5),a1
	move.w	d5,d0
	ext.l	d0
	asl.l	#8,d0
	bsr	v_ajout_fois
	lea	-12(a6),a0
	lea	O_DROITE+12*CAMERA_OBJET(a5),a1
	move.l	d6,d0
	bsr	v_ajout_fois
	lea	-12(a6),a0
	lea	O_HAUT+12*CAMERA_OBJET(a5),a1
	move.l	d7,d0
	bsr	v_ajout_fois
	OV	O_POS,d4,a1,d0
	lea	-12(a6),a0
	bsr	v_copie
	lea	$ac9e(a5),a0
	bsr	v_plus
	OV	O_VIT,d4,a0,d0
	moveq	#2,d0
	bsr	vecteur_hasard
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d6			; a
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	moveq	#1,d1
	sub.w	d0,d1			; 1 - b
	bpl	.p
	moveq	#0,d1
.p:	lsl.w	#4,d1
	add.w	d6,d1
	OWS	$beb2,d4,d1,d0
	SORTIE_L
; Objet lointain s (type 2) dans une direction au hasard : axes de la camera copies dans l'objet
; 63, tournes de 914E (tangage) puis 914C (lacet) quand tangage est vrai (d0 = 1), sinon dans
; l'ordre inverse ; position = avant x 0x3A9800, image au hasard.
p_lointain:
	movem.l	d4-d5,-(sp)
	move.w	d1,d4			; s
	move.w	d0,d5
	beq	.l
	move.w	$914e(a5),d0
	lea	HAUT63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#0,d1
	bsr	m_tourner
	move.w	$914c(a5),d0
	lea	DROITE63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#1,d1
	bsr	m_tourner
	bra	.p
.l:	move.w	$914c(a5),d0
	lea	DROITE63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#1,d1
	bsr	m_tourner
	move.w	$914e(a5),d0
	lea	HAUT63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#0,d1
	bsr	m_tourner
.p:	OV	O_POS,d4,a1,d0
	lea	AVANT63(a5),a0
	bsr	v_copie
	move.l	a1,a0
	move.l	#$3a9800,d0
	bsr	v_fois
	moveq	#5,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	#$20,d0
	OWS	$bb02,d4,d0,d1
	movem.l	(sp)+,d4-d5
	rts
; Decor au debut d'une vue (0x2a893) : objets 0x22-0x29 autour du point C9F (0x2a78b, distance
; et decalages au hasard), 0x2A-0x30 (type 2) au loin.
F_2a893:
	ENTREE_L 12
	lea	$c9f(a5),a0
	lea	-12(a6),a1
	bsr	v_copie
	moveq	#$22,d4
.a:	move.w	#$578,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d5			; d
	bsr	F_44de3
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,d7			; r1
	move.w	d5,d0
	bsr	F_44de3
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,d2			; r2
	move.l	d7,d3
	move.w	d5,d1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_2a78b
	addq.w	#1,d4
	cmp.w	#$2a,d4
	blt	.a
.b:	OWS	O_TYPE,d4,#2,d0
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914e(a5)
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914c(a5)
	moveq	#CAMERA_OBJET,d0
	moveq	#$3f,d1
	bsr	F_27bc4
	moveq	#0,d0			; (lacet puis tangage)
	move.w	d4,d1
	bsr	p_lointain
	addq.w	#1,d4
	cmp.w	#$31,d4
	blt	.b
	SORTIE_L
; Decor qui suit la camera, a chaque image rendue (0x2a9a6) : le premier objet 0x22-0x30 sorti
; de l'ecran est replace, un seul par appel. Type 2 : au loin du cote ou le joueur tourne (BF42,
; BD9A) ; type 4 (poussiere) : devant la camera, deux chances sur huit. Un objet de type 0, 9
; ou 0x21 redevient du decor (0x3B).
F_2a9a6:
	ENTREE_L 24
	lea	B_POINT(a5),a0
	lea	$b856(a5),a1
	bsr	v_copie
	lea	O_AVANT+12*CAMERA_OBJET(a5),a0
	lea	B_POINT(a5),a1
	bsr	v_copie
	move.l	a1,a0
	move.l	#$c800,d0
	bsr	v_fois
	lea	B_POINT(a5),a0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	move.l	#$1400,d0
	bsr	v_ajout_fois
	lea	B_POINT(a5),a0		; rel = point - precedent
	lea	-12(a6),a1
	bsr	v_copie
	lea	$b856(a5),a0
	bsr	v_moins
	moveq	#$22,d4
.s:	OW	O_ECRAN_X,d4,d0
	cmp.w	#SANS_ECRAN,d0
	bne	.n
	moveq	#7,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d5			; di
	tst.w	$c362(a5)		; (zone d'asteroides : la poussiere s'efface, 0x48f22)
	beq.s	.z
	cmp.w	#$2a,d4
	bge	.t
	move.w	d4,d0
	bsr	F_48f22
	bra	.t
.z:	OW	O_TYPE,d4,d0
	beq	.d
	cmp.w	#9,d0
	beq	.d
	cmp.w	#$21,d0
	bne	.t
.d:	move.w	d4,d0
	moveq	#$3b,d1
	moveq	#-1,d2
	bsr	F_2cacc
	moveq	#0,d5
.t:	OW	O_TYPE,d4,d0
	cmp.w	#2,d0
	bne	.t4
	tst.w	d5
	bne	.n
	move.w	$bf42(a5),d0
	or.w	$bd9a(a5),d0
	beq	.n
	moveq	#CAMERA_OBJET,d0
	moveq	#$3f,d1
	bsr	F_27bc4
	move.w	$bf42(a5),d0
	beq	.l
	moveq	#45,d1
	tst.w	d0
	bpl	.l1
	moveq	#-45,d1
.l1:	move.w	d1,$914e(a5)
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914c(a5)
.l:	tst.w	$bd9a(a5)
	beq	.r
	tst.w	$bf42(a5)
	beq	.l2
	moveq	#1,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	beq	.r
.l2:	moveq	#45,d1
	tst.w	$bd9a(a5)
	bpl	.l3
	moveq	#-45,d1
.l3:	move.w	d1,$914c(a5)
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914e(a5)
.r:	moveq	#1,d0			; (tangage puis lacet)
	move.w	d4,d1
	bsr	p_lointain
	bra	.f
.t4:	cmp.w	#4,d0
	bne	.n
	cmp.w	#2,d5
	bge	.n
	moveq	#CAMERA_OBJET,d0	; v = vitesse de la camera sur ses axes x 0xA00
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	lea	-24(a6),a1
	bsr	v_repere
	lea	-24(a6),a0
	move.l	#$a00,d0
	bsr	v_fois
	move.l	-16(a6),d6		; z
	bmi	.zn
	move.l	d6,d0
	asr.l	#8,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	d0,d0
	move.w	$c42a(a5),d5
	add.w	d5,d5
	add.w	d0,d5
	move.w	#$15e,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	d0,d5			; d
	bra	.dd
.zn:	moveq	#$28,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	$c42a(a5),d5
	add.w	d0,d5
.dd:	move.w	d5,d0
	lsr.w	#1,d0
	bsr	F_44de3
	move.w	d0,d7			; a
	move.w	d5,d0
	lsr.w	#1,d0
	bsr	F_44de3			; b
	moveq	#9,d1
	tst.l	d6
	ble	.k
	moveq	#8,d1
.k:	ext.l	d0
	asl.l	d1,d0
	add.l	-20(a6),d0
	move.l	d0,d3			; r1 = (b << k) + v[1]
	move.w	d7,d0
	ext.l	d0
	asl.l	d1,d0
	add.l	-24(a6),d0
	move.l	d0,d2			; r2 = (a << k) + v[0]
	move.w	d5,d1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_2a78b
	bra	.f
.n:	addq.w	#1,d4
	cmp.w	#$31,d4
	blt	.s
.f:	tst.w	$c362(a5)		; (zone d'asteroides : le champ suit, 0x490b7)
	beq.s	.f2
	bsr	F_490b7
.f2:	SORTIE_L

; TrainSim (0x6bfa) : temps - 1 et un point par image rendue, fin a 0 ; pause entre les vagues :
; affichage seul.
F_6bfa:
	tst.w	G_TRAINSIM(a5)
	beq	.f
	move.l	#$d820,d0
	bsr	appel_affichage
	move.l	#$6bae,d0
	bsr	appel_affichage
	tst.w	$c4(a5)
	ble	.t
	move.l	#$2746,d0
	bsr	appel_affichage
	move.l	#$d83e,d0
	bsr	appel_affichage
	move.l	#$109b2,d0
	bra	appel_affichage
.t:	addq.l	#1,$9d98(a5)
	subq.w	#1,$9d96(a5)
	tst.w	$9d96(a5)
	bgt	.f
	move.w	#4,$ae(a5)
.f:	rts
; Fin d'un tour de boucle (0x6ca0) : rendu ; TrainSim : temps, pause entre les vagues (C4).
F_6ca0:
	bsr	F_6b06
	tst.w	d0
	beq	.f
	move.l	#$221e2,d0
	bsr	appel_affichage
	bsr	F_6bfa
	move.l	#$23dcc,d0
	bsr	appel_affichage
	move.l	#$53bb,d0
	bsr	appel_affichage
	tst.w	$6624(a5)
	bne	.a
	move.l	#$23de7,d0
	bsr	appel_affichage
.a:	tst.w	G_TRAINSIM(a5)
	beq	.b
	move.l	#$7a76,d0
	bsr	appel_affichage
	tst.w	$c4(a5)
	beq	.b
	subq.w	#1,$c4(a5)
	bne	.b
	lea	O_POS(a5),a0		; fin de la pause : joueur ramene au centre s'il est loin
	bsr	m_long
	cmp.l	#$271000,d0
	ble	.c
	lea	O_POS(a5),a0
	bsr	v_zero
.c:	move.l	$9d9c(a5),d0
	add.l	d0,$9d98(a5)
	cmp.w	#-1,$660b(a5)
	bne	.d
	move.w	#1,$ae(a5)
	bra	.e
.d:	addq.w	#1,$307b(a5)
.e:	move.l	#$7a5e,d0
	bsr	appel_affichage
.b:	tst.w	$b4(a5)
	beq	.g
	clr.w	$b4(a5)
	move.l	#$7a5e,d0
	bra	appel_affichage
.g:	move.l	#$8897,d0
	bra	appel_affichage
.f:	rts
; Un tour de la boucle du vol (0x6ec3) : commandes, pas, rendu, cockpit (0x24bba, crochet) ->
; d0 = 0, ou AE (fin du vol).
tour_de_boucle:
	bsr	F_6347
	cmp.w	#-1,d0
	bne	.a
	move.w	#5,$ae(a5)
	bra	.f
.a:	tst.w	$ae(a5)
	bne	.f
	bsr	F_5515
	bsr	F_6ca0
	move.l	#$24bba,d0
	bsr	appel_affichage
.f:	move.w	$ae(a5),d0
	ext.l	d0
	rts

	section	bss
dsp_geom:	ds.b	1		; 1 : projection sur le DSP (F_28d7b_dsp)
	even
	ifd	DSP_GEOM
pl_liste:	ds.b	62*PL_T
	endc
crochet_entree:	ds.l	1		; module d'entrees (hors modele)
bc_ev:		ds.w	8		; evenement rendu par le module d'entrees
bc_clavier:	ds.b	4		; Ctrl, Alt, Maj
	section	text
