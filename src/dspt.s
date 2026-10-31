; dspt.s - study of the DSP as a coprocessor (docs/dsp_geometry.md) : the cases of build/data/dspt.bin
; (tools-py/wc/test_geom.py case) are computed by src/geom.a56 (a round trip through the host port
; per case), then by flight.i (68030), time of each in ticks of 200 Hz ; everything is written to
; C:\DSPT.BIN (test_geom.py compare ; scripts/geom_test.sh).

	include	"falcon.i"

HOST_ISR	equ	$ffffa202	; the DSP's host port : bit 0 word received, bit 1 transmitter free
HOST_DATA	equ	$ffffa204	; (long : bytes 1-3 = the 24-bit word)

main:
	move.l	sp,dt_sp		; (a wait of the host port too long : back from main, dt_fail)
	cmp.w	#60,cpu_type		; (flight.i : 64 bits except on 68060)
	slo	flight_fast
	lea	state,a5
	bsr	flight_factors_ready
	clr.w	-(sp)			; Dsp_ExecBoot(loader) : DSP reset, then the binary of
	move.l	#512,-(sp)		;  geom.a56 through the host port, and type 3 (end) ; 512 words :
	pea	chargeur		;  the boot of the 56001 (TOS 4.04 does not pad, flight_game.s)
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	clr.b	$ffffa200.w		; (ICR : no interrupt of the host port on the 68030 side)
	move.b	#1,dt_stage
	lea	geom,a0
	move.w	#DSP_GEOM_WORDS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	dsp_write
	dbra	d1,.c
	moveq	#3,d0
	bsr	dsp_write
	moveq	#5,d0			; echo : is the program running ?
	bsr	dsp_write
	move.l	#$123456,d0
	bsr	dsp_write
	bsr	dsp_read
	ifd	HC_TEST			; (test of the host command : the message, then the end)
	bsr	dt_hcmd
	lea	dt_text,a0
	bsr	dt_hcout
	clr.b	(a0)
	move.l	#dt_text,exit_msg
	rts
	endc
	move.b	#2,dt_stage
	moveq	#4,d0			; tables of the factors
	bsr	dsp_write
	lea	tables,a0
	move.w	(a0)+,d1
	subq.w	#1,d1
.t:	move.l	(a0)+,d0
	bsr	dsp_write
	dbra	d1,.t
	; DSP : each batch
	move.b	#3,dt_stage
	lea	case,a4
	lea	out_buf,a3
	lea	tics,a2
	moveq	#1,d6			; operation
.batch:	move.l	(a4)+,d7		; number
	bne.s	.lot0
	move.l	a4,proj_case		; (then the batch of the projections)
	bra	.m68
.lot0:
	bsr	tic
	move.l	d0,(a2)
	bra.s	.s2
.s:	move.b	d6,dt_op
	move.l	d6,d0
	bsr	dsp_write
	move.l	(a4)+,d0
	bsr	ecrire32
	move.l	(a4)+,d0
	bsr	ecrire32
	cmp.w	#3,d6
	bne.s	.s1
	move.l	(a4),d0
	bsr	ecrire32
.s1:	addq.l	#4,a4
	bsr	dsp_read		; bits 24-31, then 0-23
	move.l	d0,d2
	lsl.l	#8,d2
	lsl.l	#8,d2
	lsl.l	#8,d2
	bsr	dsp_read
	or.l	d2,d0
	move.l	d0,(a3)+
.s2:	subq.l	#1,d7
	bpl.s	.s
	bsr	tic
	sub.l	(a2),d0
	move.l	d0,(a2)
	addq.l	#8,a2
	addq.w	#1,d6
	bra.s	.batch
	; 68030 : the same cases (flight.i)
.m68:	lea	case,a4
	lea	tics+4,a2
	moveq	#1,d6
.lot2:	move.l	(a4)+,d7
	beq	.scr
	bsr	tic
	move.l	d0,(a2)
	bra.s	.u2
.u:	movem.l	d6-d7/a2-a4,-(sp)
	cmp.w	#1,d6
	bne.s	.u0
	movem.l	(a4),d0-d1
	bsr	flight_fmul
	bra.s	.u1
.u0:	cmp.w	#2,d6
	bne.s	.u00
	movem.l	(a4),d0-d1
	bsr	flight_fdiv
	bra.s	.u1
.u00:	move.l	a4,a0
	bsr	flight_length
.u1:	movem.l	(sp)+,d6-d7/a2-a4
	move.l	d0,(a3)+
	lea	12(a4),a4
.u2:	subq.l	#1,d7
	bpl.s	.u
	bsr	tic
	sub.l	(a2),d0
	move.l	d0,(a2)
	addq.l	#8,a2
	addq.w	#1,d6
	bra.s	.lot2
	; benches : computation only on the DSP (command 6 : 1 000 times the batch's first case, 20 times), then
	; echo (20 000 round trips of a word)
.scr:	bsr	dt_compare		; (on the machine : DSP against 68030, differences per operation)
	move.b	#4,dt_stage
	move.l	a3,-(sp)
	lea	benches,a3
	lea	case,a4
	moveq	#1,d6
.b0:	move.l	(a4)+,d7
	beq	.b9
	bsr	tic
	move.l	d0,-(sp)
	moveq	#20-1,d5
.b1:	moveq	#6,d0
	bsr	dsp_write
	move.l	#1000,d0
	bsr	dsp_write
	move.l	d6,d0
	bsr	dsp_write
	move.l	(a4),d0
	bsr	ecrire32
	move.l	4(a4),d0
	bsr	ecrire32
	cmp.w	#3,d6
	bne.s	.b2
	move.l	8(a4),d0
	bsr	ecrire32
.b2:	bsr	dsp_read
	bsr	dsp_read
	dbra	d5,.b1
	bsr	tic
	sub.l	(sp)+,d0
	move.l	d0,(a3)+
	mulu.l	#12,d7
	add.l	d7,a4
	addq.w	#1,d6
	bra	.b0
.b9:	bsr	tic
	move.l	d0,-(sp)
	move.w	#20000-1,d5
.b3:	moveq	#5,d0
	bsr	dsp_write
	moveq	#0,d0
	bsr	dsp_write
	bsr	dsp_read
	dbra	d5,.b3
	bsr	tic
	sub.l	(sp)+,d0
	move.l	d0,(a3)+
	move.l	(sp)+,a3
	move.b	#5,dt_stage
	bsr	projections
	move.b	#6,dt_stage
	bsr	bench_proj
	move.l	tics,(a3)+
	move.l	tics+4,(a3)+
	move.l	tics+8,(a3)+
	move.l	tics+12,(a3)+
	move.l	tics+16,(a3)+
	move.l	tics+20,(a3)+
	move.l	benches,(a3)+
	move.l	benches+4,(a3)+
	move.l	benches+8,(a3)+
	move.l	benches+12,(a3)+
	lea	output_p,a0		; projections : 12 words per case, then the ticks
	move.l	proj_n,d0
	mulu.l	#12,d0
	bra.s	.p2
.p1:	move.l	(a0)+,(a3)+
.p2:	subq.l	#1,d0
	bpl.s	.p1
	move.l	proj_tics,(a3)+
	move.l	bproj_tics,(a3)+
	clr.w	-(sp)			; Fcreate("DSPT.BIN")
	pea	name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.over
	move.w	d0,d7
	pea	out_buf			; Fwrite
	move.l	a3,d0
	sub.l	#out_buf,d0
	move.l	d0,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	lea	dt_text,a0
.tx:	tst.b	(a0)+
	bne.s	.tx
	subq.l	#1,a0
	lea	dt_m9(pc),a1
	bsr	dt_str
.over:	move.l	#dt_text,exit_msg
	move.w	#1,exit_wait
	rts

; DSP results (out_buf : batches 1-3) against the 68030's (flight.i, after them) : "DSPT : op 1 n / ... diff"
dt_compare:
	movem.l	d0-d7/a0-a4,-(sp)
	lea	dt_text,a0
	lea	dt_m1(pc),a1
	bsr	dt_str
	lea	case,a4			; numbers of the batches (n, then n x 12 bytes)
	moveq	#0,d5			; total
	move.l	a4,a2
	moveq	#3-1,d1
.n:	move.l	(a2)+,d0
	beq.s	.n1
	add.l	d0,d5
	mulu.l	#12,d0
	add.l	d0,a2
.n1:	dbra	d1,.n
	lea	out_buf,a2		; DSP
	move.l	d5,d0
	lsl.l	#2,d0
	lea	(a2,d0.l),a3		; 68030
	moveq	#1,d6
.b:	move.l	(a4)+,d7
	beq.s	.f
	moveq	#0,d4			; differences
	move.l	d7,d3
	bra.s	.c2
.c:	cmpm.l	(a2)+,(a3)+
	beq.s	.c2
	addq.l	#1,d4
.c2:	subq.l	#1,d3
	bpl.s	.c
	mulu.l	#12,d7
	add.l	d7,a4
	lea	dt_m2(pc),a1
	bsr	dt_str
	move.l	d6,d0
	bsr	dt_dec
	move.b	#' ',(a0)+
	move.l	d4,d0
	bsr	dt_dec
	addq.w	#1,d6
	cmp.w	#3,d6
	bls.s	.b
.f:	lea	dt_m3(pc),a1
	bsr	dt_str
	clr.b	(a0)
	movem.l	(sp)+,d0-d7/a0-a4
	rts
dt_str:	move.b	(a1)+,(a0)+
	bne.s	dt_str
	subq.l	#1,a0
	rts
; d0.l -> decimal at a0
dt_dec:	movem.l	d1-d2,-(sp)
	moveq	#0,d2
.d:	divul.l	#10,d1:d0
	add.b	#'0',d1
	move.b	d1,-(sp)
	addq.w	#1,d2
	tst.l	d0
	bne.s	.d
	bra.s	.e2
.e:	move.b	(sp)+,(a0)+
.e2:	dbra	d2,.e
	movem.l	(sp)+,d1-d2
	rts
; host command : the DSP sends PC, SR, LC, r0 of the code it was running -> dt_hc (4 longs, -1 : none)
dt_hcmd:
	movem.l	d0-d2/a0,-(sp)
	lea	dt_hc,a0
	moveq	#8-1,d1
.c:	move.l	#-1,(a0)+
	dbra	d1,.c
.e:	btst	#0,$ffffa202.w		; (words left in the port : read first)
	beq.s	.g
	move.l	$ffffa204.w,d0
	bra.s	.e
.g:	move.b	#$92,$ffffa201.w	; CVR : HC, vector $12
	lea	dt_hc,a0
	moveq	#8-1,d1
.r:	move.l	#300000,d2
.w:	btst	#0,$ffffa202.w
	bne.s	.o
	subq.l	#1,d2
	bne.s	.w
	bra.s	.f
.o:	move.l	$ffffa204.w,d0
	and.l	#$ffffff,d0
	move.l	d0,(a0)+
	dbra	d1,.r
.f:	movem.l	(sp)+,d0-d2/a0
	rts
; d0.l -> 6 hexadecimal digits at a0
dt_hex:	movem.l	d1-d2,-(sp)
	moveq	#6-1,d1
	ror.l	#8,d0
	ror.l	#8,d0
	ror.l	#8,d0
.h:	rol.l	#4,d0
	moveq	#$f,d2
	and.w	d0,d2
	move.b	.d(pc,d2.w),(a0)+
	dbra	d1,.h
	movem.l	(sp)+,d1-d2
	rts
.d:	dc.b	"0123456789ABCDEF"
; " PC x SR x LC x R0 x" (dt_hc) at a0
dt_hcout:
	movem.l	d0/d1/a1-a2,-(sp)
	lea	dt_hc,a2
	lea	dt_m8(pc),a1
	moveq	#8-1,d1
.l:	bsr	dt_str
	move.l	(a2)+,d0
	bsr	dt_hex			; (dt_str : a1 left on the next name)
	dbra	d1,.l
	movem.l	(sp)+,d0/d1/a1-a2
	rts
dt_m8:	dc.b	13,10,"DSP PC ",0," SR ",0," LC ",0," R0 ",0,13,10,"LA ",0," SP ",0," R3 ",0," R7 ",0
	even
; a wait of the host port too long : message (stage, operation, words read, ISR, the DSP's PC), back from main
dt_fail:
	move.b	$ffffa202.w,d3
	bsr	dt_hcmd
	lea	dt_text,a0
.t:	tst.b	(a0)+			; (after the comparison's line, if there is one)
	bne.s	.t
	subq.l	#1,a0
	lea	dt_m4(pc),a1
	bsr	dt_str
	moveq	#0,d0
	move.b	dt_stage,d0
	bsr	dt_dec
	lea	dt_m5(pc),a1
	bsr	dt_str
	moveq	#0,d0
	move.b	dt_op,d0
	bsr	dt_dec
	lea	dt_m6(pc),a1
	bsr	dt_str
	move.l	dt_reads,d0
	bsr	dt_dec
	lea	dt_m7(pc),a1
	bsr	dt_str
	moveq	#0,d0
	move.b	d3,d0
	bsr	dt_dec
	bsr	dt_hcout
	clr.b	(a0)
	move.l	#dt_text,exit_msg
	move.w	#1,exit_wait
	move.l	dt_sp,sp
	rts
dt_m1:	dc.b	"DSPT :",0
dt_m2:	dc.b	" op ",0
dt_m3:	dc.b	" (differences DSP / 68030)",0
dt_m4:	dc.b	13,10,"DSPT : no answer, stage ",0
dt_m9:	dc.b	", DSPT.BIN written",13,10,0
dt_m5:	dc.b	", op ",0
dt_m6:	dc.b	", words read ",0
dt_m7:	dc.b	", ISR ",0
	even

; projections (command 7) : one object per case -> output_p (12 words per case), proj_tics
projections:
	move.l	a3,-(sp)
	move.l	proj_case,a4
	move.l	(a4)+,d7
	move.l	d7,proj_n
	lea	output_p,a3
	bsr	tic
	move.l	d0,proj_tics
	bra	.s2
.s:	moveq	#7,d0
	bsr	dsp_write
	moveq	#3+9-1,d5		; LIM, K, L16, camera
.e:	move.l	(a4)+,d0
	bsr	ecrire32
	dbra	d5,.e
	bsr	send_obj
	moveq	#-1,d0			; end of the turn
	and.l	#$ffffff,d0
	bsr	dsp_write
	move.l	a3,a1			; answer : state, then by its bits
	moveq	#12-1,d5
.z:	clr.l	(a1)+
	dbra	d5,.z
	bsr	dsp_read
	move.l	d0,(a3)+
	move.l	-24(a4),d6		; (type)
	bsr	words_rep
	bra.s	.l2
.l:	bsr	dsp_read
	move.l	d0,(a3)+
.l2:	dbra	d3,.l
	move.l	a1,a3
.s2:	subq.l	#1,d7
	bpl	.s
	bsr	tic
	sub.l	proj_tics,d0
	move.l	d0,proj_tics
	move.l	(sp)+,a3
	rts

; bench of the projection (command 9) : the first 50 cases, 200 times each on the DSP
bench_proj:
	movem.l	d3-d7/a3-a4,-(sp)
	move.l	proj_case,a4
	addq.l	#4,a4
	bsr	tic
	move.l	d0,bproj_tics
	moveq	#50-1,d7
.c:	moveq	#9,d0
	bsr	dsp_write
	move.l	#200,d0
	bsr	dsp_write
	moveq	#7,d0
	bsr	dsp_write
	moveq	#3+9-1,d5
.e:	move.l	(a4)+,d0
	bsr	ecrire32
	dbra	d5,.e
	move.l	(a4),d6		; type
	bsr	send_obj
	moveq	#-1,d0
	and.l	#$ffffff,d0
	bsr	dsp_write
	bsr	dsp_read		; state, then by its bits
	bsr	words_rep
	bra.s	.l2
.l:	bsr	dsp_read
.l2:	dbra	d3,.l
	dbra	d7,.c
	bsr	tic
	sub.l	bproj_tics,d0
	move.l	d0,bproj_tics
	movem.l	(sp)+,d3-d7/a3-a4
	rts

; object a4 (type, v (3), R = radius << 8, size) sent in the packed format ; a4 advanced by 6 longs
send_obj:
	movem.l	d1-d3,-(sp)
	move.l	(a4)+,d0		; type << 16 | size
	swap	d0
	clr.w	d0
	move.w	18(a4),d0
	bsr	dsp_write
	movem.l	(a4)+,d1-d3		; 24 low bits of v0, v1, v2, then their high bytes
	move.l	d1,d0
	bsr	dsp_write
	move.l	d2,d0
	bsr	dsp_write
	move.l	d3,d0
	bsr	dsp_write
	rol.l	#8,d1
	rol.l	#8,d2
	rol.l	#8,d3
	moveq	#0,d0
	move.b	d1,d0
	lsl.w	#8,d0
	move.b	d2,d0
	lsl.l	#8,d0
	move.b	d3,d0
	bsr	dsp_write
	move.l	(a4)+,d0		; radius (R >> 8)
	asr.l	#8,d0
	bsr	dsp_write
	addq.l	#4,a4			; (size : already sent)
	movem.l	(sp)+,d1-d3
	rts
; state d0, type d6 -> d3 = words of the answer after the state
words_rep:
	moveq	#0,d3
	btst	#1,d0
	beq.s	.a
	addq.w	#4,d3
.a:	btst	#0,d0
	beq.s	.f
	addq.w	#2,d3
	cmp.l	#4,d6
	bne.s	.f
	addq.w	#1,d3
.f:	rts

; d0 = ticks of 200 Hz
tic:	move.l	$4ba.w,d0
	rts

; 32-bit value d0 : bits 24-31 (sign extended), then 0-23
ecrire32:
	move.l	d0,-(sp)
	asr.l	#8,d0
	asr.l	#8,d0
	asr.l	#8,d0
	bsr.s	dsp_write
	move.l	(sp)+,d0
	and.l	#$ffffff,d0
dsp_write:
	move.l	#DT_LIMIT,dt_cnt
.w:	btst	#1,HOST_ISR.w
	bne.s	.o
	subq.l	#1,dt_cnt
	bne.s	.w
	bra	dt_fail
.o:	move.l	d0,HOST_DATA.w
	rts
dsp_read:
	move.l	#DT_LIMIT,dt_cnt
.w:	btst	#0,HOST_ISR.w
	bne.s	.o
	subq.l	#1,dt_cnt
	bne.s	.w
	bra	dt_fail
.o:	move.l	HOST_DATA.w,d0
	and.l	#$ffffff,d0
	addq.l	#1,dt_reads
	rts
DT_LIMIT	equ	3000000		; (~2 s of polls)

	include	"flight.i"
	include	"loader_dsp.i"
	include	"geom_dsp.i"

	section	data
name:	dc.b	"DSPT.BIN",0
	even
chargeur:	incbin	"loader.boot"
	dcb.b	(512-DSP_LOADER_BOOT_WORDS)*3,0	; (nop up to 512 words)
	even
geom:	incbin	"geom.dsp"
	even
tables:	incbin	"geom_tab.bin"
	even
state:	incbin	"volt.bin"		; (flight state and tables : flight_length)
case:	incbin	"dspt.bin"	; (a label name : vasm's warning without effect)

	section	bss
dt_hc:		ds.l	8
dt_sp:		ds.l	1
dt_cnt:		ds.l	1
dt_reads:	ds.l	1
dt_stage:	ds.b	1		; 1 echo, 2 tables, 3 batches (dt_op : operation), 4 benches, 5 projections,
dt_op:		ds.b	1		;  6 bench of the projection
	even
dt_text:	ds.b	200
tics:		ds.l	6
proj_case:	ds.l	1
proj_n:		ds.l	1
proj_tics:	ds.l	1
bproj_tics:	ds.l	1
output_p:	ds.l	12*20000
benches:		ds.l	4
out_buf:		ds.l	3*40000+8
