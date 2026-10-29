; autopilot.i - pilote automatique (touche A ; overlay 10C4 : 0x210be ; modele : ia.F_210be)
; Refuse (message) pres du point de navigation, d'un ennemi ou dans un champ d'asteroides (0x21c4e) ;
; sinon les vaisseaux de l'equipe 0 suivent le joueur (pres de lui : places en formation ou en file),
; les autres attendent ; vue exterieure 0xC pendant 120 pas montres (crochet_image), puis saut par
; bonds de 400 vers le point choisi jusqu'a 1 000 du point, un champ, un ennemi a moins de 4 000 ou
; une nouvelle vague (0x45299) ; vitesse de croisiere commune, vue du cockpit. Avec AFFICHAGE.

	section	text

; d0.w = s : vitesse = avant x consigne (0x2d20f).
F_2d20f:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	OV	O_FRONT,d4,a0,d0
	OV	O_SPEED,d4,a1,d0
	bsr	v_copy
	move.l	a1,a0
	OL	O_SETPOINT,d4,d0
	bsr	v_times
	movem.l	(sp)+,d4/a2
	rts

; d0.w = s, d1.w = v : consigne v (entier), vitesse en consequence (0x20fb7).
F_20fb7:
	ext.l	d1
	asl.l	#8,d1
	move.w	d0,-(sp)
	OLS	O_SETPOINT,d0,d1,d2
	move.w	(sp)+,d0
	bra	F_2d20f

; d0.w = s -> d0 = 1 si s est un ailier du joueur (chef C960 = 0) (0x20f99).
ap_wingman:
	cmp.w	#-1,d0
	beq.s	.n
	add.w	d0,d0
	tst.w	O_LEADER(a5,d0.w)
	bne.s	.n
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; d0.w = objet, d1.w = x, d2.w = y, d3.w = z, a1 = sortie : position de l'objet + x droite + y haut +
; z avant (axes normalises, 0x26cfa).
F_26cfa:
	movem.l	d4-d7/a2-a3,-(sp)
	move.w	d0,d4
	movem.w	d1-d3,-(sp)
	move.l	a1,a3
	OV	O_POS,d4,a0,d0
	bsr	v_copy
	lea	O_RIGHT,a2
	moveq	#3-1,d5
.a:	move.w	(sp)+,d0
	tst.w	d0
	beq.s	.n
	move.w	d4,d1
	muls	#12,d1
	lea	(a5,d1.l),a1
	add.l	a2,a1
	move.l	a3,a0
	bsr	v_shift
.n:	lea	O_TOP-O_RIGHT(a2),a2
	dbra	d5,.a
	movem.l	(sp)+,d4-d7/a2-a3
	rts

; d0.w = s, a0 = rang (mot) : place de s pendant le saut (0x20fe0) : un ailier du joueur a sa place
; dans la formation (C1FA + 6 s) ; les autres en file derriere, alternes a +-650, decales vers le haut
; s'ils genent l'ailier (662C).
F_20fe0:
	movem.l	d4-d7/a2,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	bsr	ap_wingman
	tst.w	d0
	beq.s	.f1
	move.w	d4,d0
	mulu	#6,d0
	move.w	$c1fa(a5,d0.l),d1
	move.w	$c1fc(a5,d0.l),d2
	move.w	$c1fe(a5,d0.l),d3
	bra.s	.p
.f1:	addq.w	#1,(a2)
	move.w	#$28a,d5		; x
	btst	#0,1(a2)
	bne.s	.x
	move.w	#-$28a,d5
.x:	move.w	(a2),d0
	cmp.w	$704(a5),d0
	bne.s	.x2
	moveq	#0,d5
.x2:	moveq	#0,d6			; y
	move.w	(a2),d0
	asr.w	#1,d0
	cmp.w	#1,d0
	bge.s	.z
	moveq	#1,d0
.z:	muls	#-$708,d0
	move.w	d0,d7			; z
	move.w	G_WINGMAN(a5),d1
	cmp.w	#-1,d1
	beq.s	.q
	mulu	#6,d1
	move.w	$c1fe(a5,d1.l),d0
	sub.w	d7,d0
	bpl.s	.ab
	neg.w	d0
.ab:	move.w	d4,d1
	add.w	d1,d1
	move.w	O_RADIUS(a5,d1.w),d2
	move.w	G_WINGMAN(a5),d1
	add.w	d1,d1
	add.w	O_RADIUS(a5,d1.w),d2
	cmp.w	d2,d0
	bge.s	.q
	move.w	#$1f4,d6
.q:	move.w	d5,d1
	move.w	d6,d2
	move.w	d7,d3
.p:	OV	O_POS,d4,a1,d0
	moveq	#0,d0
	bsr	F_26cfa
	movem.l	(sp)+,d4-d7/a2
	rts

; d0.w = vue, d1.w = objet, d2.w = n : vue imposee, puis n pas montres (0x5515, 0x6ca0, crochet_image)
; (0x20f70).
F_20f70:
	move.l	d4,-(sp)
	move.w	d2,d4
	sf	disp_skip		; (images de la cinematique toutes dessinees)
	bsr	F_2a1a4
	bra.s	.t
.l:	bsr	F_5515
	bsr	F_6ca0
	move.l	hook_image,d0
	beq.s	.t
	move.l	d0,a0
	jsr	(a0)
.t:	dbra	d4,.l
	move.l	(sp)+,d4
	rts

; d0.w = i, d1.w = r -> d0 = 1 si un vaisseau de l'equipe 1 est a moins de r de i (0x21bfa).
ap_21bfa:
	movem.l	d4-d6,-(sp)
	move.w	d0,d5
	move.w	d1,d6
	moveq	#0,d4
.s:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$c,O_TYPE(a5,d0.w)
	blt.s	.n
	cmp.w	#1,O_TEAM(a5,d0.w)
	bne.s	.n
	OV	O_POS,d5,a0,d0
	OV	O_POS,d4,a1,d0
	move.w	d6,d0
	bsr	a_in
	tst.w	d0
	bne.s	.f
.n:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.s
	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d6
	rts

; a0, a1 = vecteurs egaux ? (0x26ec9) -> Z = 1 si oui. Modifie d0.
ap_equal:
	move.l	(a0),d0
	cmp.l	(a1),d0
	bne.s	.f
	move.l	4(a0),d0
	cmp.l	4(a1),d0
	bne.s	.f
	move.l	8(a0),d0
	cmp.l	8(a1),d0
.f:	rts

AP_TARGET	equ	-12		; (variables locales de F_210be)
AP_STEP		equ	-24
AP_FOLLOW		equ	-34		; 10 octets
AP_ROW		equ	-36
AP_D0		equ	-38		; distance du joueur a la cible au depart
AP_AC		equ	-40
AP_RESTORE	equ	-42
AP_V		equ	-44

; Pilote automatique (0x210be).
F_210be:
	ENTER_L 44
	move.w	$ac(a5),AP_AC(a6)
	move.b	$c684(a5),d0
	ext.w	d0
	move.b	$c462(a5,d0.w),d0
	ext.w	d0
	muls	#$19,d0
	lea	$d263(a5,d0.l),a0
	lea	AP_TARGET(a6),a1
	bsr	v_copy
	moveq	#1,d0			; (refus : message)
	bsr	auto_21c4e_msg
	tst.w	d0
	beq	.over
	move.w	#1,AP_RESTORE(a6)	; vaisseaux restes en arriere rendus, sauf pres de la vague
	move.w	$c178(a5),d0
	mulu	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	a_tmp,a1
	bsr	v_copy
	move.b	$660d(a5),d0
	ext.w	d0
	muls	#$19,d0
	lea	$d263(a5,d0.l),a0
	bsr	v_minus			; (a_tmp = point de la vague - point choisi)
	lea	a_tmp,a0
	bsr	m_long
	bsr	en_word
	move.w	$c178(a5),d1
	mulu	#$4d,d1
	move.w	$68a7(a5,d1.l),d1
	add.w	#$19,d1
	cmp.w	d1,d0
	bge.s	.r1
	clr.w	AP_RESTORE(a6)
.r1:	bsr	F_304a9
	move.l	#$83f6,d0
	bsr	call_display
	clr.w	$704(a5)
	moveq	#0,d4			; vaisseaux qui suivent le joueur
.s1:	clr.b	AP_FOLLOW(a6,d4.w)
	OLS	O_SETPOINT,d4,#0,d0
	OV	O_SPEED,d4,a0,d0
	bsr	v_zero
	move.w	d4,d5
	add.w	d5,d5
	cmp.w	#$c,O_TYPE(a5,d5.w)
	blt	.s1n
	cmp.w	#9,O_STATE(a5,d5.w)
	beq	.s1n
	tst.w	O_TEAM(a5,d5.w)
	bne	.s1n
	move.w	$c974(a5,d5.w),d0
	bsr	F_315db
	tst.w	d0
	beq.s	.s1r
	move.w	d4,d0
	move.w	#$2710,d1
	bsr	ap_21bfa
	tst.w	d0
	bne.s	.s1n
	st	AP_FOLLOW(a6,d4.w)
	clr.w	O_AIMED_R(a5,d5.w)
	clr.w	$d1ac(a5,d5.w)
	clr.w	O_AIMED_T(a5,d5.w)
	clr.w	$bf42(a5,d5.w)
	clr.w	O_AIMED_L(a5,d5.w)
	clr.w	$bd9a(a5,d5.w)
	move.w	#-1,O_STATE(a5,d5.w)
	tst.w	d4
	beq.s	.s1n
	cmp.w	G_WINGMAN(a5),d4
	beq.s	.s1n
	addq.w	#1,$704(a5)
	bra.s	.s1n
.s1r:	tst.w	AP_RESTORE(a6)
	beq.s	.s1n
	move.w	d4,d0
	bsr	F_286e6
.s1n:	addq.w	#1,d4
	cmp.w	#10,d4
	blt	.s1
	moveq	#0,d0			; cap sur la cible, consigne 60
	lea	AP_TARGET(a6),a0
	bsr	F_27de1
	move.w	d0,AP_D0(a6)
	moveq	#0,d0
	lea	AP_TARGET(a6),a0
	bsr	p_orient
	moveq	#0,d0
	moveq	#$3c,d1
	bsr	F_20fb7
	move.b	#1,AP_FOLLOW(a6)
	clr.w	AP_ROW(a6)
	moveq	#1,d4
.s2:	cmp.b	#-1,AP_FOLLOW(a6,d4.w)
	bne	.s2n
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	move.w	d0,d6
	move.w	d4,d0
	bsr	ap_wingman
	move.w	d0,d5			; ailier du joueur
	OV	$ca6a,d4,a0,d0		; point du vaisseau = cible ?
	lea	AP_TARGET(a6),a1
	bsr	ap_equal
	seq	d7
	moveq	#1,d0
	cmp.w	#$4e20,d6
	ble.s	.s2p
	tst.w	d5			; loin : ailier 1, sinon 2 (meme cible) ou 3
	bne.s	.s2m
	moveq	#2,d0
	tst.b	d7
	bne.s	.s2m
	moveq	#3,d0
	bra.s	.s2m
.s2p:	tst.w	d5			; pres : ailier ou meme cible 1, sinon 3
	bne.s	.s2m
	tst.b	d7
	bne.s	.s2m
	moveq	#3,d0
.s2m:	move.b	d0,AP_FOLLOW(a6,d4.w)
	cmp.b	#1,d0
	bne.s	.s2n
	move.w	d4,d0
	lea	AP_ROW(a6),a0
	bsr	F_20fe0
	moveq	#0,d0
	move.w	d4,d1
	bsr	F_27bc4
	move.w	d4,d0			; consigne et vitesse du joueur
	lsl.w	#2,d0
	move.l	O_SETPOINT(a5),O_SETPOINT(a5,d0.w)
	lea	O_SPEED(a5),a0
	OV	O_SPEED,d4,a1,d0
	bsr	v_copy
.s2n:	addq.w	#1,d4
	cmp.w	#10,d4
	blt	.s2
	move.w	#4,$ac(a5)		; vue exterieure, 120 pas montres
	moveq	#$c,d0
	moveq	#0,d1
	moveq	#$78,d2
	bsr	F_20f70
	lea	AP_STEP(a6),a0
	bsr	v_zero
.b:	cmp.w	#4,$ac(a5)		; saut par bonds de 400
	bne	.e
	lea	AP_TARGET(a6),a0
	lea	AP_STEP(a6),a1
	bsr	v_copy
	lea	O_POS(a5),a0
	bsr	v_minus
	lea	AP_STEP(a6),a0
	movem.l	d1-d7,-(sp)
	bsr	flight_normalise
	movem.l	(sp)+,d1-d7
	lea	AP_STEP(a6),a0
	move.l	#$19000,d0
	bsr	v_times
	lea	AP_STEP(a6),a0
	lea	O_POS(a5),a1
	bsr	v_plus
	bsr	F_6e09
	bsr	F_49196
	moveq	#0,d0
	lea	AP_TARGET(a6),a0
	bsr	F_27de1
	move.w	d0,d5			; distance a la cible
	move.w	#$7fff,d6		; ennemi le plus proche (vaisseau qui ne suit pas)
	moveq	#0,d4
.p:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$c,O_TYPE(a5,d0.w)
	blt.s	.pn
	tst.b	AP_FOLLOW(a6,d4.w)
	bne.s	.pn
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	d6,d0
	bge.s	.pn
	move.w	d0,d6
.pn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.p
	cmp.w	#$3e8,d5
	blo.s	.stop
	tst.w	$c362(a5)
	bne.s	.stop
	cmp.w	#$fa0,d6
	blt.s	.stop
	moveq	#1,d0
	bsr	F_45299
	tst.w	d0
	beq	.b
.stop:	move.w	AP_AC(a6),$ac(a5)
	bra	.b
.e:	lea	AP_STEP(a6),a0		; dernier bond annule
	lea	O_POS(a5),a1
	bsr	v_minus
	move.w	$ae60(a5),AP_V(a6)	; vitesse commune : la croisiere la plus lente
	moveq	#0,d4
.v:	tst.b	AP_FOLLOW(a6,d4.w)
	beq.s	.vn
	OW	O_CLASS,d4,d0
	bsr	record_class
	move.w	$16(a0),d0
	cmp.w	AP_V(a6),d0
	bge.s	.vn
	move.w	d0,AP_V(a6)
.vn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.v
	clr.w	AP_ROW(a6)
	moveq	#0,d4
.w:	move.b	AP_FOLLOW(a6,d4.w),d5
	beq.s	.wn
	move.w	d4,d0
	move.w	AP_V(a6),d1
	bsr	F_20fb7
	tst.w	d4
	beq.s	.wn
	cmp.b	#3,d5
	beq.s	.w3
	move.w	d4,d0			; 1, 2 : a sa place
	lea	AP_ROW(a6),a0
	bsr	F_20fe0
	bra.s	.wn
.w3:	move.w	d4,d0			; 3 : a son point s'il en est plus pres
	OV	$ca6a,d4,a0,d1
	bsr	F_27de1
	cmp.w	AP_D0(a6),d0
	bge.s	.wn
	OV	$ca6a,d4,a0,d0
	OV	O_POS,d4,a1,d0
	bsr	v_copy
.wn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.w
	bsr	F_5515
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1a4
.over:	LEAVE_L

	section	bss
hook_image:	ds.l	1		; image d'une cinematique a montrer (VOL.PRG : flight_game.s)
	section	text
