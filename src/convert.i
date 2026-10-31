; convert.i - the 68030 converter : the player's copy of the game (WC.EXE, GAMEDAT\) -> our data
; (WCDATA\*.DAT, read by datafiles.i ; docs/diffusion.md, step E3). Each piece does what a Python tool does,
; to the bit (scripts/conv_test.sh : md5 against build/data/*.bin). Tables : build/data/convtab.i
; (make_convtab.py : addresses and constants, nothing of the original's content).
;   cv_state : STATE.DAT (make_vol.py : start_state.state_falcon(exe, 0), state68.convert).

	include	"convtab.i"

	section	text

; a0 = name, d0.l = offset, d1.l = length, a1 = destination -> d0.l = bytes read, or < 0 (a GEMDOS error).
cv_read:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	d0,d5
	move.l	d1,d6
	move.l	a1,a5
	clr.w	-(sp)			; Fopen(name, read)
	move.l	a0,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,d7
	clr.w	-(sp)			; Fseek(offset, handle, from the start)
	move.w	d7,-(sp)
	move.l	d5,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	a5,-(sp)		; Fread
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d5
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	move.l	d5,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; a0 = the segment (64 KB) -> d0 = 0, or the address of the error's message : the starting state (make_vol.py) :
; the DGROUP of WC.EXE, the operations of state_falcon (cv_ops), the table of the files from
; INSTALL.DAT, then the 68000 order (cv_smap).
cv_state:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a5
	move.w	#$10000/4-1,d0		; (beyond the file : zeros)
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	cv_n_exe(pc),a0
	move.l	#CV_DGROUP_OFF,d0
	move.l	#CV_DGROUP_LEN,d1
	move.l	a5,a1
	bsr	cv_read
	cmp.l	#CV_DGROUP_LEN,d0
	bne	.e_exe
	lea	cv_ops,a0		; operations
.o:	move.w	(a0)+,d0
	beq.s	.t
	moveq	#0,d1
	move.w	(a0)+,d1		; address
	lea	(a5,d1.l),a1
	cmp.w	#1,d0
	bne.s	.c
	move.w	(a0)+,d2		; 1 : bytes
	bra.s	.b2
.b:	move.b	(a0)+,(a1)+
.b2:	dbra	d2,.b
	move.l	a0,d0			; (even)
	addq.l	#1,d0
	and.b	#$fe,d0
	move.l	d0,a0
	bra.s	.o
.c:	moveq	#0,d1			; 2 : copy in the segment
	move.w	(a0)+,d1
	lea	(a5,d1.l),a2
	move.w	(a0)+,d2
	bra.s	.c2
.c1:	move.b	(a2)+,(a1)+
.c2:	dbra	d2,.c1
	bra.s	.o
.t:	lea	cv_n_install(pc),a0	; table of the files : the records of INSTALL.DAT (16 bytes ; the last :
	moveq	#0,d0			;  number + 1, 0 or $ff none), copied at their number
	move.l	#CV_BUF_SMALL,d1
	lea	cv_buf,a1
	bsr	cv_read
	tst.l	d0
	bmi	.e_install
	lea	cv_buf,a0
	lea	CV_FILES(a5),a2
	sub.l	#15,d0
	ble.s	.s
.r:	moveq	#0,d1
	move.b	15(a0),d1
	beq.s	.rn
	cmp.b	#$ff,d1
	beq.s	.rn
	tst.b	(a0)
	beq.s	.rn
	subq.w	#1,d1
	lsl.w	#4,d1
	lea	(a2,d1.l),a1
	moveq	#16-1,d2
.r1:	move.b	(a0,d2.w),(a1,d2.w)
	dbra	d2,.r1
.rn:	lea	16(a0),a0
	sub.l	#16,d0
	bgt.s	.r
.s:	lea	cv_smap,a0		; 68000 order : words and longs swapped
.m:	moveq	#0,d1
	move.w	(a0)+,d1		; address
	move.w	(a0)+,d2		; count
	move.w	(a0)+,d3		; size
	beq.s	.ok
	lea	(a5,d1.l),a1
	subq.w	#1,d2
	cmp.w	#2,d3
	bne.s	.l
.w:	move.b	(a1),d0
	move.b	1(a1),(a1)+
	move.b	d0,(a1)+
	dbra	d2,.w
	bra.s	.m
.l:	move.b	(a1),d0
	move.b	3(a1),(a1)
	move.b	d0,3(a1)
	move.b	1(a1),d0
	move.b	2(a1),1(a1)
	move.b	d0,2(a1)
	addq.l	#4,a1
	dbra	d2,.l
	bra.s	.m
.ok:	moveq	#0,d0
	bra.s	.x
.e_exe:	lea	cv_t_exe(pc),a0
	move.l	a0,d0
	bra.s	.x
.e_install:
	lea	cv_t_install(pc),a0
	move.l	a0,d0
.x:	movem.l	(sp)+,d1-d7/a0-a6
	rts

cv_n_exe:	dc.b	"WC.EXE",0
cv_n_install:	dc.b	"GAMEDAT\INSTALL.DAT",0
cv_t_exe:	dc.b	"WC.EXE missing or not the GOG version",0
cv_t_install:	dc.b	"GAMEDAT\INSTALL.DAT missing",0
	even

CV_BUF_SMALL	equ	$8000			; (INSTALL.DAT, small files)
	section	bss
cv_buf:		ds.b	CV_BUF_SMALL
	section	text
