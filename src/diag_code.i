; diag_code.i - routines of the diagnosis (-DDIAG, see diag.i), taken from tempest-falcon :
; lines of VOLDIAG.TXT, traps on vectors 2 to 8 (bus error, address error, illegal
; instruction, division by zero, CHK, TRAPV, privilege) : EXCEPTION line (number, PC relative to
; `start` = position in a -L listing, faulty address of bus errors, SR), then a clean
; exit (keyboard ; falcon.i restores the video).

	ifd	DIAG
; a1 = text (0 at the end), d0.l = value -> a line of VOLDIAG.TXT. Keeps the registers.
diag_note:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	diag_line,a0
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	move.b	#' ',-1(a0)
	moveq	#8-1,d2
.h:	rol.l	#4,d0
	moveq	#15,d1
	and.w	d0,d1
	move.b	.chiffres(pc,d1.w),(a0)+
	dbra	d2,.h
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	move.l	a0,d6
	sub.l	#diag_line,d6
	move.w	#1,-(sp)		; Fopen(name, write)
	pea	diag_name
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bpl.s	.o
	clr.w	-(sp)			; missing : Fcreate
	pea	diag_name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
.o:	move.w	d0,d7
	move.w	#2,-(sp)		; Fseek(0, handle, from the end)
	move.w	d7,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	pea	diag_line		; Fwrite
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts
.chiffres:	dc.b	"0123456789ABCDEF"

; VOLDIAG.TXT emptied. Keeps the registers.
diag_clear:
	movem.l	d0-d2/a0-a2,-(sp)
	clr.w	-(sp)			; Fcreate (truncates)
	pea	diag_name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; d0.l = address shown by the Videl ($ff8201, $ff8203, $ff820d)
diag_videl:
	moveq	#0,d0
	move.b	$ffff8201.w,d0
	swap	d0
	move.b	$ffff8203.w,d0
	lsl.w	#8,d0
	move.b	$ffff820d.w,d0
	rts

; a0 = start, d1.l = bytes (multiple of 4) -> d0.l = sum of the longs. Keeps the registers.
diag_sum:
	movem.l	d1/a0,-(sp)
	moveq	#0,d0
	lsr.l	#2,d1
	beq.s	.f
.s:	add.l	(a0)+,d0
	subq.l	#1,d1
	bne.s	.s
.f:	movem.l	(sp)+,d1/a0
	rts

; Traps on vectors 2-8 (supervisor). diag_stack : stack at main's entry.
traps_set:
	movem.l	d0/a0-a2,-(sp)
	lea	8.w,a0
	lea	traps_old,a1
	lea	pieges,a2
	moveq	#7-1,d0
.p:	move.l	(a0),(a1)+
	move.l	a2,(a0)+
	addq.l	#4,a2			; (each entry : bsr.s + nop = 4 bytes)
	dbra	d0,.p
	move.w	#1,traps_active
	movem.l	(sp)+,d0/a0-a2
	rts
traps_restore:
	movem.l	d0/a0-a1,-(sp)
	tst.w	traps_active
	beq.s	.f
	lea	8.w,a0
	lea	traps_old,a1
	moveq	#7-1,d0
.r:	move.l	(a1)+,(a0)+
	dbra	d0,.r
	clr.w	traps_active
.f:	movem.l	(sp)+,d0/a0-a1
	rts
pieges:
	rept	7
	bsr.s	piege
	nop
	endr
piege:					; (sp) = return of the bsr (-> number), then the exception frame
	move.w	#$2700,sr
	move.l	(sp)+,d1
	sub.l	#pieges+2,d1
	lsr.l	#2,d1
	addq.l	#2,d1			; number of the vector
	moveq	#0,d2
	move.w	(sp),d2			; SR
	move.l	2(sp),d3		; PC
	moveq	#0,d4
	move.w	6(sp),d0		; format $a / $b (bus error) : faulty address at +$10
	lsr.w	#8,d0
	lsr.w	#4,d0
	cmp.w	#$a,d0
	blo.s	.a
	move.l	$10(sp),d4
.a:	move.l	diag_stack,sp
	bsr	traps_restore
	move.w	#$2300,sr
	NOTE	"EXCEPTION",d1
	sub.l	#start,d3
	NOTE	"  PC-start",d3
	NOTE	"  adresse",d4
	NOTE	"  SR",d2
	move.l	#msg_exception,exit_msg
	move.w	#1,exit_wait
	bsr	remove_ikbd
	rts				; (return from main : falcon.i restores the video)

	section	data
diag_name:	dc.b	"VOLDIAG.TXT",0
msg_exception:	dc.b	"Exception : voir VOLDIAG.TXT",13,10,0
	even
	section	bss
diag_line:	ds.b	128
diag_stack:	ds.l	1
traps_old:	ds.l	7
traps_active:	ds.w	1
	section	text
	endc
