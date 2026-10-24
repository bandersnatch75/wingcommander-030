; echelle_agr.i - agrandissement tourne de SUPERTM.DRV (echelle >= $100, angle hors 0/90/180/270,
; quatre miroirs), au pixel pres (inclus par echelle.i ; 16 bits : la couleur d'un pixel est gardee
; dans a6 ; 8 bits : son index dans l'octet ea_col, pointe par a3). Specification : tools-py/wc/echelle.py
; (_rotation_agrandie, _segments, _colonnes) et agrandi_decoupe.py (traces decoupes).
;
; rot_agrandie : memes variables et meme format d'image que rot_reduite. Chaque pixel de l'image
; devient un petit parallelogramme : segments horizontaux (|cos| < |sin| bruts) ou colonnes vers
; le haut (sinon), dont la longueur et le depart avancent par les octets bruts |cos| et |sin| ;
; d'une ligne de l'image a la suivante, le depart avance de xs, ys pas (accumulateurs 8 bits de
; sin' et cos' = |sin| x s >> 8 et |cos| x s >> 8, sur 16 bits). Huit gestionnaires (table
; ech_agr : signes, boite, boucle A a D, famille de trace 41, 42, 5c, 5e) ; huit routines de
; trace (AGR_SEG, AGR_COL : parametres fixes a l'assemblage).
; Sortie : ech_nboite / ech_boite comme rot_reduite ; image qui deborde du rectangle : traces
; decoupes (echelle_dec.i).

	section	text

rot_agrandie:
	ifeq	ECH_BPP-1
	move.l	#ea_col,ech_palette	; (a3 -> index du pixel courant)
	endc
	clr.w	ech_nboite
	clr.w	ech_manque
	move.l	a0,ev_img
	bsr	ech_gestionnaire	; d0 = angle (0-179), d1 = gestionnaire
	mulu	#ECH_AGR_T,d1
	lea	ech_agr,a5
	add.l	d1,a5
	move.l	ech_trig,a1
	moveq	#0,d1
	move.b	(a1,d0.w),d1		; bl = |cos| brut
	moveq	#0,d2
	move.b	360(a1,d0.w),d2		; bh = |sin| brut
	move.b	d1,ea_bl
	move.b	d2,ea_bh
	cmp.b	d2,d1
	scs	ea_seg			; segments si bl < bh (non signe), colonnes sinon
	move.w	ech_s,d3
	mulu	d3,d1
	lsr.l	#8,d1			; Cp = bl x s >> 8 (16 bits)
	mulu	d3,d2
	lsr.l	#8,d2			; Sp
	move.w	d1,ea_Cp
	move.w	d2,ea_Sp
	move.w	4(a0),d3		; T = haut
	move.w	d3,d4
	mulu	d2,d4
	lsr.l	#8,d4			; tS = T x Sp >> 8
	move.w	d3,d5
	mulu	d1,d5
	lsr.l	#8,d5			; tC
	move.w	2(a0),d3		; G = gauche
	move.w	d3,ev_ga
	move.w	d3,d6
	mulu	d1,d6
	lsr.l	#8,d6			; gC
	move.w	d3,d7
	mulu	d2,d7
	lsr.l	#8,d7			; gS
	move.w	2(a0),d3
	add.w	(a0),d3
	addq.w	#1,d3
	move.w	d3,ea_Wn		; Wn = gauche + droite + 1
	move.w	4(a0),d0
	add.w	6(a0),d0
	addq.w	#1,d0
	move.w	d0,ea_Hn		; Hn = haut + bas + 1
	mulu	d1,d0			; hb = (Hn x Cp + Wn x Sp + 255) >> 8
	move.w	d3,d1
	mulu	d2,d1
	add.l	d1,d0
	add.l	#255,d0
	lsr.l	#8,d0
	move.w	d0,ev_hb
	move.w	ea_Hn,d0		; lb = (Hn x Sp + Wn x Cp + 255) >> 8
	mulu	ea_Sp,d0
	move.w	ea_Wn,d1
	mulu	ea_Cp,d1
	add.l	d1,d0
	add.l	#255,d0
	lsr.l	#8,d0
	move.w	d0,ev_lb
	; coin de depart : bx = x +- tS +- gC, bp = y +- tC +- gS
	move.b	(a5)+,d0
	ext.w	d0
	muls	d0,d4
	move.b	(a5)+,d0
	ext.w	d0
	muls	d0,d6
	move.w	ech_x,d0
	add.w	d4,d0
	add.w	d6,d0
	move.w	d0,ev_bx
	move.b	(a5)+,d1
	ext.w	d1
	muls	d1,d5
	move.b	(a5)+,d1
	ext.w	d1
	muls	d1,d7
	move.w	ech_y,d1
	add.w	d5,d1
	add.w	d7,d1
	move.w	d1,ev_bp
	; boite : ancre decalee de +- (m16(P, Q) + 1) sur x ou y
	move.b	(a5)+,d4		; sur x (1) / y (0)
	move.b	(a5)+,d5		; signe
	ext.w	d5
	move.w	ea_Hn,d2		; P : Hn (0) / Wn (1)
	tst.b	(a5)+
	beq.s	.p
	move.w	ea_Wn,d2
.p:	move.w	ea_Cp,d3		; Q : Cp (0) / Sp (1)
	tst.b	(a5)+
	beq.s	.q
	move.w	ea_Sp,d3
.q:	mulu	d3,d2
	lsr.l	#8,d2
	addq.w	#1,d2
	muls	d5,d2
	tst.b	d4
	beq.s	.dy
	add.w	d2,d0
	bra.s	.bo
.dy:	add.w	d2,d1
.bo:	move.w	d0,d2
	tst.b	(a5)+
	bpl.s	.bx
	sub.w	ev_lb,d0
	bra.s	.bx2
.bx:	add.w	ev_lb,d2
.bx2:	move.w	d1,d3
	tst.b	(a5)+
	bpl.s	.by
	sub.w	ev_hb,d1
	bra.s	.by2
.by:	add.w	ev_hb,d3
.by2:	tst.w	ech_seule
	bne	ech_brute_rend
	bsr	ech_boite_rect		; rejet (Z = 0 : rien) / decoupe (d4) / ech_boite
	bne	.fin
	move.b	(a5)+,d0		; boucle des lignes (0 a 3 : A a D)
	ext.w	d0
	move.b	(a5)+,d1		; famille de trace (0 a 3 : 41, 42, 5c, 5e)
	ext.w	d1
	add.w	d1,d1			; routine : famille x 2 + colonnes
	tst.b	ea_seg
	bne.s	.r
	addq.w	#1,d1
.r:	lea	agr_routines,a1
	tst.w	d4
	beq.s	.r2
	lea	dec_routines,a1		; image qui deborde : trace decoupe
.r2:	move.l	(a1,d1.w*4),d1
	bne.s	.r3
	move.w	#1,ech_manque		; (trace decoupe pas encore ecrit)
	bra	.fin
.r3:	move.l	d1,ea_rout
	; boucle A (avant, -1, +1), B (apres, +1, -1), C (avant si bl < bh, -1, -1), D (avant si
	; bl >= bh, +1, +1 ; et y de depart - 1 si bl >= bh)
	lea	agr_boucles,a1
	lsl.w	#2,d0
	add.w	d0,a1
	move.b	(a1)+,d2		; avant : 1 oui, 2 si bl < bh, 3 si bl >= bh, 0 non
	move.b	(a1)+,d3
	ext.w	d3
	move.w	d3,ea_mvx
	move.b	(a1)+,d3
	ext.w	d3
	move.w	d3,ea_mvy
	move.w	ev_bp,d3
	cmp.b	#3,d2
	bne.s	.av
	tst.b	ea_seg
	bne.s	.av
	subq.w	#1,d3			; (D, bl >= bh)
.av:	move.w	d3,ea_y
	move.w	ev_bx,ea_x
	moveq	#1,d3
	cmp.b	#1,d2
	beq.s	.av2
	moveq	#0,d3
	cmp.b	#2,d2
	bne.s	.av1
	tst.b	ea_seg
	sne	d3
	bra.s	.av2
.av1:	cmp.b	#3,d2
	bne.s	.av2
	tst.b	ea_seg
	seq	d3
.av2:	move.b	d3,ea_avant
	; lignes de l'image (variables par a5)
	lea	ech_vars,a5
	move.l	ev_img-ech_vars(a5),a0
	lea	8(a0),a1
	move.l	a1,ea_segp-ech_vars(a5)
	move.w	4(a0),d0
	neg.w	d0
	move.w	d0,ea_r-ech_vars(a5)			; r = -haut
	move.w	4(a0),d0
	add.w	6(a0),d0
	addq.w	#1,d0
	move.w	d0,ea_nlig-ech_vars(a5)
	clr.b	ea_accx-ech_vars(a5)
	clr.b	ea_accy-ech_vars(a5)
.rang:	move.w	ea_Sp-ech_vars(a5),d0		; xs = (Sp >> 8) + retenue de accx += Sp & $ff
	add.b	d0,ea_accx-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_xs-ech_vars(a5)
	move.w	ea_Cp-ech_vars(a5),d0		; ys de meme avec Cp
	add.b	d0,ea_accy-ech_vars(a5)
	scs	d1
	neg.b	d1
	lsr.w	#8,d0
	add.b	d1,d0
	move.b	d0,ea_ys-ech_vars(a5)
	tst.b	ea_avant-ech_vars(a5)
	beq.s	.tr
	bsr	agr_avance
.tr:	move.b	ea_xs-ech_vars(a5),d0
	or.b	ea_ys-ech_vars(a5),d0
	beq.s	.lsuiv			; xs = ys = 0 : ligne non tracee
.sg:	move.l	ea_segp-ech_vars(a5),a6		; segments de la ligne r
	move.w	(a6),d0
	beq.s	.lsuiv
	move.w	4(a6),d1
	cmp.w	ea_r-ech_vars(a5),d1
	bgt.s	.lsuiv
	blt.s	.saute
	bsr	agr_segment
	lea	ech_vars,a5
	move.l	ea_segp-ech_vars(a5),a6
	move.w	(a6),d0
.saute:	addq.w	#1,d0
	and.w	#-2,d0
	lea	6(a6,d0.w),a6
	move.l	a6,ea_segp-ech_vars(a5)
	bra.s	.sg
.lsuiv:	addq.w	#1,ea_r-ech_vars(a5)
	subq.w	#1,ea_nlig-ech_vars(a5)
	beq.s	.fin
	tst.b	ea_avant-ech_vars(a5)
	bne	.rang
	bsr	agr_avance
	bra	.rang
.fin:	rts

; depart de la ligne : x += mvx x xs, y += mvy x ys
agr_avance:
	moveq	#0,d0
	move.b	ea_xs-ech_vars(a5),d0
	tst.w	ea_mvx-ech_vars(a5)
	bpl.s	.x
	neg.w	d0
.x:	add.w	d0,ea_x-ech_vars(a5)
	moveq	#0,d0
	move.b	ea_ys-ech_vars(a5),d0
	tst.w	ea_mvy-ech_vars(a5)
	bpl.s	.y
	neg.w	d0
.y:	add.w	d0,ea_y-ech_vars(a5)
	rts

; Un segment de l'image (a6) : depart X, Y, fractions, puis la routine de trace (ea_rout).
agr_segment:
	move.w	2(a6),d0
	add.w	ev_ga-ech_vars(a5),d0		; c0 (16 bits)
	mulu	ech_s-ech_vars(a5),d0
	lsr.l	#8,d0			; u = c0 x s >> 8 (16 bits)
	move.w	d0,d1
	moveq	#0,d2
	move.b	ea_bh-ech_vars(a5),d2
	mulu	d2,d0			; t = u x bh
	moveq	#0,d4
	move.b	d0,d4			; f4a7
	lsr.l	#8,d0			; (16 bits)
	move.b	ea_bl-ech_vars(a5),d2
	mulu	d2,d1			; t = u x bl
	moveq	#0,d3
	move.b	d1,d3			; f4a6 (dl)
	lsr.l	#8,d1
	move.l	ea_rout-ech_vars(a5),a0
	jmp	(a0)			; (d0, d1 : decalages en y, en x ; signes par la routine)

; Routine "segments" (horizontaux vers la droite, une ligne d'ecran apres l'autre) : \1 sgx,
; \2 sgy (decalage de depart), \3 ah de depart (1 : octet haut de X, 0 : f4a7), \4 ops de
; l'initialisation (+1 / -1), \5 arret (0 : jne, 1 : jg), \6 ch de depart (0 : f4a7, 1 : le
; compteur), \7 dy, \8 dx, \9 cl en boucle B.
; Registres : d1 = bl, d2 = bh, d3 = dl, d4 = ch, d5 = dh, d6 = ah, d7 = cl, a1 = pixels,
; a2 = (X, Y), a3 = palette, a6 = couleur.
; Pixel suivant en registres (les phases ne se servent que des octets bas de d1, d2, d3) : mot
; haut de d1 = f55x (octet haut) : partie entiere de Sp / Cp (octet bas) ; mot haut de d3 = partie
; fractionnaire << 8 ; mot haut de d2 = -n. \1 = ea_Sp / ea_Cp, \2 = ea_f55f / ea_f55e (a5 = base).
; Modifie d0.
DC_PREP	macro
	move.w	\1-ech_vars(a5),d0
	swap	d3
	move.w	d0,d3
	lsl.w	#8,d3
	swap	d3
	swap	d1
	move.b	\2-ech_vars(a5),d1
	lsl.w	#8,d1
	lsr.w	#8,d0
	move.b	d0,d1
	swap	d1
	swap	d2
	move.w	ea_n-ech_vars(a5),d2
	neg.w	d2
	swap	d2
	endm

; f55x += fraction ; d0.b = partie entiere + retenue ; n -= 1 (N = 1 : encore > 0)
DC_PAS	macro
	addq.l	#1,a1
	swap	d1
	swap	d3
	add.w	d3,d1
	scs	d0
	swap	d3
	neg.b	d0
	add.b	d1,d0
	swap	d1
	add.l	#$10000,d2
	endm

AGR_SEG	macro
	dc.w	$6000,.de\@-*		; bra.w .de (taille imposee : routine + 4 = reprise par un trace
	dc.w	$6000,.re\@-*		; decoupe, registres courants) ; bra.w .re
.de\@:	move.w	ea_x-ech_vars(a5),d5
	ifgt	\1
	add.w	d1,d5			; X
	else
	sub.w	d1,d5
	endc
	move.w	ea_y-ech_vars(a5),d6
	ifgt	\2
	add.w	d0,d6			; Y
	else
	sub.w	d0,d6
	endc
	lea	6(a6),a1
	move.w	(a6),ea_n-ech_vars(a5)
	move.w	d6,d7
	muls	#ECH_LIGNE,d7
	move.l	ech_cible-ech_vars(a5),a2
	add.l	d7,a2
	move.w	d5,d7
	ext.l	d7
	add.l	d7,a2
	ECH_X2	d7			; (X, Y)
	move.l	ech_palette-ech_vars(a5),a3
	move.w	ea_Sp-ech_vars(a5),d0		; f55f = f4a7 + Sp & $ff, c559 = Sp >> 8 + retenue
	move.b	d4,ea_f55f-ech_vars(a5)
	add.b	d0,ea_f55f-ech_vars(a5)
	scs	d7
	neg.b	d7
	lsr.w	#8,d0
	add.b	d0,d7
	move.b	d7,ea_c559-ech_vars(a5)
	ifne	\3
	move.w	d5,d6
	lsr.w	#8,d6			; ah = octet haut de X (reste de registre de l'original)
	else
	move.b	d4,d6			; ah = f4a7
	endc
	move.b	d3,d5			; dh = dl
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	moveq	#0,d7
	move.b	ea_xs-ech_vars(a5),d7		; cl
	move.b	ea_ys-ech_vars(a5),d0		; compteur
	beq.s	.ii\@
.i\@:
	ifgt	\4
	add.b	d1,d5			; dh += bl
	else
	sub.b	d1,d5
	endc
	bcc.s	.i1\@
	addq.b	#1,d7
.i1\@:
	ifgt	\4
	add.b	d2,d6			; ah += bh
	else
	sub.b	d2,d6
	endc
	bcc.s	.i2\@
	subq.b	#1,d0
	ifeq	\5
	bne.s	.i\@
	else
	bgt.s	.i\@
	endc
	bra.s	.ii\@
.i2\@:
	ifne	\5
	tst.b	d0
	bgt.s	.i\@
	else
	bra.s	.i\@
	endc
.ii\@:
	ifne	\6
	move.b	d0,d4			; ch = compteur
	endc
	move.b	ea_c559-ech_vars(a5),d0
	ext.w	d0			; -c55x dans le mot haut de d7 (cl n'y utilise que l'octet bas)
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	DC_PREP	ea_Sp,ea_f55f
.re\@:	tst.l	d7
	bmi.s	.px\@
	bra.s	.su\@
.px\@:	moveq	#0,d0
	move.b	(a1),d0
	ECH_COUL6		; couleur
.li\@:	move.l	a2,a4			; cl pixels a droite
	moveq	#0,d0
	move.b	d7,d0
	subq.w	#1,d0
	bmi.s	.v\@
.w\@:	ECH_ECRP
	dbra	d0,.w\@
.v\@:	lea	\7*ECH_LIGNE(a2),a2	; Y += dy
.a\@:	add.b	d1,d3			; dl += bl
	bcc.s	.a1\@
	ifgt	\8
	subq.b	#1,d7			; cl -= dx, X += dx
	addq.l	#ECH_BPP,a2
	else
	addq.b	#1,d7
	subq.l	#ECH_BPP,a2
	endc
.a1\@:	add.b	d2,d4			; ch += bh
	bcc.s	.a\@
.b\@:	add.b	d1,d5			; dh += bl
	bcc.s	.b1\@
	ifgt	\9
	addq.b	#1,d7
	else
	subq.b	#1,d7
	endc
.b1\@:	add.b	d2,d6			; ah += bh
	bcc.s	.b\@
	add.l	#$10000,d7		; c559 -= 1
	bmi.s	.li\@
.su\@:	DC_PAS				; pixel suivant (c559 = Sp >> 8 + retenue)
	bpl.s	.f\@
	tst.b	d0
	beq.s	.su\@
	ext.w	d0			; -c55x dans le mot haut de d7 (cl n'y utilise que l'octet bas)
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	bra.s	.px\@
.f\@:	rts
	endm

; Routine "colonnes" (verticales vers le haut, une colonne apres l'autre) : \1 sgx, \2 sgy, \3 ops
; de l'initialisation, \4 arret (0 : jne, 1 : jg), \5 dx, \6 dyA (retenue de ch : cl et y),
; \7 cl en boucle B. Registres comme AGR_SEG.
AGR_COL	macro
	dc.w	$6000,.de\@-*		; bra.w .de (taille imposee : routine + 4 = reprise par un trace
	dc.w	$6000,.re\@-*		; decoupe, registres courants) ; bra.w .re
.de\@:	move.w	ea_x-ech_vars(a5),d5
	ifgt	\1
	add.w	d1,d5
	else
	sub.w	d1,d5
	endc
	move.w	ea_y-ech_vars(a5),d6
	ifgt	\2
	add.w	d0,d6
	else
	sub.w	d0,d6
	endc
	lea	6(a6),a1
	move.w	(a6),ea_n-ech_vars(a5)
	move.w	d6,d7
	muls	#ECH_LIGNE,d7
	move.l	ech_cible-ech_vars(a5),a2
	add.l	d7,a2
	move.w	d5,d7
	ext.l	d7
	add.l	d7,a2
	ECH_X2	d7
	move.l	ech_palette-ech_vars(a5),a3
	move.w	ea_Cp-ech_vars(a5),d0		; f55e = dl + Cp & $ff, c558 = Cp >> 8 + retenue
	move.b	d3,ea_f55e-ech_vars(a5)
	add.b	d0,ea_f55e-ech_vars(a5)
	scs	d7
	neg.b	d7
	lsr.w	#8,d0
	add.b	d0,d7
	move.b	d7,ea_c558-ech_vars(a5)
	move.b	d4,d6			; ah = f4a7
	move.b	d3,d5			; dh = dl
	move.b	ea_bl-ech_vars(a5),d1
	move.b	ea_bh-ech_vars(a5),d2
	moveq	#0,d7
	move.b	ea_ys-ech_vars(a5),d7		; cl
	move.b	ea_xs-ech_vars(a5),d0		; compteur
	beq.s	.ii\@
.i\@:
	ifgt	\3
	add.b	d2,d6			; ah += bh
	else
	sub.b	d2,d6
	endc
	bcc.s	.i1\@
	addq.b	#1,d7
.i1\@:
	ifgt	\3
	add.b	d1,d5			; dh += bl
	else
	sub.b	d1,d5
	endc
	bcc.s	.i2\@
	subq.b	#1,d0
	ifeq	\4
	bne.s	.i\@
	else
	bgt.s	.i\@
	endc
	bra.s	.ii\@
.i2\@:
	ifne	\4
	tst.b	d0
	bgt.s	.i\@
	else
	bra.s	.i\@
	endc
.ii\@:	move.b	ea_c558-ech_vars(a5),d0		; (ch = f4a7 : d4)
	ext.w	d0			; -c55x dans le mot haut de d7 (cl n'y utilise que l'octet bas)
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	DC_PREP	ea_Cp,ea_f55e
.re\@:	tst.l	d7
	bmi.s	.px\@
	bra.s	.su\@
.px\@:	moveq	#0,d0
	move.b	(a1),d0
	ECH_COUL6
.co\@:	move.l	a2,a4			; colonne vers le haut : cl pixels (au moins 1)
	moveq	#0,d0
	move.b	d7,d0
	beq.s	.un\@
	cmp.w	#128,d0			; (dec / jg de l'original : cl pixels pour 1 a 128, sinon 1)
	bls.s	.n\@
.un\@:	moveq	#1,d0
.n\@:	subq.w	#1,d0
.w\@:	ECH_ECR
	lea	-ECH_LIGNE(a4),a4
	dbra	d0,.w\@
	ifgt	\5
	addq.l	#ECH_BPP,a2			; X += dx
	else
	subq.l	#ECH_BPP,a2
	endc
.a\@:	add.b	d2,d4			; ch += bh
	bcc.s	.a1\@
	ifgt	\6
	addq.b	#1,d7			; cl += dyA, Y += dyA
	lea	ECH_LIGNE(a2),a2
	else
	subq.b	#1,d7
	lea	-ECH_LIGNE(a2),a2
	endc
.a1\@:	add.b	d1,d3			; dl += bl
	bcc.s	.a\@
.b\@:	add.b	d2,d6			; ah += bh
	bcc.s	.b1\@
	ifgt	\7
	addq.b	#1,d7
	else
	subq.b	#1,d7
	endc
.b1\@:	add.b	d1,d5			; dh += bl
	bcc.s	.b\@
	add.l	#$10000,d7		; c558 -= 1
	bmi.s	.co\@
.su\@:	DC_PAS
	bpl.s	.f\@
	tst.b	d0
	ble.s	.su\@
	ext.w	d0			; -c55x dans le mot haut de d7 (cl n'y utilise que l'octet bas)
	neg.w	d0
	swap	d7
	move.w	d0,d7
	swap	d7
	bra.s	.px\@
.f\@:	rts
	endm

agr_s41:	AGR_SEG	1,1,1,1,0,0,1,1,1
agr_c41:	AGR_COL	1,1,-1,0,1,1,-1
agr_s42:	AGR_SEG	-1,-1,0,-1,1,1,-1,-1,-1
agr_c42:	AGR_COL	-1,-1,1,1,-1,-1,1
agr_s5c:	AGR_SEG	-1,1,0,-1,1,0,1,-1,-1
agr_c5c:	AGR_COL	-1,1,-1,0,-1,1,-1
agr_s5e:	AGR_SEG	1,-1,0,1,1,0,-1,1,1
agr_c5e:	AGR_COL	1,-1,1,0,1,-1,1

	section	data
agr_routines:
	dc.l	agr_s41,agr_c41,agr_s42,agr_c42,agr_s5c,agr_c5c,agr_s5e,agr_c5e
; boucles A a D : avant (1 oui, 0 non, 2 si bl < bh, 3 si bl >= bh), mvx, mvy, (bourrage)
agr_boucles:
	dc.b	1,-1,1,0, 0,1,-1,0, 2,-1,-1,0, 3,1,1,0
; gestionnaires (comme ech_gest, avec tS, gC, tC, gS, Hn / Wn, Cp / Sp) ; boucle ; famille
ECH_AGR_T	equ	12
ech_agr:
	dc.b	1,-1,-1,-1,	1,-1,0,1,	1,1,	0,0	; f43, A, 41
	dc.b	1,1,-1,1,	0,-1,1,1,	-1,1,	0,1	; fdf, A, 42
	dc.b	-1,-1,1,-1,	0,-1,0,0,	1,1,	1,0	; 107d, B, 41
	dc.b	-1,1,1,1,	1,1,0,1,	-1,-1,	1,1	; 1119, B, 42
	dc.b	1,1,1,-1,	0,-1,0,0,	-1,1,	2,2	; 127c, C, 5c
	dc.b	1,-1,1,1,	1,1,1,0,	-1,-1,	2,3	; 131a, C, 5e
	dc.b	-1,1,-1,-1,	1,1,0,1,	-1,1,	3,2	; 13b6, D, 5c
	dc.b	-1,-1,-1,1,	0,-1,1,1,	1,1,	3,3	; 1450, D, 5e
	even

	section	bss
ea_rout:	ds.l	1
ea_segp:	ds.l	1
ea_Cp:		ds.w	1
ea_Sp:		ds.w	1
ea_Hn:		ds.w	1
ea_Wn:		ds.w	1
ea_x:		ds.w	1
ea_y:		ds.w	1
ea_mvx:		ds.w	1
ea_mvy:		ds.w	1
ea_r:		ds.w	1
ea_nlig:	ds.w	1
ea_n:		ds.w	1
ea_bl:		ds.b	1
ea_bh:		ds.b	1
ea_seg:		ds.b	1
ea_avant:	ds.b	1
ea_accx:	ds.b	1
ea_accy:	ds.b	1
ea_xs:		ds.b	1
ea_ys:		ds.b	1
ea_f55f:	ds.b	1
ea_c559:	ds.b	1
ea_f55e:	ds.b	1
ea_c558:	ds.b	1
ea_col:		ds.b	1		; index du pixel courant (8 bits)
	even
	section	text

	include	"echelle_dec.i"
