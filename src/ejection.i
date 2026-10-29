; ejection.i - ejection of the player (Ctrl E : AE = 2 ; 0x40514 : 0x3b960, 0x249ea, then 0x3be82 if
; AE = 3 ; model : mission.F_3b960, F_249ea, F_3be82)
; Ejection : cockpit released ; view 9 : 10 steps, the cockpit without its canopy (the cockpit's file,
; block 3) and the pilot rising (PILOTANM.VGA block 1 : images 2530 / 253A, 5) ; table of the capsule's
; views (COCKPIT.VGA block 8 : mission.bin, class 0x108 ; near heap -> 9EB2), capsule (class 0x38,
; object 6628, at the player, speed = up x -5 + the player's) ; view 10 (in the capsule) : 10 steps,
; its cockpit (blocks 0 and 5) going down ; scripted camera (DGROUP:2544, F_4a6e5 : views 11, 10, 4) :
; the capsule turns (pitch 4), the abandoned fighter explodes at the 10th step ; 201 steps (0x7f2e,
; end of the music : no effect here) ; fade to colour 2E16, screen filled. With DISPLAY (death.i).

	section	text

; Ejection (0x3b960).
F_3b960:
	ENTER
	sf	disp_skip		; (images of the cinematic all drawn)
	bsr	F_30cea
	bsr	F_3f459
	move.l	#$3f764,d0		; (sounds of the card, music : no effect here)
	bsr	call_display
	SND	$7eeb,#$1f,#2,#1	; the music
	moveq	#9,d0
	moveq	#0,d1
	bsr	F_2a1bd
	move.b	$9d64(a5),d1
	ext.w	d1
	handle	d1,#3,d6		; cockpit without its canopy
	handle	#2,#1,d7		; pilote
	SFX	#$61e,#0,#$7f,#$40,#1,#$a
	move.w	#$c7,d5			; y
	move.w	#4,ej_step
	move.w	#1,$b0(a5)
	moveq	#0,d4
.a:	bsr	F_6d7d
	tst.w	d0
	beq	.a2
	moveq	#0,d0
	moveq	#0,d1
	move.l	d6,d2
	moveq	#0,d3
	bsr	m_image_view
	moveq	#4,d0			; k = min(step, 4)
	cmp.w	d0,d4
	bge.s	.k
	move.w	d4,d0
.k:	add.w	d0,d0
	move.w	d0,-(sp)
	move.w	$2530(a5,d0.w),d3
	move.w	#$a0,d0
	move.w	d5,d1
	move.l	d7,d2
	bsr	m_image_view
	move.w	(sp)+,d0
	move.w	$253a(a5,d0.w),d3
	cmp.w	#-1,d3
	beq.s	.c5
	move.w	#$a0,d0
	move.w	d5,d1
	move.l	d7,d2
	bsr	m_image_view
.c5:	move.w	#$a0,d0
	move.w	d5,d1
	addq.w	#1,d1
	move.l	d7,d2
	moveq	#5,d3
	bsr	m_image_view
	move.l	#$53bb,d0
	bsr	call_display
.a2:	cmp.w	#1,d4
	ble.s	.a3
	sub.w	ej_step,d5		; rises faster and faster (20 at most)
	move.w	ej_step,d0
	addq.w	#4,d0
	cmp.w	#$14,d0
	ble.s	.a4
	moveq	#$14,d0
.a4:	move.w	d0,ej_step
.a3:	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#10,d4
	blt	.a
	move.l	#$10612,d0		; (blocks released : no effect here)
	bsr	call_display
	move.l	#$10612,d0
	bsr	call_display
	move.l	#$5363,d0
	bsr	call_display
	move.w	#$108,d0		; table of the capsule's views in the near heap
	bsr	views_cockpit		;  (0x76e1, 0x113e1, 0x4adf, 0x71f0)
	move.l	a0,a2
	addq.l	#2,a2
	move.w	(a2)+,d5		; size
	move.w	d5,d0
	bsr	alloc_near
	move.w	d0,$9eb2(a5)
	and.l	#$ffff,d0
	lea	(a5,d0.l),a1
	bra.s	.cs
.cp:	move.b	(a2)+,(a1)+
.cs:	dbra	d5,.cp
	handle	#2,#2,d0		; capsule seen from outside
	move.l	d0,$628b(a5)
	bsr	F_286b8			; capsule
	move.w	d0,d4
	move.w	d4,$6628(a5)
	move.w	d4,d0
	moveq	#$38,d1
	moveq	#-1,d2
	bsr	F_2cacc
	OWS	$bb8e,d4,#$7d00,d0
	moveq	#0,d0
	move.w	d4,d1
	bsr	F_27bc4
	lea	O_POS(a5),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copy
	OV	O_TOP,d4,a0,d0		; speed = up x -5 + the player's speed
	OV	O_SPEED,d4,a1,d0
	bsr	v_copy
	move.l	a1,a0
	move.l	#-$500,d0
	bsr	v_times
	lea	O_SPEED(a5),a0
	OV	O_SPEED,d4,a1,d0
	bsr	v_plus
	moveq	#10,d0
	move.w	d4,d1
	bsr	F_2a1bd
	move.b	$9d64(a5),d1
	ext.w	d1
	handle	d1,#0,d6		; the capsule's cockpit
	handle	d1,#5,d7
	SFX	#$626,#0,#$7f,#$40,#1,#$a
	moveq	#$28,d5			; y
	move.w	#1,$b0(a5)
	moveq	#10-1,d4
.b:	bsr	F_6d7d
	tst.w	d0
	beq.s	.b2
	moveq	#0,d0
	move.w	d5,d1
	move.l	d6,d2
	moveq	#0,d3
	bsr	m_image_view
	moveq	#0,d0
	move.w	d5,d1
	subq.w	#1,d1
	move.l	d7,d2
	moveq	#0,d3
	bsr	m_image_view
	move.l	#$53bb,d0
	bsr	call_display
.b2:	add.w	ej_step,d5
	bsr	m_image_cine
	dbra	d4,.b
	move.l	#$10612,d0
	bsr	call_display
	move.l	#$10612,d0
	bsr	call_display
	bsr	F_30d29
	move.w	$6628(a5),d4
	lea	O_TOP(a5),a0		; camera : front = the player's up, right = his right,
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1	;  up = -his front ; 600 under the capsule
	bsr	v_copy
	lea	O_RIGHT(a5),a0
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_FRONT(a5),a0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	bsr	v_neg
	OV	O_TOP,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#-$25800,d0
	bsr	v_times
	OV	O_POS,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	move.w	d4,$3bcc(a5)
	move.w	#$2544,d0
	bsr	F_4a6e5
	move.w	#1,$b0(a5)
	move.l	#$c942,d0
	bsr	call_display
	SND	$c942,#0,#0		; (nothing after the piece)
	moveq	#0,d4
.d:	move.w	$6628(a5),d0		; the capsule turns
	moveq	#4,d1
	moveq	#0,d2
	bsr	p_rotate_object
	bsr	F_6d7d
	tst.w	d0
	beq.s	.d2
	move.l	#$53bb,d0
	bsr	call_display
.d2:	cmp.w	#10,d4
	bne.s	.d3
	moveq	#0,d0			; the abandoned fighter explodes
	bsr	F_2e449
	SFX	#$536,#0,#$7f,#$40,#$1f,#$c
.d3:	addq.w	#1,d4
	bsr	m_image_cine
	cmp.w	#$c8,d4
	bgt.s	.over
	move.l	#$7f2e,d0		; (the end of the music)
	bsr	call_snd
	tst.w	d0
	beq.s	.d
.over:	clr.w	$3bce(a5)
	clr.w	$9eb2(a5)		; (table of the capsule's views released, 0x4a10)
	bsr	ej_fade
	bsr	F_30cea
	move.l	#$7f11,d0
	bsr	call_display
	SND	$7f11			; the music stopped
	move.l	#$3f7b4,d0
	bsr	call_display
	moveq	#0,d0			; (logic : -1 would be a branch not done)
	LEAVE

; Screen faded to colour 2E16 (0xee9b ; display only), filled, palette restored (0xcc00).
ej_fade:
	move.l	hook_fade,d1
	beq.s	.fd
	move.l	d1,a0
	moveq	#0,d0
	move.b	$2e16(a5),d0
	jsr	(a0)
.fd:	move.w	#C_SCREEN,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	tst.l	hook_fade
	beq.s	.r
	bsr	fade_restore
.r:	rts

; After the ejection (campaign, 0x249ea) : the player's wave in state 3 and no enemy within
; 30 000 -> AE = 3 (pilot lost).
F_249ea:
	tst.w	$3077(a5)
	bne.s	.f
	move.w	$8cf4(a5),d0
	mulu	#$2a,d0
	cmp.b	#3,$6ea6(a5,d0.l)
	bne.s	.f
	moveq	#0,d0
	move.w	#$7530,d1
	bsr	F_45afa
	tst.w	d0
	bne.s	.f
	move.w	#3,$ae(a5)
.f:	rts

; Pilot lost (AE = 3 after the ejection, 0x3be82) : AC = 1, cockpit released, view 13 forced (the camera
; moves away from the motionless player) ; 400 steps, with from the 160th the text [255A], from the 300th
; the text 0x25B1 (0x3e665 : ej_text) ; fade to colour 2E16, screen filled.
F_3be82:
	ENTER
	sf	disp_skip
	move.w	#1,$ac(a5)
	bsr	F_3f459
	moveq	#$d,d0
	moveq	#0,d1
	bsr	F_2a1a4
	handle	#9,#1,d0
	move.l	d0,$9d60(a5)
	moveq	#0,d4
.l:	bsr	F_6d7d
	tst.w	d0
	beq.s	.n
	cmp.w	#$12c,d4		; texts (0x3e665)
	blt.s	.t1
	lea	$25b1(a5),a0
	bra.s	.t2
.t1:	cmp.w	#$a0,d4
	blt.s	.e
	moveq	#0,d0
	move.w	$255a(a5),d0
	lea	(a5,d0.l),a0
.t2:	move.w	#$a812,d1
	bsr	ej_text
.e:	move.l	#$53bb,d0
	bsr	call_display
.n:	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#$190,d4
	blt.s	.l
	bsr	F_30cea
	clr.l	$9d60(a5)		; (0x70c4)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	bsr	ej_fade
	moveq	#0,d0
	LEAVE

; a0 = string, d1.w = buffer (A812 : the view ; 9ED6 : the funeral's scene) : centred text
; (0x3e665) : lines of 16 centred in 320 x 128, letters of block [9D60] unscaled (image =
; letter - 'A' ; '.' 0x3A, ',' 0x3B ; step = right extent + 2 ; space 6 ; other characters skipped).
ej_text:
	ENTER
	move.w	d1,ej_desc
	move.l	a0,a2
	moveq	#1,d5			; lines
.c:	move.b	(a0)+,d0
	beq.s	.c2
	cmp.b	#10,d0
	bne.s	.c
	addq.w	#1,d5
	bra.s	.c
.c2:	lsl.w	#4,d5			; y = (128 - 16 n) / 2
	neg.w	d5
	add.w	#$80,d5
	ext.l	d5
	divs	#2,d5
	move.l	a2,a0
	bsr	ej_width
	move.w	#$140,d4		; x = (320 - width) >> 1
	sub.w	d0,d4
	asr.w	#1,d4
.l:	moveq	#0,d0
	move.b	(a2)+,d0
	beq.s	.f
	move.w	d0,d7
	bsr	ej_letter
	bmi.s	.o
	move.w	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	move.l	$9d60(a5),d2
	move.w	ej_desc,p_desc
	clr.w	p_dclip
	move.w	d4,p_x
	move.w	d5,p_y
	move.l	$9d60(a5),p_img
	move.w	d6,p_idx
	bsr	tm_image
	move.w	d6,d0
	bsr	ej_right
	add.w	d0,d4
	addq.w	#2,d4
	bra.s	.l
.o:	cmp.b	#' ',d7
	bne.s	.n
	addq.w	#6,d4
	bra.s	.l
.n:	cmp.b	#10,d7
	bne.s	.l
	move.l	a2,a0
	bsr	ej_width
	move.w	#$140,d4
	sub.w	d0,d4
	asr.w	#1,d4
	add.w	#$10,d5
	bra.s	.l
.f:	LEAVE
; a0 = string -> d0.w = width of its first line (0x3e5e6)
ej_width:
	movem.l	d6-d7/a2,-(sp)
	move.l	a0,a2
	moveq	#0,d6
.l:	moveq	#0,d0
	move.b	(a2)+,d0
	beq.s	.f
	cmp.b	#10,d0
	beq.s	.f
	move.w	d0,d7
	bsr	ej_letter
	bmi.s	.e
	bsr	ej_right
	add.w	d0,d6
	addq.w	#2,d6
	bra.s	.l
.e:	cmp.b	#' ',d7
	bne.s	.l
	addq.w	#6,d6
	bra.s	.l
.f:	move.w	d6,d0
	movem.l	(sp)+,d6-d7/a2
	rts
; d0.w = character -> d0.w = its image (A..z, '.', ','), or -1 (N = 1)
ej_letter:
	cmp.w	#$41,d0
	blo.s	.p
	cmp.w	#$7a,d0
	bhi.s	.p
	sub.w	#$41,d0
	rts
.p:	cmp.w	#'.',d0
	bne.s	.v
	moveq	#$3a,d0
	rts
.v:	cmp.w	#',',d0
	bne.s	.n
	moveq	#$3b,d0
	rts
.n:	moveq	#-1,d0
	rts
; d0.w = image of block [9D60] -> d0.w = its right extent (0xd565 : 0xd306, x1 at (0, 0))
ej_right:
	movem.l	d2-d5,-(sp)
	move.l	$9d60(a5),p_img
	move.w	d0,p_idx
	bsr	image_extents
	beq.s	.z
	move.w	d2,d0
	movem.l	(sp)+,d2-d5
	rts
.z:	moveq	#0,d0
	movem.l	(sp)+,d2-d5
	rts

	section	bss
ej_step:	ds.w	1			; step of the pilot's rise, then of the cockpit's descent
ej_desc:	ds.w	1			; buffer of the centred text (ej_text)
	section	text
