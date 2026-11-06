; trainsim.i - TrainSim stages and the start of a new campaign (model: tools-py/wc/trainsim.py) (the
; wave forced at the start of a new campaign, ts_forced_wave : mission.i) : "Victory" (0x3b5c1, fireworks) and "Game Over"
; (0x3b755), the squadron high score table (9DB2) and the reset of a new campaign (0x37869), the
; name entry (0x411be) and the high score screen (0x412d2 ; drawn straight into the screen cut to the
; text area of the cockpit, as the model). To include after mission.i, cockpit.i (disp_scaled_text),
; death.i (m_image_cine, m_fill), debriefing.i (F_74e5) and text.i.

TS_SPARKS	equ	$9B1E		; 30 sparks of 12 bytes : frame (-1 : free), x, y, colour, sound (long)
TS_TABLE	equ	$9DB2		; 6 entries of 5 bytes : pilot (8 : the player), score (long)
TS_PLAYER	equ	8
TS_VICTORY	equ	$251E		; "Victory"
TS_GAME_OVER	equ	$2526		; "Game Over"

	section	text

; --- "Victory" (0x3b5c1) and its fireworks ---------------------------------------------------------
; Fireworks : the 30 sparks free (0x3ade0).
ts_3ade0:
	lea	TS_SPARKS(a5),a0
	moveq	#$1e-1,d0
.l:	move.w	#-1,(a0)
	lea	12(a0),a0
	dbra	d0,.l
	rts

; d0.w = descriptor, d1.w = n : sparks n - 1 down to 0 drawn (image frame + 8 colour of [9B1A] at x,
; y) ; frame 1 : a sound (call_snd, its handle kept) ; after frame 7 : free, its sound released (0x3ae00) -> d0.w = free
; sparks.
ts_3ae00:
	ENTER
	move.w	d0,d6			; descriptor
	moveq	#0,d7			; free
	move.w	d1,d5
	subq.w	#1,d5			; si
	bmi	.f
.l:	move.w	d5,d0
	mulu	#12,d0
	lea	TS_SPARKS(a5,d0.l),a2
	cmp.w	#-1,(a2)
	bne.s	.d
	addq.w	#1,d7
	bra	.n
.d:	move.w	d6,p_desc
	clr.w	p_dclip
	move.w	2(a2),p_x
	move.w	4(a2),p_y
	move.l	$9b1a(a5),p_img
	move.w	6(a2),d0
	lsl.w	#3,d0
	add.w	(a2),d0
	move.w	d0,p_idx
	bsr	tm_image
	move.w	(a2),d0
	addq.w	#1,(a2)
	cmp.w	#7,d0
	bne	.s
	move.w	#-1,(a2)
	move.l	#$8494,d0		; its sound released
	moveq	#0,d1
	move.w	8(a2),d1
	move.w	$a(a2),d2
	move.w	d5,d3
	bsr	call_snd
	bra	.n
.s:	cmp.w	#1,(a2)
	bne	.n
	move.w	2(a2),d4		; a sound (0x8465 : record 0x63e) placed by x : pan 0x7f - 0x7f x / 0x13f
	muls.w	#$7f,d4
	divs.w	#$13f,d4
	neg.w	d4
	add.w	#$7f,d4
	and.w	#$ff,d4
	move.l	#$8465,d0
	move.w	#$63e,d1
	moveq	#0,d2
	moveq	#$7f,d3
	move.w	#1,a0			; (priority ; id : the spark, d5)
	bsr	call_snd
	move.w	d0,8(a2)		; (its handle : offset, segment 0)
	clr.w	$a(a2)
.n:	dbra	d5,.l
.f:	move.w	d7,d0
	LEAVE

; "Victory" (0x3b5c1), after the last wave : fireworks (TITLE.VGA block 0x11 in 9B1A, letters block 1
; in 9D60), 80 steps (0x6d7d) : from the first image on, one chance in 8 a spark is born at random in
; the view (A81A, A81C), colour 0-2 ; images : fireworks, "Victory" growing (size 500 to 100 by 10),
; view copied (0x53bb), shown.
ts_victory:
	ENTER
	moveq	#0,d6			; free sparks of the last image (0 : none drawn yet)
	bsr	ts_3ade0
	handle	#9,#$11,d0
	move.l	d0,$9b1a(a5)
	handle	#9,#1,d0
	move.l	d0,$9d60(a5)
	move.w	#$1f4,d7		; size
	move.w	#1,$b0(a5)
	moveq	#$50-1,d5
.l:	moveq	#7,d0
	bsr	m_random
	tst.w	d0
	bne.s	.i
	tst.w	d6
	beq.s	.i
	lea	TS_SPARKS(a5),a2	; a spark born in the first free place
	moveq	#$1e-1,d4
.b:	cmp.w	#-1,(a2)
	beq.s	.b2
	lea	12(a2),a2
	dbra	d4,.b
	bra.s	.i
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
.i:	bsr	F_6d7d
	tst.w	d0
	beq.s	.s
	move.w	#$a812,d0
	moveq	#$1e,d1
	bsr	ts_3ae00
	move.w	d0,d6
	move.w	#TS_VICTORY,d0
	move.w	d7,d1
	bsr	disp_scaled_text
	move.l	#$53bb,d0
	bsr	call_display
	bsr	m_image_cine
.s:	cmp.w	#$64,d7
	ble.s	.t
	sub.w	#10,d7
.t:	dbra	d5,.l
	moveq	#0,d0			; (0x10612 : 9D60, 9B1A released, left as they are)
	LEAVE

; "Game Over" (0x3b755), the player lost : letters (9D60), the player explodes (0x2e449(0) : debris 6600),
; view 4 (6624), C42A = 100 ; camera at the debris + its forward axis x -0x12C00, up axis copied,
; forward = that vector, reorthonormed, still ; 0x2988d, 0x2a893 ; 80 steps, from the 21st "Game Over"
; growing (size 700 to 100 by 10).
ts_game_over:
	ENTER
	handle	#9,#1,d0
	move.l	d0,$9d60(a5)
	moveq	#0,d0
	bsr	F_2e449
	move.b	d0,$6600(a5)
	ext.w	d0
	move.w	d0,d4			; s
	move.w	#4,$6624(a5)
	move.w	#$64,$c42a(a5)
	OV	O_FRONT,d4,a0,d0	; forward of the camera = forward of s x -0x12C00
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#-$12c00,d0
	bsr	v_times
	OV	O_POS,d4,a0,d0		; position = s + that vector
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	bsr	v_plus
	OV	O_TOP,d4,a0,d0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	bsr	F_2988d
	bsr	F_2a893
	SND	$7eeb,#$16,#2,#1	; the music of the Game Over
	move.w	#$2bc,d7		; size
	move.w	#1,$b0(a5)
	moveq	#0,d5
.l:	bsr	F_6d7d
	tst.w	d0
	beq.s	.s
	cmp.w	#$14,d5
	ble.s	.c
	move.w	#TS_GAME_OVER,d0
	move.w	d7,d1
	bsr	disp_scaled_text
.c:	move.l	#$53bb,d0
	bsr	call_display
	bsr	m_image_cine
.s:	cmp.w	#$64,d7
	ble.s	.t
	sub.w	#10,d7
.t:	addq.w	#1,d5
	cmp.w	#$50,d5
	blt.s	.l
	SND	$7f11			; the music stopped
	moveq	#0,d0			; (0x10612 : 9D60 released, left as it is)
	LEAVE

; --- high score table (9DB2) and the reset of a new campaign -------------------------------------------
; d0.w = k, d1.b = pilot, d2.l = score : entry k (0x40a69). Modifies a0.
ts_40a69:
	move.w	d0,-(sp)
	mulu	#5,d0
	lea	TS_TABLE(a5,d0.l),a0
	move.b	d1,(a0)+
	move.l	d2,(a0)			; (at an odd address : the 68030 allows it)
	move.w	(sp)+,d0
	rts

; d0.w = k -> d0.l = score of entry k. Modifies a0.
ts_score:
	mulu	#5,d0
	lea	TS_TABLE+1(a5,d0.l),a0
	move.l	(a0),d0
	rts

; d0.w = pilot -> d0.w = his entry (searched from the last), or -1 (0x40b42). Modifies d1/a0.
ts_40b42:
	moveq	#5,d1
	lea	TS_TABLE+25(a5),a0
.l:	cmp.b	(a0),d0
	beq.s	.f
	subq.l	#5,a0
	dbra	d1,.l
.f:	move.w	d1,d0
	rts

; table sorted, higher scores first (each entry against the following ones, swapped) (0x40a97)
ts_40a97:
	movem.l	d2-d6/a2,-(sp)
	moveq	#0,d4			; si
.i:	move.w	d4,d5
	addq.w	#1,d5			; di
	bra.s	.t
.j:	move.w	d5,d0
	bsr	ts_score
	move.l	d0,d6
	move.w	d4,d0
	bsr	ts_score
	cmp.l	d0,d6
	ble.s	.n
	move.w	d4,d0
	mulu	#5,d0
	lea	TS_TABLE(a5,d0.l),a0
	move.w	d5,d0
	mulu	#5,d0
	lea	TS_TABLE(a5,d0.l),a2
	moveq	#5-1,d2
.x:	move.b	(a0),d3
	move.b	(a2),(a0)+
	move.b	d3,(a2)+
	dbra	d2,.x
.n:	addq.w	#1,d5
.t:	cmp.w	#6,d5
	blt.s	.j
	addq.w	#1,d4
	cmp.w	#6,d4
	blt.s	.i
	movem.l	(sp)+,d2-d6/a2
	rts

; d0.w = pilot, d1.l = score : written in his entry (else the last), table sorted -> d0.w = his entry
; (0x40b68)
ts_40b68:
	movem.l	d2-d4,-(sp)
	move.w	d0,d3
	move.l	d1,d4
	bsr	ts_40b42
	tst.w	d0
	bpl.s	.w
	moveq	#5,d0
.w:	move.w	d3,d1
	move.l	d4,d2
	bsr	ts_40a69
	bsr	ts_40a97
	move.w	d3,d0
	bsr	ts_40b42
	movem.l	(sp)+,d2-d4
	rts

; d0.l = score -> d0.w = the player's place when it beats his last one (his entry, else 9DCC), else
; -1 (start of 0x4120e)
ts_score_place:
	movem.l	d2-d4,-(sp)
	move.l	d0,d4
	moveq	#TS_PLAYER,d0
	bsr	ts_40b42
	tst.w	d0
	bmi.s	.c
	bsr	ts_score
	bra.s	.t
.c:	move.l	$9dcc(a5),d0
.t:	cmp.l	d4,d0
	bge.s	.no
	moveq	#TS_PLAYER,d0
	move.l	d4,d1
	bsr	ts_40b68
	bra.s	.f
.no:	moveq	#-1,d0
.f:	movem.l	(sp)+,d2-d4
	rts

; initial table : 5 pilots drawn (0xae23(14), not the player, not twice), scores from 10 000 +
; 0x86b6(2000), each 100 + 0x86b6(1500) lower ; the player last with 0 (0x40ba8)
ts_40ba8:
	movem.l	d2-d6,-(sp)
	move.w	#$7d0,d0
	bsr	m_random
	ext.l	d0
	add.l	#$2710,d0
	move.l	d0,d6			; score
	moveq	#0,d4			; si
.p:	moveq	#$e,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d5
	cmp.w	#TS_PLAYER,d5
	beq.s	.p
	moveq	#0,d3
	bra.s	.u2
.u:	move.w	d3,d0
	mulu	#5,d0
	cmp.b	TS_TABLE(a5,d0.l),d5
	beq.s	.p
	addq.w	#1,d3
.u2:	cmp.w	d4,d3
	blt.s	.u
	move.w	#$5dc,d0
	bsr	m_random
	ext.l	d0
	add.l	#$64,d0
	sub.l	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	move.l	d6,d2
	bsr	ts_40a69
	addq.w	#1,d4
	cmp.w	#5,d4
	blt.s	.p
	moveq	#5,d0
	moveq	#TS_PLAYER,d1
	moveq	#0,d2
	bsr	ts_40a69
	movem.l	(sp)+,d2-d6
	rts

; new campaign (0x37869) : player record (C240 <- 17C8, 0x44 bytes), pilot records (9912 <- 180C,
; 0x156), high score table (0x40ba8), pointers (0x367a0 : 98CA + 2k -> 9912 + 0x26 k, C240 = 9A42,
; 9558 = C274, 9556 = C278)
ts_37869:
	lea	$17c8(a5),a0
	lea	$c240(a5),a1
	move.w	#$44-1,d0
.a:	move.b	(a0)+,(a1)+
	dbra	d0,.a
	lea	$180c(a5),a0
	lea	$9912(a5),a1
	move.w	#$156-1,d0
.b:	move.b	(a0)+,(a1)+
	dbra	d0,.b
	bsr	ts_40ba8
	lea	$98ca(a5),a0
	move.w	#$9912,d0
	moveq	#8-1,d1
.c:	move.w	d0,(a0)+
	add.w	#$26,d0
	dbra	d1,.c
	move.w	#$9a42,$c240(a5)
	move.w	#$c274,$9558(a5)
	move.w	#$c278,$9556(a5)
	rts

; --- name entry of a new campaign (0x411be) -------------------------------------------------------------
; In steps, as the Falcon gets its keys : ts_ne_start, then ts_ne_key for each key (ASCII).
TS_AREA		equ	$300E		; descriptor of the text area of the cockpit screen (0x41116)
TS_TEXT_CTX	equ	$9DA0		; its text context
TS_EDIT_DESC	equ	$FD40		; (the original : a copy on the stack of 0x40e8a)
TS_WORK_DESC	equ	$FD50		; (rectangles rubbed out)
TS_CONGRATS	equ	$30AE
TS_LAST_NAME	equ	$30FB
TS_CALLSIGN	equ	$3107
TS_SEL_BLOCK	equ	1		; (the ships' schematics : a block of SHIPTYPE)

; current context -> a1, its font height -> d0.w. Modifies d1/a0/a2.
ts_ctx_h:
	bsr	tx_ctx
	bra	tx_top

; a0 = text (68030) -> d0.w = its width (0xd20d : widths added while under 320 ; stopped over it :
; the width of the next character taken off). Modifies d1/a0.
ts_text_width:
	moveq	#0,d1
.l:	cmp.w	#$140,d1
	bge.s	.o
	moveq	#0,d0
	move.b	(a0)+,d0
	beq.s	.f
	bsr	tx_width_chr
	add.w	d0,d1
	bra.s	.l
.o:	moveq	#0,d0
	move.b	(a0),d0
	beq.s	.f
	bsr	tx_width_chr
	sub.w	d0,d1
.f:	move.w	d1,d0
	rts

; a0 = text (68030) printed at the position of the current context. Modifies d0-d1/a0-a1.
ts_print:
	clr.w	txt_output
	bra	txt_printf

; d0.w = descriptor (DGROUP), d1-d4.w = x0, y0, x1, y1 : its rectangle
ts_rect:
	movem.l	d5/a0,-(sp)
	moveq	#0,d5
	move.w	d0,d5
	lea	4(a5,d5.l),a0
	move.w	d1,(a0)+
	move.w	d2,(a0)+
	move.w	d3,(a0)+
	move.w	d4,(a0)
	movem.l	(sp)+,d5/a0
	rts

; d0.w = descriptor (DGROUP) <- d1.w (DGROUP), 16 bytes
ts_copy_desc:
	moveq	#0,d2
	move.w	d0,d2
	moveq	#0,d3
	move.w	d1,d3
	move.l	(a5,d3.l),(a5,d2.l)
	move.l	4(a5,d3.l),4(a5,d2.l)
	move.l	8(a5,d3.l),8(a5,d2.l)
	move.l	12(a5,d3.l),12(a5,d2.l)
	rts

; 0x40da3(' ') : a space in the colours swapped (a block), one pixel right of the position
ts_cursor:
	movem.l	d0-d3/a0-a2,-(sp)
	bsr	tx_ctx
	move.w	2(a1),-(sp)
	move.b	$b(a1),-(sp)
	addq.w	#1,2(a1)
	move.b	$a(a1),$b(a1)
	lea	.sp(pc),a0
	bsr	ts_print
	bsr	tx_ctx
	move.b	(sp)+,$b(a1)
	move.w	(sp)+,2(a1)
	movem.l	(sp)+,d0-d3/a0-a2
	rts
.sp:	dc.b	" ",0
	even

; d0.b = character, d1.w = x : its rectangle at (x, y of the context) filled with colour 2 (0x40e17)
ts_rub:
	movem.l	d0-d5/a0-a2,-(sp)
	move.w	d1,d4
	bsr	tx_width_chr
	move.w	d0,d5			; width
	bsr	ts_ctx_h		; a1 = context, d0 = height
	move.w	d0,d3
	move.w	(a1),d1
	move.w	#TS_WORK_DESC,d0
	movem.l	d3/a1,-(sp)
	bsr	ts_copy_desc
	movem.l	(sp)+,d3/a1
	move.w	d3,-(sp)
	move.w	d4,d1			; x0
	move.w	4(a1),d2		; y0
	move.w	d1,d3
	add.w	d5,d3
	subq.w	#1,d3			; x1
	move.w	d2,d4
	add.w	(sp)+,d4
	subq.w	#1,d4			; y1
	move.l	a1,-(sp)
	move.w	#TS_WORK_DESC,d0
	bsr	ts_rect
	move.l	(sp)+,a1
	move.w	#TS_WORK_DESC,d0
	move.b	$b(a1),d1
	bsr	m_fill
	movem.l	(sp)+,d0-d5/a0-a2
	rts

; 0x40df6(' ') : the cursor rubbed out (one pixel right of the position)
ts_uncursor:
	movem.l	d0-d1/a0-a2,-(sp)
	bsr	tx_ctx
	move.w	2(a1),d1
	addq.w	#1,d1
	moveq	#' ',d0
	bsr	ts_rub
	movem.l	(sp)+,d0-d1/a0-a2
	rts

; 0x41116 : text area of the cockpit screen (300E = the screen cut to 301E, filled with 2E16), context
; 9DA0 (buffer A8A6, font 1, colours 2E22 / 2E16) on it, current
ts_41116:
	move.w	#TS_AREA,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	move.l	$301e(a5),TS_AREA+4(a5)
	move.l	$3022(a5),TS_AREA+8(a5)
	move.w	#TS_AREA,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$a8a6,TS_TEXT_CTX+$c(a5)
	move.w	#$a8a6,TS_TEXT_CTX+$e(a5)
	clr.b	$a8a6(a5)
	lea	TS_TEXT_CTX(a5),a0
	moveq	#1,d0
	move.b	$2e22(a5),d1
	move.b	$2e16(a5),d2
	bsr	F_74e5
	move.w	#TS_AREA,TS_TEXT_CTX(a5)
	move.b	TS_TEXT_CTX+$b(a5),d1	; (0x408c0 : filled with colour 2, 2E16 if FF)
	cmp.b	#$ff,d1
	bne.s	.f
	move.b	$2e16(a5),d1
.f:	move.w	#TS_AREA,d0
	bra	m_fill

; field d0.w (DGROUP) emptied, then its editing started (13 characters at most : le_start)
ts_edit_start:
	moveq	#0,d1
	move.w	d0,d1
	clr.b	(a5,d1.l)
	moveq	#$d,d1
	moveq	#0,d2
; d0.w = field (DGROUP), d1.w = characters at most, d2.w = mode (1 : upper case, 2 : digits only) :
; its editing started from its text (0x40e8a) : the line cut to its place, filled with colour 2 (2E16
; if FF), the text and the cursor
le_start:
	ENTER
	move.w	d0,tsn_field
	move.w	d1,tsn_max
	move.w	d2,tsn_mode
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a0
	lea	tsn_buf,a1
	moveq	#-1,d1
.t:	addq.w	#1,d1
	move.b	(a0)+,(a1)+
	bne.s	.t
	move.w	d1,tsn_len
	bsr	tx_ctx
	move.b	$b(a1),tsn_b0
	cmp.b	#$ff,$b(a1)
	bne.s	.b
	move.b	$2e16(a5),$b(a1)
.b:	move.w	2(a1),tsn_x
	move.w	4(a1),tsn_y
	move.w	(a1),tsn_desc
	move.w	#TS_EDIT_DESC,d0
	move.w	(a1),d1
	bsr	ts_copy_desc
	move.w	#TS_EDIT_DESC,(a1)
	lea	tsn_buf,a0		; (x, y, x + width of the text, y + height)
	bsr	ts_text_width
	move.w	d0,d3
	add.w	tsn_x,d3
	bsr	ts_ctx_h
	move.w	tsn_x,d1
	move.w	tsn_y,d2
	move.w	d2,d4
	add.w	d0,d4
	move.w	#TS_EDIT_DESC,d0
	bsr	ts_rect
	bsr	tx_ctx
	move.w	#TS_EDIT_DESC,d0
	move.b	$b(a1),d1
	bsr	m_fill
	moveq	#0,d0
	move.w	tsn_desc,d0
	move.w	8(a5,d0.l),TS_EDIT_DESC+8(a5)
	lea	tsn_buf,a0
	bsr	ts_print
	bsr	ts_cursor
	LEAVE

; d0.w = prompt (DGROUP), d1.w = y, d2.w = field (DGROUP) : prompt at (x0 + 10, y), left aligned, then
; the field edited (0x410cf)
ts_field:
	movem.l	d2-d4,-(sp)
	move.w	d0,d3
	move.w	d1,d4
	clr.b	TS_TEXT_CTX+$10(a5)
	bsr	tx_ctx			; (modifies d0-d1)
	move.w	TS_AREA+4(a5),d2
	add.w	#$a,d2
	move.w	d2,2(a1)
	move.w	d4,4(a1)
	moveq	#0,d1
	move.w	d3,d1
	lea	(a5,d1.l),a0
	bsr	ts_print
	movem.l	(sp)+,d2-d4
	move.w	d2,d0
	bra	ts_edit_start

; the name entry started : area cleared, "CONGRATULATIONS!..." centred from its top + 2, last name
; field (13 characters, in [C240])
ts_ne_start:
	ENTER
	bsr	ts_41116
	bsr	tx_ctx
	move.w	TS_AREA+4(a5),2(a1)
	move.w	TS_AREA+6(a5),d0
	addq.w	#2,d0
	move.w	d0,4(a1)
	move.b	#2,TS_TEXT_CTX+$10(a5)
	move.w	#TS_CONGRATS,d0
	bsr	ch_ds
	bsr	txt_buffer
	move.w	#$30ab,d0		; "%P"
	bsr	ch_ds
	bsr	txt_buffer
	clr.w	tsn_which
	move.w	TS_TEXT_CTX+4(a5),d1
	addq.w	#2,d1
	move.w	#TS_LAST_NAME,d0
	move.w	$c240(a5),d2
	bsr	ts_field
	LEAVE

; --- the TrainSim asked at the bar (0x419ee without 3004) --------------------------------------------------
; The choice of the enemy (0x415d2), a scene (scene_play) : the cockpit, "SELECT ENEMY" (31B3) in its text area, the 4
; ships of the TrainSim (files 0x1F-0x22 : SHIPTYPE.V09-V12, images 0 and 2 at their place), the mouse at (160, 100)
TS_SELECT	equ	$31b3
ts_sel_start:
	ENTER
	move.w	#C_SCREEN,d0
	moveq	#0,d1
	bsr	m_fill
	move.b	$9d64(a5),d1
	ext.w	d1
	handle	d1,#0,d2
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d3
	move.w	#C_SCREEN,d4
	bsr	bar_image
	bsr	ts_41116
	bsr	tx_ctx
	move.w	TS_AREA+4(a5),2(a1)
	move.w	TS_AREA+6(a5),d0
	add.w	#$1e,d0
	move.w	d0,4(a1)
	move.b	#2,TS_TEXT_CTX+$10(a5)
	move.w	#TS_SELECT,d0
	bsr	ch_ds
	bsr	txt_buffer
	moveq	#0,d6
.l:	lea	.places(pc),a0
	move.w	d6,d0
	lsl.w	#2,d0
	move.w	(a0,d0.w),d4			; x
	move.w	2(a0,d0.w),d5			; y
	moveq	#$1f,d1
	add.w	d6,d1
	handle	d1,#TS_SEL_BLOCK,d2
	move.l	d2,d7
	move.w	d4,d0
	move.w	d5,d1
	movem.l	d4-d5,-(sp)
	moveq	#0,d3
	move.w	#TS_AREA,d4
	bsr	bar_image
	movem.l	(sp),d4-d5
	move.w	d4,d0
	move.w	d5,d1
	move.l	d7,d2
	moveq	#2,d3
	move.w	#TS_AREA,d4
	bsr	bar_image
	move.l	d7,p_img			; its zone : image 0's rectangle at its place
	clr.w	p_idx
	bsr	image_extents			; (d2 right, d3 left, d4 top, d5 bottom)
	move.w	d4,d7
	move.w	d5,d0
	movem.l	(sp)+,d4-d5
	lea	ts_sel_zones,a0
	move.w	d6,d1
	lsl.w	#3,d1
	add.w	d1,a0
	move.w	d4,d1
	sub.w	d3,d1
	move.w	d1,(a0)+
	move.w	d5,d1
	sub.w	d7,d1
	move.w	d1,(a0)+
	move.w	d4,d1
	add.w	d2,d1
	move.w	d1,(a0)+
	add.w	d5,d0
	move.w	d0,(a0)
	addq.w	#1,d6
	cmp.w	#4,d6
	blt	.l
	move.w	#160,$84ee(a5)
	move.w	#100,$84f0(a5)
	clr.w	bar_cursor
	moveq	#0,d0
	LEAVE
.places:	dc.w	66,49,75,89,243,49,246,89	; (0x138:5 : the corners of the area, for these images)
; a step, a move of the mouse : nothing
ts_sel_none:
	moveq	#0,d0
	rts
; d0.w = x, d1.w = y -> d0.w = the ship there (0-3), or -1
ts_sel_click:
	lea	ts_sel_zones,a0
	moveq	#0,d2
.l:	cmp.w	(a0),d0
	blt.s	.n
	cmp.w	4(a0),d0
	bgt.s	.n
	cmp.w	2(a0),d1
	blt.s	.n
	cmp.w	6(a0),d1
	bgt.s	.n
	move.w	d2,d0
	rts
.n:	addq.l	#8,a0
	addq.w	#1,d2
	cmp.w	#4,d2
	blt.s	.l
	moveq	#-1,d0
	rts

; The end of a TrainSim asked at the bar (0x4120e without 3004) : the text area, d0.w = the place (-1 : none) :
; "... YOU HAVE SCORE NUMBER >>>> n <<<< ..." (3113), else "> SORRY < ... YOUR SCORE IS ONLY s0 ..." (3157)
TS_RANK		equ	$3113
TS_SORRY	equ	$3157
TS_TEXT		equ	$FCA0		; (the original : a local)
ts_score_text:
	ENTER
	move.w	d0,d6
	bsr	ts_41116
	bsr	tx_ctx
	move.w	TS_AREA+4(a5),2(a1)
	move.w	TS_AREA+6(a5),d0
	addq.w	#2,d0
	move.w	d0,4(a1)
	move.b	#2,TS_TEXT_CTX+$10(a5)
	move.l	$9d98(a5),d1			; the score
	lea	TS_SORRY(a5),a0
	tst.w	d6
	bmi.s	.f
	moveq	#0,d1				; the place, from 1
	move.w	d6,d1
	addq.l	#1,d1
	lea	TS_RANK(a5),a0
.f:	lea	TS_TEXT(a5),a1
.c:	move.b	(a0)+,d0
	beq.s	.e
	cmp.b	#'%',d0
	beq.s	.pc
	move.b	d0,(a1)+
	bra.s	.c
.pc:	move.b	(a0)+,d0			; (%d, %ld : the number)
	cmp.b	#'l',d0
	bne.s	.pd
	addq.l	#1,a0
.pd:	move.l	d1,d0
	moveq	#0,d2
.dv:	moveq	#0,d3
	divul.l	#10,d3:d0
	add.b	#'0',d3
	move.b	d3,-(sp)
	addq.w	#1,d2
	tst.l	d0
	bne.s	.dv
	subq.w	#1,d2
.dg:	move.b	(sp)+,(a1)+
	dbra	d2,.dg
	bra.s	.c
.e:	clr.b	(a1)
	move.w	#TS_TEXT,d0
	bsr	ch_ds
	bsr	txt_buffer
	move.w	#$30ab,d0			; "%P"
	bsr	ch_ds
	bsr	txt_buffer
	moveq	#0,d0
	LEAVE

; d0.b = key (ASCII) : one key of the name entry : the line editor (le_key) ; Enter : the callsign field
; next ; Escape : field emptied, edited again -> d0.w = 1 when both fields are done, else 0
ts_ne_key:
	ENTER
	bsr	le_key
	cmp.w	#2,d0
	beq.s	.esc
	tst.w	d0
	beq.s	.no
	tst.w	tsn_which
	bne	.done
	move.w	#1,tsn_which		; the callsign
	move.w	TS_TEXT_CTX+4(a5),d1
	add.w	#$a,d1
	move.w	#TS_CALLSIGN,d0
	move.w	$c240(a5),d2
	add.w	#$e,d2
	bsr	ts_field
	bra.s	.no
.esc:	move.w	tsn_field,d0
	bsr	ts_edit_start
.no:	moveq	#0,d0
	LEAVE
.done:	moveq	#1,d0
	LEAVE

; d0.b = key (ASCII) : one key of the line editor (0x40e8a ; Enter, the text not empty : field written,
; the context put back -> 1 ; Escape, the text not empty : the context's descriptor put back -> 2 ;
; Backspace ; characters : alphanumeric (C type table 8573), a space but not first, tsn_max at most ;
; mode 1 : upper case, 2 : digits only) -> d0.w = 0, or 1, 2
le_key:
	ENTER
	and.w	#$ff,d0
	move.w	d0,d7
	bsr	tx_ctx
	cmp.w	#$0d,d7			; Enter
	bne	.esc
	tst.w	tsn_len
	beq	.no
	bsr	ts_uncursor
	moveq	#0,d0
	move.w	tsn_field,d0
	lea	(a5,d0.l),a1
	lea	tsn_buf,a0
.cp:	move.b	(a0)+,(a1)+
	bne.s	.cp
	bsr	tx_ctx
	move.w	tsn_desc,(a1)
	move.b	tsn_b0,$b(a1)
	moveq	#1,d0
	LEAVE
.esc:	cmp.w	#$1b,d7			; Escape
	bne.s	.bs
	tst.w	tsn_len
	beq	.no
	bsr	ts_uncursor
	bsr	tx_ctx
	move.w	tsn_desc,(a1)
	moveq	#2,d0
	LEAVE
.bs:	cmp.w	#8,d7			; Backspace
	bne	.ch
	tst.w	tsn_len
	beq	.no
	bsr	ts_uncursor
	lea	tsn_buf,a0		; (0xcc53 : the last character's rectangle rubbed out)
	bsr	ts_text_width
	move.w	d0,d4
	lea	tsn_buf,a0
	move.w	tsn_len,d0
	move.b	-1(a0,d0.w),d0
	bsr	tx_width_chr
	move.w	d0,d5
	move.w	TS_EDIT_DESC+4(a5),d1
	add.w	d4,d1
	sub.w	d5,d1
	move.w	d1,-(sp)
	bsr	ts_ctx_h
	move.w	d0,d6
	move.w	#TS_WORK_DESC,d0
	move.w	(a1),d1
	bsr	ts_copy_desc
	bsr	tx_ctx
	move.w	(sp)+,d1
	move.w	4(a1),d2
	move.w	d1,d3
	add.w	d5,d3
	subq.w	#1,d3
	move.w	d2,d4
	add.w	d6,d4
	subq.w	#1,d4
	move.w	#TS_WORK_DESC,d0
	bsr	ts_rect
	bsr	tx_ctx
	move.w	#TS_WORK_DESC,d0
	move.b	$b(a1),d1
	bsr	m_fill
	bsr	tx_ctx
	sub.w	d5,2(a1)
	bsr	ts_cursor
	subq.w	#1,tsn_len
	lea	tsn_buf,a0
	move.w	tsn_len,d0
	clr.b	(a0,d0.w)
	bra	.no
.ch:	move.w	tsn_len,d0
	cmp.w	tsn_max,d0
	bge	.no
	move.b	$8573(a5,d7.w),d0
	and.b	#$e,d0
	bne.s	.ok
	cmp.w	#$20,d7
	bne	.no
	tst.w	tsn_len
	beq	.no
.ok:	cmp.w	#1,tsn_mode
	bne.s	.m2
	btst	#3,$8573(a5,d7.w)	; (upper case)
	beq.s	.ok2
	sub.w	#$20,d7
	bra.s	.ok2
.m2:	cmp.w	#2,tsn_mode
	bne.s	.ok2
	cmp.w	#'0',d7			; (digits only)
	blt	.no
	cmp.w	#'9',d7
	bgt	.no
.ok2:	bsr	ts_uncursor
	lea	tsn_buf,a0
	move.w	tsn_len,d0
	move.b	d7,(a0,d0.w)
	clr.b	1(a0,d0.w)
	addq.w	#1,tsn_len
	bsr	tx_ctx
	move.w	tsn_x,2(a1)
	move.w	tsn_y,4(a1)
	lea	tsn_buf,a0
	bsr	ts_print
	bsr	ts_cursor
.no:	moveq	#0,d0
	LEAVE

; --- high score screen (0x412d2) ------------------------------------------------------------------
TS_TABLE_CTX	equ	$9DD0
TS_TABLE_DESC	equ	$9E02
TS_STRIP	equ	$9DE2
TS_SCORE_TEXT	equ	$FCA0		; (the original : a local of 0x412d2)

; d0.w = entry k -> d0.l = its pilot's name (DGROUP offset ; <= 8 : callsign 9920 + 0x26 id, else
; [3027 + 2 id]) (0x40a1f)
ts_name:
	mulu	#5,d0
	move.b	TS_TABLE(a5,d0.l),d0
	ext.w	d0
	cmp.w	#8,d0
	bgt.s	.o
	mulu	#$26,d0
	add.w	#$9920,d0
	and.l	#$ffff,d0
	rts
.o:	add.w	d0,d0
	move.w	$3027(a5,d0.w),d0
	and.l	#$ffff,d0
	rts

; screen cleared (0), the TrainSim cockpit (file [9D64] block 0) ; context 9DA0 ; strip "SQUADRON:
; TRAINSIM" : width (rounded up to 8, + 8) and height (font + 2) in 3016 / 3018, place 9DE6..9DEC (x
; centred, even ; y 0x1D + 0xae23(0x4E), bottom at most 0x6D) ; table : context 9DD0 (font 1) on 9E02 =
; the screen cut to 301E (0x412d2 until its wait)
ts_hs_start:
	ENTER
	move.w	#C_SCREEN,d0
	moveq	#0,d1
	bsr	m_fill
	move.b	$9d64(a5),d1
	ext.w	d1
	handle	d1,#0,d2
	move.l	d2,tsh_cockpit
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d3
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	clr.w	p_x
	clr.w	p_y
	move.l	d2,p_img
	clr.w	p_idx
	bsr	tm_image
	lea	TS_TEXT_CTX(a5),a0
	moveq	#1,d0
	move.b	$2e22(a5),d1
	move.b	$2e16(a5),d2
	bsr	F_74e5
	move.w	#$a8a6,TS_TEXT_CTX+$c(a5)
	move.w	#$a8a6,TS_TEXT_CTX+$e(a5)
	clr.b	$a8a6(a5)
	lea	$3026(a5),a0		; "SQUADRON: TRAINSIM"
	bsr	ts_text_width
	and.w	#$fff8,d0
	addq.w	#8,d0
	move.w	d0,d6			; w
	move.w	d0,TS_AREA+8(a5)
	bsr	ts_ctx_h
	move.w	d0,d7			; h
	addq.w	#2,d0
	move.w	d0,TS_AREA+$a(a5)
	move.w	#TS_STRIP,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	move.l	$301e(a5),TS_STRIP+4(a5)
	move.l	$3022(a5),TS_STRIP+8(a5)
	move.w	#TS_STRIP,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	d6,d0
	ext.l	d0
	divs	#2,d0
	move.w	#$a0,d1
	sub.w	d0,d1
	and.w	#$fffe,d1
	move.w	d1,TS_STRIP+4(a5)
	add.w	d6,d1
	move.w	d1,TS_STRIP+8(a5)
	moveq	#$4e,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	#$1d,d0
	move.w	d0,TS_STRIP+6(a5)
	add.w	d7,d0
	addq.w	#2,d0
	cmp.w	#$6d,d0
	ble.s	.y
	moveq	#$6d,d0
.y:	move.w	d0,TS_STRIP+$a(a5)
	lea	TS_TABLE_CTX(a5),a0
	moveq	#1,d0
	move.b	$2e22(a5),d1
	move.b	$2e16(a5),d2
	bsr	F_74e5
	move.w	#TS_TABLE_DESC,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	move.l	$301e(a5),TS_TABLE_DESC+4(a5)
	move.l	$3022(a5),TS_TABLE_DESC+8(a5)
	move.w	#$9df2,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	move.l	$301e(a5),$9df6(a5)
	move.l	$3022(a5),$9dfa(a5)
	move.w	#TS_TABLE_DESC,TS_TABLE_CTX(a5)
	move.w	#$a8a6,TS_TABLE_CTX+$c(a5)
	move.w	#TS_TABLE_CTX,TX_CTX(a5)
	move.w	#$a8a6,TS_TABLE_CTX+$e(a5)
	clr.b	$a8a6(a5)
	addq.w	#3,d7
	move.w	d7,tsh_line
	LEAVE

; 0x408e8, shown part : the area filled with 2E16, the table drawn (title centred, the entries : number,
; name, score + "0")
ts_hs_table:
	ENTER
	move.b	TS_TABLE_CTX+$b(a5),d1
	cmp.b	#$ff,d1
	bne.s	.c
	move.b	$2e16(a5),d1
.c:	move.w	#TS_TABLE_DESC,d0
	bsr	m_fill
	move.w	#TS_TABLE_CTX,TX_CTX(a5)
	move.w	$301e(a5),TS_TABLE_CTX+2(a5)
	move.w	$3020(a5),d0
	addq.w	#1,d0
	move.w	d0,TS_TABLE_CTX+4(a5)
	clr.b	TS_TABLE_CTX+$10(a5)
	lea	txt_args,a1
	move.l	#2,(a1)
	move.w	#$318e,d0		; "%JHIGH SCORES%P"
	bsr	ch_ds
	bsr	txt_buffer
	clr.b	TS_TABLE_CTX+$10(a5)
	moveq	#0,d4			; k
.k:	move.w	d4,d0
	mulu	#5,d0
	cmp.b	#$ff,TS_TABLE(a5,d0.l)
	beq	.n
	move.w	TS_TABLE_CTX+$c(a5),d0	; (0xccfe)
	move.w	d0,TS_TABLE_CTX+$e(a5)
	and.l	#$ffff,d0
	clr.b	(a5,d0.l)
	move.w	d4,d0
	bsr	ts_score
	bsr	disp_ld			; "%0ld" -> TS_SCORE_TEXT
	lea	TS_SCORE_TEXT(a5),a1
.s:	move.b	(a0)+,(a1)+
	bne.s	.s
	lea	txt_args,a1
	moveq	#0,d0
	move.w	$301e(a5),d0
	add.w	#$a,d0
	move.l	d0,(a1)+
	move.w	d4,d0
	addq.w	#1,d0
	mulu	tsh_line,d0
	add.w	$3020(a5),d0
	addq.w	#1,d0
	and.l	#$ffff,d0
	move.l	d0,(a1)+
	moveq	#0,d0
	move.w	d4,d0
	addq.w	#1,d0
	move.l	d0,(a1)+
	move.w	d4,d0
	bsr	ts_name
	move.l	d0,(a1)+
	moveq	#0,d0
	move.w	$301e(a5),d0
	add.w	#$96,d0
	move.l	d0,(a1)+
	move.l	#TS_SCORE_TEXT,(a1)+
	move.w	#$31a3,d0		; "%X%Y%d. %s%X%s0"
	bsr	ch_ds
	bsr	ts_print
.n:	addq.w	#1,d4
	cmp.w	#6,d4
	blt	.k
	LEAVE

; 0x40955, start : the area filled with 2E16, the strip from y 0x6D
ts_hs_scroll_start:
	move.w	#TS_TABLE_DESC,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	bsr	ts_ctx_h
	add.w	#$6d+2,d0
	move.w	#$6d,TS_STRIP+6(a5)
	move.w	d0,TS_STRIP+$a(a5)
	rts

; a step (every 3 ticks) : the strip one line up, drawn cut to the area (its background over its
; last line) -> d0.w = 0 once it has left the area, else 1
ts_hs_scroll_step:
	ENTER
	subq.w	#1,TS_STRIP+6(a5)
	subq.w	#1,TS_STRIP+$a(a5)
	lea	TS_STRIP+4(a5),a2
	move.w	(a2),d1			; x0 = max(sx0, ax0)...
	cmp.w	$301e(a5),d1
	bge.s	.a
	move.w	$301e(a5),d1
.a:	move.w	2(a2),d2
	cmp.w	$3020(a5),d2
	bge.s	.b
	move.w	$3020(a5),d2
.b:	move.w	4(a2),d3
	cmp.w	$3022(a5),d3
	ble.s	.c
	move.w	$3022(a5),d3
.c:	move.w	6(a2),d4
	cmp.w	$3024(a5),d4
	ble.s	.d
	move.w	$3024(a5),d4
.d:	move.w	4(a2),d0		; (no common part : done)
	cmp.w	$301e(a5),d0
	blt	.out
	move.w	(a2),d0
	cmp.w	$3022(a5),d0
	bgt	.out
	move.w	6(a2),d0
	cmp.w	$3020(a5),d0
	blt	.out
	move.w	2(a2),d0
	cmp.w	$3024(a5),d0
	bgt	.out
	movem.w	d1-d4,-(sp)
	move.w	#TS_WORK_DESC,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	movem.w	(sp)+,d1-d4
	move.w	#TS_WORK_DESC,d0
	bsr	ts_rect
	move.w	#TS_WORK_DESC,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#TS_TEXT_CTX,TX_CTX(a5)
	move.w	#TS_WORK_DESC,TS_TEXT_CTX(a5)
	move.w	TS_STRIP+4(a5),TS_TEXT_CTX+2(a5)
	move.w	TS_STRIP+6(a5),d0
	addq.w	#1,d0
	move.w	d0,TS_TEXT_CTX+4(a5)
	lea	$3026(a5),a0		; "SQUADRON: TRAINSIM"
	bsr	ts_print
	move.w	#TS_AREA,TS_TEXT_CTX(a5)
	moveq	#1,d0
	LEAVE
.out:	moveq	#0,d0
	LEAVE

	section	bss
ts_sel_zones:	ds.w	4*4		; the choice of the enemy
tsn_buf:	ds.b	18		; line editor (name entry, the saved games' names) : the edited text
tsn_len:	ds.w	1		; its length
tsn_field:	ds.w	1		; field (DGROUP)
tsn_which:	ds.w	1		; 0 : last name, 1 : callsign
tsn_x:		ds.w	1		; position of the edited text
tsn_y:		ds.w	1
tsn_desc:	ds.w	1		; descriptor of the context, put back at the end
tsn_b0:		ds.b	1		; its colour 2, put back at the end
	even
tsn_max:	ds.w	1		; characters at most
tsn_mode:	ds.w	1		; 1 : upper case, 2 : digits only
	even
tsh_cockpit:	ds.l	1		; high score screen : TrainSim cockpit (images)
tsh_line:	ds.w	1		; height of a line of the table
	section	text
