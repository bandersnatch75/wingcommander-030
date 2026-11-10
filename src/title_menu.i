; title_menu.i - title menu (second part of 0x3cb5a; model: tools-py/wc/title_menu.py): buttons of
; TITLE.VGA block 4 on a cleared screen, mouse cursor (ARROW.VGA block 0: image 1 over a button, 0
; elsewhere), choice by click, S, C, Enter or Space; Secret Missions without their files (9A8A = 0):
; a message until a key. Each routine is one step of the model (aff68 compares them); the
; interactive loop (mouse, keys, cursor on the shown screen) is in flight_game.s (title_menu). The
; attract demo before the menu and the joystick calibration reached from it are not done. To
; include after pilots.i, text.i and debriefing.i (F_74e5).

TM_BUTTONS	equ	$2797		; entries of 10 bytes: value, x0, y0, x1, y1 (zone); end -1
TM_SCREEN	equ	$9EA2
TM_WHOLE	equ	$A83C		; descriptor of the whole screen (0x3fd1b)
TM_START	equ	0		; button images, and the choice 0x3cb5a returns
TM_CONTINUE	equ	1
TM_SECRET	equ	2
TM_MESSAGE	equ	3		; (tm_event: Secret Missions without their files)
TM_SM1		equ	4		; (tm_sm_choose: Secret Missions 1)
TM_SM2		equ	5		; (tm_sm_choose: Secret Missions 2)
TM_CLICK	equ	2		; event kinds (0xe990)
TM_KEY		equ	3

	section	text

; d0.w = a saved game exists (0x37c7e) : entry of the menu : 27D1 = 1 (0x4a2df : a valid date, no
; effect), buttons (TITLE.VGA block 4), shown 0 1 2 or 0 2 (tm_shown), zones (0xd306 ; third entry cut
; when two buttons : 27AB = -1), screen cleared and buttons drawn, 8501 = the screen, mouse at
; (160, 100).
tm_start:
	ENTER
	move.w	#1,$27d1(a5)
	handle	#9,#4,d1
	move.l	d1,tm_block
	lea	tm_shown,a0
	move.l	#$00000002,(a0)		; images shown : (0, 2, -1)
	move.w	#-1,4(a0)
	move.w	#2,tm_count
	tst.w	d0
	beq.s	.z
	move.l	#$00000001,(a0)		; (0, 1, 2)
	move.w	#2,4(a0)
	move.w	#3,tm_count
.z:	moveq	#0,d7			; k
	lea	TM_BUTTONS+2(a5),a2
.k:	move.l	tm_block,p_img		; zone : rectangle of the image around (x, y)
	lea	tm_shown,a0
	move.w	d7,d0
	add.w	d0,d0
	move.w	(a0,d0.w),p_idx
	bsr	image_extents		; (d2 right, d3 left, d4 top, d5 bottom)
	move.w	(a2),d0			; x
	move.w	2(a2),d1		; y
	move.w	d0,d6
	sub.w	d3,d6
	move.w	d6,(a2)			; x - left
	move.w	d1,d6
	sub.w	d4,d6
	move.w	d6,2(a2)		; y - top
	add.w	d2,d0
	move.w	d0,4(a2)		; x + right
	add.w	d5,d1
	move.w	d1,6(a2)		; y + bottom
	lea	10(a2),a2
	addq.w	#1,d7
	cmp.w	tm_count,d7
	blt.s	.k
	cmp.w	#3,tm_count
	beq.s	.d
	move.w	#-1,TM_BUTTONS+20(a5)
.d:	bsr	tm_draw
	move.w	#TM_SCREEN,$8501(a5)
	move.w	#$a0,$84a4(a5)
	move.w	#$64,$84a6(a5)
	move.w	#$a0,$84ee(a5)
	move.w	#$64,$84f0(a5)
	LEAVE

; screen cleared (2E16), buttons drawn at their entries
tm_draw:
	move.w	#TM_SCREEN,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
; buttons drawn at their entries (into the screen 9EA2)
tm_buttons:
	movem.l	d4-d5/a2,-(sp)
	lea	TM_BUTTONS+2(a5),a2
	moveq	#0,d5
.l:	move.w	#TM_SCREEN,p_desc
	clr.w	p_dclip
	move.w	(a2),p_x
	move.w	2(a2),p_y
	move.l	tm_block,p_img
	move.w	d5,d0
	add.w	d0,d0
	lea	tm_shown,a0
	move.w	(a0,d0.w),p_idx
	bsr	tm_image
	lea	10(a2),a2
	addq.w	#1,d5
	cmp.w	tm_count,d5
	blt.s	.l
	movem.l	(sp)+,d4-d5/a2
	rts

; d0.w = x, d1.w = y -> d0.w = entry whose zone holds the point (bounds included : 0xd4f6), or -1
; (0x3693e). Modifies d1-d2/a0.
tm_under:
	lea	TM_BUTTONS(a5),a0
	moveq	#0,d2
.l:	cmp.w	#-1,(a0)
	beq.s	.n
	cmp.w	2(a0),d0
	blt.s	.s
	cmp.w	6(a0),d0
	bgt.s	.s
	cmp.w	4(a0),d1
	blt.s	.s
	cmp.w	8(a0),d1
	bgt.s	.s
	move.w	d2,d0
	rts
.s:	lea	10(a0),a0
	addq.w	#1,d2
	bra.s	.l
.n:	moveq	#-1,d0
	rts

; -> d0.w = cursor image (0x3cb0c) : the value of the entry under the mouse (1 on a button), else 0
tm_cursor:
	move.w	$84a4(a5),d0
	move.w	$84a6(a5),d1
	bsr	tm_under
	tst.w	d0
	bmi.s	.z
	mulu	#10,d0
	move.w	TM_BUTTONS(a5,d0.l),d0
	rts
.z:	moveq	#0,d0
	rts

; d0.w = kind, d1.w = key code, d2.w = x, d3.w = y (0xe990) -> d0.w = button chosen (TM_START,
; TM_CONTINUE, TM_SECRET), TM_MESSAGE (Secret Missions without their files : tm_message, then
; tm_redraw), or -1. Click, Enter, Space : the button under the mouse ; S : the first ; C : the
; second, when there are three ; other keys : nothing (0x7ba1).
tm_event:
	movem.l	d4,-(sp)
	moveq	#-1,d4
	cmp.w	#TM_KEY,d0
	bne.s	.c
	cmp.w	#$1f,d1			; S
	bne.s	.k1
	moveq	#0,d4
	bra.s	.t
.k1:	cmp.w	#$2e,d1			; C
	bne.s	.k2
	cmp.w	#3,tm_count
	bne.s	.no
	moveq	#1,d4
	bra.s	.t
.k2:	cmp.w	#$1c,d1			; Enter, Space : as a click
	beq.s	.u
	cmp.w	#$39,d1
	bne.s	.no
	bra.s	.u
.c:	cmp.w	#TM_CLICK,d0
	bne.s	.no
.u:	move.w	d2,d0
	move.w	d3,d1
	bsr	tm_under
	move.w	d0,d4
	bmi.s	.no
.t:	move.w	d4,d0
	add.w	d0,d0
	lea	tm_shown,a0
	move.w	(a0,d0.w),d0
	cmp.w	#TM_SECRET,d0
	bne.s	.f
	tst.w	$9a8a(a5)
	bne.s	.f
	moveq	#TM_MESSAGE,d0
	bra.s	.f
.no:	moveq	#-1,d0
.f:	movem.l	(sp)+,d4
	rts

; Secret Missions without their files : screen cleared, the text 2668 centred from y 30 in the
; context A890 (font 0, colours 2E17 / 2E16).
tm_message:
	ENTER
	move.w	#TM_WHOLE,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	lea	$a890(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e16(a5),d2
	bsr	F_74e5
	lea	$a890(a5),a0
	clr.w	2(a0)			; (0xd872, 0xd83e : x 0, y 30)
	move.w	#$1e,4(a0)
	move.b	#2,$a8a0(a5)
	lea	txt_args,a1
	move.l	#$2668,(a1)
	move.w	#$2b3c,d0		; "%s%P"
	bsr	ch_ds
	bsr	txt_buffer
	LEAVE

; after the message : screen cleared, buttons redrawn
tm_redraw:
	move.w	#TM_WHOLE,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	bra	tm_buttons

; end of the menu : buttons released, scene of the whole screen ; fade to 2E16, screen filled,
; palette restored (hook_fade : ej_fade).
tm_finish:
	clr.l	tm_block
	bra	ej_fade

; Secret Missions choice : screen cleared, "1 - Secret Missions 1" and "2 - Secret Missions 2"
; centred, context A890 (font 0, colours 2E17 / 2E16). Key 1, 2 or Esc in flight_game.s.
tm_sm_choose:
	ENTER
	move.w	#TM_WHOLE,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	lea	$a890(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e16(a5),d2
	bsr	F_74e5
	lea	$a890(a5),a0
	clr.w	2(a0)
	move.w	#70,4(a0)
	move.b	#2,$a8a0(a5)
	lea	txt_args,a1
	lea	.s1(pc),a0
	move.l	a0,d0
	bset	#31,d0
	move.l	d0,(a1)
	move.w	#$2b3c,d0
	bsr	ch_ds
	bsr	txt_buffer
	lea	$a890(a5),a0
	clr.w	2(a0)
	move.w	#100,4(a0)
	move.b	#2,$a8a0(a5)
	lea	txt_args,a1
	lea	.s2(pc),a0
	move.l	a0,d0
	bset	#31,d0
	move.l	d0,(a1)
	move.w	#$2b3c,d0
	bsr	ch_ds
	bsr	txt_buffer
	LEAVE
.s1:	dc.b	'1 - Secret Missions 1',0
	even
.s2:	dc.b	'2 - Secret Missions 2',0
	even

	section	bss
tm_block:	ds.l	1		; TITLE.VGA block 4 (the original : a local of 0x3cb5a)
tm_count:	ds.w	1		; buttons shown
tm_shown:	ds.w	3		; their images (0, 1, 2 or 0, 2, -1)
	section	text
