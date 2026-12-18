; combat.i - combats of Wing Commander in 68030, to the bit like the original (model :
; tools-py/wc/ia.py, same names F_xxxxx) : firing, missiles and decoys, collisions, damage (shields,
; armour, systems), destruction, lifetime of the objects, new wave, full flight step
; (0x5515). To include after flight.i and ia.i (same conventions, see ia.i).

; 16-bit address (word \1, wrapped as in the segment) -> \2 (register, long).
ADR16	macro
	moveq	#0,\2
	move.w	\1,\2
	endm

; --- firing (1135, 110B) -----------------------------------------------------------------------------
; d0.w = i, d1.w = f : fire at the target ; the designated wingman (662C, pilot != 11) does not fire
; when the player is in his axis (0x45c3f).
F_45c3f:
	move.l	d4,-(sp)
	move.w	d0,d4
	cmp.w	G_WINGMAN(a5),d4
	bne	.t
	OW	O_PILOT,d4,d0
	cmp.w	#11,d0
	beq	.t
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27ead
	cmp.w	#80,G_COS_I(a5)
	bgt	.f
.t:	OB	O_TARGET,d4,d1
	move.w	d4,d0
	bsr	F_2ea1d
.f:	move.l	(sp)+,d4
	rts
; d0.w = a, d1.w = t, d2.w = c -> d0 = first object 0-9 fired by a, of type t, with target c
; (-1 : any), or -1 (0x2e960).
F_2e960:
	moveq	#0,d3
.s:	cmp.b	O_SHOOTER(a5,d3.w),d0
	bne	.n
	move.w	d3,a0
	add.w	a0,a0
	cmp.w	O_TYPE(a5,a0.w),d1
	bne	.n
	cmp.w	#-1,d2
	beq	.o
	cmp.b	O_TARGET(a5,d3.w),d2
	bne	.n
.o:	move.w	d3,d0
	ext.l	d0
	rts
.n:	addq.w	#1,d3
	cmp.w	#10,d3
	blt	.s
	moveq	#-1,d0
	rts
; a0 = a, a1 = b, a2 = output : b x (|a| . cos(a, b)) (0x27613 ; the output may be a or b).
p_project:
	movem.l	d4/a3-a4,-(sp)
	lea	-12(sp),sp
	move.l	a0,a3
	move.l	a1,a4
	bsr	m_long
	move.l	d0,d4			; |a|
	move.l	a3,a0
	move.l	sp,a1
	bsr	v_copy
	move.l	sp,a0
	bsr	m_norm
	move.l	a4,a0
	move.l	sp,a1
	bsr	m_scal
	move.l	d0,d1
	move.l	d4,d0
	bsr	m_fmul			; r
	move.l	a4,a0
	move.l	a2,a1
	bsr	v_copy
	move.l	a2,a0
	bsr	v_times
	lea	12(sp),sp
	movem.l	(sp)+,d4/a3-a4
	rts
; d0.w = s, a0 = point : nose of s towards the point (0x26c3a : halves until |c| <= 0xF00).
p_orient:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	OV	O_FRONT,d4,a2,d0	; front of s = point - position of s
	move.l	a2,a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	move.l	a2,a1
	bsr	v_minus
.m:	move.l	(a2),d0
	asr.l	#1,d0
	move.l	d0,(a2)
	move.l	4(a2),d1
	asr.l	#1,d1
	move.l	d1,4(a2)
	move.l	8(a2),d2
	asr.l	#1,d2
	move.l	d2,8(a2)
	moveq	#2,d3
	lea	(a2),a0
.t:	move.l	(a0)+,d0
	cmp.l	#-$f00,d0
	blt	.m
	cmp.l	#$f00,d0
	bgt	.m
	dbra	d3,.t
	move.w	d4,d0
	bsr	o_reorthonormalise
	movem.l	(sp)+,d4/a2
	rts
F_27ae2:				; d0.w = i : axes of the world, rotations zero
	move.w	d0,d1
	add.w	d1,d1
	clr.w	O_ROLL(a5,d1.w)
	clr.w	O_YAW(a5,d1.w)
	clr.w	O_PITCH(a5,d1.w)
	OV	O_RIGHT,d0,a0,d1
	bsr	v_zero
	move.l	#256,(a0)
	lea	O_TOP-O_RIGHT(a0),a0
	bsr	v_zero
	move.l	#256,4(a0)
	lea	O_FRONT-O_TOP(a0),a0
	bsr	v_zero
	move.l	#256,8(a0)
	rts
; d0.w = i, d1.w = n, a0 = output : starting point n (DGROUP:6302, 3 words) in the frame of i.
F_284c7:
	movem.l	d4-d7/a2-a3,-(sp)
	move.l	a0,a3
	move.w	d0,d4
	mulu.w	#6,d1
	lea	$6302(a5,d1.l),a2	; o
	sub.w	#6*DRAL_MOUNT,d1
	bmi.s	.wc
	cmp.w	#6*DRAL_POINTS,d1	; (others, out of the tables : read beyond 6302, as WC.EXE)
	bhs.s	.wc
	lea	dral_points,a2		; (the Dralthi's, dralthi.i)
	add.w	d1,a2
.wc:
	OV	O_POS,d4,a1,d0
	moveq	#0,d7			; x
.x:	move.l	(a1,d7.w),d6
	lea	O_RIGHT-O_POS(a1),a0	; ax[k][x] : right, top, front
	moveq	#0,d5
.k:	move.w	(a2,d5.w),d0
	ext.l	d0
	move.w	d5,d1
	mulu.w	#(O_TOP-O_RIGHT)/2,d1
	add.w	d7,d1
	muls.l	(a0,d1.l),d0
	add.l	d0,d6
	addq.w	#2,d5
	cmp.w	#6,d5
	blt	.k
	move.l	d6,(a3,d7.w)
	addq.w	#4,d7
	cmp.w	#12,d7
	blt	.x
	movem.l	(sp)+,d4-d7/a2-a3
	rts
F_28668:				; d0.w = n, d1.w = s, d2.w = i : s at the starting point n of i
	movem.l	d4-d5,-(sp)
	move.w	d1,d4
	move.w	d2,d5
	move.w	d0,d1
	OV	O_POS,d4,a0,d0
	move.w	d5,d0
	bsr	F_284c7
	move.b	d5,O_SHOOTER(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts
; d0.w = s -> d0 = speed of the class (+0x14, + a third if byte D1A2 > 8) (0x26ad0).
F_26ad0:
	move.w	d0,d2
	bsr	fiche
	move.w	$14(a0),d0
	cmp.w	#10,d2
	bge	.f
	cmp.b	#8,O_D1A2(a5,d2.w)
	ble	.f
	move.w	d0,d1
	ext.l	d1
	divs.w	#3,d1
	add.w	d1,d0
.f:	ext.l	d0
	rts
; d0.w = s, d1.w = class, d2.w = shooter : record of object s from its class (0x2cacc).
F_2cacc:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.w	d4,d7
	add.w	d7,d7			; (word index of s)
	cmp.w	#$3b,d5
	bne	.a
	move.w	#$3b,O_CLASS(a5,d7.w)
	move.w	#4,O_TYPE(a5,d7.w)
	bra	.f
.a:	move.w	d5,d0
	bsr	record_class
	tst.l	$67(a0)			; long +0x67 zero : neighbouring class
	bne	.b
	lea	.rempl(pc),a1
.r:	move.w	(a1)+,d0
	beq	.b
	move.w	(a1)+,d1
	cmp.w	d0,d5
	bne	.r
	move.w	d1,d5
.b:	move.w	d5,d0
	bsr	record_class
	move.l	a0,a2			; rec
	move.w	d5,O_CLASS(a5,d7.w)
	move.w	2(a2),O_TYPE(a5,d7.w)
	move.l	$67(a2),d0
	cmp.w	#$28,d5
	bne	.c
	move.l	$5901(a5),d0
.c:	OLS	O_C754,d4,d0,d1
	move.w	d4,d0
	bsr	F_27ae2
	move.w	4(a2),O_RADIUS(a5,d7.w)
	move.w	6(a2),O_MASS(a5,d7.w)
	move.w	8(a2),O_SIZE(a5,d7.w)
	move.w	$26(a2),O_INERTIA(a5,d7.w)
	clr.w	O_C17A(a5,d7.w)
	clr.w	O_B7CA(a5,d7.w)
	clr.w	O_BEB2(a5,d7.w)
	move.b	d6,O_SHOOTER(a5,d4.w)
	move.b	#-1,O_C078(a5,d4.w)
	cmp.w	#11,O_TYPE(a5,d7.w)
	blt	.p
	clr.w	O_IMAGE(a5,d7.w)
	move.b	#-1,O_TARGET(a5,d4.w)
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.f
	move.w	d4,d0
	move.l	a2,a0
	bsr	p_record_ship
	bra	.f
.p:	tst.w	$18(a2)
	bne	.anim
	move.w	$22(a2),O_IMAGE(a5,d7.w)
	bra	.f
.anim:	move.w	#1,O_C28E(a5,d7.w)
	clr.w	O_B976(a5,d7.w)
	move.w	d4,d0
	bsr	F_2b534
.f:	LEAVE
.rempl:	dc.w	$23,$22,$25,$24,$27,$26,$2b,$29,$2c,$2f,$31,$30,$32,$30,0
; d0.w = s : end of object s (removed from the screen and from the lists ; ship reset) (0x286e6).
F_286e6:
	cmp.w	#-1,d0
	beq	.r
	ENTER
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	move.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	clr.w	O_B862(a5,d7.w)
	cmp.w	$7a6(a5),d4
	bne	.a
	move.w	#-1,$7a6(a5)
.a:	cmp.w	G_WINGMAN(a5),d4
	bne	.b
	move.w	#-1,G_WINGMAN(a5)
.b:	lea	$6610(a5),a0
	moveq	#20-1,d0
.l:	cmp.b	(a0)+,d4
	dbeq	d0,.l
	bne	.c
	move.b	#-1,-1(a0)
.c:	cmp.w	#10,d4
	bge	.t
	cmp.w	#13,O_TYPE(a5,d7.w)	; (images of type 13 freed : 0x70c4)
	bne	.d
	OLS	O_C754,d4,#0,d0
.d:	move.w	#2,O_TEAM(a5,d7.w)
	move.b	#-1,O_D1A2(a5,d4.w)
	move.b	#-1,O_D236(a5,d4.w)
	move.w	#-1,O_MANOEUVRE(a5,d7.w)
	move.w	d4,d0
	bsr	F_44e3f
	move.w	#-1,O_BFE0(a5,d7.w)
.t:	clr.w	O_TYPE(a5,d7.w)
	OLS	O_C754,d4,#0,d0
	LEAVE
.r:	rts
; d0.w = s : step of the animation script of s (word +0x18 of the class) (0x2b534).
F_2b534:
	ENTER
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	bsr	fiche
	move.l	a0,a2
	ADR16	$18(a2),d5		; script
	tst.w	d5
	beq	.f
	subq.w	#1,O_C28E(a5,d7.w)
	tst.w	O_C28E(a5,d7.w)
	bgt	.f
	move.w	$22(a2),O_C28E(a5,d7.w)
	bsr	.word
	move.w	d0,d6
	and.w	#$f000,d0
	cmp.w	#$9000,d0
	bne	.a
	move.w	d6,d0			; jump
	and.w	#$fff,d0
	move.w	d0,O_B976(a5,d7.w)
	bsr	.word
	move.w	d0,d6
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	beq	.t
	move.w	O_CLASS(a5,d7.w),d0
	cmp.w	#$2c,d0
	beq	.sound
	cmp.w	#$2b,d0
	bne	.t
.sound:	moveq	#$d,d0
	move.w	d4,d1
	moveq	#-1,d2
	bsr	F_84b2
	bra	.t
.a:	cmp.w	#$a000,d0
	bne	.t
	move.w	d4,d0			; end of the object
	bsr	F_286e6
	bra	.f
.t:	move.w	d6,d0
	and.w	#$c00,d0
	cmp.w	#$400,d0
	beq	.plus
	cmp.w	#$800,d0
	beq	.moins
	and.w	#$3f,d6
	move.w	d6,O_IMAGE(a5,d7.w)
	bra	.e
.plus:	bsr	.size
	add.w	d0,O_SIZE(a5,d7.w)
	bra	.e
.moins:	bsr	.size
	sub.w	d0,O_SIZE(a5,d7.w)
.e:	move.w	d6,d0
	and.w	#$c0,d0
	lsr.w	#2,d0
	move.w	d0,O_B7CA(a5,d7.w)
	addq.w	#1,O_B976(a5,d7.w)
.f:	LEAVE
.word:	move.w	O_B976(a5,d7.w),d0	; d0 = word of the script at index B976
	add.w	d0,d0
	add.w	d5,d0
	ADR16	d0,d1
	move.w	(a5,d1.l),d0
	rts
.size:				; (size >> 6) x (word & 0x3F)
	move.w	O_SIZE(a5,d7.w),d0
	lsr.w	#6,d0
	move.w	d6,d1
	and.w	#$3f,d1
	mulu.w	d1,d0
	rts
; d0.w = s, d1.w = class, d2.w = shooter -> d0 = s (record, position and speed zero).
F_2c8b0:
	cmp.w	#-1,d0
	beq	.f
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_2cacc
	OV	O_POS,d4,a0,d0
	bsr	v_zero
	OV	O_SPEED,d4,a0,d0
	bsr	v_zero
	move.w	d4,d0
	move.l	(sp)+,d4
.f:	ext.l	d0
	rts
; d0.w = class, d1.w = shooter -> d0 = object of type 11 created (free place among 1-9, team 2)
; or -1 (0x2c945).
F_2c945:
	move.l	d4,-(sp)
	moveq	#1,d4
.s:	move.w	d4,d2
	add.w	d2,d2
	tst.w	O_TYPE(a5,d2.w)
	beq	.t
	addq.w	#1,d4
	cmp.w	#10,d4
	blt	.s
	moveq	#-1,d4
.t:	move.w	d4,$6607(a5)
	cmp.w	#-1,d4
	beq	.f
	move.w	d1,d2
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_2c8b0
	OWS	O_TEAM,d4,#2,d0
.f:	move.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; d0.w = class, d1.w = shooter -> d0 = projectile created (free place among 10-60) or -1 (0x2c918).
F_2c918:
	move.l	d4,-(sp)
	moveq	#10,d4
.s:	move.w	d4,d2
	add.w	d2,d2
	tst.w	O_TYPE(a5,d2.w)
	bne	.n
	move.w	#NO_SCREEN,O_SCREEN_X(a5,d2.w)
	bra	.t
.n:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.s
	moveq	#-1,d4
	tst.w	d1
	bne	.t
	moveq	#$22,d4			; player : replaces a fragment (type 4) among 0x22-0x29
.e:	move.w	d4,d2
	add.w	d2,d2
	cmp.w	#4,O_TYPE(a5,d2.w)
	beq	.t
	addq.w	#1,d4
	cmp.w	#$2a,d4
	blt	.e
	moveq	#-1,d4
.t:	move.w	d1,d2
	move.w	d0,d1
	move.w	d4,d0
	move.l	(sp)+,d4
	bra	F_2c8b0
; a0 = list of weapons, d0.w = category -> d0 = 1 if a weapon of this category is ready (0x2c972).
F_2c972:
	movem.l	d4-d5/a2,-(sp)
	move.l	a0,a2
	move.w	d0,d5
	move.b	(a2),d4
	ext.w	d4
	bgt	.n
	moveq	#0,d4			; (count <= 0 : none)
	bra	.n
.k:	move.w	1(a2),d0
	bsr	record_class
	cmp.w	2(a0),d5
	bne	.s
	tst.b	5(a2)
	bne	.s
	moveq	#1,d0
	bra	.f
.s:	addq.l	#5,a2
.n:	dbra	d4,.k			; (nothing if the count is <= 0)
	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = k : weapon k is removed from the list of i ; player : new selection in the
; cockpit if no weapon of its category is ready any more (0x2c9c0).
F_2c9c0:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	muls.w	#$33,d0
	lea	O_WEAPONS(a5,d0.l),a2	; b
	move.w	d5,d0
	muls.w	#5,d0
	move.w	1(a2,d0.l),d0
	move.w	d0,a3			; type
	bsr	record_class
	move.w	2(a0),d6		; cat
	move.b	(a2),d7
	ext.w	d7			; n
	move.w	d7,d0
	subq.w	#1,d0
	cmp.w	d5,d0
	ble	.b
	move.w	d5,d1			; d
.d:	move.w	d1,d2
	muls.w	#5,d2
	lea	(a2,d2.l),a0
	move.w	6(a0),1(a0)
	move.w	8(a0),3(a0)
	move.b	10(a0),5(a0)
	addq.w	#1,d1
	cmp.w	d0,d1
	blt	.d
	move.w	d7,d2
	muls.w	#5,d2
	lea	5(a2,d2.l),a0		; (byte b + 5 n + 5)
	cmp.w	#10,d7
	bne	.b0
	cmp.w	#9,d4
	beq	.b0
	subq.l	#1,a0			; (full list : high byte of the starting word of the
.b0:	move.b	#1,(a0)			;  first weapon of the next ship, 68000 order)
.b:	subq.b	#1,(a2)
	tst.w	d4
	bne	.f
	move.l	a2,a0
	move.w	d6,d0
	bsr	F_2c972
	tst.w	d0
	bne	.c
	cmp.w	#8,d6
	bne	.m
	move.l	#$24f77,d0
	bsr	call_display
	bra	.c
.m:	move.w	#-1,$6632(a5)
	move.w	a3,d0
	bsr	F_24fad
.c:	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne	.f
	move.l	#$221a9,d0
	bsr	call_display
.f:	LEAVE
; d0.w = cur -> d0.w = the gun type after cur among the guns (ship_class +2 = 8) of the player's slots (0x24e80) :
; the first gun type if cur is not one (or 0x80) ; after the last type 0x80 (all the guns), unless only one type
gun_24e80:
	movem.l	d3-d7/a0,-(sp)
	move.w	d0,d7			; cur
	moveq	#-1,d6			; the first gun type
	moveq	#0,d5			; cur found
	move.b	$C472(a5),d4
	ext.w	d4
	lea	$C473(a5),a0
	bra.s	.t
.l:	move.w	(a0),d3			; type
	move.w	d3,d0
	mulu	#$6F,d0
	cmp.w	#8,$49DE(a5,d0.l)
	bne.s	.n
	cmp.w	#-1,d6
	bne.s	.c
	move.w	d3,d6
.c:	tst.w	d5
	bne.s	.c2
	cmp.w	d7,d3
	bne.s	.n
	moveq	#1,d5
	bra.s	.n
.c2:	cmp.w	d7,d3
	beq.s	.n
	move.w	d3,d0
	bra.s	.r
.n:	addq.l	#5,a0
.t:	dbra	d4,.l
	move.w	d6,d0
	tst.w	d5
	beq.s	.r
	cmp.w	d7,d6
	beq.s	.r
	move.w	#$80,d0
.r:	movem.l	(sp)+,d3-d7/a0
	rts

; d0.w = t : the player's guns of type t (0x80 : all) ready (+5 = 0), the others not (1) -> d0.w = t, or -1 if
; none (0x24f0c)
gun_24f0c:
	movem.l	d3-d5/a0,-(sp)
	moveq	#0,d5
	move.b	$C472(a5),d4
	ext.w	d4
	lea	$C473(a5),a0
	bra.s	.t
.l:	move.w	(a0),d3
	move.w	d3,d1
	mulu	#$6F,d1
	cmp.w	#8,$49DE(a5,d1.l)
	bne.s	.n
	cmp.w	d0,d3
	beq.s	.y
	cmp.w	#$80,d0
	beq.s	.y
	move.b	#1,4(a0)
	bra.s	.n
.y:	clr.b	4(a0)
	moveq	#1,d5
.n:	addq.l	#5,a0
.t:	dbra	d4,.l
	tst.w	d5
	bne.s	.r
	moveq	#-1,d0
.r:	movem.l	(sp)+,d3-d5/a0
	rts

; 0x24f77 : G again (the left screen in the weapons) : the next gun type (6630) ; the screen redrawn (0x221a9(0))
F_24f77:
	move.w	$6630(a5),d0
	bsr	gun_24e80
	bsr	gun_24f0c
	move.w	d0,$6630(a5)
	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne.s	.f
	clr.w	$CA46(a5)		; (0x221a9(0) : rd_221a9)
.f:	rts

; d0.w = t : chosen weapon of the player (6632, 0x24fad) : without a choice, the first of type t (t = -1 :
; none), else the first that is not a gun ; with a choice, the next one (looping) that
; is neither a gun nor of the same type (byte +5 : 1 the old one, 0 the new one) ; display 0x221a9
; if the screen is in mode 1.
F_24fad:
	ENTER
	move.w	d0,d4			; t
	lea	O_WEAPONS(a5),a2
	move.b	(a2),d7
	ext.w	d7			; n
	move.b	$6633(a5),d6		; (low byte of the word 6632)
	addq.b	#1,d6
	ext.w	d6			; j
	cmp.w	d7,d6
	blt	.j
	moveq	#0,d6
.j:	cmp.w	#-1,$6632(a5)
	bne	.next
	cmp.w	#-1,d4
	beq	.p2
	moveq	#0,d6
.l1:	cmp.w	d7,d6
	bge	.p2
	move.w	d6,d0
	mulu.w	#5,d0
	cmp.w	1(a2,d0.l),d4
	bne	.n1
	clr.b	5(a2,d0.l)
	move.w	d6,$6632(a5)
	bra	.p2
.n1:	addq.w	#1,d6
	bra	.l1
.p2:	cmp.w	#-1,$6632(a5)
	bne	.over
	moveq	#0,d6
.l2:	cmp.w	d7,d6
	bge	.over
	move.w	d6,d5
	mulu.w	#5,d5
	move.w	1(a2,d5.l),d0
	bsr	record_class
	cmp.w	#8,2(a0)
	beq	.n2
	clr.b	5(a2,d5.l)
	move.w	d6,$6632(a5)
	bra	.over
.n2:	addq.w	#1,d6
	bra	.l2
.next:	move.w	d6,d4			; start
.l3:	cmp.w	$6632(a5),d6
	beq	.over
	move.w	d6,d5
	mulu.w	#5,d5
	move.w	1(a2,d5.l),d0
	move.w	d0,a3			; type of j
	bsr	record_class
	cmp.w	#8,2(a0)
	beq	.n3
	move.w	$6632(a5),d0
	mulu.w	#5,d0
	cmp.w	1(a2,d0.l),a3
	beq	.n3
	move.b	#1,5(a2,d0.l)
	clr.b	5(a2,d5.l)
	move.w	d6,$6632(a5)
	bra	.over
.n3:	addq.w	#1,d6
	cmp.w	d7,d6
	blt	.w
	moveq	#0,d6
.w:	cmp.w	d4,d6
	bne	.l3
.over:	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne	.f
	move.l	#$221a9,d0
	bsr	call_display
.f:	LEAVE
; d0.w = k : weapon k of the player launched (0x2244c) : departure of the weapon in the cockpit (8D9E type, 76D image,
; -1 without cockpit : 769 | 76B = 0 ; 8CC2 / 8CC4 position : attachment point 6452 + 4 x attachment,
; + 8DE6 / 8DE8 ; 76E = 3, 76F = 0), weapon removed (0x2c9c0), new choice (0x24fad).
F_2244c:
	ENTER
	move.w	d0,d5
	mulu.w	#5,d0
	lea	O_WEAPONS(a5,d0.l),a2
	move.w	1(a2),d4		; type
	move.w	d4,$8d9e(a5)
	move.b	d4,d0
	add.b	#$e8,d0
	add.b	d0,d0
	addq.b	#1,d0
	move.b	d0,$76d(a5)
	move.w	3(a2),d3		; attachment
	bsr	dral_place
	move.w	$8de6(a5),d1
	add.w	(a0),d1
	move.w	d1,$8cc2(a5)
	move.w	$8de8(a5),d1
	add.w	2(a0),d1
	move.w	d1,$8cc4(a5)
	move.b	#3,$76e(a5)
	clr.b	$76f(a5)
	move.w	$769(a5),d0
	or.w	$76b(a5),d0
	bne	.a
	st	$76d(a5)
.a:	moveq	#0,d0
	move.w	d5,d1
	bsr	F_2c9c0
	move.w	#-1,$6632(a5)
	move.w	d4,d0
	bsr	F_24fad
	LEAVE
F_22029:				; d0.w = i -> mode of the screen (BF32 + 8 i + 2 x byte D1A0)
	move.b	O_D1A0(a5,d0.w),d1
	ext.w	d1
	add.w	d1,d1
	lsl.w	#3,d0
	add.w	d1,d0
	move.w	$bf32(a5,d0.w),d0
	ext.l	d0
	rts
; d0.w = sound, d1.w = s, d2.w = priority : sound effect for object s (record 0x516 + 8 sound), volume
; according to the distance to the camera (nothing below 10), pan by the axis B192 (0x40 - rel.B192 / 4,
; rel normalised), id s (guns : 0x40 + a counter's bit) ; handle of the sound driver stored at 8A8C + 4 s
; (0x84b2 ; call_snd : 0x8465).
F_84b2:
	tst.w	$772c(a5)
	beq	.r
	tst.w	$654(a5)
	beq	.r
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	lea	-12(sp),sp
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copy
	lea	$ac9e(a5),a0
	move.l	sp,a1
	bsr	v_minus
	move.l	sp,a0
	bsr	m_long
	divs.l	#500,d0
	asr.l	#8,d0
	moveq	#$7f,d7
	sub.w	d0,d7
	bpl	.v
	moveq	#0,d7			; volume
.v:	cmp.w	#10,d7
	blt	.f
	move.w	d5,a2			; id : s
	cmp.w	#8,d4
	bne	.s
	move.w	$8a82(a5),d0		; guns : two channels
	and.w	#1,d0
	add.w	#$40,d0
	move.w	d0,a2
	addq.w	#1,$8a82(a5)
.s:	move.l	sp,a0			; pan
	bsr	m_norm
	move.l	sp,a0
	lea	$b192(a5),a1
	bsr	m_scal
	lsl.l	#6,d0
	asr.l	#8,d0
	moveq	#$40,d3
	sub.w	d0,d3
	move.w	d3,-(sp)
	move.l	#$8465,d0
	move.w	d4,d1			; record
	ext.w	d1
	lsl.w	#3,d1
	add.w	#$516,d1
	and.l	#$ffff,d1
	moveq	#0,d2
	move.w	d7,d3			; volume
	move.w	(sp)+,d4		; pan
	move.w	a2,d0			; (id)
	move.w	d5,-(sp)
	move.w	d0,d5
	move.w	d6,a0			; priority
	move.l	#$8465,d0
	bsr	call_snd
	move.w	(sp)+,d5
	OLS	$8a8c,d5,d0,d1
.f:	lea	12(sp),sp
	LEAVE
.r:	rts
; d0.w = i, d1.w = k, d2.w = class, d3.w = delay -> d0 = missile launched (free object 10-60, axes
; of the shooter, starting point of the weapon ; the weapon is removed), or -1 (0x2f782).
F_2f782:
	ENTER
	move.w	d0,d4
	ext.w	d1
	move.w	d1,d5			; k (byte)
	move.w	d3,d6			; delay
	move.w	d2,d0
	move.w	d4,d1
	bsr	F_2c918
	move.w	d0,d7			; s
	cmp.w	#-1,d7
	beq	.f
	move.w	d4,d0
	move.w	d7,d1
	bsr	F_27bc4
	move.w	d4,d0
	muls.w	#$33,d0
	move.w	d5,d1
	muls.w	#5,d1
	add.l	d1,d0
	move.w	O_WEAPONS+3(a5,d0.l),d0
	move.w	d7,d1
	move.w	d4,d2
	bsr	F_28668
	cmp.w	#-1,d6
	bne	.d
	moveq	#$14,d6
.d:	move.b	d6,O_AE75(a5,d7.w)
	ext.w	d6
	OWS	O_BB8E,d7,d6,d0
	tst.w	d4
	bne	.r
	move.w	d5,d0			; (the player : the cockpit's display, the weapon removed)
	bsr	F_2244c
	bra	.m
.r:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2c9c0
.m:	move.w	d7,d0
.f:	ext.l	d0
	LEAVE
; d0.w = i -> d0 = missile of i (0x303cf ; the player : Return, a missile chosen) : the first weapon of
; category 0xA (word +2 of its ship_class) ready (+5 = 0), launched with a delay of 20 steps (0x2f782), or -1.
F_303cf:
	ENTER
	move.w	d0,d4
	moveq	#0,d5			; k
.l:	move.w	d4,d0
	muls.w	#$33,d0
	move.b	O_WEAPONS(a5,d0.l),d1	; (count : signed byte)
	ext.w	d1
	cmp.w	d1,d5
	bge	.no
	move.w	d5,d1
	muls.w	#5,d1
	add.l	d1,d0
	lea	O_WEAPONS(a5,d0.l),a2
	move.w	1(a2),d6		; type
	move.w	d6,d0
	muls.w	#$6f,d0
	cmp.w	#$a,$49de(a5,d0.l)
	bne	.n
	tst.b	5(a2)
	bne	.n
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	moveq	#$14,d3
	bsr	F_2f782
	bra	.f
.n:	addq.w	#1,d5
	bra	.l
.no:	moveq	#-1,d0
.f:	LEAVE
; d0.w = i, d1.w = k -> d0 = projectile fired by weapon k of i (0x2f228).
F_2f228:
	ENTER_L 16
	move.w	d0,d4
	move.w	d1,d5
	move.w	d4,d0
	muls.w	#$33,d0
	move.w	d5,d1
	muls.w	#5,d1
	add.l	d1,d0
	lea	O_WEAPONS(a5,d0.l),a3	; a
	move.w	1(a3),d6		; typ
	move.w	d6,d0
	bsr	record_class
	move.w	2(a0),d7		; cat
	move.w	#10,-14(a6)		; vel
	cmp.w	#$1b,d6
	bne	.a
	moveq	#$18,d6
	moveq	#8,d7
.a:	cmp.w	#10,d7
	bne	.b
	move.w	d4,d0			; missile
	move.w	d5,d1
	move.w	d6,d2
	moveq	#-1,d3
	bsr	F_2f782
	bra	.f
.b:	move.w	d6,d0
	move.w	d4,d1
	cmp.w	#11,d7
	bne	.b1
	bsr	F_2c945
	bra	.b2
.b1:	bsr	F_2c918
.b2:	move.w	d0,-16(a6)		; s
	cmp.w	#-1,d0
	beq	.f
	move.w	d6,d0
	bsr	record_class
	move.l	a0,a4			; rec
	move.w	d4,d0
	move.w	-16(a6),d1
	bsr	F_27bc4
	cmp.w	#8,d7
	bne	.c
	OWS	O_C17A,-16(a6),$10(a4),d0
	move.w	-16(a6),d0
	bsr	fiche
	move.w	$14(a0),-14(a6)		; vel
	move.w	d4,d0
	add.w	d0,d0
	move.w	$a(a4),d1
	sub.w	d1,O_BE3A(a5,d0.w)	; energy
.c:	move.w	3(a3),d0
	move.w	-16(a6),d1
	move.w	d4,d2
	bsr	F_28668
	OWS	O_BB8E,-16(a6),$e(a4),d0	; (low word of the long +0xC)
	OV	O_SPEED,d4,a0,d0		; speed of the shooter projected on the axis of the projectile
	OV	O_FRONT,-16(a6),a1,d0
	OV	O_SPEED,-16(a6),a2,d0
	bsr	p_project
	cmp.w	#8,d7
	bne	.e
	move.l	$c(a4),d0		; gun : nose towards the point within range ahead of the shooter
	addq.l	#5,d0
	move.w	$14(a4),d1
	ext.l	d1
	muls.l	d1,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-(sp)
	lea	-12(a6),a1
	OV	O_POS,d4,a0,d1
	bsr	v_copy
	move.l	(sp)+,d0
	lea	-12(a6),a0
	OV	O_FRONT,d4,a1,d1
	bsr	v_add_times
	move.w	-16(a6),d0
	lea	-12(a6),a0
	bsr	p_orient
.e:	move.w	-14(a6),d0		; speed += front x (vel << 8)
	ext.l	d0
	asl.l	#8,d0
	OV	O_SPEED,-16(a6),a0,d1
	OV	O_FRONT,-16(a6),a1,d1
	bsr	v_add_times
	cmp.w	#11,d7
	bne	.shot
	OV	O_SPEED,-16(a6),a0,d1	; type 11 : + top of the shooter x 0xA00
	OV	O_TOP,d4,a1,d1
	move.l	#$a00,d0
	bsr	v_add_times
	move.w	d5,d0
	tst.w	d4
	bne	.ret
	bsr	F_2244c			; (player : departure of the weapon in the cockpit)
	bra	.ret0
.ret:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2c9c0
.ret0:	move.w	-16(a6),d5		; s (k no longer useful)
	move.w	d5,d0
	add.w	d0,d0
	move.w	#-1,O_STATE(a5,d0.w)
	move.w	#-1,O_MANOEUVRE(a5,d0.w)
	move.w	#1,O_C364(a5,d0.w)
	move.w	#5,O_BB8E(a5,d0.w)
	move.b	#$14,O_AE75(a5,d5.w)
	cmp.w	#$1c,d6
	bne	.g
	move.w	d5,d0			; guided : aims at the predicted position of the target
	bsr	F_2d1c9
	move.b	O_TARGET(a5,d4.w),O_TARGET(a5,d5.w)
	OWS	O_BB8E,d5,#1,d0
	move.w	d5,d0
	bsr	F_26ad0
	asl.l	#8,d0
	OLS	O_SETPOINT,d5,d0,d1
	OB	O_TARGET,d5,d3		; c
	cmp.w	#-1,d3
	beq	.shot
	move.w	d3,-14(a6)
	OV	O_POS,d3,a0,d0
	lea	-12(a6),a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_minus
	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,-(sp)
	move.w	d5,d0
	bsr	F_26ad0
	move.l	d0,d1
	move.l	(sp)+,d0
	divs.l	d1,d0			; q
	move.l	d0,-(sp)
	OV	O_POS,-14(a6),a0,d0
	lea	-12(a6),a1
	bsr	v_copy
	move.l	(sp)+,d0
	lea	-12(a6),a0
	OV	O_SPEED,-14(a6),a1,d1
	bsr	v_add_times
	move.w	d5,d0
	lea	-12(a6),a0
	bsr	p_orient
	bra	.shot
.g:	cmp.w	#$1d,d6
	beq	.g1
	cmp.w	#$1f,d6
	bne	.g2
.g1:	move.b	O_TARGET(a5,d4.w),O_TARGET(a5,d5.w)
	bra	.shot
.g2:	cmp.w	#$1e,d6
	bne	.shot
	OWS	O_BB8E,d5,#$f,d0
	move.b	#-1,O_TARGET(a5,d5.w)
.shot:	tst.w	d4			; delay before the next shot
	beq	.j
	OWS	O_BB8E,d4,#$c,d0
	bra	.sound
.j:	cmp.w	#8,d7
	bne	.sound
	move.b	$d42(a5,d6.w),d0
	ext.w	d0
	move.w	d0,O_BB8E(a5)
.sound:	cmp.w	#$18,d6
	blt	.rend
	cmp.w	#$1f,d6
	bgt	.rend
	moveq	#8,d0
	cmp.w	#$1a,d6
	blt	.s1
	moveq	#5,d0
	cmp.w	#$1c,d6
	blt	.s1
	moveq	#1,d0
.s1:	move.w	-16(a6),d1
	moveq	#9,d2
	bsr	F_84b2
.rend:	move.w	-16(a6),d0
.f:	ext.l	d0
	LEAVE_L
; d0.w = i, d1.w = s, a0 = vector, d2.w = k : speed of s along the normalised vector (+ k),
; plus that of i projected (0x2e9a6).
p_push:
	movem.l	d4-d5/a2,-(sp)
	lea	-24(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,-(sp)
	lea	2(sp),a1		; v normalised
	bsr	v_copy
	lea	2(sp),a0
	bsr	m_norm
	OV	O_SPEED,d4,a0,d0		; w = projection of the speed of i
	lea	2(sp),a1
	lea	14(sp),a2
	bsr	p_project
	move.w	(sp)+,d0
	ext.l	d0
	asl.l	#8,d0
	lea	12(sp),a0		; w + v x (k << 8)
	move.l	sp,a1
	bsr	v_add_times
	lea	12(sp),a0
	OV	O_SPEED,d5,a1,d0
	bsr	v_copy
	lea	24(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = t : shots of i at t (each weapon within range) (0x2ea1d).
F_2ea1d:
	ENTER_L 16
	move.w	d0,d4
	move.w	d1,d5
	OW	O_BB8E,d4,d0
	clr.w	-2(a6)			; ready
	tst.w	d0
	bgt	.p
	move.w	#1,-2(a6)
.p:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	G_DIST(a5),-4(a6)	; dist
	move.w	G_COS_J(a5),d0		; rel = m16(ldiv(cos_j x set point(t), 100) >> 8)
	ext.l	d0
	OL	O_SETPOINT,d5,d1
	muls.l	d1,d0
	divs.l	#100,d0
	asr.l	#8,d0
	move.w	d0,-6(a6)
	clr.w	-8(a6)			; other
	moveq	#19,d0
	bsr	m_random
	tst.w	d0
	bne	.a
	move.w	#7000,d0
	bsr	m_random
	cmp.w	-4(a6),d0
	ble	.a
	move.w	d4,d0
	moveq	#11,d1
	move.w	d5,d2
	bsr	F_2e960
	cmp.w	#-1,d0
	bne	.a
	move.w	#1,-8(a6)
.a:	moveq	#0,d6			; k
.k:	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_WEAPONS(a5,d0.l),a2
	move.b	(a2),d0
	ext.w	d0
	cmp.w	d0,d6
	bge	.f
	move.w	d6,d0
	muls.w	#5,d0
	lea	(a2,d0.l),a3		; a
	move.w	1(a3),d7		; typ
	move.w	d7,d0
	bsr	record_class
	move.l	a0,a4			; rec
	move.w	$14(a4),d0		; range
	move.w	-6(a6),d1
	bpl	.b
	ext.l	d1
	divs.w	#100,d1
	add.w	d1,d0
.b:	ext.l	d0
	muls.l	$c(a4),d0
	moveq	#0,d3			; within range
	cmp.w	-4(a6),d0
	ble	.c
	moveq	#1,d3
.c:	move.w	2(a4),d0		; category
	cmp.w	#8,d0
	bne	.cat11
	moveq	#0,d2			; fire
	tst.w	-2(a6)
	beq	.c1
	tst.w	d3
	beq	.c1
	lea	.seuils(pc),a0
.c0:	move.w	(a0)+,d1
	beq	.c1
	move.w	(a0)+,d0
	cmp.w	d1,d7
	bne	.c0
	cmp.w	G_COS_I(a5),d0
	bge	.c1
	moveq	#1,d2
.c1:	moveq	#1,d0			; weapon ready : 0 if it fires, 1 else
	tst.w	d2
	beq	.c2
	moveq	#0,d0
.c2:	move.b	d0,5(a3)
	tst.w	d2
	beq	.n
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_2f228
	cmp.w	#$1b,d7
	bne	.n
	move.w	d0,-10(a6)		; s
	lea	-24(sp),sp		; v = pos(t) - pos(s)
	OV	O_POS,d5,a0,d1
	move.l	sp,a1
	bsr	v_copy
	OV	O_POS,-10(a6),a0,d1
	move.l	sp,a1
	bsr	v_minus
	move.w	-10(a6),d0
	bsr	F_2d1ed
	move.w	d0,d2
	move.w	d4,d0
	move.w	-10(a6),d1
	move.l	sp,a0
	bsr	p_push
	lea	24(sp),sp
	bra	.n
.cat11:	cmp.w	#11,d0
	bne	.n
	tst.w	-8(a6)
	beq	.n
	tst.w	d3
	beq	.n
	move.w	G_COS_I(a5),d0
	move.w	G_COS_J(a5),d1
	cmp.w	#$1c,d7
	bne	.d
	cmp.w	#97,d0
	ble	.n
	bra	.fire
.d:	cmp.w	#$1d,d7
	bne	.e
	cmp.w	#40,d0
	ble	.n
	cmp.w	#-60,d1
	bge	.n
	bra	.fire
.e:	cmp.w	#$1e,d7
	beq	.fire
	cmp.w	#$1f,d7
	bne	.n
	cmp.w	#40,d0
	ble	.n
.fire:	move.w	d4,d0
	move.w	d6,d1
	bsr	F_2f228
	clr.w	-8(a6)
.n:	addq.w	#1,d6
	bra	.k
.f:	LEAVE_L
.seuils:
	dc.w	$18,70,$19,80,$1a,85,$1b,10,0

; --- collisions (110B, 112A) -------------------------------------------------------------------------
; a0 = vector, d0.w = r -> d0 = 1 if the vector is shorter than r (0x8ee0 : radius x 256 stored
; at 4170 ; |x| and |y| tested, then approximate length <= r x 256).
F_8ee0:
	moveq	#0,d1
	move.w	d0,d1
	lsl.l	#8,d1			; R
	move.w	d1,$4170(a5)
	swap	d1
	move.w	d1,$4172(a5)
	swap	d1
	move.l	(a0),d0
	abs_l	d0
	cmp.l	d1,d0
	bhi	.non
	move.l	4(a0),d0
	abs_l	d0
	cmp.l	d1,d0
	bhi	.non
	move.l	d1,-(sp)
	bsr	m_long
	move.l	(sp)+,d1
	cmp.l	d1,d0
	bhi	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
; d0.w = i -> d0 = first object (0-60, type >= 8) closer than the sum of the radii (half between
; two types 12) ; vector at C6B2 ; -1 else (0x28434).
F_28434:
	ENTER
	move.w	d0,d4
	lea	O_TYPE(a5),a3		; (types read in a row : next object of type >= 8 in two
	moveq	#61-1,d7		;  instructions per object ; d7 : objects left - 1)
	OV	O_POS,d4,a2,d0		; position of i
	sub.l	a1,a1			; (no pair computed)
.s:	cmp.w	#8,(a3)+
	dbge	d7,.s
	blt	.over			; (all seen)
	move.l	a3,d5			; j
	lea	O_TYPE+2(a5),a0
	sub.l	a0,d5
	lsr.l	#1,d5
	move.w	-2(a3),d6		; type of j
	cmp.w	d4,d5
	beq	.n
	OV	O_POS,d5,a1,d0		; position of j (difference in the registers ; G_COLLISION and
	OW	O_RADIUS,d5,d0		;  the radius of F_8ee0 written before m_long and at the exit, for the
	OW	O_RADIUS,d4,d1		;  last pair : same final values as the original)
	add.w	d1,d0
	cmp.w	#12,d6
	bne.s	.r
	OW	O_TYPE,d4,d1
	cmp.w	#12,d1
	bne.s	.r
	asr.w	#1,d0
.r:	moveq	#0,d3			; R = radii << 8 (F_8ee0)
	move.w	d0,d3
	lsl.l	#8,d3
	move.l	d3,a4
	move.l	(a1),d0
	sub.l	(a2),d0
	abs_l	d0
	cmp.l	d3,d0
	bhi	.n
	move.l	4(a1),d0
	sub.l	4(a2),d0
	abs_l	d0
	cmp.l	d3,d0
	bhi	.n
	bsr	.write
	move.l	a1,-(sp)
	lea	G_COLLISION(a5),a0
	bsr	m_long
	move.l	(sp)+,a1
	cmp.l	a4,d0
	bhi	.n
	move.w	d5,d0
	bra	.f
.n:	dbra	d7,.s
.over:	moveq	#-1,d0
.f:	move.l	a1,d1
	beq.s	.g
	move.w	d0,-(sp)
	bsr	.write
	move.w	(sp)+,d0
.g:	ext.l	d0
	LEAVE
; G_COLLISION = position a1 - position a2, radius a4 at $4170 (words in 68000 order, F_8ee0)
.write:
	lea	G_COLLISION(a5),a0
	move.l	(a1),d1
	sub.l	(a2),d1
	move.l	d1,(a0)+
	move.l	4(a1),d1
	sub.l	4(a2),d1
	move.l	d1,(a0)+
	move.l	8(a1),d1
	sub.l	8(a2),d1
	move.l	d1,(a0)
	move.l	a4,d1
	move.w	d1,$4170(a5)
	swap	d1
	move.w	d1,$4172(a5)
	rts
; d0.w = i : side of the player hit by i (lights A868-A886).
p_lights:
	movem.l	d4-d5,-(sp)
	OV	G_CAMERA,d0,a0,d1
	bsr	p_spherical		; (zero vector : 0, 0 ; the original : uninitialised variables)
.l:	move.w	d1,d4			; azimuth
	move.w	d2,d5			; elevation
	move.w	d5,d0
	bpl	.a
	neg.w	d0
.a:	cmp.w	#45,d0
	bge	.e
	move.w	d4,d0
	bpl	.b
	neg.w	d0
.b:	move.w	#$a86e,d1
	cmp.w	#45,d0
	blt	.v
	move.w	#$a868,d1
	cmp.w	#135,d0
	bgt	.v
	move.w	#$a87a,d1
	tst.w	d4
	bmi	.v
	move.w	#$a886,d1
	bra	.v
.e:	move.w	#$a874,d1
	tst.w	d5
	bmi	.v
	move.w	#$a880,d1
.v:	and.l	#$ffff,d1
	move.w	#$38,(a5,d1.l)
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i : collisions of i (type >= 8) (0x2b89d).
F_2b89d:
	ENTER_L 40
	move.w	d0,d4
	bsr	F_28434
	move.w	d0,d5			; j
	cmp.w	#-1,d5
	bne	.a
	move.b	#-1,O_C078(a5,d4.w)
	bra	.f
.a:	tst.w	$bc(a5)
	bne	.b
	tst.w	d5
	beq	.f
	tst.w	d4
	beq	.f
.b:	lea	G_COLLISION(a5),a0
	bsr	m_norm
	OV	O_SPEED,d4,a0,d0		; rel = speed of i - speed of j, normalised (-12)
	lea	-12(a6),a1
	bsr	v_copy
	OV	O_SPEED,d5,a0,d0
	lea	-12(a6),a1
	bsr	v_minus
	lea	-12(a6),a0
	bsr	m_norm
	OW	O_TYPE,d4,d6		; t
	cmp.w	#8,d6
	blt	.f
	cmp.w	#13,d6
	bgt	.f
	cmp.w	#9,d6		; asteroid against asteroid (0x2bbb6)
	bne	.t10
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	bne	.f
	OW	O_SCREEN_X,d4,d0
	cmp.w	#NO_SCREEN,d0
	bne.s	.t9
	move.w	d4,d0
	bsr	F_286e6
	bra	.f
.t9:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_2b816
	bra	.f
.t10:	cmp.w	#10,d6
	bne	.t11
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_collision_missile
	bra	.f
.t11:	cmp.w	#11,d6
	bne	.t12
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_collision_decoy
	bra	.f
.t12:	cmp.w	#12,d6
	blt	.shot
	move.w	d4,d0
	move.w	d5,d1
	lea	-12(a6),a0
	bsr	p_collision_ship
	bra	.f
.shot:	OB	O_SHOOTER,d4,d0		; type 8 : shot
	cmp.w	d5,d0
	beq	.f
	OW	O_TYPE,d5,d0
	cmp.w	#11,d0
	blt	.imp
	tst.w	d5
	bne	.c
	move.w	d4,d0
	bsr	p_lights
.c:	OB	O_SHOOTER,d4,d0
	move.w	d5,d1
	bsr	dral_seen		; (SM2 : the disguise of the captured Dralthi)
	move.b	O_SHOOTER(a5,d4.w),O_CA3C(a5,d5.w)
	addq.b	#4,O_C942(a5,d5.w)
	OW	O_BB8E,d4,d0		; dmg = C17A - timer / 2
	ext.l	d0
	divs.w	#2,d0
	OW	O_C17A,d4,d7
	sub.w	d0,d7
	OV	O_SPEED,d4,a0,d0		; f = normalised speed x (dmg << 8) (-24)
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	bsr	m_norm
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	lea	-24(a6),a0
	bsr	v_times
	lea	G_COLLISION(a5),a0
	bsr	v_neg
	lea	G_COLLISION(a5),a0
	lea	-24(a6),a1
	move.w	d5,d0
	bsr	p_push_rotate
	move.w	d4,d0
	move.w	d5,d1
	move.w	d7,d2
	lea	-12(a6),a0
	bsr	p_damage
.imp:	OW	O_SIZE,d4,d7		; the shot becomes an impact
	OB	O_SHOOTER,d4,d2
	move.w	d4,d0
	moveq	#$33,d1
	bsr	F_2cacc
	add.w	d7,d7
	OWS	O_SIZE,d4,d7,d0
	OV	O_SPEED,d5,a0,d0
	OV	O_SPEED,d4,a1,d0
	bsr	v_copy
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	bne	.f
	move.w	d5,d0			; (asteroid hit)
	moveq	#3,d1
	bsr	F_2b816
.f:	LEAVE_L
; d0.w = i, d1.w = j : missile i against j (0x2bade).
p_collision_missile:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OB	O_SHOOTER,d4,d0
	cmp.w	d5,d0
	beq	.f
	tst.b	O_AE75(a5,d4.w)
	bgt	.f
	move.w	d4,box_obj		; (0x48610 : the missile on the screen ? cockpit.i, disp_48610)
	clr.w	box_ans
	move.l	#$48610,d0
	bsr	call_display
	tst.w	box_ans
	bne	.e
	tst.w	$6624(a5)
	beq	.over
	tst.w	d5
	beq	.e
.over:	move.w	d4,d0
	bsr	F_286e6
	bra	.f
.e:	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
.f:	movem.l	(sp)+,d4-d5
	rts
; d0.w = i, d1.w = j : decoy i against j : push (speed x mass), then explosion (0x2bb31).
p_collision_decoy:
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OB	O_SHOOTER,d4,d0
	cmp.w	d5,d0
	bne	.a
	tst.b	O_AE75(a5,d4.w)
	bgt	.f
.a:	OV	O_SPEED,d4,a0,d0
	move.l	sp,a1
	bsr	v_copy
	OW	O_MASS,d4,d0
	and.l	#$ffff,d0
	lsl.l	#8,d0
	move.l	sp,a0
	bsr	v_times
	lea	G_COLLISION(a5),a0
	bsr	v_neg
	lea	G_COLLISION(a5),a0
	move.l	sp,a1
	move.w	d5,d0
	bsr	p_push_rotate
	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	OV	O_SPEED,d4,a0,d0
	bsr	v_zero
.f:	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts
; d0 = num, d1 = den -> d0 = (num << 8) / den, bounded to [0x40, 0x400].
bound_ratio:
	asl.l	#8,d0
	divs.l	d1,d0
	cmp.l	#$40,d0
	bge	.a
	moveq	#$40,d0
.a:	cmp.l	#$400,d0
	ble	.b
	move.l	#$400,d0
.b:	rts
; d0.w = i, d1.w = j, a0 = normalised relative speed : ship i against j (0x2bbef).
p_collision_ship:
	ENTER_L 108
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; rel
	bsr	v_copy
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	beq	.a1
	cmp.w	#10,d0
	bne	.b
	cmp.b	#-1,O_SHOOTER(a5,d5.w)
	bne	.b
.a1:	move.w	d5,box_obj		; (0x48610 : j on the screen ? cockpit.i, disp_48610)
	clr.w	box_ans
	move.l	#$48610,d0
	bsr	call_display
	tst.w	box_ans
	bne	.b
	tst.w	$6624(a5)
	beq	.a2
	tst.w	d4
	beq	.b
.a2:	move.w	d5,d0
	bsr	F_286e6
.b:	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	beq	.c
	cmp.w	#12,d0
	beq	.c
	cmp.w	#13,d0
	bne	.f
.c:	OB	O_C078,d4,d0
	cmp.w	d5,d0
	beq	.f
	moveq	#$1c,d0
	move.w	d4,d1
	moveq	#10,d2
	bsr	F_84b2
	move.b	d4,O_C078(a5,d5.w)
	move.b	d5,O_C078(a5,d4.w)
	lea	G_COLLISION(a5),a0	; c (-24)
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	bsr	m_long
	move.l	d0,d6			; L
	OW	O_RADIUS,d4,d0
	OW	O_RADIUS,d5,d1
	add.w	d1,d0
	ext.l	d0
	asl.l	#8,d0			; R
	move.l	d6,d1
	bsr	m_fdiv
	cmp.l	#$7d000,d0
	ble	.q
	move.l	#$7d000,d0
.q:	move.l	d0,d6			; q
	OV	O_POS,d4,a0,d0		; position of j = position of i + c x q
	OV	O_POS,d5,a1,d0
	bsr	v_copy
	OV	O_POS,d5,a0,d0
	lea	-24(a6),a1
	move.l	d6,d0
	bsr	v_add_times
	OV	O_SPEED,d4,a0,d0		; A = projection of vi on c (-36)
	lea	-24(a6),a1
	lea	-36(a6),a2
	bsr	p_project
	OV	O_SPEED,d4,a0,d0		; B = vi - A (-48)
	lea	-48(a6),a1
	bsr	v_copy
	lea	-36(a6),a0
	lea	-48(a6),a1
	bsr	v_minus
	OV	O_SPEED,d5,a0,d0		; Cj = projection of vj on c (-60)
	lea	-24(a6),a1
	lea	-60(a6),a2
	bsr	p_project
	lea	-36(a6),a0		; D = A - Cj (-72)
	lea	-72(a6),a1
	bsr	v_copy
	lea	-60(a6),a0
	lea	-72(a6),a1
	bsr	v_minus
	lea	-72(a6),a0		; dmg = m16(m16(|D| >> 8)^2) >> 1
	bsr	m_long
	asr.l	#8,d0
	muls.w	d0,d0
	asr.w	#1,d0
	move.w	d0,-74(a6)
	OW	O_MASS,d4,d0		; mi
	and.l	#$ffff,d0
	move.l	d0,-78(a6)
	OW	O_MASS,d5,d1		; mj
	and.l	#$ffff,d1
	move.l	d1,-82(a6)
	add.l	d0,d1
	move.l	d1,d7			; M
	sub.l	-82(a6),d0
	move.l	d7,d1
	bsr	bound_ratio
	move.l	d0,d6			; q1
	lea	-108(a6),a2		; t = D x q1 + Cj (-108)
	bsr	.t
	lea	-108(a6),a0		; e = fmul(|t|, mi x 0x600) + 0xA00
	bsr	m_long
	move.l	-78(a6),d1
	mulu.l	#$600,d1
	bsr	m_fmul
	add.l	#$a00,d0
	move.l	d0,-86(a6)
	lea	-108(a6),a0		; vi += t
	OV	O_SPEED,d4,a1,d0
	bsr	v_plus
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bne	.j
	lea	-48(a6),a0		; f = -normalise(B) x e (in B)
	bsr	m_norm
	lea	-48(a6),a0
	bsr	v_neg
	move.l	-86(a6),d0
	lea	-48(a6),a0
	bsr	v_times
	lea	-24(a6),a0
	lea	-48(a6),a1
	move.w	d4,d0
	bsr	p_torque_impact
	lea	-12(a6),a0		; damage of j on i, direction -rel
	lea	-48(a6),a1
	bsr	v_copy
	lea	-48(a6),a0
	bsr	v_neg
	move.w	d5,d0
	move.w	d4,d1
	move.w	-74(a6),d2
	lea	-48(a6),a0
	bsr	p_damage
.j:	OV	O_SPEED,d5,a0,d0		; B2 = vj - Cj (-48)
	lea	-48(a6),a1
	bsr	v_copy
	lea	-60(a6),a0
	lea	-48(a6),a1
	bsr	v_minus
	move.l	-78(a6),d0		; q2 = ratio(mi + mi, M)
	add.l	d0,d0
	move.l	d7,d1
	bsr	bound_ratio
	move.l	d0,d6
	lea	-108(a6),a2
	bsr	.t
	lea	-108(a6),a0		; vj += t
	OV	O_SPEED,d5,a1,d0
	bsr	v_plus
	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	bne	.k
	lea	-48(a6),a0
	bsr	m_norm
	lea	-48(a6),a0
	bsr	v_neg
	move.l	-86(a6),d0
	lea	-48(a6),a0
	bsr	v_times
	lea	G_COLLISION(a5),a0
	bsr	v_neg
	lea	G_COLLISION(a5),a0	; (copy : p_torque_impact reads the point then the force)
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	lea	-48(a6),a1
	move.w	d5,d0
	bsr	p_torque_impact
	move.w	d4,d0
	move.w	d5,d1
	move.w	-74(a6),d2
	lea	-12(a6),a0
	bsr	p_damage
.k:	OW	O_TYPE,d5,d0
	cmp.w	#13,d0
	bne	.f
	OV	O_SPEED,d4,a0,d0		; type 13 : i moves back and takes its speed
	OV	O_POS,d4,a1,d0
	bsr	v_minus
	OLS	O_SETPOINT,d4,#0,d0
	OV	O_SPEED,d5,a0,d0
	OV	O_SPEED,d4,a1,d0
	bsr	v_copy
.f:	LEAVE_L
.t:	lea	-72(a6),a0		; a2 = D x q (d6) + Cj
	move.l	a2,a1
	bsr	v_copy
	move.l	d6,d0
	move.l	a2,a0
	bsr	v_times
	lea	-60(a6),a0
	move.l	a2,a1
	bra	v_plus
; d0.w = j, a0 = force, a1 = point (in the frame of j), d1 = k : rotation speeds of j +=
; (point x force) / k, bounded to +-30.
p_rotate:
	ENTER
	move.w	d0,d4
	move.l	d1,d5			; k
	move.l	a0,a2			; a
	move.l	a1,a3			; b
	lea	.axes(pc),a4
.ax:	move.w	(a4)+,d6		; array
	beq	.b
	move.w	(a4)+,d0		; u
	move.w	(a4)+,d1		; v
	move.l	(a3,d0.w),d0
	move.l	(a2,d1.w),d1
	bsr	m_fmul
	move.l	d0,d7
	move.w	(a4)+,d0		; w
	move.w	(a4)+,d1		; x
	move.l	(a3,d0.w),d0
	move.l	(a2,d1.w),d1
	bsr	m_fmul
	sub.l	d0,d7
	move.l	d7,d0
	move.l	d5,d1
	bsr	m_fdiv
	asr.l	#8,d0
	moveq	#0,d1
	move.w	d6,d1
	move.w	d4,d2
	add.w	d2,d2
	add.w	d2,d1
	add.w	d0,(a5,d1.l)
	bra	.ax
.b:	move.w	d4,d1
	add.w	d1,d1
	lea	O_PITCH(a5,d1.w),a0	; bounded (0x28cc1)
	bsr	.borne
	lea	O_YAW(a5,d1.w),a0
	bsr	.borne
	lea	O_ROLL(a5,d1.w),a0
	bsr	.borne
	LEAVE
.borne:	cmp.w	#30,(a0)
	ble	.b1
	move.w	#30,(a0)
.b1:	cmp.w	#-30,(a0)
	bge	.b2
	move.w	#-30,(a0)
.b2:	rts
.axes:	dc.w	O_ROLL,0,4,4,0	; roll : b.x a.y - b.y a.x
	dc.w	O_YAW,0,8,8,0		; yaw : b.x a.z - b.z a.x
	dc.w	O_PITCH,8,4,4,8	; pitch : b.z a.y - b.y a.z
	dc.w	0
; d0.w = j, a0 = point, a1 = force (world) : torque of the impact (0x28ae9) ; type 12 : 0x2cfd7.
p_torque_impact:
	ENTER_L 24
	move.w	d0,d4
	move.l	a0,a2
	move.l	a1,a0			; force in the frame of j
	lea	-12(a6),a1
	move.w	d4,d0
	bsr	v_frame
	move.l	a2,a0			; point
	lea	-24(a6),a1
	move.w	d4,d0
	bsr	v_frame
	OW	O_INERTIA,d4,d0		; C9BA / (radius x 0x123c)
	and.l	#$ffff,d0
	lsl.l	#8,d0
	move.l	d0,d5
	OW	O_RADIUS,d4,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	#$123c,d1
	bsr	m_fmul
	move.l	d0,d1
	move.l	d5,d0
	bsr	m_fdiv
	move.l	d0,d1
	move.w	d4,d0
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	p_rotate
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bne	.f
	move.w	d4,d0
	bsr	F_2cfd7
.f:	LEAVE_L
; d0.w = j, a0 = point, a1 = force (world) : impact (0x28802) : rotations += (point x force) /
; inertia ; speed += force x (0x16a - |point| off axis) / (mass x 0x16a).
p_push_rotate:
	ENTER_L 24
	move.w	d0,d4
	move.l	a0,a2
	move.l	a1,a0			; a : force in the frame of j
	lea	-12(a6),a1
	move.w	d4,d0
	bsr	v_frame
	move.l	a2,a0			; b : point
	lea	-24(a6),a1
	move.w	d4,d0
	bsr	v_frame
	OW	O_INERTIA,d4,d0
	and.l	#$ffff,d0
	lsl.l	#8,d0
	OW	O_RADIUS,d4,d1
	ext.l	d1
	asl.l	#8,d1
	bsr	m_fdiv
	move.l	d0,d1
	move.w	d4,d0
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	p_rotate
	OW	O_MASS,d4,d1		; r1 = fmul(0x16a, mass << 8)
	and.l	#$ffff,d1
	lsl.l	#8,d1
	move.l	#$16a,d0
	bsr	m_fmul
	move.l	d0,d7
	OV	O_SPEED,d4,a3,d0
	lea	.ax(pc),a4
	moveq	#3-1,d6
.c:	move.w	(a4)+,d0
	move.w	(a4)+,d1
	move.l	-24(a6,d0.w),d0
	move.l	-24(a6,d1.w),d1
	bsr	m_hypot
	move.l	#$16a,d1
	sub.l	d0,d1
	move.w	(a4)+,d0
	move.l	-12(a6,d0.w),d0
	bsr	m_fmul
	move.l	d7,d1
	bsr	m_fdiv
	add.l	d0,(a3)+
	dbra	d6,.c
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bne	.f
	move.w	d4,d0
	bsr	F_2cfd7
.f:	LEAVE_L
.ax:	dc.w	4,8,0,0,8,4,0,4,8
; d0.w = i : shock ; if the pilot does not hold, state 8 (shaken) for 5 to 11 steps (0x2cfd7).
F_2cfd7:
	tst.w	d0
	beq	.r
	ENTER
	move.w	d0,d4
	OW	O_STATE,d4,d0
	cmp.w	#9,d0
	beq	.f
	move.w	d4,d0
	bsr	fiche
	move.w	$20(a0),d5
	add.w	$22(a0),d5
	add.w	$24(a0),d5		; d
	move.w	d4,d1
	add.w	d1,d1
	moveq	#0,d6
	lea	O_PITCH(a5,d1.w),a0
	bsr	.abs
	lea	O_YAW(a5,d1.w),a0
	bsr	.abs
	lea	O_ROLL(a5,d1.w),a0
	bsr	.abs
	move.w	d6,d1
	ext.l	d1
	divs.w	d5,d1
	move.w	d4,d0
	bsr	F_46036
	tst.w	d0
	bne	.f
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_4588f
	moveq	#6,d0
	bsr	m_random
	addq.w	#5,d0
	OWS	O_BB8E,d4,d0,d1
.f:	LEAVE
.r:	rts
.abs:	move.w	(a0),d0
	bpl	.a1
	neg.w	d0
.a1:	add.w	d0,d6
	rts
; d0.w = i, d1.w = x -> d0 = 1 if the steadiness of the pilot exceeds random(min(8, x)) (0x46036).
F_46036:
	movem.l	d4-d5,-(sp)
	move.w	d1,d5
	bsr	o_hold
	move.w	d0,d4
	moveq	#8,d0
	cmp.w	d5,d0
	ble	.a
	move.w	d5,d0
.a:	bsr	m_random
	cmp.w	d0,d4
	sgt	d0
	and.l	#1,d0
	movem.l	(sp)+,d4-d5
	rts

; --- lifetime, explosions (112A, 1135) ---------------------------------------------------------------
F_2acd2:				; d0.w = s -> timer BB8E counts down to -1
	add.w	d0,d0
	cmp.w	#-1,O_BB8E(a5,d0.w)
	beq	.a
	subq.w	#1,O_BB8E(a5,d0.w)
.a:	move.w	O_BB8E(a5,d0.w),d0
	ext.l	d0
	rts
F_286b8:				; -> d0 = first free object among 10-60 (off screen), or -1
	moveq	#10,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	tst.w	O_TYPE(a5,d1.w)
	bne	.n
	move.w	#NO_SCREEN,O_SCREEN_X(a5,d1.w)
	rts
.n:	addq.w	#1,d0
	cmp.w	#61,d0
	blt	.s
	moveq	#-1,d0
	rts
F_2e647:				; d0.w = s -> original shooter (going up C30E)
.s:	cmp.w	#-1,d0
	beq	.f
	move.b	O_SHOOTER(a5,d0.w),d1
	ext.w	d1
	cmp.w	d0,d1
	beq	.f
	cmp.w	#-1,d1
	beq	.f
	move.w	d1,d0
	bra	.s
.f:	ext.l	d0
	rts
F_2e008:				; no more friend in flight : next wave
	cmp.w	#-1,$660b(a5)
	beq	.f
	moveq	#0,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#12,O_TYPE(a5,d1.w)
	bne	.n
	cmp.w	#1,O_TEAM(a5,d1.w)
	beq	.f
.n:	addq.w	#1,d0
	cmp.w	#10,d0
	blt	.s
	bra	F_312dd
.f:	rts
; d0.w = s, d1.w = power : blast of explosion s on the ships 0-9 (0x2e67f).
F_2e67f:
	ENTER_L 12
	move.w	d0,d4
	move.w	d1,d5
	moveq	#0,d6			; v
.v:	cmp.w	d4,d6
	beq	.n
	OW	O_TYPE,d6,d0
	cmp.w	#12,d0
	blt	.n
	OV	O_POS,d6,a0,d0		; d = pos(v) - pos(s)
	lea	-12(a6),a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_minus
	lea	-12(a6),a0
	bsr	m_long
	bsr	en_word
	OW	O_RADIUS,d6,d1
	sub.w	d1,d0
	bpl	.d
	moveq	#0,d0			; di
.d:	cmp.w	#1000,d0
	bgt	.n
	moveq	#40,d1
	cmp.w	#750,d0
	bgt	.k
	moveq	#30,d1
	cmp.w	#500,d0
	bgt	.k
	move.w	d0,d2
	lea	.interp(pc),a0
	bsr	F_46435
	move.w	d0,d1
.k:	move.w	d5,d0			; dmg = (power / k) / k
	ext.l	d0
	divs.w	d1,d0
	ext.l	d0
	divs.w	d1,d0
	tst.w	d6
	bne	.d1
	mulu.w	#3,d0
	asr.w	#2,d0
	cmp.w	#1,d0
	bge	.d1
	moveq	#1,d0
.d1:	cmp.w	#1,d0
	ble	.n
	move.w	d0,d7			; dmg
	lea	-12(a6),a0		; push : d normalised x (dmg << 8) / mass
	bsr	m_norm
	lea	-12(sp),sp
	lea	-12(a6),a0
	move.l	sp,a1
	bsr	v_copy
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	sp,a0
	bsr	v_times
	OW	O_MASS,d6,d0
	and.l	#$ffff,d0
	lsl.l	#8,d0
	move.l	sp,a0
	bsr	v_div
	move.l	sp,a0
	OV	O_SPEED,d6,a1,d0
	bsr	v_plus
	lea	12(sp),sp
	move.w	d4,d0
	bsr	F_2e647
	move.w	d7,d2
	cmp.w	#100,d2
	ble	.m
	moveq	#100,d2
.m:	move.w	d6,d1
	lea	-12(a6),a0
	bsr	p_damage
.n:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.v
	LEAVE_L
.interp:
	dc.w	0,500,8,25
; d0.w = s -> d0 = s : start of the explosion of a projectile (class 0x30 or 0x32, blast,
; sound effect) ; ships : explosion 0x2e449 (0x2e449).
F_2e449:
	ENTER
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.a
	move.w	d4,d0
	bsr	p_explosion_ship
	bra	.f
.a:	moveq	#$32,d1
	cmp.w	#$1b,O_CLASS(a5,d7.w)
	beq	.a1
	cmp.w	#9,O_TYPE(a5,d7.w)
	bne	.a2
.a1:	moveq	#$30,d1
.a2:	OB	O_SHOOTER,d4,d2
	move.w	d4,d0
	bsr	F_2cacc
	cmp.w	#9,O_TYPE(a5,d7.w)
	bne	.b
	move.w	#$380,O_SIZE(a5,d7.w)
.b:	move.w	d4,d0
	bsr	fiche
	move.w	$12(a0),d1
	move.w	d4,d0
	bsr	F_2e67f
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	beq	.c
	moveq	#4,d0
	move.w	d4,d1
	moveq	#10,d2
	bsr	F_84b2
.c:	move.w	d4,d0
.f:	ext.l	d0
	LEAVE
; d0.w = src, d1.w = s -> d0 = 1 if s is destroyed by src (0x2e7c5).
F_2e7c5:
	ENTER
	move.w	d0,d4			; src
	move.w	d1,d5			; s
	move.w	d5,d7
	add.w	d7,d7
	cmp.w	#10,d5
	bge	.b
	OB	O_D1A2,d5,d6		; p
	cmp.w	#-1,d6
	beq	.b
	cmp.w	#8,d6
	beq	.b
	cmp.w	#8,d6
	ble	.h
	move.w	d6,d0
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d10
	tst.w	d0
	beq	.h
	move.w	d6,d0			; named pilot : he escapes (once)
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d2b
	move.b	#-25,O_ENL(a5,d5.w)
	move.w	d5,d0
	moveq	#$15,d1
	bsr	F_45841
	move.b	O_D22C(a5,d5.w),d0
	ext.w	d0
	ext.l	d0
	divs.w	#2,d0
	move.b	d0,O_D22C(a5,d5.w)
	move.w	d5,d0
	moveq	#6,d1
	bsr	F_24410
	bra	.non
.h:	moveq	#1,d0
	bsr	m_random
	tst.w	d0
	beq	.non
.b:	cmp.w	#9,O_STATE(a5,d7.w)
	bne	.c
	cmp.w	#12,O_TYPE(a5,d7.w)
	bge	.non
.c:	tst.w	d5
	bne	.d
	tst.w	$ba(a5)
	beq	.non
	move.w	#1,$9e2c(a5)
	move.w	#4,$ae(a5)
	bra	.aye
.d:	cmp.w	$6626(a5),d5
	bne	.e
	move.w	#-1,$6626(a5)
.e:	move.w	d4,d0
	bsr	F_2e647
	cmp.w	#-1,d0
	beq	.g
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.g
	move.w	d5,d1
	bsr	F_2e30a
.g:	move.w	d5,d0
	bsr	F_2e449
.aye:	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	LEAVE
; d0.w = s : s destroyed by the player (cheat Ctrl K, loop.i) : 0x2e7c5 without its chance of a
; survival ; a named pilot escapes as from a shot -> d0 = 1 if destroyed.
cheat_kill:
	ENTER
	moveq	#0,d4			; (src : the player)
	move.w	d0,d5
	move.w	d5,d7
	add.w	d7,d7
	cmp.w	#10,d5
	bge	.d
	OB	O_D1A2,d5,d6
	cmp.w	#8,d6			; (-1, 0-8 : not a named pilot)
	ble	.d
	move.w	d6,d0
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d10
	tst.w	d0
	beq	.d
	moveq	#0,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.f
.d:	cmp.w	$6626(a5),d5
	bne	.e
	move.w	#-1,$6626(a5)
.e:	move.w	d4,d0
	bsr	F_2e647
	cmp.w	#-1,d0
	beq	.g
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.g
	move.w	d5,d1
	bsr	F_2e30a
.g:	move.w	d5,d0
	bsr	F_2e449
	moveq	#1,d0
.f:	LEAVE
; d0.w = s : death of ship s : 7 animated debris and 8 fragments around him (0x2e03b).
F_2e03b:
	ENTER
	move.w	d0,d4
	bsr	F_286e6
	bsr	F_2e008
	moveq	#3,d0
	bsr	m_random
	mulu.w	#$e,d0
	move.w	d0,d6			; series
	moveq	#0,d7
.dbr:	bsr	F_286b8
	move.w	d0,d5			; k
	cmp.w	#-1,d5
	beq	.ecl
	move.w	d7,d1
	add.w	d1,d1
	add.w	d6,d1
	move.w	$d1c(a5,d1.w),d1
	moveq	#-1,d2
	move.w	d5,d0
	bsr	F_2cacc
	OWS	O_BB8E,d5,#$28,d0
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_project_debris
	addq.w	#1,d7
	ifd	PERF_BOOM
	cmp.w	#PERF_DEBRIS,d7
	else
	cmp.w	#7,d7
	endc
	blt	.dbr
.ecl:	moveq	#0,d7
.e:	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_project_debris
	moveq	#3,d0
	bsr	m_random
	add.w	#16,d0
	move.w	d5,d1
	add.w	d1,d1
	move.w	d0,O_BEB2(a5,d1.w)
	move.w	#4,O_TYPE(a5,d1.w)
	move.w	#$3c,O_CLASS(a5,d1.w)
	move.w	#$28,O_BB8E(a5,d1.w)
	addq.w	#1,d7
	ifd	PERF_BOOM
	cmp.w	#PERF_FRAGS,d7
	else
	cmp.w	#8,d7
	endc
	blt	.e
.f:	LEAVE
; d0.w = s, d1.w = k : k around s, random speed + that of s / 2.
p_project_debris:
	movem.l	d4-d5/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	moveq	#50,d0
	move.l	sp,a0
	bsr	vector_random
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	bsr	v_copy
	move.l	sp,a0
	OV	O_POS,d5,a1,d0
	bsr	v_plus
	OV	O_SPEED,d5,a2,d0
	moveq	#25,d0
	move.l	a2,a0
	bsr	vector_random
	OV	O_SPEED,d4,a0,d0
	move.l	sp,a1
	bsr	v_copy
	move.l	sp,a0
	move.l	#$200,d0
	bsr	v_div
	move.l	sp,a0
	move.l	a2,a1
	bsr	v_plus
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; Lifetime, at each step, of the objects 0-60 according to their type (timer BB8E) (0x2acf9).
F_2acf9:
	ENTER
	moveq	#0,d4			; s
.s:	move.w	d4,d7
	add.w	d7,d7
	move.w	O_TYPE(a5,d7.w),d0
	cmp.w	#13,d0			; (types 4, 6, 7, 8, 10 to 13 only : the others, empty
	bhi	.n			;  cells included, do nothing)
	move.w	#%0011110111010000,d1
	btst	d0,d1
	beq	.n
	cmp.w	#4,d0
	bne	.t6
	cmp.w	#$3c,O_CLASS(a5,d7.w)
	bne	.n
	move.w	d4,d0
	bsr	F_2acd2
	bra	.t6b
.t6:	cmp.w	#6,d0
	bne	.t7
	move.w	d4,d0
	bsr	F_2acd2
.t6b:	cmp.w	#-1,d0
	bne	.n
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	bne	.n
	bra	.over
.t7:	cmp.w	#7,d0
	bne	.t8
	move.w	O_CLASS(a5,d7.w),d0
	cmp.w	#$1b,d0
	beq	.over
	cmp.w	#$37,d0
	bne	.n
.over:	move.w	d4,d0
	bsr	F_286e6
	bra	.n
.t8:	cmp.w	#8,d0
	bne	.t10
	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	bne	.n
	cmp.w	#$1b,O_CLASS(a5,d7.w)
	bne	.over
	OB	O_SHOOTER,d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra	.n
.t10:	cmp.w	#10,d0
	bne	.t11
	tst.b	O_AE75(a5,d4.w)
	ble	.t10b
	subq.b	#1,O_AE75(a5,d4.w)
.t10b:	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	bne	.n
.expl:	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra	.n
.t11:	cmp.w	#11,d0
	bne	.t12
	clr.b	O_C458(a5,d4.w)
	tst.b	O_AE75(a5,d4.w)
	ble	.t11b
	subq.b	#1,O_AE75(a5,d4.w)
.t11b:	cmp.w	#1,O_C364(a5,d7.w)
	bne	.t11c
	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	bgt	.n
	move.w	#4,O_C364(a5,d7.w)
	move.w	d4,d0
	bsr	fiche
	move.w	$e(a0),O_BB8E(a5,d7.w)	; (low word of the long +0xC)
	cmp.w	#$1c,O_CLASS(a5,d7.w)
	bne	.n
	OV	O_SPEED,d4,a0,d0
	OV	O_FRONT,d4,a1,d0
	move.l	a0,a2
	bsr	p_project
	bra	.n
.t11c:	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	ble	.expl
	bra	.n
.t12:	cmp.w	#12,d0
	beq	.v
	cmp.w	#13,d0
	bne	.n
.v:	clr.b	O_C458(a5,d4.w)		; ships
	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	ble	.v0
	cmp.w	#1,O_MANOEUVRE(a5,d7.w)
	bne	.v1
	lsr.w	O_SIZE(a5,d7.w)
.v1:	cmp.w	#9,O_STATE(a5,d7.w)
	bne	.v8
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.v8
	cmp.w	#7,O_BB8E(a5,d7.w)	; agony of a big ship : the main explosion at 7 (0x2e36e,
	bne.s	.va			;  0x2e67f), else secondary ones while 0xae23(100) < 50 (0x2d666)
	move.w	d4,d0
	bsr	F_2e36e
	move.w	d4,d0
	bsr	fiche
	move.w	$12(a0),d1
	move.w	d4,d0
	bsr	F_2e67f
	bra	.v8
.vs:	move.w	d4,d0
	bsr	F_2d666
.va:	moveq	#100,d0
	moveq	#0,d1
	bsr	F_ae23
	cmp.w	#50,d0
	bcs.s	.vs
	bra	.v8
.v0:	tst.w	O_BB8E(a5,d7.w)
	bne	.v8
	cmp.w	#9,O_STATE(a5,d7.w)
	bne	.vm
	cmp.w	#-1,G_WINGMAN(a5)
	beq	.vd
	tst.b	O_CA3C(a5,d4.w)
	bne	.vd
	cmp.w	#1,O_TEAM(a5,d7.w)
	bne	.vd
	moveq	#100,d0
	bsr	m_random
	cmp.w	#10,d0
	bge	.vd
	move.w	G_WINGMAN(a5),d0
	moveq	#6,d1
	bsr	F_24410
.vd:	move.w	d4,d0
	bsr	F_2e03b
	bra	.n
.vm:	move.w	O_MANOEUVRE(a5,d7.w),d0
	bne	.vm1
	cmp.w	#7,O_C364(a5,d7.w)
	beq	.v8
	OB	O_SHOOTER,d4,d0
	cmp.w	d4,d0
	beq	.vm0
	move.w	d4,d0
	bsr	F_286e6
	bra	.v8
.vm0:	OB	O_C8AE,d4,d1
	moveq	#-1,d2
	move.w	d4,d0
	bsr	F_2cacc
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_45841
	bra	.v8
.vm1:	cmp.w	#1,d0
	bne	.v8
	cmp.w	#2,O_TEAM(a5,d7.w)
	beq	.v8
	move.w	O_RECORD(a5,d7.w),d0
	muls.w	#$2a,d0
	move.b	#2,$6ea6(a5,d0.l)
	move.w	d4,d0
	bsr	F_286e6
.v8:	cmp.w	#8,O_CLASS(a5,d7.w)
	bne	.n
	tst.w	$b8(a5)
	beq	.n
	tst.b	$c9c(a5)
	beq	.n
	moveq	#0,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.n
	moveq	#0,d0
	move.w	d4,d1
	bsr	F_27ead
	cmp.w	#700,G_DIST(a5)
	bge	.n
	cmp.w	#75,G_COS_I(a5)
	ble	.n
	cmp.w	#70,G_COS_J(a5)
	ble	.n
	move.w	d4,$662e(a5)
	move.w	#1,$ae(a5)
.n:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.s
	LEAVE

; --- damage (1135) -----------------------------------------------------------------------------------
; d0.w = src, d1.w = tgt, d2.w = dmg, a0 = direction (from tgt to src, normalised) -> d0 (0x2d349) :
; type 11 : counter C17A ; ships : front / rear shield, armour, then systems.
p_damage:
	ENTER
	move.w	d0,d4			; src
	move.w	d1,d5			; tgt
	move.w	d2,d6			; dmg
	move.l	a0,a2			; d
	move.w	d5,d7
	add.w	d7,d7
	tst.w	d5			; cheat : invulnerability of the player (Ctrl I)
	bne.s	.inv
	tst.b	cheat_invul
	bne	.zero
.inv:	tst.w	$ba(a5)
	bne	.a
	tst.w	d5
	beq	.zero
.a:	tst.w	d6
	beq	.zero
	cmp.w	#9,O_STATE(a5,d7.w)
	beq	.zero
	cmp.w	#11,O_TYPE(a5,d7.w)
	blt	.zero
	bgt	.v			; (type 11 :)
	add.w	d6,O_C17A(a5,d7.w)
	move.w	d5,d0
	bsr	fiche
	move.w	$10(a0),d0		; limit
	cmp.w	#-1,d0
	beq	.zero
	cmp.w	O_C17A(a5,d7.w),d0
	bgt	.c17
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.f
.c17:	move.w	O_C17A(a5,d7.w),d0
	bra	.f
.v:	tst.w	d5
	bne	.b
	bsr	F_5537
.b:	cmp.w	#-1,d4
	beq	.c
	cmp.w	G_WINGMAN(a5),d5
	bne	.c
	tst.b	O_SHOOTER(a5,d4.w)
	bne	.c
	move.w	d5,d0			; the wingman hit by the player
	moveq	#10,d1
	bsr	F_24410
.c:	moveq	#0,d3			; shot
	cmp.w	#-1,d4
	beq	.c1
	OW	O_TYPE,d4,d0
	cmp.w	#8,d0
	bne	.c1
	moveq	#1,d3
.c1:	move.w	d3,-(sp)
	move.l	a2,a0			; front / rear shield
	OV	O_FRONT,d5,a1,d0
	bsr	m_scal
	move.w	d5,d1
	add.w	d1,d1
	add.w	d1,d1
	tst.l	d0
	ble	.c2
	addq.w	#2,d1
.c2:	lea	O_C430(a5,d1.w),a3
	sub.w	(a3),d6
	tst.w	d6
	bgt	.d
	neg.w	d6
	move.w	d6,(a3)
	tst.w	(sp)+
	beq	.zero
	moveq	#$a,d0
	moveq	#10,d2
	tst.w	d5
	beq	.c3
	moveq	#1,d2
.c3:	move.w	d5,d1
	bsr	F_84b2
	bra	.zero
.d:	clr.w	(a3)
	tst.w	(sp)+
	beq	.d1
	moveq	#9,d0
	moveq	#10,d2
	tst.w	d5
	beq	.d0
	moveq	#2,d2
.d0:	move.w	d5,d1
	bsr	F_84b2
.d1:	move.l	a2,a0			; armour : front / rear, or left / right
	OV	O_RIGHT,d5,a1,d0
	bsr	m_scal
	move.l	a2,a0
	OV	O_FRONT,d5,a1,d1
	movem.l	d0,-(sp)
	bsr	m_scal
	moveq	#0,d3			; (after m_scal, which destroys d3)
	tst.l	d0
	ble	.d2
	moveq	#1,d3
.d2:	movem.l	(sp)+,d0
	cmp.l	#$b5,d0
	ble	.d3
	moveq	#3,d3
	bra	.d4
.d3:	cmp.l	#-$b5,d0
	bge	.d4
	moveq	#2,d3
.d4:	move.w	d3,-(sp)		; k
	move.w	d5,d1
	lsl.w	#3,d1
	add.w	d3,d1
	add.w	d3,d1
	lea	O_C85E(a5,d1.w),a3
	sub.w	(a3),d6
	tst.w	d6
	bgt	.e
	neg.w	d6
	move.w	d6,(a3)
	addq.l	#2,sp
	bra	.zero
.e:	clr.w	(a3)
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	beq	.g
	cmp.w	#13,O_TYPE(a5,d7.w)
	beq	.g
	moveq	#1,d0
	bsr	m_random
	tst.w	d0
	bne	.g
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_2df6d
.g:	moveq	#$63,d0			; once in 100 : direct destruction
	bsr	m_random
	tst.w	d0
	bne	.sys
	addq.l	#2,sp
	tst.w	d4
	beq	.g1
	cmp.w	G_WINGMAN(a5),d4
	beq	.g1
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	beq	.g3
.g1:	bra	.zero			; (the original returns an uninitialised local, [bp-0xa], and calls
					;  0x2d2b8 (victory : radio) if it is 1 : measured in the bench, 12, 18,
					;  -4222 by the path of the call, never 1 ; the callers ignore the value)
.g3:	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	bne	.g4
	move.w	d4,d0
	moveq	#6,d1
	bsr	F_24410
.g4:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.r
.sys:	move.w	(sp)+,d3
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_2d78b
.r:	cmp.w	#1,d0
	bne	.f
	move.w	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2d2b8
	move.w	d6,d0
	bra	.f
.zero:	moveq	#0,d0
.f:	ext.l	d0
	LEAVE
F_5537:					; shaking of the player's screen
	cmp.w	#3,$6624(a5)
	bgt	.f
	move.w	#$30,$9efc(a5)
.f:	rts
; d0.w = src, d1.w = n : n debris around src (classes DGROUP:D54).
F_2df6d:
	ENTER
	move.w	d0,d4
	move.w	d1,d6
	bra	.s
.k:	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.f
	moveq	#2,d0
	bsr	m_random
	add.w	d0,d0
	move.w	$d54(a5,d0.w),d1
	moveq	#-1,d2
	move.w	d5,d0
	bsr	F_2cacc
	OWS	O_BB8E,d5,#$28,d0
	OV	O_POS,d5,a2,d0
	moveq	#10,d0
	move.l	a2,a0
	bsr	vector_random
	OV	O_POS,d4,a0,d0
	move.l	a2,a1
	bsr	v_plus
	OV	O_SPEED,d5,a0,d0
	moveq	#6,d0
	bsr	vector_random
.s:	dbra	d6,.k
.f:	LEAVE
; d0.w = src, d1.w = tgt : radio messages of a victory (wingman).
F_2d2b8:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	blt	.f
	move.w	G_WINGMAN(a5),d6		; a
	OB	O_SHOOTER,d4,d2		; shooter of src
	cmp.w	#-1,d6
	beq	.b
	cmp.w	d6,d2
	bne	.b
	cmp.w	d6,d4
	beq	.b
	OW	O_TEAM,d5,d0
	cmp.w	#1,d0
	bne	.b
	moveq	#100,d0
	bsr	m_random
	cmp.w	#50,d0
	bge	.f
	OW	O_STATE,d4,d0
	cmp.w	#9,d0
	beq	.f
	move.w	d6,d0
	moveq	#5,d1
	bsr	F_24410
	bra	.f
.b:	OW	O_TEAM,d2,d0
	cmp.w	#-1,d2			; (team of object -1 : high word of the energy of
	bne	.b1			;  ship 9, long in 68000 order)
	move.w	O_ENERGY+4*9(a5),d0
.b1:	cmp.w	#1,d0
	bne	.f
	cmp.w	d6,d5
	bne	.f
	move.w	d2,d0
	moveq	#5,d1
	bsr	F_24410
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = i : maximum speed according to the energy and the engine damage (0x26b0d).
F_26b0d:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_VMAX,d4,d5		; v0
	OL	O_ENERGY,d4,d0
	tst.l	d0
	bgt	.a
	moveq	#5,d0
	bra	.b
.a:	move.w	d4,d0
	bsr	F_26ad0
	move.b	O_C3A0(a5,d4.w),d2
	ext.w	d2
	moveq	#4,d1
	sub.w	d2,d1
	muls.w	d1,d0
	asr.w	#2,d0
.b:	OWS	O_VMAX,d4,d0,d1
	cmp.w	d5,d0
	beq	.f
	move.w	d4,d0
	moveq	#0,d1
	bsr	o_setpoint
.f:	movem.l	(sp)+,d4-d5
	rts
F_26b7d:				; d0.w = i, d1.w = v : energy - v
	ext.l	d1
	add.w	d0,d0
	add.w	d0,d0
	sub.l	d1,O_ENERGY(a5,d0.w)
	rts
F_26ba5:				; d0.w = i, d1.w = a, d2.w = b : engine damage + a, bounded [0, b]
	move.b	O_C3A0(a5,d0.w),d3
	ext.w	d3
	add.w	d1,d3
	cmp.w	d2,d3
	ble	.a
	move.w	d2,d3
.a:	tst.w	d3
	bge	.b
	moveq	#0,d3
.b:	move.b	d3,O_C3A0(a5,d0.w)
	bra	F_26b0d
; d0.w = i -> d0 = wounded pilot (byte C8B8 - 1 ; 0 : player out of combat, -1) (0x2d5f5).
F_2d5f5:
	move.l	d4,-(sp)
	move.w	d0,d4
	tst.b	O_C8B8(a5,d4.w)
	ble	.r
	subq.b	#1,O_C8B8(a5,d4.w)
	bne	.e
	tst.w	d4
	bne	.r
	tst.w	$ba(a5)
	beq	.m
	move.w	#4,$ae(a5)
.m:	moveq	#-1,d0
	bra	.f
.e:	move.w	d4,d0
	moveq	#9,d1
	bsr	F_46036
	tst.w	d0
	bne	.r
	tst.w	d4
	beq	.r
	moveq	#20,d0
	bsr	m_random
	add.w	#30,d0
	OWS	O_BB8E,d4,d0,d1
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_4588f
.r:	move.b	O_C8B8(a5,d4.w),d0
	ext.w	d0
.f:	ext.l	d0
	move.l	(sp)+,d4
	rts
; d0.w = src, d1.w = tgt, d2.w = dmg, d3.w = k (side) -> d0 : damage to the systems of a ship
; (0x2d78b).
F_2d78b:
	tst.w	d1
	bne	.e
	move.w	d2,d1
	move.w	d3,d2
	bra	F_2db23
.e:	ENTER
	move.w	d0,d4			; src
	move.w	d1,d5			; tgt
	move.w	d3,a4			; k
	move.w	d5,d7
	add.w	d7,d7
	move.w	d2,d6
	move.w	d5,d0
	bsr	fiche
	move.w	$10(a0),a3		; lim
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.a
	cmp.w	#1,O_TEAM(a5,d7.w)	; big ship : damage accumulated (C17A), destroyed past the limit
	bne.s	.bf
	move.w	d6,d0			; (enemy : damage / 8 ; its shooter alone : the ships of the other
	asr.w	#3,d0			;  team may take it as target, 0x2d723)
	cmp.w	#1,d0
	bge.s	.b1
	moveq	#1,d0
.b1:	add.w	d0,O_C17A(a5,d7.w)
	cmp.w	#-1,d4
	beq.s	.bl
	cmp.w	#10,d4
	bge.s	.bl
	move.w	d4,d0
	move.w	#10000,d1
	bsr	F_45afa
	tst.w	d0
	bne.s	.bl
	move.w	d4,d0
	bsr	F_2d723
	bra.s	.bl
.bf:	move.w	d6,d0			; (friend : damage / 10 ; radio message 4 one time in 30 or so)
	ext.l	d0
	divs.w	#10,d0
	cmp.w	#1,d0
	bge.s	.b2
	moveq	#1,d0
.b2:	add.w	d0,O_C17A(a5,d7.w)
	move.w	#1000,d0
	bsr	m_random
	cmp.w	#$23,d0
	bge.s	.bl
	tst.w	d4
	beq.s	.bl
	move.w	d5,d0
	moveq	#4,d1
	bsr	F_24410
.bl:	move.w	O_C17A(a5,d7.w),d0
	cmp.w	a3,d0
	bge	.det
	move.w	d5,d0
	bsr	F_2d666
	bra	.zero
.a:	cmp.b	#-1,O_D1A2(a5,d5.w)
	beq	.b
	ext.l	d6			; named pilot : 3 or 4 hits at most
	divs.w	#40,d6
	cmp.w	#1,d6
	bge	.a1
	moveq	#1,d6
.a1:	moveq	#4,d0
	moveq	#3,d1
	bsr	F_ae23
	cmp.w	d6,d0
	bge	.c
	move.w	d0,d6
	bra	.c
.b:	ext.l	d6
	divs.w	#6,d6
	cmp.w	#1,d6
	bge	.c
	moveq	#1,d6
.c:	add.w	d6,O_C17A(a5,d7.w)	; d6 = di
.l:	tst.w	d6
	ble	.zero
	cmp.w	#1,d6
	bne	.h
	cmp.b	#-1,O_D1A2(a5,d5.w)
	beq	.h
	moveq	#4,d0
	bra	.r
.h:	moveq	#9,d0
	bsr	m_random
.r:	tst.w	d0
	bne	.r1
	move.w	d5,d0			; 0 : wounded pilot
	bsr	F_2d5f5
	subq.w	#1,d6
	bra	.l
.r1:	cmp.w	#1,d0
	bne	.r2
	cmp.w	#1,a4			; 1 : engine
	bne	.l
	subq.w	#1,d6
	move.w	d5,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_26ba5
	bra	.l
.r2:	cmp.w	#2,d0
	bne	.r3
	cmp.w	#1,a4			; 2 : destruction (rear)
	bne	.l
	bra	.det
.r3:	cmp.w	#3,d0
	bne	.r4
	move.w	d5,d0			; 3 : shields empty
	add.w	d0,d0
	add.w	d0,d0
	clr.l	$c988(a5,d0.w)
	clr.l	O_C430(a5,d0.w)
	bra	.l
.r4:	cmp.w	#4,d0
	bne	.r5
	subq.w	#1,d6			; 4 : structure
	addq.b	#1,O_D22C(a5,d5.w)
	move.b	O_D22C(a5,d5.w),d0
	ext.w	d0
	cmp.w	a3,d0
	bgt	.det
	bra	.l
.r5:	cmp.w	#5,d0
	bne	.r6
	cmp.w	#0,a4			; 5 : weapon lost
	bne	.l
	move.w	d5,d0
	muls.w	#$33,d0
	move.b	O_WEAPONS(a5,d0.l),d0
	ext.w	d0
	ble	.l
	subq.w	#1,d0
	bsr	m_random
	ext.w	d0			; (byte)
	ext.w	d0
	move.b	d0,d1
	ext.w	d1
	move.w	d5,d0
	bsr	F_2c9c0
	subq.w	#1,d6
	bra	.l
.r6:	cmp.w	#6,d0
	bne	.r7
	cmp.w	#0,a4			; 6 : BD0E
	bne	.l
	cmp.b	#5,O_BD0E(a5,d5.w)
	bge	.l
	subq.w	#1,d6
	addq.b	#1,O_BD0E(a5,d5.w)
	bra	.l
.r7:	cmp.w	#7,d0
	bne	.r8
	cmp.w	#1,a4			; 7 : energy
	bne	.l
	subq.w	#1,d6
	move.w	d5,d0
	bsr	fiche
	move.l	$c(a0),d1
	divs.l	#4,d1
	move.w	d5,d0
	bsr	F_26b7d
	moveq	#1,d0
	bsr	m_random
	tst.w	d0
	bne	.det
	OL	O_ENERGY,d5,d0
	tst.l	d0
	bmi	.det
	bra	.l
.r8:	cmp.w	#8,d0
	bne	.l
	cmp.w	#0,a4			; 8 : BFD6
	bne	.l
	cmp.b	#-1,O_BFD6(a5,d5.w)
	beq	.l
	subq.w	#1,d6
	move.b	#-1,O_BFD6(a5,d5.w)
	bra	.l
.det:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.f
.zero:	moveq	#0,d0
.f:	ext.l	d0
	LEAVE
FAILURES	equ	$D24C			; bytes : damage level of the player's systems
F_222c0:				; d0.b = system (signed) -> 1 if the damage is visible (random < level^2)
	move.l	d4,-(sp)
	move.b	d0,d4
	ext.w	d4
	moveq	#0,d0
	moveq	#15,d1
	bsr	F_ae23
	move.b	FAILURES(a5,d4.w),d1
	ext.w	d1
	muls.w	d1,d1
	cmp.w	d1,d0
	scs	d0
	and.l	#1,d0
	move.l	(sp)+,d4
	rts
; d0.w = system, d1.w = plus, d2.w = maximum (bytes) -> d0 = damage level (0x2238c).
F_2238c:
	move.l	d4,-(sp)
	ext.w	d0
	move.w	d0,d4
	ext.w	d1
	ext.w	d2
	move.b	FAILURES(a5,d4.w),d3
	ext.w	d3
	add.w	d1,d3
	cmp.w	d2,d3
	ble	.a
	move.w	d2,d3
.a:	move.b	d3,FAILURES(a5,d4.w)
	move.w	d4,d0
	bsr	F_222c0
	tst.w	d0
	beq	.b
	cmp.w	#3,d4
	bne	.b
	move.l	#$222fa,d0
	bsr	call_display
	move.l	#$222fa,d0
	bsr	call_display
.b:	moveq	#0,d0
	bsr	F_22029
	cmp.w	#2,d0
	beq	.c
	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne	.d
.c:	move.l	#$2232d,d0
	bsr	call_display
.d:	move.b	FAILURES(a5,d4.w),d0
	ext.w	d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
F_2daa3:				; d0.w = i : maximum shields reduced
	move.w	d0,d2
	bsr	fiche
	add.w	d2,d2
	add.w	d2,d2
	lea	$c988(a5,d2.w),a1
	move.w	$5b(a0),d0
	asr.w	#2,d0
	move.w	(a1),d1
	sub.w	d0,d1
	bpl	.a
	moveq	#0,d1
.a:	move.w	d1,(a1)
	move.w	$5d(a0),d0
	asr.w	#2,d0
	sub.w	d0,d1
	bpl	.b
	moveq	#0,d1
.b:	move.w	d1,2(a1)
	rts
; d0.w = src, d1.w = dmg, d2.w = k -> d0 : damage to the player's systems (0x2db23).
F_2db23:
	ENTER
	move.w	d0,d4			; src
	move.w	d1,d6
	move.w	d2,a4			; k
	OW	O_TYPE,d4,d0		; area, hits
	cmp.w	#8,d0
	bne	.z1
	moveq	#0,d5
	cmp.w	#1,a4
	bne	.z0
	moveq	#2,d5
.z0:	asr.w	#4,d6
	bra	.z
.z1:	cmp.w	#9,d0
	beq	.z2
	cmp.w	#12,d0
	blt	.z3
.z2:	moveq	#4,d5
	asr.w	#7,d6
	bra	.z
.z3:	moveq	#1,d5
	cmp.w	#1,a4
	bne	.z4
	moveq	#3,d5
.z4:	asr.w	#5,d6
.z:	cmp.w	#1,d6
	bge	.z5
	moveq	#1,d6			; si
.z5:	moveq	#10,d0
	bsr	m_random
	move.b	d0,d7
	ext.w	d7			; draw
	add.w	d6,O_C17A(a5)
	cmp.w	#1,d6
	ble	.l
	moveq	#3,d0			; a crack of the cockpit, one of 4 at random (0x247fe)
	bsr	m_random
	and.l	#$ffff,d0
	move.l	d0,disp_arg
	move.l	#$247fe,d0
	bsr	call_display
.l:	tst.w	d6
	ble	.zero
	subq.w	#1,d6
	moveq	#9,d0
	bsr	m_random
	add.w	d0,d0
	move.w	d5,d1
	mulu.w	#$14,d1
	add.w	d1,d0
	move.b	$cb8(a5,d0.w),d0
	ext.w	d0
	bne	.r1
	cmp.w	#4,d7			; 0 : pilot, or damage 7, 6
	bge	.r0a
	moveq	#0,d0
	bsr	F_2d5f5
	bra	.l
.r0a:	cmp.w	#7,d7
	bge	.r0b
	moveq	#7,d0
	moveq	#2,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.r0b:	moveq	#6,d0
	moveq	#4,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.r1:	cmp.w	#1,d0
	bne	.r2
	cmp.w	#1,a4			; 1 : engine
	beq	.r1a
	addq.w	#1,d6
	bra	.l
.r1a:	moveq	#0,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_2238c
	moveq	#0,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_26ba5
	bra	.l
.r2:	cmp.w	#2,d0
	bne	.r3
	cmp.w	#1,a4			; 2 : destruction (rear)
	beq	.r2a
	addq.w	#1,d6
	bra	.l
.r2a:	moveq	#3,d0
	bsr	m_random
	tst.w	d0
	beq	.det
	moveq	#1,d0
	moveq	#1,d1
	moveq	#4,d2
	bsr	F_2238c
	cmp.w	#4,d0
	beq	.det
	bra	.l
.r3:	cmp.w	#3,d0
	bne	.r4
	cmp.w	#9,d7			; 3 : shields
	bge	.r3a
	moveq	#2,d0
	moveq	#1,d1
	moveq	#4,d2
	bsr	F_2238c
	moveq	#0,d0
	bsr	F_2daa3
	bra	.l
.r3a:	moveq	#8,d0
	moveq	#2,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.r4:	cmp.w	#4,d0
	bne	.r5
	addq.b	#1,O_D22C(a5)		; 4 : structure
	cmp.b	#1,O_D22C(a5)
	bne	.r4a
	moveq	#0,d0
	bsr	F_2d5f5
	subq.w	#1,d6
	bra	.l
.r4a:	move.w	O_CLASS(a5),d0
	bsr	record_class
	move.b	O_D22C(a5),d0
	ext.w	d0
	cmp.w	$10(a0),d0
	bgt	.det
	bra	.l
.r5:	cmp.w	#5,d0
	bne	.r6
	cmp.w	#0,a4			; 5 : weapon lost
	beq	.r5a
	addq.w	#1,d6
	bra	.l
.r5a:	move.b	O_WEAPONS(a5),d0
	ext.w	d0
	ble	.l
	subq.w	#1,d0
	bsr	m_random
	move.b	d0,d1
	ext.w	d1
	moveq	#0,d0
	bsr	F_2c9c0
	move.l	#$2232d,d0
	bsr	call_display
	bra	.l
.r6:	cmp.w	#6,d0
	bne	.r7
	cmp.w	#0,a4			; 6 : BD0E
	beq	.r6a
	addq.w	#1,d6
	bra	.l
.r6a:	cmp.b	#5,O_BD0E(a5)
	bge	.l
	addq.b	#1,O_BD0E(a5)
	moveq	#3,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_2238c
	bra	.l
.r7:	cmp.w	#7,d0
	bne	.r8
	move.w	O_CLASS(a5),d0		; 7 : energy
	bsr	record_class
	move.l	$c(a0),d1
	divs.l	#4,d1
	moveq	#0,d0
	bsr	F_26b7d
	moveq	#1,d0
	bsr	m_random
	tst.w	d0
	bne	.det
	tst.l	O_ENERGY(a5)
	bmi	.det
	move.l	#$2232d,d0
	bsr	call_display
	bra	.l
.r8:	cmp.w	#8,d0
	bne	.l
	cmp.w	#0,a4			; 8 : damage 4, 5
	beq	.r8a
	addq.w	#1,d6
	bra	.l
.r8a:	cmp.w	#7,d7
	bge	.r8b
	moveq	#4,d0
	moveq	#2,d1
	moveq	#3,d2
	bsr	F_2238c
	cmp.b	#4,$d250(a5)
	blt	.l
	move.b	#-1,O_BFD6(a5)
	bra	.l
.r8b:	moveq	#5,d0
	moveq	#4,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.det:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_2e7c5
	bra	.f
.zero:	moveq	#0,d0
.f:	ext.l	d0
	LEAVE

; --- destruction of a ship, victory (1135, 10C8, 114B) -----------------------------------------------
F_30447:				; d0.w = p : pilot p killed
	cmp.w	#8,d0
	bge	.n
	add.w	d0,d0
	move.b	$c256(a5),d1
	ext.w	d1
	add.w	d1,d1
	add.w	d1,d1
	move.b	$c255(a5),d2
	ext.w	d2
	add.w	d2,d1
	move.w	d1,$c260(a5,d0.w)
	move.w	$c27c(a5),d1
	subq.w	#1,d1
	bpl	.a
	moveq	#0,d1
.a:	move.w	d1,$c27c(a5)
	rts
.n:	sub.w	#9,d0
	bsr	F_44d53
	addq.w	#1,$c27c(a5)
	add.w	#25,$c27e(a5)
	rts
; d0.w = t, d1.w = k, d2.w = v : points of the victory (C27E ; player : 9D94, 9D98).
F_2e213:
	cmp.w	#12,d1
	bne	.a
	add.w	d2,d2
	bra	.p
.a:	cmp.w	#1,d1
	blt	.p
	cmp.w	#11,d1
	bgt	.p
	move.w	d1,d2
	add.w	d2,d2
	move.w	.pts-2(pc,d2.w),d2
.p:	add.w	d2,$c27e(a5)
	tst.w	d0
	bne	.f
	add.w	d2,$9d94(a5)
	muls.w	#10,d2
	ext.l	d2
	add.l	d2,$9d98(a5)
.f:	rts
.pts:	dc.w	7,10,15,15,25,25,50,75,25,25,25
F_2e295:				; d0.w = t, d1.w = s
	add.w	d1,d1
	cmp.w	#1,O_TEAM(a5,d1.w)
	bne	.f
	move.w	O_CLASS(a5,d1.w),d2
	sub.w	#9,d2
	move.w	d0,d1			; (other classes : register si = t)
	cmp.w	#12,d2
	bhi	.k
	move.b	.rank(pc,d2.w),d1
	ext.w	d1
.k:	moveq	#-1,d2
	bra	F_2e213
.f:	rts
.rank:	dc.b	1,2,2,3,3,6,4,4,6,7,7,8,8
	even
; d0.w = t, d1.w = s : music of the victory (0x7fff : 0x7eeb, the piece by the victory ; call_snd).
F_7fff:
	tst.w	$65a(a5)
	beq	.r
	tst.w	G_TRAINSIM(a5)
	bne	.r
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	add.w	d1,d1
	move.w	O_TEAM(a5,d1.w),d0
	cmp.w	#1,d0
	bne	.b
	moveq	#1,d0
	bsr	F_45299
	moveq	#$a,d1			; (the piece)
	tst.w	d0
	beq	.m
	tst.w	d4
	bne	.f
	moveq	#9,d1
	cmp.b	#-1,O_D1A2(a5,d5.w)
	bne	.m
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	moveq	#9,d1
	tst.w	d0
	beq	.m
	moveq	#6,d1
	bra	.m
.b:	moveq	#8,d1
	cmp.w	G_WINGMAN(a5),d5
	beq	.m
	tst.w	d0
	bne	.f
	moveq	#7,d1			; an enemy : 0xB if 0xAE4C = 1 or 3 and C974 + 2 s = D3E6
	cmp.w	#3,$ae4c(a5)
	beq.s	.c
	cmp.w	#1,$ae4c(a5)
	bne.s	.m
.c:	move.w	d5,d0
	add.w	d0,d0
	move.w	$c974(a5,d0.w),d0
	cmp.w	$d3e6(a5),d0
	bne.s	.m
	moveq	#$b,d1
.m:	SND	$7eeb,d1,#3,#0
.f:	movem.l	(sp)+,d4-d5
.r:	rts
; d0.w = t, d1.w = s : victory of t over s (music ; opponents : radio, points, counters).
F_2e30a:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	equipe
	move.w	d0,d6
	OW	O_TEAM,d5,d0
	sub.w	d0,d6			; (0 : same team)
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_7fff
	tst.w	d6
	beq	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_24410
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e295
	tst.w	d4
	bne	.a
	addq.w	#1,$9e12(a5)
	bra	.f
.a:	cmp.w	G_WINGMAN(a5),d4
	bne	.f
	addq.w	#1,$9e16(a5)
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = object -> d0.w = its team (word BE94 + 2 x object) ; beyond 10 (original shooter
; that is the object itself), like the original : objects 10-14, the bytes of the stages of the manoeuvres
; (BEA8, read as a little-endian word) ; then, the array BEB2.
equipe:	cmp.w	#10,d0
	blt	.m
	cmp.w	#15,d0
	bge	.m
	add.w	d0,d0
	move.b	O_TEAM+1(a5,d0.w),-(sp)
	move.w	(sp)+,d1
	move.b	O_TEAM(a5,d0.w),d1
	move.w	d1,d0
	ext.l	d0
	rts
.m:	OW	O_TEAM,d0,d0
	ext.l	d0
	rts
; d0.w = s -> d0 = fireball (class 0x31) in place of s (0x2e36e).
F_2e36e:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	OW	O_SIZE,d4,d6		; t
	bsr	F_286b8
	move.w	d0,d5			; k
	cmp.w	#-1,d5
	bne	.a
	OW	O_TYPE,d4,d0		; (no free object : s itself ; type 13 : its images freed, 0x70c4)
	cmp.w	#13,d0
	bne	.a0
	move.w	d4,d0
	lsl.w	#2,d0
	add.w	#$c754,d0
	bsr	f_70c4
.a0:	OWS	O_BFE0,d4,#-1,d0
	move.w	d4,d5
	bra	.b
.a:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27bc4
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	bsr	v_copy
	OV	O_SPEED,d4,a0,d0
	OV	O_SPEED,d5,a1,d0
	bsr	v_copy
	move.b	d4,O_SHOOTER(a5,d5.w)
.b:	OB	O_SHOOTER,d5,d2
	move.w	d5,d0
	moveq	#$31,d1
	bsr	F_2cacc
	OW	O_SIZE,d5,d0
	mulu.w	d6,d0
	asr.l	#8,d0
	OWS	O_SIZE,d5,d0,d1
	move.w	d5,d0
	ext.l	d0
	movem.l	(sp)+,d4-d6
	rts
; d0.w = s -> d0 : explosion of a ship (types 12 and 13) (0x2e449).
p_explosion_ship:
	ENTER
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	moveq	#-1,d5			; group
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.a
	move.w	d4,d0
	bsr	F_45353
	move.w	d0,d5
.a:	cmp.w	#10,d4
	bge	.b
	cmp.b	#-1,O_D1A2(a5,d4.w)
	bne	.radio
	cmp.w	#-1,d5
	beq	.a1
	cmp.w	O_GROUP(a5,d7.w),d5
	beq	.radio
.a1:	bsr	percent
	cmp.w	#3,d0
	bge	.b
.radio:	move.w	d4,d0
	moveq	#7,d1
	bsr	F_24410
.b:	OB	O_D1A2,d4,d0
	cmp.w	#-1,d0
	beq	.c
	cmp.w	#8,d0
	beq	.c
	bsr	F_30447
.c:	cmp.w	G_WINGMAN(a5),d4
	bne	.d
	move.w	#1,$9e42(a5)
	moveq	#0,d6
.c1:	cmp.b	#8,O_D1A2(a5,d6.w)
	ble	.c2
	move.w	d6,d0
	moveq	#5,d1
	bsr	F_24410
	bra	.c3
.c2:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.c1
.c3:	move.w	#-1,G_WINGMAN(a5)
.d:	move.w	d4,d0
	moveq	#9,d1
	bsr	F_4588f
	move.w	#8,O_BB8E(a5,d7.w)
	move.w	O_RECORD(a5,d7.w),d0
	muls.w	#$2a,d0
	move.b	#3,$6ea6(a5,d0.l)
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.e
	moveq	#4-1,d6			; big ship : 4 secondary explosions (0x2d666), BB8E from its class
.x:	move.w	d4,d0
	bsr	F_2d666
	dbra	d6,.x
	move.w	d4,d0
	bsr	fiche
	move.w	$10(a0),d0
	asr.w	#2,d0
	addq.w	#8,d0
	move.w	d0,O_BB8E(a5,d7.w)
	move.w	d4,d6			; r = s
	bra.s	.sc
.e:	move.w	d4,d0
	bsr	F_2e36e
	move.w	d0,d6			; r
	move.w	d4,d0
	bsr	fiche
	move.w	$12(a0),d1
	move.w	d4,d0
	bsr	F_2e67f
.sc:	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	beq	.f
	moveq	#4,d0
	move.w	d4,d1
	moveq	#10,d2
	bsr	F_84b2
.f:	move.w	d6,d0
	ext.l	d0
	LEAVE
; d0.w = s : the ships in flight (type >= 12, state != 9) of another team than s take s as target, each
; one time in two (rand() of C) (0x2d723).
F_2d723:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	add.w	d4,d4
	move.w	O_TEAM(a5,d4.w),d4	; (team of s)
	move.w	d0,-(sp)
	moveq	#0,d5
.i:	move.w	d5,d1
	add.w	d1,d1
	cmp.w	#12,O_TYPE(a5,d1.w)
	blt.s	.n
	cmp.w	#9,O_STATE(a5,d1.w)
	beq.s	.n
	cmp.w	O_TEAM(a5,d1.w),d4
	beq.s	.n
	tst.b	dral_disguise		; (SM2 : the Dralthi leaves a Kilrathi ship alone, 0x2d368)
	beq.s	.nd
	cmp.w	#DRAL_CLASS,O_CLASS(a5,d1.w)
	bne.s	.nd
	cmp.w	#1,d4
	beq.s	.n
.nd:	bsr	percent
	cmp.w	#50,d0
	bge.s	.n
	move.b	1(sp),O_TARGET(a5,d5.w)
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt.s	.i
	addq.l	#2,sp
	movem.l	(sp)+,d4-d5
	rts

; d0.w = s : secondary explosion of the big ship s (0x2d666) : new object (0x286b8) of type 0x32 (0x2cacc,
; shooter s), C6D2 x 4, speed of s, BB8E = 6, at the place of s + a random vector (radius / 4 to radius
; / 2, random sign, << 8 : 0x27167) -> d0 = 1, 0 without a free object.
F_2d666:
	ENTER
	move.w	d0,d4
	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.no
	moveq	#$32,d1
	move.w	d4,d2
	bsr	F_2cacc
	move.w	d5,d1
	add.w	d1,d1
	move.w	O_SIZE(a5,d1.w),d0
	lsl.w	#2,d0
	move.w	d0,O_SIZE(a5,d1.w)
	OV	O_SPEED,d4,a0,d0
	OV	O_SPEED,d5,a1,d0
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	OWS	O_BB8E,d5,#6,d0
	OV	O_POS,d4,a2,d0		; (place of s)
	OV	O_POS,d5,a3,d0		; (place of the new object)
	OW	O_RADIUS,d4,d6
	moveq	#3-1,d7
.c:	move.w	d6,d0
	asr.w	#2,d0
	move.w	d6,d1
	asr.w	#1,d1
	bsr	random_sign
	asl.l	#8,d0
	add.l	(a2)+,d0
	move.l	d0,(a3)+
	dbra	d7,.c
	moveq	#1,d0
	bra.s	.f
.no:	moveq	#0,d0
.f:	LEAVE

; d0.w = s, a0 = record of its class : end of 0x2cacc for a ship (shields, armour,
; energy, damage at 0, maximum speed, pilot, weapons ; player : selected weapons).
p_record_ship:
	ENTER
	move.w	d0,d4
	move.l	a0,a2
	move.w	d4,d0
	add.w	d0,d0
	add.w	d0,d0
	move.w	$5b(a2),O_C430(a5,d0.w)
	move.w	$5d(a2),O_C430+2(a5,d0.w)
	move.w	$5b(a2),$c988(a5,d0.w)
	move.w	$5d(a2),$c988+2(a5,d0.w)
	move.l	$c(a2),O_ENERGY(a5,d0.w)
	add.w	d0,d0
	move.w	$5f(a2),O_C85E(a5,d0.w)
	move.w	$61(a2),O_C85E+2(a5,d0.w)
	move.w	$63(a2),O_C85E+4(a5,d0.w)
	move.w	$65(a2),O_C85E+6(a5,d0.w)
	clr.b	O_C3A0(a5,d4.w)
	clr.b	O_D22C(a5,d4.w)
	move.w	d4,d0
	bsr	F_26b0d
	move.b	#4,O_C8B8(a5,d4.w)
	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_WEAPONS(a5,d0.l),a3	; b
	lea	$28(a2),a0
	move.l	a3,a1
	moveq	#$33-1,d0
.cp:	move.b	(a0)+,(a1)+
	dbra	d0,.cp
	tst.w	d4
	bne	.e
	move.w	#-1,$6632(a5)
	move.w	#-1,$6630(a5)
	move.b	(a3),d5
	ext.w	d5
	subq.w	#1,d5			; k
	bra	.ks
.k:	move.w	d5,d0
	mulu.w	#5,d0
	lea	(a3,d0.l),a4
	tst.b	5(a4)
	bne	.kn
	move.w	1(a4),d0
	bsr	record_class
	cmp.w	#8,2(a0)
	bne	.km
	move.w	1(a4),$6630(a5)
	bra	.kn
.km:	move.w	d5,$6632(a5)
.kn:	subq.w	#1,d5
.ks:	tst.w	d5
	bpl	.k
.e:	OWS	O_BE3A,d4,#100,d0
	move.b	#-1,O_CA3C(a5,d4.w)
	LEAVE

; --- creation of a ship, new wave (1135, 1150) -------------------------------------------------------
; d0.w = k, d1.w = angle, d2.w = axis (0 pitch, 1 yaw, 2 roll) : object turned, axes
; re-orthonormalised (0x27d1f / 0x27d50 / 0x27d81, then 0x27c33).
p_rotate_object:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	OV	O_RIGHT,d4,a2,d0
	lea	O_TOP-O_RIGHT(a2),a0
	lea	O_FRONT-O_RIGHT(a2),a1
	moveq	#0,d1
	tst.w	d2
	beq	.t
	move.l	a2,a0
	cmp.w	#1,d2
	bne	.r
	moveq	#1,d1			; yaw : right, front
	bra	.t
.r:	lea	O_TOP-O_RIGHT(a2),a1	; roll : right, top
.t:	move.w	d5,d0
	move.w	d4,-(sp)
	bsr	flight_rotate		; (destroys d0-d7)
	move.w	(sp)+,d0
	bsr	o_reorthonormalise
	LEAVE
; d0.w = n -> d0 = address of navigation point n of the mission (DGROUP:689B, 0x4D bytes).
point_nav:
	mulu.w	#$4d,d0
	add.w	#$689b,d0
	and.l	#$ffff,d0
	rts
; d0.w = record p -> a0 = pilot record (DGROUP:6E80, 0x2A bytes) ; d0 = its address.
record_pilot:
	mulu.w	#$2a,d0
	add.w	#$6e80,d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	rts
; d0.w = k : starting order of ship k (navigation point, named pilot) (0x31763).
F_31763:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	clr.b	O_C236(a5,d4.w)
	bsr	F_44e3f
	OWS	O_STATE,d4,#-1,d0
	OW	O_GROUP,d4,d5		; di
	move.w	$c178(a5),d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_ADC4,d4,a1,d0
	bsr	v_copy
	OW	O_ORDER,d4,d0
	cmp.w	#1,d0
	blt	.a
	cmp.w	#4,d0
	bgt	.a
	OWS	O_GROUP,d4,d5,d0
	bra	.p
.a:	cmp.w	#6,d0
	bne	.b
	move.w	d5,d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_ADC4,d4,a1,d0
	bsr	v_copy
	bra	.p
.b:	cmp.w	#7,d0		; stage 7, manoeuvre 0 ; outside team 1 : like 10
	bne.s	.b10
	OWS	O_C364,d4,#7,d0
	OWS	O_MANOEUVRE,d4,#0,d0
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	beq	.p
	bra.s	.b11
.b10:	cmp.w	#10,d0		; point of the order : that of ship [955E] (0x460dc)
	bne.s	.b8
.b11:	move.w	$955e(a5),d0
	OV	O_ADC4,d4,a0,d1
	bsr	F_460dc
	bra	.p
.b8:	cmp.w	#8,d0		; scripted ship : script at the address of the "pilot" (0x3e769)
	bne	.p
	OW	O_PILOT,d4,d0
	OWS	$c670,d4,d0,d1
	OWS	O_PILOT,d4,#2,d0
	move.w	d4,d0
	bsr	F_3e769
.p:	OW	O_PILOT,d4,d0
	moveq	#-1,d1
	cmp.w	#4,d0
	ble	.p1
	move.w	d0,d1
	subq.w	#5,d1
.p1:	move.b	d1,O_D1A2(a5,d4.w)
	clr.b	O_ENL(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts

; d0.w = k : script of ship k at each step (the attract demo, AC = 2 : instead of the decision ;
; 0x3e81e) : command 0 : BFC2 counted down, at 0 the next command ; 1 : once the three aimed angles
; reached, the next one (the original's test : a boolean, the player's speed longer than the set point
; - 0x400, below the set point + 0x400) ; 3, 4 : the next at once ; 2, other : nothing.
F_3e81e:
	movem.l	d4,-(sp)
	move.w	d0,d4
	OW	$b7b6,d4,d0
	tst.w	d0
	bne	.c1
	OW	$bfc2,d4,d0
	subq.w	#1,d0
	OWS	$bfc2,d4,d0,d1
	tst.w	d0
	bne	.f
	bra	.n
.c1:	cmp.w	#1,d0
	bne	.c3
	OW	O_AIMED_L,d4,d0
	tst.w	d0
	bne	.f
	OW	O_AIMED_T,d4,d0
	tst.w	d0
	bne	.f
	OW	O_AIMED_R,d4,d0
	tst.w	d0
	bne	.f
	lea	O_SPEED(a5),a0
	movem.l	d4,-(sp)
	bsr	m_long
	movem.l	(sp)+,d4
	OL	O_SETPOINT,d4,d1
	move.l	d1,d2
	sub.l	#$400,d2
	moveq	#0,d3
	cmp.l	d2,d0
	ble	.b
	moveq	#1,d3
.b:	add.l	#$400,d1
	cmp.l	d1,d3
	bge	.f
	bra	.n
.c3:	cmp.w	#3,d0
	beq	.n
	cmp.w	#4,d0
	bne	.f
.n:	move.w	d4,d0
	bsr	F_3e769
.f:	movem.l	(sp)+,d4
	rts

; d0.w = k : next command of the script of ship k (address C670 + 2 k, advanced) -> B7B6 (0x3e769) :
; 0 word BFC2 ; 1 aimed angles (yaw, pitch, roll) and set point (word << 8) ; 2 destruction ; 3 fire
; (0x2f726) ; 4 state 1 ; other : nothing.
F_3e769:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	OW	$c670,d4,d0
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a2
	move.w	(a2)+,d0
	OWS	$b7b6,d4,d0,d1
	tst.w	d0
	bne.s	.c1
	move.w	(a2)+,d0
	OWS	$bfc2,d4,d0,d1
	bra.s	.f
.c1:	cmp.w	#1,d0
	bne.s	.c2
	move.w	(a2)+,d0
	OWS	O_AIMED_L,d4,d0,d1
	move.w	(a2)+,d0
	OWS	O_AIMED_T,d4,d0,d1
	move.w	(a2)+,d0
	OWS	O_AIMED_R,d4,d0,d1
	move.w	(a2)+,d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_SETPOINT,d4,d0,d1
	bra.s	.f
.c2:	cmp.w	#2,d0
	bne.s	.c3
	moveq	#-1,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra.s	.f
.c3:	cmp.w	#3,d0
	bne.s	.c4
	move.w	d4,d0
	bsr	F_2f726
	bra.s	.f
.c4:	cmp.w	#4,d0
	bne.s	.f
	OWS	O_STATE,d4,#1,d0
.f:	move.l	a2,d0
	sub.l	a5,d0
	OWS	$c670,d4,d0,d1
	movem.l	(sp)+,d4/a2
	rts
; d0.w = k, d1.w = p, d2.w = n : ship k from pilot record p, at point n (0x314aa).
F_314aa:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	move.w	d4,d7
	add.w	d7,d7
	move.b	#-1,O_D236(a5,d4.w)
	move.b	#-1,O_CA3C(a5,d4.w)
	move.w	#-1,O_BFE0(a5,d7.w)
	clr.b	O_C458(a5,d4.w)
	clr.w	$bfc2(a5,d7.w)
	clr.b	O_D22C(a5,d4.w)
	clr.b	O_C3A0(a5,d4.w)
	clr.b	O_BD0E(a5,d4.w)
	clr.b	O_BFD6(a5,d4.w)
	clr.w	O_C17A(a5,d7.w)
	clr.w	$c670(a5,d7.w)
	clr.w	$b7b6(a5,d7.w)
	move.b	#1,O_B84A(a5,d4.w)
	move.w	d5,O_RECORD(a5,d7.w)
	move.b	d2,O_C16E(a5,d4.w)
	move.w	d5,d0
	bsr	record_pilot
	move.l	a0,a3			; f
	move.b	8(a3),d0		; position = point + offset
	ext.w	d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copy
	lea	9(a3),a0
	OV	O_POS,d4,a1,d0
	bsr	v_plus
	move.w	$15(a3),d1
	neg.w	d1
	move.w	d4,d0
	moveq	#1,d2
	bsr	p_rotate_object
	move.w	$17(a3),d1
	neg.w	d1
	move.w	d4,d0
	moveq	#0,d2
	bsr	p_rotate_object
	move.w	$19(a3),d1
	move.w	d4,d0
	moveq	#2,d2
	bsr	p_rotate_object
	move.w	2(a3),O_TEAM(a5,d7.w)
	move.w	$1c(a3),d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_SETPOINT,d4,d0,d1
	move.w	$20(a3),O_PILOT(a5,d7.w)
	move.w	6(a3),d1
	move.w	d4,d0
	bsr	F_4573c
	move.b	$29(a3),d0
	ext.w	d0
	move.w	d0,O_GROUP(a5,d7.w)
	move.b	$27(a3),d0
	ext.w	d0
	bsr	F_45353
	move.w	d0,O_LEADER(a5,d7.w)
	move.w	d4,d0
	move.l	a3,a0
	bsr	F_313b8
	OV	O_SPEED,d4,a0,d0
	bsr	v_zero
	move.w	d4,d0
	bsr	F_31763
	LEAVE
; d0.w = k : duration of the decisions (CA4C) and offset (C9B0) of ship k (0x3160b).
F_3160b:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_PILOT,d4,d0
	add.w	d0,d0
	move.b	$10d4(a5,d0.w),O_CA4C(a5,d4.w)
	move.b	#1,O_C9B0(a5,d4.w)
	moveq	#1,d5			; di
.s:	cmp.w	#9,d5
	bgt	.f
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	bne	.n
	cmp.w	d4,d5
	beq	.n
	move.b	O_C9B0(a5,d5.w),d0
	cmp.b	O_C9B0(a5,d4.w),d0
	bne	.n
	move.b	O_CA4C(a5,d5.w),d0
	cmp.b	O_CA4C(a5,d4.w),d0
	bne	.n
	addq.b	#1,O_C9B0(a5,d4.w)
	moveq	#1,d5
	move.b	O_C9B0(a5,d4.w),d0
	cmp.b	O_CA4C(a5,d4.w),d0
	bgt	.f
.n:	addq.w	#1,d5
	bra	.s
.f:	movem.l	(sp)+,d4-d5
	rts
F_30598:				; d0.w = k : order 7, ship waiting (type 1)
	add.w	d0,d0
	cmp.w	#7,O_ORDER(a5,d0.w)
	bne	.f
	move.w	O_TYPE(a5,d0.w),O_BB8E(a5,d0.w)
	move.w	#1,O_TYPE(a5,d0.w)
.f:	rts
F_315db:				; d0.w = p -> 1 if p is at 9560 or in 9562-9571
	cmp.w	$9560(a5),d0
	beq	.v
	lea	$9562(a5),a0
	moveq	#8-1,d1
.s:	cmp.w	(a0)+,d0
	beq	.v
	dbra	d1,.s
	moveq	#0,d0
	rts
.v:	moveq	#1,d0
	rts
F_30538:				; d0.w = x -> 1 if pilot x is available
	cmp.w	#4,d0
	ble	.v
	cmp.w	#13,d0
	bne	.a
	cmp.w	#4,$ae(a5)
	beq	.n
.v:	moveq	#1,d0
	rts
.a:	cmp.w	#12,d0
	bgt	.b
	add.w	d0,d0
	tst.w	$c256(a5,d0.w)
	beq	.v
.n:	moveq	#0,d0
	rts
.b:	cmp.w	#17,d0
	bgt	.n
	sub.w	#14,d0
	moveq	#1,d1
	bra	F_44d10
; d0.w = p, d1.w = n, d2.w = di (register of the caller) -> d0 = ship of record p (place
; among 1-9) at point n, or -1 (0x3166d) ; record of type 0x16 (asteroids) or 0x17 (mines) : area
; (0x49150) at point n + offset of the record, radius +0x1C + 3000, count +0x20 -> d0 = di (0x312dd :
; the number of the record in the wave, like the original).
F_3166d:
	ENTER_L 12
	move.w	d0,d5			; p
	move.w	d1,d6			; n
	move.w	d2,d4			; di
	cmp.w	#-1,d5
	beq	.non
	bsr	record_pilot
	move.l	a0,a3			; f
	move.w	(a3),d7			; typ
	cmp.w	#$16,d7
	beq	.z
	cmp.w	#$17,d7
	bne	.a
.z:	move.w	d6,d0			; centre = point n of the wave + offset
	mulu	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	-12(a6),a1
	bsr	v_copy
	lea	9(a3),a0
	bsr	v_plus
	move.w	d7,d0
	lea	-12(a6),a0
	move.w	$1c(a3),d1
	add.w	#$bb8,d1
	move.w	$20(a3),d2
	bsr	F_49150
	move.w	d4,d0
	ext.l	d0
	LEAVE_L
.a:	move.w	d5,d0
	bsr	F_45353
	cmp.w	#-1,d0
	bne	.non
	tst.b	$26(a3)
	bne	.non
	cmp.w	#8,6(a3)
	beq	.b
	move.w	$20(a3),d0
	bsr	F_30538
	tst.w	d0
	bne	.b
	cmp.w	#8,$20(a3)
	ble	.non
	move.w	#3,$20(a3)
.b:	move.b	d6,8(a3)
	move.w	d5,d0
	bsr	F_315db
	tst.w	d0
	beq	.c
	moveq	#-1,d6
.c:	move.w	d7,d0
	moveq	#-1,d1
	bsr	F_2c945
	move.w	d0,d4			; k
	cmp.w	#-1,d4
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_314aa
	move.w	d4,d0
	bsr	F_3160b
	move.w	d4,d0
	bsr	F_30598
	move.w	d4,d0
	bra	.f
.non:	moveq	#-1,d0
.f:	ext.l	d0
	LEAVE_L
; d0.w = k, d1.w = dmin -> 1 if the place of k is free (far enough from the player, nothing within 2 radii).
F_3121b:
	ENTER
	move.w	d0,d4
	move.w	d1,d6
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	d6,d0
	blt	.non
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#8,d0
	blt	.n
	OV	O_POS,d5,a0,d0
	lea	G_COLLISION(a5),a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	lea	G_COLLISION(a5),a1
	bsr	v_minus
	OW	O_RADIUS,d5,d0
	OW	O_RADIUS,d4,d1
	add.w	d1,d0
	add.w	d0,d0
	lea	G_COLLISION(a5),a0
	bsr	F_8ee0
	tst.w	d0
	bne	.non
.n:	addq.w	#1,d5
	cmp.w	#$40,d5
	blt	.s
	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	LEAVE
; d0.w = k, d1.w = dmin, d2.w = dmax : random placement around the player (0x312a4).
F_312a4:
	cmp.w	#-1,d0
	beq	.r
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	bra	.t
.p:	move.w	d6,d0
	bsr	m_random
	OV	O_POS,d4,a2,d1
	move.l	a2,a0
	bsr	vector_random
	lea	O_POS(a5),a0
	move.l	a2,a1
	bsr	v_plus
.t:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_3121b
	tst.w	d0
	beq	.p
	LEAVE
.r:	rts
; d0 = address of the wave record : start of a wave (display, escorts) (0x30dfc).
F_30dfc:
	movem.l	d4-d6,-(sp)
	move.l	d0,d4			; f
	move.l	#$5363,d0
	bsr	call_display
	moveq	#0,d5			; types 13 : memory of the images freed (0x30771)
.t13:	move.w	d5,d1
	add.w	d1,d1
	cmp.w	#13,O_TYPE(a5,d1.w)
	bne	.t13n
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	#$c754,d0
	bsr	f_70c4
	OWS	$bfe0,d5,#-1,d0
.t13n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.t13
	moveq	#1,d5			; si
.e1:	move.w	d5,d0
	mulu.w	#$d,d0
	move.b	$c13a(a5,d0.w),d0
	ext.w	d0			; b
	cmp.w	#-1,d0
	beq	.e1n
	moveq	#2-1,d6
	move.l	d4,d1
.e1k:	add.w	#$35,d1
	and.l	#$ffff,d1
	cmp.w	(a5,d1.l),d0
	beq	.e1n
	sub.w	#$33,d1			; (+ 2)
	and.l	#$ffff,d1
	dbra	d6,.e1k
	move.w	d5,d0			; escort no longer used by the wave
	bsr	f_30afb
	move.w	d5,d0
	mulu.w	#$d,d0
	st	$c13a(a5,d0.w)
.e1n:	addq.w	#1,d5
	cmp.w	#2,d5
	ble	.e1
	moveq	#0,d5			; d
.e2:	move.l	d4,d1
	add.w	#$35,d1
	add.w	d5,d1
	add.w	d5,d1
	and.l	#$ffff,d1
	move.w	(a5,d1.l),d0		; w
	cmp.w	#-1,d0
	beq	.e2n
	moveq	#0,d6
.e2k:	move.w	d6,d1
	mulu.w	#$d,d1
	move.b	$c13a(a5,d1.w),d1
	ext.w	d1
	cmp.w	d0,d1
	beq	.e2n
	addq.w	#1,d6
	cmp.w	#4,d6
	blt	.e2k
	moveq	#0,d6			; images loaded at the first free place
.e2l:	move.w	d6,d1
	mulu.w	#$d,d1
	cmp.b	#-1,$c13a(a5,d1.w)
	beq	.e2c
	addq.w	#1,d6
	cmp.w	#4,d6
	blt	.e2l
	bra	.e2n
.e2c:	move.w	d6,d1
	bsr	f_307f9
.e2n:	addq.w	#1,d5
	cmp.w	#2,d5
	blt	.e2
	move.l	#$5386,d0
	bsr	call_display
	movem.l	(sp)+,d4-d6
	rts
F_6b50:					; time bonus (long 9D9C)
	move.w	$307b(a5),d0
	ext.l	d0
	addq.l	#1,d0
	muls.l	#1000,d0
	move.w	$3079(a5),d1
	ext.l	d1
	muls.l	#100,d1
	add.l	d1,d0
	move.w	$3079(a5),d1
	addq.w	#1,d1
	move.w	$9d96(a5),d2
	muls.w	d2,d1
	ext.l	d1
	add.l	d1,d1
	add.l	d1,d0
	move.l	d0,$9d9c(a5)
	rts
F_6b9b:					; time of the wave (9D96)
	move.w	$307b(a5),d0
	muls.w	#400,d0
	add.w	#$960,d0
	move.w	d0,$9d96(a5)
	rts
; Next wave : TrainSim (music, time) ; ships of the wave record created and placed
; between 5 000 and 10 000 from the player (0x312dd).
F_312dd:
	ENTER
	tst.w	G_TRAINSIM(a5)
	beq	.a
	SND	$7eeb,#$15,#2,#0	; the TrainSim's music
	move.w	#$1e,d0
	cmp.w	#-1,$660b(a5)
	bne	.a0
	moveq	#$3c,d0
.a0:	move.w	d0,$c4(a5)
	bsr	F_6b50
	bsr	F_6b9b
.a:	move.w	$660b(a5),d5		; v
	cmp.w	#-1,d5
	beq	.f
	tst.w	$ac(a5)
	bne	.f
	move.w	d5,d0			; f = 682F + 0x4D x (660B + C178)
	add.w	$c178(a5),d0
	mulu.w	#$4d,d0
	add.w	#$682f,d0
	moveq	#0,d4
	move.w	d0,d4			; f
	move.l	d4,d0
	add.w	#$1e,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d6
	ext.w	d6			; b
	move.w	d5,d0
	addq.w	#1,d0
	move.w	d0,$660b(a5)
	cmp.w	d5,d6
	bne	.over
	move.l	d4,d0
	bsr	F_30dfc
	move.l	d4,d0
	add.w	#$1e,d0
	and.l	#$ffff,d0
	move.b	#-1,(a5,d0.l)
	moveq	#0,d7
.d:	move.l	d4,d0
	add.w	#$39,d0
	add.w	d7,d0
	add.w	d7,d0
	and.l	#$ffff,d0
	move.w	(a5,d0.l),d0
	move.w	$c178(a5),d1
	move.w	d7,d2			; (di : the record in the wave)
	bsr	F_3166d
	move.w	#5000,d1
	move.w	#10000,d2
	bsr	F_312a4
	addq.w	#1,d7
	cmp.w	#10,d7
	blt	.d
	bra	.f
.over:	move.w	#-1,$660b(a5)
.f:	LEAVE
; d0.w = k, a0 = pilot record f : predefined formation (0x313b8).
F_313b8:
	ENTER
	move.w	d0,d4
	move.l	a0,a2			; f
	cmp.b	#-1,$28(a2)
	beq	.f
	move.l	a2,a3			; si
	move.w	d4,d5			; leader
.c:	move.b	$27(a3),d0
	ext.w	d0
	cmp.w	#-1,d0
	beq	.d
	move.w	d0,d6
	bsr	F_45353
	move.w	d0,d5
	move.w	d6,d0
	bsr	record_pilot
	move.l	a0,a3
	bra	.c
.d:	move.l	a2,a0			; places in table FE4
	bsr	.place
	move.w	d0,d6
	move.l	a3,a0
	bsr	.place
	move.w	d0,d7
	move.w	d4,d0
	mulu.w	#6,d0
	lea	O_C1FA(a5,d0.l),a4
	moveq	#3-1,d1
.p:	ADR16	d6,d0
	move.w	(a5,d0.l),d2
	ADR16	d7,d0
	sub.w	(a5,d0.l),d2
	move.w	d2,(a4)+
	addq.w	#2,d6
	addq.w	#2,d7
	dbra	d1,.p
	lea	-6(a4),a4
	tst.w	d5
	bne	.e
	tst.w	$d92(a5)
	beq	.f
.e:	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27bc4
	move.b	8(a3),d0
	ext.w	d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copy
	lea	9(a3),a0
	OV	O_POS,d4,a1,d0
	bsr	v_plus
	OV	O_FRONT,d4,a1,d0
	move.w	4(a4),d0
	OV	O_POS,d4,a0,d1
	bsr	v_shift
	OV	O_TOP,d4,a1,d0
	move.w	2(a4),d0
	OV	O_POS,d4,a0,d1
	bsr	v_shift
	OV	O_RIGHT,d4,a1,d0
	move.w	(a4),d0
	OV	O_POS,d4,a0,d1
	bsr	v_shift
	move.w	$1c(a3),d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_SETPOINT,d4,d0,d1
.f:	LEAVE
.place:					; a0 = record -> d0.w = FE4 + byte +0x28 x 0x30 + byte +0x1B x 6
	move.b	$28(a0),d0
	ext.w	d0
	mulu.w	#$30,d0
	move.b	$1b(a0),d1
	ext.w	d1
	mulu.w	#6,d1
	add.w	d1,d0
	add.w	#$fe4,d0
	rts

; --- a full flight step (0x5515) ---------------------------------------------------------------------
F_5549:					; d0.w = address of a light of the cockpit (A868 + 6 k)
	ADR16	d0,d1
	tst.w	(a5,d1.l)
	beq	.a
	subq.w	#4,(a5,d1.l)
	clr.w	4(a5,d1.l)
.a:	clr.w	2(a5,d1.l)
	rts
; Upkeep outside the TrainSim, every 32 steps (0x6e09) : first of the 16 waiting waves (+0x1e = 1)
; whose point (+0x1f) is within +0x2b of the player (0x6dd3, 0x6d95 : saturated integer) -> start
; of the wave (0x30e9f).
F_6e09:
	movem.l	d4-d5/a2,-(sp)
	lea	-12(sp),sp
	moveq	#0,d4			; v
	move.l	#$687c,d5		; f
.v:	cmp.b	#1,$1e(a5,d5.l)
	bne	.n
	lea	$1f(a5,d5.l),a0
	lea	O_POS(a5),a1
	move.l	sp,a2
	moveq	#3-1,d1
.d:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.d
	move.l	sp,a0
	bsr	m_long
	bsr	en_word
	cmp.w	$2b(a5,d5.l),d0
	blt	.t
.n:	add.l	#$4d,d5
	addq.w	#1,d4
	cmp.w	#16,d4
	blt	.v
	move.w	$c178(a5),d4
.t:	cmp.w	$c178(a5),d4
	beq	.f
	move.w	d4,d0
	bsr	F_30e9f
.f:	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; Upkeep : cockpit view, lights going out, colours sent to the graphics driver.
F_55be:
	move.l	d4,-(sp)
	tst.w	$ac(a5)
	bne	.a
	tst.w	G_TRAINSIM(a5)
	bne	.a
	move.w	G_STEP(a5),d0
	and.w	#$1f,d0
	bne	.a0
	bsr	F_6e09
.a0:	tst.w	$bff6(a5)
	beq	.a
	move.w	G_STEP(a5),d0
	and.w	#$f,d0
	bne	.a
	bsr	F_49196
.a:	tst.w	$6624(a5)
	bne	.b
	moveq	#0,d4
.v:	move.w	d4,d0
	mulu.w	#6,d0
	add.w	#$a868,d0
	bsr	F_5549
	moveq	#0,d0			; (for the display : components A868 + 6 k, colour 185 + k)
	move.w	d4,d0
	mulu.w	#6,d0
	add.l	#$a868,d0
	move.l	d0,disp_arg
	move.w	d4,d0
	add.w	#185,d0
	move.w	d0,disp_col
	move.l	#$7a46,d0
	bsr	call_display
	addq.w	#1,d4
	cmp.w	#6,d4
	blt	.v
	bra	.f
.b:	tst.l	$8d98(a5)		; (another view : the shields' alarm stopped, 0x8494)
	beq	.f
	SNDREL	$8d98,#1
	clr.l	$8d98(a5)
	clr.b	$8d91(a5)
.f:	move.l	(sp)+,d4
	rts
F_450da:
	lea	O_THREAT(a5),a0
	moveq	#10-1,d0
.c:	move.w	#-1,(a0)+
	dbra	d0,.c
	rts
; d0.w = s : smoke of a damaged ship (0x2b67b, type 12).
p_smoke:
	ENTER
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d7.w)
	beq	.f
	move.w	$c752(a5),d0
	and.w	#3,d0
	bne	.f
	move.w	d4,d0
	bsr	fiche
	move.w	$10(a0),d0
	asr.w	#1,d0
	subq.w	#1,d0
	cmp.w	O_C17A(a5,d7.w),d0
	bgt	.f
	bsr	F_286b8
	move.w	d0,d5			; k
	cmp.w	#-1,d5
	beq	.f
	OV	O_POS,d5,a2,d0		; position of k = position of s - front x radius
	OV	O_FRONT,d4,a0,d0
	move.l	a2,a1
	bsr	v_copy
	OW	O_RADIUS,d4,d0
	ext.l	d0
	asl.l	#8,d0
	neg.l	d0
	move.l	a2,a0
	bsr	v_times
	OV	O_POS,d4,a0,d0
	move.l	a2,a1
	bsr	v_plus
	lea	-12(sp),sp
	moveq	#20,d0
	move.l	sp,a0
	bsr	vector_random
	move.l	sp,a0
	move.l	a2,a1
	bsr	v_plus
	lea	12(sp),sp
	OV	O_SPEED,d5,a0,d0
	bsr	v_zero
	moveq	#2,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	#$34,d0
	move.w	d0,d1
	move.w	d5,d0
	move.w	d4,d2
	bsr	F_2cacc
	OW	O_SIZE,d4,d0
	OWS	O_SIZE,d5,d0,d1
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	bne	.f
	moveq	#7,d0
	move.w	d4,d1
	moveq	#-2,d2
	bsr	F_84b2
.f:	LEAVE
F_2b67b:				; d0.w = s : animation or smoke
	OW	O_TYPE,d0,d1
	cmp.w	#12,d1
	beq	p_smoke
	cmp.w	#5,d1
	beq	F_2b534
	cmp.w	#6,d1
	beq	F_2b534
	cmp.w	#7,d1
	beq	F_2b534
	cmp.w	#9,d1
	beq	F_2b534
	cmp.w	#10,d1
	beq	F_2b534
	rts
; d0.w = i : missile, explosion near a ship (0x43536).
F_43536:
	ENTER
	move.w	d0,d4
	OW	O_BB8E,d4,d0
	cmp.w	#-1,d0
	bne	.f
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	blt	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,d6
	move.w	d4,d0
	bsr	fiche
	cmp.w	4(a0),d6
	blt	.x
	cmp.w	#$32,d6
	bge	.n
	moveq	#7,d0
	bsr	m_random
	tst.w	d0
	bne	.n
.x:	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
.f:	LEAVE
F_2d245:				; sort of the candidates (D240) by distance (BE58)
	moveq	#0,d2
	move.b	$6649(a5),d2
	ext.w	d2			; n
	moveq	#0,d0			; di
.i:	move.w	d2,d3
	subq.w	#1,d3
	cmp.w	d3,d0
	bge	.f
	move.w	d0,d1			; si
.j:	addq.w	#1,d1
	cmp.w	d2,d1
	bge	.in
	move.w	d1,a0
	add.w	a0,a0
	move.w	d0,a1
	add.w	a1,a1
	move.w	$be58(a5,a0.w),d3
	cmp.w	$be58(a5,a1.w),d3
	bge	.j
	move.w	$be58(a5,a1.w),$be58(a5,a0.w)
	move.w	d3,$be58(a5,a1.w)
	move.b	$d240(a5,d0.w),d3
	move.b	$d240(a5,d1.w),$d240(a5,d0.w)
	move.b	d3,$d240(a5,d1.w)
	bra	.j
.in:	addq.w	#1,d0
	bra	.i
.f:	rts
p_candidate:				; d0.w = s : candidate (distance G_DIST)
	move.b	$6649(a5),d1
	ext.w	d1
	move.b	d0,$d240(a5,d1.w)
	add.w	d1,d1
	move.w	G_DIST(a5),$be58(a5,d1.w)
	addq.b	#1,$6649(a5)
	rts
p_aim_and_rush:			; d0.w = i : aim at G_VEC, speed of the class + 10
	move.l	d4,-(sp)
	move.w	d0,d4
	lea	-12(sp),sp
	lea	G_VEC(a5),a0
	move.l	sp,a1
	bsr	v_copy
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_aim_vec
	lea	12(sp),sp
	move.w	d4,d0
	move.l	(sp)+,d4
p_rush:
	move.l	d0,-(sp)
	bsr	F_26ad0
	add.l	#10,d0
	asl.l	#8,d0
	move.l	(sp)+,d1
	OLS	O_SETPOINT,d1,d0,d2
	rts
; d0.w = i : decoy 0x1D, follows its target or looks for one (0x435b0).
F_435b0:
	ENTER
	move.w	d0,d4
	tst.w	G_COS_I(a5)
	blt	.a
	cmp.b	#-1,O_TARGET(a5,d4.w)
	beq	.a
	move.w	d4,d0
	bsr	p_aim_and_rush
	bra	.f
.a:	move.b	#-1,O_TARGET(a5,d4.w)
	clr.b	$6649(a5)
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	blt	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	cmp.w	#9000,G_DIST(a5)
	bge	.n
	tst.w	G_COS_I(a5)
	ble	.n
	tst.w	G_COS_J(a5)
	bge	.n
	move.w	d5,d0
	bsr	p_candidate
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	bsr	F_2d245
	move.b	$6649(a5),d5
	ext.w	d5			; n
	ble	.e
	moveq	#3,d6			; pref
.p:	tst.w	d6
	ble	.e
	moveq	#0,d7
.k:	cmp.w	d5,d7
	bge	.pn
	move.b	$d240(a5,d7.w),d0
	ext.w	d0			; c
	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#13,O_TYPE(a5,d1.w)
	beq	.pc
	move.b	O_C458(a5,d0.w),d1
	ext.w	d1
	cmp.w	d6,d1
	beq	.pc
	addq.w	#1,d7
	bra	.k
.pc:	move.b	d0,O_TARGET(a5,d4.w)
	moveq	#0,d6
.pn:	subq.w	#1,d6
	bra	.p
.e:	cmp.b	#-1,O_TARGET(a5,d4.w)
	bne	.f
	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
.f:	LEAVE
; d0.w = i : decoy 0x1E, active (C364 = 4) : chooses the closest ship then aims at it.
F_436e0:
	ENTER
	move.w	d0,d4
	OW	O_C364,d4,d0
	cmp.w	#4,d0
	bne	.f
	cmp.b	#-1,O_TARGET(a5,d4.w)
	beq	.a
	move.w	d4,d0
	bsr	p_aim_and_rush
	bra	.f
.a:	clr.b	$6649(a5)
	OB	O_SHOOTER,d4,d6
	OW	O_TEAM,d6,d6		; team of the shooter
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.n
	cmp.w	O_TEAM(a5,d0.w),d6
	bne	.d
	cmp.b	#-1,O_BFD6(a5,d5.w)
	bne	.n
.d:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
	cmp.w	#9000,d0
	bge	.n
	move.w	d5,d0
	bsr	p_candidate
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	bsr	F_2d245
	tst.b	$6649(a5)
	ble	.f
	move.b	$d240(a5),O_TARGET(a5,d4.w)
.f:	LEAVE
	ifd	PERF_AI
; d0.w = i -> Z = 0 : no decision for it at this step : a ship (12, 13) far from the player (a component of
; the distance above PERF_FAR), one step in two, in flight on the 68030. It keeps its last commands. Modifies
; d0, d1, a0, a1.
perf_ai_skip:
	tst.b	instr_half
	beq.s	.no
	tst.w	$ac(a5)
	bne.s	.no
	move.w	d0,d1
	add.w	d1,d1
	move.w	O_TYPE(a5,d1.w),d1
	cmp.w	#12,d1
	blt.s	.no
	cmp.w	#13,d1
	bgt.s	.no
	move.w	G_STEP(a5),d1
	add.w	d0,d1
	btst	#0,d1
	beq.s	.no
	mulu	#12,d0
	lea	O_POS(a5),a1
	lea	(a1,d0.l),a0
	moveq	#3-1,d0
.c:	move.l	(a0)+,d1
	sub.l	(a1)+,d1
	bpl.s	.p
	neg.l	d1
.p:	cmp.l	#PERF_FAR,d1
	bhi.s	.yes
	dbra	d0,.c
.no:	moveq	#0,d0
	rts
.yes:
	ifd	PERF_STATS		; (decisions skipped : $3e0)
	addq.l	#1,$3e0.w
	endc
	moveq	#1,d0
	rts
	endc
; d0.w = i : decision of object i according to its type (0x2c0d0).
F_2c0d0:
	cmp.w	#4,$ac(a5)
	beq	.r
	move.w	d0,d1
	add.w	d1,d1
	move.w	O_TYPE(a5,d1.w),d1
	cmp.w	#2,$ac(a5)
	bne	.a
	cmp.w	#12,d1
	bge	F_3e81e			; (the attract demo : the ship's script)
.a:	cmp.w	#12,d1
	beq	F_4310f
	cmp.w	#1,d1			; (a dormant ship : F_2b06b already calls it itself)
	beq	F_434cf
	cmp.w	#13,d1
	beq	F_4334e
	cmp.w	#10,d1
	beq	F_43536
	cmp.w	#11,d1
	bne	.r
	move.l	d4,-(sp)		; decoys, every 4 steps (or the one of 6626)
	move.w	d0,d4
	move.w	G_STEP(a5),d0
	ext.l	d0
	divs.w	#4,d0
	swap	d0
	tst.w	d0
	beq	.b
	cmp.w	$6626(a5),d4
	bne	.f
.b:	OB	O_TARGET,d4,d1
	cmp.w	#-1,d1
	beq	.c
	move.w	d4,d0
	bsr	F_27ead
.c:	OW	O_CLASS,d4,d1
	move.w	d4,d0
	cmp.w	#$1c,d1
	bne	.c1
	bsr	p_rush
	bra	.f
.c1:	cmp.w	#$1d,d1
	bne	.c2
	bsr	F_435b0
	bra	.f
.c2:	cmp.w	#$1e,d1
	bne	.c3
	bsr	F_436e0
	bra	.f
.c3:	cmp.w	#$1f,d1
	bne	.f
	bsr	p_aim_and_rush
.f:	move.l	(sp)+,d4
.r:	rts
; d0.w = i : energy of the guns (BE3A) going back up towards 100 (0x2fd92).
F_2fd92:
	move.l	d4,-(sp)
	move.w	d0,d4
	bne	.a
	move.b	$d24d(a5),d0
	beq	.a
	moveq	#4,d0
	moveq	#0,d1
	bsr	F_ae23
	move.b	$d24d(a5),d1
	ext.w	d1
	cmp.w	d1,d0
	bcs	.f
.a:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#100,O_BE3A(a5,d0.w)
	bge	.f
	add.w	d0,d0
	move.w	O_C430+2(a5,d0.w),d1
	add.w	O_C430(a5,d0.w),d1
	move.w	$c98a(a5,d0.w),d2
	add.w	$c988(a5,d0.w),d2
	moveq	#2,d3
	cmp.w	d2,d1
	bge	.b
	moveq	#1,d3
.b:	move.w	d4,d0
	add.w	d0,d0
	add.w	O_BE3A(a5,d0.w),d3
	cmp.w	#100,d3
	ble	.c
	moveq	#100,d3
.c:	move.w	d3,O_BE3A(a5,d0.w)
.f:	move.l	(sp)+,d4
	rts
; d0.w = i : shields recharging (one point every +0xA steps of the class) (0x2fcbe).
F_2fcbe:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	bne	.a
	move.b	$d24d(a5),d0
	ext.w	d0
	ble	.a
	addq.w	#1,d0			; n
	move.w	G_STEP(a5),d1
	ext.l	d1
	divs.w	d0,d1
	swap	d1
	tst.w	d1
	bne	.f
.a:	moveq	#0,d5			; c
.c:	move.w	d4,d6
	add.w	d6,d6
	add.w	d6,d6
	add.w	d5,d6
	add.w	d5,d6
	lea	O_C430(a5,d6.w),a0	; a
	lea	$c988(a5,d6.w),a1	; mx
	move.w	(a1),d0
	cmp.w	(a0),d0
	bge	.b
	move.w	d0,(a0)
.b:	cmp.w	(a0),d0
	ble	.n
	move.l	a0,-(sp)
	move.w	d4,d0
	bsr	fiche
	move.w	$a(a0),d0		; p
	move.l	(sp)+,a0
	move.w	G_STEP(a5),d1
	ext.l	d1
	divs.w	d0,d1
	swap	d1
	tst.w	d1
	bne	.n
	addq.w	#1,(a0)
.n:	addq.w	#1,d5
	cmp.w	#2,d5
	blt	.c
.f:	movem.l	(sp)+,d4-d6
	rts
F_2fc93:				; d0.w = i : energy - 5 per step if the set point is positive
	OL	O_SETPOINT,d0,d1
	tst.l	d1
	ble	.f
	moveq	#5,d1
	bra	F_26b7d
.f:	rts
; The objects : first pass (animation, collisions, rotations, decision, actuator, energy),
; second pass (speed and position, shields) (0x2b06b).
F_2b06b:
	ENTER
	bsr	F_450da
	moveq	#0,d4
.p1:	move.w	d4,d7
	add.w	d7,d7
	move.w	O_TYPE(a5,d7.w),d0
	cmp.w	#1,d0
	bne	.a
	move.w	d4,d0			; (a dormant ship : 0x434cf)
	bsr	F_434cf
	bra	.n1
.a:	cmp.w	#3,d0
	ble	.n1
	move.w	d4,d0
	bsr	F_2b67b
	move.w	O_TYPE(a5,d7.w),d0
	cmp.w	#8,d0
	blt	.n1
	move.w	d4,d0
	bsr	F_2b89d
	move.w	d4,d0
	bsr	o_rotations
	cmp.w	#10,d4
	bge	.b
	cmp.w	#9,O_STATE(a5,d7.w)
	beq	.n1
.b:	tst.w	d4
	beq	.c
	ifd	PERF_AI
	move.w	d4,d0
	bsr	perf_ai_skip
	bne	.c
	endc
	move.w	d4,d0
	bsr	F_2c0d0
.c:	cmp.w	#10,d4
	bge	.n1
	cmp.w	#11,O_TYPE(a5,d7.w)
	blt	.n1
	tst.w	d4
	beq	.d
	move.w	d4,d0
	bsr	o_actuator
.d:	cmp.w	#12,O_TYPE(a5,d7.w)
	bne	.n1
	move.w	d4,d0
	bsr	F_2fd92
.n1:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.p1
	moveq	#0,d4
.p2:	move.w	d4,d7
	add.w	d7,d7
	cmp.w	#3,O_TYPE(a5,d7.w)
	ble	.n2
	move.w	d4,d0
	bsr	o_motion
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.n2
	move.w	d4,d0
	bsr	F_2fcbe
	move.w	d4,d0
	bsr	F_2fc93
.n2:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.p2
	LEAVE
CAMERA_OBJECT	equ	$3d
; Camera (object 61) according to the view mode (6624) (0x2988d).
F_2988d:
	cmp.w	#1,$3bce(a5)
	bne	.a
	bsr	F_4a68d			; (scripted camera : ejection.i)
.a:	move.w	$6624(a5),d0
	bne	.b
	moveq	#0,d0			; cockpit : the camera is the player
	moveq	#CAMERA_OBJECT,d1
	bsr	F_27bc4
	lea	O_SPEED(a5),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_POS(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bra	v_copy
.b:	cmp.w	#4,d0
	beq	p_view_chase
	cmp.w	#2,d0
	bhi	.b3
	move.w	d0,-(sp)		; right (1) and left (2) views : the camera's front is the
	lea	O_FRONT(a5),a0		;  player's right (1) or its opposite (2), its right the
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a1	;  player's front (1 : opposite)
	bsr	v_copy
	cmp.w	#1,(sp)
	bne.s	.b1
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a0
	bsr	v_neg
.b1:	lea	O_TOP(a5),a0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_RIGHT(a5),a0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	cmp.w	#2,(sp)+
	bne.s	.b2
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	bsr	v_neg
.b2:	lea	O_SPEED(a5),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_POS(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bra	v_copy
.b3:	cmp.w	#7,d0
	beq	p_view_target
	ifd	DISPLAY
	cmp.w	#14,d0
	bne.s	.b14
	moveq	#0,d0
	bra	p_view_tactical
.b14:
	endc
	cmp.w	#3,d0			; rear view (3) ; death of the player (9)
	beq.s	.b9
	cmp.w	#9,d0
	bne.s	.b12
.b9:	moveq	#0,d0			; camera at the player's place, towards the rear
	moveq	#CAMERA_OBJECT,d1
	bsr	F_27bc4
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a0
	bsr	v_neg
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	bsr	v_neg
	lea	O_SPEED(a5),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_POS(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bra	v_copy
.b12:	cmp.w	#6,d0
	beq	p_view_decoy
	cmp.w	#10,d0
	beq	p_view_capsule
	cmp.w	#11,d0
	beq	p_view_to_capsule
	cmp.w	#15,d0
	bne.s	.c13
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0	; (landing) the camera advances by its speed,
	lea	O_POS+12*CAMERA_OBJECT(a5),a1	;  turns (0x2b155), towards its set points (0x29800)
	bsr	v_plus
	moveq	#CAMERA_OBJECT,d0
	bsr	o_rotations
	bra	p_actuator_camera
.c13:	cmp.w	#13,d0
	bne.s	.c12
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0	; (pilot lost) the camera moves back, nose on the
	lea	O_POS+12*CAMERA_OBJECT(a5),a1	;  player
	bsr	v_plus
	moveq	#CAMERA_OBJECT,d0	; (0x26c90(0))
	lea	O_POS(a5),a0
	bra	p_orient
.c12:	cmp.w	#12,d0
	bne.s	.c8
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a1	; autopilot : the camera slides to its
	lea	O_POS+12*CAMERA_OBJECT(a5),a0	;  left (10 per step) and follows the player
	move.l	#-$a00,d0
	bsr	v_add_times
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	moveq	#CAMERA_OBJECT,d0	; (0x26c90)
	lea	O_POS(a5),a0
	bra	p_orient
.c8:	cmp.w	#8,d0			; chase view on a capital ship (0x29a1d) : behind object 6600 along
	bne	.nm			;  the camera's front, at the distance C98 ; plus its speed if not zero
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	$c98(a5),d0
	bsr	v_times
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_POS,d0,a0,d1
	lea	-12(sp),sp
	move.l	sp,a1
	bsr	v_copy
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	bsr	v_minus			; (pos(6600) - front x C98)
	move.l	sp,a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	12(sp),sp
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	m_long
	tst.l	d0
	beq.s	.c8f
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
.c8f:	rts
.nm:	rts				; (view 5, 0x29a7b : only the attract demo's camera script could set it,
					;  it does not : nothing)
; View 10 (ejection) : inside the pod, the camera is object 6600.
p_view_capsule:
	move.l	d4,-(sp)
	move.b	$6600(a5),d4
	ext.w	d4
	move.w	d4,d0
	moveq	#CAMERA_OBJECT,d1
	bsr	F_27bc4
	OV	O_SPEED,d4,a0,d0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	(sp)+,d4
	rts
; View 6 (0x29cd5) : the camera on the decoy 6626 : its front towards it ; far (> 250) : it goes there in
; 9EA0 / 2 steps (9EA0 : 0x20, - 1 per step, 8 at least) ; near : it stays at 250 ; a decoy of state 0 : the
; camera only turns ; the decoy gone : still, the cockpit 20 steps later (9150) ; then its speed.
p_view_decoy:
	ENTER_L 24
	move.w	$6626(a5),d4
	cmp.w	#-1,d4
	bne.s	.d
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	move.w	$9150(a5),d0
	addq.w	#1,$9150(a5)
	cmp.w	#$14,d0
	ble	.mv
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1bd
	bra	.mv
.d:	OV	O_POS,d4,a0,d0		; t = pos(decoy) - camera (-12)
	lea	-12(a6),a1
	bsr	v_copy
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	bsr	v_minus
	move.w	d4,d0
	add.w	d0,d0
	tst.w	$c364(a5,d0.w)
	beq	.fr
	lea	-12(a6),a0
	bsr	m_long
	cmp.l	#$fa00,d0
	ble.s	.n
	lea	-12(a6),a0		; far : speed = t / ((9EA0 >> 1) << 8)
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#0,d0
	move.w	$9ea0(a5),d0
	lsr.l	#1,d0
	lsl.l	#8,d0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_div
	move.w	$9ea0(a5),d0
	subq.w	#1,d0
	cmp.w	#8,d0
	bge.s	.m
	moveq	#8,d0
.m:	move.w	d0,$9ea0(a5)
	bra.s	.fr
.n:	lea	-12(a6),a0		; near : speed = t + (t normalised) x -250
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	movem.l	d1-d7,-(sp)
	bsr	flight_normalise
	movem.l	(sp)+,d1-d7
	lea	-24(a6),a0
	move.l	#-$fa00,d0
	bsr	v_times
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	v_plus
	lea	-24(a6),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
.fr:	lea	-12(a6),a0		; front = t
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
.mv:	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	LEAVE_L

; View 11 (ejection) : towards object 6600, brought back to 600 from it if it is closer ; then its
; speed.
p_view_to_capsule:
	ENTER_L 24
	move.b	$6600(a5),d4
	ext.w	d4
	OV	O_POS,d4,a0,d0		; d = pos(t) - camera (-12)
	lea	-12(a6),a1
	bsr	v_copy
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	bsr	v_minus
	lea	-12(a6),a0
	bsr	m_long
	cmp.l	#$25800,d0
	bge	.l
	lea	-12(a6),a0		; u = d normalised (0x2754f) x -600, + d
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	movem.l	d1-d7,-(sp)
	bsr	flight_normalise
	movem.l	(sp)+,d1-d7
	lea	-24(a6),a0
	move.l	#-$25800,d0
	bsr	v_times
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	v_plus
	lea	-24(a6),a0		; camera += u
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
.l:	lea	-12(a6),a0		; front = d
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	LEAVE_L

; --- scripted camera (overlay 0x4a3b0 ; ejection : script DGROUP:2544) --------------------------------
; d0.w = script : start (0x4a6e5) : 3BCE = 1, camera still at the axes of the world, first
; commands ; cut-off distance C42A = 100.
F_4a6e5:
	move.w	#1,$3bce(a5)
	move.w	d0,-(sp)
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0	; (0x26f4a)
	bsr	v_zero
	moveq	#CAMERA_OBJECT,d0
	bsr	F_27ae2
	move.w	(sp)+,$9e9e(a5)
	bsr	F_4a3b0
	move.w	#$64,$c42a(a5)
	rts
; Commands of the script (9E9E) until a wait (0x4a3b0) : -1 end (3BCC = -1, 3BCE = 0), 0xE n :
; wait n steps (BC08), 3 v : view v on object 3BCC ; 0xD : end of the batch.
F_4a3b0:
	move.l	d4,-(sp)
.l:	moveq	#0,d4
	move.w	$9e9e(a5),d4
	move.w	(a5,d4.l),d0
	cmp.w	#-1,d0
	bne.s	.e
	move.w	#-1,$3bcc(a5)
	clr.w	$3bce(a5)
	bra.s	.f
.e:	cmp.w	#$e,d0
	bne.s	.c
	move.w	2(a5,d4.l),$bc08(a5)
	bra.s	.f
.c:	addq.w	#2,d4
	move.w	d4,$9e9e(a5)
	cmp.w	#3,d0
	bne.s	.a
	move.w	(a5,d4.l),d0
	addq.w	#2,d4
	move.w	d4,$9e9e(a5)
	move.w	$3bcc(a5),d1
	bsr	F_2a1a4
	bra.s	.d
.a:	cmp.w	#$10,d0			; (beyond 0x10 : nothing)
	bhi.s	.d
	cmp.w	#$d,d0
	beq.s	.d
	bsr	cs_command
.d:	moveq	#0,d4
	move.w	$9e9e(a5),d4
	cmp.w	#$d,(a5,d4.l)
	bne	.l
.f:	move.l	(sp)+,d4
	rts
; Command d0.w of the script (its arguments : cs_arg) : 0 position of the camera (integers), 1 its
; rotations (yaw, pitch, roll), 2 speed = front x n, 9 object 63 at the axes of the camera,
; turned, speed of the camera + its front x n, 0xA / 0xB / 0xC speed / axes / position of 3BCC.
cs_command:
	tst.w	d0
	bne.s	.c1
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	moveq	#3-1,d1
.p:	move.w	d1,-(sp)
	bsr	cs_arg
	lsl.l	#8,d0
	move.l	d0,(a0)+
	move.w	(sp)+,d1
	dbra	d1,.p
	rts
.c1:	cmp.w	#1,d0
	bne.s	.c2
	moveq	#CAMERA_OBJECT,d0
	bra	cs_rotate
.c2:	cmp.w	#2,d0
	bne.s	.c9
	bsr	cs_arg
	lsl.l	#8,d0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	bra	v_times
.c9:	cmp.w	#9,d0
	bne.s	.ca
	moveq	#CAMERA_OBJECT,d0
	moveq	#$3f,d1
	bsr	F_27bc4
	moveq	#$3f,d0
	bsr	cs_rotate
	bsr	cs_arg
	lsl.l	#8,d0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	O_FRONT+12*$3f(a5),a1
	bra	v_add_times
.ca:	cmp.w	#$a,d0
	bne.s	.cb
	move.w	$3bcc(a5),d0
	OV	O_SPEED,d0,a0,d1
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bra	v_copy
.cb:	cmp.w	#$b,d0
	bne.s	.cc
	move.w	$3bcc(a5),d0
	moveq	#CAMERA_OBJECT,d1
	bra	F_27bc4
.cc:	cmp.w	#$c,d0
	bne.s	.c4
	move.w	$3bcc(a5),d0
	OV	O_POS,d0,a0,d1
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bra	v_copy
.c4:	cmp.w	#4,d0			; 4 to 8 : a rotation speed of the camera (4, 7 : negated) and
	blt.s	.cf			;  its bound
	cmp.w	#8,d0
	bgt.s	.cf
	move.w	d0,-(sp)
	sub.w	#4,d0
	add.w	d0,d0
	add.w	d0,d0
	lea	.rs(pc,d0.w),a1
	bsr	cs_arg
	cmp.w	#4,(sp)
	beq.s	.ng
	cmp.w	#7,(sp)
	bne.s	.ps
.ng:	neg.w	d0
.ps:	moveq	#0,d1
	move.w	(a1)+,d1
	move.w	d0,(a5,d1.l)
	bsr	cs_arg
	moveq	#0,d1
	move.w	(a1),d1
	move.w	d0,(a5,d1.l)
	addq.l	#2,sp
	rts
.rs:	dc.w	$D24A,$6601,$D24A,$6601,$CA3A,$6603,$CA3A,$6603,$CE98,$6605
.cf:	cmp.w	#$f,d0			; the camera's front towards 3BCC (not normalised), axes again
	bne.s	.c10
	move.w	$3bcc(a5),d0
	OV	O_POS,d0,a0,d1
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	bsr	v_minus
	moveq	#CAMERA_OBJECT,d0
	bra	o_reorthonormalise
.c10:	cmp.w	#$10,d0			; 3BCC : the ship of the pilot record n (C974)
	bne.s	.nm
	bsr	cs_arg
	moveq	#0,d1
.s:	move.w	d1,d2
	add.w	d2,d2
	cmp.w	$C974(a5,d2.w),d0
	beq.s	.so
	addq.w	#1,d1
	cmp.w	#10,d1
	blt.s	.s
	rts
.so:	move.w	d1,$3bcc(a5)
	rts
.nm:	rts				; (the other commands : not used by the game's scripts ; nothing)
; next argument of the script -> d0.l (signed word) ; keeps a0-a1
cs_arg:	moveq	#0,d1
	move.w	$9e9e(a5),d1
	move.w	(a5,d1.l),d0
	ext.l	d0
	addq.w	#2,d1
	move.w	d1,$9e9e(a5)
	rts
; d0.w = object : turned by yaw, pitch, roll (arguments of the script ; 0x27d50, 0x27d1f, 0x27d81)
cs_rotate:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	cs_arg
	move.w	d0,d1
	move.w	d4,d0
	moveq	#1,d2
	bsr	p_rotate_object
	bsr	cs_arg
	move.w	d0,d1
	move.w	d4,d0
	moveq	#0,d2
	bsr	p_rotate_object
	bsr	cs_arg
	move.w	d0,d1
	move.w	d4,d0
	moveq	#2,d2
	bsr	p_rotate_object
	move.l	(sp)+,d4
	rts
; At each step (0x2988d, 3BCE = 1 ; 0x4a68d) : 0xD, rotations of the camera finished -> continue ; 0xE :
; one wait less (at 0 : continue).
F_4a68d:
	moveq	#0,d1
	move.w	$9e9e(a5),d1
	move.w	(a5,d1.l),d0
	cmp.w	#$d,d0
	bne.s	.e
	moveq	#0,d0
	move.w	$d24a(a5),d2
	cmp.w	$ca3a(a5),d2
	bne.s	.x
	moveq	#1,d0
.x:	cmp.w	$ce98(a5),d0
	beq.s	.f
	addq.w	#2,d1
	move.w	d1,$9e9e(a5)
	bra	F_4a3b0
.e:	cmp.w	#$e,d0
	bne.s	.f
	move.w	$bc08(a5),d0
	subq.w	#1,$bc08(a5)
	cmp.w	#1,d0
	bge.s	.f
	addq.w	#4,d1
	move.w	d1,$9e9e(a5)
	bra	F_4a3b0
.f:	rts
p_actuator_camera:			; (0x29800 : flight_servo on the rotations of the camera)
	movem.l	d4-d7/a2,-(sp)
	lea	.axes(pc),a2
	moveq	#0,d7			; effort
	moveq	#3-1,d4
.e:	moveq	#0,d0
	move.w	(a2)+,d0
	moveq	#0,d1
	move.w	(a2)+,d1
	addq.l	#2,a2
	move.w	(a5,d0.l),d0
	sub.w	(a5,d1.l),d0
	bpl	.e1
	neg.w	d0
.e1:	add.w	d0,d7
	dbra	d4,.e
	lea	.axes(pc),a2
	moveq	#3-1,d4
.a:	moveq	#0,d5
	move.w	(a2)+,d5		; speed
	moveq	#0,d6
	move.w	(a2)+,d6		; aimed
	moveq	#0,d3
	move.w	(a2)+,d3
	move.w	(a5,d3.l),d3		; maximum
	move.w	(a5,d5.l),d0
	move.w	(a5,d6.l),d1
	move.w	d7,d2
	movem.l	d4-d7/a2,-(sp)
	bsr	flight_servo
	movem.l	(sp)+,d4-d7/a2
	move.w	d0,(a5,d5.l)
	move.w	d1,(a5,d6.l)
	dbra	d4,.a
	movem.l	(sp)+,d4-d7/a2
	rts
.axes:	dc.w	$bfbc,$d24a,$6601,$be14,$ca3a,$6603,$d226,$ce98,$6605
; View 7, target (F7, 0x29dfb) : camera 300 to the right of the player, its front towards the target
; (C284), moved back by 600 along it, axes re-orthonormalised ; no target : back to the cockpit.
p_view_target:
	ENTER_L	12
	move.b	$C284(a5),d5
	cmp.b	#-1,d5
	bne.s	.t
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1bd
	LEAVE_L
.t:	ext.w	d5
	lea	O_RIGHT(a5),a0		; cam = pos + right x 300
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$12C00,d0
	bsr	v_times
	lea	O_POS(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	OV	O_POS,d5,a0,d0		; d = pos(target) - cam, normalised
	lea	-12(a6),a1
	bsr	v_copy
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	lea	-12(a6),a1
	bsr	v_minus
	lea	-12(a6),a0
	bsr	m_norm
	lea	-12(a6),a0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	-12(a6),a0		; cam += d x -600
	move.l	#-$25800,d0
	bsr	v_times
	lea	-12(a6),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
	LEAVE_L

; d0.w = init : tactical view (F6, view 14 ; 0x2c530, each step from 0x2988d) : object 0x3F at the
; centre of the ships (types >= 12 among 0-9 ; alone : 400 right, up and ahead of the player), axes
; from CAC (PC order in the DGROUP), nose on the player, then moved by r / 4 to its right, 150 up and r
; ahead (r = (radius >> 3) x 9 + 0x2BC00 ; radius : greatest distance to the centre, or the player's
; beyond 0x1F4000) ; the camera there, nose on the centre (on the player beyond 0x271000). init :
; full screen 320 x 200 (6 : the original's choice with enough free memory), speed of the camera 0.
	ifd	DISPLAY
p_view_tactical:
	ENTER_L	36
	tst.w	d0
	beq.s	.c
	clr.w	C_VIEW(a5)		; (0x5363)
	moveq	#6,d0
	bsr	disp_3ea73
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
.c:	lea	$CAC(a5),a0		; w (-36)
	lea	-36(a6),a1
	moveq	#3-1,d1
.w:	move.l	(a0)+,d0
	ror.w	#8,d0
	swap	d0
	ror.w	#8,d0
	move.l	d0,(a1)+
	dbra	d1,.w
	moveq	#0,d6			; n : ships
	moveq	#0,d5
.n:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#$C,O_TYPE(a5,d0.w)
	blt.s	.n1
	addq.w	#1,d6
.n1:	addq.w	#1,d5
	cmp.w	#10,d5
	blt.s	.n
	cmp.w	#1,d6
	bgt.s	.m
	move.l	#$4B000,d7		; alone : radius 0x4B000, centre near the player
	move.l	d7,d4
	moveq	#0,d0
	move.w	#$190,d1
	move.w	d1,d2
	move.w	d1,d3
	lea	-12(a6),a1
	bsr	F_26cfa
	bra	.r
.m:	lea	-12(a6),a0		; c = sum of pos / n (each component, truncated)
	bsr	v_zero
	moveq	#0,d5
.s:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#$C,O_TYPE(a5,d0.w)
	blt.s	.s1
	OV	O_POS,d5,a0,d0
	lea	-12(a6),a1
	moveq	#3-1,d1
.s0:	move.l	(a0)+,d0
	divs.l	d6,d0
	add.l	d0,(a1)+
	dbra	d1,.s0
.s1:	addq.w	#1,d5
	cmp.w	#10,d5
	blt.s	.s
	move.l	#$4B000,d7		; mx
	moveq	#0,d4			; the player's distance
	moveq	#9,d5
.l:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#$C,O_TYPE(a5,d0.w)
	blt.s	.l2
	OV	O_POS,d5,a0,d0
	lea	-24(a6),a1
	bsr	v_copy
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	v_minus
	lea	-24(a6),a0
	movem.l	d4-d7,-(sp)
	bsr	m_long
	movem.l	(sp)+,d4-d7
	cmp.l	d7,d0
	ble.s	.l1
	move.l	d0,d7
.l1:	tst.w	d5
	bne.s	.l2
	move.l	d0,d4
.l2:	dbra	d5,.l
	cmp.l	#$1F4000,d7
	bgt.s	.r
	move.l	d7,d4
.r:	asr.l	#3,d4			; r
	muls.l	#9,d4
	add.l	#$2BC00,d4
	lea	-12(a6),a0		; object 0x3F at the centre, axes w, nose on the player
	lea	O_POS+12*$3F(a5),a1
	bsr	v_copy
	lea	-36(a6),a0
	lea	O_RIGHT+12*$3F(a5),a1
	bsr	v_copy
	lea	-36(a6),a0
	lea	O_TOP+12*$3F(a5),a1
	bsr	v_copy
	moveq	#$3F,d0
	lea	O_POS(a5),a0
	bsr	p_orient
	move.l	d4,d5			; moved : right x r / 4, top x 150, front x r
	asr.l	#2,d5
	lea	O_RIGHT+12*$3F(a5),a2
	bsr.s	.mv
	move.l	#$9600,d5
	lea	O_TOP+12*$3F(a5),a2
	bsr.s	.mv
	move.l	d4,d5
	lea	O_FRONT+12*$3F(a5),a2
	bsr.s	.mv
	lea	O_POS+12*$3F(a5),a0	; the camera there, axes w, nose on the centre (or the player)
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	-36(a6),a0
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	-36(a6),a0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	-12(a6),a0
	cmp.l	#$271000,d7
	blt.s	.o
	lea	O_POS(a5),a0
.o:	moveq	#CAMERA_OBJECT,d0
	bsr	p_orient
	LEAVE_L
.mv:	move.l	a2,a0			; pos(0x3F) += a2 x d5
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	move.l	d5,d0
	bsr	v_times
	lea	-24(a6),a0
	lea	O_POS+12*$3F(a5),a1
	bra	v_plus
	endc

; View 4 (after the death of the player) : the camera aims at object 6600 and slides towards a point
; behind him, roll aligned with his.
p_view_chase:
	ENTER_L 24
	moveq	#CAMERA_OBJECT,d4
	move.b	$6600(a5),d5
	ext.w	d5			; t
	OW	O_TYPE,d5,d0
	tst.w	d0
	beq	.pos
	lea	O_POS+12*CAMERA_OBJECT(a5),a2	; cam
	OV	O_POS,d5,a3,d0
	move.l	a3,a0			; dir = pos(t) - cam (-12)
	lea	-12(a6),a1
	bsr	v_copy
	move.l	a2,a0
	lea	-12(a6),a1
	bsr	v_minus
	lea	O_FRONT(a5),a0		; p = front of the player normalised x (back << 8) + pos(t)
	lea	-24(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	bsr	m_norm
	move.l	#-700<<8,d0
	tst.w	$c9d(a5)
	beq	.r
	move.l	#-500<<8,d0
.r:	lea	-24(a6),a0
	bsr	v_times
	move.l	a3,a0
	lea	-24(a6),a1
	bsr	v_plus
	move.l	a2,a0			; d = p - cam
	lea	-24(a6),a1
	bsr	v_minus
	move.l	#25<<8,d0
	tst.w	$c9d(a5)
	beq	.l
	move.l	#7<<8,d0
.l:	lea	-24(a6),a0
	bsr	v_div
	lea	-24(a6),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
.m:	lea	-12(a6),a0		; halves until |c| <= 0xF00
	moveq	#3-1,d0
.m1:	move.l	(a0),d1
	asr.l	#1,d1
	move.l	d1,(a0)+
	dbra	d0,.m1
	lea	-12(a6),a0
	moveq	#3-1,d0
.m2:	move.l	(a0)+,d1
	cmp.l	#-$f00,d1
	blt	.m
	cmp.l	#$f00,d1
	bgt	.m
	dbra	d0,.m2
	lea	-12(a6),a0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.w	d4,d0
	bsr	o_reorthonormalise
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27f90
	move.w	d0,$ce98(a5)
	beq	.pos
	bpl	.a
	neg.w	d0
.a:	cmp.w	#4,d0
	ble	.b
	move.w	#4,$6605(a5)
	bsr	p_actuator_camera
	move.w	d4,d0
	bsr	o_rotations
	bra	.pos
.b:	clr.w	$ce98(a5)
	lea	O_TOP(a5),a0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
.pos:	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	LEAVE_L
; A flight step : upkeep, lifetime, objects, camera, the sound's director, counter (0x5515).
F_5515:
	bsr	F_55be
	bsr	F_2acf9
	bsr	F_2b06b
	bsr	F_2988d
	bsr	F_8247
	addq.w	#1,G_STEP(a5)
	rts

; --- the sound's director of the flight (0x8247 ; music : 0x814d, 0x80db) ---------------------------
; The sound's director (each step) : the music (0x814d) ; ships of type 9 at rest (B862 = 0) and more
; than 100 away (C8C2) : sound 6 if theirs is over ; one fighter (types 0xC, 0xD) on screen, closer than
; 0x4F6, passing by (its position in 20 ticks against the camera : dot < 0xDD) : the fly-by's sound (2 :
; record 0x526 changed : note 0, time 1, target 0x7F ; 65E, 660).
F_8247:
	tst.w	$772c(a5)
	beq	.r
	ENTER
	bsr	F_814d
	tst.w	$654(a5)
	beq	.x
	moveq	#0,d4			; si
.l:	cmp.w	$65e(a5),d4
	bne.s	.t
	move.w	#-1,$65e(a5)
.t:	move.w	d4,d5
	add.w	d5,d5
	move.w	O_TYPE(a5,d5.w),d1
	cmp.w	#9,d1
	bne.s	.c
	tst.w	O_B862(a5,d5.w)
	bne	.n
	cmp.w	#$64,$c8c2(a5,d5.w)
	bls	.n
	move.w	d4,d0
	lsl.w	#2,d0
	move.l	$8a8c(a5,d0.w),d1	; (its sound over : no handle, or no channel)
	beq.s	.p6
	and.l	#$ffff,d1
	tst.b	1(a5,d1.l)
	bne	.n
.p6:	moveq	#6,d0
	move.w	d4,d1
	moveq	#1,d2
	bsr	F_84b2
	bra	.n
.c:	cmp.w	#$c,d1
	beq.s	.c1
	cmp.w	#$d,d1
	bne	.n
.c1:	cmp.w	#-$7fff,O_SCREEN_X(a5,d5.w)
	beq	.n
	cmp.w	#$4f6,O_B862(a5,d5.w)
	bhs	.n
	cmp.w	#-1,$65e(a5)
	bne	.e
	lea	-24(sp),sp
	OV	O_SPEED,d4,a0,d0	; its position in 20 ticks against the camera
	move.l	sp,a1
	bsr	v_copy
	move.l	sp,a0
	move.l	#$1400,d0
	bsr	v_times
	OV	O_POS,d4,a0,d0
	move.l	sp,a1
	bsr	v_plus
	lea	$ac9e(a5),a0
	move.l	sp,a1
	bsr	v_minus
	OV	O_POS,d4,a0,d0		; its position against the camera
	lea	12(sp),a1
	bsr	v_copy
	lea	$ac9e(a5),a0
	lea	12(sp),a1
	bsr	v_minus
	move.l	sp,a0
	lea	12(sp),a1
	bsr	m_scal
	lea	24(sp),sp
	cmp.l	#$dd,d0
	bge.s	.n
	move.w	d4,$65e(a5)
	move.w	#$a,$660(a5)
	clr.b	$528(a5)		; (the record 0x526 : bytes of the PC, little-endian)
	move.b	#1,$52a(a5)
	clr.b	$52b(a5)
	move.b	#$7f,$52c(a5)
	moveq	#2,d0
	move.w	d4,d1
	moveq	#8,d2
	bsr	F_84b2
	bra.s	.n
.e:	cmp.w	$65e(a5),d4
	bne.s	.n
	subq.w	#1,$660(a5)
	bne.s	.n
	move.w	#-1,$65e(a5)
.n:	addq.w	#1,d4
	cmp.w	#$40,d4
	blt	.l
.x:	LEAVE
.r:	rts

; The music of the flight (0x814d ; 0x7eeb after the current piece) : TrainSim 0x14 ; in combat (658)
; every 16 steps or at the piece's end : 3 aimed at by a big ship, 1 / 2 by the situation (0x4549b,
; 0x4555b), else by the enemies (0x6f38 : 2 or more 4, 1 : 5, 0 : 0) ; the end of the combat (0x45299(1)
; false : 658 = 0) ; without combat : 0x80db, the combat starts (0x45299(2)).
F_814d:
	ENTER
	move.w	$7a01(a5),d6		; (the piece over : 7A01, read at the entry)
	tst.w	$65a(a5)
	beq	.x
	tst.w	G_TRAINSIM(a5)
	beq.s	.c
	SND	$7eeb,#$14,#1,#0
	bra	.x
.c:	moveq	#-1,d5			; the piece
	move.w	G_STEP(a5),d0
	and.w	#$f,d0
	beq.s	.go
	tst.w	d6
	beq	.m
.go:	tst.w	$658(a5)
	beq.s	.nc
	clr.w	$656(a5)
	moveq	#0,d0
	bsr	F_45589
	moveq	#3,d5
	tst.w	d0
	bne.s	.e
	moveq	#0,d0
	bsr	F_4549b
	moveq	#1,d5
	tst.w	d0
	bne.s	.e
	moveq	#0,d0
	bsr	F_4555b
	moveq	#2,d5
	tst.w	d0
	bne.s	.e
	bsr	F_6f38
	moveq	#4,d5
	cmp.w	#2,d0
	bge.s	.e
	moveq	#5,d5
	cmp.w	#1,d0
	beq.s	.e
	moveq	#0,d5
.e:	moveq	#1,d0
	bsr	F_45299
	tst.w	d0
	bne.s	.m
	clr.w	$658(a5)
	bra.s	.m
.nc:	bsr	F_80db
	move.w	d0,d5
	moveq	#2,d0
	bsr	F_45299
	tst.w	d0
	beq.s	.m
	move.w	#1,$658(a5)
.m:	ext.l	d5
	SND	$7eeb,d5,#1,#0
.x:	LEAVE

; -> d0.w = the piece of the flight without enemies (0x80db) : by the order AE4C (1 : 0x12, 2 : 0x11, 3 and
; 9 : 0x10, else 0xF) ; the point reached (D25B + 0x19 [660D] = 1) : 0xC, or 0xD / 0xE if its objective is
; done (0x463c0(0)).
F_80db:
	move.l	d4,-(sp)
	move.w	O_ORDER(a5),d0
	moveq	#$f,d4
	cmp.w	#1,d0
	bne.s	.a
	moveq	#$12,d4
	bra.s	.t
.a:	cmp.w	#2,d0
	bne.s	.b
	moveq	#$11,d4
	bra.s	.t
.b:	cmp.w	#3,d0
	beq.s	.c
	cmp.w	#9,d0
	bne.s	.t
.c:	moveq	#$10,d4
.t:	move.b	$660d(a5),d0
	ext.w	d0
	muls.w	#$19,d0
	cmp.w	#1,$d25b(a5,d0.l)
	bne.s	.f
	moveq	#0,d0
	bsr	F_463c0
	moveq	#$c,d4
	tst.w	d0
	beq.s	.f
	moveq	#$d,d4
	tst.w	O_ORDER(a5)
	beq.s	.f
	moveq	#$e,d4
.f:	move.w	d4,d0
	move.l	(sp)+,d4
	rts

; d0.w = k -> d0.w = 1 if the objective of ship k is done (0x463c0 : by its order AE4C + 2 k : 0 always ;
; 1, 3, 4 : its group's record D3E6 + 2 k present ; 2 : missing or destroyed, 0x45f74 ; else 0)
F_463c0:
	add.w	d0,d0
	move.w	O_ORDER(a5,d0.w),d1
	beq.s	.one
	cmp.w	#2,d1
	beq.s	.two
	cmp.w	#4,d1
	bhi.s	.zero
	move.w	O_GROUP(a5,d0.w),d0
	bsr	F_45f74
	tst.w	d0
	seq	d0
	and.w	#1,d0
	rts
.two:	move.w	O_GROUP(a5,d0.w),d0
	bra	F_45f74
.one:	moveq	#1,d0
	rts
.zero:	moveq	#0,d0
	rts

; d0.w = j -> d0.w = 1 if the player's target (C284) is behind j, its nose on him (0x4555b)
F_4555b:
	movem.l	d4-d5,-(sp)
	move.w	d0,d5
	move.b	$c284(a5),d4
	ext.w	d4
	move.w	d4,d0
	bsr	F_451dd
	tst.w	d0
	bne.s	.z
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_4546b
	tst.w	d0
	beq.s	.z
	moveq	#1,d0
	bra.s	.f
.z:	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5
	rts
