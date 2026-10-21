; echelle_dec.i - agrandissement tourne, traces decoupes (image qui deborde du rectangle), au
; pixel pres (inclus par echelle_agr.i). Specification : tools-py/wc/agrandi_decoupe.py (une
; classe par trace : tete, routine, phases ; noms des variables de l'original : c559 / c558
; pixels d'ecran restants du pixel courant, c56f / c571 place restante en x / y, dra bords
; franchis 1 gauche 2 haut 4 droite 8 bas, x565 / y567 pas sautes a l'entree).
; Entree (agr_segment) : d0 = decalage en y, d1 = decalage en x (signes par la famille), d3 =
; f4a6, d4 = f4a7, a6 = segment. Phases en registres : d1 = bl, d2 = bh, d3 = dl, d4 = ch,
; d5 = dh, d6 = ah, d7 = cl, a0 = ech_clip, a1 = pixel, a2 = (Xd, Yd), a3 = palette, a5 = X,
; a6 = couleur. Retour dans la routine non decoupee (routine + 4) quand plus aucun bord n'est
; a craindre.

	section	text

; d0.w = d (> 0), d1.w = fA, d2.w = pas A, d3.w = fB, d4.w = pas B : saut d'entree de k =
; plafond((d x 256 - fA) / pas A) pas -> d1 = fA', d2 = avance A, d3 = fB', d4 = avance B
; ((k x pas + f) : fraction, puis >> 8 sur 16 bits). Modifie d0.
dc_saut:
	and.l	#$ffff,d0
	lsl.l	#8,d0
	and.l	#$ff,d1
	sub.l	d1,d0
	and.l	#$ffff,d2
	add.l	d2,d0
	subq.l	#1,d0
	divu.l	d2,d0			; k
	mulu.l	d0,d2
	add.l	d1,d2
	moveq	#0,d1
	move.b	d2,d1
	lsr.l	#8,d2
	and.l	#$ffff,d2
	and.l	#$ffff,d4
	mulu.l	d0,d4
	and.l	#$ff,d3
	add.l	d3,d4
	moveq	#0,d3
	move.b	d4,d3
	lsr.l	#8,d4
	and.l	#$ffff,d4
	rts

; Pixels de l'image sautes apres une entree : d0.w = pas sautes (cpt), d1.w = fraction de
; depart, d2.w = f55 (octet), d3.w = P (Sp ou Cp) -> d0.l = q (pixels sautes), d2 = f55',
; d1 = compteur du pixel courant. Modifie d4, d5.
dc_sautpx:
	and.l	#$ffff,d0
	move.l	d0,d4			; cpt
	lsl.l	#8,d0
	and.l	#$ff,d1
	add.l	d1,d0
	and.l	#$ff,d2
	sub.l	d2,d0
	and.l	#$ffff,d3
	divs.l	d3,d0			; q = (cpt x 256 + fraction - f55) / P
	move.l	d0,d1
	mulu.l	d3,d1			; t = q x P
	moveq	#0,d5
	move.b	d1,d5
	add.w	d2,d5			; v = f55 + (t & $ff)
	move.b	d5,d2
	lsr.w	#8,d5
	lsl.l	#8,d5
	add.l	d5,d1			; t += retenue << 8
	moveq	#0,d5
	move.b	d3,d5
	add.w	d2,d5			; v = f55 + (P & $ff)
	move.b	d5,d2
	lsr.w	#8,d5			; retenue
	move.w	d3,-(sp)
	lsr.w	#8,d3
	add.w	d3,d5			; chv = P >> 8 + retenue
	move.w	(sp)+,d3
	lsr.l	#8,d1
	add.w	d5,d1
	sub.w	d4,d1			; (t >> 8) + chv - cpt
	and.w	#$ff,d1
	and.w	#$ff,d2
	rts

; pixel suivant (segments : chv <> 0) : Z = 1 a la fin du segment ; sinon -chv -> mot haut de d7
dc_suivs:
	addq.l	#1,a1
	move.w	ea_Sp,d0
	add.b	d0,ea_f55f
	scs	d0
	neg.b	d0
	add.b	ea_Sp,d0			; (octet haut du mot ea_Sp)
	subq.w	#1,ea_n
	ble.s	.fin
	tst.b	d0
	beq.s	dc_suivs
	ext.w	d0			; -chv dans le mot haut de d7
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	moveq	#1,d0
	rts
.fin:	moveq	#0,d0
	rts

; pixel suivant (colonnes : chv > 0, signe) : Z = 1 a la fin ; sinon -chv -> mot haut de d7
dc_suivc:
	addq.l	#1,a1
	move.w	ea_Cp,d0
	add.b	d0,ea_f55e
	scs	d0
	neg.b	d0
	add.b	ea_Cp,d0			; (octet haut du mot ea_Cp)
	subq.w	#1,ea_n
	ble.s	.fin
	tst.b	d0
	ble.s	dc_suivc
	ext.w	d0			; -chv dans le mot haut de d7
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	moveq	#1,d0
	rts
.fin:	moveq	#0,d0
	rts

; pixel suivant, en ligne dans les phases (un appel lointain sort la boucle du cache
; d'instructions de 256 octets : deux defauts de cache par pixel) : \1 = Sp / Cp, \2 = f55f / f55e,
; \3 : 0 segments (chv <> 0), 1 colonnes (chv > 0, signe) ; fin du segment : rts ; sinon -chv dans
; le mot haut de d7.
DC_SUIV	macro
.s\@:	addq.l	#1,a1
	move.w	\1,d0
	add.b	d0,\2
	scs	d0
	neg.b	d0
	add.b	\1,d0			; (octet haut du mot)
	subq.w	#1,ea_n
	bgt.s	.n\@
	rts
.n\@:	tst.b	d0
	ifeq	\3
	beq.s	.s\@
	else
	ble.s	.s\@
	endc
	ext.w	d0
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	endm

; couleur du pixel courant -> a6
DC_COUL	macro
	moveq	#0,d0
	move.b	(a1),d0
	move.w	(a3,d0.w*2),a6
	endm

; colonne vers le haut depuis (a2) : \1 = registre du nombre (octet : 1 a 128 pixels, sinon 1,
; comme dec / jg de l'original). Modifie d0, a4.
DC_COLONNE	macro
	move.l	a2,a4
	moveq	#0,d0
	move.b	\1,d0
	beq.s	.u\@
	cmp.w	#128,d0
	bls.s	.n\@
.u\@:	moveq	#1,d0
.n\@:	subq.w	#1,d0
.w\@:	move.w	a6,(a4)
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.w\@
	endm

; d0.w pixels (0 ou negatif : aucun) a droite depuis (a4). Modifie d0, a4.
DC_LIGNE	macro
	subq.w	#1,d0
	bmi.s	.f\@
.w\@:	move.w	a6,(a4)+
	dbra	d0,.w\@
.f\@:
	endm

; registres des phases : (Xd, Yd) = (dc_X, dc_Y) -> a2, X -> a5, clip -> a0, palette, pixel ;
; compteurs dans les mots hauts de d5 (-c56f), d6 (-c571), d7 (-c559 ou -c558, signe) : d5, d6,
; d7 n'y sont utilises qu'en octets (dh, ah, cl). Decompte : add.l #$10000 ; encore > 0 : bmi.
dc_registres_s:
	lea	ech_vars,a5		; (base des variables : rappel possible apres a5 = X)
	move.b	ea_c559-ech_vars(a5),d0
	bra.s	dc_registres
dc_registres_c:
	lea	ech_vars,a5
	move.b	ea_c558-ech_vars(a5),d0
dc_registres:
	ext.w	d0
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	swap	d5
	move.w	dc_c56f-ech_vars(a5),d5
	neg.w	d5
	swap	d5
	swap	d6
	move.w	dc_c571-ech_vars(a5),d6
	neg.w	d6
	swap	d6
	move.w	dc_Y-ech_vars(a5),d0
	muls	#ECH_LIGNE,d0
	move.l	ech_cible-ech_vars(a5),a2
	add.l	d0,a2
	move.w	dc_X-ech_vars(a5),d0
	move.w	d0,a5
	ext.l	d0
	add.l	d0,a2
	add.l	d0,a2
	move.l	ech_palette,a3
	move.l	dc_px,a1
	lea	ech_clip,a0
	rts

dc_ret:	rts

; ---------------------------------------------------------------------------------------------
; Famille 41 (x et y avancent) : tete 0x4424 ; segments 0x4514, colonnes 0x4877.

; tete commune : X = ea_x + dx, Y = ea_y + dy ; entree par le haut (saut le long de la ligne,
; y567 (segments) ou x565 (colonnes) += avance). Sortie : Z = 1 si rien a tracer.
dc_tete41:
	lea	6(a6),a1
	move.l	a1,dc_px-ech_vars(a5)
	move.w	(a6),ea_n-ech_vars(a5)
	move.w	ea_y-ech_vars(a5),d6
	add.w	d0,d6
	move.w	d6,dc_Y-ech_vars(a5)
	move.w	d6,dc_Y0-ech_vars(a5)
	move.w	ea_x-ech_vars(a5),d5
	add.w	d1,d5
	move.w	d5,dc_X-ech_vars(a5)
	move.w	d5,dc_X0-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	move.w	d4,dc_f4a7-ech_vars(a5)
	move.b	d3,ea_f55e-ech_vars(a5)		; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)		; f55f = f4a7 + Sp & $ff
	clr.w	dc_y567-ech_vars(a5)
	clr.w	dc_x565-ech_vars(a5)
	clr.w	dc_dra-ech_vars(a5)
	lea	ech_clip-ech_vars(a5),a0
	cmp.w	4(a0),d5
	bgt.s	.rien			; X > x1
	move.w	2(a0),d0
	sub.w	d6,d0			; y0 - Y
	ble.s	.ok
	move.w	dc_f4a7-ech_vars(a5),d1		; haut : y (f4a7, bh), puis x (f4a6, bl)
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_f4a6-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a7-ech_vars(a5)
	add.w	d2,dc_y567-ech_vars(a5)
	add.w	d2,dc_Y-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	add.w	d4,dc_X-ech_vars(a5)
	add.w	d4,dc_x565-ech_vars(a5)
	or.w	#2,dc_dra-ech_vars(a5)
.ok:	moveq	#1,d0			; Z = 0
	rts
.rien:	moveq	#0,d0
	rts

; --- segments (Seg41D.r4514) ---
dec_s41:
	bsr	dc_tete41
	beq	dc_ret
	moveq	#0,d7			; larg = xs (+ retenues de dl pendant ys pas) + 1
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.l1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.l:	add.b	d1,d3
	bcc.s	.l2
	addq.w	#1,d7
.l2:	add.b	d2,d5
	bcc.s	.l3
	subq.b	#1,d0
	bgt.s	.l
	bra.s	.l1
.l3:	tst.b	d0
	bgt.s	.l
.l1:	addq.w	#1,d7
	move.w	d7,dc_larg-ech_vars(a5)
	move.w	dc_X-ech_vars(a5),d0			; X + larg < x0 : entree par la gauche
	add.w	d7,d0
	sub.w	(a0),d0
	bge.s	.g
	neg.w	d0
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	dc_f4a7-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a6-ech_vars(a5)
	add.w	d2,dc_X-ech_vars(a5)
	move.w	d3,dc_f4a7-ech_vars(a5)
	add.w	d4,dc_Y-ech_vars(a5)
	add.w	d4,dc_y567-ech_vars(a5)
	or.w	#1,dc_dra-ech_vars(a5)
.g:	move.w	4(a0),d0		; c56f = x1 + 1 - X
	addq.w	#1,d0
	sub.w	dc_X-ech_vars(a5),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8) + larg
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_X0-ech_vars(a5),d0
	add.w	dc_larg-ech_vars(a5),d0
	cmp.w	(a0),d0
	blt	dc_ret
	cmp.w	4(a0),d0
	ble.s	.fx
	or.w	#4,dc_dra-ech_vars(a5)
.fx:	move.w	6(a0),d0		; c571 = y1 + 1 - Y
	addq.w	#1,d0
	sub.w	dc_Y-ech_vars(a5),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 + ((n x Sp + f55f) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	2(a0),d0
	blt	dc_ret
	cmp.w	6(a0),d0
	ble.s	.fy
	or.w	#8,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#3,d0
	beq.s	.c1
	tst.w	dc_y567-ech_vars(a5)
	beq.s	.c1
	move.w	dc_y567-ech_vars(a5),d0		; pixels de l'image sautes par l'entree
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55f-ech_vars(a5),d2
	move.w	ea_Sp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55f-ech_vars(a5)
	move.b	d1,ea_c559-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d0,ea_f55f-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c559-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = xs ; ys pas
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.i1
.i:	add.b	d1,d5
	bcc.s	.ia
	addq.b	#1,d7
.ia:	add.b	d2,d6
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	bsr	dc_registres_s
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	swap	d5			; c56f -= cl (mot haut de d5 : -c56f)
	add.w	d0,d5
	swap	d5
	tst.l	d5
	bpl	.p3t
	; phase 1 : segments coupes par le bord gauche
	tst.l	d7
	bmi	.p1px
	bra	.p1n
.p1px:	DC_COUL
.p1r:	move.w	(a0),d0
	sub.w	a5,d0			; x0 - X
	ble	.p1s2
	lea	(a2,d0.w*2),a4
	sub.w	d7,d0
	neg.w	d0			; cl - (x0 - X) pixels depuis x0
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p1a:	add.b	d1,d3
	bcc	.p1a1
	subq.b	#1,d7
	addq.l	#2,a2
	addq.w	#1,a5
.p1a1:	add.b	d2,d4
	bcc	.p1a
.p1b:	add.b	d1,d5
	bcc	.p1b1
	add.l	#$10000,d5
	addq.b	#1,d7
.p1b1:	add.b	d2,d6
	bcc	.p1b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bmi	.p1c
	add.l	#$10000,d7
	bra	.p3t
.p1c:	add.l	#$10000,d7
	bmi	.p1r
.p1n:	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p1s2:	move.w	dc_dra,d0		; plus de bord gauche : sans bord droit ni bas, trace simple
	and.w	#$c,d0
	beq	agr_s41+4
	; phase 2 : segments entiers
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p2px:	DC_COUL
.p2r:	move.l	a2,a4
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p2a:	add.b	d1,d3
	bcc	.p2a1
	subq.b	#1,d7
	addq.l	#2,a2
	addq.w	#1,a5
.p2a1:	add.b	d2,d4
	bcc	.p2a
.p2b:	add.b	d1,d5
	bcc	.p2b1
	add.l	#$10000,d5
	addq.b	#1,d7
.p2b1:	add.b	d2,d6
	bcc	.p2b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bmi	.p2c
	add.l	#$10000,d7
	bra	.p3t
.p2c:	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p2px
	; phase 3 : segments coupes par le bord droit
.p3t:	tst.l	d7
	bmi	.p3px
	DC_SUIV	ea_Sp,ea_f55f,0
.p3px:	DC_COUL
.p3r:	move.w	a5,d0			; depassement : X + cl - x1 - 1
	add.w	d7,d0
	sub.w	4(a0),d0
	subq.w	#1,d0
	ble	.p3k
	neg.w	d0
	add.w	d7,d0
	bra	.p3k2
.p3k:	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
.p3k2:	move.l	a2,a4
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p3a:	add.b	d1,d3
	bcc	.p3a1
	subq.b	#1,d7
	addq.l	#2,a2
	addq.w	#1,a5
	cmp.w	4(a0),a5
	bgt	dc_ret			; X > x1
.p3a1:	add.b	d2,d4
	bcc	.p3a
.p3b:	add.b	d1,d5
	bcc	.p3b1
	addq.b	#1,d7
.p3b1:	add.b	d2,d6
	bcc	.p3b
	add.l	#$10000,d6
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p3px

; --- colonnes (Col41D.r4877) ---
dec_c41:
	bsr	dc_tete41
	beq	dc_ret
	moveq	#0,d7			; haut = ys (+ emprunts de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	sub.b	d2,d5
	bcc.s	.h2
	addq.w	#1,d7
.h2:	sub.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d7
	move.w	d7,dc_haut-ech_vars(a5)
	move.w	dc_X-ech_vars(a5),d0			; X < x0 : entree par la gauche
	sub.w	(a0),d0
	bge.s	.g
	neg.w	d0
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	dc_f4a7-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a6-ech_vars(a5)
	add.w	d2,dc_X-ech_vars(a5)
	add.w	d2,dc_x565-ech_vars(a5)
	move.w	d3,dc_f4a7-ech_vars(a5)
	add.w	d4,dc_Y-ech_vars(a5)
	or.w	#1,dc_dra-ech_vars(a5)
.g:	move.w	4(a0),d0
	addq.w	#1,d0
	sub.w	dc_X-ech_vars(a5),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_X0-ech_vars(a5),d0
	cmp.w	(a0),d0
	blt	dc_ret
	cmp.w	4(a0),d0
	ble.s	.fx
	or.w	#4,dc_dra-ech_vars(a5)
.fx:	move.w	6(a0),d0
	addq.w	#1,d0
	sub.w	dc_Y-ech_vars(a5),d0
	move.w	d0,dc_c571-ech_vars(a5)
	ble.s	.fy0
	moveq	#0,d0			; fin en y
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	2(a0),d0
	blt	dc_ret
	cmp.w	6(a0),d0
	blt.s	.fy
	or.w	#8,dc_dra-ech_vars(a5)
	bra.s	.fy
.fy0:	add.w	dc_haut-ech_vars(a5),d0		; c571 + haut <= 0 : rien
	ble	dc_ret
	or.w	#8,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#3,d0
	beq.s	.c1
	move.w	dc_x565-ech_vars(a5),d0		; colonnes sautees par l'entree
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55e-ech_vars(a5),d2
	move.w	ea_Cp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55e-ech_vars(a5)
	move.b	d1,ea_c558-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Cp-ech_vars(a5),d0
	add.b	d0,ea_f55e-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c558-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = ys ; xs pas
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.i1
.i:	sub.b	d2,d6
	bcc.s	.ia
	addq.b	#1,d7
.ia:	sub.b	d1,d5
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	bsr	dc_registres_c
	move.w	dc_Y,d0			; bp = Y
	cmp.w	6(a0),d0
	blt	.p_
	beq	.p3e			; bp = y1 : phase 3
	sub.w	6(a0),d0		; bp > y1 : cl - (bp - y1) pixels, depuis y1
	neg.w	d0
	add.w	d7,d0
	ble	dc_ret
	move.b	d0,d7
	move.w	6(a0),dc_Y
	bsr	dc_registres_c
	bra	.p3e
.p_:	sub.w	d7,d0			; bp = Y - (cl - 1)
	addq.w	#1,d0
	move.w	d0,dc_bp
	cmp.w	2(a0),d0
	bge	.p2e
	; phase 1 : colonnes qui traversent le bord haut
	tst.l	d7
	bmi	.p1px
	DC_SUIV	ea_Cp,ea_f55e,1
.p1px:	DC_COUL
.p1r:	move.w	dc_bp,d0
	cmp.w	2(a0),d0
	bge	.p2e
	sub.w	2(a0),d0		; cl + (bp - y0) pixels
	add.w	d7,d0
	move.b	d0,dc_k
	DC_COLONNE	dc_k
	addq.l	#2,a2
	addq.w	#1,a5
.p1a:	add.b	d2,d4
	bcc	.p1a1
	addq.b	#1,d7
	lea	ECH_LIGNE(a2),a2
	add.l	#$10000,d6
.p1a1:	add.b	d1,d3
	bcc	.p1a
.p1b:	add.b	d2,d6
	bcc	.p1b1
	addq.w	#1,dc_bp
	subq.b	#1,d7
.p1b1:	add.b	d1,d5
	bcc	.p1b
	add.l	#$10000,d5
	bpl	dc_ret
	cmp.w	4(a0),a5
	bgt	dc_ret
	add.l	#$10000,d7
	bmi	.p1r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p1px
	; phase 2 : colonnes entieres
.p2e:	move.w	dc_dra,d0
	and.w	#$c,d0
	beq	agr_c41+4
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Cp,ea_f55e,1
.p2px:	DC_COUL
.p2r:	DC_COLONNE	d7
	addq.l	#2,a2
.p2a:	add.b	d2,d4
	bcc	.p2a1
	add.l	#$10000,d6
	bpl	.p2a1
	addq.b	#1,d7
	lea	ECH_LIGNE(a2),a2
.p2a1:	add.b	d1,d3
	bcc	.p2a
.p2b:	add.b	d2,d6
	bcc	.p2b1
	subq.b	#1,d7
.p2b1:	add.b	d1,d5
	bcc	.p2b
	addq.w	#1,a5
	add.l	#$10000,d5
	bpl	.p2x
	tst.l	d6
	bpl	.p2x
	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p2px
.p2x:	move.w	dc_dra,d0		; fin de la place : phase 3 si bord bas
	and.w	#8,d0
	beq	dc_ret
	add.l	#$10000,d7
	; phase 3 : colonnes coupees par le bas
.p3e:	cmp.w	4(a0),a5
	bgt	dc_ret
	move.w	a5,dc_bp
	tst.l	d7
	bmi	.p3px
	DC_SUIV	ea_Cp,ea_f55e,1
.p3px:	DC_COUL
.p3r:	DC_COLONNE	d7
	addq.l	#2,a2
	addq.w	#1,dc_bp
	move.w	dc_bp,d0
	cmp.w	4(a0),d0
	bgt	dc_ret
.p3b:	add.b	d2,d6
	bcc	.p3nc
	subq.b	#1,d7
	ble	dc_ret
	bra	.p3c
.p3nc:	tst.b	d7
	ble	dc_ret
.p3c:	add.b	d1,d5
	bcc	.p3b
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p3px

; ---------------------------------------------------------------------------------------------
; Famille 42 (x et y reculent) : tete 0x4c0e (entree par la droite) ; segments 0x4cfa, colonnes
; 0x5038.

dc_tete42:
	lea	6(a6),a1
	move.l	a1,dc_px-ech_vars(a5)
	move.w	(a6),ea_n-ech_vars(a5)
	move.w	ea_y-ech_vars(a5),d6
	sub.w	d0,d6
	move.w	d6,dc_Y-ech_vars(a5)
	move.w	d6,dc_Y0-ech_vars(a5)
	move.w	ea_x-ech_vars(a5),d5
	sub.w	d1,d5
	move.w	d5,dc_X-ech_vars(a5)
	move.w	d5,dc_X0-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	move.w	d4,dc_f4a7-ech_vars(a5)
	move.b	d3,ea_f55e-ech_vars(a5)
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)
	clr.w	dc_y567-ech_vars(a5)
	clr.w	dc_x565-ech_vars(a5)
	clr.w	dc_dra-ech_vars(a5)
	lea	ech_clip-ech_vars(a5),a0
	cmp.w	(a0),d5
	blt.s	.rien			; X < x0
	move.w	d5,d0
	sub.w	4(a0),d0		; X - x1 > 0 : entree par la droite
	ble.s	.ok
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	dc_f4a7-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a6-ech_vars(a5)
	sub.w	d2,dc_X-ech_vars(a5)
	add.w	d2,dc_x565-ech_vars(a5)
	move.w	d3,dc_f4a7-ech_vars(a5)
	sub.w	d4,dc_Y-ech_vars(a5)
	add.w	d4,dc_y567-ech_vars(a5)
	or.w	#4,dc_dra-ech_vars(a5)
.ok:	moveq	#1,d0
	rts
.rien:	moveq	#0,d0
	rts

; --- segments (Seg42D) ---
dec_s42:
	bsr	dc_tete42
	beq	dc_ret
	moveq	#0,d7			; larg = xs (+ emprunts de dl pendant ys pas) + 1
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.l1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.l:	sub.b	d1,d3
	bcc.s	.l2
	addq.w	#1,d7
.l2:	sub.b	d2,d5
	bcc.s	.l3
	subq.b	#1,d0
	bgt.s	.l
	bra.s	.l1
.l3:	tst.b	d0
	bgt.s	.l
.l1:	addq.w	#1,d7
	move.w	d7,dc_larg-ech_vars(a5)
	move.w	dc_Y-ech_vars(a5),d0			; Y > y1 : entree par le bas
	sub.w	6(a0),d0
	ble.s	.b
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_f4a6-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a7-ech_vars(a5)
	add.w	d2,dc_y567-ech_vars(a5)
	sub.w	d2,dc_Y-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	sub.w	d4,dc_X-ech_vars(a5)
	or.w	#8,dc_dra-ech_vars(a5)
.b:	move.w	dc_X-ech_vars(a5),d0			; a = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble.s	.a0
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	neg.w	d0
	add.w	dc_X0-ech_vars(a5),d0
	cmp.w	4(a0),d0
	bgt	dc_ret
	cmp.w	(a0),d0
	bge.s	.fx
	or.w	#1,dc_dra-ech_vars(a5)
	bra.s	.fx
.a0:	add.w	dc_larg-ech_vars(a5),d0		; a + larg <= 0 : rien
	ble	dc_ret
	or.w	#1,dc_dra-ech_vars(a5)
.fx:	move.w	dc_Y-ech_vars(a5),d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - ((n x Sp + f55f) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	neg.w	d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	6(a0),d0
	bgt	dc_ret
	cmp.w	2(a0),d0
	bge.s	.fy
	or.w	#2,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#$c,d0
	beq.s	.c1
	tst.w	dc_y567-ech_vars(a5)
	beq.s	.c1
	move.w	dc_y567-ech_vars(a5),d0
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55f-ech_vars(a5),d2
	move.w	ea_Sp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55f-ech_vars(a5)
	move.b	d1,ea_c559-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d0,ea_f55f-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c559-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = xs ; ys pas (-)
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.i1
.i:	sub.b	d1,d5
	bcc.s	.ia
	addq.b	#1,d7
.ia:	sub.b	d2,d6
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	bsr	dc_registres_s
	move.w	dc_dra,d0
	and.w	#1,d0
	beq	.p1e
	move.w	dc_X,d0			; X <= x0 : on part de x0, ch:cl -= x0 - X (sur 16 bits)
	sub.w	(a0),d0
	bgt	.p1e
	neg.w	d0
	lea	(a2,d0.w*2),a2
	move.b	d4,-(sp)
	move.w	(sp)+,d1		; (d1 = ch:cl)
	move.b	d7,d1
	sub.w	d0,d1
	move.b	d1,d7
	lsr.w	#8,d1
	move.b	d1,d4
	move.b	ea_bl,d1
	bra	.p3
	; phase 1 : segments coupes par le bord droit (x recule)
.p1e:	tst.l	d7
	bmi	.p1px
	DC_SUIV	ea_Sp,ea_f55f,0
.p1px:	DC_COUL
.p1r:	move.w	4(a0),d0		; dxv = x1 + 1 - X
	addq.w	#1,d0
	sub.w	a5,d0
	cmp.w	d0,d7
	ble	.p1s2			; cl <= dxv
	move.l	a2,a4
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p1a:	add.b	d1,d3
	bcc	.p1a1
	addq.b	#1,d7
	subq.w	#1,a5
	subq.l	#2,a2
	add.l	#$10000,d5
.p1a1:	add.b	d2,d4
	bcc	.p1a
.p1b:	add.b	d1,d5
	bcc	.p1b1
	subq.b	#1,d7
.p1b1:	add.b	d2,d6
	bcc	.p1b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bpl	.p3d
	add.l	#$10000,d7
	bmi	.p1r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p1s2:	move.w	dc_dra,d0		; plus de bord droit : sans bord gauche ni haut, trace simple
	and.w	#3,d0
	beq	agr_s42+4
	; phase 2 : segments entiers
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p2px:	DC_COUL
.p2r:	move.l	a2,a4
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p2a:	add.b	d1,d3
	bcc	.p2a1
	add.l	#$10000,d5
	bpl	.p2a1
	addq.b	#1,d7
	subq.l	#2,a2
.p2a1:	add.b	d2,d4
	bcc	.p2a
.p2b:	add.b	d1,d5
	bcc	.p2nc
	subq.b	#1,d7
	ble	dc_ret
	bra	.p2b1
.p2nc:	tst.b	d7
	ble	dc_ret
.p2b1:	add.b	d2,d6
	bcc	.p2b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bpl	.p3d
	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p2px
	; phase 3 : segments coupes par le bord gauche
.p3d:	add.l	#$10000,d7
	bmi	.p3
	DC_SUIV	ea_Sp,ea_f55f,0
.p3:	tst.b	d7
	ble	dc_ret
	DC_COUL
.p3r:	move.l	a2,a4
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p3b:	add.b	d1,d5
	bcc	.p3nc
	subq.b	#1,d7
	ble	dc_ret
	bra	.p3b1
.p3nc:	tst.b	d7
	ble	dc_ret
.p3b1:	add.b	d2,d6
	bcc	.p3b
	add.l	#$10000,d6
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p3

; --- colonnes (Col42D) ---
dec_c42:
	bsr	dc_tete42
	beq	dc_ret
	moveq	#0,d7			; haut = ys (+ retenues de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	add.b	d2,d5
	bcc.s	.h2
	addq.w	#1,d7
.h2:	add.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d7
	move.w	d7,dc_haut-ech_vars(a5)
	move.w	dc_Y-ech_vars(a5),d0			; colonne entierement sous le bas : Y - y1 - haut > 0
	sub.w	6(a0),d0
	ble.s	.b
	sub.w	d7,d0
	ble.s	.b
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_f4a6-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a7-ech_vars(a5)
	sub.w	d2,dc_Y-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	sub.w	d4,dc_X-ech_vars(a5)
	add.w	d4,dc_x565-ech_vars(a5)
	or.w	#8,dc_dra-ech_vars(a5)
.b:	move.w	dc_X-ech_vars(a5),d0			; c56f = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	neg.w	d0
	add.w	dc_X0-ech_vars(a5),d0
	cmp.w	4(a0),d0
	bgt	dc_ret
	cmp.w	(a0),d0
	bge.s	.fx
	or.w	#1,dc_dra-ech_vars(a5)
.fx:	move.w	dc_Y-ech_vars(a5),d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - (((n x Sp + f55f) >> 8) + haut)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_haut-ech_vars(a5),d0
	neg.w	d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	6(a0),d0
	bgt	dc_ret
	cmp.w	2(a0),d0
	bge.s	.fy
	or.w	#2,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#$c,d0
	beq.s	.c1
	move.w	dc_x565-ech_vars(a5),d0
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55e-ech_vars(a5),d2
	move.w	ea_Cp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55e-ech_vars(a5)
	move.b	d1,ea_c558-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Cp-ech_vars(a5),d0
	add.b	d0,ea_f55e-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c558-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = ys ; xs pas
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.i1
.i:	add.b	d2,d6
	bcc.s	.ia
	addq.b	#1,d7
.ia:	add.b	d1,d5
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	move.w	dc_Y-ech_vars(a5),dc_bp-ech_vars(a5)		; (Ycur)
	move.w	dc_dra-ech_vars(a5),d0
	and.w	#2,d0
	beq.s	.n2
	moveq	#0,d0			; bord haut : c571 -= cl + 1
	move.b	d7,d0
	addq.w	#1,d0
	sub.w	d0,dc_c571-ech_vars(a5)
	bge.s	.n2
	bsr	dc_registres_c
	bra	.p3e
.n2:	move.w	dc_Y,d0
	cmp.w	6(a0),d0
	bgt.s	.n3
	bsr	dc_registres_c
	bra	.p2e
.n3:	move.w	6(a0),dc_Y		; Yd = y1
	bsr	dc_registres_c
	; phase 1 : colonnes coupees par le bas
	tst.l	d7
	bmi	.p1px
	DC_SUIV	ea_Cp,ea_f55e,1
.p1px:	DC_COUL
.p1r:	move.w	dc_bp,d0
	cmp.w	6(a0),d0
	ble	.p2e			; bp <= y1
	sub.w	6(a0),d0		; cl - (bp - y1) pixels
	neg.w	d0
	add.w	d7,d0
	ble	.p1v
	move.b	d0,dc_k
	DC_COLONNE	dc_k
.p1v:	subq.l	#2,a2
.p1a:	add.b	d2,d4
	bcc	.p1a1
	subq.b	#1,d7
	add.l	#$10000,d6
	subq.w	#1,dc_bp
	move.w	dc_bp,d0
	cmp.w	6(a0),d0
	bge	.p1a1
	lea	-ECH_LIGNE(a2),a2
.p1a1:	add.b	d1,d3
	bcc	.p1a
.p1b:	add.b	d2,d6
	bcc	.p1b1
	addq.b	#1,d7
.p1b1:	add.b	d1,d5
	bcc	.p1b
	add.l	#$10000,d5
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p1r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p1px
	; phase 2 : colonnes entieres
.p2e:	move.w	dc_dra,d0
	and.w	#3,d0
	beq	agr_c42+4
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Cp,ea_f55e,1
.p2px:	DC_COUL
.p2r:	DC_COLONNE	d7
	subq.l	#2,a2
.p2a:	add.b	d2,d4
	bcc	.p2a1
	add.l	#$10000,d6
	subq.b	#1,d7
	lea	-ECH_LIGNE(a2),a2
	subq.w	#1,dc_bp
.p2a1:	add.b	d1,d3
	bcc	.p2a
.p2b:	add.b	d2,d6
	bcc	.p2b1
	addq.b	#1,d7
.p2b1:	add.b	d1,d5
	bcc	.p2b
	add.l	#$10000,d5
	bpl	dc_ret
	tst.l	d6
	bmi	.p2c
	move.w	dc_dra,d0
	and.w	#2,d0
	beq	dc_ret
	add.l	#$10000,d7
	bra	.p3e
.p2c:	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p2px
	; phase 3 : colonnes coupees par le haut
.p3e:	tst.l	d7
	bmi	.p3px
	DC_SUIV	ea_Cp,ea_f55e,1
.p3px:	DC_COUL
.p3r:	moveq	#0,d0			; min(cl (1 a 128, sinon 1), bp - y0 + 1) pixels
	move.b	d7,d0
	beq	.p3u
	cmp.w	#128,d0
	bls	.p3n
.p3u:	moveq	#1,d0
.p3n:	move.w	dc_bp,a4		; limite : bp - y0 + 1
	sub.w	2(a0),a4
	addq.w	#1,a4
	cmp.w	a4,d0
	ble	.p3m
	move.w	a4,d0
.p3m:	move.l	a2,a4
	subq.w	#1,d0
	bmi	.p3v
.p3w:	move.w	a6,(a4)
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.p3w
.p3v:	subq.l	#2,a2
	add.l	#$10000,d5
	bpl	dc_ret
.p3a:	add.b	d2,d4
	bcc	.p3a1
	subq.b	#1,d7
	lea	-ECH_LIGNE(a2),a2
	subq.w	#1,dc_bp
	move.w	dc_bp,d0
	cmp.w	2(a0),d0
	blt	dc_ret
.p3a1:	add.b	d1,d3
	bcc	.p3a
.p3b:	add.b	d2,d6
	bcc	.p3b1
	addq.b	#1,d7
.p3b1:	add.b	d1,d5
	bcc	.p3b
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p3px

; ---------------------------------------------------------------------------------------------
; Famille 5c (x recule, y avance) : tete 0x61f0 (entree par le haut) ; segments 0x62e1,
; colonnes 0x65d2.

dc_tete5c:
	lea	6(a6),a1
	move.l	a1,dc_px-ech_vars(a5)
	move.w	(a6),ea_n-ech_vars(a5)
	move.w	ea_y-ech_vars(a5),d6
	add.w	d0,d6
	move.w	d6,dc_Y-ech_vars(a5)
	move.w	d6,dc_Y0-ech_vars(a5)
	move.w	ea_x-ech_vars(a5),d5
	sub.w	d1,d5
	move.w	d5,dc_X-ech_vars(a5)
	move.w	d5,dc_X0-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	move.w	d4,dc_f4a7-ech_vars(a5)
	move.b	d3,ea_f55e-ech_vars(a5)
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)
	clr.w	dc_y567-ech_vars(a5)
	clr.w	dc_x565-ech_vars(a5)
	clr.w	dc_dra-ech_vars(a5)
	lea	ech_clip-ech_vars(a5),a0
	cmp.w	(a0),d5
	blt.s	.rien			; X < x0
	move.w	2(a0),d0
	sub.w	d6,d0			; y0 - Y > 0 : entree par le haut
	ble.s	.ok
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_f4a6-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a7-ech_vars(a5)
	add.w	d2,dc_y567-ech_vars(a5)
	add.w	d2,dc_Y-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	sub.w	d4,dc_X-ech_vars(a5)
	add.w	d4,dc_x565-ech_vars(a5)
	or.w	#2,dc_dra-ech_vars(a5)
.ok:	moveq	#1,d0
	rts
.rien:	moveq	#0,d0
	rts

; X > x1 : entree par la droite (saut le long de la ligne : x par bl, y par bh). Z = 1 si non.
dc_droite:
	move.w	dc_X,d0
	sub.w	4(a0),d0
	ble.s	.non
	move.w	dc_f4a6,d1
	moveq	#0,d2
	move.b	ea_bl,d2
	move.w	dc_f4a7,d3
	moveq	#0,d4
	move.b	ea_bh,d4
	bsr	dc_saut
	move.w	d1,dc_f4a6
	sub.w	d2,dc_X
	move.w	d3,dc_f4a7
	or.w	#4,dc_dra
	moveq	#1,d0			; (d2 = avance en x, d4 = en y)
	rts
.non:	moveq	#0,d0
	rts

; --- segments (Seg5cD) ---
dec_s5c:
	bsr	dc_tete5c
	beq	dc_ret
	bsr	dc_droite
	beq.s	.d
	add.w	d4,dc_Y-ech_vars(a5)
	add.w	d4,dc_y567-ech_vars(a5)
.d:	move.w	dc_X-ech_vars(a5),d0			; c56f = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	neg.w	d0
	add.w	dc_X0-ech_vars(a5),d0
	cmp.w	4(a0),d0
	bgt	dc_ret
	cmp.w	(a0),d0
	bge.s	.fx
	or.w	#1,dc_dra-ech_vars(a5)
.fx:	move.w	6(a0),d0		; c571 = y1 + 1 - Y
	addq.w	#1,d0
	sub.w	dc_Y-ech_vars(a5),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 + ((n x Sp + f55f) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	2(a0),d0
	blt	dc_ret
	cmp.w	6(a0),d0
	ble.s	.fy
	or.w	#8,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#6,d0
	beq.s	.c1
	tst.w	dc_y567-ech_vars(a5)
	beq	dc_ret
	move.w	dc_y567-ech_vars(a5),d0
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55f-ech_vars(a5),d2
	move.w	ea_Sp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55f-ech_vars(a5)
	move.b	d1,ea_c559-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d0,ea_f55f-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c559-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = xs ; ys pas (-)
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.i1
.i:	sub.b	d1,d5
	bcc.s	.ia
	addq.b	#1,d7
.ia:	sub.b	d2,d6
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	bsr	dc_registres_s
	; phase 1 : segments coupes par le bord droit
	tst.l	d7
	bmi	.p1px
	DC_SUIV	ea_Sp,ea_f55f,0
.p1px:	DC_COUL
.p1r:	move.w	4(a0),d0		; dxv = x1 + 1 - X
	addq.w	#1,d0
	sub.w	a5,d0
	cmp.w	d0,d7
	ble	.p1s2			; cl <= dxv
	move.l	a2,a4
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p1a:	add.b	d1,d3
	bcc	.p1a1
	addq.b	#1,d7
	subq.w	#1,a5
	subq.l	#2,a2
	add.l	#$10000,d5
.p1a1:	add.b	d2,d4
	bcc	.p1a
.p1b:	add.b	d1,d5
	bcc	.p1b1
	subq.b	#1,d7
.p1b1:	add.b	d2,d6
	bcc	.p1b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bpl	.p3
	add.l	#$10000,d7
	bmi	.p1r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p1s2:	move.w	dc_dra,d0		; plus de bord droit : sans bord gauche ni bas, trace simple
	and.w	#9,d0
	beq	agr_s5c+4
	; phase 2 : segments entiers
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p2px:	DC_COUL
.p2r:	move.l	a2,a4
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p2a:	add.b	d1,d3
	bcc	.p2a1
	add.l	#$10000,d5
	bpl	.p2a1
	addq.b	#1,d7
	subq.l	#2,a2
.p2a1:	add.b	d2,d4
	bcc	.p2a
.p2b:	add.b	d1,d5
	bcc	.p2b1
	subq.b	#1,d7
.p2b1:	add.b	d2,d6
	bcc	.p2b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bpl	.p3
	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p2px
	; phase 3 : segments coupes par le bord gauche
.p3:	tst.b	d7
	ble	dc_ret
	add.l	#$10000,d7
	bmi	.p3px
	DC_SUIV	ea_Sp,ea_f55f,0
.p3px:	DC_COUL
.p3r:	move.l	a2,a4
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p3b:	add.b	d1,d5
	bcc	.p3b1
	subq.b	#1,d7
	beq	dc_ret
.p3b1:	add.b	d2,d6
	bcc	.p3b
	add.l	#$10000,d6
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p3px

; --- colonnes (Col5cD) ---
dec_c5c:
	bsr	dc_tete5c
	beq	dc_ret
	moveq	#0,d7			; haut = ys (+ emprunts de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	sub.b	d2,d5
	bcc.s	.h2
	addq.w	#1,d7
.h2:	sub.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d7
	move.w	d7,dc_haut-ech_vars(a5)
	bsr	dc_droite
	beq.s	.d
	add.w	d2,dc_x565-ech_vars(a5)
	add.w	d4,dc_Y-ech_vars(a5)
.d:	move.w	dc_X-ech_vars(a5),d0			; c56f = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	neg.w	d0
	add.w	dc_X0-ech_vars(a5),d0
	cmp.w	4(a0),d0
	bgt	dc_ret
	cmp.w	(a0),d0
	bge.s	.fx
	or.w	#1,dc_dra-ech_vars(a5)
.fx:	move.w	6(a0),d0		; c571 = y1 + 1 - Y
	addq.w	#1,d0
	sub.w	dc_Y-ech_vars(a5),d0
	move.w	d0,dc_c571-ech_vars(a5)
	ble.s	.fy0
	moveq	#0,d0			; fin en y : Y0 + ((n x Sp + f55f) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	2(a0),d0
	blt	dc_ret
	cmp.w	6(a0),d0
	blt.s	.fy
	or.w	#8,dc_dra-ech_vars(a5)
	bra.s	.fy
.fy0:	add.w	dc_haut-ech_vars(a5),d0
	ble	dc_ret
	or.w	#8,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#6,d0
	beq.s	.c1
	move.w	dc_x565-ech_vars(a5),d0
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55e-ech_vars(a5),d2
	move.w	ea_Cp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55e-ech_vars(a5)
	move.b	d1,ea_c558-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Cp-ech_vars(a5),d0
	add.b	d0,ea_f55e-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c558-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = ys ; xs pas (-)
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.i1
.i:	sub.b	d2,d6
	bcc.s	.ia
	addq.b	#1,d7
.ia:	sub.b	d1,d5
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	bsr	dc_registres_c
	move.w	dc_Y,d0
	cmp.w	6(a0),d0
	blt	.p_
	beq	.p3e			; Y = y1 : phase 3
	sub.w	6(a0),d0		; Y > y1 : cl - (Y - y1) pixels, depuis y1
	neg.w	d0
	add.w	d7,d0
	ble	dc_ret
	move.b	d0,d7
	move.w	6(a0),dc_Y
	bsr	dc_registres_c
	bra	.p3e
.p_:	sub.w	d7,d0			; bp = Y - (cl - 1)
	addq.w	#1,d0
	move.w	d0,dc_bp
	cmp.w	2(a0),d0
	bge	.p2e
	; phase 1 : colonnes qui traversent le bord haut
	tst.l	d7
	bmi	.p1px
	DC_SUIV	ea_Cp,ea_f55e,1
.p1px:	DC_COUL
.p1r:	move.w	dc_bp,d0
	cmp.w	2(a0),d0
	bge	.p2e
	sub.w	2(a0),d0
	add.w	d7,d0
	move.b	d0,dc_k
	DC_COLONNE	dc_k
	subq.l	#2,a2
	subq.w	#1,a5
.p1a:	add.b	d2,d4
	bcc	.p1a1
	addq.b	#1,d7
	lea	ECH_LIGNE(a2),a2
	add.l	#$10000,d6
.p1a1:	add.b	d1,d3
	bcc	.p1a
.p1b:	add.b	d2,d6
	bcc	.p1b1
	addq.w	#1,dc_bp
	subq.b	#1,d7
.p1b1:	add.b	d1,d5
	bcc	.p1b
	add.l	#$10000,d5
	bpl	dc_ret
	cmp.w	(a0),a5
	blt	dc_ret			; X < x0
	add.l	#$10000,d7
	bmi	.p1r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p1px
	; phase 2 : colonnes entieres
.p2e:	move.w	dc_dra,d0
	and.w	#9,d0
	beq	agr_c5c+4
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Cp,ea_f55e,1
.p2px:	DC_COUL
.p2r:	DC_COLONNE	d7
	subq.l	#2,a2
.p2a:	add.b	d2,d4
	bcc	.p2a1
	add.l	#$10000,d6
	bpl	.p2a1
	addq.b	#1,d7
	lea	ECH_LIGNE(a2),a2
.p2a1:	add.b	d1,d3
	bcc	.p2a
.p2b:	add.b	d2,d6
	bcc	.p2b1
	subq.b	#1,d7
.p2b1:	add.b	d1,d5
	bcc	.p2b
	subq.w	#1,a5
	add.l	#$10000,d5
	bpl	dc_ret
	tst.l	d6
	bmi	.p2c
	move.w	dc_dra,d0
	and.w	#8,d0
	beq	dc_ret
	add.l	#$10000,d7
	bra	.p3e
.p2c:	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p2px
	; phase 3 : colonnes coupees par le bas
.p3e:	cmp.w	4(a0),a5
	bgt	dc_ret
	move.w	a5,dc_bp
	tst.l	d7
	bmi	.p3px
	DC_SUIV	ea_Cp,ea_f55e,1
.p3px:	DC_COUL
.p3r:	DC_COLONNE	d7
	subq.l	#2,a2
	subq.w	#1,dc_bp
	move.w	dc_bp,d0
	cmp.w	(a0),d0
	blt	dc_ret
.p3b:	add.b	d2,d6
	bcc	.p3nc
	subq.b	#1,d7
	ble	dc_ret
	bra	.p3c
.p3nc:	tst.b	d7
	ble	dc_ret
.p3c:	add.b	d1,d5
	bcc	.p3b
	add.l	#$10000,d5
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p3px

; ---------------------------------------------------------------------------------------------
; Famille 5e (x avance, y recule) : tete 0x696c (sans decoupe) ; segments 0x69e2 (phases des
; segments 41, y recule), colonnes 0x6db7 (phases des colonnes 42, x avance).

dc_tete5e:
	lea	6(a6),a1
	move.l	a1,dc_px-ech_vars(a5)
	move.w	(a6),ea_n-ech_vars(a5)
	move.w	ea_y-ech_vars(a5),d6
	sub.w	d0,d6
	move.w	d6,dc_Y-ech_vars(a5)
	move.w	d6,dc_Y0-ech_vars(a5)
	move.w	ea_x-ech_vars(a5),d5
	add.w	d1,d5
	move.w	d5,dc_X-ech_vars(a5)
	move.w	d5,dc_X0-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	move.w	d4,dc_f4a7-ech_vars(a5)
	move.b	d3,ea_f55e-ech_vars(a5)
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)
	clr.w	dc_y567-ech_vars(a5)
	clr.w	dc_x565-ech_vars(a5)
	clr.w	dc_dra-ech_vars(a5)
	lea	ech_clip,a0
	rts

; --- segments (Seg5eD) ---
dec_s5e:
	bsr	dc_tete5e
	moveq	#0,d7			; larg = xs (+ retenues de dl pendant ys pas) + 1
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.l1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.l:	add.b	d1,d3
	bcc.s	.l2
	addq.w	#1,d7
.l2:	add.b	d2,d5
	bcc.s	.l3
	subq.b	#1,d0
	bgt.s	.l
	bra.s	.l1
.l3:	tst.b	d0
	bgt.s	.l
.l1:	addq.w	#1,d7
	move.w	dc_X-ech_vars(a5),d0			; X + larg < x0 : entree par la gauche
	add.w	d7,d0
	sub.w	(a0),d0
	bge.s	.g
	neg.w	d0
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	dc_f4a7-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a6-ech_vars(a5)
	add.w	d2,dc_X-ech_vars(a5)
	move.w	d3,dc_f4a7-ech_vars(a5)
	sub.w	d4,dc_Y-ech_vars(a5)
	add.w	d4,dc_y567-ech_vars(a5)
	or.w	#1,dc_dra-ech_vars(a5)
.g:	move.w	dc_Y-ech_vars(a5),d0			; Y > y1 : entree par le bas
	sub.w	6(a0),d0
	ble.s	.b
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_f4a6-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a7-ech_vars(a5)
	add.w	d2,dc_y567-ech_vars(a5)
	sub.w	d2,dc_Y-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	add.w	d4,dc_X-ech_vars(a5)
	or.w	#8,dc_dra-ech_vars(a5)
.b:	move.w	4(a0),d0		; c56f = x1 + 1 - X
	addq.w	#1,d0
	sub.w	dc_X-ech_vars(a5),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8) + xs + 1 (16 bits)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_X0-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_xs-ech_vars(a5),d1
	add.w	d1,d0
	addq.w	#1,d0
	cmp.w	(a0),d0
	blt	dc_ret
	cmp.w	4(a0),d0
	ble.s	.fx
	or.w	#4,dc_dra-ech_vars(a5)
.fx:	move.w	dc_Y-ech_vars(a5),d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - ((n x Sp + f55f) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	neg.w	d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	6(a0),d0
	bgt	dc_ret
	cmp.w	2(a0),d0
	bge.s	.fy
	or.w	#2,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#9,d0
	beq.s	.c1
	tst.w	dc_y567-ech_vars(a5)
	beq.s	.c1
	move.w	dc_y567-ech_vars(a5),d0
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55f-ech_vars(a5),d2
	move.w	ea_Sp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55f-ech_vars(a5)
	move.b	d1,ea_c559-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d0,ea_f55f-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c559-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = xs ; ys pas
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.i1
.i:	add.b	d1,d5
	bcc.s	.ia
	addq.b	#1,d7
.ia:	add.b	d2,d6
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	bsr	dc_registres_s
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	swap	d5			; c56f -= cl (mot haut de d5 : -c56f)
	add.w	d0,d5
	swap	d5
	tst.l	d5
	bpl	.p3t
	; phase 1 : segments coupes par le bord gauche
	tst.l	d7
	bmi	.p1px
	bra	.p1n
.p1px:	DC_COUL
.p1r:	move.w	(a0),d0
	sub.w	a5,d0			; x0 - X
	ble	.p1s2
	lea	(a2,d0.w*2),a4
	sub.w	d7,d0
	neg.w	d0			; cl - (x0 - X) pixels depuis x0
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p1a:	add.b	d1,d3
	bcc	.p1a1
	subq.b	#1,d7
	addq.l	#2,a2
	addq.w	#1,a5
.p1a1:	add.b	d2,d4
	bcc	.p1a
.p1b:	add.b	d1,d5
	bcc	.p1b1
	add.l	#$10000,d5
	addq.b	#1,d7
.p1b1:	add.b	d2,d6
	bcc	.p1b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bmi	.p1c
	add.l	#$10000,d7
	bra	.p3t
.p1c:	add.l	#$10000,d7
	bmi	.p1r
.p1n:	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p1s2:	move.w	dc_dra,d0		; plus de bord gauche : sans bord haut ni droit, trace simple
	and.w	#6,d0
	beq	agr_s5e+4
	; phase 2 : segments entiers
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p1px
.p2px:	DC_COUL
.p2r:	move.l	a2,a4
	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p2a:	add.b	d1,d3
	bcc	.p2a1
	subq.b	#1,d7
	addq.l	#2,a2
	addq.w	#1,a5
.p2a1:	add.b	d2,d4
	bcc	.p2a
.p2b:	add.b	d1,d5
	bcc	.p2b1
	add.l	#$10000,d5
	addq.b	#1,d7
.p2b1:	add.b	d2,d6
	bcc	.p2b
	add.l	#$10000,d6
	bpl	dc_ret
	tst.l	d5
	bmi	.p2c
	add.l	#$10000,d7
	bra	.p3t
.p2c:	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p2px
	; phase 3 : segments coupes par le bord droit
.p3t:	tst.l	d7
	bmi	.p3px
	DC_SUIV	ea_Sp,ea_f55f,0
.p3px:	DC_COUL
.p3r:	move.w	a5,d0			; depassement : X + cl - x1 - 1
	add.w	d7,d0
	sub.w	4(a0),d0
	subq.w	#1,d0
	ble	.p3k
	neg.w	d0
	add.w	d7,d0
	bra	.p3k2
.p3k:	move.w	d7,d0			; (cl : bits 8 a 15 de d7 nuls)
.p3k2:	move.l	a2,a4
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p3a:	add.b	d1,d3
	bcc	.p3a1
	subq.b	#1,d7
	addq.l	#2,a2
	addq.w	#1,a5
	cmp.w	4(a0),a5
	bgt	dc_ret			; X > x1
.p3a1:	add.b	d2,d4
	bcc	.p3a
.p3b:	add.b	d1,d5
	bcc	.p3b1
	addq.b	#1,d7
.p3b1:	add.b	d2,d6
	bcc	.p3b
	add.l	#$10000,d6
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Sp,ea_f55f,0
	bra	.p3px


; --- colonnes (Col5eD) ---
dec_c5e:
	bsr	dc_tete5e
	moveq	#0,d7			; haut = ys (+ retenues de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d5
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	add.b	d2,d5
	bcc.s	.h2
	addq.w	#1,d7
.h2:	add.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d7
	move.w	d7,dc_haut-ech_vars(a5)
	move.w	(a0),d0			; X < x0 : entree par la gauche
	sub.w	dc_X-ech_vars(a5),d0
	ble.s	.g
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	dc_f4a7-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a6-ech_vars(a5)
	add.w	d2,dc_X-ech_vars(a5)
	add.w	d2,dc_x565-ech_vars(a5)
	move.w	d3,dc_f4a7-ech_vars(a5)
	sub.w	d4,dc_Y-ech_vars(a5)
	or.w	#1,dc_dra-ech_vars(a5)
.g:	move.w	dc_Y-ech_vars(a5),d0			; colonne entierement sous le bas : Y - y1 - haut > 0
	sub.w	6(a0),d0
	ble.s	.b
	sub.w	dc_haut-ech_vars(a5),d0
	ble.s	.b
	move.w	dc_f4a7-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_f4a6-ech_vars(a5),d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,dc_f4a7-ech_vars(a5)
	sub.w	d2,dc_Y-ech_vars(a5)
	move.w	d3,dc_f4a6-ech_vars(a5)
	add.w	d4,dc_X-ech_vars(a5)
	add.w	d4,dc_x565-ech_vars(a5)
	or.w	#8,dc_dra-ech_vars(a5)
.b:	move.w	4(a0),d0		; c56f = x1 + 1 - X
	addq.w	#1,d0
	sub.w	dc_X-ech_vars(a5),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_X0-ech_vars(a5),d0
	cmp.w	(a0),d0
	blt	dc_ret
	cmp.w	4(a0),d0
	ble.s	.fx
	or.w	#4,dc_dra-ech_vars(a5)
.fx:	move.w	dc_Y-ech_vars(a5),d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - (((n x Sp + f55f) >> 8) + haut)
	move.w	ea_n-ech_vars(a5),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_haut-ech_vars(a5),d0
	neg.w	d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	6(a0),d0
	bgt	dc_ret
	cmp.w	2(a0),d0
	bge.s	.fy
	or.w	#2,dc_dra-ech_vars(a5)
.fy:	move.w	dc_dra-ech_vars(a5),d0
	and.w	#9,d0
	beq.s	.c1
	move.w	dc_x565-ech_vars(a5),d0
	move.w	dc_f4a6-ech_vars(a5),d1
	moveq	#0,d2
	move.b	ea_f55e-ech_vars(a5),d2
	move.w	ea_Cp-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,dc_px-ech_vars(a5)
	sub.w	d0,ea_n-ech_vars(a5)
	ble	dc_ret
	move.b	d2,ea_f55e-ech_vars(a5)
	move.b	d1,ea_c558-ech_vars(a5)
	bra.s	.c2
.c1:	move.w	ea_Cp-ech_vars(a5),d0
	add.b	d0,ea_f55e-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_c558-ech_vars(a5)
.c2:	move.w	dc_f4a7-ech_vars(a5),d6		; ah = ch = f4a7, dl = dh = f4a6, cl = ys ; xs pas
	move.b	d6,d4
	move.w	dc_f4a6-ech_vars(a5),d3
	move.b	d3,d5
	moveq	#0,d7
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.i1
.i:	add.b	d2,d6
	bcc.s	.ia
	addq.b	#1,d7
.ia:	add.b	d1,d5
	bcc.s	.ib
	subq.b	#1,d0
	bgt.s	.i
	bra.s	.i1
.ib:	tst.b	d0
	bgt.s	.i
.i1:	move.w	dc_Y-ech_vars(a5),dc_bp-ech_vars(a5)		; (Ycur)
	move.w	dc_dra-ech_vars(a5),d0
	and.w	#2,d0
	beq.s	.n2
	moveq	#0,d0			; bord haut : c571 -= cl + 1
	move.b	d7,d0
	addq.w	#1,d0
	sub.w	d0,dc_c571-ech_vars(a5)
	bge.s	.n2
	bsr	dc_registres_c
	bra	.p3e
.n2:	move.w	dc_Y,d0
	cmp.w	6(a0),d0
	bgt.s	.n3
	bsr	dc_registres_c
	bra	.p2e
.n3:	move.w	6(a0),dc_Y		; Yd = y1
	bsr	dc_registres_c
	; phase 1 : colonnes coupees par le bas
	tst.l	d7
	bmi	.p1px
	DC_SUIV	ea_Cp,ea_f55e,1
.p1px:	DC_COUL
.p1r:	move.w	dc_bp,d0
	cmp.w	6(a0),d0
	ble	.p2e			; bp <= y1
	sub.w	6(a0),d0		; cl - (bp - y1) pixels
	neg.w	d0
	add.w	d7,d0
	ble	.p1v
	move.b	d0,dc_k
	DC_COLONNE	dc_k
.p1v:	addq.l	#2,a2
.p1a:	add.b	d2,d4
	bcc	.p1a1
	subq.b	#1,d7
	add.l	#$10000,d6
	subq.w	#1,dc_bp
	move.w	dc_bp,d0
	cmp.w	6(a0),d0
	bge	.p1a1
	lea	-ECH_LIGNE(a2),a2
.p1a1:	add.b	d1,d3
	bcc	.p1a
.p1b:	add.b	d2,d6
	bcc	.p1b1
	addq.b	#1,d7
.p1b1:	add.b	d1,d5
	bcc	.p1b
	add.l	#$10000,d5
	bpl	dc_ret
	add.l	#$10000,d7
	bmi	.p1r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p1px
	; phase 2 : colonnes entieres
.p2e:	move.w	dc_dra,d0
	and.w	#6,d0
	beq	agr_c5e+4
	tst.l	d7
	bmi	.p2px
	DC_SUIV	ea_Cp,ea_f55e,1
.p2px:	DC_COUL
.p2r:	DC_COLONNE	d7
	addq.l	#2,a2
.p2a:	add.b	d2,d4
	bcc	.p2a1
	add.l	#$10000,d6
	subq.b	#1,d7
	lea	-ECH_LIGNE(a2),a2
	subq.w	#1,dc_bp
.p2a1:	add.b	d1,d3
	bcc	.p2a
.p2b:	add.b	d2,d6
	bcc	.p2b1
	addq.b	#1,d7
.p2b1:	add.b	d1,d5
	bcc	.p2b
	add.l	#$10000,d5
	bpl	dc_ret
	tst.l	d6
	bmi	.p2c
	move.w	dc_dra,d0
	and.w	#2,d0
	beq	dc_ret
	add.l	#$10000,d7
	bra	.p3e
.p2c:	add.l	#$10000,d7
	bmi	.p2r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p2px
	; phase 3 : colonnes coupees par le haut
.p3e:	tst.l	d7
	bmi	.p3px
	DC_SUIV	ea_Cp,ea_f55e,1
.p3px:	DC_COUL
.p3r:	moveq	#0,d0			; min(cl (1 a 128, sinon 1), bp - y0 + 1) pixels
	move.b	d7,d0
	beq	.p3u
	cmp.w	#128,d0
	bls	.p3n
.p3u:	moveq	#1,d0
.p3n:	move.w	dc_bp,a4		; limite : bp - y0 + 1
	sub.w	2(a0),a4
	addq.w	#1,a4
	cmp.w	a4,d0
	ble	.p3m
	move.w	a4,d0
.p3m:	move.l	a2,a4
	subq.w	#1,d0
	bmi	.p3v
.p3w:	move.w	a6,(a4)
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.p3w
.p3v:	addq.l	#2,a2
	add.l	#$10000,d5
	bpl	dc_ret
.p3a:	add.b	d2,d4
	bcc	.p3a1
	subq.b	#1,d7
	lea	-ECH_LIGNE(a2),a2
	subq.w	#1,dc_bp
	move.w	dc_bp,d0
	cmp.w	2(a0),d0
	blt	dc_ret
.p3a1:	add.b	d1,d3
	bcc	.p3a
.p3b:	add.b	d2,d6
	bcc	.p3b1
	addq.b	#1,d7
.p3b1:	add.b	d1,d5
	bcc	.p3b
	add.l	#$10000,d7
	bmi	.p3r
	DC_SUIV	ea_Cp,ea_f55e,1
	bra	.p3px


	section	data
; traces decoupes : famille x 2 + colonnes (0 : pas encore ecrit)
dec_routines:
	dc.l	dec_s41,dec_c41,dec_s42,dec_c42,dec_s5c,dec_c5c,dec_s5e,dec_c5e

	section	bss
dc_px:		ds.l	1
dc_X:		ds.w	1
dc_Y:		ds.w	1
dc_X0:		ds.w	1
dc_Y0:		ds.w	1
dc_f4a6:	ds.w	1
dc_f4a7:	ds.w	1
dc_y567:	ds.w	1
dc_x565:	ds.w	1
dc_dra:		ds.w	1
dc_c56f:	ds.w	1
dc_c571:	ds.w	1
dc_larg:	ds.w	1
dc_haut:	ds.w	1
dc_bp:		ds.w	1
dc_k:		ds.b	1
	even
	section	text
