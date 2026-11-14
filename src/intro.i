; intro.i - the introduction (0x492c0, the conductor ; model : tools-py/wc/intro.py, checked against
; the original image by image : check_intro.py) : the orchestra in front of the Earth (TITLE.VGA
; blocks 6 to 17), the musicians' letters, the conductor's gestures, the zoom, the OriginFX logo coming
; from afar, the fireworks around it. The path of the original with a sound card : the music's
; position (7730) sets the durations : with a player (VOL.PRG, 772C = 1 : sound.i), the music's ; else
; the clock of the images (one VBL per image or per turn of a wait) and the ticks measured on the bench
; (in_ticks). The sound : call_snd. The scene is the
; screen from line 24 (db_542b). Images shown : hook_image ; a key : hook_key (Esc : in_esc) ;
; the fade at the start (0xf1e8) : hook_fadein ; at the end (0xee9b) : hook_fade.
; To include after death.i, debriefing.i and trainsim.i.

IN_BACK		equ	$9E66		; far pointers : TITLE.VGA blocks 6 to 17 (9E92 : fireworks)
IN_LOGO		equ	$9E96		; TITLE.VGA block 3 : the logo's top
IN_MUSIC	equ	$9E9A		; MUSIC.MID block 0x13
IN_BOX		equ	$FC12		; SUPERTM's box (x0, y0, x1, y1)

	section	text

; F_492c0 : the introduction -> d0.l = 0
F_492c0:
	ENTER
	sf	in_esc
	clr.l	in_vbl
	clr.w	$7730(a5)
	handle	#7,#$13,d0
	move.l	d0,IN_MUSIC(a5)
	moveq	#0,d4			; TITLE.VGA blocks 6 to 17 (7 to 9 skipped if 2E14 = 3)
.b:	cmp.w	#3,$2E14(a5)
	bne.s	.b1
	cmp.w	#7,d4
	blt.s	.b1
	cmp.w	#9,d4
	ble.s	.b2
.b1:	move.w	d4,d1
	addq.w	#6,d1
	handle	#9,d1,d0
	move.w	d4,d1
	lsl.w	#2,d1
	move.l	d0,IN_BACK(a5,d1.w)
.b2:	addq.w	#1,d4
	cmp.w	#$C,d4
	blt.s	.b
	move.l	IN_BACK+4*11(a5),$9B1A(a5)
	handle	#9,#3,d0
	move.l	d0,IN_LOGO(a5)
	bsr	db_542b
	ifd	PAULA
	cmp.w	#3,$772c(a5)		; Paula : defer (the MOD plays at once ;
	bne.s	.snd			;  MIDI has the MT-32's latency)
	move.l	IN_MUSIC(a5),in_pa_music
	bra.s	.snd_ok
.snd:
	endc
	move.l	#$c8aa,d0		; the music started
	move.l	IN_MUSIC(a5),d1
	bsr	call_snd
	ifd	PAULA
.snd_ok:
	endc
	bsr	in_494af
	tst.b	in_esc
	bne.s	.e
	bsr	in_4950a
	tst.b	in_esc
	bne.s	.e
	bsr	in_496a2
	tst.b	in_esc
	bne.s	.e
	bsr	in_49a4d
	tst.b	in_esc
	bne.s	.e
	bsr	in_49bb0
	move.w	d0,d7			; (the logo's y)
	tst.b	in_esc
	bne.s	.e
	moveq	#3,d0			; (the music's position 3 awaited)
	bsr	in_wait
	tst.b	in_esc
	bne.s	.e
	move.w	d7,d0
	bsr	in_49d62
.e:	sf	in_esc
	move.l	#$c2ee,d0		; the music stopped
	moveq	#0,d1
	bsr	call_snd
	move.l	hook_fade,d1		; (0xee9b : fade to 2E16 ; display only)
	beq.s	.fd
	move.l	d1,a0
	moveq	#0,d0
	move.b	$2e16(a5),d0
	jsr	(a0)
.fd:	move.w	#$A83C,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	tst.l	hook_fade		; (0xcc00 : palette restored)
	beq.s	.r
	bsr	fade_restore
.r:	clr.w	$9ed6(a5)		; (0x5490 : scene released, clipping of the whole screen)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	moveq	#0,d0
	LEAVE

; --- the clock, the keys, the images -------------------------------------------------------------
; a VBL more : the music's position (7730) from the ticks of 60 Hz (VBLs x 6 / 5) ; hook_clock (VOL.PRG) :
; the VBLs since the start, the real ones (an image may take more than one VBL)
in_clock:
	movem.l	d0-d1/a0,-(sp)
	addq.l	#1,in_vbl
; Paula : the same VBL-based timing as no-sound (the MIDI driver has its own
; position markers in the data ; here hook_clock gives the elapsed VBLs, and
; the thresholds in_ticks match the intended visual pacing)
	move.l	hook_clock,d0
	beq.s	.v
	move.l	d0,a0
	jsr	(a0)
	move.l	d0,in_vbl
.v:	move.l	in_vbl,d0
	mulu.l	#6,d0
	divu.l	#5,d0
	lea	in_ticks(pc),a0
.cmp:	moveq	#0,d1
.l:	cmp.w	(a0)+,d0
	blo.s	.f
	addq.w	#1,d1
	cmp.w	#5,d1
	blt.s	.l
.f:	ifd	PAULA
	cmp.w	#3,$772c(a5)
	beq.s	.set
	endc
	tst.w	$772c(a5)		; (a MIDI player : 7730 is the music's)
	bne.s	.p
.set:	move.w	d1,$7730(a5)
	ifd	PAULA
	tst.w	pa_gate
	beq.s	.p
	cmp.w	#2,d1
	blo.s	.p
	move.w	#2,pa_gate
	move.w	#-1,pa_gate_order
	endc
.p:	movem.l	(sp)+,d0-d1/a0
	rts
in_ticks:	dc.w	339,608,1051,1277,1420

; the image shown (0x54f8), then a VBL
in_show:
	movem.l	d0-d7/a0-a4,-(sp)
	bsr	m_image_cine
	movem.l	(sp)+,d0-d7/a0-a4
	bra	in_clock

; a key (0x7944 : hook_key -> d0 <> 0) : Esc ; -> Z = 0 if Esc
in_key:
	movem.l	d0-d7/a0-a4,-(sp)
	move.l	hook_key,d0
	beq.s	.f
	move.l	d0,a0
	jsr	(a0)
	tst.w	d0
	beq.s	.f
	st	in_esc
.f:	movem.l	(sp)+,d0-d7/a0-a4
	tst.b	in_esc
	rts

; d0.w = n : the music's position n awaited (a VBL per turn)
in_wait:
	move.l	d4,-(sp)
	move.w	d0,d4
.l:	bsr	in_key
	bne.s	.f
	cmp.w	$7730(a5),d4
	ble.s	.f
	move.l	hook_tick,d0		; (VOL.PRG : a VBL)
	beq.s	.c
	move.l	d0,a0
	jsr	(a0)
.c:	bsr	in_clock
	bra.s	.l
.f:	move.l	(sp)+,d4
	rts

; B0 counted down : -> Z = 0 if an image is due (B0 = B2 then)
in_due:
	subq.w	#1,$B0(a5)
	cmp.w	#1,$B0(a5)
	bge.s	.n
	move.w	$B2(a5),$B0(a5)
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; d0.w = k : d2.l = TITLE.VGA block 6 + k
in_block:
	move.w	d0,d2
	lsl.w	#2,d2
	move.l	IN_BACK(a5,d2.w),d2
	rts

; d0.w = musician k, d1.w = j -> d3.w = image of its letter j
in_letter:
	movem.l	d0/a0,-(sp)
	add.w	d0,d0
	moveq	#0,d3
	move.w	$39C9(a5,d0.w),d3
	add.w	d1,d3
	lea	(a5,d3.l),a0
	move.b	(a0),d3
	ext.w	d3
	sub.w	#$61,d3
	movem.l	(sp)+,d0/a0
	rts

; d0.w = k -> a0 = its place (x, y, dx, dy)
in_place:
	move.w	d0,a0
	add.w	a0,a0
	add.w	a0,a0
	add.w	a0,a0
	add.l	a5,a0
	lea	$39DD(a0),a0
	rts

; image d3.w of block d2.l scaled d4.w at (d0.w, d1.w) in the scene (0x7a8a)
in_su:
	move.w	#$9ed6,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d4,p_scl
	clr.w	p_flags
	bra	su_draw

; 0x49475 : d0.w = y : the stage (block 6, image 0 at (0, 0)), the logo's top at (0xA0, y)
in_49475:
	movem.l	d2-d4,-(sp)
	move.w	d0,d4
	moveq	#0,d0
	moveq	#0,d1
	move.l	IN_BACK(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	#$A0,d0
	move.w	d4,d1
	move.l	IN_LOGO(a5),d2
	moveq	#0,d3
	bsr	db_image
	movem.l	(sp)+,d2-d4
	rts

; d0.w = n musicians, d1.w = j : at their letter j
in_musicians:
	movem.l	d2-d6/a0,-(sp)
	move.w	d0,d5
	move.w	d1,d6
	moveq	#0,d4
.l:	cmp.w	d5,d4
	bge.s	.f
	move.w	d4,d0
	move.w	d6,d1
	bsr	in_letter
	move.w	d4,d0
	addq.w	#1,d0
	bsr	in_block
	move.w	d4,d0
	bsr	in_place
	move.w	(a0),d0
	move.w	2(a0),d1
	bsr	db_image
	addq.w	#1,d4
	bra.s	.l
.f:	movem.l	(sp)+,d2-d6/a0
	rts

; --- the scenes --------------------------------------------------------------------------------------
; 0x494af : the stage, the 10 musicians (image 0), faded in (0xf1e8 : hook_fadein)
in_494af:
	ENTER
	moveq	#$18,d0
	bsr	in_49475
	moveq	#0,d4
.l:	move.w	d4,d0
	addq.w	#1,d0
	bsr	in_block
	moveq	#0,d3
	move.w	d4,d0
	bsr	in_place
	move.w	(a0),d0
	move.w	2(a0),d1
	bsr	db_image
	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.l
	move.l	hook_fadein,d0
	beq.s	.f
	move.l	d0,a0
	jsr	(a0)
.f:	LEAVE

; 0x4950a : the musicians play their letters forwards (start to 31), then backwards down to a random
; start (9 to 22), ... until the music's position 1
in_4950a:
	ENTER
	move.w	#1,$B0(a5)
	moveq	#0,d5			; start
.a:	move.w	d5,d6			; di
.fw:	cmp.w	#$20,d6
	bge.s	.r
	bsr	.img
	bne.s	.x
	addq.w	#1,d6
	bra.s	.fw
.r:	move.w	#$D,d0			; (a new start : 0xae23(13, 0) + 9)
	moveq	#0,d1
	bsr	F_ae23
	add.w	#9,d0
	move.w	d0,d5
	moveq	#$1F,d6
.bw:	cmp.w	d5,d6
	blt.s	.a
	bsr	.img
	bne.s	.x
	subq.w	#1,d6
	bra.s	.bw
.x:	LEAVE
.img:	bsr	in_due			; (-> Z = 0 : the end)
	beq.s	.k
	moveq	#$18,d0
	bsr	in_49475
	moveq	#10,d0
	move.w	d6,d1
	bsr	in_musicians
	bsr	in_show
.k:	bsr	in_key
	bne.s	.e
	cmp.w	#1,$7730(a5)
	bge.s	.e
	moveq	#0,d0
	rts
.e:	moveq	#1,d0
	rts

; 0x496a2 : the conductor's 20 gestures ('p', 'q' : notes of the music, B0 = 1), the musicians at
; their last letter ; then all at rest, shown once the music reaches 2
in_496a2:
	ENTER
	move.w	#1,$B0(a5)
	moveq	#0,d4
.l:	move.b	$39B2(a5,d4.w),d5
	moveq	#$60,d3
	cmp.b	#$70,d5
	beq.s	.n
	moveq	#0,d3
	cmp.b	#$71,d5
	bne.s	.d
.n:	moveq	#$a,d1			; the note ('p' : on, 'q' : off ; Roland : channel 10, note 0x25 ;
	moveq	#$25,d2			;  AdLib : channel 18, note 0x30)
	cmp.w	#1,$772c(a5)
	beq.s	.nc
	moveq	#$12,d1
	moveq	#$30,d2
	cmp.w	#2,$772c(a5)
	beq.s	.nc
	cmp.w	#3,$772c(a5)
	bne.s	.n1
.nc:	move.l	#$8a88,d0
	bsr	call_snd
.n1:	move.w	#1,$B0(a5)
.d:	bsr	in_due
	beq.s	.k
	moveq	#$18,d0
	bsr	in_49475
	moveq	#9,d0
	moveq	#$1F,d1
	bsr	in_musicians
	move.b	d5,d3
	bsr.s	.cond
	bsr	in_show
.k:	bsr	in_key
	bne.s	.f
	addq.w	#1,d4
	cmp.w	#$14,d4
	blt.s	.l
	moveq	#$18,d0
	bsr	in_49475
	moveq	#9,d0
	moveq	#$1F,d1
	bsr	in_musicians
	move.b	$39C6(a5),d3
	bsr.s	.cond
	moveq	#2,d0
	bsr	in_wait
	bsr	in_show
.f:	LEAVE
.cond:	ext.w	d3			; the conductor : letter d3.b
	sub.w	#$61,d3
	moveq	#10,d0
	bsr	in_block
	moveq	#9,d0
	bsr	in_place
	move.w	(a0),d0
	move.w	2(a0),d1
	bra	db_image

; 0x49a4d : the zoom : di from 1 (di += di / 4 + 1, below 0x78) : (x + dx di, y + dy di), scale
; 0x100 + 4 di dy, the last letter ; the conductor : letter 39C7
in_49a4d:
	ENTER
	move.w	#1,$B0(a5)
	moveq	#1,d6			; di
.l:	cmp.w	#$78,d6
	bge	.f
	bsr	in_due
	beq.s	.k
	moveq	#$18,d0
	bsr	in_49475
	moveq	#0,d5
.m:	move.w	d5,d0
	moveq	#$1F,d1
	bsr	in_letter
	move.w	d5,d0
	addq.w	#1,d0
	bsr	in_block
	move.w	d5,d0
	bsr.s	.pos
	bsr	in_su
	addq.w	#1,d5
	cmp.w	#9,d5
	blt.s	.m
	move.b	$39C7(a5),d3
	ext.w	d3
	sub.w	#$61,d3
	moveq	#10,d0
	bsr	in_block
	moveq	#9,d0
	bsr.s	.pos
	bsr	in_su
	bsr	in_show
.k:	bsr	in_key
	bne.s	.f
	move.w	d6,d0			; di += di / 4 + 1
	ext.l	d0
	divs	#4,d0
	add.w	d0,d6
	addq.w	#1,d6
	bra	.l
.f:	LEAVE
.pos:	bsr	in_place		; d0.w = k -> d0, d1 = place at di, d4 = scale
	move.w	4(a0),d0
	muls	d6,d0
	add.w	(a0),d0
	move.w	6(a0),d1
	muls	d6,d1
	add.w	2(a0),d1
	move.w	d6,d4
	lsl.w	#2,d4
	muls	6(a0),d4
	add.w	#$100,d4
	rts

; 0x499b3 : d0.w = y, d1.w = scale : the OriginFX logo : its middle (block 6, image 2) at (0xA2, y),
; image 1 at the left of the middle's box, image 3 at its right
in_499b3:
	movem.l	d2-d6,-(sp)
	move.w	d0,d5
	move.w	d1,d6
	move.w	#$A2,d0
	move.w	d5,d1
	moveq	#2,d3
	bsr	in_box
	move.w	IN_BOX(a5),d0		; (x0)
	move.w	d5,d1
	move.l	IN_BACK(a5),d2
	moveq	#1,d3
	move.w	d6,d4
	bsr	in_su
	move.w	#$A2,d0
	move.w	d5,d1
	move.l	IN_BACK(a5),d2
	moveq	#2,d3
	move.w	d6,d4
	bsr	in_su
	move.w	IN_BOX+4(a5),d0		; (x1)
	move.w	d5,d1
	move.l	IN_BACK(a5),d2
	moveq	#3,d3
	move.w	d6,d4
	bsr	in_su
	movem.l	(sp)+,d2-d6
	rts

; d0.w = x, d1.w = y, d3.w = image of block 6, d6.w = scale : SUPERTM's box (0x7a92) in IN_BOX (kept
; when nothing)
in_box:
	move.w	#$9ed6,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	IN_BACK(a5),p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d6,p_scl
	clr.w	p_flags
	bsr	su_box
	tst.w	d0
	beq.s	.f
	lea	scl_raw,a0
	lea	IN_BOX(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
.f:	rts

; 0x49bb0 : the logo coming from afar -> d0.w = its y
in_49bb0:
	ENTER_L	8
	clr.w	-2(a6)			; (latched : the top drawn first)
	moveq	#$3B,d5			; si : the logo's y
	move.w	#1,$B0(a5)
	move.w	#$1388,d7		; di
	clr.w	-4(a6)			; c8
	clr.w	-6(a6)			; c10
	clr.w	-8(a6)			; ytop
	moveq	#0,d6			; scale
.l:	cmp.w	#$3E8,d7
	blt	.e
	moveq	#0,d4			; changed
	tst.w	-4(a6)
	bne.s	.c
	moveq	#1,d4
	move.l	#$1D4C0,d0
	divs.w	d7,d0
	move.w	d0,-8(a6)
	move.w	#$C8,-4(a6)
.c:	tst.w	-6(a6)
	bne.s	.d
	moveq	#1,d4
	move.l	#$3E800,d0
	divs.w	d7,d0
	move.w	d0,d6
	addq.w	#2,d5
	cmp.w	#$BB8,d7
	ble.s	.c1
	subq.w	#4,d5
.c1:	move.w	#$64,-6(a6)
.d:	tst.w	d4
	beq	.k
	bsr	in_due
	beq	.k
	moveq	#0,d0
	moveq	#0,d1
	move.l	IN_BACK(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	#$A2,d0
	move.w	d5,d1
	moveq	#2,d3
	bsr	in_box
	move.w	IN_BOX+6(a5),d0
	cmp.w	-8(a6),d0
	bge.s	.t
	move.w	#1,-2(a6)
.t:	tst.w	-2(a6)
	bne.s	.t2
	move.w	d5,d0
	move.w	d6,d1
	bsr	in_499b3
	bsr.s	.top
	bra.s	.t3
.t2:	bsr.s	.top
	move.w	d5,d0
	move.w	d6,d1
	bsr	in_499b3
.t3:	bsr	in_show
.k:	bsr	in_key
	bne.s	.x
	subq.w	#1,d7
	subq.w	#1,-4(a6)
	subq.w	#1,-6(a6)
	bra	.l
.e:	moveq	#0,d0
	moveq	#0,d1
	move.l	IN_BACK(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	d5,d0
	move.w	d6,d1
	bsr	in_499b3
	bsr	in_show
.x:	move.w	d5,d0
	LEAVE_L
.top:	move.w	#$A0,d0			; the logo's top at (0xA0, ytop)
	move.w	-8(a6),d1
	move.l	IN_LOGO(a5),d2
	moveq	#0,d3
	bra	db_image

; d0.w = k : spark k : frame 0, x, y, colour at random
in_spark:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	mulu	#12,d4
	lea	TS_SPARKS(a5),a2
	add.l	d4,a2
	clr.w	(a2)
	move.w	#$13F,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,2(a2)
	moveq	#$7F,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,4(a2)
	moveq	#2,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,6(a2)
	movem.l	(sp)+,d4/a2
	rts

; d0.w = y : the stage, the fireworks (d1.w : sparks), the logo, shown -> d0.w = free sparks
in_fw_image:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	moveq	#0,d0
	moveq	#0,d1
	move.l	IN_BACK(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	#$9ed6,d0
	move.w	d5,d1
	bsr	ts_3ae00
	move.w	d0,d5
	move.w	d4,d0
	move.w	#$100,d1
	bsr	in_499b3
	bsr	in_show
	move.w	d5,d0
	movem.l	(sp)+,d4-d5
	rts

; 0x49d62 : d0.w = y : the fireworks around the logo : a spark born at each image (5 at most ; the
; music : ae23(0 or 5, 0) = 0) ; after the music's position 5 and the 5 sparks free : 29 sparks at
; once, one more at the 4th image, until the 30 are free
in_49d62:
	ENTER
	move.w	d0,d6			; y
	move.l	#$b76f,d0		; the sound effects stopped
	bsr	call_snd
	bsr	ts_3ade0
	moveq	#0,d7			; di
.l:	tst.w	d7
	bne.s	.d
	moveq	#5,d0
	cmp.w	#4,$7730(a5)
	blt.s	.r
	moveq	#0,d0
.r:	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	bne.s	.d
	moveq	#0,d4			; a free spark among 0-4
.s:	move.w	d4,d0
	mulu	#12,d0
	cmp.w	#-1,TS_SPARKS(a5,d0.l)
	bne.s	.s1
	move.w	d4,d0
	bsr	in_spark
	bra.s	.d
.s1:	addq.w	#1,d4
	cmp.w	#5,d4
	blt.s	.s
.d:	move.w	d6,d0
	moveq	#5,d1
	bsr	in_fw_image
	cmp.w	#1,d7
	bne.s	.m
	cmp.w	#5,d0
	beq.s	.p2
.m:	cmp.w	#5,$7730(a5)
	blt.s	.k
	moveq	#1,d7
.k:	bsr	in_key
	bne.s	.f
	bra.s	.l
.p2:	moveq	#0,d4			; 29 sparks
.q:	move.w	d4,d0
	bsr	in_spark
	addq.w	#1,d4
	cmp.w	#$1D,d4
	blt.s	.q
	moveq	#0,d5			; image
.w:	addq.w	#1,d5
	cmp.w	#4,d5
	bne.s	.w1
	moveq	#$1D,d0
	bsr	in_spark
.w1:	move.w	d6,d0
	moveq	#$1E,d1
	bsr	in_fw_image
	move.w	d0,d4
	bsr	in_key
	bne.s	.f
	cmp.w	#$1E,d4
	bne.s	.w
.f:	moveq	#0,d0
	LEAVE

	section	bss
in_vbl:		ds.l	1		; VBLs since the start (the music's clock)
in_esc:		ds.b	1		; Esc (the original : es:[0x23])
	even
hook_key:	ds.l	1		; a key (VOL.PRG) -> d0.w <> 0
hook_fadein:	ds.l	1		; fade in of the screen (0xf1e8 ; VOL.PRG)
hook_clock:	ds.l	1		; VBLs since the start (VOL.PRG) -> d0.l
hook_tick:	ds.l	1		; a VBL waited (VOL.PRG)
	ifd	PAULA
in_pa_music:	ds.l	1		; deferred music start (Paula : ip_fadein)
	endc
	section	text
