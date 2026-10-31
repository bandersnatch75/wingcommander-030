; convert.i - the 68030 converter : the player's copy of the game (WC.EXE, GAMEDAT\) -> our data
; (WCDATA\*.DAT, read by datafiles.i ; docs/diffusion.md, step E3). Each piece does what a Python tool does,
; to the bit (scripts/conv_test.sh : md5 against build/data/*.bin). Tables : build/data/convtab.i
; (make_convtab.py : addresses and constants, nothing of the original's content).
;   cv_state : STATE.DAT (make_vol.py : start_state.state_falcon(exe, 0), state68.convert).
;   cv_block : block n of a file of GAMEDAT (container.py, lzw.py : the containers and the LZW of Origin).
;   cv_music : MUSIC.DAT (make_music.py : the pieces of MUSIC.MID, the MT-32's start messages).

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

; --- containers and LZW (container.py, lzw.py) ------------------------------------------------------------
; Container : +0 size of the file (long, little-endian), then entries (long : offset on 24 bits, flags in the
; high byte : 1 LZW, $ff empty, other : raw) up to the offset of the first one ; a block ends at the next
; offset (of any entry) above its own, or at the end of the file.

; a0 = name of the file in GAMEDAT (without the folder), d0.w = n, a1 = destination -> d0.l = length of the
; block, or -1 (the file missing, not a container, n beyond its entries). The file kept in cv_file.
cv_block:
	movem.l	d1-d7/a0-a6,-(sp)
	move.w	d0,d7
	move.l	a1,a6
	bsr	cv_load
	tst.l	d0
	bmi	.e
	move.l	d0,d6			; (length of the file)
	lea	cv_file,a5
	move.l	a5,a0
	bsr	cv_long
	cmp.l	d6,d0
	bne	.e
	lea	4(a5),a0		; entries : their count = offset of the first / 4 - 1
	bsr	cv_long
	and.l	#$ffffff,d0
	lsr.l	#2,d0
	subq.l	#1,d0
	move.l	d0,d5			; (count)
	cmp.w	d5,d7
	bcc	.e
	moveq	#0,d0
	move.w	d7,d0
	lsl.l	#2,d0
	lea	4(a5,d0.l),a0
	bsr	cv_long
	move.l	d0,d4
	rol.l	#8,d4			; (flags)
	and.l	#$ffffff,d0
	move.l	d0,d3			; offset
	cmp.b	#$ff,d4
	beq.s	.z
	move.l	d6,d2			; end : the next offset above
	lea	4(a5),a2
	move.w	d5,d1
	subq.w	#1,d1
.n:	move.l	a2,a0
	bsr	cv_long
	and.l	#$ffffff,d0
	cmp.l	d3,d0
	bls.s	.n1
	cmp.l	d2,d0
	bcc.s	.n1
	move.l	d0,d2
.n1:	addq.l	#4,a2
	dbra	d1,.n
	sub.l	d3,d2			; (raw length)
	beq.s	.z
	lea	(a5,d3.l),a0
	cmp.b	#1,d4
	bne.s	.raw
	move.l	a6,a1			; LZW
	lea	(a5,d6.l),a2
	bsr	cv_lzw
	bra.s	.f
.raw:	move.l	d2,d0
	move.l	a6,a1
	subq.l	#1,d2
.r:	move.b	(a0)+,(a1)+
	subq.l	#1,d2
	bpl.s	.r
	bra.s	.f
.z:	moveq	#0,d0
	bra.s	.f
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; a0 -> d0.l = the little-endian long there
cv_long:
	move.b	3(a0),d0
	lsl.w	#8,d0
	move.b	2(a0),d0
	swap	d0
	move.b	1(a0),d0
	lsl.w	#8,d0
	move.b	(a0),d0
	rts

; a0 = name in GAMEDAT -> d0.l = length of the file read in cv_file (kept : the same name again, not read
; again), or -1
cv_load:
	movem.l	d1-d2/a0-a2,-(sp)
	lea	cv_name,a1		; GAMEDAT\name
	lea	cv_t_gamedat(pc),a2
.p:	move.b	(a2)+,(a1)+
	bne.s	.p
	subq.l	#1,a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	lea	cv_name,a0		; (the same as the one kept ?)
	lea	cv_kept,a1
.k:	move.b	(a0)+,d0
	cmp.b	(a1)+,d0
	bne.s	.rd
	tst.b	d0
	bne.s	.k
	move.l	cv_kept_len,d0
	bra.s	.f
.rd:	lea	cv_name,a0
	moveq	#0,d0
	move.l	#CV_FILE_MAX,d1
	lea	cv_file,a1
	bsr	cv_read
	clr.b	cv_kept
	tst.l	d0
	bmi.s	.f
	move.l	d0,cv_kept_len
	lea	cv_name,a0
	lea	cv_kept,a1
.s:	move.b	(a0)+,(a1)+
	bne.s	.s
.f:	movem.l	(sp)+,d1-d2/a0-a2
	rts

; a0 = the LZW block (long : the decompressed size, then codes of 9 to 12 bits, least significant bit first ;
; $100 : the dictionary reset, $101 : end), a1 = destination, a2 = end of the data -> d0.l = length written
; (lzw.py ; the dictionary : prefix, last byte, length of each code)
cv_lzw:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a1,a6			; (start of the output)
	bsr	cv_long
	lea	(a1,d0.l),a5		; end of the output (the size announced)
	move.l	a2,d0
	sub.l	a0,d0
	lsl.l	#3,d0
	move.l	d0,a2			; (bits available)
	moveq	#32,d3			; position, in bits
	moveq	#9,d4			; span
	move.w	#$102,d5		; next code
	moveq	#-1,d6			; previous code (-1 : none)
	lea	cv_lzw_pre,a3
	lea	cv_lzw_len,a4
.l:	cmp.l	a5,a1
	bcc	.f
	move.l	d3,d0
	add.l	d4,d0
	cmp.l	a2,d0
	bhi	.f
	move.l	d3,d0			; code : 3 bytes from the byte of the position, shifted
	lsr.l	#3,d0
	moveq	#0,d1
	move.b	2(a0,d0.l),d1
	swap	d1
	move.b	1(a0,d0.l),d2
	lsl.w	#8,d2
	move.b	(a0,d0.l),d2
	move.w	d2,d1
	move.l	d3,d0
	and.w	#7,d0
	lsr.l	d0,d1
	moveq	#1,d0
	lsl.l	d4,d0
	subq.l	#1,d0
	and.l	d0,d1			; code
	add.l	d4,d3
	cmp.w	#$100,d1
	bne.s	.e
	moveq	#9,d4			; reset
	move.w	#$102,d5
	moveq	#-1,d6
	bra.s	.l
.e:	cmp.w	#$101,d1
	beq	.f
	cmp.w	d5,d1			; code known ?
	bcs.s	.k
	bne	.f			; (unknown : stop)
	tst.w	d6
	bmi	.f
	move.w	d6,d0			; the next one : previous + its first byte
	bsr	.str
	move.b	d2,(a1)+
	bra.s	.add
.k:	move.w	d1,d0
	bsr	.str
.add:	tst.w	d6			; new entry : previous + first byte of this one
	bmi.s	.nx
	cmp.w	#4096,d5
	bcc.s	.inc
	moveq	#0,d0
	move.w	d5,d0
	add.l	d0,d0
	move.w	d6,(a3,d0.l)		; prefix
	move.b	d2,8192(a4,d5.w)	; last byte (the first one of this string ; cv_lzw_last)
	moveq	#1,d7			; (a byte : 1)
	cmp.w	#$100,d6
	bcs.s	.a1
	moveq	#0,d7
	move.w	d6,d7
	add.l	d7,d7
	move.w	(a4,d7.l),d7
.a1:	addq.w	#1,d7
	move.w	d7,(a4,d0.l)		; length
.inc:	addq.w	#1,d5
	moveq	#1,d0
	lsl.w	d4,d0
	cmp.w	d0,d5
	bcs.s	.nx
	cmp.w	#12,d4
	bcc.s	.nx
	addq.w	#1,d4
.nx:	move.w	d1,d6
	bra	.l
.f:	move.l	a1,d0
	sub.l	a6,d0
	movem.l	(sp)+,d1-d7/a0-a6
	rts
; d0.w = code : its string written at a1 (a1 advanced) -> d2.b = its first byte ; a1 also in cv_lzw_out
.str:	movem.l	d0-d1/d7/a0,-(sp)
	moveq	#1,d7			; length
	cmp.w	#$100,d0
	bcs.s	.s1
	moveq	#0,d1
	move.w	d0,d1
	add.l	d1,d1
	move.w	(a4,d1.l),d7
.s1:	lea	(a1,d7.l),a0		; written from the end
	move.l	a0,cv_lzw_out
.s2:	cmp.w	#$100,d0
	bcs.s	.s3
	move.b	8192(a4,d0.w),-(a0)	; (cv_lzw_last)
	moveq	#0,d1
	move.w	d0,d1
	add.l	d1,d1
	move.w	(a3,d1.l),d0
	bra.s	.s2
.s3:	move.b	d0,-(a0)
	move.b	d0,d2
	move.l	cv_lzw_out,a1
	movem.l	(sp)+,d0-d1/d7/a0
	rts

; --- MUSIC.DAT (make_music.py) --------------------------------------------------------------------------
; +0 number of pieces (long), their offsets (longs), the offset of the start's messages (long) ; the pieces :
; the blocks of MUSIC.MID, each at an even offset ; the messages (music.start_messages : STRAX.DRV block 0, the
; driver ; WINGLDR.TIM block 0, the timbres) : number (word), then per message : length (word), bytes (even).
; a0 = output -> d0.l = its length, or -1 (a file missing).
cv_music:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a5
	lea	cv_n_music(pc),a0	; (number of the blocks)
	bsr	cv_entries
	tst.l	d0
	bmi	.e
	move.l	d0,d7
	move.l	d0,(a5)
	lsl.l	#2,d0
	lea	8(a5,d0.l),a3		; (the first piece)
	moveq	#0,d6
.p:	cmp.w	d7,d6
	bcc.s	.m
	move.l	a3,d0			; its offset
	sub.l	a5,d0
	moveq	#0,d1
	move.w	d6,d1
	lsl.l	#2,d1
	move.l	d0,4(a5,d1.l)
	lea	cv_n_music(pc),a0
	move.w	d6,d0
	move.l	a3,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	add.l	d0,a3
	bsr	.even
	addq.w	#1,d6
	bra.s	.p
.m:	move.l	a3,d0			; the messages
	sub.l	a5,d0
	move.l	d7,d1
	lsl.l	#2,d1
	move.l	d0,4(a5,d1.l)
	lea	cv_n_strax(pc),a0
	moveq	#0,d0
	lea	cv_drv,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	lea	cv_n_tim(pc),a0
	moveq	#0,d0
	lea	cv_tim,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	lea	cv_tim,a4
	moveq	#0,d5
	move.b	(a4)+,d5		; timbres
	move.w	d5,d0
	add.w	d0,d0
	addq.w	#2,d0
	move.w	d0,(a3)+		; number of the messages
	lea	cv_drv,a2
	move.l	#$7f007f,d2		; the driver's byte 1 to 7F007F
	lea	1(a2),a0
	moveq	#1,d1
	bsr	.msg
	move.l	#$200000,d2		; its text to the display
	lea	$29(a2),a0
	moveq	#$14,d1
	bsr	.msg
	moveq	#0,d6			; i
	bra.s	.t2
.t:	move.w	d6,d4
	and.w	#$3f,d4			; n
	moveq	#0,d2			; timbre memory : 08 2n 00
	move.w	d4,d2
	add.w	d2,d2
	lsl.l	#8,d2
	or.l	#$080000,d2
	move.l	a4,a0
	move.w	#$f6,d1
	bsr	.msg
	lea	cv_patch,a0		; the patch : the driver's template, timbre n
	moveq	#8-1,d0
.c:	move.b	$3d(a2,d0.w),(a0,d0.w)
	dbra	d0,.c
	move.b	d4,1(a0)
	moveq	#0,d0			; p = ((program - 1) & 7F) << 4 : 05 (p >> 8) ((p & FF) >> 1)
	move.b	$f6(a4),d0
	subq.b	#1,d0
	and.w	#$7f,d0
	lsl.w	#4,d0
	moveq	#0,d2
	move.w	d0,d2
	lsr.w	#8,d2
	lsl.l	#8,d2
	and.w	#$ff,d0
	lsr.w	#1,d0
	or.w	d0,d2
	or.l	#$050000,d2
	moveq	#8,d1
	bsr	.msg
	lea	$f7(a4),a4
	addq.w	#1,d6
.t2:	cmp.w	d5,d6
	bcs.s	.t
	move.l	a3,d0
	sub.l	a5,d0
	bra.s	.f
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts
.even:	move.l	a3,d0			; (a3 even : a zero byte)
	btst	#0,d0
	beq.s	.ev
	clr.b	(a3)+
.ev:	rts
; d2.l = address (3 bytes), a0 = data, d1.w = their length : a Roland DT1 message (F0 41 10 16 12, the
; address, the data, the checksum, F7) at a3 after its length (word), then a3 even (music.sysex)
.msg:	movem.l	d0-d4/a0-a1,-(sp)
	move.l	a3,a1
	addq.l	#2,a3
	move.b	#$f0,(a3)+
	move.b	#$41,(a3)+
	move.b	#$10,(a3)+
	move.b	#$16,(a3)+
	move.b	#$12,(a3)+
	moveq	#0,d3			; (the sum)
	moveq	#3-1,d4
.ma:	rol.l	#8,d2			; (the address : bytes 2, 1, 0 of d2, each & 7F)
	move.l	d2,d0
	swap	d0
	lsr.w	#8,d0
	and.b	#$7f,d0
	move.b	d0,(a3)+
	add.b	d0,d3
	dbra	d4,.ma
	bra.s	.md2
.md:	move.b	(a0)+,d0
	move.b	d0,(a3)+
	add.b	d0,d3
.md2:	dbra	d1,.md
	neg.b	d3
	and.b	#$7f,d3
	move.b	d3,(a3)+
	move.b	#$f7,(a3)+
	move.l	a3,d0			; its length
	sub.l	a1,d0
	subq.w	#2,d0
	move.w	d0,(a1)
	bsr	.even
	movem.l	(sp)+,d0-d4/a0-a1
	rts

; a0 = name in GAMEDAT -> d0.l = number of the entries of its container, or -1
cv_entries:
	movem.l	d1/a0,-(sp)
	bsr	cv_load
	tst.l	d0
	bmi.s	.f
	lea	cv_file+4,a0
	bsr	cv_long
	and.l	#$ffffff,d0
	lsr.l	#2,d0
	subq.l	#1,d0
.f:	movem.l	(sp)+,d1/a0
	rts

cv_n_music:	dc.b	"MUSIC.MID",0
cv_n_strax:	dc.b	"STRAX.DRV",0
cv_n_tim:	dc.b	"WINGLDR.TIM",0

cv_t_gamedat:	dc.b	"GAMEDAT",92,0		; (GAMEDAT\ : the backslash by its code)
	even

CV_BUF_SMALL	equ	$8000			; (INSTALL.DAT, small files)
CV_FILE_MAX	equ	$a0000			; (the files of GAMEDAT : 516 KB at most)
	section	bss
cv_buf:		ds.b	CV_BUF_SMALL
cv_name:	ds.b	64
cv_kept:	ds.b	64
cv_kept_len:	ds.l	1
cv_drv:		ds.b	$2000		; (STRAX.DRV block 0)
cv_tim:		ds.b	$10000		; (WINGLDR.TIM block 0)
cv_patch:	ds.b	8
cv_lzw_out:	ds.l	1
cv_lzw_pre:	ds.w	4096
cv_lzw_len:	ds.w	4096
cv_lzw_last:	ds.b	4096		; (right after cv_lzw_len : 8192(a4))
cv_file:	ds.b	CV_FILE_MAX
	even
	section	text
