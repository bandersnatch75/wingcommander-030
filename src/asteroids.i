; asteroids.i - asteroid and mine fields (overlay 0x48610 ; model : tools-py/wc/asteroids.py)
; Areas recorded by a wave (0x49150 : table CDF6, 0x14 bytes : type 0x16 asteroids / 0x17
; mines, centre, radius (+0xE, +0x10), number (+0x12) ; BFF6 areas), area where the player is (C362,
; 0x49196, every 16 steps), objects created around him and replaced along the flight (0x490b7, from
; the scenery 0x2a9a6 : 20 places 6610, objects 10-60), given back when he moves away (0x48fcb). Mines (class
; 0x21) : they rush at the player (0x48f3e). Asteroid hit : fragments (class 0x28, 0x2b816).

A_ZONES		equ	$CDF6
A_NZONES	equ	$BFF6
A_ZONE		equ	$C362
A_PLACES	equ	$6610		; 20 bytes : objects of the field (-1 : free)
A_SPEED	equ	$39A2		; speed of the player (0x2d1ed)
A_NUMBER	equ	$39A4		; objects of the field
A_O3F		equ	$3F		; computation object (place of a new object)

	section	text

; d0.w = type, a0 = centre, d1.w = radius, d2.w = number : area of the wave (0x49150 ; 7 at most).
F_49150:
	move.w	A_NZONES(a5),d3
	cmp.w	#7,d3
	bge.s	.f
	mulu	#$14,d3
	lea	A_ZONES(a5,d3.l),a1
	move.w	d0,(a1)
	move.l	(a0)+,2(a1)
	move.l	(a0)+,6(a1)
	move.l	(a0),10(a1)
	move.w	d1,$10(a1)
	move.w	d1,$e(a1)
	move.w	d2,$12(a1)
	addq.w	#1,A_NZONES(a5)
.f:	rts

; d0.w = s : object of the field given back (0x4879a).
F_4879a:
	bsr	F_286e6
	move.w	A_NUMBER(a5),d0
	subq.w	#1,d0
	bpl.s	.p
	moveq	#0,d0
.p:	move.w	d0,A_NUMBER(a5)
	rts

; area left : objects of the field given back (0x487be).
F_487be:
	move.l	d4,-(sp)
	moveq	#0,d4
.l:	move.b	A_PLACES(a5,d4.w),d0
	ext.w	d0
	bsr	F_4879a
	st	A_PLACES(a5,d4.w)
	addq.w	#1,d4
	cmp.w	#20,d4
	blt.s	.l
	clr.w	A_ZONE(a5)
	move.l	(sp)+,d4
	rts

; -> d0 = |0x19 - speed| x 2 (0x487e5).
F_487e5:
	moveq	#$19,d0
	sub.w	A_SPEED(a5),d0
	bpl.s	.p
	neg.w	d0
.p:	add.w	d0,d0
	rts

; -> d0 = min(0x14, random(7) + 10) (0x487f8).
F_487f8:
	moveq	#7,d0
	bsr	m_random
	add.w	#$a,d0
	cmp.w	#$14,d0
	ble.s	.f
	moveq	#$14,d0
.f:	rts

; d0.w = s, d1.w = flip : axes of s permuted at random (one chance in two in each direction),
; front flipped one time in two if asked (0x48818).
F_48818:
	ENTER_L 12
	move.w	d0,d4
	move.w	d1,d5
	OV	O_RIGHT,d4,a2,d0
	OV	O_TOP,d4,a3,d0
	OV	O_FRONT,d4,a4,d0
	bsr	percent
	cmp.w	#$32,d0
	bge.s	.b
	move.l	a2,a0			; d' = a, a' = h, h' = d
	lea	-12(a6),a1
	bsr	v_copy
	move.l	a4,a0
	move.l	a2,a1
	bsr	v_copy
	move.l	a3,a0
	move.l	a4,a1
	bsr	v_copy
	lea	-12(a6),a0
	move.l	a3,a1
	bsr	v_copy
	bra.s	.r
.b:	move.l	a3,a0			; h' = a, a' = d, d' = h
	lea	-12(a6),a1
	bsr	v_copy
	move.l	a4,a0
	move.l	a3,a1
	bsr	v_copy
	move.l	a2,a0
	move.l	a4,a1
	bsr	v_copy
	lea	-12(a6),a0
	move.l	a2,a1
	bsr	v_copy
.r:	tst.w	d5
	beq.s	.f
	bsr	percent
	cmp.w	#$32,d0
	bge.s	.f
	move.l	a4,a0
	bsr	v_neg
.f:	LEAVE_L

; a0 = word : brought to a multiple of d0.w (signed remainder) (0x48964).
F_48964:
	move.w	(a0),d1
	ext.l	d1
	divs	d0,d1
	swap	d1
	sub.w	d1,(a0)
	rts

; a0 = centre, a1 = point, d0.w = r -> d0 = 1 if the point is less than r from the centre (0x2840a).
a_in:
	move.w	d0,-(sp)
	move.l	a1,d1
	lea	a_tmp,a1
	exg	d1,a0
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	move.l	8(a0),8(a1)
	move.l	d1,a0
	bsr	v_minus
	lea	a_tmp,a0
	move.w	(sp)+,d0
	bra	F_8ee0

; a0 = area, a1 = point -> d0 = 1 if the point is inside the area + 0x10CC (0x48c7b).
F_48c7b:
	move.w	$e(a0),d0
	add.w	#$10cc,d0
	addq.l	#2,a0
	bra.s	a_in

; d0.w = s, a0 = point, d1.w = ahead : new object s of the field at a0 (0x4897a) : asteroid (class
; 0x22-0x26 at random) or mine (0x21). ahead : heading towards the future position of the player, speed to
; meet him there ; else heading towards the centre of the area, random axes, moved back by at most 1000 x front.
F_4897a:
	ENTER_L 12
	move.w	d0,d4
	move.w	d1,d6			; ahead
	move.l	a0,a3
	moveq	#$21,d5			; class
	move.w	A_ZONE(a5),d0
	cmp.w	#$16,(a5,d0.l)
	bne.s	.c
	moveq	#5,d0
	bsr	m_random
	add.w	#$22,d0
	move.w	d0,d5
.c:	move.w	d4,d0
	move.w	d5,d1
	moveq	#-1,d2
	bsr	F_2cacc
	OV	O_POS,d4,a1,d0
	move.l	a3,a0
	bsr	v_copy
	cmp.w	#$21,d5
	bne.s	.a
	moveq	#0,d6			; mine : heading at the player, random axes
	move.w	d4,d0
	lea	O_POS(a5),a0
	bsr	p_orient
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_48818
	moveq	#2,d7			; (speed)
	bra	.v
.a:	tst.w	d6
	beq	.z
	moveq	#$f,d0			; ahead of the player
	bsr	m_random
	move.w	d0,d3
	move.b	$bff4(a5),d1
	ext.w	d1
	moveq	#$41,d0
	cmp.w	#4,d1
	bge.s	.a1
	move.b	$39a6(a5,d1.w),d0
	ext.w	d0
.a1:	add.w	d3,d0
	move.w	d0,d7			; n
	bsr	F_487e5
	bsr	m_random
	sub.w	d0,d7
	moveq	#7,d0
	tst.w	$660e(a5)
	beq.s	.a2
	moveq	#$2d,d0
.a2:	cmp.w	d0,d7
	bge.s	.a3
	move.w	d0,d7
.a3:	lea	O_SPEED(a5),a0		; p = future position of the player
	lea	-12(a6),a1
	bsr	v_copy
	move.l	a1,a0
	move.w	d7,d0
	ext.l	d0
	lsl.l	#8,d0
	bsr	v_times
	lea	O_POS(a5),a0
	lea	-12(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	p_orient
	OV	O_POS,d4,a0,d0		; distance from p to s (0x27db2)
	lea	a_tmp,a1
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	move.l	8(a0),8(a1)
	lea	-12(a6),a0
	bsr	v_minus
	lea	a_tmp,a0
	bsr	m_long
	bsr	en_word
	move.w	d0,a4			; d
	bsr	c_rand			; q = max(3, n - rand x 5 / 0x8000)
	mulu	#5,d0
	moveq	#15,d1
	lsr.l	d1,d0
	move.w	d7,d1
	sub.w	d0,d1
	cmp.w	#3,d1
	bge.s	.a4
	moveq	#3,d1
.a4:	move.w	a4,d0
	ext.l	d0
	divs	d1,d0
	move.w	d0,d7
	bra.s	.v
.z:	move.w	A_ZONE(a5),d0		; towards the centre of the area
	lea	2(a5,d0.l),a0
	move.w	d4,d0
	bsr	p_orient
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_48818
	moveq	#0,d7
	bsr	percent
	cmp.w	#$14,d0
	blt.s	.v
	bsr	F_487f8
	move.w	d0,d7
.v:	bsr	a_enemy_16000		; (enemy closer than 16 000 : still)
	beq.s	.v1
	moveq	#0,d7
.v1:	OV	O_FRONT,d4,a0,d0	; speed = front x di
	OV	O_SPEED,d4,a1,d0
	bsr	v_copy
	move.l	a1,a0
	move.w	d7,d0
	ext.l	d0
	lsl.l	#8,d0
	bsr	v_times
	tst.w	d6
	bne.s	.m
	move.w	#$3e8,d0		; moved back : position - front x (random(1000) << 8, 16 bits)
	bsr	m_random
	lsl.w	#8,d0
	ext.l	d0
	move.l	d0,d7
	OV	O_FRONT,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	d7,d0
	bsr	v_times
	lea	-12(a6),a0
	OV	O_POS,d4,a1,d0
	bsr	v_minus
.m:	cmp.w	#$21,d5
	bne.s	.f
	OV	O_POS,d4,a2,d0		; mine : low words of the coordinates multiples of 200
	moveq	#3-1,d7
.m1:	lea	2(a2),a0
	move.w	#200,d0
	bsr	F_48964
	addq.l	#4,a2
	dbra	d7,.m1
.f:	clr.b	$ae75(a5,d4.w)
	OWS	O_BB8E,d4,#0,d0
	addq.w	#1,A_NUMBER(a5)
	LEAVE_L

; -> Z = 0 (d0 = 1) if an enemy (ship of team 1) is closer than 16 000 to the player
; (0x21bfa (0, 16 000)).
a_enemy_16000:
	move.l	d4,-(sp)
	moveq	#0,d4
.s:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$c,O_TYPE(a5,d0.w)
	blt.s	.n
	cmp.w	#1,O_TEAM(a5,d0.w)
	bne.s	.n
	lea	O_POS(a5),a0
	OV	O_POS,d4,a1,d0
	move.w	#$3e80,d0
	bsr	a_in
	tst.w	d0
	bne.s	.f
.n:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.s
	moveq	#0,d0
.f:	move.l	(sp)+,d4
	tst.w	d0
	rts

; -> d0 = 1 if a place is found (a_point), d1 = ahead (0x48cb9) : ahead of the player (object 0x3F :
; his axes, turned at random and according to his rotation speeds), at 0xBEA ; beyond 3000 from him and inside
; the area ; ahead : cone of the player's class (39AA) or frame 5-20, at random -> encounter.
F_48cb9:
	ENTER
	moveq	#0,d0
	moveq	#A_O3F,d1
	bsr	F_27bc4
	lea	O_POS(a5),a0
	lea	O_POS+12*A_O3F(a5),a1
	bsr	v_copy
	moveq	#$14,d0
	bsr	F_44de3
	move.w	d0,d4			; si
	moveq	#$23,d0
	bsr	F_44de3
	move.w	d0,d5			; di
	moveq	#0,d6			; ahead
	move.w	d5,d7			; |di|
	bpl.s	.ad
	neg.w	d7
.ad:	tst.w	$6624(a5)
	bne.s	.b
	move.b	$bff4(a5),d0
	ext.w	d0
	cmp.w	#3,d0
	bgt.s	.b
	add.w	d0,d0
	move.b	$39aa(a5,d0.w),d1
	ext.w	d1
	cmp.w	d4,d1
	bge.s	.r
	move.b	$39ab(a5,d0.w),d1
	ext.w	d1
	cmp.w	d4,d1
	ble.s	.r
	cmp.w	#$13,d7
	bge.s	.r
	bsr	percent
	cmp.w	#$3c,d0
	bge.s	.r
	moveq	#1,d6
	bra.s	.r
.b:	move.w	d4,d0
	bpl.s	.b1
	neg.w	d0
.b1:	cmp.w	#5,d0
	ble.s	.r
	cmp.w	#$14,d0
	bge.s	.r
	cmp.w	#5,d7
	ble.s	.r
	cmp.w	#$14,d7
	bge.s	.r
	bsr	percent
	cmp.w	#$1e,d0
	bge.s	.r
	moveq	#1,d6
.r:	move.w	$bf42(a5),d2		; turned according to the rotation speeds (0x46435)
	lea	.borne(pc),a0
	bsr	F_46435
	add.w	d0,d4
	move.w	$bd9a(a5),d2
	lea	.borne(pc),a0
	bsr	F_46435
	add.w	d0,d5
	move.w	d5,d0			; yaw (0x277cc), then pitch (0x27641)
	lea	O_RIGHT+12*A_O3F(a5),a0
	lea	O_FRONT+12*A_O3F(a5),a1
	moveq	#1,d1
	bsr	m_rotate
	move.w	d4,d0
	lea	O_TOP+12*A_O3F(a5),a0
	lea	O_FRONT+12*A_O3F(a5),a1
	moveq	#0,d1
	bsr	m_rotate
	lea	O_POS+12*A_O3F(a5),a0	; point at 0xBEA ahead
	lea	a_point,a1
	bsr	v_copy
	move.l	a1,a0
	lea	O_FRONT+12*A_O3F(a5),a1
	move.w	#$bea,d0
	bsr	v_shift
	lea	O_POS(a5),a0		; beyond 3000 from the player
	lea	a_point,a1
	move.w	#$bb8,d0
	bsr	a_in
	tst.w	d0
	bne.s	.non
	move.w	A_ZONE(a5),d0		; inside the area
	lea	(a5,d0.l),a0
	move.w	$e(a0),d0
	addq.l	#2,a0
	lea	a_point,a1
	bsr	a_in
	tst.w	d0
	beq.s	.non
	moveq	#1,d0
	bra.s	.f
.non:	moveq	#0,d0
.f:	move.w	d6,d1
	LEAVE
.borne:	dc.w	-15,15,-150,150

; -> d0 = new object of the field, -1 else (0x48ed8).
F_48ed8:
	move.l	d4,-(sp)
	bsr	F_286b8
	move.w	d0,d4
	cmp.w	#-1,d0
	beq.s	.f
	bsr	F_48cb9
	tst.w	d0
	beq.s	.n
	move.w	d4,d0
	lea	a_point,a0
	bsr	F_4897a
	move.w	d4,d0
	bra.s	.f
.n:	moveq	#-1,d0
.f:	move.l	(sp)+,d4
	rts

; d0.w = s -> d0 = 1 if s is still close enough to the player (0x48ea0 ; radius 0x48e80 off screen).
F_48ea0:
	OV	O_POS,d0,a1,d1
	add.w	d0,d0
	move.w	#$10cc,d1
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d0.w)
	bne.s	.r
	move.l	a1,-(sp)
	move.w	A_SPEED(a5),d2	; (0x48e80)
	lea	.borne(pc),a0
	bsr	F_46435
	move.w	d0,d1
	move.l	(sp)+,a1
.r:	move.w	d1,d0
	lea	O_POS(a5),a0
	bra	a_in
.borne:	dc.w	0,$14,$10cc,$c1c

; d0.w = s : mine, heading at the future position of the player, accelerates (0x48f3e).
F_48f3e:
	ENTER_L 12
	move.w	d0,d4
	lea	O_SPEED(a5),a0
	lea	-12(a6),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$1400,d0
	bsr	v_times
	lea	O_POS(a5),a0
	lea	-12(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	p_orient
	OV	O_SPEED,d4,a0,d0
	OV	O_FRONT,d4,a1,d0
	move.l	#$1400,d0
	bsr	v_add_times
	LEAVE_L

; d0.w = s, d1.w = place k (0x48fcb) : once every 20 frames (C752), given back if it is too
; far ; mine on screen big enough (B862 > 1500) and slow : heading at the player.
F_48fcb:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	$c752(a5),d0
	ext.l	d0
	divs	#$14,d0
	swap	d0
	cmp.w	d1,d0
	bne.s	.f
	move.w	d4,d0
	bsr	F_48ea0
	tst.w	d0
	bne.s	.m
	move.w	d4,d0
	bsr	F_4879a
	bra.s	.f
.m:	move.w	d4,d5
	add.w	d5,d5
	cmp.w	#$21,O_CLASS(a5,d5.w)
	bne.s	.f
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d5.w)
	beq.s	.f
	cmp.w	#$5dc,O_B862(a5,d5.w)
	bls.s	.f
	move.w	d4,d0
	bsr	F_2d1ed
	cmp.w	#$14,d0
	bge.s	.f
	move.w	d4,d0
	bsr	F_48f3e
.f:	movem.l	(sp)+,d4-d5
	rts

; the field of the attract demo's credits (660E ; 0x49033) : the player at the camera's place, with its
; axes, the speed 100 forwards ; the area's centre at the camera (the field follows it).
F_49033:
	move.w	#$64,A_SPEED(a5)
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	lea	O_POS(a5),a1
	bsr	v_copy
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a0
	lea	O_RIGHT(a5),a1
	bsr	v_copy
	lea	O_TOP+12*CAMERA_OBJECT(a5),a0
	lea	O_TOP(a5),a1
	bsr	v_copy
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	lea	O_FRONT(a5),a1
	bsr	v_copy
	lea	O_FRONT(a5),a0
	lea	O_SPEED(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$64<<8,d0
	bsr	v_times
	moveq	#0,d0
	move.w	A_ZONE(a5),d0
	lea	2(a5,d0.l),a1
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	bra	v_copy

; each scenery frame inside an area (0x490b7) : places of the field followed (0x48fcb) ; a free
; place : new object, all the more often as the player goes fast.
F_490b7:
	movem.l	d4-d5,-(sp)
	moveq	#-1,d5
	tst.w	$660e(a5)
	beq.s	.v
	bsr	F_49033			; (the attract demo's credits)
	bra.s	.v2
.v:	moveq	#0,d0
	bsr	F_2d1ed
	move.w	d0,A_SPEED(a5)
.v2:
	moveq	#0,d4
.p:	move.b	A_PLACES(a5,d4.w),d0
	ext.w	d0
	cmp.w	#-1,d0
	bne.s	.o
	move.w	d4,d5
	bra.s	.n
.o:	move.w	d4,d1
	bsr	F_48fcb
.n:	addq.w	#1,d4
	cmp.w	#20,d4
	blt.s	.p
	cmp.w	#-1,d5
	beq.s	.f
	move.w	#$d7,d0
	bsr	m_random
	move.w	A_SPEED(a5),d1
	add.w	#$1e,d1
	cmp.w	d1,d0
	bge.s	.f
	bsr	F_48ed8
	move.b	d0,A_PLACES(a5,d5.w)
.f:	movem.l	(sp)+,d4-d5
	rts

; d0.w = k : entering area k (0x49123) : first three objects (places 1 to 3).
F_49123:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_487be
	mulu	#$14,d4
	add.w	#A_ZONES,d4
	move.w	d4,A_ZONE(a5)
	moveq	#1,d4
.l:	bsr	F_48ed8
	move.b	d0,A_PLACES(a5,d4.w)
	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.l
	move.l	(sp)+,d4
	rts

; every 16 steps (0x49196) : entering an area (0x49123), or leaving the area (0x487be).
F_49196:
	move.l	d4,-(sp)
	tst.w	$660e(a5)
	bne.s	.f
	move.w	A_ZONE(a5),d0
	bne.s	.s
	moveq	#0,d4
.z:	cmp.w	A_NZONES(a5),d4
	bge.s	.f
	move.w	d4,d0
	mulu	#$14,d0
	lea	A_ZONES(a5,d0.l),a0
	lea	O_POS(a5),a1
	bsr	F_48c7b
	tst.w	d0
	beq.s	.zn
	move.w	d4,d0
	bsr	F_49123
	bra.s	.f
.zn:	addq.w	#1,d4
	bra.s	.z
.s:	lea	(a5,d0.l),a0
	lea	O_POS(a5),a1
	bsr	F_48c7b
	tst.w	d0
	bne.s	.f
	bsr	F_487be
.f:	move.l	(sp)+,d4
	rts

; d0.w = s : inside an area, the dust (type 4) fades out (0x48f22).
F_48f22:
	add.w	d0,d0
	cmp.w	#4,O_TYPE(a5,d0.w)
	bne.s	.f
	clr.w	O_TYPE(a5,d0.w)
.f:	rts

; d0.w = j, a0 = direction : fragment (class 0x28) of asteroid j, shot by j (0x4868f) : at the edge of
; j in the direction (half radius), heading turned at random (yaw then pitch, +-20), speed of j +
; 0 to 5.
F_4868f:
	ENTER_L 12
	move.w	d0,d4
	lea	-12(a6),a1
	bsr	v_copy
	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d0
	beq	.f
	move.w	d5,d0
	moveq	#$28,d1
	move.w	d4,d2
	bsr	F_2cacc
	OWS	O_BB8E,d5,#$28,d0
	move.b	d4,O_SHOOTER(a5,d5.w)
	lea	-12(a6),a0		; v = direction of length radius(j) / 2 (0x283ee)
	move.w	d4,d0
	add.w	d0,d0
	move.w	O_RADIUS(a5,d0.w),d6
	asr.w	#1,d6
	bsr	a_length
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	bsr	v_copy
	lea	-12(a6),a0
	bsr	v_plus
	lea	-12(a6),a0
	OV	O_FRONT,d5,a1,d0
	bsr	v_copy
	move.w	d5,d0
	bsr	o_reorthonormalise
	moveq	#$14,d0
	bsr	F_44de3
	move.w	d0,d1
	move.w	d5,d0
	moveq	#1,d2			; yaw
	bsr	p_rotate_object
	moveq	#$14,d0
	bsr	F_44de3
	move.w	d0,d1
	move.w	d5,d0
	moveq	#0,d2			; pitch
	bsr	p_rotate_object
	OV	O_FRONT,d5,a0,d0
	OV	O_SPEED,d5,a1,d0
	bsr	v_copy
	move.w	d4,d0
	bsr	F_2d1ed
	move.w	d0,d6
	moveq	#5,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	d0,d6
	OV	O_SPEED,d5,a0,d0
	bsr	a_length
.f:	LEAVE_L

; a0 = vector, d6.w = n : brought to length n (0x283ee : normalised, then x n). Keeps a0.
a_length:
	movem.l	d1-d7/a0,-(sp)
	bsr	flight_normalise
	movem.l	(sp)+,d1-d7/a0
	move.w	d6,d0
	ext.l	d0
	lsl.l	#8,d0
	bra	v_times

; d0.w = j, d1.w = n : asteroid j hit (0x2b816) : one chance in n, it breaks into 2 or 3 fragments
; (speed of j) and explodes ; else one chance in 8, one fragment (along the impact C6B2).
F_2b816:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d0
	subq.w	#1,d0
	bsr	m_random
	tst.w	d0
	bne.s	.u
	moveq	#1,d0
	bsr	m_random
	addq.w	#2,d0
	move.w	d0,d5
	bra.s	.t
.e:	move.w	d4,d0
	OV	O_SPEED,d4,a0,d1
	bsr	F_4868f
.t:	dbra	d5,.e
	moveq	#-1,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra.s	.f
.u:	moveq	#7,d0
	bsr	m_random
	tst.w	d0
	bne.s	.f
	move.w	d4,d0
	lea	$c6b2(a5),a0
	bsr	F_4868f
.f:	movem.l	(sp)+,d4-d5
	rts

	section	bss
a_tmp:		ds.l	3
a_point:	ds.l	3		; place of a new object (0x48cb9)
	section	text
