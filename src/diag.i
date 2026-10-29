; diag.i - diagnosis on a real machine (-DDIAG : VOLD.PRG ; docs/hardware-tests.md, V4), taken
; from tempest-falcon. Macro NOTE "text",value : appends the line "text XXXXXXXX" (value in
; hexadecimal) to VOLDIAG.TXT (current folder), opened then closed for each line : after a hang,
; the file shows the last step passed. Without DIAG, nothing. Keeps the registers ; value : no
; addressing through sp. Routines : diag_code.i.

NOTE	macro
	ifd	DIAG
	movem.l	d0/a1,-(sp)
	move.l	\2,d0
	lea	.dt\@,a1
	bsr	diag_note
	movem.l	(sp)+,d0/a1
	section	data
.dt\@:	dc.b	\1,0
	even
	section	text
	endc
	endm
