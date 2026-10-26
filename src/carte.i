; carte.i - plan de navigation (overlay 0x31940 de WC.EXE ; modele : tools-py/wc/carte.py, verifie
; au pixel pres contre l'original par verif_carte.py) : celui du briefing (scene 4). Tampon 9ED6 :
; cadre et etoiles (COCKPIT.VGA bloc 2, [117C]), zones d'asteroides et de mines des vagues, points de
; navigation (symbole du type : table 1118), noms places sans chevauchement, panneau de textes.
; A inclure apres instruments.i (nav_22848) et mission.i.

CT_TAMPON	equ	$9ED6		; descripteur du plan
CT_NOMS		equ	$9692		; contexte des noms (police 2)
CT_PANNEAU	equ	$96A4		; contexte du panneau (police 1)
CT_BOITES	equ	$95F2		; rectangles occupes (x0, y0, x1, y1)
CT_NN		equ	$96B6		; noms (x, y, couleur, texte)
CT_NB_BOITES	equ	$1182
CT_NB_NOMS	equ	$1180
CT_ECHELLE	equ	$1116
CT_CX		equ	$95C6
CT_CY		equ	$95C8

	section	text

; 0x319c3 : d0.w = x, d1.w = y du plan -> tampon : x / e + 0x4B, 0x43 - y / e (centre 95C6 / 95C8)
carte_319c3:
	move.w	d2,-(sp)
	move.w	CT_ECHELLE(a5),d2
	sub.w	CT_CX(a5),d0
	ext.l	d0
	divs	d2,d0
	add.w	#$4B,d0
	sub.w	CT_CY(a5),d1
	ext.l	d1
	divs	d2,d1
	neg.w	d1
	add.w	#$43,d1
	move.w	(sp)+,d2
	rts

; 0x319f2 : d0.l = x, d1.l = z -> d0.w = (x / 100) >> 8, d1.w = (z / 100) >> 8 ; a l'echelle si 1114
carte_319f2:
	divs.l	#100,d0
	asr.l	#8,d0
	divs.l	#100,d1
	asr.l	#8,d1
	tst.w	$1114(a5)
	bne.s	carte_319c3
	rts

; 0x31a4b : etendue (95EE, 95EA, 95F0, 95EC) etendue au point d0.w, d1.w
carte_etendre:
	cmp.w	$95EE(a5),d0
	bge.s	.a
	move.w	d0,$95EE(a5)
.a:	cmp.w	$95EA(a5),d0
	ble.s	.b
	move.w	d0,$95EA(a5)
.b:	cmp.w	$95F0(a5),d1
	bge.s	.c
	move.w	d1,$95F0(a5)
.c:	cmp.w	$95EC(a5),d1
	ble.s	.d
	move.w	d1,$95EC(a5)
.d:	rts

; 0x31ac5 : etendue des points et du joueur, centre et echelle du plan (150 x 135, marge de 50 % ;
; 100 si nulle) ; points de vaisseau a la position du vaisseau en vol
carte_31ac5:
	ENTREE
	clr.w	$1114(a5)
	move.w	$D256(a5),d0
	move.w	d0,$95EE(a5)
	move.w	d0,$95EA(a5)
	move.w	$D258(a5),d0
	move.w	d0,$95F0(a5)
	move.w	d0,$95EC(a5)
	moveq	#0,d4
.l:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.p
	move.w	d4,d6
	mulu	#$19,d6
	move.w	$D25B(a5,d6.l),d0	; (0x22fc2 : types 1 a 4)
	beq.s	.x
	cmp.w	#4,d0
	bhi.s	.x
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	bsr	F_45353
	cmp.w	#-1,d0
	beq.s	.x
	OV	O_POS,d0,a0,d1
	lea	$D263(a5,d6.l),a1
	bsr	v_copie
.x:	move.l	$D263(a5,d6.l),d0
	move.l	$D26B(a5,d6.l),d1
	bsr	carte_319f2
	move.w	d0,$D256(a5,d6.l)
	move.w	d1,$D258(a5,d6.l)
	bsr	carte_etendre
	addq.w	#1,d4
	bra	.l
.p:	move.l	O_POS(a5),d0
	move.l	O_POS+8(a5),d1
	bsr	carte_319f2
	bsr	carte_etendre
	move.w	$95EA(a5),d2
	sub.w	$95EE(a5),d2		; dx
	move.w	$95EC(a5),d3
	sub.w	$95F0(a5),d3		; dy
	move.w	d2,d0
	ext.l	d0
	divs	#2,d0
	add.w	$95EE(a5),d0
	move.w	d0,CT_CX(a5)
	move.w	d3,d0
	ext.l	d0
	divs	#2,d0
	add.w	$95F0(a5),d0
	move.w	d0,CT_CY(a5)
	move.w	d2,d0
	ext.l	d0
	divs	#2,d0
	add.w	d2,d0
	ext.l	d0
	divs	#$96,d0
	move.w	d3,d1
	ext.l	d1
	divs	#2,d1
	add.w	d3,d1
	ext.l	d1
	divs	#$87,d1
	cmp.w	d1,d0
	bge.s	.m
	move.w	d1,d0
.m:	tst.w	d0
	bne.s	.e
	moveq	#$64,d0
.e:	move.w	d0,CT_ECHELLE(a5)
	move.w	#1,$1114(a5)
	SORTIE

; 0x31e2c : d0.w x, d1.w y, d2.w l, d3.w h -> d0 = 1 si dans le plan (x, y > 0, x + l < 0x96,
; y + h < 0x87). Garde d1-d3.
carte_31e2c:
	tst.w	d0
	ble.s	.n
	tst.w	d1
	ble.s	.n
	add.w	d2,d0
	cmp.w	#$96,d0
	bge.s	.n
	move.w	d1,d0
	add.w	d3,d0
	cmp.w	#$87,d0
	bge.s	.n
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; 0x31e5a : d0.w x, d1.w y, d2.w l, d3.w h -> d0 = 1 si place libre (dans le plan, aucun point d'un
; rectangle occupe)
carte_31e5a:
	ENTREE
	movem.w	d0-d3,-(sp)
	bsr	carte_31e2c
	movem.w	(sp)+,d4-d7		; x, y, l, h
	cmp.w	#1,d0
	bne.s	.f
	moveq	#0,d3			; boite k
	lea	CT_BOITES(a5),a2
.k:	cmp.w	CT_NB_BOITES(a5),d3
	bge.s	.o
	move.w	d4,d1			; xx
.x:	move.w	d4,d0
	add.w	d6,d0
	cmp.w	d1,d0
	ble.s	.kn
	move.w	d5,d2			; yy
.y:	move.w	d5,d0
	add.w	d7,d0
	cmp.w	d2,d0
	ble.s	.xn
	cmp.w	(a2),d1
	blt.s	.yn
	cmp.w	4(a2),d1
	bgt.s	.yn
	cmp.w	2(a2),d2
	blt.s	.yn
	cmp.w	6(a2),d2
	bgt.s	.yn
	moveq	#0,d0
	bra.s	.f
.yn:	addq.w	#1,d2
	bra.s	.y
.xn:	addq.w	#1,d1
	bra.s	.x
.kn:	addq.w	#1,d3
	addq.l	#8,a2
	bra.s	.k
.o:	moveq	#1,d0
.f:	SORTIE

; 0x31eec : d0.w x, d1.w y, d2.w l, d3.w h : rectangle occupe ajoute. Modifie a0.
carte_31eec:
	move.l	d4,-(sp)
	move.w	CT_NB_BOITES(a5),d4
	lsl.w	#3,d4
	lea	CT_BOITES(a5,d4.w),a0
	move.w	d0,(a0)
	move.w	d1,2(a0)
	move.w	d0,d4
	add.w	d2,d4
	move.w	d4,4(a0)
	move.w	d1,d4
	add.w	d3,d4
	move.w	d4,6(a0)
	addq.w	#1,CT_NB_BOITES(a5)
	move.l	(sp)+,d4
	rts

; 0x31f4a : d0.w x, d1.w y, d2.w l, d3.w force -> d0 = 1 : nom en (x, y) (place libre, ou dans le plan
; si force) ; position gardee dans le nom en cours
carte_31f4a:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.w	d3,d7
	moveq	#6,d3
	bsr	carte_31e5a
	tst.w	d0
	bne.s	.o
	tst.w	d7
	beq.s	.f
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	moveq	#6,d3
	bsr	carte_31e2c
	tst.w	d0
	beq.s	.f
.o:	move.w	CT_NB_NOMS(a5),d0
	lsl.w	#3,d0
	lea	CT_NN(a5,d0.w),a0
	move.w	d4,(a0)
	move.w	d5,2(a0)
	moveq	#1,d0
.f:	movem.l	(sp)+,d4-d7
	rts

; 0x31fae : d0.w x, d1.w y, d2.w couleur, d3.w texte (DGROUP) : nom pres de (x, y) (a droite, dessous,
; a gauche, dessous aligne, dessus, de plus en plus loin ; 12 essais, au dernier meme occupe)
carte_31fae:
	ENTREE
	move.w	d0,d4			; x
	move.w	d1,d5			; y
	moveq	#0,d0
	move.w	d3,d0
	lea	(a5,d0.l),a0
	moveq	#-1,d6
.n:	addq.w	#1,d6
	tst.b	(a0)+
	bne.s	.n
	lsl.w	#2,d6
	addq.w	#2,d6			; l = longueur x 4 + 2
	move.w	CT_NB_NOMS(a5),d0
	lsl.w	#3,d0
	lea	CT_NN(a5,d0.w),a2
	move.w	d2,4(a2)
	move.w	d3,6(a2)
	moveq	#-1,d7			; essai
.l:	addq.w	#1,d7
	moveq	#0,d3			; (force au 12e essai)
	cmp.w	#$C,d7
	bne.s	.f0
	moveq	#1,d3
.f0:	move.w	d3,a3
	move.w	d4,d0			; a droite
	add.w	d7,d0
	addq.w	#4,d0
	move.w	d5,d1
	move.w	d6,d2
	moveq	#0,d3
	bsr	carte_31f4a
	tst.w	d0
	bne	.ok
	move.w	d6,d0			; dessous, centre
	asr.w	#1,d0
	neg.w	d0
	add.w	d4,d0
	move.w	d5,d1
	add.w	d7,d1
	addq.w	#5,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	carte_31f4a
	tst.w	d0
	bne.s	.ok
	move.w	d4,d0			; a gauche
	sub.w	d6,d0
	subq.w	#3,d0
	sub.w	d7,d0
	move.w	d5,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	carte_31f4a
	tst.w	d0
	bne.s	.ok
	move.w	d4,d0			; dessous
	move.w	d5,d1
	add.w	d7,d1
	addq.w	#5,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	carte_31f4a
	tst.w	d0
	bne.s	.ok
	move.w	d6,d0			; dessus, centre
	asr.w	#1,d0
	neg.w	d0
	add.w	d4,d0
	move.w	d5,d1
	sub.w	#9,d1
	sub.w	d7,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	carte_31f4a
	tst.w	d0
	bne.s	.ok
	cmp.w	#$C,d7
	bne	.l
.ok:	move.w	(a2),d0
	move.w	2(a2),d1
	move.w	d6,d2
	moveq	#6,d3
	bsr	carte_31eec
	addq.w	#1,CT_NB_NOMS(a5)
	SORTIE

; 0x321ca : noms dessines ("%X%Y%F%s", contexte courant)
carte_321ca:
	movem.l	d4/a2,-(sp)
	moveq	#0,d4
	lea	CT_NN(a5),a2
.l:	cmp.w	CT_NB_NOMS(a5),d4
	bge.s	.f
	lea	txt_args,a1
	moveq	#3-1,d1
.a:	move.w	(a2)+,d0
	ext.l	d0
	move.l	d0,(a1)+
	dbra	d1,.a
	moveq	#0,d0
	move.w	(a2)+,d0
	move.l	d0,(a1)+
	move.w	#$11A8,d0
	bsr	ch_ds
	bsr	txt_printf
	addq.w	#1,d4
	bra.s	.l
.f:	movem.l	(sp)+,d4/a2
	rts

; --- symboles : d0.w x, d1.w y, d2.w r, d3.w couleur ; rectangle occupe ajoute si r < 5 ----------
carte_occuper:
	cmp.w	#5,d2
	bge.s	.f
	movem.w	d0-d3,-(sp)
	sub.w	d2,d0
	sub.w	d2,d1
	add.w	d2,d2
	addq.w	#1,d2
	move.w	d2,d3
	bsr	carte_31eec
	movem.w	(sp)+,d0-d3
.f:	rts

carte_param:				; p_desc = [9692], p_coul = d3
	move.w	CT_NOMS(a5),p_desc
	clr.w	p_dclip
	move.w	d3,p_coul
	rts

; 0x32219 : cercle (ellipse r x r 7 / 8, entree 19)
carte_cercle:
	movem.w	d0-d3,-(sp)
	bsr	carte_param
	move.w	d0,p_x
	move.w	d1,p_y
	move.w	d2,p_x2
	move.w	d2,d0
	mulu	#7,d0
	lsr.w	#3,d0
	move.w	d0,p_y2
	bsr	tm_ellipse
	movem.w	(sp)+,d0-d3
	bra.s	carte_occuper

; 0x322c9 : carre (4 points si r = 0, contour sinon)
carte_carre:
	move.l	d4,-(sp)
	movem.w	d0-d3,-(sp)
	bsr	carte_param
	tst.w	d2
	bne.s	.c
	move.w	d0,p_x
	move.w	d1,p_y
	bsr	tm_point
	addq.w	#1,p_x
	bsr	tm_point
	subq.w	#1,p_x
	addq.w	#1,p_y
	bsr	tm_point
	addq.w	#1,p_x
	bsr	tm_point
	bra.s	.f
.c:	move.w	d0,d4
	sub.w	d2,d4
	move.w	d4,p_x
	move.w	d1,d4
	sub.w	d2,d4
	move.w	d4,p_y
	move.w	d0,d4
	add.w	d2,d4
	move.w	d4,p_x2
	move.w	d1,d4
	add.w	d2,d4
	move.w	d4,p_y2
	bsr	tm_cadre
.f:	movem.w	(sp)+,d0-d3
	move.l	(sp)+,d4
	bra	carte_occuper

; segment (d4.w, d5.w) - (d6.w, d7.w) (p_desc, p_coul poses)
carte_seg:
	move.w	d4,p_x
	move.w	d5,p_y
	move.w	d6,p_x2
	move.w	d7,p_y2
	bra	tm_ligne

; 0x323e5 : triangle, pointe en haut
carte_triangle:
	movem.l	d4-d7,-(sp)
	movem.w	d0-d3,-(sp)
	bsr	carte_param
	move.w	d0,d4			; (x, y - r) - (x + r, y + r)
	move.w	d1,d5
	sub.w	d2,d5
	move.w	d0,d6
	add.w	d2,d6
	move.w	d1,d7
	add.w	d2,d7
	bsr	carte_seg
	movem.w	(sp),d0-d3
	move.w	d0,d4			; (x + r, y + r) - (x - r, y + r)
	add.w	d2,d4
	move.w	d1,d5
	add.w	d2,d5
	move.w	d0,d6
	sub.w	d2,d6
	move.w	d5,d7
	bsr	carte_seg
	movem.w	(sp),d0-d3
	move.w	d0,d4			; (x - r, y + r) - (x, y - r)
	sub.w	d2,d4
	move.w	d1,d5
	add.w	d2,d5
	move.w	d0,d6
	move.w	d1,d7
	sub.w	d2,d7
	bsr	carte_seg
	movem.w	(sp)+,d0-d3
	movem.l	(sp)+,d4-d7
	bra	carte_occuper

; 0x3242f : croix (deux diagonales)
carte_croix:
	movem.l	d4-d7,-(sp)
	movem.w	d0-d3,-(sp)
	bsr	carte_param
	move.w	d0,d4
	sub.w	d2,d4
	move.w	d1,d5
	sub.w	d2,d5
	move.w	d0,d6
	add.w	d2,d6
	move.w	d1,d7
	add.w	d2,d7
	bsr	carte_seg
	movem.w	(sp),d0-d3
	move.w	d0,d4
	sub.w	d2,d4
	move.w	d1,d5
	add.w	d2,d5
	move.w	d0,d6
	add.w	d2,d6
	move.w	d1,d7
	sub.w	d2,d7
	bsr	carte_seg
	movem.w	(sp)+,d0-d3
	movem.l	(sp)+,d4-d7
	bra	carte_occuper

; 0x2357e / 0x324af : decoupe du plan (d0.w x0, d1.w y0, d2.w x1, d3.w y1)
carte_324af:
	movem.w	d0-d3,CT_TAMPON+4(a5)
	rts

; 0x324cc : zone d'une vague : a0 = point de la vague, a1 = decalage du pilote (vecteurs), d0.w =
; rayon, d1.w = couleur, d2.w = nom : cercle de rayon r / (100 x echelle) en a + b, nom
carte_zone:
	ENTREE
	move.w	d1,d6			; couleur
	move.w	d2,d7			; nom
	ext.l	d0
	move.w	CT_ECHELLE(a5),d1
	muls	#100,d1
	divs.l	d1,d0
	move.w	d0,d5			; r
	move.l	(a0),d0
	add.l	(a1),d0
	move.l	8(a0),d1
	add.l	8(a1),d1
	bsr	carte_319f2
	move.w	d0,d3
	move.w	d1,d4
	move.w	d5,d2
	move.w	d3,d0
	move.w	d4,d1
	move.w	d6,d3
	bsr	carte_cercle
	move.w	d6,d2
	move.w	d7,d3
	bsr	carte_31fae
	SORTIE

; 0x3259c : plan (sans le joueur : briefing) : cadre et etoiles, noms (police 2), zones des vagues,
; points de navigation (symbole du type ; vaisseau perdu, point vu (2) ou a sauter : non), noms
carte_3259c:
	ENTREE
	moveq	#1,d0
	moveq	#1,d1
	move.w	#$99,d2
	move.w	#$8A,d3
	bsr	carte_324af
	move.w	#CT_TAMPON,p_desc
	clr.w	p_dclip
	move.w	#1,p_x
	move.w	#1,p_y
	move.l	$117C(a5),p_img
	clr.w	p_idx
	bsr	tm_image
	moveq	#2,d0
	moveq	#2,d1
	move.w	#$98,d2
	move.w	#$89,d3
	bsr	carte_324af
	move.w	#CT_TAMPON,CT_NOMS(a5)
	move.w	#$A8A6,CT_NOMS+$C(a5)
	move.w	#CT_NOMS,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	moveq	#-1,d3
	bsr	ctx_74e5
	clr.b	CT_NOMS+$10(a5)
	clr.w	CT_NB_NOMS(a5)
	clr.w	CT_NB_BOITES(a5)
	bsr	carte_31ac5
	lea	$687C(a5),a2		; vagues : zones (asteroides 0x16, mines 0x17)
.v:	tst.b	$1E(a2)
	beq.s	.vf
	moveq	#0,d4
.k:	move.w	d4,d0
	add.w	d0,d0
	move.w	$39(a2,d0.w),d0
	cmp.w	#-1,d0
	beq.s	.kn
	mulu	#$2A,d0
	lea	$6E80(a5,d0.l),a3
	move.w	(a3),d0
	move.w	#$11B1,d2
	move.b	$2E24(a5),d1
	cmp.w	#$16,d0
	beq.s	.z
	move.w	#$11BB,d2
	move.b	$2E1A(a5),d1
	cmp.w	#$17,d0
	bne.s	.kn
.z:	and.w	#$ff,d1
	move.w	$1C(a3),d0
	lea	$1F(a2),a0
	lea	9(a3),a1
	bsr	carte_zone
.kn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.k
	lea	$4D(a2),a2
	bra.s	.v
.vf:	moveq	#0,d4			; points de navigation
.n:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge	.nf
	move.w	d4,d6
	mulu	#$19,d6			; r
	move.w	$D25B(a5,d6.l),d0	; (0x22fc2)
	beq.s	.n1
	cmp.w	#4,d0
	bhi.s	.n1
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	mulu	#$2A,d0
	tst.b	$6EA6(a5,d0.l)
	bne	.nn
	btst	#1,$D25E(a5,d6.l)	; (0x227ac : drapeau 2)
	bne	.nn
.n1:	move.w	$D256(a5,d6.l),d0
	move.w	$D258(a5,d6.l),d1
	bsr	carte_319c3
	move.w	d0,d5			; x
	move.w	d1,d7			; y
	move.w	d4,d0
	bsr	F_228ee
	tst.w	d0
	bne	.nn
	move.w	$D25B(a5,d6.l),d0
	mulu	#$A,d0
	lea	$1118(a5,d0.l),a3	; symbole du type
	btst	#0,$D25E(a5,d6.l)	; (0x22789 : pas encore vu : point)
	bne.s	.s
	move.w	#CT_TAMPON,p_desc
	clr.w	p_dclip
	move.w	d5,p_x
	move.w	d7,p_y
	moveq	#0,d0
	move.w	4(a3),d0
	moveq	#0,d1
	move.b	(a5,d0.l),d1
	move.w	d1,p_coul
	bsr	tm_point
.s:	moveq	#0,d0
	move.w	6(a3),d0
	moveq	#0,d3
	move.b	(a5,d0.l),d3
	move.w	2(a3),d2
	move.w	d5,d0
	move.w	d7,d1
	move.w	(a3),a0
	cmp.w	#1,a0
	bne.s	.s2
	bsr	carte_carre
	bra.s	.sf
.s2:	cmp.w	#2,a0
	bne.s	.s3
	bsr	carte_cercle
	bra.s	.sf
.s3:	cmp.w	#3,a0
	bne.s	.s4
	bsr	carte_triangle
	bra.s	.sf
.s4:	cmp.w	#4,a0
	bne.s	.sf
	bsr	carte_croix
.sf:	moveq	#0,d2			; couleur du nom (2E19 : point choisi)
	move.b	$2E19(a5),d2
	move.b	$660D(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	beq.s	.c
	moveq	#0,d0
	move.w	8(a3),d0
	move.b	(a5,d0.l),d2
.c:	move.w	d4,d0
	add.w	d0,d0
	move.w	CT_NB_NOMS(a5),$95CA(a5,d0.w)
	move.b	$D25D(a5,d6.l),d1	; (0x320ef : nom une fois par vaisseau)
	ext.w	d1
	cmp.w	#-1,d1
	beq.s	.t
	moveq	#0,d0
	moveq	#0,d3
.u:	cmp.w	d4,d3
	bge.s	.t
	cmp.b	$D25D(a5,d0.l),d1
	beq.s	.nn
	add.w	#$19,d0
	addq.w	#1,d3
	bra.s	.u
.t:	move.w	d2,-(sp)
	move.w	d4,d0
	bsr	nav_22848
	move.w	d0,d3
	move.w	(sp)+,d2
	move.w	d5,d0
	move.w	d7,d1
	bsr	carte_31fae
.nn:	addq.w	#1,d4
	bra	.n
.nf:	bsr	carte_321ca
	moveq	#0,d0
	moveq	#0,d1
	move.w	#$103,d2
	move.w	#$9B,d3
	bsr	carte_324af
	SORTIE

; panneau : d0.w alignement, d1.w couleur, d2.w format (DGROUP), arguments dans txt_args : printf
; dans le tampon du contexte puis paragraphe (0x31940)
carte_texte:
	moveq	#0,d3
	move.w	TX_CTX(a5),d3
	lea	(a5,d3.l),a1
	move.b	d1,$a(a1)
	move.b	d0,$10(a1)
	move.w	d2,d0
	bsr	ch_ds
	bsr	txt_tampon
	moveq	#0,d3
	move.w	TX_CTX(a5),d3
	move.w	#SEG_DS,d0
	swap	d0
	move.w	$c(a5,d3.l),d0
	bra	txt_paragraphe

; 0x32a62 : d0.w = titre : plan complet (sans le joueur) : fond 2E16, panneau a droite (decoupe
; 0x9B-0x103, police 1 : titre, secteur, systeme, aile, ordre, notes du point choisi), plan
carte_32a62:
	ENTREE
	move.w	d0,d7
	move.w	#CT_TAMPON,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	move.w	#$9B,d0
	moveq	#2,d1
	move.w	#$103,d2
	move.w	#$9B,d3
	bsr	carte_324af
	move.w	#CT_TAMPON,CT_PANNEAU(a5)
	move.w	#$A8A6,CT_PANNEAU+$C(a5)
	move.w	#CT_PANNEAU,d0
	moveq	#1,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	clr.b	CT_PANNEAU+$10(a5)
	clr.w	CT_PANNEAU+2(a5)
	clr.w	CT_PANNEAU+4(a5)
	moveq	#0,d6
	move.b	$2E22(a5),d6		; couleur
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1250,d2
	bsr	carte_texte
	moveq	#0,d0
	move.w	d7,d0
	move.l	d0,txt_args
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1252,d2
	bsr	carte_texte
	move.l	#$1184,txt_args
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1257,d2
	bsr	carte_texte
	move.l	#$9574,txt_args
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1263,d2
	bsr	carte_texte
	move.l	#$959C,txt_args
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1270,d2
	bsr	carte_texte
	move.w	$9560(a5),d0		; ordre du joueur (table 1192)
	mulu	#$2A,d0
	move.w	$6E86(a5,d0.l),d0
	add.w	d0,d0
	moveq	#0,d1
	move.w	$1192(a5,d0.w),d1
	move.l	d1,txt_args
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1278,d2
	bsr	carte_texte
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1280,d2
	bsr	carte_texte
	move.b	$660D(a5),d0		; (0x32a29 : note du point choisi, sans le '?' de tete)
	ext.w	d0
	muls	#$19,d0
	moveq	#0,d1
	move.w	$D261(a5,d0.l),d1
	cmp.b	#'?',(a5,d1.l)
	bne.s	.n
	addq.w	#1,d1
.n:	move.l	d1,txt_args
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1288,d2
	bsr	carte_texte
	bsr	carte_3259c
	SORTIE
