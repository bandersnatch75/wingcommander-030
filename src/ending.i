; ending.i - the end of the campaign (model : tools-py/wc/ending.py) : the victory (0x3d7fc), the defeat
; (0x3de42), the credits (0x3e189) and the dress uniform (0x33479). The victory and the defeat : the flight
; engine in cinematic mode (AC = 2, no frame), like the attract demo (attract.i). To include after attract.i,
; trainsim.i (ts_3ade0 / ts_3ae00), briefing.i (brief_decorations, brief_codes) and ejection.i (ej_text).

EN_PAIRS	equ	16		; the victory's pairs of fighters : x, y, z, scale (longs ; -1 : free), flags
EN_P		equ	18
EN_WAIT0	equ	4		; (the original's locals never set : its stack, 4 on the game's path (check_end.py) ;
				;  ending.victory's wait0, zq0 : the first pair after 4 images, zq set by then)
EN_ZQ0		equ	0

	section	text

; d0.w = the format (DGROUP), d1.w = the pointer of the text (DGROUP) : A98E filled (2E16), the context of the
; scenes (0xd820(A82A)), the text at (0, 160) (0x109b2 "%X%Y%s%P"). Keeps the registers.
en_sub:
	movem.l	d0-d7/a0-a4,-(sp)
	move.w	d0,d6
	move.w	(a5,d1.w),d7
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$a82a,TX_CTX(a5)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.w	d7,d0
	move.l	d0,(a1)+
	move.w	d6,d0
	bsr	ch_ds
	bsr	txt_buffer
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; image d3.w of d2.l at (d0.w, d1.w) in the view, scale d4.w, flags d5.w (SUPERTM, 0x7a8a). Keeps d2-d7.
en_su:
	move.w	#$A812,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d4,p_scl
	move.w	d5,p_flags
	bra	su_draw

; A83C faded out (0xee9b : hook_fade, display only), filled (2E16), the palette restored (0xcc00). Keeps the
; registers.
en_fade_out:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	hook_fade,d1
	beq.s	.fd
	move.l	d1,a0
	moveq	#0,d0
	move.b	$2e16(a5),d0
	jsr	(a0)
.fd:	move.w	#$a83c,d0
	move.b	$2e16(a5),d1
	bsr	en_fill
	tst.l	hook_fade
	beq.s	.r
	bsr	fade_restore
.r:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; The screen faded in from the scene's corner (0xf1e8 : en_fadein, the game's). Keeps the registers.
en_fade_in:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	en_fadein,d1
	beq.s	.f
	move.l	d1,a0
	moveq	#0,d0
	move.l	disp_screen,a1
	move.b	24*320(a1),d0
	jsr	(a0)
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; d0.w = descriptor, d1.b = colour : filled. Keeps the registers.
en_fill:
	movem.l	d0-d1/a0-a1,-(sp)
	move.w	d0,p_desc
	clr.w	p_dclip
	and.w	#$ff,d1
	move.w	d1,p_col
	bsr	tm_fill
	movem.l	(sp)+,d0-d1/a0-a1
	rts

; 0x3d760 : d0.w = angle, d1.w = dist, d2.l = image, d3.w = BB02, d4.w = class (BEB2), d5.w = B8F6 : a ship of the
; ending : the first free object (10 to 60), type 3, the camera's axes (0x3F) reset and turned by angle (yaw), at
; dist x 256 along its front -> d0.w = it (-1 : none)
en_3d760:
	ENTER
	movem.w	d0-d1,-(sp)
	move.l	d2,d7
	bsr	F_286b8
	move.w	d0,d6
	movem.w	(sp)+,d0-d1
	cmp.w	#-1,d6
	beq	.f
	move.w	d1,-(sp)
	move.w	d0,-(sp)
	move.w	d6,d0
	add.w	d0,d0
	move.w	#3,O_TYPE(a5,d0.w)
	move.w	d3,$BB02(a5,d0.w)
	move.w	d4,$BEB2(a5,d0.w)
	move.w	d4,O_CLASS(a5,d0.w)
	move.w	d5,$B8F6(a5,d0.w)
	add.w	d0,d0
	move.l	d7,$C754(a5,d0.w)
	moveq	#$3F,d0
	bsr	F_27ae2
	move.w	(sp)+,d1		; (angle)
	moveq	#$3F,d0
	moveq	#1,d2
	bsr	p_rotate_object
	lea	O_FRONT+12*$3F(a5),a0
	OV	O_POS,d6,a1,d0
	bsr	v_copy
	move.l	a1,a0
	moveq	#0,d0
	move.w	(sp)+,d0		; (dist x 256)
	ext.l	d0
	lsl.l	#8,d0
	bsr	v_times
.f:	move.w	d6,d0
	LEAVE

; --- the victory (0x3d7fc) ------------------------------------------------------------------------------
; piece 0x21, the mission's images (0x3f51e(0)), AC = 2, no frame, the wave 0x12, TITLE.VGA blocks 3 (the planet)
; and 2 (the Tiger's Claw, the fighters) ; the planet (en_3d760) ; the camera script 6714 ; 250 steps : texts at 0,
; 100, 180 ; from 90 the planet grows ; while C42A < z (z from -1500, + 15 a step) : the pairs of fighters, a new
; pair every 8 images before 170, the Tiger's Claw ; then TITLE.VGA block 5 on the screen (41 images).
en_victory:
	ENTER
	SND	$7eeb,#$21,#2,#1
	bsr	F_54aa
	moveq	#0,d0
	bsr	F_3f51e
	move.w	#2,$AC(a5)
	clr.w	$2E06(a5)
	moveq	#$12,d0
	bsr	F_30e9f
	handle	#9,#3,d0
	move.l	d0,en_planet
	handle	#9,#2,d0
	move.l	d0,en_claw
	moveq	#-4,d0
	move.w	#$7530,d1
	move.l	en_planet,d2
	moveq	#0,d3
	moveq	#0,d4
	moveq	#$50,d5
	bsr	en_3d760
	move.w	d0,en_obj
	move.w	#1,$3BCC(a5)
	move.w	#$6714,d0
	bsr	F_4a6e5
	lea	en_pairs,a0
	moveq	#EN_PAIRS-1,d0
.p0:	move.l	#-1,12(a0)
	lea	EN_P(a0),a0
	dbra	d0,.p0
	move.l	#-1500,en_z
	move.l	#-70000,en_y0
	move.w	#EN_WAIT0,en_wait
	move.l	#EN_ZQ0,en_zq
	move.w	#1,$B0(a5)
	clr.w	en_step
.l:	move.w	en_step,d0		; texts at 0, 100, 180
	move.w	#$2b42,d1
	tst.w	d0
	beq.s	.t
	move.w	#$2b44,d1
	cmp.w	#100,d0
	beq.s	.t
	move.w	#$2b46,d1
	cmp.w	#180,d0
	bne.s	.t1
.t:	move.w	#$2ca3,d0
	bsr	en_sub
.t1:	bsr	F_5515
	bsr	F_6b06
	tst.w	d0
	beq	.n
	cmp.w	#$5a,en_step		; (from 90 : the planet grows)
	ble.s	.c
	move.w	en_obj,d0
	add.w	d0,d0
	addq.w	#1,$B8F6(a5,d0.w)
.c:	move.w	$C42A(a5),d0
	ext.l	d0
	cmp.l	en_z,d0
	bge	.sh
	move.l	d0,d7			; (C42A)
	lea	en_pairs,a2		; the pairs : projected, gone below a scale of 16
	moveq	#EN_PAIRS-1,d6
.pl:	cmp.l	#-1,12(a2)
	beq	.pn
	cmp.l	8(a2),d7
	bge	.pn
	move.l	(a2),d0
	divs.l	8(a2),d0
	move.l	4(a2),d1
	divs.l	8(a2),d1
	move.l	#$10000,d4
	divs.l	8(a2),d4
	cmp.l	#$10,d4
	bge.s	.pd
	move.l	#-1,12(a2)
	bra.s	.pn
.pd:	move.l	d4,12(a2)
	add.w	$3BE4(a5),d0
	add.w	$3BE6(a5),d1
	move.l	en_claw,d2
	moveq	#1,d3
	move.w	16(a2),d5
	bsr	en_su
	add.l	#$64,8(a2)
	add.l	#$fa0,4(a2)
.pn:	lea	EN_P(a2),a2
	dbra	d6,.pl
	cmp.w	#$aa,en_step		; before 170 : a new pair every 8 images
	bge	.cl
	subq.w	#1,en_wait
	cmp.w	#1,en_wait
	bge	.cl
	lea	en_pairs,a2		; the first two free
	sub.l	a3,a3
	sub.l	a4,a4
	moveq	#EN_PAIRS-1,d6
.f0:	cmp.l	#-1,12(a2)
	bne.s	.f1
	cmp.l	#0,a3
	bne.s	.f2
	move.l	a2,a3
	bra.s	.f1
.f2:	move.l	a2,a4
	bra.s	.f3
.f1:	lea	EN_P(a2),a2
	dbra	d6,.f0
.f3:	cmp.l	#0,a4
	beq	.w8
	moveq	#3,d0			; a pattern (0x86b6(3)) : x, y, flags (2B4E)
	bsr	m_random
	mulu	#6,d0
	lea	$2B4E(a5,d0.w),a1
	move.l	a3,a2
	moveq	#0,d5			; (the first : x, the second : x - 4)
	bsr	.pair
	move.l	a4,a2
	moveq	#-4,d5
	bsr	.pair
.w8:	move.w	#8,en_wait
.cl:	move.l	#$40000,d4		; the Tiger's Claw : scale 0x40000 / z, y0 / z
	divs.l	en_z,d4
	move.l	d4,en_zq
	move.l	en_y0,d1
	divs.l	en_z,d1
	add.w	$3BE6(a5),d1
	move.w	$3BE4(a5),d0
	move.l	en_claw,d2
	moveq	#0,d3
	moveq	#0,d5
	bsr	en_su
	add.l	#$c8,en_y0
.sh:	move.l	#$53bb,d0
	bsr	call_display
	bsr	m_image_cine
	move.l	#$5415,d0
	bsr	call_display
.n:	add.l	#$f,en_z
	addq.w	#1,en_step
	cmp.w	#$fa,en_step
	blt	.l
	bsr	F_30cea			; (the images : handles, nothing to free)
	bsr	F_3f63c
	move.w	#$9ea2,d0		; TITLE.VGA block 5 on the screen : image 0, then 1 to 17 and again
	move.b	$2e16(a5),d1		;  from 12 (40 times)
	bsr	en_fill
	moveq	#0,d4
	moveq	#$29-1,d5
.e:	move.w	#$9ea2,p_desc
	clr.w	p_dclip
	clr.w	p_x
	clr.w	p_y
	handle	#9,#5,d0
	move.l	d0,p_img
	move.w	d4,p_idx
	bsr	tm_image
	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#$29-1,d5
	beq.s	.e1
	cmp.w	#$11,d4
	ble.s	.e1
	moveq	#$c,d4
.e1:	dbra	d5,.e
	bsr	en_fade_out
	SND	$7f11
	clr.w	$3BCE(a5)
	clr.w	$AC(a5)
	move.w	#1,$2E06(a5)
	bsr	en_fade_out
	moveq	#0,d0
	LEAVE
; a2 = the pair, a1 = the pattern, d5.w = x's addition : z = the current z, x = z (zq x dx >> 8), y = z (zq x dy >>
; 8) + y0, scale 0x100, flags, then z + 0x28
.pair:	move.l	en_z,d2
	move.l	d2,8(a2)
	move.w	(a1),d0
	add.w	d5,d0
	ext.l	d0
	muls.l	en_zq,d0
	asr.l	#8,d0
	muls.l	d2,d0
	move.l	d0,(a2)
	move.w	2(a1),d0
	ext.l	d0
	muls.l	en_zq,d0
	asr.l	#8,d0
	muls.l	d2,d0
	add.l	en_y0,d0
	move.l	d0,4(a2)
	move.l	#$100,12(a2)
	move.w	4(a1),16(a2)
	add.l	#$28,8(a2)
	rts

; --- the defeat (0x3de42) ---------------------------------------------------------------------------------
; piece 0x22, the series' images (0x3f51e(C256)), AC = 2, no frame, the wave 0x13, TITLE.VGA block 2, [62FA]
; (file 3 block 14) ; the camera script 67D4 ; the first text ; 260 steps : while C42A < z (from -1000) and before
; 198 the Tiger's Claw, then y0 + 400 ; z + v (15, + 10 a step after 170) ; at 150 the second text, 190 an
; explosion before the camera (0x39), 198 the view white (2E17) and B4 = 1, 210 the third text.
en_defeat:
	ENTER
	SND	$7eeb,#$22,#2,#1
	move.b	$C256(a5),d0
	ext.w	d0
	bsr	F_3f51e
	move.w	#2,$AC(a5)
	clr.w	$2E06(a5)
	bsr	F_54aa
	moveq	#$13,d0
	bsr	F_30e9f
	handle	#9,#2,d0
	move.l	d0,en_claw
	tst.l	$62FA(a5)
	bne.s	.h
	handle	#3,#$e,d0
	move.l	d0,$62FA(a5)
.h:	move.w	#1,$3BCC(a5)
	move.w	#$67D4,d0
	bsr	F_4a6e5
	move.w	#$2cac,d0
	move.w	#$2b48,d1
	bsr	en_sub
	move.l	#-1000,en_z
	move.l	#-70000,en_y0
	move.w	#$f,en_v
	move.w	#1,$B0(a5)
	clr.w	en_step
.l:	bsr	F_5515
	bsr	F_6b06
	tst.w	d0
	beq.s	.n
	move.w	$C42A(a5),d0
	ext.l	d0
	cmp.l	en_z,d0
	bge.s	.sh
	cmp.w	#$c6,en_step
	bge.s	.sh
	move.l	#$40000,d4
	divs.l	en_z,d4
	move.l	en_y0,d1
	divs.l	en_z,d1
	add.w	$3BE6(a5),d1
	move.w	$3BE4(a5),d0
	move.l	en_claw,d2
	moveq	#0,d3
	moveq	#0,d5
	bsr	en_su
.sh:	move.l	#$53bb,d0
	bsr	call_display
	bsr	m_image_cine
	move.l	#$5415,d0
	bsr	call_display
.n:	move.w	$C42A(a5),d0
	ext.l	d0
	cmp.l	en_z,d0
	bge.s	.z
	add.l	#$190,en_y0
.z:	move.w	en_v,d0
	ext.l	d0
	add.l	d0,en_z
	cmp.w	#$aa,en_step
	ble.s	.s
	add.w	#$a,en_v
.s:	move.w	en_step,d0
	cmp.w	#$96,d0
	bne.s	.s2
	move.w	#$2cb5,d0
	move.w	#$2b4a,d1
	bsr	en_sub
	bra	.k
.s2:	cmp.w	#$be,d0
	bne	.s3
	bsr	F_286b8			; an explosion before the camera
	cmp.w	#-1,d0
	beq	.k
	move.w	d0,d4
	moveq	#$39,d1
	moveq	#-1,d2
	bsr	F_2cacc
	move.w	d4,d0
	add.w	d0,d0
	lsl.w	$C6D2(a5,d0.w)
	lsl.w	$C6D2(a5,d0.w)
	OV	O_SPEED,d4,a0,d0
	bsr	v_zero
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	lea	en_v3,a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$271000,d0
	bsr	v_times
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copy
	lea	en_v3,a0
	move.l	(a0)+,d0
	add.l	d0,(a1)+
	move.l	(a0)+,d0
	add.l	d0,(a1)+
	move.l	(a0)+,d0
	add.l	d0,(a1)+
	bra	.k
.s3:	cmp.w	#$c6,d0
	bne.s	.s4
	move.w	#$a812,d0
	move.b	$2e17(a5),d1
	bsr	en_fill
	move.w	#1,$B4(a5)
	bra.s	.k
.s4:	cmp.w	#$d2,d0
	bne.s	.k
	move.w	#$2cbe,d0
	move.w	#$2b4c,d1
	bsr	en_sub
.k:	addq.w	#1,en_step
	cmp.w	#$104,en_step
	blt	.l
	clr.l	$62FA(a5)
	bsr	F_30cea
	bsr	F_3f63c
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	en_fill
	SND	$7f11
	clr.w	$3BCE(a5)
	clr.w	$AC(a5)
	move.w	#1,$2E06(a5)
	moveq	#0,d0
	LEAVE

; --- the credits (0x3e189) --------------------------------------------------------------------------------
; 0x33479 : the dress uniform with every medal and ribbon ([1422] BRIEFING.VGA block 8, [988C] = 0), the subtitle
; [1426] ("$R $N, aka $C ...") with colour 2E17 ; shown (then a key : outside here).
en_uniform:
	ENTER
	move.l	#HANDLE_BRIEF+8,$1422(a5)
	clr.l	$988C(a5)
	bsr	F_54aa
	move.w	#BR_SCENE,d0
	move.b	$2e16(a5),d1
	bsr	en_fill
	bsr	brief_decorations
	moveq	#0,d0
	move.w	$1426(a5),d0
	lea	(a5,d0.l),a0
	bsr	brief_codes
	bsr	m_image_cine
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	en_fill
	move.w	#$a82a,TX_CTX(a5)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$2e17(a5),d0
	move.l	d0,(a1)+
	move.l	#DIGITS,(a1)+
	move.w	#$16cd,d0
	bsr	ch_ds
	bsr	txt_buffer
	clr.l	$1422(a5)
	move.l	en_key_hook,d0		; (0x79fe : a key ; the game : en_key_hook, the screen shown first)
	beq.s	.k
	move.l	d0,a0
	jsr	(a0)
.k:	LEAVE

; d0.w = 1 : with fireworks : piece 0x17, the scene, the uniform, A83C and the scene filled, the sparks free,
; TITLE.VGA block 17 (fireworks) at [9B1A], the letters at [9D60], "The End" ; 320 images : the scene filled, with
; fireworks a spark born when random(100) < 40 or beyond 280, the fireworks, before 160 "The End", beyond 190 "For
; Now..." ; shown.
en_credits:
	ENTER
	move.w	d0,d7
	SND	$7eeb,#$17,#2,#1
	bsr	db_542b
	bsr	en_uniform
	move.w	#$a83c,d0
	move.b	$2e16(a5),d1
	bsr	en_fill
	move.w	#BR_SCENE,d0
	bsr	en_fill
	bsr	ts_3ade0
	handle	#9,#$11,d0
	move.l	d0,$9b1a(a5)
	handle	#9,#1,d0
	move.l	d0,$9d60(a5)
	move.w	#$2b66,d0
	bsr	.text
	bsr	en_fade_in		; (0xf1e8)
	bsr	m_image_cine
	move.w	#1,$B0(a5)
	moveq	#0,d6			; (the free sparks of the last image : 0, none drawn yet)
	moveq	#0,d5			; di
.l:	move.w	#BR_SCENE,d0
	move.b	$2e16(a5),d1
	bsr	en_fill
	tst.w	d7
	beq.s	.d
	tst.w	d6
	beq.s	.d
	moveq	#$64,d0
	bsr	m_random
	cmp.w	#$28,d0
	blt.s	.b
	cmp.w	#$118,d5
	ble.s	.d
.b:	lea	TS_SPARKS(a5),a2	; a spark born in the first free place
	moveq	#$1e-1,d4
.b1:	cmp.w	#-1,(a2)
	beq.s	.b2
	lea	12(a2),a2
	dbra	d4,.b1
	bra.s	.d
.b2:	clr.w	(a2)
	move.w	$a81a(a5),d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,2(a2)
	move.w	$a81c(a5),d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,4(a2)
	moveq	#2,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,6(a2)
.d:	move.w	#BR_SCENE,d0
	moveq	#$1e,d1
	bsr	ts_3ae00
	move.w	d0,d6
	cmp.w	#$a0,d5
	bge.s	.t1
	move.w	#$2b66,d0
	bsr.s	.text
	bra.s	.sh
.t1:	cmp.w	#$be,d5
	ble.s	.sh
	move.w	#$2b68,d0
	bsr.s	.text
.sh:	bsr	m_image_cine
	addq.w	#1,d5
	cmp.w	#$140,d5
	blt	.l
	clr.w	$9ed6(a5)			; ([9B1A], [9D60] : freed by 0x10612, kept)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	SND	$7f11
	moveq	#0,d0
	LEAVE
.text:	moveq	#0,d1			; d0.w = the pointer of the text : centred in the scene (0x3e665)
	move.w	(a5,d0.w),d1
	lea	(a5,d1.l),a0
	move.w	#BR_SCENE,d1
	bra	ej_text

	section	bss
en_planet:	ds.l	1
en_claw:	ds.l	1
en_z:		ds.l	1		; the distance (z), the Tiger's Claw's y0, its last scale
en_y0:		ds.l	1
en_zq:		ds.l	1
en_v3:		ds.l	3
en_obj:		ds.w	1		; the planet
en_step:	ds.w	1
en_wait:	ds.w	1
en_v:		ds.w	1
en_pairs:	ds.b	EN_P*EN_PAIRS
	even
en_key_hook:	ds.l	1		; (the uniform's wait for a key : 0 none)
en_fadein:	ds.l	1		; (the fade in 0xf1e8 : 0 none ; d0 = the colour of the start)

	section	text
