; debriefing.i - debriefing in the hangar after the landing (0x39c55(0x6f38()) ; model :
; mission.F_39c55, F_394d3, F_6f38, F_54aa, F_74e5)
; The hangar's scene : the scene's buffer (9ED6) = the screen from line 24 (like the briefing ;
; the original : a buffer off the screen copied by 0x54f8), subtitles in A98E (lines 152 to 199,
; context A82A) ; damage drawn at random (9A90) ; sprites 3, 4, 0, 2 ; 30 images (the fighter
; advances), 30 with the mechanic talking ; subtitle by the fighter's state ; wait (0x7adb :
; hook_wait, VOL.PRG). With DISPLAY (landing.i : sprites).

	section	text

; -> d0.w = state of the fighter, 0 to 3 (0x6f38) : failures (C17A x 5), fuel lost (D22C x 30 /
; class +$10), armour lost (2 x sum of 4 (max - rest) / max, class +$5F to +$65) ; thresholds
; 5, 40, 70.
F_6f38:
	movem.l	d4-d6/a2,-(sp)
	move.w	O_CLASS(a5),d0
	mulu	#$6f,d0
	lea	$49dc(a5,d0.l),a2
	move.w	$c17a(a5),d4
	muls	#5,d4			; di
	move.b	$d22c(a5),d0
	ext.w	d0
	muls	#$1e,d0
	divs	$10(a2),d0
	add.w	d0,d4
	moveq	#0,d5			; sum
	lea	$c85e(a5),a0
	lea	$5f(a2),a1
	moveq	#4-1,d6
.b:	move.w	(a1),d0
	sub.w	(a0)+,d0
	add.w	d0,d0
	add.w	d0,d0
	ext.l	d0
	divs	(a1)+,d0
	add.w	d0,d5
	dbra	d6,.b
	add.w	d5,d5
	add.w	d5,d4
	moveq	#0,d0
	cmp.w	#5,d4
	blt.s	.f
	moveq	#1,d0
	cmp.w	#$28,d4
	blt.s	.f
	moveq	#2,d0
	cmp.w	#$46,d4
	blt.s	.f
	moveq	#3,d0
.f:	movem.l	(sp)+,d4-d6/a2
	rts

; a0 = context, d0.w = font f, d1.b = colour, d2.b = background (0x74e5) : font (FONTS.FNT block f,
; kept at 9EB4 + 4 f), colours ; current context.
F_74e5:
	move.w	d0,-(sp)
	add.w	d0,d0
	add.w	d0,d0
	lea	$9eb4(a5,d0.w),a1
	move.w	(sp)+,d0
	tst.l	(a1)
	bne.s	.c
	move.l	d1,-(sp)
	handle	#0,d0,d1
	move.l	d1,(a1)
	move.l	(sp)+,d1
.c:	move.l	(a1),6(a0)
	move.b	d1,$a(a0)
	move.b	d2,$b(a0)
	move.l	a0,d0
	sub.l	a5,d0
	move.w	d0,TX_CTX(a5)
	rts

; context of the scenes' subtitles (0x54aa) : A98E = the whole screen (A83C) from line
; 152, context A82A (buffer A8A6, font 0, colours 2E17 / 2E16).
F_54aa:
	lea	$a83c(a5),a0
	lea	$a98e(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	move.w	#$98,$a994(a5)
	move.w	#$a98e,$a82a(a5)
	move.w	#$a8a6,$a836(a5)
	move.b	#2,$a83a(a5)
	lea	$a82a(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e16(a5),d2
	bra	F_74e5

; 0x542b : screen cleared (2E16), the screen's clip lines 24 to 151 ; scene (9ED6) : the screen from
; line 24, 320 x 128.
db_542b:
	move.w	#$a83c,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	move.w	#$18,$9ea8(a5)
	move.w	#$97,$9eac(a5)
	lea	$9ed6(a5),a0
	lea	.desc(pc),a1
	moveq	#8-1,d0
.d:	move.w	(a1)+,(a0)+
	dbra	d0,.d
	rts
.desc:	dc.w	$A000,TABLE_VGA+48,0,0,319,127,0,$A000

; image d2.l / d3.w at (d0.w, d1.w) in the scene (9ED6).
db_image:
	move.w	#$9ed6,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; An image of the scene (0x394d3 : if the counter B0 reaches 0, B2 steps of B2) : hangar, sprites 0,
; 3, 4, 2, fighter by its class (C242) and its canopy, damage, mechanic and his mouth ; shown.
F_394d3:
	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.r
	ENTER
	move.w	$b2(a5),$b0(a5)
	move.w	$9ab8(a5),d4		; x0
	move.w	$9aba(a5),d5		; y0
	move.w	$9ae6(a5),d0
	subq.w	#1,d0
	move.w	$9ae8(a5),d1
	move.l	$9abc(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	$9ae6(a5),d0
	move.w	$9ae8(a5),d1
	move.l	$9abc(a5),d2
	moveq	#1,d3
	bsr	db_image
	moveq	#0,d0
	bsr	F_392a5
	moveq	#3,d0
	bsr	F_392a5
	moveq	#4,d0
	bsr	F_392a5
	moveq	#2,d0
	bsr	F_392a5
	tst.b	$9adc(a5)
	bne.s	.m0
	move.w	d4,d0
	add.w	#$28,d0
	move.w	d5,d1
	sub.w	#$28,d1
	cmp.w	#DRAL_CLASS,$c242(a5)	; (SM2, 0x39447 : in the Dralthi)
	bne.s	.pl
	add.w	#$50-$28,d0
	add.w	#$28-$14,d1
.pl:
	move.l	$9ad4(a5),d2
	move.w	$9ae4(a5),d3
	bsr	db_image
.m0:	move.w	$c242(a5),d6		; class
	cmp.w	#DRAL_CLASS,d6
	beq	.dral
	cmp.w	#3,d6
	bhi	.dg
	move.w	d4,d0			; the fighter's support (block 3)
	add.w	#$a,d0
	move.w	d5,d1
	sub.w	.dy3(pc,d6.w*2),d1
	move.l	$9ac4(a5),d2
	move.w	$9b10(a5),d3
	bsr	db_image
	move.w	d4,d0			; fighter
	move.w	d5,d1
	move.l	$9ad8(a5),d2
	moveq	#0,d3
	bsr	db_image
	tst.w	d6
	bne.s	.c1
	move.w	#$9ed6,p_desc		; (class 0 : canopy turned, 0x7a8a)
	clr.w	p_dclip
	move.w	$9acc(a5),p_x
	move.w	$9ace(a5),p_y
	move.l	$9ad8(a5),p_img
	move.w	#1,p_idx
	move.w	$9aea(a5),p_angle
	move.w	#$ff,p_scl
	clr.w	p_flags
	bsr	su_draw
	bra.s	.dg
.c1:	move.w	d6,d7
	subq.w	#1,d7
	add.w	d7,d7
	move.w	d4,d0
	add.w	.dx2(pc,d7.w),d0
	move.w	d5,d1
	add.w	.dy2(pc,d7.w),d1
	move.l	$9ad8(a5),d2
	moveq	#2,d3
	bsr	db_image
	move.w	$9acc(a5),d0
	move.w	$9ace(a5),d1
	move.l	$9ad8(a5),d2
	moveq	#1,d3
	bsr	db_image
.dg:	moveq	#0,d7			; damage (block 9 ; table 20B0 + 0xA0 c, 5 bytes per damage)
.dl:	cmp.w	$9ade(a5),d7
	bge.s	.mc
	move.b	$9a90(a5,d7.w),d0
	ext.w	d0
	muls	#5,d0
	lea	dral_damage,a2
	add.w	d0,a2
	move.w	$c242(a5),d1
	cmp.w	#DRAL_CLASS,d1
	beq.s	.dd
	muls	#$a0,d1
	add.w	d1,d0
	add.w	#$20b0,d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
.dd:
	move.b	(a2),d3
	ext.w	d3
	move.w	d4,d0
	add.w	1(a2),d0
	move.w	d5,d1
	add.w	3(a2),d1
	move.l	$9b12(a5),d2
	bsr	db_image
	addq.w	#1,d7
	bra.s	.dl
.mc:	cmp.b	#1,$9adc(a5)
	bne.s	.mo
	cmp.w	#-1000,$9aec(a5)	; mechanic (block 5), then his mouth (block 6)
	beq.s	.mb
	move.w	$9aec(a5),d0
	move.w	$9aee(a5),d1
	move.l	$9ac0(a5),d2
	moveq	#0,d3
	bsr	db_image
.mb:	moveq	#$64,d0
	moveq	#$7f,d1
	move.l	$9ad4(a5),d2
	move.w	$9ae4(a5),d3
	bsr	db_image
.mo:	move.l	#$54f8,d0		; (0x54f8 : copy of the scene ; here the scene is the screen)
	bsr	call_display
	bsr	m_image_cine
	LEAVE
.r:	rts
.dral:	move.w	d4,d0			; (SM2, 0x3964a : the Dralthi : support, fighter, canopy fixed to it)
	add.w	#$78,d0
	move.w	d5,d1
	add.w	#$1c,d1
	move.l	$9ac4(a5),d2
	move.w	$9b10(a5),d3
	bsr	db_image
	move.w	d4,d0
	move.w	d5,d1
	move.l	$9ad8(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	d4,d0
	add.w	#$140,d0
	move.w	d5,d1
	add.w	#$38,d1
	move.l	$9ad8(a5),d2
	moveq	#1,d3
	bsr	db_image
	bra	.dg
.dy3:	dc.w	$19,$10,$f,$b
.dx2:	dc.w	$99,$94,$9e
.dy2:	dc.w	5,0,6

; Debriefing (0x39c55) : d0.w = state of the fighter (0x6f38).
F_39c55:
	ENTER
	sf	disp_skip		; (images of the cinematic all drawn)
	move.w	d0,d4
	ext.w	d4
	move.l	#$3f764,d0		; (sounds of the card, music, inputs : no effect here)
	bsr	call_display
	SND	$7eeb,#$1d,#2,#1	; the music
	bsr	db_542b
	add.w	d4,d4			; (2 g)
	move.w	$2330(a5,d4.w),$9ade(a5)
	moveq	#0,d6			; damage drawn at random among 32, no duplicate (9A90)
.t:	cmp.w	$9ade(a5),d6
	bge.s	.t3
.t1:	moveq	#$1f,d0
	moveq	#0,d1
	bsr	F_ae23
	moveq	#0,d1
.t2:	cmp.w	d6,d1
	bge.s	.t4
	cmp.b	$9a90(a5,d1.w),d0
	beq.s	.t1
	addq.w	#1,d1
	bra.s	.t2
.t4:	move.b	d0,$9a90(a5,d6.w)
	addq.w	#1,d6
	bra.s	.t
.t3:	move.b	$c242+1(a5),d0
	bsr	cockpit_file
	move.b	d0,$9d64(a5)
	ext.w	d0
	handle	d0,#8,d1		; fighter (the cockpit's file, block 8)
	move.l	d1,$9ad8(a5)
	handle	#1,#1,d1		; SCRAMBLE.VGA : hangar (1), support (3), sprites (4), damage (9),
	move.l	d1,$9abc(a5)		;  mechanic (5), mouth (6)
	handle	#1,#3,d1
	move.l	d1,$9ac4(a5)
	handle	#1,#4,d5
	handle	#1,#9,d1
	move.l	d1,$9b12(a5)
	handle	#1,#5,d1
	move.l	d1,$9ac0(a5)
	move.b	#1,$9adc(a5)
	handle	#1,#6,d1
	move.l	d1,$9ad4(a5)
	bsr	F_54aa
	move.w	#$9ed6,$9aae(a5)
	move.w	#$20,$9ae6(a5)
	clr.w	$9ae8(a5)
	lea	.l3(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l4(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l0(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l2(pc),a0
	move.l	d5,d0
	bsr	F_39424
	clr.w	$9ae4(a5)
	move.w	#$22,$9b10(a5)
	move.w	#-1000,$9aec(a5)
	cmp.w	#DRAL_CLASS,$c242(a5)	; (SM2, 0x39d2d, 0x39ef1 : the Dralthi : its place, its own damage : block 5 of
	bne.s	.nd			;  its cockpit's file)
	clr.w	$9ab8(a5)
	move.w	#$64,$9aba(a5)
	move.b	$9d64(a5),d0
	ext.w	d0
	handle	d0,#5,d1
	move.l	d1,$9b12(a5)
.nd:	move.w	$c242(a5),d6		; place of the fighter, of its canopy
	cmp.w	#3,d6
	bhi.s	.p
	lsl.w	#3,d6			; (8 bytes per class : y, dy, dx of the canopy)
	move.w	#$7c,$9ab8(a5)
	move.w	.py(pc,d6.w),d0
	move.w	d0,$9aba(a5)
	add.w	.pdy(pc,d6.w),d0
	move.w	d0,$9ace(a5)
	move.w	#$7c,d0
	add.w	.pdx(pc,d6.w),d0
	move.w	d0,$9acc(a5)
	tst.w	d6
	bne.s	.p
	move.w	#$168,$9aea(a5)
.p:
	SFX	#$59e,#0,#$60,#$40,#0,#9	; the fighter's sound
	move.l	d0,db_snd
	move.w	#1,$b0(a5)
	moveq	#$1e-1,d7		; the fighter advances
.a:	bsr	F_394d3
	subq.w	#2,$9aba(a5)
	subq.w	#2,$9ace(a5)
	dbra	d7,.a
	SND	$8494,db_snd,#0,#0	; (released)
	move.w	$9ab8(a5),d0		; mechanic
	add.w	#$b4,d0
	move.w	d0,$9aec(a5)
	move.w	$9aba(a5),d0
	add.w	#$32,d0
	move.w	d0,$9aee(a5)
	cmp.w	#DRAL_CLASS,$c242(a5)	; (SM2, 0x39f79)
	bne.s	.nm
	add.w	#$118-$b4,$9aec(a5)
	add.w	#$54-$32,$9aee(a5)
.nm:
	moveq	#0,d6
	move.w	$237b(a5,d4.w),d6	; mouth : bytes, 0x40 at the end
	SFX	#$58e,#0,#$60,#$40,#0,#9	; the mechanic's sound
	move.l	d0,db_snd
	move.w	#1,$b0(a5)
	moveq	#0,d7
.b:	cmp.w	#$1d,$c752(a5)
	bne.s	.b1
	move.w	#1,$b0(a5)
.b1:	bsr	F_394d3
	subq.w	#4,$9aec(a5)
	subq.w	#1,$9aee(a5)
	move.w	$c242(a5),d0
	bne.s	.b2
	subq.w	#2,$9aea(a5)		; (class 0 : the canopy turns)
	bra.s	.b4
.b2:	cmp.w	#2,d0
	bne.s	.b3
	tst.w	d7
	bne.s	.b3
	subq.w	#1,$9ace(a5)
	bra.s	.b4
.b3:	cmp.w	#3,d0
	bhi.s	.b4
	addq.w	#2,$9acc(a5)
.b4:	cmp.w	#6,d7
	ble.s	.b5
	cmp.b	#$40,(a5,d6.l)
	beq.s	.b5
	move.b	(a5,d6.l),d0
	ext.w	d0
	move.w	d0,$9ae4(a5)
	addq.w	#1,d6
.b5:	addq.w	#1,d7
	cmp.w	#$1e,d7
	blt	.b
	SND	$8494,db_snd,#0,#0
	move.w	#$a98e,p_desc		; subtitle (0x109b2 : "%X%Y%F%s%P")
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$2e18(a5),d0
	move.l	d0,(a1)+
	moveq	#0,d0
	move.w	$2338(a5,d4.w),d0
	move.l	d0,(a1)+
	move.w	#$2457,d0
	bsr	ch_ds
	bsr	txt_buffer
	move.l	#$7550,d0		; (font 0 released, wait : 0x7adb, music : no effect here)
	bsr	call_display
	move.l	hook_wait,d0
	beq.s	.w
	move.l	d0,a0
	move.w	#$12c,d0		; (300 ticks of 60 Hz or a key)
	jsr	(a0)
.w:	SND	$7f4f			; the end of the music awaited (a key : stopped)
	clr.w	$9ed6(a5)		; scene released, the whole screen's clip (0x5490)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.w	#$a98e,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	SND	$7f11			; the music stopped
	moveq	#0,d0
	LEAVE
.l3:	dc.w	3,$8c,$58,2,0,$80,0,0
.l4:	dc.w	4,$8b,$58,2,0,$80,0,0
.l0:	dc.w	0,$f0,$5e,-1,0,$100,0,$10
.l2:	dc.w	2,$a0,$78,0,0,$100,0,0
.py:	dc.w	$8c
.pdy:	dc.w	-$19
.pdx:	dc.w	-$37,0
	dc.w	$82,-5,-$1e,0
	dc.w	$86,-2,0,0
	dc.w	$7e,-$d,-$1c,0

	section	bss
db_snd:	ds.l	1		; handle of the sound effect of F_39c55
hook_wait: ds.l	1		; the debriefing's wait (0x7adb ; VOL.PRG : flight_game.s) : d0.w = ticks
	section	text
