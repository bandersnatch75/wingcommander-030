; attract.i - the attract demo before the title menu (0x3cb5a, first part ; model : tools-py/wc/attract.py ;
; the flight's logic checked against the original by check_ia.py -s scripts/demo.txt) : the flight engine
; in cinematic mode (AC = 2 : the ships of waves 0x10 and 0x11 follow their scripts, F_3e81e ; the
; scripted camera 664C : view 15, full screen without the frame) : "In the distant future..." (25 steps),
; the fight (110), the WING COMMANDER logo zoomed (100), the credits in an asteroid field that follows
; the camera (wave 0x11, 660E = 1 : 12 texts, 70 steps each, then 40) ; with music (772C = 1 : sound.i)
; steps until its end ; again until a key (hook_key ;
; at_key_left : a key after n checks, aff68). Images shown : hook_image.
; To include after intro.i, ejection.i, death.i, mission_end.i.

AT_LOGO		equ	$9D5C		; TITLE.VGA block 0 : WING COMMANDER (images 0 to 2)
AT_LETTERS	equ	$9D60		; TITLE.VGA block 1 : the letters (0x3e665)
AT_IMAGES	equ	$27BF		; the list of the demo's images (0x3e96f)
AT_TEXT		equ	$2666		; "In the distant future..."
AT_CREDITS	equ	$277F		; 12 texts
AT_BOX		equ	$FC12		; SUPERTM's box

	section	text

; the attract demo -> d0.l = 0
at_demo:
	ENTER
	ifd	DEMO_SKIP
	bsr	clock50
	move.l	d0,at_t0
	clr.l	at_due
	endc
	ifd	DEMO_BOX		; (-DDEMO_BOX=n : the view n lines shorter at the top and the bottom,
	st	at_box			;  disp_53bb ; the screen black first)
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	clr.w	p_col
	bsr	tm_fill
	endc
	bsr	at_start
.l:	bsr	at_cycle
	tst.w	d0
	beq.s	.l
	bsr	at_finish
	ifd	DEMO_BOX
	sf	at_box
	endc
	moveq	#0,d0
	LEAVE

; a key (0x7944 : hook_key) -> Z = 0 at a key
at_key:
	movem.l	d0-d7/a0-a4,-(sp)
	moveq	#0,d0
	move.l	hook_key,d1
	beq.s	.f
	move.l	d1,a0
	jsr	(a0)
.f:	tst.w	d0
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; (aff68) a key after at_key_left checks -> d0.w
at_key_left_hook:
	moveq	#0,d0
	subq.l	#1,at_key_left
	bne.s	.f
	moveq	#1,d0
.f:	rts

at_shown:				; the view copied to the screen (0x53bb), the image shown
	move.l	#$53bb,d0
	bsr	call_display
	bra	m_image_cine

; d0.w = text (DGROUP pointer at d0) : centred in the view (0x3e665)
at_text:
	moveq	#0,d1
	move.w	(a5,d0.w),d1
	lea	(a5,d1.l),a0
	move.w	#$A812,d1
	bra	ej_text

; image d3.w of the logo at (d0.w, d1.w), scale d4.w, in the view (0x7a8a)
at_su:
	move.w	#$A812,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	AT_LOGO(a5),p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d4,p_scl
	clr.w	p_flags
	bra	su_draw

; 0x3ca60 : d0.w = n, d1.w = y : the logo at scale 0x1000 / n (n > 10) : its middle (image 1) at the
; view's centre, image 0 left of the middle's box (x0 - 1), image 2 at its right (x1)
at_3ca60:
	movem.l	d4-d6,-(sp)
	cmp.w	#$A,d0
	ble	.f
	move.w	d1,d6
	move.l	#$1000,d4
	divs.w	d0,d4
	move.w	$3BE0(a5),d5
	asr.w	#1,d5
	move.w	#$A812,p_desc		; (the box : 0x7a92)
	clr.w	p_dclip
	move.w	d5,p_x
	move.w	d6,p_y
	move.l	AT_LOGO(a5),p_img
	move.w	#1,p_idx
	clr.w	p_angle
	move.w	d4,p_scl
	clr.w	p_flags
	bsr	su_box
	tst.w	d0
	beq.s	.b
	lea	scl_raw,a0
	lea	AT_BOX(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
.b:	move.w	AT_BOX(a5),d0
	subq.w	#1,d0
	move.w	d6,d1
	moveq	#0,d3
	bsr	at_su
	move.w	d5,d0
	move.w	d6,d1
	moveq	#1,d3
	bsr	at_su
	move.w	AT_BOX+4(a5),d0
	move.w	d6,d1
	moveq	#2,d3
	bsr	at_su
.f:	movem.l	(sp)+,d4-d6
	rts

; before the loop : no frame (2E06), the mission's images (0x3f51e(0)), AC = 2, the letters, the
; demo's images within the memory budget (music, cursor, inputs : no effect here)
at_start:
	ENTER
	clr.w	$2E06(a5)
	moveq	#0,d0
	bsr	F_3f51e
	move.w	#2,$AC(a5)
	handle	#9,#1,d0
	move.l	d0,AT_LETTERS(a5)
	cmp.w	#2,$9D86(a5)
	beq.s	.f
	move.l	$9D7E(a5),d1
	cmp.w	#0,$772C(a5)
	beq.s	.b
	cmp.w	#3,$772C(a5)
	bne.s	.c
.b:	add.l	#$55F0,d1
.c:	move.w	#AT_IMAGES,d0
	bsr	f_3e96f
	move.l	d0,$9D88(a5)
	move.l	$5CE8(a5),$5D57(a5)
.f:	LEAVE

; d0.w = n steps, a0 = the drawing of a rendered frame (0 : 0x6ca0) -> d0.w = 1 at a key
at_steps:
	ENTER
	move.w	d0,d4
	move.l	a0,a2
	bra.s	.t
.l:
	ifd	DEMO_TRACE		; (steps of the demo at $3f0, clock50 at $3f4 : scripts/memtrace.sh)
	addq.l	#1,$3f0.w
	move.l	d0,-(sp)
	bsr	clock50
	move.l	d0,$3f4.w
	move.l	(sp)+,d0
	endc
	bsr	F_5515
	move.l	a2,d0
	bne.s	.d
	ifd	DEMO_SKIP		; (-DDEMO_SKIP : the original's pace, 2 ticks a step : a step late by 2 ticks
	addq.l	#2,at_due		;  or more is played without its image, like the flight's catching up)
	bsr	clock50
	sub.l	at_t0,d0
	cmp.l	at_due,d0
	blt.s	.dr
	sub.l	at_due,d0
	cmp.l	#2,d0
	blt.s	.dr
	st	disp_skip
	bsr	F_6ca0
	sf	disp_skip
	bra.s	.k
.dr:
	endc
	bsr	F_6ca0
	tst.w	d0
	beq.s	.k
	bsr	m_image_cine
	bra.s	.k
.d:	bsr	F_6b06
	tst.w	d0
	beq.s	.k
	jsr	(a2)
.k:	bsr	at_key
	bne.s	.y
.t:	dbra	d4,.l
	moveq	#0,d0
	LEAVE
.y:	moveq	#1,d0
	LEAVE

; one cycle of the demo -> d0.w = 1 at a key
at_cycle:
	ENTER
	moveq	#$20,d4			; (pilot records 0x20-0x2D : free again)
.p:	move.w	d4,d0
	mulu	#$2A,d0
	clr.b	$6EA6(a5,d0.l)
	addq.w	#1,d4
	cmp.w	#$2E,d4
	blt	.p
	bsr	F_487be
	move.w	#$C8,at_scale
	clr.w	$660E(a5)
	moveq	#$10,d0
	bsr	F_30e9f
	handle	#9,#0,d0
	move.l	d0,AT_LOGO(a5)
	SND	$7eeb,#$17,#2,#1	; the music
	move.w	#$664C,d0
	bsr	F_4a6e5
	move.w	#1,$B0(a5)
	moveq	#$19,d0			; "In the distant future..." (25 steps)
	lea	.text(pc),a0
	bsr	at_steps
	move.w	d0,d4
	move.l	#$5415,d0
	bsr	call_display
	tst.w	d4
	bne	.y
	moveq	#$6E,d0			; the fight (110 steps)
	sub.l	a0,a0
	bsr	at_steps
	tst.w	d0
	bne	.y
	moveq	#$64-1,d4		; the logo zoomed (100 steps)
.z:	bsr	F_5515
	bsr	F_6b06
	tst.w	d0
	beq	.z1
	move.w	at_scale,d0
	move.w	$3BE6(a5),d1
	subq.w	#6,d1
	bsr	at_3ca60
	bsr	at_shown
	move.l	#$5415,d0
	bsr	call_display
.z1:	cmp.w	#$10,at_scale
	ble	.z2
	subq.w	#4,at_scale
.z2:	bsr	at_key
	bne	.zy
	dbra	d4,.z
	clr.l	AT_LOGO(a5)		; (0x70c4)
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0	; the camera forwards (150)
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$9600,d0
	bsr	v_times
	moveq	#$11,d0
	bsr	F_30e9f
	clr.w	$BF42(a5)
	clr.w	$BD9A(a5)
	clr.w	$D1AC(a5)
	move.w	#1,$660E(a5)
	moveq	#0,d0
	bsr	F_49123
	moveq	#0,d5			; the credits
	moveq	#0,d6			; (a key during the 40 steps : the next text still played)
.c:	move.w	d5,at_credit
	moveq	#$46,d0
	lea	.credit(pc),a0
	bsr	at_steps
	tst.w	d0
	bne	.y
	tst.w	d6
	bne	.y
	moveq	#$28,d0
	sub.l	a0,a0
	bsr	at_steps
	move.w	d0,d6
	addq.w	#1,d5
	cmp.w	#$C,d5
	blt	.c
	tst.w	d6
	bne	.y
	tst.w	$652(a5)		; with music : steps until its end (0xc942 : nothing next, 0x7f2e)
	beq.s	.a
	cmp.w	#0,$772C(a5)
	beq.s	.a
	cmp.w	#3,$772C(a5)
	beq.s	.a
	SND	$c942,#0,#0
.w:	move.l	#$7f2e,d0
	bsr	call_snd
	tst.w	d0
	bne.s	.a
	moveq	#1,d0
	sub.l	a0,a0
	bsr	at_steps
	tst.w	d0
	bne	.y
	bra.s	.w
.a:	moveq	#0,d0			; (again)
	LEAVE
.zy:	clr.l	AT_LOGO(a5)
.y:	moveq	#1,d0
	LEAVE
.text:	move.w	#AT_TEXT,d0
	bsr	at_text
	bsr	at_shown
	move.l	#$8897,d0
	bra	call_display
.credit:
	move.w	at_credit,d0
	add.w	d0,d0
	add.w	#AT_CREDITS,d0
	bsr	at_text
	bsr	at_shown
	move.l	#$5415,d0
	bra	call_display

; after a key : the images freed, the mission's end (0x3f63c), AC = 0, 3BCE = 0, the frame (2E06 = 1)
; (music and sounds : no effect here)
at_finish:
	ENTER
	SND	$7f11			; the music and the sound effects stopped
	SND	$83f6
	lea	AT_IMAGES(a5),a0		; (0x10612 : the letters, the logo : nothing for the handles)
	bsr	F_3e946
	move.l	$5CE8(a5),$5D57(a5)
	bsr	F_30cea
	bsr	F_3f63c
	clr.w	$660E(a5)
	clr.w	$AC(a5)
	clr.w	$3BCE(a5)
	move.w	#1,$2E06(a5)
	LEAVE

	section	bss
at_scale:	ds.w	1		; the logo's n (scale 0x1000 / n)
at_credit:	ds.w	1
at_key_left:	ds.l	1
	section	text
	ifd	DEMO_BOX
	section	bss
at_box:		ds.b	1		; (the demo : its view shortened, disp_53bb)
	even
	section	text
	endc
	ifd	DEMO_SKIP
	section	bss
at_t0:		ds.l	1		; (the demo's start, clock50 ; the ticks due for its steps)
at_due:		ds.l	1
	section	text
	endc
