; scramble.i - the take-off of a campaign mission, between the briefing and the launch (0x40514 : after the
; briefing 0x35c61, 0x3906a, then the class C242 of the player's record, then 0x397f8 ; overlay 0x38ea0).
; 0x3906a : the pilots run to the hangar (SCRAMBLE.VGA block 0 : panels of the corridor scrolling by 12, two
; running pilots and their heads (table 2010, variant 9AD2), music 0x1B, a sound). 0x397f8 : the fighter in
; the hangar (0x394d3 of debriefing.i : hangar, sprites 0, 2, 3, 4, the fighter of class C242, its canopy, the
; pilot (block 2, image 9AE4), support 9B10) : it rolls out (10 + 27 images), its canopy closes, it leaves
; (23 images), sounds ; then 60 ticks. Esc (cine_esc, the original's flag 0268:0023) ends each part.
; Images through 0x54f8 and the hook of the cinematics (one every two ticks). With DISPLAY (debriefing.i,
; landing.i).

	section	text

; (logic) the take-off -> d0 = 0.
F_scramble:
	sf	disp_skip		; (images of the cinematic all drawn)
	move.w	#5,cine_pace60		; (an image every 5 ticks of 60 Hz : the original's rate, measured
	bsr	F_3906a			;  in the bench : 132 images in 610 ticks)
	move.w	$9560(a5),d0		; class of the player's record (6E80 + 0x2A [9560])
	mulu.w	#$2a,d0
	move.w	$6e80(a5,d0.l),$c242(a5)
	bsr	F_397f8
	clr.w	cine_pace60
	moveq	#0,d0
	rts

; d0.w = x, d1.w = y, d3.w = image of SCRAMBLE.VGA block 0 (9AC8) : drawn in the scene ([7A4A]).
sc_img:
	move.l	$9ac8(a5),d2
	bra	db_image

; d1.w = line of the feet, d3.w = image of 9AC8 -> d1.w = its y (the line - its bottom, 0xd565(3)), also at 9AD0
sc_feet:
	movem.l	d2-d5,-(sp)
	move.l	$9ac8(a5),p_img
	move.w	d3,p_idx
	move.w	d1,-(sp)
	bsr	image_extents
	move.w	(sp)+,d1
	sub.w	d5,d1
	move.w	d1,$9ad0(a5)
	movem.l	(sp)+,d2-d5
	rts

; d0.l = handle of a sound, d1.w = its id : released (0x8494).
sc_release:
	movem.l	d0-d3,-(sp)
	move.l	d1,d3
	and.l	#$ffff,d3
	moveq	#0,d1
	move.w	d0,d1
	swap	d0
	moveq	#0,d2
	move.w	d0,d2
	move.l	#$8494,d0
	bsr	call_snd
	movem.l	(sp)+,d0-d3
	rts

; the image shown (0x54f8 and the hook of the cinematics)
sc_show:
	move.l	#$54f8,d0
	bsr	call_display
	bra	m_image_cine

; 0x5490 : the scene released, the whole screen's clip
sc_5490:
	clr.w	$9ed6(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	rts

; 0x38ea0 : d0.w = n images (one every B2 steps, 0x394d3's way) : the 4 panels of the corridor (images 0, 1,
; 0, 1 at 201C + 320 k), the pilots (images 200E, 200F : 7 to 19) on their feet (lines 0x7F, 0x89) at 2018,
; 201A and their heads ([2010 + 2 v], [2011 + 2 v], v = 9AD2) ; the corridor -12, the pilots +2, +3 per step.
F_38ea0:
	ENTER
	move.w	d0,d7
	move.w	#1,$b0(a5)
	moveq	#0,d6
	bra	.t
.l:	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.mv
	move.w	$b2(a5),$b0(a5)
	moveq	#0,d4			; the panels
.p:	move.w	d4,d0
	mulu.w	#320,d0
	add.w	$201c(a5),d0
	moveq	#0,d1
	move.w	d4,d3
	and.w	#1,d3
	bsr	sc_img
	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.p
	move.b	$200e(a5),d3		; first pilot, then his head
	ext.w	d3
	move.w	#$7f,d1
	bsr	sc_feet
	move.w	$2018(a5),d0
	bsr	sc_img
	moveq	#0,d0
	move.b	$9ad2(a5),d0
	add.w	d0,d0
	move.b	$2010(a5,d0.w),d3
	ext.w	d3
	move.w	$2018(a5),d0
	move.w	$9ad0(a5),d1
	bsr	sc_img
	move.b	$200f(a5),d3		; second pilot, then his head
	ext.w	d3
	move.w	#$89,d1
	bsr	sc_feet
	move.w	$201a(a5),d0
	bsr	sc_img
	moveq	#0,d0
	move.b	$9ad2(a5),d0
	add.w	d0,d0
	move.b	$2011(a5,d0.w),d3
	ext.w	d3
	move.w	$201a(a5),d0
	move.w	$9ad0(a5),d1
	bsr	sc_img
	bsr	sc_show
	addq.b	#1,$200e(a5)		; the steps of the run : 7 to 0x13
	cmp.b	#$13,$200e(a5)
	ble.s	.a2
	move.b	#7,$200e(a5)
.a2:	addq.b	#1,$200f(a5)
	cmp.b	#$13,$200f(a5)
	ble.s	.mv
	move.b	#7,$200f(a5)
.mv:	sub.w	#$c,$201c(a5)
	addq.w	#2,$2018(a5)
	addq.w	#3,$201a(a5)
	bsr	cine_esc
	bne.s	.f
	addq.w	#1,d6
.t:	cmp.w	d7,d6
	blt	.l
.f:	LEAVE

; 0x3906a : the pilots run to the hangar : 24 images of the corridor (0x38ea0), 24 at the door (panels of
; image 2, the pilots 0x15-0x1A at y -14), 24 of the corridor again.
F_3906a:
	ENTER
	move.l	#$3f764,d0		; (music loaded : no effect here)
	bsr	call_display
	SND	$7eeb,#$1b,#1,#-1	; the music, after the current piece
	bsr	db_542b
	move.b	#7,$200e(a5)
	move.b	#$a,$200f(a5)
	move.w	#$46,$2018(a5)
	move.w	#$aa,$201a(a5)
	clr.w	$201c(a5)
	handle	#1,#0,d0		; SCRAMBLE.VGA block 0
	move.l	d0,$9ac8(a5)
	bsr	F_ae06			; the heads : one of 4 variants
	addq.b	#3,d0
	and.b	#3,d0
	move.b	d0,$9ad2(a5)
	SFX	#$586,#0,#$40,#$40,#$a,#5
	move.l	d0,d7
	moveq	#$18,d0
	bsr	F_38ea0
	bsr	cine_esc
	bne	.end
	move.w	#$5a,$2018(a5)
	move.w	#$c8,$201a(a5)
	move.w	#-14,$9ad0(a5)
	move.b	#$15,$200e(a5)
	move.b	#$18,$200f(a5)
	move.w	#1,$b0(a5)
	clr.b	$9aac(a5)
.l:	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.mv
	move.w	$b2(a5),$b0(a5)
	moveq	#0,d4			; the panels (image 2)
.p:	move.w	d4,d0
	mulu.w	#320,d0
	add.w	$201c(a5),d0
	moveq	#0,d1
	moveq	#2,d3
	bsr	sc_img
	addq.w	#1,d4
	cmp.w	#3,d4
	blt.s	.p
	move.b	$200e(a5),d3
	ext.w	d3
	move.w	$2018(a5),d0
	move.w	$9ad0(a5),d1
	bsr	sc_img
	move.b	$200f(a5),d3
	ext.w	d3
	move.w	$201a(a5),d0
	move.w	$9ad0(a5),d1
	bsr	sc_img
	bsr	sc_show
	addq.b	#1,$200e(a5)		; 0x15 to 0x1A
	cmp.b	#$1a,$200e(a5)
	ble.s	.a2
	move.b	#$15,$200e(a5)
.a2:	addq.b	#1,$200f(a5)
	cmp.b	#$1a,$200f(a5)
	ble.s	.mv
	move.b	#$15,$200f(a5)
.mv:	sub.w	#$c,$201c(a5)
	addq.w	#2,$2018(a5)
	addq.w	#3,$201a(a5)
	bsr	cine_esc
	bne.s	.end
	addq.b	#1,$9aac(a5)
	cmp.b	#$18,$9aac(a5)
	blt	.l
	move.b	#7,$200e(a5)
	move.b	#$a,$200f(a5)
	moveq	#$18,d0
	bsr	F_38ea0
.end:	move.l	d7,d0			; the sound released, the block freed (0x10612 : nothing here)
	moveq	#$a,d1
	bsr	sc_release
	bsr	sc_5490
	LEAVE

; 0x397f8 : the fighter in the hangar (0x394d3), its start by the class (C242 : 0-3), then it rolls out.
F_397f8:
	ENTER
	clr.w	$9ae4(a5)
	clr.w	$9b10(a5)
	move.w	#-1000,$9aec(a5)
	clr.w	$9ade(a5)
	bsr	cine_esc
	bne	.mus
	bsr	db_542b
	move.b	$c242+1(a5),d0		; fighter : the cockpit's file (class + 0x11), block 8
	bsr	cockpit_file
	move.b	d0,$9d64(a5)
	ext.w	d0
	handle	d0,#8,d1
	move.l	d1,$9ad8(a5)
	handle	#1,#1,d1		; SCRAMBLE.VGA : hangar (1), pilot (2), support (3), sprites (4)
	move.l	d1,$9abc(a5)
	clr.b	$9adc(a5)
	handle	#1,#2,d1
	move.l	d1,$9ad4(a5)
	handle	#1,#3,d1
	move.l	d1,$9ac4(a5)
	handle	#1,#4,d5
	move.w	#$9ed6,$9aae(a5)
	move.w	#$40,$9ae6(a5)
	clr.w	$9ae8(a5)
	lea	.l0(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l2(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l3(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l4(pc),a0
	move.l	d5,d0
	bsr	F_39424
	SFX	#$59e,#0,#$60,#$40,#0,#9
	move.l	d0,d7
	move.w	$c242(a5),d0		; start by the class : fighter (9AB8, 9ABA), canopy (9ACC, 9ACE)
	cmp.w	#DRAL_CLASS,d0
	bne.s	.s0
	move.w	#-172,$9ab8(a5)		; (SM2, 0x399d9 : the Dralthi, its canopy fixed to it ; 9ACC : for the
	move.w	#$42,$9aba(a5)		;  sound's pan only, the original leaves the last fighter's)
	move.w	#-172+$140,$9acc(a5)
.s0:	cmp.w	#3,d0
	bhi.s	.s9
	lsl.w	#3,d0
	lea	.start(pc,d0.w),a0
	move.w	(a0)+,$9ab8(a5)
	move.w	(a0)+,$9aba(a5)
	move.w	$9ab8(a5),d0
	add.w	(a0)+,d0
	move.w	d0,$9acc(a5)
	move.w	$9aba(a5),d0
	add.w	(a0)+,d0
	move.w	d0,$9ace(a5)
	tst.w	$c242(a5)
	bne.s	.s9
	move.w	#$13c,$9aea(a5)		; (class 0 : angle of the canopy)
.s9:	move.w	#1,$b0(a5)		; 10 images : it rolls forward and up
	moveq	#0,d6
.r1:	bsr	F_394d3
	subq.w	#2,$9aba(a5)
	subq.w	#2,$9ace(a5)
	addq.w	#4,$9ab8(a5)
	addq.w	#4,$9acc(a5)
	subq.w	#1,$9ae6(a5)
	bsr	cine_esc
	bne	.out
	addq.w	#1,d6
	cmp.w	#$a,d6
	blt.s	.r1
	move.w	#1,$b0(a5)		; 27 images : forward, the pilot (9AE4), the support (9B10)
	moveq	#0,d6
.r2:	bsr	F_394d3
	addq.w	#4,$9ab8(a5)
	addq.w	#4,$9acc(a5)
	subq.w	#1,$9ae6(a5)
	addq.w	#1,$9ae4(a5)
	cmp.w	#$19,$9b10(a5)
	bge.s	.r2b
	addq.w	#1,$9b10(a5)
.r2b:	bsr	cine_esc
	bne	.out
	addq.w	#1,d6
	cmp.w	#$1b,d6
	blt.s	.r2
	move.l	d7,d0			; first sound released ; the second one, panned by the canopy
	moveq	#0,d1
	bsr	sc_release
	subq.w	#1,$9ae4(a5)
	move.w	$9acc(a5),d0		; ((9ACC << 7) on 16 bits) / 320
	lsl.w	#7,d0
	ext.l	d0
	divs.w	#320,d0
	ext.l	d0
	move.l	d0,sc_pan
	SFX	#$58e,#0,#$70,sc_pan,#1,#$a
	move.l	d0,d7
	move.w	#1,$b0(a5)		; 23 images : the canopy closes, the fighter leaves
	moveq	#0,d6
.r3:	cmp.w	#$16,d6
	bne.s	.r3a
	move.w	#1,$b0(a5)
.r3a:	bsr	F_394d3
	move.w	$c242(a5),d0
	cmp.w	#3,d0
	bhi.s	.r3s
	tst.w	d0
	bne.s	.r31
	addq.w	#2,$9aea(a5)		; class 0 : the canopy turns
	bra.s	.r3s
.r31:	cmp.w	#2,d0
	bne.s	.r33
	cmp.w	#$15,d6
	bne.s	.r33
	addq.w	#1,$9ace(a5)		; class 2, image 0x15 : the canopy down
	bra.s	.r3s
.r33:	subq.w	#2,$9acc(a5)		; classes 1-3 : the canopy slides
.r3s:	cmp.w	#$23,$9b10(a5)
	bge.s	.r3b
	addq.w	#1,$9b10(a5)
.r3b:	bsr	cine_esc
	bne.s	.r3e
	addq.w	#1,d6
	cmp.w	#$17,d6
	blt.s	.r3
.r3e:	move.l	d7,d0
	moveq	#0,d1
	bsr	sc_release
	move.w	$9acc(a5),d0		; ((9ACC x 0x7F) on 16 bits) / 320
	muls.w	#$7f,d0
	ext.l	d0
	divs.w	#320,d0
	ext.l	d0
	move.l	d0,sc_pan
	SFX	#$596,#0,#$70,sc_pan,#2,#$a
	bsr	cine_esc
	bne.s	.out
	move.l	hook_wait,d0		; 60 ticks of 60 Hz (0x7adb), or a key
	beq.s	.out
	move.l	d0,a0
	moveq	#$3c,d0
	jsr	(a0)
.out:	SND	$b76f			; the sound effects stopped, the images freed (0x10612 : nothing here)
	bsr	sc_5490
.mus:	tst.w	$9d86(a5)
	bne.s	.f
	SND	$7f11			; the music stopped
.f:	LEAVE
.start:	dc.w	-40,$60,-55,-25		; class 0 : fighter x, y ; canopy dx, dy
	dc.w	-30,$50,15,-4
	dc.w	-40,$56,$2c,-3
	dc.w	-40,$50,$12,-13
.l0:	dc.w	0,$82,$5e,1,0,$100,0,0	; sprites : i, x, y, dx, dy, scale, angle, flags
.l2:	dc.w	2,$a0,$78,0,0,$100,0,0
.l3:	dc.w	3,$104,$64,-3,0,$ff,0,$10
.l4:	dc.w	4,$104,$64,-3,0,$ff,0,$10

	section	bss
sc_pan:		ds.l	1		; pan of a sound (SFX)
	section	text
