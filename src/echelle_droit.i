; echelle_droit.i - angles 0, 90, 180, 270 de SUPERTM.DRV (toutes echelles, quatre miroirs), au
; pixel pres (inclus par echelle.i). Specification : tools-py/wc/echelle.py (axe, axe_90_agrandi,
; _Q_REDUC, _Q_AGR, _remplir, _quart_agrandi_decoupe).
; Chaque axe est une table d'intervalles d'ecran [a, b[ par indice de l'image (dr_tx : colonnes
; d'ecran, dr_ty : lignes) ; a 0 degre, la colonne c de l'image va en x, la ligne r en y ; a 90,
; transpose (ligne r -> x, colonne c -> y). Le trace remplit les rectangles, limites au rectangle
; de decoupe. A 90 degres en agrandissement, image qui deborde : nombre de pixels restant d'un
; segment teste comme un octet signe (l'original ne trace pas les segments de 128 pixels et plus,
; sauf le pixel coupe par le bord d'arrivee, avec la valeur du premier : _quart_agrandi_decoupe).

	section	text

rot_droit:
	clr.w	ech_nboite
	move.l	a0,ev_img
	move.w	ech_angle,d0
	move.w	ech_drap,d1
	and.w	#$30,d1
	cmp.w	#180,d0
	blo.s	.a
	sub.w	#180,d0
	eor.w	#$30,d1
.a:	move.w	d1,dr_f
	move.w	(a0),d2			; droite
	move.w	2(a0),d3		; gauche
	move.w	4(a0),d4		; haut
	move.w	6(a0),d5		; bas
	move.w	d3,dr_W
	add.w	d2,dr_W
	addq.w	#1,dr_W			; largeur = gauche + droite + 1
	move.w	d4,dr_H
	add.w	d5,dr_H
	addq.w	#1,dr_H			; hauteur = haut + bas + 1
	clr.w	dr_quart
	tst.w	d0
	bne	.q90
	; 0 degre : colonnes en x (gauche / droite, miroir $10), lignes en y (haut / bas, $20)
	clr.w	dr_tr
	move.w	ech_x,d0
	move.w	d3,d1			; (avant : gauche, arriere : droite)
	moveq	#$10,d7
	and.w	dr_f,d7
	beq.s	.x0
	move.w	d2,d1
.x0:	move.w	dr_W,d6
	lea	dr_tx,a1
	movem.l	d2-d5,-(sp)
	bsr	dr_axe
	movem.l	(sp)+,d2-d5
	move.w	ech_y,d0
	move.w	d4,d1
	moveq	#$20,d7
	and.w	dr_f,d7
	beq.s	.y0
	move.w	d5,d1
.y0:	move.w	dr_H,d6
	lea	dr_ty,a1
	bsr	dr_axe
	bra	.tables
.q90:	move.w	#1,dr_tr		; 90 degres : lignes de l'image en x, colonnes en y
	move.w	dr_f,d0
	lsr.w	#2,d0			; (drapeaux / $10 x 4 : entree des tables de 4 octets)
	cmp.w	#$100,ech_s
	bhs	.q90a
	lea	dr_qreduc,a2		; reduction : _Q_REDUC (ex, mx, ey, my)
	add.w	d0,a2
	move.w	ech_x,d0		; x : (haut, bas) ou (bas, haut), miroir
	move.w	d4,d1
	tst.b	(a2)
	beq.s	.r1
	move.w	d5,d1
.r1:	move.w	d5,dr_e2
	tst.b	(a2)
	beq.s	.r1b
	move.w	d4,dr_e2
.r1b:	moveq	#0,d7
	move.b	1(a2),d7
	beq.s	.r2
	move.w	dr_e2,d1		; (miroir : l'etendue arriere)
.r2:	move.w	dr_H,d6
	lea	dr_tx,a1
	movem.l	d2-d5/a2,-(sp)
	bsr	dr_axe
	movem.l	(sp)+,d2-d5/a2
	move.w	ech_y,d0		; y : (gauche, droite) ou (droite, gauche), miroir
	move.w	d3,d1
	tst.b	2(a2)
	beq.s	.r3
	move.w	d2,d1
.r3:	move.w	d2,dr_e2
	tst.b	2(a2)
	beq.s	.r3b
	move.w	d3,dr_e2
.r3b:	moveq	#0,d7
	move.b	3(a2),d7
	beq.s	.r4
	move.w	dr_e2,d1
.r4:	move.w	dr_W,d6
	lea	dr_ty,a1
	bsr	dr_axe
	bra	.tables
.q90a:	lea	dr_qagr,a2		; agrandissement : _Q_AGR (ex, rx, ey, ry)
	add.w	d0,a2
	move.w	ech_x,d0		; x : (haut, bas)[ex] + 1, recul rx
	move.w	d4,d1
	tst.b	(a2)
	beq.s	.g1
	move.w	d5,d1
.g1:	addq.w	#1,d1
	move.w	dr_H,d6
	moveq	#0,d7
	move.b	1(a2),d7
	lea	dr_tx,a1
	movem.l	d2-d5/a2,-(sp)
	bsr	dr_axe90
	movem.l	(sp)+,d2-d5/a2
	move.w	ech_y,d0		; y : (gauche, droite)[ey], recul ry
	move.w	d3,d1
	tst.b	2(a2)
	beq.s	.g2
	move.w	d2,d1
.g2:	move.w	d1,d5
	mulu	ech_s,d5
	and.w	#$ff,d5
	move.w	d5,dr_acc		; fraction de depart (pour le cas deborde)
	move.w	dr_W,d6
	moveq	#0,d7
	move.b	3(a2),d7
	move.w	d7,dr_recul
	lea	dr_ty,a1
	bsr	dr_axe90
	move.w	#1,dr_quart
	; boite (intervalles monotones : premiers et derniers) ; rejet ; tables limitees au rectangle
.tables:
	lea	dr_tx,a1
	move.w	dr_tr,d0
	move.w	dr_W,d6			; (x : colonnes a 0 degre, lignes a 90)
	tst.w	d0
	beq.s	.t1
	move.w	dr_H,d6
.t1:	bsr	dr_bornes
	move.w	d0,dr_bx0
	move.w	d1,dr_bx1
	lea	dr_ty,a1
	move.w	dr_H,d6
	tst.w	dr_tr
	beq.s	.t2
	move.w	dr_W,d6
.t2:	bsr	dr_bornes
	move.w	d0,d2
	move.w	d1,d3
	move.w	dr_bx0,d0
	move.w	dr_bx1,d1
	exg	d1,d2			; (d0, d1) - (d2, d3)
	bsr	ech_boite_rect
	bne	.fin
	tst.w	dr_quart		; 90 degres agrandi : deborde ?
	beq.s	.tr
	move.w	d4,dr_quart
.tr:	lea	dr_tx,a1
	lea	dr_txc,a2
	move.w	dr_W,d6
	tst.w	dr_tr
	beq.s	.t3
	move.w	dr_H,d6
.t3:	move.w	ech_clip,d0
	move.w	ech_clip+4,d1
	addq.w	#1,d1
	bsr	dr_limiter
	lea	dr_ty,a1
	lea	dr_tyc,a2
	move.w	dr_H,d6
	tst.w	dr_tr
	beq.s	.t4
	move.w	dr_W,d6
.t4:	move.w	ech_clip+2,d0
	move.w	ech_clip+6,d1
	addq.w	#1,d1
	bsr	dr_limiter
	; segments
	move.l	ev_img,a0
	lea	8(a0),a6
	ifeq	ECH_BPP-2
	move.l	ech_palette,a3
	endc
.seg:	move.w	(a6),d7			; n
	beq	.fin
	lea	6(a6),a1		; pixels
	move.w	4(a6),d0
	move.l	ev_img,a0
	add.w	4(a0),d0		; r = y + haut
	move.w	2(a6),d1
	add.w	2(a0),d1		; c0 = x + gauche
	tst.w	dr_tr
	bne.s	.t90
	bsr	dr_seg0
	bra.s	.suiv
.t90:	tst.w	dr_quart
	beq.s	.t90n
	bsr	dr_seg90d
	bra.s	.suiv
.t90n:	bsr	dr_seg90
.suiv:	move.w	(a6),d0
	addq.w	#1,d0
	and.w	#-2,d0
	lea	6(a6,d0.w),a6
	bra	.seg
.fin:	rts

; Axe a 0 degre (et 90 en reduction) : d0 = p, d1 = etendue E (avant, ou arriere si miroir),
; d6 = n, d7 <> 0 : miroir, a1 = table (n paires de mots a, b). P = E x s ; depart d0 - (P >> 8),
; fraction -P & $ff ; indice i : [(i x s + acc) >> 8, ((i + 1) x s + acc) >> 8[ ; miroir : depuis
; la borne rb = depart + ((n x s + acc) >> 8) + 1 (reduction) ou - 1 (agrandissement), a l'envers.
dr_axe:
	moveq	#0,d3
	move.w	ech_s,d3
	ext.l	d1
	muls	d3,d1			; P
	move.l	d1,d2
	asr.l	#8,d2
	sub.w	d2,d0			; depart
	neg.l	d1
	and.l	#$ff,d1			; acc
	tst.w	d7
	bne.s	.m
	subq.w	#1,d6
	bmi.s	.f
.l:	move.l	d1,d2
	lsr.l	#8,d2
	add.w	d0,d2
	move.w	d2,(a1)+
	add.l	d3,d1
	move.l	d1,d2
	lsr.l	#8,d2
	add.w	d0,d2
	move.w	d2,(a1)+
	dbra	d6,.l
.f:	rts
.m:	moveq	#0,d2			; rb
	move.w	d6,d2
	mulu	d3,d2
	add.l	d1,d2
	lsr.l	#8,d2
	add.w	d0,d2
	addq.w	#1,d2
	cmp.w	#$100,d3
	blo.s	.m1
	subq.w	#2,d2
.m1:	addq.w	#1,d2			; rb + 1
	subq.w	#1,d6
	bmi.s	.f
.ml:	move.l	d1,d4			; (rb + 1 - b, rb + 1 - a)
	add.l	d3,d4
	lsr.l	#8,d4
	move.w	d2,d5
	sub.w	d4,d5
	move.w	d5,(a1)+
	move.l	d1,d4
	lsr.l	#8,d4
	move.w	d2,d5
	sub.w	d4,d5
	move.w	d5,(a1)+
	add.l	d3,d1
	dbra	d6,.ml
	rts

; Axe a 90 degres en agrandissement : d0 = p, d1 = E + plus1, d6 = n, d7 <> 0 : recul, a1 =
; table. P = (E + plus1) x s ; depart d0 - (P >> 8), fraction P & $ff (non inversee) ; A(i) =
; (i x s + acc) >> 8 ; [d + A(i), d + A(i+1)[, ou en recul [S - A(i+1), S - A(i)[, S = d + A(n).
dr_axe90:
	moveq	#0,d3
	move.w	ech_s,d3
	ext.l	d1
	muls	d3,d1
	move.l	d1,d2
	asr.l	#8,d2
	sub.w	d2,d0			; depart
	and.l	#$ff,d1			; acc
	tst.w	d7
	beq.s	.n
	moveq	#0,d2			; S = depart + A(n)
	move.w	d6,d2
	mulu	d3,d2
	add.l	d1,d2
	lsr.l	#8,d2
	add.w	d2,d0
.n:	subq.w	#1,d6
	bmi.s	.f
.l:	move.l	d1,d2
	lsr.l	#8,d2			; A(i)
	move.l	d1,d4
	add.l	d3,d4
	lsr.l	#8,d4			; A(i+1)
	tst.w	d7
	bne.s	.r
	add.w	d0,d2
	add.w	d0,d4
	move.w	d2,(a1)+
	move.w	d4,(a1)+
	bra.s	.s
.r:	move.w	d0,d5
	sub.w	d4,d5
	move.w	d5,(a1)+
	move.w	d0,d5
	sub.w	d2,d5
	move.w	d5,(a1)+
.s:	add.l	d3,d1
	dbra	d6,.l
.f:	rts

; table a1 (d6 paires) -> d0 = min des a, d1 = max des b - 1 (premiere et derniere paires)
dr_bornes:
	move.w	(a1),d0
	move.w	2(a1),d1
	subq.w	#1,d6
	lsl.w	#2,d6
	move.w	(a1,d6.w),d2
	move.w	2(a1,d6.w),d3
	cmp.w	d2,d0
	ble.s	.a
	move.w	d2,d0
.a:	cmp.w	d3,d1
	bge.s	.b
	move.w	d3,d1
.b:	subq.w	#1,d1
	rts

; table a1 (d6 paires) -> a2 : intervalles limites a [d0, d1[ (vides : a >= b)
dr_limiter:
	subq.w	#1,d6
	bmi.s	.f
.l:	move.w	(a1)+,d2
	move.w	(a1)+,d3
	cmp.w	d0,d2
	bge.s	.a
	move.w	d0,d2
.a:	cmp.w	d1,d3
	ble.s	.b
	move.w	d1,d3
.b:	move.w	d2,(a2)+
	move.w	d3,(a2)+
	dbra	d6,.l
.f:	rts

; remplir [d2, d3[ de la ligne d'ecran d4 avec la couleur d5 (index ; 16 bits : par la palette).
; Modifie d2, d3, a4.
DR_LIGNE	macro
	move.w	d4,d3
	muls	#ECH_LIGNE,d3
	move.l	ech_cible,a4
	add.l	d3,a4
	ifeq	ECH_BPP-2
	add.w	d2,a4
	endc
	add.w	d2,a4
	endm

; Segment a 0 degre : d0 = r, d1 = c0, d7 = n, a1 = pixels. Lignes d'ecran de la ligne r, puis
; pour chaque pixel ses colonnes.
dr_seg0:
	lsl.w	#2,d0
	lea	dr_tyc,a0
	move.w	(a0,d0.w),d4		; ya
	move.w	2(a0,d0.w),d6		; yb
	cmp.w	d6,d4
	bge.s	.f
	lsl.w	#2,d1
	lea	dr_txc,a5
	add.w	d1,a5			; intervalles des colonnes du segment
	subq.w	#1,d7
.y:	move.w	d4,d3			; ligne d4
	muls	#ECH_LIGNE,d3
	move.l	ech_cible,a2
	add.l	d3,a2
	move.l	a5,a0
	move.l	a1,a6
	move.w	d7,d1
.p:	moveq	#0,d5
	move.b	(a6)+,d5
	move.w	(a0)+,d2		; xa
	move.w	(a0)+,d3		; xb
	sub.w	d2,d3
	ble.s	.v
	ifeq	ECH_BPP-2
	add.w	d2,d2
	move.w	(a3,d5.w*2),d5
	lea	(a2,d2.w),a4
	subq.w	#1,d3
.w2:	move.w	d5,(a4)+
	dbra	d3,.w2
	else
	lea	(a2,d2.w),a4
	subq.w	#1,d3
.w1:	move.b	d5,(a4)+
	dbra	d3,.w1
	endc
.v:	dbra	d1,.p
	addq.w	#1,d4
	cmp.w	d6,d4
	blt.s	.y
.f:	move.l	a1,a6			; (a6 : reconstitue par l'appelant)
	lea	-6(a1),a6
	rts

; Segment a 90 degres : d0 = r (colonnes d'ecran), d1 = c0 (lignes : un pixel par intervalle).
dr_seg90:
	lsl.w	#2,d0
	lea	dr_txc,a0
	move.w	(a0,d0.w),d2		; xa
	move.w	2(a0,d0.w),d3		; xb
	sub.w	d2,d3
	ble.s	.f
	move.w	d2,dr_xa
	move.w	d3,dr_nx
	lsl.w	#2,d1
	lea	dr_tyc,a5
	add.w	d1,a5
	subq.w	#1,d7
.p:	moveq	#0,d5
	move.b	(a1)+,d5
	ifeq	ECH_BPP-2
	move.w	(a3,d5.w*2),d5
	endc
	move.w	(a5)+,d4		; ya
	move.w	(a5)+,d6		; yb
	bsr	dr_rect
	dbra	d7,.p
.f:	rts

; rectangle [dr_xa, dr_xa + dr_nx[ x [d4, d6[ en couleur d5 (deja convertie en 16 bits)
dr_rect:
	cmp.w	d6,d4
	bge.s	.f
	move.w	d4,d0
	muls	#ECH_LIGNE,d0
	move.l	ech_cible,a2
	add.l	d0,a2
	move.w	dr_xa,d0
	ifeq	ECH_BPP-2
	add.w	d0,d0
	endc
	add.w	d0,a2
.y:	move.l	a2,a4
	move.w	dr_nx,d0
	subq.w	#1,d0
.w:
	ifeq	ECH_BPP-2
	move.w	d5,(a4)+
	else
	move.b	d5,(a4)+
	endc
	dbra	d0,.w
	lea	ECH_LIGNE(a2),a2
	addq.w	#1,d4
	cmp.w	d6,d4
	blt.s	.y
.f:	rts

; Segment a 90 degres en agrandissement, image qui deborde (_quart_agrandi_decoupe) : calculs
; dans le sens du trace (t = y, ou -y en recul : proche / loin) sur les tables non limitees.
dr_seg90d:
	move.w	d0,d2
	lsl.w	#2,d2
	lea	dr_txc,a0
	move.w	(a0,d2.w),d3		; xa
	move.w	2(a0,d2.w),d4		; xb
	sub.w	d3,d4
	ble	.f
	move.w	d3,dr_xa
	move.w	d4,dr_nx
	move.w	d1,dr_c0
	move.w	d7,dr_n
	move.l	a1,dr_px
	lea	ech_clip,a0
	move.w	2(a0),d2		; proche, loin = y0, y1 (ou -y1, -y0 en recul)
	move.w	6(a0),d3
	tst.w	dr_recul
	beq.s	.pl
	exg	d2,d3
	neg.w	d2
	neg.w	d3
.pl:	move.w	d2,dr_proche
	move.w	d3,dr_loin
	moveq	#0,d0			; st(0) et st(n)
	bsr	dr_st
	move.w	d0,dr_y0
	move.w	dr_n,d0
	bsr	dr_st
	move.w	d0,dr_stn
	move.w	dr_y0,d0
	cmp.w	dr_loin,d0
	bgt	.f
	move.w	dr_stn,d0
	cmp.w	dr_proche,d0
	blt	.f
	move.w	dr_c0,d0		; cl = (c0 x s + acc) & $ff
	mulu	ech_s,d0
	add.w	dr_acc,d0
	and.l	#$ff,d0
	move.l	d0,dr_cl
	moveq	#0,d6
	move.w	ech_s,d6		; (s)
	move.w	dr_n,dr_k		; k = n, pas de pixel coupe
	clr.w	dr_part
	move.w	dr_stn,d0
	cmp.w	dr_loin,d0
	ble.s	.k
	move.w	dr_loin,d0		; k, reste = ((loin + 1 - y0) x 256 - cl) / s
	addq.w	#1,d0
	sub.w	dr_y0,d0
	ext.l	d0
	lsl.l	#8,d0
	sub.l	dr_cl,d0
	divul.l	d6,d1:d0
	move.w	d0,dr_k
	tst.l	d1
	sne	d1
	and.w	#1,d1
	move.w	d1,dr_part
.k:	clr.w	dr_q			; q = ((proche - y0) x 256 - cl) / s si y0 < proche
	move.w	dr_y0,d0
	cmp.w	dr_proche,d0
	bge.s	.q
	move.w	dr_proche,d0
	sub.w	dr_y0,d0
	ext.l	d0
	lsl.l	#8,d0
	sub.l	dr_cl,d0
	divul.l	d6,d1:d0
	move.w	d0,dr_q
.q:	move.w	dr_k,d0			; pixels restants (octet signe)
	sub.w	dr_q,d0
	tst.b	d0
	beq.s	.coupe
	bmi.s	.coupe
	move.w	dr_c0,d1		; 1 a 127 : comme sans debordement
	move.w	dr_n,d7
	subq.w	#1,d7
	move.l	dr_px,a1
	lsl.w	#2,d1
	lea	dr_tyc,a5
	add.w	d1,a5
.p:	moveq	#0,d5
	move.b	(a1)+,d5
	ifeq	ECH_BPP-2
	move.w	(a3,d5.w*2),d5
	endc
	move.w	(a5)+,d4
	move.w	(a5)+,d6
	bsr	dr_rect
	dbra	d7,.p
	bra.s	.f
.coupe:	tst.w	dr_part			; sinon : seul le pixel coupe par le bord d'arrivee
	beq.s	.f
	move.w	dr_k,d0
	bsr	dr_st
	move.w	dr_loin,d1		; nb = ((loin + 1 - st(k)) & $ff) ou 256
	addq.w	#1,d1
	sub.w	d0,d1
	and.w	#$ff,d1
	bne.s	.nb
	move.w	#256,d1
.nb:	move.w	dr_y0,d4		; t0 = max(y0, proche)
	cmp.w	dr_proche,d4
	bge.s	.t0
	move.w	dr_proche,d4
.t0:	move.l	dr_px,a1		; valeur : pixel q
	add.w	dr_q,a1
	moveq	#0,d5
	move.b	(a1),d5
	ifeq	ECH_BPP-2
	move.w	(a3,d5.w*2),d5
	endc
	subq.w	#1,d1
.t:	move.w	d4,d0			; y = t, ou -t en recul ; dans l'ecran seulement
	tst.w	dr_recul
	beq.s	.t1
	neg.w	d0
.t1:	cmp.w	#200,d0
	bhs.s	.t2
	movem.l	d1/d4,-(sp)
	move.w	d0,d4
	move.w	d0,d6
	addq.w	#1,d6
	bsr	dr_rect
	movem.l	(sp)+,d1/d4
.t2:	addq.w	#1,d4
	dbra	d1,.t
.f:	rts

; d0.w = j -> d0.w = st(j) : debut du pixel c0 + j dans le sens du trace (j = n : fin du dernier)
dr_st:
	move.w	dr_c0,d1
	cmp.w	dr_n,d0
	bne.s	.j
	add.w	d0,d1			; st(n) : sur le pixel n - 1, l'autre borne
	subq.w	#1,d1
	lsl.w	#2,d1
	lea	dr_ty,a0
	tst.w	dr_recul
	bne.s	.rn
	move.w	2(a0,d1.w),d0		; b
	rts
.rn:	moveq	#1,d0			; 1 - a
	sub.w	(a0,d1.w),d0
	rts
.j:	add.w	d0,d1
	lsl.w	#2,d1
	lea	dr_ty,a0
	tst.w	dr_recul
	bne.s	.rj
	move.w	(a0,d1.w),d0		; a
	rts
.rj:	moveq	#1,d0			; 1 - b
	sub.w	2(a0,d1.w),d0
	rts

	section	data
; quart de tour : (etendue x : 0 haut / 1 bas, miroir ou recul, etendue y : 0 gauche / 1 droite,
; miroir ou recul) par drapeaux / $10
dr_qreduc:	dc.b	0,1,0,0, 1,1,1,1, 1,0,1,0, 0,0,0,1
dr_qagr:	dc.b	1,1,0,0, 0,1,0,1, 1,0,1,0, 0,0,1,1

	section	bss
dr_tx:		ds.w	2*512		; (512 indices : images de plus de 256 pixels, comme le pont du
dr_ty:		ds.w	2*512		;  porte-avions a l'appontage, SCRAMBLE.VGA bloc 8 : 296 et 320)
dr_txc:		ds.w	2*512
dr_tyc:		ds.w	2*512
dr_cl:		ds.l	1
dr_px:		ds.l	1
dr_f:		ds.w	1
dr_W:		ds.w	1
dr_H:		ds.w	1
dr_tr:		ds.w	1
dr_quart:	ds.w	1
dr_e2:		ds.w	1
dr_acc:		ds.w	1
dr_recul:	ds.w	1
dr_bx0:		ds.w	1
dr_bx1:		ds.w	1
dr_xa:		ds.w	1
dr_nx:		ds.w	1
dr_c0:		ds.w	1
dr_n:		ds.w	1
dr_proche:	ds.w	1
dr_loin:	ds.w	1
dr_y0:		ds.w	1
dr_stn:		ds.w	1
dr_k:		ds.w	1
dr_q:		ds.w	1
dr_part:	ds.w	1
	section	text
