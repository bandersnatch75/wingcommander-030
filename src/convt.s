; convt.s - CONVT.PRG : test of the 68030 converter (convert.i) : the player's copy (WC.EXE, GAMEDAT\) ->
; CONV\*.DAT, compared to the bit with the Python tools by scripts/conv_test.sh. Plain GEMDOS, no video.

	section	text
start:
	move.l	4(sp),a5		; basepage : Mshrink
	lea	stack_top,sp
	move.l	$0c(a5),d0
	add.l	$14(a5),d0
	add.l	$1c(a5),d0
	add.l	#$100,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	pea	ct_t_start(pc)
	bsr	ct_print
	pea	ct_dir(pc)		; Dcreate("CONV") (already there : an error, without effect)
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp

	lea	ct_state,a0		; STATE.DAT
	bsr	cv_state
	tst.l	d0
	bne.s	.err
	lea	ct_n_state(pc),a0
	lea	ct_state,a1
	move.l	#$10000,d0
	bsr	ct_write
	pea	ct_t_ok(pc)
	bsr	ct_print
	bra.s	.end
.err:	move.l	d0,-(sp)
	bsr	ct_print
.end:	clr.w	-(sp)			; Pterm0
	trap	#1

; (sp) -> the text written (Cconws), the argument taken off
ct_print:
	move.l	4(sp),-(sp)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	(sp)+,(sp)
	rts

; a0 = name, a1 = data, d0.l = length : the file written
ct_write:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	d0,d6
	move.l	a1,a5
	clr.w	-(sp)			; Fcreate
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d7
	move.l	a5,-(sp)		; Fwrite
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts

ct_t_start:	dc.b	"CONVT : the 68030 converter",13,10,0
ct_t_ok:	dc.b	"CONVT : done",13,10,0
ct_dir:		dc.b	"CONV",0
ct_n_state:	dc.b	"CONV\STATE.DAT",0
	even

	include	"convert.i"

	section	bss
ct_state:	ds.b	$10000
		ds.b	4096
stack_top:
