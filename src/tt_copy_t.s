; tt_copy_t.s - TTCOPYT.PRG : the cost of show_screen on a TT (test T6) : 100 copies of the 320 x 200
; index screen into TT low, doubled lines then scanlines, on the same memory as WINGTT.PRG's screen
; (TT-RAM if there is some). The flight's measures do not call it (mesurer, flight_game.s). Hatari
; counts no bus stealing of the video on the ST-RAM : only a real TT decides. Result : MEASURE lines,
; in ms per copy, then a key.

SCR_SIZE	equ	320*200

	include	"falcon.i"

COPIES	equ	100

main:
	move.w	#1,exit_wait
	move.l	#tc_msg,exit_msg
	tst.w	machine_tt
	bne.s	.tt
	move.l	#tc_not_tt,exit_msg
	rts
.tt:	move.l	#SCR_SIZE,d0
	move.l	vga_margin,d1
	bsr	alloc_margin_tt
	beq.s	.mem
	move.l	d0,a5
	bsr	tc_time
	lea	tc_full,a0
	bsr	tc_print
	move.w	#1,tt_scanlines
	bsr	tc_time
	clr.w	tt_scanlines
	lea	tc_scan,a0
	bsr	tc_print
	rts
.mem:	move.l	#tc_no_mem,exit_msg
	rts

; a5 = the screen -> d0 = ticks of 200 Hz for COPIES copies
tc_time:
	bsr	vsync
	move.l	$4ba.w,d6
	move.w	#COPIES-1,d7
.l:	move.l	a5,a0
	bsr	show_screen
	dbra	d7,.l
	move.l	$4ba.w,d0
	sub.l	d6,d0
	rts

; d0 = ticks -> hundredths of ms per copy (5 ms a tick / COPIES = 5 hundredths), a0 = its text's end
tc_print:
	mulu	#5,d0
	moveq	#2-1,d1
.c:	divu	#10,d0			; the hundredths
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a0)
	clr.w	d0
	swap	d0
	dbra	d1,.c
	subq.l	#1,a0			; (the point)
	moveq	#3-1,d1
.u:	divu	#10,d0			; the ms
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a0)
	clr.w	d0
	swap	d0
	dbra	d1,.u
	rts

	section	data
tc_msg:	dc.b	"MEASURE show_screen, ms",13,10
	dc.b	"MEASURE doubled   000.00"
tc_full:
	dc.b	13,10
	dc.b	"MEASURE scanlines 000.00"
tc_scan:
	dc.b	13,10,0
tc_not_tt:	dc.b	"TTCOPYT : a TT only",13,10,0
tc_no_mem:	dc.b	"TTCOPYT : not enough memory",13,10,0
	even
