; echelle_dec.i - agrandissement tourne, traces decoupes (image qui deborde du rectangle), au
; pixel pres (inclus par echelle_agr.i). Specification : tools-py/wc/agrandi_decoupe.py (une
; classe par trace : tete, routine, phases ; noms des variables de l'original : c559 / c558
; pixels d'ecran restants du pixel courant, c56f / c571 place restante en x / y, dra bords
; franchis 1 gauche 2 haut 4 droite 8 bas, x565 / y567 pas sautes a l'entree).
; Entree (agr_segment) : d0 = decalage en y, d1 = decalage en x (signes par la famille), d3 =
; f4a6, d4 = f4a7, a6 = segment. Phases en registres : d1 = bl, d2 = bh, d3 = dl, d4 = ch,
; d5 = dh, d6 = ah, d7 = cl, a0 = ech_clip, a1 = pixel, a2 = (Xd, Yd), a3 = palette, a5 = X,
; a6 = couleur ; mots hauts : d5 = -c56f, d6 = -c571, d7 = -c559 / -c558 (d5 a d7 n'y servent
; qu'en octets ; decompte add.l #$10000, encore > 0 : bmi), d1 a d3 : pixel suivant (DC_PREP).
; Retour dans la routine non decoupee (routine + 4) quand plus aucun bord n'est a craindre.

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

; pixel suivant, en ligne dans les phases (un appel lointain sort la boucle du cache
; d'instructions de 256 octets : deux defauts de cache par pixel) : \1 = Sp / Cp, \2 = f55f / f55e,
; \3 : 0 segments (chv <> 0), 1 colonnes (chv > 0, signe) ; fin du segment : rts ; sinon -chv dans
; le mot haut de d7.
DC_SUIV	macro
.s\@:	DC_PAS				; (\1, \2 : en registres, DC_PREP)
	bmi.s	.n\@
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
	ECH_COUL6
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
.w\@:	ECH_ECR
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.w\@
	endm

; d0.w pixels (0 ou negatif : aucun) a droite depuis (a4). Modifie d0, a4.
DC_LIGNE	macro
	subq.w	#1,d0
	bmi.s	.f\@
.w\@:	ECH_ECRP
	dbra	d0,.w\@
.f\@:
	endm

; Preparation des traces decoupes en registres (executee une fois par segment, hors du cache
; d'instructions : son cout suit le nombre d'octets de code). Pendant la preparation : a1 = X,
; a2 = Y, a3 = y567 (segments) ou x565 (colonnes), a4 = dra, d6 = f4a6, d7 = f4a7.

; dra -> dc_dra ; a4 = n, a6 = pixels ; pixels de l'image sautes par l'entree (dra & \1, a3) ou
; pixel courant -> d2.b = f55x, d1.b = c55x. \2 = ea_f55f / ea_f55e, \3 = ea_Sp / ea_Cp, \4 = 1 :
; a3 = 0 sans saut, 2 : a3 = 0 rien, \5 = fraction de depart (d7 : f4a7, d6 : f4a6).
DC_PIX	macro
	move.w	a4,d0
	move.w	d0,dc_dra-ech_vars(a5)
	move.w	(a6),a4			; n
	addq.l	#6,a6			; pixels
	and.w	#\1,d0
	beq.s	.c1\@
	move.w	a3,d0
	ifeq	\4-1
	beq.s	.c1\@
	endc
	ifeq	\4-2
	beq	dc_ret
	endc
	move.w	\5,d1
	moveq	#0,d2
	move.b	\2-ech_vars(a5),d2
	move.w	\3-ech_vars(a5),d3
	bsr	dc_sautpx
	add.l	d0,a6
	move.w	a4,d4
	sub.w	d0,d4
	ble	dc_ret
	move.w	d4,a4
	bra.s	.c2\@
.c1\@:	move.w	\3-ech_vars(a5),d0
	move.b	\2-ech_vars(a5),d2
	add.b	d0,d2
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d0,d1
.c2\@:
	endm

; registres des phases depuis DC_PIX ; \1 = ea_Sp / ea_Cp, \2 = 0
; segments (cl = xs, ys pas : dh puis ah), 1 colonnes (cl = ys, xs pas : ah puis dh ; mot haut
; de d6 et adresse par dc_reg_c), \3 = add / sub.
DC_REGS	macro
	ext.w	d1
	neg.w	d1
	move.w	d1,a3			; -c55x
	move.w	\1-ech_vars(a5),d0
	move.w	d0,d3			; mot haut de d3 : fraction << 8 ; dl = f4a6
	lsl.w	#8,d3
	swap	d3
	move.w	d6,d3
	move.b	d2,d1			; mot haut de d1 : f55x : partie entiere ; bl
	lsl.w	#8,d1
	lsr.w	#8,d0
	move.b	d0,d1
	swap	d1
	move.b	ea_bl-ech_vars(a5),d1
	move.w	a4,d2			; mot haut de d2 : -n ; bh
	neg.w	d2
	swap	d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	dc_c56f-ech_vars(a5),d5	; mot haut de d5 : -c56f ; dh = dl
	neg.w	d5
	swap	d5
	move.b	d3,d5
	ifeq	\2
	move.w	dc_c571-ech_vars(a5),d6	; mot haut de d6 : -c571
	neg.w	d6
	swap	d6
	endc
	move.w	d7,d6			; ah = ch = f4a7
	move.b	d6,d4
	move.w	a3,d7			; mot haut de d7 : -c55x ; cl
	swap	d7
	clr.w	d7
	ifeq	\2
	move.b	ea_xs-ech_vars(a5),d7
	move.b	ea_ys-ech_vars(a5),d0
	else
	move.b	ea_ys-ech_vars(a5),d7
	move.b	ea_xs-ech_vars(a5),d0
	endc
	beq.s	.i1\@
.i\@:
	ifeq	\2
	\3.b	d1,d5
	else
	\3.b	d2,d6
	endc
	bcc.s	.ia\@
	addq.b	#1,d7
.ia\@:
	ifeq	\2
	\3.b	d2,d6
	else
	\3.b	d1,d5
	endc
	bcc.s	.ib\@
	subq.b	#1,d0
	bgt.s	.i\@
	bra.s	.i1\@
.ib\@:	tst.b	d0
	bgt.s	.i\@
.i1\@:
	ifeq	\2
	move.w	a2,d0			; a2 = (X, Y), a5 = X, a1 = pixels, a3 = palette
	muls	#ECH_LIGNE,d0
	move.l	ech_cible-ech_vars(a5),a2
	add.l	d0,a2
	move.l	ech_palette-ech_vars(a5),a3
	move.w	a1,d0
	move.l	a6,a1
	move.w	d0,a5
	ext.l	d0
	add.l	d0,a2
	ECH_X2	d0
	endc
	endm

; colonnes : d0.w = c571, a2 = Y de l'adresse -> mot haut de d6, a2 = (X, Y), a5 = X, a1 =
; pixels, a3 = palette (a5 = ech_vars a l'entree)
dc_reg_c:
	neg.w	d0
	swap	d6
	move.w	d0,d6
	swap	d6
	move.w	a2,d0
	muls	#ECH_LIGNE,d0
	move.l	ech_cible-ech_vars(a5),a2
	add.l	d0,a2
	move.l	ech_palette-ech_vars(a5),a3
	move.w	a1,d0
	move.l	a6,a1
	move.w	d0,a5
	ext.l	d0
	add.l	d0,a2
	ECH_X2	d0
	rts

; tete 5c en registres : \1 = 0 segments (a3 = y567), 1 colonnes (a3 = x565)
DC_TETE5C	macro
	lea	ech_clip,a0
	move.w	ea_x-ech_vars(a5),a1
	sub.w	d1,a1			; X
	move.w	ea_y-ech_vars(a5),a2
	add.w	d0,a2			; Y
	move.w	a1,dc_X0-ech_vars(a5)
	move.w	a2,dc_Y0-ech_vars(a5)
	move.w	d3,d6
	move.w	d4,d7
	move.b	d3,ea_f55e-ech_vars(a5)	; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)	; f55f = f4a7 + Sp & $ff
	sub.l	a3,a3
	sub.l	a4,a4
	cmp.w	(a0),a1
	blt	dc_ret			; X < x0
	move.w	2(a0),d0
	sub.w	a2,d0			; y0 - Y > 0 : entree par le haut
	ble.s	.ok
	move.w	d7,d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	ifeq	\1
	add.w	d2,a3			; y567
	endc
	add.w	d2,a2
	move.w	d3,d6
	sub.w	d4,a1
	ifne	\1
	add.w	d4,a3			; x565
	endc
	addq.w	#2,a4
.ok:	move.w	a1,d0			; X > x1 : entree par la droite (x par bl, y par bh)
	sub.w	4(a0),d0
	ble.s	.d
	move.w	d6,d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	d7,d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d6
	sub.w	d2,a1
	move.w	d3,d7
	addq.w	#4,a4
	add.w	d4,a2
	ifeq	\1
	add.w	d4,a3			; y567
	else
	add.w	d2,a3			; x565
	endc
.d:
	endm

; tete 42 en registres : \1 = 0 segments (a3 = y567), 1 colonnes (a3 = x565)
DC_TETE42	macro
	lea	ech_clip,a0		; tete 42 (en registres)
	move.w	ea_x-ech_vars(a5),a1
	sub.w	d1,a1			; X
	move.w	ea_y-ech_vars(a5),a2
	sub.w	d0,a2			; Y
	move.w	a1,dc_X0-ech_vars(a5)
	move.w	a2,dc_Y0-ech_vars(a5)
	move.w	d3,d6
	move.w	d4,d7
	move.b	d3,ea_f55e-ech_vars(a5)	; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)	; f55f = f4a7 + Sp & $ff
	sub.l	a3,a3
	sub.l	a4,a4
	cmp.w	(a0),a1
	blt	dc_ret			; X < x0
	move.w	a1,d0
	sub.w	4(a0),d0		; X - x1 > 0 : entree par la droite
	ble.s	.ok
	move.w	d6,d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	d7,d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d6
	sub.w	d2,a1
	ifne	\1
	add.w	d2,a3			; x565
	endc
	move.w	d3,d7
	sub.w	d4,a2
	ifeq	\1
	add.w	d4,a3			; y567
	endc
	addq.w	#4,a4
.ok:
	endm

dc_ret:	rts

; ---------------------------------------------------------------------------------------------
; Famille 41 (x et y avancent) : tete 0x4424 ; segments 0x4514, colonnes 0x4877.

; --- segments (Seg41D.r4514) ---
dec_s41:
	lea	ech_clip,a0		; tete 41 (en registres)
	move.w	ea_x-ech_vars(a5),a1
	add.w	d1,a1			; X
	move.w	ea_y-ech_vars(a5),a2
	add.w	d0,a2			; Y
	move.w	a1,dc_X0-ech_vars(a5)
	move.w	a2,dc_Y0-ech_vars(a5)
	move.w	d3,d6
	move.w	d4,d7
	move.b	d3,ea_f55e-ech_vars(a5)	; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)	; f55f = f4a7 + Sp & $ff
	sub.l	a3,a3
	sub.l	a4,a4
	cmp.w	4(a0),a1
	bgt	dc_ret			; X > x1
	move.w	2(a0),d0
	sub.w	a2,d0			; y0 - Y
	ble.s	.ok
	move.w	d7,d1			; haut : y (f4a7, bh), puis x (f4a6, bl)
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	add.w	d2,a3
	add.w	d2,a2
	move.w	d3,d6
	add.w	d4,a1
	addq.w	#2,a4
.ok:	moveq	#0,d5			; larg = xs (+ retenues de dl pendant ys pas) + 1
	move.b	ea_xs-ech_vars(a5),d5
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.l1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.l:	add.b	d1,d3
	bcc.s	.l2
	addq.w	#1,d5
.l2:	add.b	d2,d4
	bcc.s	.l3
	subq.b	#1,d0
	bgt.s	.l
	bra.s	.l1
.l3:	tst.b	d0
	bgt.s	.l
.l1:	addq.w	#1,d5
	move.w	a1,d0			; X + larg < x0 : entree par la gauche
	add.w	d5,d0
	sub.w	(a0),d0
	bge.s	.g
	neg.w	d0
	move.w	d6,d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	d7,d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d6
	add.w	d2,a1
	move.w	d3,d7
	add.w	d4,a2
	add.w	d4,a3
	addq.w	#1,a4
.g:	move.w	4(a0),d0		; c56f = x1 + 1 - X
	addq.w	#1,d0
	sub.w	a1,d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8) + larg
	move.w	(a6),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_X0-ech_vars(a5),d0
	add.w	d5,d0
	cmp.w	(a0),d0
	blt	dc_ret
	cmp.w	4(a0),d0
	ble.s	.fx
	addq.w	#4,a4
.fx:	move.w	6(a0),d0		; c571 = y1 + 1 - Y
	addq.w	#1,d0
	sub.w	a2,d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 + ((n x Sp + f55f) >> 8)
	move.w	(a6),d0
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
	addq.w	#8,a4
.fy:	DC_PIX	3,ea_f55f,ea_Sp,1,d7
	DC_REGS	ea_Sp,0,add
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
	lea	(a2,d0.w*ECH_BPP),a4
	sub.w	d7,d0
	neg.w	d0			; cl - (x0 - X) pixels depuis x0
	DC_LIGNE
	lea	ECH_LIGNE(a2),a2
.p1a:	add.b	d1,d3
	bcc	.p1a1
	subq.b	#1,d7
	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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
	lea	ech_clip,a0		; tete 41 (en registres)
	move.w	ea_x-ech_vars(a5),a1
	add.w	d1,a1			; X
	move.w	ea_y-ech_vars(a5),a2
	add.w	d0,a2			; Y
	move.w	a1,dc_X0-ech_vars(a5)
	move.w	a2,dc_Y0-ech_vars(a5)
	move.w	d3,d6
	move.w	d4,d7
	move.b	d3,ea_f55e-ech_vars(a5)	; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)	; f55f = f4a7 + Sp & $ff
	sub.l	a3,a3
	sub.l	a4,a4
	cmp.w	4(a0),a1
	bgt	dc_ret			; X > x1
	move.w	2(a0),d0
	sub.w	a2,d0			; y0 - Y
	ble.s	.ok
	move.w	d7,d1			; haut : y (f4a7, bh), puis x (f4a6, bl)
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	add.w	d2,a2
	move.w	d3,d6
	add.w	d4,a1
	add.w	d4,a3
	addq.w	#2,a4
.ok:	moveq	#0,d5			; haut = ys (+ emprunts de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d5
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	sub.b	d2,d4
	bcc.s	.h2
	addq.w	#1,d5
.h2:	sub.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d5
	move.w	a1,d0			; X < x0 : entree par la gauche
	sub.w	(a0),d0
	bge.s	.g
	neg.w	d0
	move.w	d6,d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	d7,d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d6
	add.w	d2,a1
	add.w	d2,a3
	move.w	d3,d7
	add.w	d4,a2
	addq.w	#1,a4
.g:	move.w	4(a0),d0
	addq.w	#1,d0
	sub.w	a1,d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8)
	move.w	(a6),d0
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
	addq.w	#4,a4
.fx:	move.w	6(a0),d0
	addq.w	#1,d0
	sub.w	a2,d0
	move.w	d0,dc_c571-ech_vars(a5)
	ble.s	.fy0
	moveq	#0,d0			; fin en y
	move.w	(a6),d0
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
	addq.w	#8,a4
	bra.s	.fy
.fy0:	add.w	d5,d0			; c571 + haut <= 0 : rien
	ble	dc_ret
	addq.w	#8,a4
.fy:	DC_PIX	3,ea_f55e,ea_Cp,0,d6
	DC_REGS	ea_Cp,1,sub
	move.w	a2,dc_Y-ech_vars(a5)
	move.w	dc_c571-ech_vars(a5),d0
	bsr	dc_reg_c
	move.w	dc_Y,d0			; bp = Y
	cmp.w	6(a0),d0
	blt	.p_
	beq	.p3e			; bp = y1 : phase 3
	sub.w	6(a0),d0		; bp > y1 : cl - (bp - y1) pixels, depuis y1
	neg.w	d0
	add.w	d7,d0
	ble	dc_ret
	move.b	d0,d7
	move.w	6(a0),d0		; adresse depuis y1
	muls	#ECH_LIGNE,d0
	move.l	ech_cible,a2
	add.l	d0,a2
	move.w	a5,d0
	ext.l	d0
	add.l	d0,a2
	ECH_X2	d0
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
	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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

; --- segments (Seg42D) ---
dec_s42:
	DC_TETE42	0
	moveq	#0,d5			; larg = xs (+ emprunts de dl pendant ys pas) + 1
	move.b	ea_xs-ech_vars(a5),d5
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.l1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.l:	sub.b	d1,d3
	bcc.s	.l2
	addq.w	#1,d5
.l2:	sub.b	d2,d4
	bcc.s	.l3
	subq.b	#1,d0
	bgt.s	.l
	bra.s	.l1
.l3:	tst.b	d0
	bgt.s	.l
.l1:	addq.w	#1,d5
	move.w	a2,d0			; Y > y1 : entree par le bas
	sub.w	6(a0),d0
	ble.s	.b
	move.w	d7,d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	add.w	d2,a3
	sub.w	d2,a2
	move.w	d3,d6
	sub.w	d4,a1
	addq.w	#8,a4
.b:	move.w	a1,d0			; a = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble.s	.a0
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	(a6),d0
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
	addq.w	#1,a4
	bra.s	.fx
.a0:	add.w	d5,d0			; a + larg <= 0 : rien
	ble	dc_ret
	addq.w	#1,a4
.fx:	move.w	a2,d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - ((n x Sp + f55f) >> 8)
	move.w	(a6),d0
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
	addq.w	#2,a4
.fy:	move.w	a1,dc_X-ech_vars(a5)	; (lu par les phases)
	DC_PIX	$c,ea_f55f,ea_Sp,1,d7
	DC_REGS	ea_Sp,0,sub
	move.w	dc_dra,d0
	and.w	#1,d0
	beq	.p1e
	move.w	dc_X,d0			; X <= x0 : on part de x0, ch:cl -= x0 - X (sur 16 bits)
	sub.w	(a0),d0
	bgt	.p1e
	neg.w	d0
	lea	(a2,d0.w*ECH_BPP),a2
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
	subq.l	#ECH_BPP,a2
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
	subq.l	#ECH_BPP,a2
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
	DC_TETE42	1
	moveq	#0,d5			; haut = ys (+ retenues de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d5
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	add.b	d2,d4
	bcc.s	.h2
	addq.w	#1,d5
.h2:	add.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d5
	move.w	a2,d0			; colonne entierement sous le bas : Y - y1 - haut > 0
	sub.w	6(a0),d0
	ble.s	.b
	sub.w	d5,d0
	ble.s	.b
	move.w	d7,d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	sub.w	d2,a2
	move.w	d3,d6
	sub.w	d4,a1
	add.w	d4,a3
	addq.w	#8,a4
.b:	move.w	a1,d0			; c56f = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	(a6),d0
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
	addq.w	#1,a4
.fx:	move.w	a2,d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - (((n x Sp + f55f) >> 8) + haut)
	move.w	(a6),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	d5,d0
	neg.w	d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	6(a0),d0
	bgt	dc_ret
	cmp.w	2(a0),d0
	bge.s	.fy
	addq.w	#2,a4
.fy:	DC_PIX	$c,ea_f55e,ea_Cp,0,d6
	DC_REGS	ea_Cp,1,add
	move.w	a2,dc_bp-ech_vars(a5)	; (Ycur)
	move.w	dc_c571-ech_vars(a5),d0
	btst	#1,dc_dra+1-ech_vars(a5)
	beq.s	.n2
	sub.w	d7,d0			; bord haut : c571 -= cl + 1
	subq.w	#1,d0
	move.w	d0,dc_c571-ech_vars(a5)
	bge.s	.n2
	bsr	dc_reg_c
	bra	.p3e
.n2:	cmp.w	6(a0),a2
	bgt.s	.n3
	bsr	dc_reg_c
	bra	.p2e
.n3:	move.w	6(a0),a2		; Yd = y1
	bsr	dc_reg_c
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
.p1v:	subq.l	#ECH_BPP,a2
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
	subq.l	#ECH_BPP,a2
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
.p3w:	ECH_ECR
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.p3w
.p3v:	subq.l	#ECH_BPP,a2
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

; --- segments (Seg5cD) ---
dec_s5c:
	DC_TETE5C	0
	move.w	a1,d0			; c56f = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	(a6),d0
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
	addq.w	#1,a4
.fx:	move.w	6(a0),d0		; c571 = y1 + 1 - Y
	addq.w	#1,d0
	sub.w	a2,d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 + ((n x Sp + f55f) >> 8)
	move.w	(a6),d0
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
	addq.w	#8,a4
.fy:	DC_PIX	6,ea_f55f,ea_Sp,2,d7
	DC_REGS	ea_Sp,0,sub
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
	subq.l	#ECH_BPP,a2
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
	subq.l	#ECH_BPP,a2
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
	DC_TETE5C	1
	moveq	#0,d5			; haut = ys (+ emprunts de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d5
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	sub.b	d2,d4
	bcc.s	.h2
	addq.w	#1,d5
.h2:	sub.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:
	move.w	a1,d0			; c56f = X + 1 - x0
	addq.w	#1,d0
	sub.w	(a0),d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 - ((n x Cp + f55e) >> 8)
	move.w	(a6),d0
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
	addq.w	#1,a4
.fx:	move.w	6(a0),d0		; c571 = y1 + 1 - Y
	addq.w	#1,d0
	sub.w	a2,d0
	move.w	d0,dc_c571-ech_vars(a5)
	ble.s	.fy0
	moveq	#0,d0			; fin en y : Y0 + ((n x Sp + f55f) >> 8)
	move.w	(a6),d0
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
	addq.w	#8,a4
	bra.s	.fy
.fy0:	add.w	d5,d0
	ble	dc_ret
	addq.w	#8,a4
.fy:	DC_PIX	6,ea_f55e,ea_Cp,0,d6
	DC_REGS	ea_Cp,1,sub
	move.w	a2,dc_Y-ech_vars(a5)
	move.w	dc_c571-ech_vars(a5),d0
	bsr	dc_reg_c
	move.w	dc_Y,d0
	cmp.w	6(a0),d0
	blt	.p_
	beq	.p3e			; Y = y1 : phase 3
	sub.w	6(a0),d0		; Y > y1 : cl - (Y - y1) pixels, depuis y1
	neg.w	d0
	add.w	d7,d0
	ble	dc_ret
	move.b	d0,d7
	move.w	6(a0),d0		; adresse depuis y1
	muls	#ECH_LIGNE,d0
	move.l	ech_cible,a2
	add.l	d0,a2
	move.w	a5,d0
	ext.l	d0
	add.l	d0,a2
	ECH_X2	d0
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
	subq.l	#ECH_BPP,a2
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
	subq.l	#ECH_BPP,a2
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
	subq.l	#ECH_BPP,a2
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

; --- segments (Seg5eD) ---
dec_s5e:
	lea	ech_clip,a0		; tete 5e (en registres)
	move.w	ea_x-ech_vars(a5),a1
	add.w	d1,a1			; X
	move.w	ea_y-ech_vars(a5),a2
	sub.w	d0,a2			; Y
	move.w	a1,dc_X0-ech_vars(a5)
	move.w	a2,dc_Y0-ech_vars(a5)
	move.w	d3,d6
	move.w	d4,d7
	move.b	d3,ea_f55e-ech_vars(a5)	; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)	; f55f = f4a7 + Sp & $ff
	sub.l	a3,a3
	sub.l	a4,a4
	moveq	#0,d5			; larg = xs (+ retenues de dl pendant ys pas) + 1
	move.b	ea_xs-ech_vars(a5),d5
	move.b	ea_ys-ech_vars(a5),d0
	beq.s	.l1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.l:	add.b	d1,d3
	bcc.s	.l2
	addq.w	#1,d5
.l2:	add.b	d2,d4
	bcc.s	.l3
	subq.b	#1,d0
	bgt.s	.l
	bra.s	.l1
.l3:	tst.b	d0
	bgt.s	.l
.l1:	addq.w	#1,d5
	move.w	a1,d0			; X + larg < x0 : entree par la gauche
	add.w	d5,d0
	sub.w	(a0),d0
	bge.s	.g
	neg.w	d0
	move.w	d6,d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	d7,d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d6
	add.w	d2,a1
	move.w	d3,d7
	sub.w	d4,a2
	add.w	d4,a3
	addq.w	#1,a4
.g:	move.w	a2,d0			; Y > y1 : entree par le bas
	sub.w	6(a0),d0
	ble.s	.b
	move.w	d7,d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	add.w	d2,a3
	sub.w	d2,a2
	move.w	d3,d6
	add.w	d4,a1
	addq.w	#8,a4
.b:	move.w	4(a0),d0		; c56f = x1 + 1 - X
	addq.w	#1,d0
	sub.w	a1,d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8) + xs + 1 (16 bits)
	move.w	(a6),d0
	mulu	ea_Cp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55e-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	dc_X0-ech_vars(a5),d0
	move.b	ea_xs-ech_vars(a5),d1
	add.w	d1,d0
	addq.w	#1,d0
	cmp.w	(a0),d0
	blt	dc_ret
	cmp.w	4(a0),d0
	ble.s	.fx
	addq.w	#4,a4
.fx:	move.w	a2,d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - ((n x Sp + f55f) >> 8)
	move.w	(a6),d0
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
	addq.w	#2,a4
.fy:	DC_PIX	9,ea_f55f,ea_Sp,1,d7
	DC_REGS	ea_Sp,0,add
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
	lea	(a2,d0.w*ECH_BPP),a4
	sub.w	d7,d0
	neg.w	d0			; cl - (x0 - X) pixels depuis x0
	DC_LIGNE
	lea	-ECH_LIGNE(a2),a2
.p1a:	add.b	d1,d3
	bcc	.p1a1
	subq.b	#1,d7
	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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
	lea	ech_clip,a0		; tete 5e (en registres)
	move.w	ea_x-ech_vars(a5),a1
	add.w	d1,a1			; X
	move.w	ea_y-ech_vars(a5),a2
	sub.w	d0,a2			; Y
	move.w	a1,dc_X0-ech_vars(a5)
	move.w	a2,dc_Y0-ech_vars(a5)
	move.w	d3,d6
	move.w	d4,d7
	move.b	d3,ea_f55e-ech_vars(a5)	; f55e = f4a6
	move.w	ea_Sp-ech_vars(a5),d0
	add.b	d4,d0
	move.b	d0,ea_f55f-ech_vars(a5)	; f55f = f4a7 + Sp & $ff
	sub.l	a3,a3
	sub.l	a4,a4
	moveq	#0,d5			; haut = ys (+ retenues de dh pendant xs pas) + 1
	move.b	ea_ys-ech_vars(a5),d5
	move.b	ea_xs-ech_vars(a5),d0
	beq.s	.h1
	moveq	#0,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
.h:	add.b	d2,d4
	bcc.s	.h2
	addq.w	#1,d5
.h2:	add.b	d1,d3
	bcc.s	.h3
	subq.b	#1,d0
	bgt.s	.h
	bra.s	.h1
.h3:	tst.b	d0
	bgt.s	.h
.h1:	addq.w	#1,d5
	move.w	(a0),d0			; X < x0 : entree par la gauche
	sub.w	a1,d0
	ble.s	.g
	move.w	d6,d1
	moveq	#0,d2
	move.b	ea_bl-ech_vars(a5),d2
	move.w	d7,d3
	moveq	#0,d4
	move.b	ea_bh-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d6
	add.w	d2,a1
	add.w	d2,a3
	move.w	d3,d7
	sub.w	d4,a2
	addq.w	#1,a4
.g:	move.w	a2,d0			; colonne entierement sous le bas : Y - y1 - haut > 0
	sub.w	6(a0),d0
	ble.s	.b
	sub.w	d5,d0
	ble.s	.b
	move.w	d7,d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	move.w	d6,d3
	moveq	#0,d4
	move.b	ea_bl-ech_vars(a5),d4
	bsr	dc_saut
	move.w	d1,d7
	sub.w	d2,a2
	move.w	d3,d6
	add.w	d4,a1
	add.w	d4,a3
	addq.w	#8,a4
.b:	move.w	4(a0),d0		; c56f = x1 + 1 - X
	addq.w	#1,d0
	sub.w	a1,d0
	ble	dc_ret
	move.w	d0,dc_c56f-ech_vars(a5)
	moveq	#0,d0			; fin en x : X0 + ((n x Cp + f55e) >> 8)
	move.w	(a6),d0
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
	addq.w	#4,a4
.fx:	move.w	a2,d0			; c571 = Y + 1 - y0
	addq.w	#1,d0
	sub.w	2(a0),d0
	ble	dc_ret
	move.w	d0,dc_c571-ech_vars(a5)
	moveq	#0,d0			; fin en y : Y0 - (((n x Sp + f55f) >> 8) + haut)
	move.w	(a6),d0
	mulu	ea_Sp-ech_vars(a5),d0
	moveq	#0,d1
	move.b	ea_f55f-ech_vars(a5),d1
	add.l	d1,d0
	lsr.l	#8,d0
	add.w	d5,d0
	neg.w	d0
	add.w	dc_Y0-ech_vars(a5),d0
	cmp.w	6(a0),d0
	bgt	dc_ret
	cmp.w	2(a0),d0
	bge.s	.fy
	addq.w	#2,a4
.fy:	DC_PIX	9,ea_f55e,ea_Cp,0,d6
	DC_REGS	ea_Cp,1,add
	move.w	a2,dc_bp-ech_vars(a5)	; (Ycur)
	move.w	dc_c571-ech_vars(a5),d0
	btst	#1,dc_dra+1-ech_vars(a5)
	beq.s	.n2
	sub.w	d7,d0			; bord haut : c571 -= cl + 1
	subq.w	#1,d0
	move.w	d0,dc_c571-ech_vars(a5)
	bge.s	.n2
	bsr	dc_reg_c
	bra	.p3e
.n2:	cmp.w	6(a0),a2
	bgt.s	.n3
	bsr	dc_reg_c
	bra	.p2e
.n3:	move.w	6(a0),a2		; Yd = y1
	bsr	dc_reg_c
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
.p1v:	addq.l	#ECH_BPP,a2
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
	addq.l	#ECH_BPP,a2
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
.p3w:	ECH_ECR
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.p3w
.p3v:	addq.l	#ECH_BPP,a2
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
dc_X:		ds.w	1
dc_Y:		ds.w	1
dc_X0:		ds.w	1
dc_Y0:		ds.w	1
dc_dra:		ds.w	1
dc_c56f:	ds.w	1
dc_c571:	ds.w	1
dc_bp:		ds.w	1
dc_k:		ds.b	1
	even
	section	text
