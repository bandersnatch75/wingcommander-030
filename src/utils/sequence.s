; sequence.s - the kit's measures one after the other, unattended (folder WC\ of the kit ; test V48 of
; docs/hardware-tests.md) : RESULTS.TXT gets the machine (processor, CT60, fast memory, monitor),
; then for each program its name and its exit message (each one launched with the command line
; RESULTS.TXT : falcon.i adds its message to the file and awaits no key). A key at the end : desktop.

	section	text

start:	move.l	4(sp),a5
	lea	stack_top,sp
	move.l	$0c(a5),d0		; Mshrink : the rest of the memory for the programs
	add.l	$14(a5),d0
	add.l	$1c(a5),d0
	add.l	#$100,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp

	clr.l	-(sp)			; the cookies (supervisor)
	move.w	#$20,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,-(sp)
	move.l	$5a0.w,d0
	beq.s	.cend
	move.l	d0,a0
.ck:	move.l	(a0)+,d0
	beq.s	.cend
	move.l	(a0)+,d1
	cmp.l	#'_CPU',d0
	bne.s	.c1
	move.l	d1,cpu
.c1:	cmp.l	#'CT60',d0
	bne.s	.ck
	st	ct60
	bra.s	.ck
.cend:	move.w	#$20,-(sp)
	trap	#1
	addq.l	#6,sp

	lea	buf,a0			; the machine
	lea	t_head,a1
	bsr	copy
	move.l	cpu,d0
	add.l	#68000,d0
	bsr	utoa
	lea	t_ct60,a1
	tst.b	ct60
	bne.s	.m1
	lea	t_noct60,a1
.m1:	bsr	copy
	move.l	a0,a4
	move.w	#1,-(sp)		; Mxalloc(-1, 1) : the largest block of fast memory
	pea	-1.w
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	move.l	a4,a0
	tst.l	d0
	bpl.s	.m2
	moveq	#0,d0
.m2:	lsr.l	#8,d0
	lsr.l	#2,d0
	bsr	utoa
	lea	t_kb,a1
	bsr	copy
	move.l	a0,a4
	move.w	#89,-(sp)		; Mon_type
	trap	#14
	addq.l	#2,sp
	move.l	a4,a0
	and.w	#3,d0
	lsl.w	#2,d0
	lea	t_mons,a1
	move.l	(a1,d0.w),a1
	bsr	copy
	clr.b	(a0)

	clr.w	-(sp)			; RESULTS.TXT : new
	pea	t_file
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.fail
	move.w	d0,-(sp)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	lea	buf,a0
	bsr	append
	bsr	show

	lea	progs,a3		; each program
.p:	move.l	(a3)+,d0
	beq	.done
	move.l	d0,a5
	lea	buf,a0
	lea	t_sep,a1
	bsr	copy
	move.l	a5,a1
	bsr	copy
	lea	t_crlf,a1
	bsr	copy
	clr.b	(a0)
	lea	buf,a0
	bsr	append
	bsr	show
	clr.l	-(sp)			; Pexec(0, name, tail, environment of this one)
	pea	tail
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4b,-(sp)
	trap	#1
	lea	16(sp),sp
	tst.l	d0
	bpl.s	.p
	neg.l	d0			; not run : the error
	move.l	d0,d3
	lea	buf,a0
	lea	t_err,a1
	bsr	copy
	move.l	d3,d0
	bsr	utoa
	lea	t_crlf,a1
	bsr	copy
	clr.b	(a0)
	lea	buf,a0
	bsr	append
	bsr	show
	bra	.p

.done:	lea	t_done,a0
	bsr	show
	bra.s	.key
.fail:	lea	t_nofile,a0
	bsr	show
.key:	move.w	#7,-(sp)		; Crawcin
	trap	#1
	addq.l	#2,sp
	clr.w	-(sp)			; Pterm0
	trap	#1

; a0 = string -> the screen
show:	move.l	a0,-(sp)
	move.w	#9,-(sp)		; Cconws
	trap	#1
	addq.l	#6,sp
	rts

; a0 = string -> at the end of RESULTS.TXT
append:	move.l	a0,a4
	move.w	#1,-(sp)		; Fopen(RESULTS.TXT, write)
	pea	t_file
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,d3
	move.w	#2,-(sp)		; Fseek(0, h, end)
	move.w	d3,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	a4,a1
.l:	tst.b	(a1)+
	bne.s	.l
	sub.l	a4,a1
	subq.l	#1,a1
	move.l	a4,-(sp)		; Fwrite
	move.l	a1,-(sp)
	move.w	d3,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d3,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.f:	move.l	a4,a0
	rts

; a1 = string (0 at the end) -> a0 (advances a0)
copy:	move.b	(a1)+,(a0)+
	bne.s	copy
	subq.l	#1,a0
	rts

; d0.l -> decimal at a0 (advances a0)
utoa:	movem.l	d0-d1/a1,-(sp)
	lea	.tmp+12,a1
.d:	moveq	#0,d1
	divul.l	#10,d1:d0
	add.b	#'0',d1
	move.b	d1,-(a1)
	tst.l	d0
	bne.s	.d
.c:	move.b	(a1)+,(a0)+
	cmp.l	#.tmp+12,a1
	bne.s	.c
	movem.l	(sp)+,d0-d1/a1
	rts
.tmp:	ds.b	12

	section	data
; the programs, in this order (folder of SEQUENCE.PRG)
progs:	dc.l	n_volb,n_volb8,n_volmf,n_volmf8,n_bancmem,0
n_volb:	dc.b	"VOLB.PRG",0
n_volb8:	dc.b	"VOLB8.PRG",0
n_volmf:	dc.b	"VOLMF.PRG",0
n_volmf8:	dc.b	"VOLMF8.PRG",0
n_bancmem:	dc.b	"BANCMEM.PRG",0
t_mons:	dc.l	t_mono,t_rgb,t_vga,t_tv
tail:	dc.b	11,"RESULTS.TXT",0
t_file:	dc.b	"RESULTS.TXT",0
t_head:	dc.b	"SEQUENCE (Wing Commander, test V48)",13,10,"Processor ",0
t_ct60:	dc.b	", CT60 : yes, ",0
t_noct60:	dc.b	", CT60 : no, ",0
t_kb:	dc.b	" KB of fast memory, monitor ",0
t_mono:	dc.b	"mono",13,10,0
t_rgb:	dc.b	"RGB",13,10,0
t_vga:	dc.b	"VGA",13,10,0
t_tv:	dc.b	"TV",13,10,0
t_sep:	dc.b	13,10,"== ",0
t_crlf:	dc.b	13,10,0
t_err:	dc.b	"not run, error -",0
t_done:	dc.b	13,10,"Sequence done : bring back RESULTS.TXT (this folder). A key : desktop.",13,10,0
t_nofile:	dc.b	"SEQUENCE : cannot write RESULTS.TXT",13,10,0
	even

	section	bss
cpu:	ds.l	1
ct60:	ds.b	1
	even
buf:	ds.b	512
	ds.b	4096
stack_top:
