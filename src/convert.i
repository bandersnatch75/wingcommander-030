; convert.i - the 68030 converter : the player's copy of the game (WC.EXE, GAMEDAT\) -> our data
; (WCDATA\*.DAT, read by datafiles.i ; docs/diffusion.md, step E3). Each piece does what a Python tool does,
; to the bit (scripts/conv_test.sh : md5 against build/data/*.bin). Tables : build/data/convtab.i
; (make_convtab.py : addresses and constants, nothing of the original's content).
;   cv_state : STATE.DAT (make_vol.py : start_state.state_falcon(exe, 0), state68.convert).
;   cv_block : block n of a file of GAMEDAT (container.py, lzw.py : the containers and the LZW of Origin).
;   cv_music : MUSIC.DAT (make_music.py : the pieces of MUSIC.MID, the MT-32's start messages).
;   cv_mission : MISSION.DAT (make_mission.py : missions, cockpits, sizes, scenery, radio, the replies).
;   cv_images : IMAGES.DAT (make_images.py : the blocks of images prepared for scale.i, fonts, our tables).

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
; INSTALL.DAT, then the 68000 order (cv_smap), then the vectors of the views (9F5A, A242 : computed,
; view_vectors.i, as state_falcon ; state_start writes them again, for a STATE.DAT of 1.0.8 or older).
cv_state:
	bsr	cv_segment
	tst.l	d0
	bne.s	.f
	movem.l	d6-d7/a1-a2/a5,-(sp)
	move.l	a0,a5
	moveq	#0,d6
	move.l	#$10000,d7
	bsr	cv_swap
	lea	vv_right,a1
	lea	$9F5A(a5),a2
	move.w	#62*3-1,d6
.v1:	move.l	(a1)+,(a2)+
	dbra	d6,.v1
	lea	vv_top,a1
	lea	$A242(a5),a2
	move.w	#62*3-1,d6
.v2:	move.l	(a1)+,(a2)+
	dbra	d6,.v2
	movem.l	(sp)+,d6-d7/a1-a2/a5
	moveq	#0,d0
.f:	rts

; a0 = the segment (64 KB) -> d0 = 0, or the address of the error's message : the DGROUP of WC.EXE, the
; operations of state_falcon, the table of the files : the PC's order (start_state.state_falcon(exe, 0)).
cv_segment:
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
.s:	moveq	#0,d0
	bra.s	.x
.e_exe:	lea	cv_t_exe(pc),a0
	move.l	a0,d0
	bra.s	.x
.e_install:
	lea	cv_t_install(pc),a0
	move.l	a0,d0
.x:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; a5 = a segment, d6.l / d7.l = the bytes lo to hi - 1 : the words and longs of the map (cv_smap) that touch
; them swapped (the 68000 order ; state68.convert : a field across a limit swapped whole).
cv_swap:
	movem.l	d0-d5/a0-a1,-(sp)
	lea	cv_smap,a0
.m:	moveq	#0,d1
	move.w	(a0)+,d1		; address
	moveq	#0,d2
	move.w	(a0)+,d2		; count
	moveq	#0,d3
	move.w	(a0)+,d3		; size
	beq.s	.f
	cmp.l	d7,d1			; (the run outside : skipped)
	bcc.s	.m
	move.l	d2,d0
	mulu.w	d3,d0
	add.l	d1,d0
	cmp.l	d6,d0
	bls.s	.m
	subq.w	#1,d2
.e:	cmp.l	d7,d1			; an element : x + size > lo and x < hi
	bcc.s	.m
	move.l	d1,d0
	add.l	d3,d0
	cmp.l	d6,d0
	bls.s	.n
	lea	(a5,d1.l),a1
	cmp.w	#2,d3
	bne.s	.l
	move.b	(a1),d0
	move.b	1(a1),(a1)
	move.b	d0,1(a1)
	bra.s	.n
.l:	move.b	(a1),d0
	move.b	3(a1),(a1)
	move.b	d0,3(a1)
	move.b	1(a1),d0
	move.b	2(a1),1(a1)
	move.b	d0,2(a1)
.n:	add.l	d3,d1
	dbra	d2,.e
	bra.s	.m
.f:	movem.l	(sp)+,d0-d5/a0-a1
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

; a0 = name in GAMEDAT, d0.w = n -> d0.l = 0 and d1.l = offset of entry n, d2.l = its end (the next offset
; above, or the end of the file), d4.b = its flags ; or d0.l = -1. The file in cv_file.
cv_entry:
	movem.l	d3/d5-d7/a0-a2/a5,-(sp)
	move.w	d0,d7
	bsr	cv_load
	tst.l	d0
	bmi.s	.e
	move.l	d0,d6
	lea	cv_file,a5
	move.l	a5,a0
	bsr	cv_long
	cmp.l	d6,d0
	bne.s	.e
	lea	4(a5),a0
	bsr	cv_long
	and.l	#$ffffff,d0
	lsr.l	#2,d0
	subq.l	#1,d0
	move.l	d0,d5
	cmp.w	d5,d7
	bcc.s	.e
	moveq	#0,d0
	move.w	d7,d0
	lsl.l	#2,d0
	lea	4(a5,d0.l),a0
	bsr	cv_long
	move.l	d0,d4
	rol.l	#8,d4
	and.l	#$ffffff,d0
	move.l	d0,d3
	move.l	d6,d2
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
	move.l	d3,d1
	moveq	#0,d0
	bra.s	.f
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d3/d5-d7/a0-a2/a5
	rts

; a0 = name in GAMEDAT, d0.w = n -> d0.l = the size of block n for the budget of the images (boundaries
; .size_block : LZW, the size announced ; else its raw length), or -1
cv_bsize:
	movem.l	d1-d4/a0,-(sp)
	bsr	cv_entry
	tst.l	d0
	bmi.s	.f
	lea	cv_file,a0
	add.l	d1,a0
	cmp.b	#1,d4
	bne.s	.r
	bsr	cv_long
	bra.s	.f
.r:	move.l	d2,d0
	sub.l	d1,d0
.f:	movem.l	(sp)+,d1-d4/a0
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
; +0 number of pieces (long), their offsets (longs), the offset of the start's messages (long), the offset of the
; AdLib's data (long) ; the pieces : the blocks of MUSIC.MID, each at an even offset ; the messages
; (music.start_messages : STRAX.DRV block 0, the driver ; WINGLDR.TIM block 0, the timbres) : number (word), then
; per message : length (word), bytes (even) ; the AdLib's : STRAX.DRV block 1's first CV_ADLIB bytes, WINGLDR.TIM
; block 1 (even).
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
	lea	12(a5,d0.l),a3		; (the first piece)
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
	move.l	a3,d0			; the AdLib's : its offset
	sub.l	a5,d0
	move.l	d7,d1
	lsl.l	#2,d1
	move.l	d0,8(a5,d1.l)
	lea	cv_n_strax(pc),a0	; the driver's first bytes
	moveq	#1,d0
	lea	cv_drv,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	lea	cv_drv,a0
	move.w	#CV_ADLIB-1,d0
.ad:	move.b	(a0)+,(a3)+
	dbra	d0,.ad
	lea	cv_n_tim(pc),a0		; the timbres
	moveq	#1,d0
	move.l	a3,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	add.l	d0,a3
	bsr	.even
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

; --- MISSION.DAT (make_mission.py) ----------------------------------------------------------------------
; Three campaigns (Vega, SM1, SM2) in one file : 3 longs (offsets to each campaign section), then each section
; has 15 parts (their offsets : longs) : the missions (6 blocks of MODULE.00p each, cut and in 68000 order),
; the cockpits (table of the series, tables of the views), the sizes of the images of the lists 2D22 / 27BF, the
; scenery (CAMP.00p block 0), COMMUNIC.DAT or COMMSM2.DAT, the replies (briefings, debriefings, eulogies),
; CAMP.00p block 2, the bar's talks, the colonel's office, the medal ceremony, the cinematics.
; a0 = output -> d0.l = its length, or -1.
CV_NPARTS	equ	15
cv_mission:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a5
	lea	cv_le,a0		; (the segment, PC's order : names of the files, the lists)
	bsr	cv_segment
	tst.l	d0
	bne	.e
	move.l	a5,cv_mbuf
	tst.w	cv_mout			; (streamed : each section converted at a0 then written ; a5 = where the
	beq.s	.ns			;  file would start in memory)
	lea	cv_mhead,a0		; (the header's room)
	moveq	#4*CV_NUM_CAMPS,d0
	bsr	.mwrite
	bne	.e
	lea	-4*CV_NUM_CAMPS(a5),a5
.ns:	lea	4*CV_NUM_CAMPS(a5),a3	; past the campaign header
	lea	cv_camps,a2
	moveq	#0,d4			; campaign index
.camp:	move.l	(a2)+,cv_camp_miss	; per-campaign tables
	move.l	(a2)+,cv_camp_cpit
	move.l	(a2)+,cv_camp_mid
	move.w	(a2)+,d0		; campaign number
	add.b	#'0',d0
	lea	cv_n_camp(pc),a0
	move.b	d0,7(a0)		; "CAMP.00p"
	lea	cv_n_brief(pc),a0
	move.b	d0,11(a0)		; "BRIEFING.00p"
	lea	cv_n_module(pc),a0
	move.b	d0,9(a0)		; "MODULE.00p"
	move.w	(a2)+,cv_camp_sm2
	move.l	a2,cv_camp_next
	move.l	a3,d0			; campaign offset in the header
	sub.l	a5,d0
	move.w	d4,d1
	lsl.w	#2,d1
	lea	cv_mhead,a0
	move.l	d0,(a0,d1.w)
	move.l	a3,cv_sect_base		; section start
	lea	4*CV_NPARTS(a3),a3	; past the 15 part offsets
	moveq	#0,d7			; part counter
	bsr	.part			; 0 : the missions
	lea	cv_n_module(pc),a0	; MODULE.00p
	lea	cv_mname,a1
.mn:	move.b	(a0)+,(a1)+
	bne.s	.mn
	move.l	cv_camp_miss,a4
	move.w	(a4)+,d6
	move.w	d6,(a3)+
	bra.s	.mi2
.mi:	move.w	(a4)+,(a3)+		; series, number
	move.w	(a4)+,(a3)+
	moveq	#0,d5			; k
.mk:	lea	cv_mname,a0
	move.w	d5,d0
	lea	cv_tmp,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	move.l	(a4)+,d1		; offset
	moveq	#0,d2
	move.w	(a4)+,d2		; length
	moveq	#0,d3
	move.w	(a4)+,d3		; destination
	sub.l	d1,d0			; (what remains after the offset)
	bpl.s	.m1
	moveq	#0,d0
.m1:	cmp.l	d2,d0
	bls.s	.m2
	move.l	d2,d0
.m2:	lea	cv_tmp,a0
	add.l	d1,a0
	move.l	d0,d1
	move.l	d3,d0
	bsr	cv_place
	addq.w	#1,d5
	cmp.w	#6,d5
	bcs.s	.mk
.mi2:	dbra	d6,.mi
	bsr	.part			; 1 : the cockpits
	move.l	cv_camp_cpit,a2		; count : cockpit classes + pod + series table
	moveq	#2,d0
.nc:	tst.w	(a2)+
	bmi.s	.nd
	addq.w	#1,d0
	bra.s	.nc
.nd:	move.w	d0,(a3)+
	lea	cv_n_camp(pc),a0
	moveq	#1,d0
	lea	cv_tmp,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	move.w	#$200,(a3)+		; the table of the series (converted in place, no padding)
	move.w	#CV_TABLE_SERIES,(a3)+
	move.w	d0,(a3)+
	move.l	d0,d1
	move.l	#CV_TABLE_SERIES,d0
	lea	cv_tmp,a0
	move.l	a3,a1
	bsr	cv_conv
	add.l	d1,a3
	move.l	cv_camp_cpit,a2		; the tables of the views
.vc:	move.w	(a2)+,d0
	bmi.s	.vd
	move.l	a2,-(sp)
	bsr	.views
	move.l	(sp)+,a2		; (flags of .views kept)
	bmi	.e
	bra.s	.vc
.vd:
	move.w	#$108,d0
	bsr	.views
	bmi	.e
	bsr	.part			; 2 : the sizes of the images of the lists
	move.l	a3,a6			; (their number)
	addq.l	#2,a3
	move.w	#$2d22,d0
	bsr	.list
	bmi	.e
	move.w	#$27bf,d0
	bsr	.list
	bmi	.e
	move.l	a3,d0
	sub.l	a6,d0
	subq.l	#2,d0
	divu	#8,d0
	move.w	d0,(a6)
	bsr	.part			; 3 : the scenery : CAMP.00p block 0, words
	lea	cv_n_camp(pc),a0
	moveq	#0,d0
	move.l	a3,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	move.l	d0,d1
	lsr.l	#1,d1
	bsr	.swapw
	add.l	d0,a3
	bsr	.part			; 4 : radio texts (COMMUNIC.DAT or COMMSM2.DAT)
	tst.w	cv_camp_sm2
	bne.s	.sm2r
	lea	cv_n_comm(pc),a0
	bra.s	.rd
.sm2r:	lea	cv_n_commsm2(pc),a0
.rd:	moveq	#0,d0
	move.l	#$10000,d1
	move.l	a3,a1
	bsr	cv_read
	tst.l	d0
	bmi	.e
	add.l	d0,a3
	bsr	.part			; 5, 6 : the briefings, the debriefings of the campaign's missions
	moveq	#0,d0
	bsr	cv_replies
	bmi	.e
	bsr	.part
	moveq	#2,d0
	bsr	cv_replies
	bmi	.e
	bsr	.part			; 7 : the eulogies
	moveq	#-1,d0
	bsr	cv_replies
	bmi	.e
	bsr	.part			; 8 : CAMP.00p block 2 as it is
	lea	cv_n_camp(pc),a0
	moveq	#2,d0
	move.l	a3,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	add.l	d0,a3
	lea	cv_talk,a4		; 9-11 : the bar's talks
.tk:	move.w	(a4)+,d2
	bmi.s	.tf
	bsr	.part
	move.w	d2,d0
	bsr	cv_replies
	bmi	.e
	bra.s	.tk
.tf:	bsr	.part			; 12 : the colonel's office
	moveq	#-2,d0
	bsr	cv_replies
	bmi	.e
	bsr	.part			; 13 : the medal ceremony
	moveq	#-3,d0
	bsr	cv_replies
	bmi	.e
	bsr	.part			; 14 : the cinematics
	moveq	#-4,d0
	bsr	cv_replies
	bmi	.e
	bsr	.even
	tst.w	cv_mout
	beq.s	.nw
	move.l	cv_mbuf,a0		; (the section to the file, its room again for the next)
	move.l	a3,d0
	sub.l	a0,d0
	sub.l	d0,a5
	bsr	.mwrite
	bne	.e
	move.l	cv_mbuf,a3
.nw:	move.l	cv_camp_next,a2		; next campaign
	addq.w	#1,d4
	cmp.w	#CV_NUM_CAMPS,d4
	bcs	.camp
	lea	cv_mhead,a0		; the header, in its place
	tst.w	cv_mout
	beq.s	.hm
	clr.w	-(sp)			; Fseek(0, handle, from the start)
	move.w	cv_mout,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	lea	cv_mhead,a0
	moveq	#4*CV_NUM_CAMPS,d0
	bsr.s	.mwrite
	bne.s	.e
	bra.s	.hd
.hm:	move.l	a5,a1
	moveq	#CV_NUM_CAMPS-1,d0
.hc:	move.l	(a0)+,(a1)+
	dbra	d0,.hc
.hd:	move.l	a3,d0
	sub.l	a5,d0
	bra.s	.f
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts
; a0 = bytes, d0.l = their number : to the file cv_mout -> Z = 0 on an error. Modifies d0-d3/a0-a2.
.mwrite:
	move.l	d0,d3
	move.l	a0,-(sp)		; Fwrite
	move.l	d0,-(sp)
	move.w	cv_mout,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	d3,d0
	rts
.part:	bsr	.even			; (the previous part even ; this one's offset from the section start)
	move.l	a3,d0
	move.l	cv_sect_base,a0
	sub.l	a0,d0
	move.w	d7,d1
	lsl.w	#2,d1
	move.l	d0,(a0,d1.w)
	addq.w	#1,d7
	rts
.even:	move.l	a3,d0
	btst	#0,d0
	beq.s	.ev
	clr.b	(a3)+
.ev:	rts
; d0.w = class (4, 0 : PCSHIP.V0n, block 6 ; $108 : file 8, block 8) : its table of the views : class,
; E464, length (words), the words -> N = 1 if a file is missing
.views:	move.w	d0,d6
	cmp.w	#$108,d0
	bne.s	.v1
	moveq	#8,d0
	bsr	cv_fname		; COCKPIT.VGA
	moveq	#8,d0
	bra.s	.v2
.v1:	lea	cv_n_pcship(pc),a0	; "PCSHIP.V0n" (class -> digit)
	add.b	#'0',d0
	move.b	d0,9(a0)
	moveq	#6,d0
.v2:	lea	6(a3),a1
	bsr	cv_block
	tst.l	d0
	bmi.s	.vf
	move.w	d6,(a3)+
	move.w	#$e464,(a3)+
	move.w	d0,(a3)+
	move.l	d0,d1
	lsr.l	#1,d1
	bsr	.swapw
	add.l	d0,a3
	moveq	#0,d1
.vf:	rts
; d1.l = number of words at a3 : swapped
.swapw:	movem.l	d0-d1/a0,-(sp)
	move.l	a3,a0
	bra.s	.w2
.w:	move.b	(a0),d0
	move.b	1(a0),(a0)+
	move.b	d0,(a0)+
.w2:	subq.l	#1,d1
	bpl.s	.w
	movem.l	(sp)+,d0-d1/a0
	rts
; d0.w = address of a list (6 bytes : a word not zero, file, block) in the segment : each pair (file, block)
; not seen yet (the entries already written from a6 + 2) : file, block, size (long) -> N = 1 on an error
.list:	movem.l	d4-d6/a2,-(sp)
	move.w	d0,d4
.lo:	move.w	d4,d0
	bsr	cv_wle
	tst.w	d0
	beq.s	.lf
	move.w	d4,d0
	addq.w	#2,d0
	bsr	cv_wle
	move.w	d0,d5			; file
	move.w	d4,d0
	addq.w	#4,d0
	bsr	cv_wle
	move.w	d0,d6			; block
	lea	2(a6),a2		; (seen ?)
.ls:	cmp.l	a3,a2
	bcc.s	.ln
	cmp.w	(a2),d5
	bne.s	.ls1
	cmp.w	2(a2),d6
	beq.s	.lx
.ls1:	addq.l	#8,a2
	bra.s	.ls
.ln:	move.w	d5,d0
	bsr	cv_fname
	move.w	d6,d0
	bsr	cv_bsize
	tst.l	d0
	bmi.s	.le
	move.w	d5,(a3)+
	move.w	d6,(a3)+
	move.l	d0,(a3)+
.lx:	addq.w	#6,d4
	bra.s	.lo
.lf:	movem.l	(sp)+,d4-d6/a2
	moveq	#0,d0
	rts
.le:	movem.l	(sp)+,d4-d6/a2
	moveq	#-1,d0
	rts

; a0 = bytes, d1.l = their number, d0.w = destination : a block of the missions (make_mission.block) at a3 :
; destination, length (words), the bytes in 68000 order (cv_conv), a3 even after
cv_place:
	move.w	d0,(a3)+
	move.w	d1,(a3)+
	move.l	a3,a1
	bsr	cv_conv
	add.l	d1,a3
	move.l	a3,d0
	btst	#0,d0
	beq.s	.f
	clr.b	(a3)+
.f:	rts

; a0 = bytes, d0.w = their destination in a DGROUP, d1.l = their number, a1 = output : the bytes as the 68000
; order puts them at that place (make_mission.converted : in a zero segment, the map, then cut).
cv_conv:
	movem.l	d0-d7/a0-a5,-(sp)
	lea	cv_scr,a5
	moveq	#0,d6
	move.w	d0,d6			; lo
	move.l	d6,d7
	add.l	d1,d7			; hi
	lea	(a5,d6.l),a2
	move.l	d1,d2
	bra.s	.c2
.c:	move.b	(a0)+,(a2)+
.c2:	subq.l	#1,d2
	bpl.s	.c
	bsr	cv_swap
	lea	(a5,d6.l),a2
	move.l	d1,d2
	bra.s	.o2
.o:	move.b	(a2)+,(a1)+
.o2:	subq.l	#1,d2
	bpl.s	.o
	move.l	d6,d0			; the zeros back, 4 bytes around (a field across a limit)
	subq.l	#4,d0
	bpl.s	.z0
	moveq	#0,d0
.z0:	move.l	d7,d2
	addq.l	#4,d2
	cmp.l	#$10000,d2
	bls.s	.z1
	move.l	#$10000,d2
.z1:	lea	(a5,d0.l),a2
	sub.l	d0,d2
	bra.s	.z3
.z2:	clr.b	(a2)+
.z3:	subq.l	#1,d2
	bpl.s	.z2
	movem.l	(sp)+,d0-d7/a0-a5
	rts

; d0.w = an address -> d0.w = the little-endian word there in cv_le
cv_wle:
	move.l	a0,-(sp)
	lea	cv_le,a0
	and.l	#$ffff,d0
	add.l	d0,a0
	move.b	1(a0),d0
	lsl.w	#8,d0
	move.b	(a0),d0
	move.l	(sp)+,a0
	rts

; d0.w = number of a file -> a0 = its name (the table of the files, [8A54] + 16 n in cv_le)
cv_fname:
	move.l	d0,-(sp)
	and.l	#$ffff,d0
	lsl.l	#4,d0
	move.l	d0,-(sp)
	move.w	#$8a54,d0
	bsr	cv_wle
	and.l	#$ffff,d0
	add.l	(sp)+,d0
	lea	cv_le,a0
	add.l	d0,a0
	move.l	(sp)+,d0
	rts

; d0.w = part of BRIEFING.00p (0 briefing, 2 debriefing, 4 / 8 / 6 the bar's talks : the campaign's missions,
; block 4 series + number, lines at the offset of the word 4 part of the header, texts at 4 part + 4) ; -1 :
; the eulogies (block 0, list i at 8 i, texts 8 i + 4) ; -2 : the colonel's office (block 1), -3 : the medal
; ceremony (block 2) ; -4 : the cinematics (MIDGAME.V0c block 5 + v, systems from cv_camp_mid) : at a3 (make_mission.replies) : number of the lists ;
; per list : series, number, number of the lines, size of the strings ; lines (14 bytes : scene, speaker, c, 0,
; duration, offsets of the text, phonetics, animation, condition) ; strings (each ended by 0 ; even) -> N = 1
; on an error
cv_replies:
	movem.l	d1-d7/a0-a2/a4-a6,-(sp)
	move.w	d0,d7			; part
	move.l	cv_camp_miss,a4
	moveq	#0,d6
	move.w	(a4)+,d6		; (the missions)
	bmi	.cn
	tst.w	d7
	bpl	.cc
	cmp.w	#-4,d7			; the cinematics : MIDGAME.V0c (cv_rfile) block 5 + v
	bne.s	.n4
	move.l	cv_camp_mid,a6		; per-campaign midgame systems
	moveq	#0,d5
	move.w	(a6)+,d5		; system count
	move.w	d5,d0
	add.w	d0,d0			; x 2 views per system
	move.w	d0,(a3)+
	tst.w	d5
	beq	.ok
	subq.w	#1,d5
.ci:	moveq	#0,d4			; v
.cv:	lea	cv_n_mid(pc),a0
	move.w	(a6),d3			; system index
	move.w	d3,d0
	add.b	#'0',d0
	move.b	d0,10(a0)		; "MIDGAME.V0c"
	move.l	a0,cv_rfile
	moveq	#5,d0
	add.w	d4,d0
	moveq	#0,d1
	moveq	#4,d2
	bsr	.list
	bmi	.e
	addq.w	#1,d4
	cmp.w	#2,d4
	blt.s	.cv
	addq.l	#2,a6			; next system
	dbra	d5,.ci
	clr.l	cv_rfile
	bra	.ok
.n4:	cmp.w	#-2,d7			; the colonel's office : BRIEFING.000 block 1 (lines at its +0, texts at
	blt.s	.md			;  its +4), one list (series 0, number 0) ; -3 the medal : block 2
	bne.s	.eu
	move.w	#1,(a3)+
	moveq	#1,d0
	bra.s	.of
.md:	move.w	#1,(a3)+
	moveq	#2,d0
.of:
	moveq	#0,d1
	moveq	#4,d2
	moveq	#0,d3
	moveq	#0,d4
	bsr	.list
	bmi	.e
	bra	.ok
.eu:	move.w	#CV_EULOGIES,(a3)+
	moveq	#0,d5			; i
.el:	moveq	#0,d0			; eulogy i : block 0
	move.w	d5,d1
	lsl.w	#3,d1
	move.w	d1,d2
	addq.w	#4,d2
	moveq	#0,d3			; (series 0, number i)
	move.w	d5,d4
	bsr	.list
	bmi	.e
	addq.w	#1,d5
	cmp.w	#CV_EULOGIES,d5
	bcs.s	.el
	bra	.ok
.cc:	move.l	a4,a6			; campaign : the missions of a series above 0
	moveq	#0,d1
	move.w	d6,d0
	bra.s	.k2
.k:	tst.w	(a6)
	beq.s	.k1
	addq.w	#1,d1
.k1:	lea	4+6*8(a6),a6
.k2:	dbra	d0,.k
	move.w	d1,(a3)+
	bra.s	.cm2
.cm:	move.w	(a4),d3			; series
	move.w	2(a4),d4		; number
	lea	4+6*8(a4),a4
	tst.w	d3
	beq.s	.cm2
	move.w	d3,d0			; block 4 series + number
	lsl.w	#2,d0
	add.w	d4,d0
	move.w	d7,d1
	lsl.w	#2,d1
	move.w	d1,d2
	addq.w	#4,d2
	bsr	.list
	bmi.s	.e
.cm2:	dbra	d6,.cm
.ok:	moveq	#0,d0
	bra.s	.f
.cn:
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a2/a4-a6
	rts
; d0.w = block of BRIEFING.000 (or of cv_rfile when set), d1.w / d2.w = the offsets of the words of the lines /
; of the texts in its header, d3.w / d4.w = series, number : one list at a3 -> N = 1 on an error
.list:	movem.l	d0-d7/a0-a2/a4-a6,-(sp)
	lea	cv_n_brief(pc),a0
	tst.l	cv_rfile
	beq.s	.lf
	move.l	cv_rfile,a0
.lf:
	lea	cv_tmp,a1
	bsr	cv_block
	tst.l	d0
	bmi	.le
	cmp.l	#8,d0			; a block shorter than its header : a dummy entry (scene 254 end)
	bcc.s	.lk
	move.w	d3,(a3)+
	move.w	d4,(a3)+
	move.w	#1,(a3)+
	move.w	#4,(a3)+
	move.l	#$fe000000,(a3)+	; scene 254, speaker 0, c 0, 0
	clr.w	(a3)+			; duration 0
	clr.w	(a3)+			; text offset 0
	move.w	#1,(a3)+		; phonetics offset 1
	move.w	#2,(a3)+		; animation offset 2
	move.w	#3,(a3)+		; condition offset 3
	clr.l	(a3)+			; pool : 4 zero bytes
	bra	.lp2
.lk:	lea	cv_tmp,a4
	move.l	a4,d7			; (end of the block)
	add.l	d0,d7
	moveq	#0,d0			; lines
	move.b	1(a4,d1.w),d0
	lsl.w	#8,d0
	move.b	(a4,d1.w),d0
	lea	(a4,d0.l),a5
	moveq	#0,d0			; texts
	move.b	1(a4,d2.w),d0
	lsl.w	#8,d0
	move.b	(a4,d2.w),d0
	lea	(a4,d0.l),a6
	move.l	a5,a0			; their number : up to the line of scene 254 (END) included
	moveq	#0,d5
.lc:	addq.w	#1,d5
	cmp.b	#254,(a0)
	beq.s	.lc2
	lea	13(a0),a0
	bra.s	.lc
.lc2:	move.w	d3,(a3)+
	move.w	d4,(a3)+
	move.w	d5,(a3)+
	move.l	a3,a2			; (size of the strings : later)
	addq.l	#2,a3
	move.w	d5,d0
	mulu	#14,d0
	lea	(a3,d0.l),a1		; strings
	move.l	a1,d6			; (their start)
	subq.w	#1,d5
.ln:	move.b	(a5),(a3)+		; scene, speaker, c, 0
	move.b	1(a5),(a3)+
	move.b	2(a5),(a3)+
	clr.b	(a3)+
	move.b	4(a5),(a3)+		; duration
	move.b	3(a5),(a3)+
	moveq	#7,d1			; texts : offsets o2, o3, o4, o1 (at 7, 9, 11, 5)
	bsr.s	.str
	moveq	#9,d1
	bsr.s	.str
	moveq	#11,d1
	bsr.s	.str
	moveq	#5,d1
	bsr.s	.str
	lea	13(a5),a5
	dbra	d5,.ln
	move.l	a1,d0			; the strings even
	sub.l	d6,d0
	btst	#0,d0
	beq.s	.lp
	clr.b	(a1)+
	addq.l	#1,d0
.lp:	move.w	d0,(a2)
	move.l	a1,a3
.lp2:	movem.l	(sp)+,d0-d7/a0-a2/a4-a6
	moveq	#0,d0
	rts
.le:	movem.l	(sp)+,d0-d7/a0-a2/a4-a6
	moveq	#-1,d0
	rts
; d1.w = the offset in the line of the word of a text : its offset in the strings (word at a3), then the
; string copied to a1 (with its 0) ; d7 = end of the block
.str:	move.l	a1,d0
	sub.l	d6,d0
	move.w	d0,(a3)+
	moveq	#0,d0
	move.b	1(a5,d1.w),d0
	lsl.w	#8,d0
	move.b	(a5,d1.w),d0
	lea	(a6,d0.l),a0
	cmp.l	d7,a0			; (past the end of the block : empty ; the END line of a talk without
	bhs.s	.s0			;  lines, series 11 mission 0)
.s:	move.b	(a0)+,(a1)+
	bne.s	.s
	rts
.s0:	clr.b	(a1)+
	rts

; --- GEOMTAB.DAT (test_geom.py write_tables) -------------------------------------------------------------
; The factor of each quotient of the DGROUP's tree of the motion, by segments, for the DSP's projection (geom.a56) :
; number of the longs (word), then longs : the word 416E, the 81 starts, the 81 factors, for each 16 k (256)
; the segment. a0 = output -> d0.l = its length, or -1.
CV_GEOM_SEGS	equ	81
CV_LEW	macro				; \1 = address in the DGROUP (register) -> \2.w, the PC's order (a4 : DGROUP)
	move.w	(a4,\1.l),\2
	rol.w	#8,\2
	endm
cv_geom:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a5
	lea	cv_n_exe(pc),a0
	move.l	#CV_DGROUP_OFF,d0
	move.l	#CV_DGROUP_LEN,d1
	lea	cv_tmp,a1
	bsr	cv_read
	cmp.l	#CV_DGROUP_LEN,d0
	bne	.e
	lea	cv_tmp,a4
	lea	cv_pix,a2		; the starts (longs)
	lea	CV_GEOM_SEGS*4(a2),a3	; the factors
	moveq	#0,d6			; segments
	moveq	#-1,d3			; the last factor (none)
	moveq	#0,d7			; q
.q:	bsr	.factor
	cmp.l	d3,d0
	beq.s	.nq
	cmp.w	#CV_GEOM_SEGS,d6
	beq	.e
	move.l	d0,d3
	move.l	d7,(a2)+
	move.l	d0,(a3)+
	addq.w	#1,d6
.nq:	addq.l	#1,d7
	cmp.l	#$10000,d7
	blo.s	.q
	cmp.w	#CV_GEOM_SEGS,d6
	bne	.e
	move.l	a5,a0
	move.w	#1+2*CV_GEOM_SEGS+256,(a0)+
	moveq	#0,d0
	move.w	#$416e,d1
	and.l	#$ffff,d1
	CV_LEW	d1,d0
	move.l	d0,(a0)+
	lea	cv_pix,a1
	move.w	#2*CV_GEOM_SEGS-1,d0
.c:	move.l	(a1)+,(a0)+
	dbra	d0,.c
	moveq	#0,d1			; 16 k
.k:	lea	cv_pix,a1		; the last segment starting at or before it
	moveq	#-1,d0
.k1:	addq.l	#1,d0
	cmp.w	#CV_GEOM_SEGS,d0
	beq.s	.k2
	cmp.l	(a1)+,d1
	bhs.s	.k1
.k2:	subq.l	#1,d0
	move.l	d0,(a0)+
	add.l	#16,d1
	cmp.l	#256*16,d1
	blo.s	.k
	move.l	a0,d0
	sub.l	a5,d0
	bra.s	.f
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts
; d7.w = the quotient -> d0.l = its factor : the closest of the keys of the tree (Tables.factor). Modifies d1-d2/d4-d5.
.factor:
	moveq	#$2a,d5			; the best node
	move.l	#$4060,d1
	CV_LEW	d1,d0
	move.w	d7,d4			; the distance
	sub.w	d0,d4
	cmp.w	d0,d7
	bhs.s	.r0
	neg.w	d4
	move.l	#$3f54+$54,d1
	bra.s	.r1
.r0:	move.l	#$3f55+$54,d1
.r1:	moveq	#0,d2
	move.b	(a4,d1.l),d2		; c
.w:	cmp.b	#$ff,d2
	beq.s	.w9
	move.l	d2,d1
	add.l	d1,d1
	add.l	#$4008,d1
	CV_LEW	d1,d0
	move.w	d7,d1			; e
	sub.w	d0,d1
	cmp.w	d0,d7
	bhs.s	.w1
	neg.w	d1
	move.l	d2,d0
	add.l	d0,d0
	add.l	#$3f54,d0
	bra.s	.w2
.w1:	move.l	d2,d0
	add.l	d0,d0
	add.l	#$3f55,d0
.w2:	cmp.w	d4,d1
	bhs.s	.w3
	move.w	d1,d4
	move.w	d2,d5
.w3:	move.b	(a4,d0.l),d2
	bra.s	.w
.w9:	moveq	#0,d1
	move.w	d5,d1
	add.l	d1,d1
	add.l	#$40bc,d1
	moveq	#0,d0
	CV_LEW	d1,d0
	rts

; --- SM2.DAT (make_sm2.py) : pieces of SM2.EXE's DGROUP in 68000 order (cv_sm2_spec : per piece source, destination,
; count, then the fields of its pattern : 1 a byte, 2 a word, 4 a long, $82 a word that is a point of departure, 33
; to 39 -> $40 to $46) ; a piece with a destination is an entry of a list (destination, length, data, even) ; source
; $FFFF : a list's end (0, 0). a0 = output -> d0.l = its length, or -1.
cv_sm2:
	movem.l	d1-d7/a0-a4,-(sp)
	move.l	a0,a2
	lea	cv_sm2_spec,a3
.p:	moveq	#0,d0
	move.w	(a3)+,d0
	beq	.end
	cmp.w	#$ffff,d0
	bne.s	.d
	clr.l	(a2)+
	bra.s	.p
.d:	move.w	(a3)+,d3		; destination
	move.w	(a3)+,d4		; count
	moveq	#0,d5
	move.b	(a3)+,d5		; fields
	move.l	a3,a4
	add.l	d5,a3
	move.l	a3,d1
	addq.l	#1,d1
	bclr	#0,d1
	move.l	d1,a3
	moveq	#0,d6			; length : count x the pattern's
	move.w	d5,d2
	subq.w	#1,d2
.s:	moveq	#$f,d1
	and.b	(a4,d2.w),d1
	add.w	d1,d6
	dbra	d2,.s
	mulu.w	d4,d6
	tst.w	d3
	beq.s	.r
	move.w	d3,(a2)+
	move.w	d6,(a2)+
.r:	add.l	#CV_SM2_DG,d0
	move.l	d6,d1
	lea	cv_sm2_buf,a1
	lea	cv_n_sm2(pc),a0
	bsr	cv_read
	cmp.l	d6,d0
	bne.s	.e
	move.l	a1,a0
	subq.w	#1,d4
.n:	moveq	#0,d2			; a record : its fields
.f:	move.b	(a4,d2.w),d1
	cmp.b	#1,d1
	bne.s	.w
	move.b	(a0)+,(a2)+
	bra.s	.x
.w:	cmp.b	#4,d1
	bne.s	.wd
	move.b	3(a0),(a2)+
	move.b	2(a0),(a2)+
	move.b	1(a0),(a2)+
	move.b	(a0),(a2)+
	addq.l	#4,a0
	bra.s	.x
.wd:	move.b	1(a0),d7
	lsl.w	#8,d7
	move.b	(a0),d7
	addq.l	#2,a0
	cmp.b	#2,d1
	beq.s	.ww
	cmp.w	#33,d7			; a point of departure : 33 to 39 the Dralthi's
	blo.s	.ww
	cmp.w	#39,d7
	bhi.s	.ww
	add.w	#$40-33,d7
.ww:	move.w	d7,d1
	lsr.w	#8,d1
	move.b	d1,(a2)+
	move.b	d7,(a2)+
.x:	addq.w	#1,d2
	cmp.w	d5,d2
	blo.s	.f
	dbra	d4,.n
	tst.w	d3
	beq	.p
	move.l	a2,d1			; (an entry of a list : even)
	btst	#0,d1
	beq	.p
	clr.b	(a2)+
	bra	.p
.end:	move.l	a2,d0
	sub.l	4*7(sp),d0		; (a0 saved : the output)
	bra.s	.f0
.e:	moveq	#-1,d0
.f0:	movem.l	(sp)+,d1-d7/a0-a4
	rts
cv_n_sm2:	dc.b	"SM2.EXE",0
	even

; --- IMAGES.DAT (make_images.py) ------------------------------------------------------------------------
; Number of the entries (word), the entries (16 bytes : file, block, kind (0 : prepared, 1 : as it is), 0 (words),
; offset, size (longs)), the data (each one padded to 4). The blocks of cv_iblocks (not empty ; file 0 : as it
; is ; the others prepared if they are collections of images, else as they are), then file $FFFF : 0 the
; recolouring table of TM.DRV, 1 the palette of GAME.PAL (6 bits), 2 the map of the 68000 state (cv_smap), 3
; |cos| and |sin| of SUPERTM.DRV. a0 = output -> d0.l = its length, or -1.
cv_images:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a5
	lea	cv_le,a0
	bsr	cv_segment
	tst.l	d0
	bne	.e
	moveq	#4,d7			; pass 1 : the entries (4 of ours)
	moveq	#0,d6
	bsr	.blocks
	bmi	.e
	move.w	d7,(a5)
	lea	2(a5),a4		; entries
	move.w	d7,d0
	lsl.w	#4,d0
	lea	2(a5,d0.w),a3		; data
	move.l	a3,cv_dstart
	clr.l	cv_flushed
	clr.b	cv_wbad
	tst.w	cv_out			; (streamed : the header's room in the file, written at the end)
	beq.s	.nh
	move.l	a3,d0
	sub.l	a5,d0
	move.l	a5,a0
	bsr	.write
	bmi	.e
.nh:	moveq	#1,d6			; pass 2 : the blocks
	bsr	.blocks
	bmi	.e
	lea	cv_n_tm(pc),a0		; $FFFF 0 : the recolouring of the characters
	moveq	#0,d0
	lea	cv_tmp,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	lea	cv_tmp+CV_RECOLOUR,a0
	move.l	#256,d1
	moveq	#0,d0
	bsr	.copy
	lea	cv_n_pal(pc),a0		; $FFFF 1 : the palette : after "CMAP", 768 bytes >> 2
	moveq	#0,d0
	move.l	#$10000,d1
	lea	cv_tmp,a1
	bsr	cv_read
	tst.l	d0
	bmi	.e
	lea	cv_tmp,a0
	lea	-4(a0,d0.l),a1
.cm:	cmp.l	a1,a0
	bhi	.e
	cmp.b	#'C',(a0)
	bne.s	.cm1
	cmp.b	#'M',1(a0)
	bne.s	.cm1
	cmp.b	#'A',2(a0)
	bne.s	.cm1
	cmp.b	#'P',3(a0)
	beq.s	.cm2
.cm1:	addq.l	#1,a0
	bra.s	.cm
.cm2:	lea	CV_CMAP_SKIP(a0),a0
	lea	cv_tmp,a1
	move.w	#768-1,d0
.cp:	move.b	(a0)+,d1
	lsr.b	#2,d1
	move.b	d1,(a1)+
	dbra	d0,.cp
	lea	cv_tmp,a0
	move.l	#768,d1
	moveq	#1,d0
	bsr	.copy
	lea	cv_smap,a0		; $FFFF 2 : the map (its runs, then a word 0)
	move.l	a0,a1
.sm:	tst.w	4(a1)
	beq.s	.sm2
	addq.l	#6,a1
	bra.s	.sm
.sm2:	move.l	a1,d1
	sub.l	a0,d1
	addq.l	#2,d1
	moveq	#2,d0
	bsr	.copy
	lea	cv_n_stm(pc),a0		; $FFFF 3 : |cos| then |sin| (360 bytes each)
	moveq	#0,d0
	lea	cv_tmp,a1
	bsr	cv_block
	tst.l	d0
	bmi	.e
	lea	cv_tmp+CV_TRIG_COS,a0
	lea	cv_tmp+$20000,a1
	move.w	#360-1,d0
.tc:	move.b	(a0)+,(a1)+
	dbra	d0,.tc
	lea	cv_tmp+CV_TRIG_SIN,a0
	move.w	#360-1,d0
.ts:	move.b	(a0)+,(a1)+
	dbra	d0,.ts
	lea	cv_tmp+$20000,a0
	move.l	#720,d1
	moveq	#3,d0
	bsr	.copy
	tst.w	cv_out			; (streamed : the header, in its place)
	beq.s	.nw
	tst.b	cv_wbad
	bne.s	.e
	clr.w	-(sp)			; Fseek(0, handle, from the start)
	move.w	cv_out,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	cv_dstart,d0
	sub.l	a5,d0
	move.l	a5,a0
	bsr	.write
	bmi.s	.e
.nw:	move.l	a3,d0
	sub.l	a5,d0
	add.l	cv_flushed,d0
	bra.s	.f
.e:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts
; a0 = data, d1.l = their length, d0.w = block : an entry of file $FFFF, as it is
.copy:	move.w	#$ffff,(a4)+
	move.w	d0,(a4)+
	move.w	#1,(a4)+
	clr.w	(a4)+
	move.l	a3,d0
	sub.l	a5,d0
	add.l	cv_flushed,d0
	move.l	d0,(a4)+
	move.l	d1,(a4)+
	bra.s	.c2
.c1:	move.b	(a0)+,(a3)+
.c2:	subq.l	#1,d1
	bpl.s	.c1
.pad:	move.l	a3,d0			; (each content padded to 4, from the start of the data)
	sub.l	cv_dstart,d0
	and.w	#3,d0
	beq.s	.pd
	clr.b	(a3)+
	bra.s	.pad
.pd:	tst.w	cv_out			; (streamed : what is there goes to the file, room for the next)
	beq.s	.pe
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	cv_dstart,a0
	move.l	a3,d0
	sub.l	a0,d0
	add.l	d0,cv_flushed
	move.l	a0,a3
	bsr	.write
	bpl.s	.pw
	st	cv_wbad
.pw:	movem.l	(sp)+,d0-d2/a0-a2
.pe:	rts
; a0 = data, d0.l = length -> N = 1 if they are not all written (a disk full)
.write:	move.l	d0,-(sp)
	move.l	a0,-(sp)		; Fwrite(handle, length, data)
	move.l	d0,-(sp)
	move.w	cv_out,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	(sp)+,d0
	beq.s	.wok
	moveq	#-1,d0
	rts
.wok:	moveq	#0,d0
	rts
; d6 = 0 : d7.w + the number of the blocks not empty ; 1 : the blocks written -> N = 1 on an error
.blocks:
	lea	cv_iblocks,a2
.bf:	clr.w	cv_ifirst
	move.w	(a2)+,d5		; file
	bmi.s	.bsm
	move.w	d5,d0
	bsr	cv_fname
	lea	cv_iname,a1
.bn:	move.b	(a0)+,(a1)+
	bne.s	.bn
	bsr	.bentry
	bmi.s	.ber
	bra.s	.bf
.bsm:	lea	cv_sm_iblocks,a2	; SM files (name inline)
.sf:	move.w	(a2)+,d5
	bmi.s	.bok
	lea	cv_iname,a1
.sn:	move.b	(a2)+,(a1)+
	bne.s	.sn
	move.l	a2,d0
	addq.l	#1,d0
	bclr	#0,d0
	move.l	d0,a2
	move.w	(a2)+,cv_ifirst		; (the number of its first block : PLANETS1.VGA follows PLANETS.VGA)
	bsr	.bentry
	bmi.s	.ber
	bra.s	.sf
.bok:	moveq	#0,d0
	rts
.ber:	moveq	#-1,d0
	rts
.bentry:
	move.w	(a2)+,d4		; count, or -1 : all
	bpl.s	.bl
	lea	cv_iname,a0
	bsr	cv_entries
	tst.l	d0
	bmi.s	.bter
	move.w	d0,d4
	moveq	#0,d3			; (blocks 0 to n - 1)
	bra.s	.ba2
.ba:	move.w	d3,d0
	bsr	.one
	bmi.s	.bter
	addq.w	#1,d3
.ba2:	dbra	d4,.ba
	moveq	#0,d0
	rts
.bl:	bra.s	.bl2
.bl1:	move.w	(a2)+,d0
	bsr	.one
	bmi.s	.bter
.bl2:	dbra	d4,.bl1
	moveq	#0,d0
	rts
.bter:	moveq	#-1,d0
	rts
; d0.w = block of the file cv_iname (number d5) : counted (d6 = 0) or written -> N = 1 on an error
.one:	movem.l	d0-d5/a0-a2,-(sp)
	move.w	d0,d3
	lea	cv_iname,a0
	bsr	cv_entry
	tst.l	d0
	bmi	.oe
	cmp.b	#$ff,d4			; (empty : skipped)
	beq.s	.ok
	cmp.l	d1,d2
	beq.s	.ok
	tst.w	d6
	bne.s	.ow
	addq.w	#1,d7
	bra.s	.ok
.ow:	lea	cv_iname,a0
	move.w	d3,d0
	lea	cv_tmp,a1
	bsr	cv_block
	tst.l	d0
	bmi	.oe
	beq.s	.ok
	move.w	d5,(a4)+		; file, block
	move.w	d3,d1
	add.w	cv_ifirst,d1
	move.w	d1,(a4)+
	move.l	d0,d1
	tst.w	d5			; (file 0 : as it is)
	beq.s	.raw
	lea	cv_tmp,a0
	bsr	cv_prepare
	tst.l	d0
	bmi.s	.raw
	clr.w	(a4)+			; prepared
	clr.w	(a4)+
	move.l	a3,d1
	sub.l	a5,d1
	add.l	cv_flushed,d1
	move.l	d1,(a4)+
	move.l	d0,(a4)+
	add.l	d0,a3
	bra.s	.op
.raw:	move.w	#1,(a4)+
	clr.w	(a4)+
	move.l	a3,d0
	sub.l	a5,d0
	add.l	cv_flushed,d0
	move.l	d0,(a4)+
	move.l	d1,(a4)+
	lea	cv_tmp,a0
	bra.s	.r2
.r1:	move.b	(a0)+,(a3)+
.r2:	subq.l	#1,d1
	bpl.s	.r1
.op:	bsr	.pad
.ok:	movem.l	(sp)+,d0-d5/a0-a2
	moveq	#0,d0
	rts
.oe:	movem.l	(sp)+,d0-d5/a0-a2
	moveq	#-1,d0
	rts

; a0 = a block, d1.l = its length : prepared at a3 (make_images.prepare : a collection of images ; per image its
; 4 extents, then its segments sorted by line (stable), without RLE : length, x, y (words), pixels (even), then a
; word 0) -> d0.l = the length written, or -1 (not a collection of images : the block kept as it is)
cv_prepare:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	a0,a6			; block
	move.l	d1,d7			; its length
	cmp.l	#8,d7
	bcs	.no
	bsr	cv_long
	cmp.l	d7,d0
	bne	.no
	lea	4(a6),a0
	bsr	cv_long
	move.l	d0,d6			; first
	cmp.l	#8,d6
	bcs	.no
	cmp.l	d7,d6
	bhi	.no
	moveq	#3,d0
	and.l	d6,d0
	bne	.no
	lea	4(a6),a0		; the offsets <= length
	lea	(a6,d6.l),a1
.oc:	cmp.l	a1,a0
	bcc.s	.oc2
	bsr	cv_long
	cmp.l	d7,d0
	bhi	.no
	addq.l	#4,a0
	bra.s	.oc
.oc2:	move.l	d6,d5
	lsr.l	#2,d5
	subq.l	#1,d5			; number of the images
	move.l	a3,a5			; output
	move.l	d5,(a5)
	move.l	d5,d0
	lsl.l	#2,d0
	lea	4(a5,d0.l),a4		; (the first image)
	moveq	#0,d4			; i
.im:	cmp.l	d5,d4
	bcc.s	.done
	move.l	a4,d0			; its offset
	sub.l	a5,d0
	move.l	d4,d1
	lsl.l	#2,d1
	move.l	d0,4(a5,d1.l)
	lea	4(a6,d1.l),a0
	bsr	cv_long
	bsr	cv_image
	bmi	.no
	addq.l	#1,d4
	bra.s	.im
.done:	move.l	a4,d0
	sub.l	a5,d0
	bra.s	.f
.no:	moveq	#-1,d0
.f:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; a6 = block, d7.l = its length, d0.l = offset of an image : prepared at a4 (a4 advanced) -> N = 1 if its data
; run out of the block (an exception of the Python : not an image block)
cv_image:
	movem.l	d0-d7/a0-a3/a5-a6,-(sp)
	move.l	d0,d5			; o
	moveq	#4-1,d3			; the 4 extents (words)
	move.l	d5,d1
.x:	bsr	.wle
	move.w	d0,(a4)+
	addq.l	#2,d1
	dbra	d3,.x
	lea	cv_segs,a2		; the segments : y, x, length (words), pixels (long : in cv_pix)
	lea	cv_pix,a3
	moveq	#0,d6			; their number
	move.l	d5,d1
	addq.l	#8,d1			; i
.s:	bsr	.wle			; key
	tst.w	d0
	beq	.sort
	move.w	d0,d2			; (key)
	addq.l	#2,d1
	bsr	.wle
	move.w	d0,2(a2)		; x
	addq.l	#2,d1
	bsr	.wle
	move.w	d0,(a2)			; y
	addq.l	#2,d1
	move.l	a3,6(a2)
	moveq	#0,d3
	move.w	d2,d3
	lsr.w	#1,d3			; n
	move.l	a3,a1			; (start of its pixels)
	btst	#0,d2
	beq.s	.raw
.r:	move.l	a3,d0			; RLE : until n pixels
	sub.l	a1,d0
	cmp.l	d3,d0
	bcc.s	.cut
	cmp.l	d7,d1
	bcc	.no
	moveq	#0,d2
	move.b	(a6,d1.l),d2		; c
	addq.l	#1,d1
	lsr.w	#1,d2
	bcc.s	.rc
	cmp.l	d7,d1			; repeated : c >> 1 times the next byte
	bcc	.no
	move.b	(a6,d1.l),d0
	addq.l	#1,d1
	bra.s	.rr2
.rr:	move.b	d0,(a3)+
.rr2:	dbra	d2,.rr
	bra.s	.r
.rc:	bra.s	.rc2			; copied : the next c >> 1 bytes (what remains of the block)
.rc1:	cmp.l	d7,d1
	bcc.s	.rc3
	move.b	(a6,d1.l),(a3)+
.rc3:	addq.l	#1,d1
.rc2:	dbra	d2,.rc1
	bra.s	.r
.cut:	lea	(a1,d3.l),a3		; (px[:n])
	bra.s	.sn
.raw:	bra.s	.rw2			; as it is : n bytes (what remains of the block)
.rw1:	cmp.l	d7,d1
	bcc.s	.rw3
	move.b	(a6,d1.l),(a3)+
.rw3:	addq.l	#1,d1
.rw2:	dbra	d3,.rw1
.sn:	move.l	a3,d0			; its length
	sub.l	a1,d0
	move.w	d0,4(a2)
	lea	10(a2),a2
	addq.w	#1,d6
	bra	.s
.sort:	lea	cv_order,a0		; stable sort by y (insertion) : indices
	moveq	#0,d0
	bra.s	.o2
.o1:	move.w	d0,(a0,d0.w*2)
	addq.w	#1,d0
.o2:	cmp.w	d6,d0
	bcs.s	.o1
	lea	cv_segs,a1
	moveq	#1,d2			; i
	bra.s	.q4
.q1:	move.w	(a0,d2.w*2),d3		; the element
	move.w	d3,d0
	mulu	#10,d0
	move.w	(a1,d0.l),d4		; its y
	move.w	d2,d1			; j
.q2:	subq.w	#1,d1
	bmi.s	.q3
	move.w	(a0,d1.w*2),d0
	mulu	#10,d0
	cmp.w	(a1,d0.l),d4		; (strictly smaller : stays after the equal ones)
	bge.s	.q3
	move.w	(a0,d1.w*2),2(a0,d1.w*2)
	bra.s	.q2
.q3:	move.w	d3,2(a0,d1.w*2)
	addq.w	#1,d2
.q4:	cmp.w	d6,d2
	bcs.s	.q1
	moveq	#0,d2			; written in that order
	bra.s	.w4
.w1:	move.w	(a0,d2.w*2),d0
	mulu	#10,d0
	lea	(a1,d0.l),a2
	move.w	4(a2),d3
	move.w	d3,(a4)+		; length, x, y
	move.w	2(a2),(a4)+
	move.w	(a2),(a4)+
	move.l	6(a2),a3
	bra.s	.w3
.w2:	move.b	(a3)+,(a4)+
.w3:	dbra	d3,.w2
	move.l	a4,d0
	btst	#0,d0
	beq.s	.w5
	clr.b	(a4)+
.w5:	addq.w	#1,d2
.w4:	cmp.w	d6,d2
	bcs.s	.w1
	clr.w	(a4)+			; end
	move.l	a4,cv_a4
	movem.l	(sp)+,d0-d7/a0-a3/a5-a6
	move.l	cv_a4,a4
	moveq	#0,d0
	rts
.no:	movem.l	(sp)+,d0-d7/a0-a3/a5-a6
	moveq	#-1,d0
	rts
; d1.l = an offset in the block -> d0.w = the little-endian word there (what remains of the block)
.wle:	moveq	#0,d0
	cmp.l	d7,d1
	bcc.s	.wl
	move.l	d1,d0
	addq.l	#1,d0
	cmp.l	d7,d0
	bcc.s	.w1b
	move.b	1(a6,d1.l),d0
	lsl.w	#8,d0
	move.b	(a6,d1.l),d0
	rts
.w1b:	moveq	#0,d0
	move.b	(a6,d1.l),d0
.wl:	rts

; --- recognition of the copy (docs/diffusion.md E4) ---------------------------------------------------------
; -> d0 = 0, or the address of the message that names the file.
; Two phases : cv_manifest_var (files that differ between the GOG and disk versions, with multiple accepted
; fingerprints per file), then cv_manifest (files identical across versions, one fingerprint each).
cv_check:
	movem.l	d1-d7/a0-a6,-(sp)
	lea	cv_crc,a1		; the table of the CRC32 (polynomial $edb88320, reflected)
	moveq	#0,d1
.t:	move.l	d1,d0
	moveq	#8-1,d2
.tb:	lsr.l	#1,d0
	bcc.s	.tn
	eor.l	#$edb88320,d0
.tn:	dbra	d2,.tb
	move.l	d0,(a1)+
	addq.w	#1,d1
	cmp.w	#256,d1
	bne.s	.t

	; phase 1 : variant files (cv_manifest_var : count.w, count × (size.l, crc32.l), name, 0 ; end : count = 0)
	lea	cv_manifest_var,a4
.vf:	moveq	#0,d7
	move.w	(a4)+,d7		; count of accepted fingerprints
	beq.s	.vc			; 0 = end of variants
	move.l	a4,a6			; a6 = start of fingerprint pairs
	move.l	d7,d4			; d4 = count (saved)
	lsl.w	#3,d7			; count * 8 bytes per pair
	lea	(a4,d7.w),a4		; skip pairs -> name
	move.l	a4,a3			; name
.vs:	tst.b	(a4)+
	bne.s	.vs
	move.l	a4,d0
	addq.l	#1,d0
	and.w	#-2,d0
	move.l	d0,a4			; a4 = next entry
	clr.b	cv_kept
	move.l	a3,a0
	moveq	#0,d0
	move.l	#CV_FILE_MAX,d1
	lea	cv_file,a1
	bsr	cv_read
	tst.l	d0
	bmi	.miss
	move.l	d0,d5			; d5 = actual file size
	; compute CRC32 of the file
	lea	cv_file,a0
	lea	cv_crc,a1
	moveq	#-1,d0
	moveq	#0,d2
	move.l	d5,d7			; d7 = byte counter for the CRC loop
.vc1:	move.b	(a0)+,d2
	eor.b	d0,d2
	lsr.l	#8,d0
	move.l	(a1,d2.w*4),d3
	eor.l	d3,d0
	subq.l	#1,d7
	bne.s	.vc1
	not.l	d0			; d0 = actual CRC32, d5 = actual size
	; check (d5, d0) against each accepted (size, CRC32) pair at a6
	move.l	a6,a0
	move.l	d4,d7			; d7 = count (from d4)
.va:	cmp.l	(a0)+,d5		; size
	bne.s	.vn
	cmp.l	(a0)+,d0		; CRC32
	beq.s	.vf			; match -> next variant file
	bra.s	.va2
.vn:	addq.l	#4,a0			; skip CRC32
.va2:	subq.w	#1,d7
	bne.s	.va
	bra.s	.bad			; no fingerprint matched

	; phase 2 : common files (cv_manifest : size.l, crc32.l, name, 0 ; end : size = -1)
.vc:	lea	cv_manifest,a4
.f:	move.l	(a4)+,d5		; size
	bmi.s	.ok
	move.l	(a4)+,d6		; CRC32
	move.l	a4,a3			; name
.s:	tst.b	(a4)+
	bne.s	.s
	move.l	a4,d0
	addq.l	#1,d0
	and.w	#-2,d0
	move.l	d0,a4
	clr.b	cv_kept
	move.l	a3,a0
	moveq	#0,d0
	move.l	#CV_FILE_MAX,d1
	lea	cv_file,a1
	bsr	cv_read
	tst.l	d0
	bmi.s	.miss
	cmp.l	d5,d0
	bne.s	.bad
	lea	cv_file,a0
	lea	cv_crc,a1
	moveq	#-1,d0
	moveq	#0,d2
.c:	move.b	(a0)+,d2
	eor.b	d0,d2
	lsr.l	#8,d0
	move.l	(a1,d2.w*4),d3
	eor.l	d3,d0
	subq.l	#1,d5
	bne.s	.c
	not.l	d0
	cmp.l	d6,d0
	beq.s	.f
.bad:	lea	cv_t_bad(pc),a2
	bra.s	.m
.miss:	lea	cv_t_miss(pc),a2
.m:	lea	cv_msg,a1		; message : the name, then what is wrong
.n:	move.b	(a3)+,(a1)+
	bne.s	.n
	subq.l	#1,a1
.t2:	move.b	(a2)+,(a1)+
	bne.s	.t2
	lea	cv_msg,a0
	move.l	a0,d0
	bra.s	.r
.ok:	moveq	#0,d0
.r:	movem.l	(sp)+,d1-d7/a0-a6
	rts
cv_t_miss:	dc.b	" missing",0
cv_t_bad:	dc.b	" : unrecognised version",0

cv_n_tm:	dc.b	"TM.DRV",0
cv_n_pal:	dc.b	"GAMEDAT",92,"GAME.PAL",0
cv_n_stm:	dc.b	"SUPERTM.DRV",0

cv_n_camp:	dc.b	"CAMP.000",0
	even
cv_n_comm:	dc.b	"GAMEDAT",92,"COMMUNIC.DAT",0
cv_n_commsm2:	dc.b	"GAMEDAT",92,"COMMSM2.DAT",0
cv_n_brief:	dc.b	"BRIEFING.000",0
cv_n_module:	dc.b	"MODULE.000",0
cv_n_pcship:	dc.b	"PCSHIP.V00",0
cv_n_mid:	dc.b	"MIDGAME.V00",0

cv_n_music:	dc.b	"MUSIC.MID",0
cv_n_strax:	dc.b	"STRAX.DRV",0
cv_n_tim:	dc.b	"WINGLDR.TIM",0

cv_t_gamedat:	dc.b	"GAMEDAT",92,0		; (GAMEDAT\ : the backslash by its code)
	even

CV_BUF_SMALL	equ	$8000			; (INSTALL.DAT, small files)
CV_FILE_MAX	equ	$80000			; (the files of GAMEDAT : 516 KB at most)
; The converter's buffers come last in the program's BSS (flight_game.s) : after the data's load, all from
; cv_tail on is given back to the system (datafiles.i, data_free).
	section	bss
cv_tail:
cv_out:		ds.w	1		; cv_images : handle of the file written as it goes, 0 : all in memory
cv_mout:	ds.w	1		; cv_mission : likewise, its sections written one by one
cv_mbuf:	ds.l	1		; (its output)
cv_mhead:	ds.l	CV_NUM_CAMPS	; (its header)
cv_flushed:	ds.l	1		; (bytes of its data already written)
cv_wbad:	ds.b	1		; (a write failed)
		even
cv_stream_ptr:	ds.l	1		; (allocated buffer for cv_out, 0 : the game buffers before cv_tail)
cv_rfile:	ds.l	1		; (file of the lists of cv_replies, 0 : BRIEFING.00p)
cv_sect_base:	ds.l	1		; (base of the current campaign section)
cv_camp_next:	ds.l	1		; (pointer to the next campaign descriptor)
cv_camp_miss:	ds.l	1		; (pointer to the current campaign's missions table)
cv_camp_cpit:	ds.l	1		; (pointer to the current campaign's cockpits list)
cv_camp_mid:	ds.l	1		; (pointer to the current campaign's midgame systems)
cv_sm2_buf:	ds.b	256		; (a piece of SM2.EXE : cv_sm2)
cv_camp_sm2:	ds.w	1		; (1 : COMMSM2.DAT, 0 : COMMUNIC.DAT)
cv_buf:		ds.b	CV_BUF_SMALL
cv_name:	ds.b	64
cv_kept:	ds.b	64
cv_kept_len:	ds.l	1
cv_drv:		ds.b	$2000		; (STRAX.DRV block 0, then 1)
cv_tim:		ds.b	$10000		; (WINGLDR.TIM block 0)
cv_patch:	ds.b	8
cv_mname:	ds.b	16
cv_iname:	ds.b	16
cv_ifirst:	ds.w	1		; (cv_images : number of the first block of cv_iname)
cv_a4:		ds.l	1
cv_dstart:	ds.l	1
cv_segs:	ds.b	10*8192		; (an image's segments : cv_image)
cv_order:	ds.w	8192
cv_pix:		ds.b	$60000		; (an image's pixels)
	even
cv_le:		ds.b	$10000		; (the segment in the PC's order : MISSION.DAT)
cv_scr:		ds.b	$10000		; (zeros : cv_conv)
cv_tmp:		ds.b	$40000		; (a block)
cv_lzw_out:	ds.l	1
cv_lzw_pre:	ds.w	4096
cv_lzw_len:	ds.w	4096
cv_lzw_last:	ds.b	4096		; (right after cv_lzw_len : 8192(a4))
cv_crc:		ds.l	256
cv_msg:		ds.b	128
cv_file:	ds.b	CV_FILE_MAX
	even
	section	text
