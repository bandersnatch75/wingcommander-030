; pilots.i - entries of the graphics drivers of Wing Commander (TM.DRV, SUPERTM.DRV, block 0 : VGA)
; used by the display of the flight, in 68030, to the pixel like the model (tools-py/wc/pilots.py,
; itself checked against the original code). To include after scale.i (SCL_BPP = 1, SCL_LINE =
; 320).
;
; Memory of the PC : a5 = DGROUP (68000 order). Buffers in index (one byte per pixel), lines of STEP
; bytes : the screen (segment $A000, 320 x 200) and the view (segment VIEW_SEG, 232 x 81 ; Hornet : 105 lines) ; a
; descriptor (address in the DGROUP) gives the segment, the table of the lines (words of the DGROUP :
; offset of each line) and the clipping x0, y0, x1, y1. Far pointers (seg:off, longs)
; -> addresses : far_addr (image handles : segment $100 + file, offset block + 1 ->
; images.bin ; $A000, VIEW_SEG ; far heap $8000-$8FFF ; DGROUP).
; Parameters : variables p_xxx (p_desc, p_x, p_y, p_img, p_idx, p_angle, p_scl, p_flags, p_col ;
; p_dclip <> 0 : clipping p_clip instead of the descriptor's, copy made by the caller). The
; routines keep d4-d7/a2-a6.

VIEW_SEG		equ	$9000
SEG_DS		equ	$1231
STEP		equ	320
S_SCREEN		equ	1		; s_kind
S_VIEW		equ	2
SCR_WRITTEN	equ	200		; (disp_lines + SCR_WRITTEN : lines written other than by the copy of the view)

; A block read in the cache (img_on) : its use noted, for the least recently used (the word before the block).
; \1 = its address ; the flags are lost. Without the cache (all of IMAGES.DAT in memory) : nothing written.
IMG_TOUCH	macro
	tst.b	img_on
	beq.s	.t\@
	addq.l	#1,img_clock
	move.l	img_clock,-4(\1)
.t\@:
	endm

	section	text

; --- addresses -------------------------------------------------------------------------------------
; d0.l = far pointer -> a0 = address (branch not modelled if unknown). Modifies d0-d1.
far_addr:
	move.l	d0,d1
	swap	d1			; segment
	cmp.w	#$100,d1
	blo.s	.s
	cmp.w	#$200,d1
	blo	handle_addr
.s:	and.l	#$ffff,d0		; offset
	cmp.w	#$A000,d1
	bne.s	.v
	move.l	disp_screen,a0
	add.l	d0,a0
	rts
.v:	cmp.w	#VIEW_SEG,d1
	bne.s	.h1
	move.l	disp_view,a0
	add.l	d0,a0
	rts
.h1:	cmp.w	#$B000,d1		; (the hands' buffers : instruments.i HAND_SEG1 / 2)
	bne.s	.h2
	lea	hand_buf1,a0
	add.l	d0,a0
	rts
.h2:	cmp.w	#$B400,d1
	bne.s	.d
	lea	hand_buf2,a0
	add.l	d0,a0
	rts
.d:	cmp.w	#SEG_DS,d1
	bne.s	.t
	lea	(a5,d0.l),a0
	rts
.t:	tst.w	d1			; 0:0 (old message never shown, 0x2372e : the PC's vectors
	bne.s	.t1			;  ; the model : first MB at 0) : empty text
	tst.w	d0
	bne.s	.nm
	lea	.zero(pc),a0
	rts
.t1:	cmp.w	#$8000,d1
	blo.s	.nm
	cmp.w	#VIEW_SEG,d1
	bhs.s	.nm
	sub.w	#$8000,d1
	and.l	#$ffff,d1
	lsl.l	#4,d1
	add.l	d1,d0
	move.l	disp_heap,a0
	add.l	d0,a0
	rts
.nm:	move.w	d1,$3e0.w		; diagnostic : the bad segment
	move.w	d0,$3e2.w		; the offset
	move.l	(sp),$3e4.w		; the caller of far_addr
	INTERR	60			; (a segment the port does not know)
.zero:	dc.l	0

; d0.l = handle ($100 + file : offset block + 1) -> a0 = start of the block (images.bin). Modifies
; d0-d1.
handle_addr:
	move.l	d0,d1			; direct table (handles_init) : file < 64, block < 64
	swap	d1
	and.w	#$ff,d1
	cmp.w	#64,d1
	bhs.s	.l
	subq.w	#1,d0
	cmp.w	#64,d0
	bhs.s	.l0
	lsl.w	#6,d1
	add.w	d0,d1
	addq.w	#1,d0
	lea	hdl_table,a0
	move.l	(a0,d1.w*4),d1
	beq.s	.l
	move.l	d1,a0
	IMG_TOUCH	a0
	rts
.l0:	addq.w	#1,d0
.l:	cmp.l	disp_derp,d0		; (outside the table : search in images.bin)
	bne.s	.c
	move.l	disp_dera,a0
	IMG_TOUCH	a0
	rts
.c:	move.l	d0,disp_derp
	move.l	d2,-(sp)
	move.l	d0,d1
	swap	d1
	and.w	#$ff,d1			; file
	subq.w	#1,d0			; block
	move.l	disp_images,a0
	move.w	(a0)+,d2
	subq.w	#1,d2
.e:	cmp.w	(a0),d1
	bne.s	.n
	cmp.w	2(a0),d0
	beq.s	.ok
.n:	lea	16(a0),a0
	dbra	d2,.e
	move.l	(sp)+,d2
	clr.l	disp_derp
	INTERR	61			; (an image block missing from images.bin)
.ok:	tst.b	img_on
	beq.s	.ok1
	bsr	img_get			; (the cache : read if it is not there ; a block put out : disp_derp 0)
	bra.s	.ok2
.ok1:	move.l	8(a0),d0
	move.l	disp_images,a0
	add.l	d0,a0
.ok2:	move.l	a0,disp_dera
	move.l	(sp)+,d2
	rts

; direct table of the handles (file < 64, block < 64 -> address in images.bin, 0 : absent)
; from the header of images.bin. Keeps the registers.
handles_init:
	tst.b	img_on			; (the cache : the table follows it, img_get)
	bne	img_ret
	movem.l	d0-d2/a0-a2,-(sp)
	lea	hdl_table,a0
	move.w	#64*64-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	move.l	disp_images,a1
	move.w	(a1)+,d2
	subq.w	#1,d2
	lea	hdl_table,a2
.e:	move.w	(a1),d0			; file
	cmp.w	#64,d0
	bhs.s	.n
	move.w	2(a1),d1		; block
	cmp.w	#64,d1
	bhs.s	.n
	lsl.w	#6,d0
	add.w	d1,d0
	move.l	8(a1),d1
	add.l	disp_images,d1
	move.l	d1,(a2,d0.w*4)
.n:	lea	16(a1),a1
	dbra	d2,.e
	movem.l	(sp)+,d0-d2/a0-a2
img_ret:
	rts

; --- the cache of the blocks (little memory : IMAGES.DAT does not fit, datafiles.i) ------------------------
; Blocks read when they are needed, where there is room in img_base..img_end ; none : the least recently used
; put out (img_clock, the long before each block ; -1 : never, the file $FFFF). img_list : the blocks there,
; by address : start (that long), end, entry x 4. The pointers into a block stay good until the next miss
; that puts it out : it needs to be the oldest of all (tx_ctx notes its use of the font too).
; -DIMG_STRESS=size : the blocks copied from the whole of images.bin, kept at disp_images (aff68.py), into a
; cache of this size at IMG_STRESS_AT ; a block put out : checked unchanged, then spoilt.
IMG_MAX		equ	768		; (entries of IMAGES.DAT, 702 with the Secret Missions)
IMG_STRESS_AT	equ	$c00000

	ifd	IMG_STRESS
; First use : the cache empty, on. Keeps the registers.
img_start:
	tst.b	img_on
	bne	img_ret
	move.l	#IMG_STRESS_AT,img_base
	move.l	#IMG_STRESS_AT+IMG_STRESS,img_end
	endc
; The cache img_base..img_end, empty, on. Keeps the registers.
img_reset:
	movem.l	d0/a0,-(sp)
	clr.w	img_n
	clr.l	img_clock
	lea	img_ptr,a0
	move.w	#IMG_MAX-1,d0
.p:	clr.l	(a0)+
	dbra	d0,.p
	lea	hdl_table,a0
	move.w	#64*64-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	st	img_on
	movem.l	(sp)+,d0/a0
	rts

; a0 = entry of the header -> a0 = its block, in the cache (read if needed). Keeps the other registers.
img_get:
	movem.l	d0-d7/a1-a6,-(sp)
	move.l	a0,a2
	move.l	a0,d7
	sub.l	disp_images,d7
	subq.l	#2,d7
	lsr.l	#2,d7			; entry x 4
	lea	img_ptr,a1
	move.l	(a1,d7.l),d0
	beq.s	.miss
	move.l	d0,a0
	cmp.w	#$ffff,(a2)
	beq	.r
	IMG_TOUCH	a0
	bra	.r
.miss:	move.l	12(a2),d6		; its room : the long, the block, up to a long
	addq.l	#4+3,d6
	and.w	#$fffc,d6
.find:	lea	img_list,a3		; the first gap big enough
	move.w	img_n,d5
	move.l	img_base,d0
	bra.s	.f2
.f1:	move.l	(a3),d1
	sub.l	d0,d1
	cmp.l	d6,d1
	bhs.s	.place
	move.l	4(a3),d0
	lea	12(a3),a3
.f2:	dbra	d5,.f1
	move.l	img_end,d1
	sub.l	d0,d1
	cmp.l	d6,d1
	bhs.s	.place
	bsr	img_evict
	bra.s	.find
.place:	move.w	d5,d1			; d5 + 1 entries after a3 : moved up
	addq.w	#1,d1
	mulu	#12,d1
	lea	(a3,d1.l),a0
	lea	12(a0),a1
	lsr.w	#2,d1
	bra.s	.s2
.s1:	move.l	-(a0),-(a1)
.s2:	dbra	d1,.s1
	move.l	d0,(a3)
	add.l	d0,d6
	move.l	d6,4(a3)
	move.l	d7,8(a3)
	addq.w	#1,img_n
	move.l	d0,a4			; the long
	lea	4(a4),a0
	bsr	img_fetch
	lea	4(a4),a0
	moveq	#-1,d0			; (file $FFFF : stays)
	cmp.w	#$ffff,(a2)
	beq.s	.st
	addq.l	#1,img_clock
	move.l	img_clock,d0
.st:	move.l	d0,(a4)
	lea	img_ptr,a1
	move.l	a0,(a1,d7.l)
	move.w	(a2),d0
	cmp.w	#64,d0
	bhs.s	.r
	move.w	2(a2),d1
	cmp.w	#64,d1
	bhs.s	.r
	lsl.w	#6,d0
	add.w	d1,d0
	lea	hdl_table,a1
	move.l	a0,(a1,d0.w*4)
.r:	movem.l	(sp)+,d0-d7/a1-a6
	rts

; (handle_l, the cache on : the handle on the stack, taken off) Its block read if it exists. Keeps the registers.
img_load:
	movem.l	d0-d2/a0,-(sp)
	move.l	20(sp),d0
	move.w	d0,d1			; block
	subq.w	#1,d1
	swap	d0
	and.w	#$ff,d0			; file
	move.l	disp_images,a0
	move.w	(a0)+,d2
	subq.w	#1,d2
.e:	cmp.w	(a0),d0
	bne.s	.n
	cmp.w	2(a0),d1
	bne.s	.n
	bsr	img_get
	bra.s	.r
.n:	lea	16(a0),a0
	dbra	d2,.e
.r:	movem.l	(sp)+,d0-d2/a0
	move.l	(sp)+,(sp)		; (the return in the handle's place)
	rts

; The least recently used block put out. Modifies d0-d2/a0-a1.
img_evict:
	lea	img_list,a0
	moveq	#-1,d1
	move.w	img_n,d0
	bra.s	.c2
.c1:	move.l	(a0),a1
	move.l	(a1),d2
	cmp.l	d1,d2
	bhs.s	.c3
	move.l	d2,d1
	move.l	a0,img_old
.c3:	lea	12(a0),a0
.c2:	dbra	d0,.c1
	cmp.l	#-1,d1
	bne.s	.got
	INTERR	62			; (all of it in the file $FFFF : a cache far too small)
.got:	move.l	img_old,a0
	move.l	8(a0),d2		; entry x 4
	lea	img_ptr,a1
	clr.l	(a1,d2.l)
	move.l	d2,d1
	lsl.l	#2,d1
	move.l	disp_images,a1
	lea	2(a1,d1.l),a1		; its entry
	move.w	(a1),d0
	cmp.w	#64,d0
	bhs.s	.nt
	move.w	2(a1),d1
	cmp.w	#64,d1
	bhs.s	.nt
	lsl.w	#6,d0
	add.w	d1,d0
	move.l	a0,-(sp)
	lea	hdl_table,a0
	clr.l	(a0,d0.w*4)
	move.l	(sp)+,a0
.nt:	clr.l	disp_derp		; (the addresses kept)
	clr.l	tx_pol_key
	ifd	IMG_STRESS
	movem.l	a0-a2,-(sp)		; the block unchanged ? Then spoilt : a pointer kept shows
	move.l	(a0),a2
	addq.l	#4,a2
	move.l	12(a1),d0
	move.l	8(a1),a1
	add.l	disp_images,a1
	bra.s	.v2
.v1:	move.b	(a1)+,d1
	cmp.b	(a2),d1
	beq.s	.v3
	INTERR	64			; (a block changed by the game : read again, the change would be lost)
.v3:	move.b	#$a5,(a2)+
.v2:	subq.l	#1,d0
	bpl.s	.v1
	movem.l	(sp)+,a0-a2
	endc
	lea	12(a0),a1		; out of the list
	move.w	img_n,d0
	subq.w	#1,img_n
	move.l	a0,d1
	sub.l	#img_list,d1
	divu	#12,d1
	sub.w	d1,d0
	subq.w	#1,d0
	mulu	#3,d0
	bra.s	.m2
.m1:	move.l	(a1)+,(a0)+
.m2:	dbra	d0,.m1
	rts

; a0 = place, a2 = entry : the block read. Modifies d0-d2/a0-a1.
img_fetch:
	ifd	IMG_STRESS
	move.l	8(a2),a1
	add.l	disp_images,a1
	move.l	12(a2),d0
	bra.s	.c2
.c1:	move.b	(a1)+,(a0)+
.c2:	subq.l	#1,d0
	bpl.s	.c1
	else
	move.l	a0,-(sp)
	clr.w	-(sp)			; Fseek(offset, handle, from the start)
	move.w	img_fh,-(sp)
	move.l	8(a2),-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	(sp)+,a0
	tst.l	d0
	bmi.s	.e
	move.l	a0,-(sp)		; Fread(handle, size, place)
	move.l	12(a2),-(sp)
	move.w	img_fh,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	12(a2),d0
	beq.s	.f
.e:	INTERR	63			; (WCDATA\IMAGES.DAT unreadable : a disk error)
.f:
	endc
	rts

; d0.l = pointer of an image block, d1.w = index -> a0 = prepared image, Z = 1 if absent
; (null segment pointer, index outside the block). Modifies d0-d1.
image_addr:
	swap	d0			; handle of images.bin in hdl_table (file < 64, block
	cmp.w	#$100,d0		;  < 64) : read in place ; else by far_addr
	blo.s	.l0
	cmp.w	#$140,d0
	bhs.s	.l0
	sub.w	#$100,d0		; file
	lsl.w	#6,d0
	swap	d0
	subq.w	#1,d0			; block - 1
	cmp.w	#64,d0
	bhs.s	.l1
	move.l	d0,a0
	swap	d0
	add.w	a0,d0			; file x 64 + block - 1
	lea	hdl_table,a0
	move.l	(a0,d0.w*4),a0
	cmp.w	#0,a0
	bne.s	.hit
	move.w	d0,a0			; (absent from the table : handle rebuilt, far_addr)
	lsr.w	#6,d0
	add.w	#$100,d0
	swap	d0
	move.w	a0,d0
	and.w	#63,d0
	addq.w	#1,d0
	bra.s	.m
.l1:	addq.w	#1,d0			; (handle given back : block, then segment)
	swap	d0
	lsr.w	#6,d0
	add.w	#$100,d0
.l0:	swap	d0
.m:	move.l	d0,-(sp)
	swap	d0
	tst.w	d0
	beq.s	.non
	move.l	(sp),d0
	move.w	d1,-(sp)
	bsr	far_addr
	move.w	(sp)+,d1
	addq.l	#4,sp
.hit:	IMG_TOUCH	a0
.t:	and.l	#$ffff,d1
	cmp.l	(a0),d1
	bhs.s	.non0
	move.l	4(a0,d1.l*4),d0
	add.l	d0,a0
	moveq	#1,d0			; Z = 0
	rts
.non0:	moveq	#0,d0
	rts
.non:	addq.l	#4,sp
	moveq	#0,d0			; Z = 1
	rts

	ifnd	NO_SC_FAST
; d0.l = pointer of an image block -> a0 = the block (image_addr without the index), Z = 1 if absent.
; Modifies d0-d1. (scb_draw / scb_erase : once per frame.)
image_block:
	swap	d0			; handle of images.bin in hdl_table (file < 64, block
	cmp.w	#$100,d0		;  < 64) : read in place ; else by far_addr
	blo.s	.l0
	cmp.w	#$140,d0
	bhs.s	.l0
	sub.w	#$100,d0		; file
	lsl.w	#6,d0
	swap	d0
	subq.w	#1,d0			; block - 1
	cmp.w	#64,d0
	bhs.s	.l1
	move.l	d0,a0
	swap	d0
	add.w	a0,d0			; file x 64 + block - 1
	lea	hdl_table,a0
	move.l	(a0,d0.w*4),a0
	cmp.w	#0,a0
	bne.s	.hit
	move.w	d0,a0			; (absent from the table : handle rebuilt, far_addr)
	lsr.w	#6,d0
	add.w	#$100,d0
	swap	d0
	move.w	a0,d0
	and.w	#63,d0
	addq.w	#1,d0
	bra.s	.m
.l1:	addq.w	#1,d0			; (handle given back : block, then segment)
	swap	d0
	lsr.w	#6,d0
	add.w	#$100,d0
.l0:	swap	d0
.m:	move.l	d0,-(sp)
	swap	d0
	tst.w	d0
	beq.s	.non
	move.l	(sp),d0
	move.w	d1,-(sp)
	bsr	far_addr
	move.w	(sp)+,d1
	addq.l	#4,sp
.hit:	IMG_TOUCH	a0
.t:	moveq	#1,d0			; Z = 0
	rts
.non:	addq.l	#4,sp
	moveq	#0,d0			; Z = 1
	rts
	endc

; p_desc -> s_base (address of the segment), s_table (address of the table of the lines in a5),
; s_clip (clipping of the descriptor, or p_clip if p_dclip). Modifies d0-d1/a0-a1.
surface:
	moveq	#0,d0
	move.w	p_desc,d0
	tst.w	p_dclip			; same descriptor, unchanged contents : previous result
	bne.s	.c			; (s_* kept ; sf_desc reset by init_display)
	cmp.w	sf_desc,d0
	bne.s	.c
	lea	(a5,d0.l),a1
	lea	sf_copy,a0
	cmpm.l	(a0)+,(a1)+
	bne.s	.c
	cmpm.l	(a0)+,(a1)+
	bne.s	.c
	cmpm.l	(a0)+,(a1)+
	beq	.r
.c:	lea	(a5,d0.l),a1
	move.w	d0,sf_desc
	move.l	(a1),sf_copy
	move.l	4(a1),sf_copy+4
	move.l	8(a1),sf_copy+8
	tst.w	p_dclip
	beq.s	.k
	clr.w	sf_desc			; (imposed clipping : not kept)
.k:	bsr	txm_clear		; (pending text mark : for the old surface)
	moveq	#0,d1
	move.w	2(a1),d1
	lea	(a5,d1.l),a0
	move.l	a0,s_table
	move.w	(a1),d0
	swap	d0
	clr.w	d0
	bsr	far_addr
	move.l	a0,s_base
	moveq	#S_SCREEN,d1		; kind of the surface (mark_zone, pixel_addr)
	cmp.l	disp_screen,a0
	beq.s	.g
	moveq	#S_VIEW,d1
	cmp.l	disp_view,a0
	beq.s	.g
	moveq	#0,d1
.g:	move.b	d1,s_kind
	clr.w	s_dy			; (screen : first line of the table, in screen lines ;
	cmp.b	#S_SCREEN,d1		;  buffer of the briefing scene : 24)
	bne.s	.g2
	move.l	s_table,a0
	moveq	#0,d0
	move.w	(a0),d0
	divu	#320,d0
	move.w	d0,s_dy
.g2:	moveq	#0,d0
	move.w	p_desc,d0
	lea	4(a5,d0.l),a1
	tst.w	p_dclip
	beq.s	.d
	lea	p_clip,a1
.d:	move.l	(a1)+,s_clip
	move.l	(a1),s_clip+4
.r:	rts

; d1.w = x, d2.w = y, d0.w = end x (included) -> a0 = address of the pixel (surface) ; columns d1 to
; d0 of the line marked (screen or view, like mark_zone). Modifies d0.
pixel_addr:
	cmp.b	#S_SCREEN,s_kind
	bne.s	.v
	add.w	s_dy,d2			; (screen line)
	movem.l	d0-d3,-(sp)		; (cells of the gauges : x d1 to d0, line d2)
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	jg_dirty
	ifd	SCORE_SCREEN
	bsr	sc_dirty		; (score strip on the screen, cockpit.i)
	endc
	movem.l	(sp)+,d0-d3
	lea	disp_lines,a0
	st	SCR_WRITTEN(a0,d2.w)
	lea	ec_x0,a0
	cmp.w	(a0,d2.w*2),d1
	bge.s	.xe
	move.w	d1,(a0,d2.w*2)
.xe:	cmp.w	400(a0,d2.w*2),d0
	ble.s	.rs
	move.w	d0,400(a0,d2.w*2)
.rs:	sub.w	s_dy,d2
	bra.s	pixel_addr_raw
.v:	tst.b	s_kind
	beq.s	pixel_addr_raw
	cmp.w	vz_ymin,d2
	bge.s	.y0
	move.w	d2,vz_ymin
.y0:	cmp.w	vz_ymax,d2
	ble.s	.y1
	move.w	d2,vz_ymax
.y1:
	ifd	VZ_BLOCKS
	movem.l	d2-d4/a1,-(sp)		; (blocks of the columns d1 to d0)
	lea	vz_mask,a1
	add.w	d2,a1
	add.w	d2,a1
	move.w	d1,d2
	move.w	d0,d3
	bsr	vz_bits
	or.w	d4,(a1)
	movem.l	(sp)+,d2-d4/a1
	endc
	lea	vz_x0,a0
	cmp.w	(a0,d2.w*2),d1
	bge.s	.x
	move.w	d1,(a0,d2.w*2)
.x:	cmp.w	512(a0,d2.w*2),d0
	ble.s	pixel_addr_raw
	move.w	d0,512(a0,d2.w*2)
; the same, without mark
pixel_addr_raw:
	move.l	s_table,a0
	moveq	#0,d0
	move.w	(a0,d2.w*2),d0
	add.w	d1,d0			; (16-bit offset in the segment, like the original)
	move.l	s_base,a0
	add.l	d0,a0
	rts

; --- SUPERTM.DRV ---------------------------------------------------------------------------------
; parameters of scale.i from p_x, p_y, p_scl, p_angle, p_flags, the surface ; a0 = image
scl_params:
	move.w	p_x,scl_x
	move.w	p_y,scl_y
	move.w	p_scl,scl_s
	move.w	p_angle,d0
	bpl.s	.a
	add.w	#360,d0
.a:	cmp.w	#360,d0			; (360 : tables of the original read beyond, cos 255, sin 0,
	blt.s	.b			;  quadrant 0 : like 0 ; a planet of the campaign)
	sub.w	#360,d0
.b:	move.w	d0,scl_angle
	move.w	p_flags,d0
	and.w	#$30,d0
	move.w	d0,scl_flags
	move.l	s_clip,scl_clip
	move.l	s_clip+4,scl_clip+4
	move.l	s_table,a1
	moveq	#0,d0
	move.w	(a1),d0
	move.l	s_base,a1
	add.l	d0,a1
	move.l	a1,scl_target
	rts

; Entry 0 (0x15e9) : image p_img / p_idx scaled and turned (state of the rotation kept
; in scl_state). Lines of its box (0x708, that of the clearing) marked.
su_draw:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq.s	.f
	move.w	scl_state,-(sp)
	bsr	su_box_raw
	move.w	(sp)+,scl_state
	tst.w	scl_nboite
	beq.s	.d
	movem.w	scl_raw,d2-d3/d6-d7	; (x0, y0, x1, y1)
	move.w	d3,d0
	move.w	d7,d1
	move.w	d6,d3
	bsr	mark_zone
.d:	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	move.l	a0,-(sp)
	bsr	scl_params
	move.l	(sp)+,a0
	bsr	scl_draw
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

	ifnd	NO_SU_MARK
; su_draw for the view's objects (0x8939) : without the original's box first (0x708 : su_box_raw, only for the
; marks ; ~1/3 of the drawing's time) : the drawing's own box marked after it (scl_box, scl_nboite : every
; path of scl_draw sets them, all the pixels written inside). The same pixels ; marks only around them (the
; copy of the view compares what is marked : its result the same).
su_draw_m:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq.s	.f
	move.l	a0,-(sp)
	bsr	scl_params
	move.l	(sp)+,a0
	clr.w	scl_nboite
	bsr	scl_draw
	tst.w	scl_nboite
	beq.s	.f
	movem.w	scl_box,d2-d3/d6-d7	; (x0, y0, x1, y1)
	move.w	d3,d0
	move.w	d7,d1
	move.w	d6,d3
	bsr	mark_zone
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts
	endc

; lines d0.w to d1.w (included) of the surface marked, on their whole width (mark_zone).
; Keeps the registers.
mark_lines:
	movem.l	d2-d3,-(sp)
	moveq	#0,d2
	move.w	#$7000,d3
	bsr.s	mark_zone
	movem.l	(sp)+,d2-d3
	rts

; lines d0.w to d1.w, columns d2.w to d3.w (included) of the surface marked : screen (extent of
; each line, ec_x0 / ec_x1 : to convert ; SCR_WRITTEN : written other than by the copy of the
; view) or view (vz_x0 / vz_x1 : to copy). Keeps the registers.
mark_zone:
	tst.b	s_kind
	beq	.r			; (neither the screen nor the view)
	movem.l	d0-d1/a1,-(sp)
	cmp.b	#S_SCREEN,s_kind
	bne.s	.e
	add.w	s_dy,d0			; (screen lines)
	add.w	s_dy,d1
.e:
	tst.w	d0
	bpl.s	.a
	moveq	#0,d0
.a:	cmp.b	#S_VIEW,s_kind
	beq.s	.v
	cmp.w	#199,d1
	ble.s	.b
	move.w	#199,d1
.b:	bsr	jg_dirty		; (cells of the gauges, instruments.i)
	ifd	SCORE_SCREEN
	bsr	sc_dirty		; (score strip on the screen, cockpit.i)
	endc
	sub.w	d0,d1
	bmi	.f
	move.l	a0,-(sp)
	lea	disp_lines+SCR_WRITTEN,a1
	add.w	d0,a1
	lea	ec_x0,a0
	add.w	d0,a0
	add.w	d0,a0
.l:	st	(a1)+
	cmp.w	(a0),d2
	bge.s	.l1
	move.w	d2,(a0)
.l1:	cmp.w	400(a0),d3
	ble.s	.l2
	move.w	d3,400(a0)
.l2:	addq.l	#2,a0
	dbra	d1,.l
	move.l	(sp)+,a0
	bra.s	.f
.v:	cmp.w	#255,d1
	ble.s	.c
	move.w	#255,d1
.c:	sub.w	d0,d1
	bmi	.f
	cmp.w	vz_ymin,d0		; (lines marked : vz_ymin to vz_ymax, for vz_erase)
	bge.s	.c1
	move.w	d0,vz_ymin
.c1:	add.w	d0,d1
	cmp.w	vz_ymax,d1
	ble.s	.c2
	move.w	d1,vz_ymax
.c2:	sub.w	d0,d1
	lea	vz_x0,a1
	add.w	d0,a1
	add.w	d0,a1
	ifd	VZ_BLOCKS
	move.l	d4,-(sp)
	bsr	vz_bits			; (blocks of the columns d2 to d3 -> d4)
	endc
.m:
	ifd	VZ_BLOCKS
	or.w	d4,1024(a1)
	endc
	cmp.w	(a1),d2
	bge.s	.m1
	move.w	d2,(a1)
.m1:	cmp.w	512(a1),d3
	ble.s	.m2
	move.w	d3,512(a1)
.m2:	addq.l	#2,a1
	dbra	d1,.m
	ifd	VZ_BLOCKS
	move.l	(sp)+,d4
	endc
.f:	movem.l	(sp)+,d0-d1/a1
.r:	rts

; pending text mark (tx_chr) : consecutive characters (same lines, adjacent columns)
; merged into one area, marked before any change of surface (surface) and before the reads of the
; marks (su_copy, disp_convert). Keeps the registers.
txm_clear:
	tst.b	txm_n
	beq.s	.f
	sf	txm_n
	movem.l	d0-d3,-(sp)
	movem.w	txm_y0,d0-d3		; y0, y1, x0, x1
	bsr	mark_zone
	movem.l	(sp)+,d0-d3
.f:	rts

; written extents of the screen (ec_x0 / ec_x1 : to convert, display.i) all empty. Keeps
; the registers.
ec_erase:
	movem.l	d0-d1/a0,-(sp)
	lea	ec_x0,a0
	move.l	#$7FFF7FFF,d1
	moveq	#200/2-1,d0
.e:	move.l	d1,(a0)+
	dbra	d0,.e
	move.l	#$80008000,d1
	moveq	#200/2-1,d0
.e2:	move.l	d1,(a0)+
	dbra	d0,.e2
	movem.l	(sp)+,d0-d1/a0
	rts

; columns d2.w to d3.w of a line of the view -> d4.w : its blocks of 32 pixels (bits 0 to 9). Keeps the
; other registers.
vz_bits:
	movem.l	d2-d3,-(sp)
	tst.w	d2
	bpl.s	.a
	moveq	#0,d2
.a:	cmp.w	#319,d3
	ble.s	.b
	move.w	#319,d3
.b:	moveq	#0,d4
	cmp.w	d2,d3
	blt.s	.f
	lsr.w	#5,d2
	lsr.w	#5,d3
	moveq	#2,d4
	lsl.w	d3,d4
	subq.w	#1,d4
	moveq	#-1,d3
	lsl.w	d2,d3
	and.w	d3,d4
.f:	movem.l	(sp)+,d2-d3
	rts

; extents of the view all empty (vz_x0 = $7FFF, vz_x1 = -$8000). Keeps the registers.
; Only the lines marked since (vz_ymin to vz_ymax) ; vz_erase_all : all.
vz_erase_all:
	clr.w	vz_ymin
	move.w	#255,vz_ymax
vz_erase:
	movem.l	d0-d2/a0,-(sp)
	move.w	vz_ymin,d0
	move.w	vz_ymax,d2
	sub.w	d0,d2			; lines - 1
	bmi.s	.f
	lea	vz_x0,a0
	add.w	d0,a0
	add.w	d0,a0
	move.w	#$7FFF,d0
	move.w	#-$8000,d1
.e:	move.w	d0,(a0)
	move.w	d1,512(a0)
	ifd	VZ_BLOCKS
	clr.w	1024(a0)
	endc
	addq.l	#2,a0
	dbra	d2,.e
.f:	move.w	#256,vz_ymin
	move.w	#-1,vz_ymax
	movem.l	(sp)+,d0-d2/a0
	rts

; Bounding box of the drawing (0x708) not clipped -> scl_raw, scl_nboite = 1 (0 : outside the
; clipping, or image absent). Surface done.
su_box_raw:
	movem.l	d2-d7/a2-a6,-(sp)
	clr.w	scl_nboite
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq	.f
	move.l	a0,-(sp)
	bsr	scl_params
	move.l	(sp)+,a0
	move.w	scl_angle,d0		; angle 0-179 (half turn = two mirrors)
	move.w	scl_flags,d1
	cmp.w	#180,d0
	blo.s	.a
	sub.w	#180,d0
	eor.w	#$30,d1
.a:	tst.w	d0
	beq.s	.droit
	cmp.w	#90,d0
	beq.s	.droit
	move.w	#1,scl_single
	cmp.w	#$100,scl_s
	bhs.s	.ag
	bsr	rot_reduced
	bra.s	.r
.ag:	bsr	rot_enlarged
.r:	clr.w	scl_single
	bra	.f
.droit:	bsr	box_right
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Box of the angles 0 and 90 (0x7f8, 0x8be in reduction, 8-bit products ; 0xdea, 0x11b5 in
; enlargement) : a0 = image, d0 = angle (0 / 90), d1 = flags (after the half turn).
; Like scale.box.
box_right:
	move.w	(a0),d2			; ri
	move.w	2(a0),d3		; le
	move.w	4(a0),d4		; to
	move.w	6(a0),d5		; bo
	move.w	d3,bd_W
	add.w	d2,bd_W
	addq.w	#1,bd_W
	move.w	d4,bd_H
	add.w	d5,bd_H
	addq.w	#1,bd_H
	tst.w	d0
	bne.s	.q90
	move.w	d3,d6			; ex = le (ri if mirror $10)
	btst	#4,d1
	beq.s	.e1
	move.w	d2,d6
.e1:	move.w	d4,d7			; ey = to (bo if $20)
	btst	#5,d1
	beq.s	.e2
	move.w	d5,d7
.e2:	move.w	bd_W,bd_lx
	move.w	bd_H,bd_ly
	clr.w	bd_q90
	bra.s	.scl
.q90:	move.w	d5,d6			; ex = bo (f 0, $20) / to ($10, $30)
	btst	#4,d1
	beq.s	.e3
	move.w	d4,d6
.e3:	move.w	d3,d7			; ey = le (0, $10) / ri ($20, $30)
	btst	#5,d1
	beq.s	.e4
	move.w	d2,d7
.e4:	move.w	bd_H,bd_lx
	move.w	bd_W,bd_ly
	move.w	#1,bd_q90
.scl:	lea	scl_clip,a1
	moveq	#0,d5
	move.w	scl_s,d5
	cmp.w	#$100,d5
	bhs	.enl
	; reduction : 8-bit products
	move.w	scl_x,d0
	move.w	d6,d2
	bsr	.edge8			; d0 = x0, d3 = fx
	cmp.w	4(a1),d0
	bgt	.non
	move.w	d0,bd_x0
	move.w	d3,bd_fx
	move.w	scl_y,d0
	move.w	d7,d2
	bsr	.edge8
	cmp.w	6(a1),d0
	bgt	.non
	move.w	d0,bd_y0
	move.w	d3,bd_fy
	tst.w	bd_q90
	bne.s	.r90
	move.w	bd_lx,d2
	move.w	bd_fx,d3
	bsr	.long8
	add.w	bd_x0,d0
	cmp.w	(a1),d0
	blt	.non
	move.w	d0,bd_x1
	move.w	bd_ly,d2
	move.w	bd_fy,d3
	bsr	.long8
	add.w	bd_y0,d0
	cmp.w	2(a1),d0
	blt	.non
	move.w	d0,bd_y1
	bra	.aye
.r90:	move.w	bd_ly,d2		; (0x8be : y first)
	move.w	bd_fy,d3
	bsr	.long8
	add.w	bd_y0,d0
	cmp.w	2(a1),d0
	blt	.non
	move.w	d0,bd_y1
	move.w	bd_lx,d2
	move.w	bd_fx,d3
	bsr	.long8
	add.w	bd_x0,d0
	cmp.w	(a1),d0
	blt	.non
	move.w	d0,bd_x1
	bra	.aye
	; enlargement : 16-bit products ; 90 degrees : extent x + 1, fraction not inverted
.enl:	tst.w	bd_q90
	beq.s	.g0
	addq.w	#1,d6
.g0:	move.w	scl_x,d0
	move.w	d6,d2
	bsr	.edge16
	cmp.w	4(a1),d0
	bgt	.non
	move.w	d0,bd_x0
	move.w	d3,bd_fx
	move.w	scl_y,d0
	move.w	d7,d2
	bsr	.edge16
	cmp.w	6(a1),d0
	bgt	.non
	move.w	d0,bd_y0
	move.w	d3,bd_fy
	move.w	bd_lx,d2
	move.w	bd_fx,d3
	bsr	.long16
	tst.w	d0
	bmi	.non
	add.w	bd_x0,d0
	cmp.w	(a1),d0
	blt	.non
	move.w	d0,bd_x1
	move.w	bd_ly,d2
	move.w	bd_fy,d3
	bsr	.long16
	tst.w	d0
	bmi	.non
	add.w	bd_y0,d0
	cmp.w	2(a1),d0
	blt	.non
	move.w	d0,bd_y1
.aye:	lea	scl_raw,a1
	move.w	bd_x0,(a1)+
	move.w	bd_y0,(a1)+
	move.w	bd_x1,(a1)+
	move.w	bd_y1,(a1)
	move.w	#1,scl_nboite
	rts
.non:	clr.w	scl_nboite
	rts
; d0 = p, d2 = e -> d0 = p - ((e & $ff) x s >> 8), d3 = (-product) & $ff
.edge8:	moveq	#0,d3
	move.b	d2,d3
	mulu	d5,d3
	move.w	d3,d2
	lsr.w	#8,d2
	sub.w	d2,d0
	neg.w	d3
	and.w	#$ff,d3
	rts
; d2 = n, d3 = fraction -> d0 = ((n & $ff) x s >> 8 + carry of the low byte + fraction) & $ff + 1
.long8:	moveq	#0,d0
	move.b	d2,d0
	mulu	d5,d0
	moveq	#0,d2
	move.b	d0,d2
	add.w	d3,d2
	lsr.w	#8,d2			; carry
	lsr.w	#8,d0
	add.w	d2,d0
	and.w	#$ff,d0
	addq.w	#1,d0
	rts
; d0 = p, d2 = e -> d0 = p - (e x s >> 8 on 16 bits), d3 = fraction (0 deg : -product, 90 : product)
.edge16:
	moveq	#0,d3
	move.w	d2,d3
	mulu.l	d5,d3			; (s < $10000)
	move.l	d3,d2
	lsr.l	#8,d2
	sub.w	d2,d0
	tst.w	bd_q90
	bne.s	.b9
	neg.l	d3
.b9:	and.l	#$ff,d3
	rts
; d2 = n, d3 = fraction -> d0 = ((n x s + fraction) >> 8 on 16 bits) - 1
.long16:
	moveq	#0,d0
	move.w	d2,d0
	mulu.l	d5,d0
	add.l	d3,d0
	lsr.l	#8,d0
	subq.w	#1,d0
	rts

; Entry 1 (0x1532) : bounding box of the drawing, clipped, filled with p_col.
su_erase:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	su_box_raw
	tst.w	scl_nboite
	beq.s	.f
	movem.w	scl_raw,d0-d3
	bsr	fill_rect
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 2 (0x14ec) : unclipped box -> d0 = 1 (box in scl_raw : 4 words), or 0 (nothing).
; (the original stores it in a rectangle of its stack)
su_box:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	su_box_raw
	moveq	#0,d0
	tst.w	scl_nboite
	beq.s	.f
	moveq	#1,d0
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 10 ([7A5A]) : the clipping of p_desc copied into p_desc2 from the origin of its
; clipping (+4, +6 : full screen view at y = 24), clipped to p_desc2 ; lines marked (pixel_addr).
tm_copy:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	s_base,a2
	move.l	s_table,a3
	movem.w	s_clip,d4-d7		; sx0, sy0, sx1, sy1
	move.w	p_desc2,p_desc
	bsr	surface
	movem.w	s_clip,d0-d3		; dx0, dy0, dx1, dy1
	move.w	d0,tc_x0
	move.w	d3,tc_dy1
	sf	tc_direct		; (to the screen with a true colour screen : compared, written in true
	ifd	NO_TC_COPY		;  colour only where changed, like su_copy's .dir ; the lines not
	bra.s	.nd			;  marked for disp_convert ; -DNO_TC_COPY : the byte copy)
	endc
	tst.l	disp_tc
	beq.s	.nd
	move.l	s_base,a0
	cmp.l	disp_screen,a0
	bne.s	.nd
	st	tc_direct
.nd:
	move.w	d1,d3			; destination y (dy0, then + 1)
	sub.w	d4,d6			; n - 1 = min(sx1 - sx0, dx1 - dx0)
	sub.w	d0,d2
	cmp.w	d2,d6
	ble.s	.n
	move.w	d2,d6
.n:
	sub.w	d5,d7			; lines - 1
.l:	cmp.w	tc_dy1,d3
	bgt	.f
	move.w	tc_x0,d1
	move.w	d1,d0
	add.w	d6,d0
	move.w	d3,d2
	tst.b	tc_direct
	bne.s	.dl
	bsr	pixel_addr		; (a0 : destination)
	moveq	#0,d0
	move.w	(a3,d5.w*2),d0
	add.w	d4,d0
	lea	(a2,d0.l),a1
	move.w	d6,d0
.c:	move.b	(a1)+,(a0)+
	dbra	d0,.c
	bra	.nx
.dl:	movem.l	d0-d3,-(sp)		; marks as pixel_addr's, except the extents to convert (ec_x0)
	add.w	s_dy,d2
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	jg_dirty
	ifd	SCORE_SCREEN
	bsr	sc_dirty
	endc
	lea	disp_lines,a0
	st	SCR_WRITTEN(a0,d0.w)
	movem.l	(sp)+,d0-d3
	bsr	pixel_addr_raw		; (a0 : destination)
	moveq	#0,d0
	move.w	(a3,d5.w*2),d0
	add.w	d4,d0
	lea	(a2,d0.l),a1
	movem.l	d3-d7/a2-a4,-(sp)
	move.l	disp_screen,d7		; a2 = disp_tc - 2 x screen in index : the true colour pixel of
	add.l	d7,d7			;  the byte at address A is at a2 + 2 A
	move.l	disp_tc,a2
	sub.l	d7,a2
	move.l	disp_tc_pal,a3
	move.l	disp_tc_shd,a4		; (its byte in the shadow : A + a4)
	move.w	d6,d3
	addq.w	#1,d3			; bytes
	move.w	d3,d0
	lsr.w	#2,d0
	subq.w	#1,d0
	bmi.s	.dr
.dc:	cmpm.l	(a1)+,(a0)+
	dbne	d0,.dc
	beq.s	.dr
	move.l	-4(a1),d6
	move.l	d6,-4(a0)
	move.l	d6,-4(a4,a0.l)
	move.l	a0,d1
	add.l	d1,d1
	moveq	#0,d7
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a3,d7.w*2),-8(a2,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a3,d7.w*2),-6(a2,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a3,d7.w*2),-4(a2,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a3,d7.w*2),-2(a2,d1.l)
	dbra	d0,.dc
.dr:	and.w	#3,d3
	moveq	#0,d7
	bra.s	.db2
.db:	move.b	(a1)+,d6
	cmp.b	(a0)+,d6
	beq.s	.db2
	move.b	d6,-1(a0)
	move.b	d6,-1(a4,a0.l)
	move.b	d6,d7
	move.l	a0,d1
	add.l	d1,d1
	move.w	(a3,d7.w*2),-2(a2,d1.l)
.db2:	dbra	d3,.db
	movem.l	(sp)+,d3-d7/a2-a4
.nx:	addq.w	#1,d3
	addq.w	#1,d5
	dbra	d7,.l
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 3 (0x7454) : view (p_desc) copied to the screen (p_desc2) by the segments of entry p_rect
; of the table of the views (+4 : origin x, +6 : origin y of the view on the screen, then (x, y, n), end -1).
; View to the screen, same entry as the previous time : only the segments whose line of the view
; (lines of the view) or of the screen (SCR_WRITTEN) has been written since are copied (the others are
; already on the screen) ; marks cleared afterwards.
su_copy:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	txm_clear		; (pending text mark)
	bsr	surface
	move.l	s_base,a2
	move.l	s_table,a3
	move.w	p_desc2,p_desc
	bsr	surface
	move.l	s_base,a4
	move.l	s_table,a6
	moveq	#0,d0
	move.w	p_rect,d0
	lea	(a5,d0.l),a1
	sf	rc_all
	cmp.l	disp_view,a2
	bne.s	.t
	cmp.l	disp_screen,a4
	bne.s	.t
	cmp.w	rc_rect,d0
	beq.s	.t0
.t:	st	rc_all
.t0:	move.w	d0,rc_rect
	move.w	4(a1),d4		; ox
	move.w	6(a1),d5		; oy
	addq.l	#8,a1
	clr.w	rc_rest
	ifd	CHECK_VW
	move.l	a1,vw_list
	endc
	ifd	CHECK_RT
	sf	rt_check
	endc
	ifnd	NO_RT
	tst.b	rc_all			; (the segments by line : rt_build, rt_copy)
	bne.s	.nt
	tst.l	disp_tc
	beq.s	.s
	move.w	$9eb2(a5),d0		; (key : the cockpit's table of the views, the entry)
	swap	d0
	move.w	rc_rect,d0
	tst.b	rt_ok
	beq.s	.tb
	cmp.l	rt_key,d0
	beq.s	.tk
.tb:	move.l	d0,rt_key
	bsr	rt_build
	tst.b	rt_ok
	beq.s	.s
.tk:	bsr	rt_copy
	ifnd	CHECK_RT
	bra	.f
	endc
	ifd	CHECK_RT		; (check : the old copy after it, what it still writes counted : rt_bad)
	st	rt_check
	bra	.s
	endc
.nt:	sf	rt_ok			; (another surface or entry : built again next time)
	endc
	ifd	CHECK_RT
	sf	rt_check
	endc
.s:	sf	rs_on
	move.w	rc_rest,d3		; (continuation of a segment of several lines)
	bgt.s	.sl
	move.w	(a1)+,d1		; x
	cmp.w	#-1,d1
	beq	.f
	move.w	(a1)+,d2		; y
	move.w	(a1)+,d3		; n
	bra.s	.sd
.sl:	moveq	#0,d1			; next line, from x = 0
	move.w	rc_y,d2
	addq.w	#1,d2
.sd:	move.w	d1,d0			; segment of several lines (Hornet : (0, 19, 11840) ; the view
	add.w	d3,d0			;  and the screen have 320 bytes per line, the original copies it in one
	sub.w	#320,d0			;  block) : handled line by line (marks of each line)
	bgt.s	.sm
	moveq	#0,d0
	bra.s	.sn
.sm:	sub.w	d0,d3
.sn:	move.w	d0,rc_rest
	move.w	d2,rc_y
	move.w	d2,d6
	sub.w	d5,d6
	tst.b	rc_all
	bne	.o
	lea	disp_lines+SCR_WRITTEN,a0
	tst.b	(a0,d2.w)
	bne	.o			; (screen line written by something else : the whole segment)
	lea	vz_x0,a0		; written extent of the line of the view, in screen x
	move.w	(a0,d6.w*2),d7
	move.w	512(a0,d6.w*2),d0
	cmp.w	d7,d0
	blt	.s			; (nothing written : already on the screen)
	add.w	d4,d7
	add.w	d4,d0
	cmp.w	d1,d7			; start : max(x, x0)
	ble.s	.i1
	sub.w	d7,d3
	add.w	d1,d3
	move.w	d7,d1
.i1:	move.w	d1,d7			; end : min(x + n - 1, x1)
	add.w	d3,d7
	subq.w	#1,d7
	cmp.w	d7,d0
	bge.s	.i2
	move.w	d0,d3
	sub.w	d1,d3
	addq.w	#1,d3
.i2:	tst.w	d3
	ble	.s
	ifd	VZ_BLOCKS		; (only the blocks of 32 pixels written in the line of the view : runs of
	lea	vz_mask,a0		;  vz_mask ; an unwritten block is already on the screen)
	move.w	(a0,d6.w*2),rs_mask
	move.w	d1,rs_x			; (screen x)
	add.w	d1,d3
	move.w	d3,rs_end
	move.w	d6,rs_line
	st	rs_on
.rn:	move.w	rs_x,d1
	cmp.w	rs_end,d1
	bge	.s
	move.w	d1,d7			; block of the view
	sub.w	d4,d7
	bpl.s	.r0
	moveq	#0,d7
.r0:	lsr.w	#5,d7
	move.w	rs_mask,d0
	btst	d7,d0
	bne.s	.rb
	addq.w	#1,d7			; clean : the next block
	lsl.w	#5,d7
	add.w	d4,d7
	move.w	d7,rs_x
	bra	.rn
.rb:	addq.w	#1,d7			; run of written blocks
	cmp.w	#10,d7
	bhs.s	.rb1
	btst	d7,d0
	bne.s	.rb
.rb1:	lsl.w	#5,d7
	add.w	d4,d7			; (screen x after the run)
	cmp.w	rs_end,d7
	ble.s	.rb2
	move.w	rs_end,d7
.rb2:	move.w	d7,rs_x
	move.w	d7,d3
	sub.w	d1,d3
	move.w	rs_line,d6
	endc
.o:	cmp.w	jg_by0,d2		; (cells of the gauges on the line : jg_dirty)
	blt.s	.o1
	cmp.w	jg_by1,d2
	bgt.s	.o1
	movem.l	d0-d3,-(sp)
	move.w	d1,d0			; (x d1 to d1 + n - 1, line d2)
	add.w	d3,d0
	subq.w	#1,d0
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	jg_dirty
	movem.l	(sp)+,d0-d3
.o1:
	ifd	SCORE_SCREEN
	cmp.w	#SC_Y1,d2		; (score strip on the screen)
	bgt.s	.o2
	movem.l	d0-d3,-(sp)
	move.w	d1,d0
	add.w	d3,d0
	subq.w	#1,d0
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	sc_dirty
	movem.l	(sp)+,d0-d3
.o2:
	endc
	moveq	#0,d0
	move.w	(a3,d6.w*2),d0
	move.w	d1,d7
	sub.w	d4,d7
	add.w	d7,d0
	lea	(a2,d0.l),a0		; source
	moveq	#0,d0
	move.w	(a6,d2.w*2),d0
	add.w	d1,d0
	lea	(a4,d0.l),a5		; destination (a5 given back at the exit)
	cmp.l	disp_screen,a4
	bne.s	.e
	tst.l	disp_tc
	bne	.dir
	move.l	a3,-(sp)		; (whole line to convert)
	lea	ec_x0,a3
	clr.w	(a3,d2.w*2)
	move.w	#$7000,400(a3,d2.w*2)
	move.l	(sp)+,a3
.e:	move.w	d3,d0			; in longs, then the rest
	lsr.w	#2,d0
	bra.s	.cl2
.cl:	move.l	(a0)+,(a5)+
.cl2:	dbra	d0,.cl
	and.w	#3,d3
	bra.s	.c2
.c:	move.b	(a0)+,(a5)+
.c2:	dbra	d3,.c
	bra	.sx
; to the screen with a true colour screen (disp_tc) : each group of 4 pixels compared with the screen
; in index, written (index and true colour, palette disp_tc_pal) only if it has changed ; line not
; marked for the conversion (already done : one byte read less per unchanged pixel) ; the shadow written too (disp_tc_shd)
.dir:	movem.l	a3-a4/a6,-(sp)
	move.l	a4,d7			; a3 = disp_tc - 2 x screen in index : the true colour pixel of
	add.l	d7,d7			;  the byte at address A is at a3 + 2 A (computed only
	move.l	disp_tc,a3		;  when a group has changed)
	sub.l	d7,a3
	move.l	disp_tc_pal,a6
	move.l	disp_tc_shd,a4
	move.w	d3,d0
	lsr.w	#2,d0
	subq.w	#1,d0
	bmi.s	.dr
.dl:	cmpm.l	(a0)+,(a5)+
	dbne	d0,.dl			; (equal groups : two instructions per group)
	beq.s	.dr			; (all equal : Z of the last cmpm)
	move.l	-4(a0),d6
	move.l	d6,-4(a5)
	move.l	d6,-4(a4,a5.l)
	ifd	CHECK_RT
	tst.b	rt_check
	beq.s	.k1
	addq.l	#1,rt_bad
.k1:
	endc
	move.l	a5,d1
	add.l	d1,d1			; true colour pixels of the group : -8(a3,d1.l)
	moveq	#0,d7
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-8(a3,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-6(a3,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-4(a3,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-2(a3,d1.l)
	dbra	d0,.dl
.dr:	and.w	#3,d3
	moveq	#0,d7
	bra.s	.db2
.db:	move.b	(a0)+,d6
	cmp.b	(a5)+,d6
	beq.s	.db2
	ifd	CHECK_RT
	tst.b	rt_check
	beq.s	.k2
	addq.l	#1,rt_bad
.k2:
	endc
	move.b	d6,-1(a5)
	move.b	d6,-1(a4,a5.l)
	move.b	d6,d7
	move.l	a5,d1
	add.l	d1,d1
	move.w	(a6,d7.w*2),-2(a3,d1.l)
.db2:	dbra	d3,.db
	movem.l	(sp)+,a3-a4/a6
.sx:
	ifd	VZ_BLOCKS
	tst.b	rs_on			; (next run of the line)
	bne	.rn
	endc
	bra	.s
.f:
	ifd	CHECK_VW
	bsr	vw_check
	endc
	bsr	vz_erase		; marks cleared
	lea	disp_lines+SCR_WRITTEN,a0
	moveq	#200/4-1,d0
.z2:	clr.l	(a0)+
	dbra	d0,.z2
	movem.l	(sp)+,d2-d7/a2-a6
	rts

	ifd	CHECK_VW
; (check, -DCHECK_VW) after su_copy : every segment of the entry, the screen (a4, a6) against the view (a2, a3 ;
; d4, d5 = ox, oy) : the bytes differing added to vw_bad (BENCH : MEASURE VW n) : the marks missed something.
vw_check:
	movem.l	d0-d7/a0-a1,-(sp)
	move.l	vw_list,a1
	moveq	#0,d6			; (rest of a segment of several lines)
.s:	tst.w	d6
	bgt.s	.sl
	move.w	(a1)+,d1		; x
	cmp.w	#-1,d1
	beq.s	.f
	move.w	(a1)+,d2		; y
	move.w	(a1)+,d3		; n
	bra.s	.sd
.sl:	moveq	#0,d1
	addq.w	#1,d2
	move.w	d6,d3
.sd:	move.w	d1,d0			; (cut at the end of the line, like su_copy)
	add.w	d3,d0
	sub.w	#320,d0
	bgt.s	.sm
	moveq	#0,d0
	bra.s	.sn
.sm:	sub.w	d0,d3
.sn:	move.w	d0,d6
	move.w	d2,d7
	sub.w	d5,d7			; line of the view
	moveq	#0,d0
	move.w	(a3,d7.w*2),d0
	move.w	d1,d7
	sub.w	d4,d7
	add.w	d7,d0
	lea	(a2,d0.l),a0		; view
	moveq	#0,d0
	move.w	(a6,d2.w*2),d0
	add.w	d1,d0
	move.l	a4,d7
	add.l	d0,d7			; screen
	exg	d7,a1
	bra.s	.c2
.c:	cmpm.b	(a0)+,(a1)+
	beq.s	.c2
	addq.l	#1,vw_bad
.c2:	dbra	d3,.c
	exg	d7,a1
	bra.s	.s
.f:	movem.l	(sp)+,d0-d7/a0-a1
	rts
	section	bss
vw_list:	ds.l	1
vw_bad:		ds.l	1
	section	text
	endc

	ifnd	NO_RT
; a1 = segments (x, y, n ; -1 : end) of su_copy's entry -> rt_seg : the same segments cut by screen line
; (those of several lines as su_copy cuts them), grouped by line in the order of the lines : for each line
; with segments, y, count, then count x (x, n) ; y = -1 : end. rt_ok : done (0 : too many segments or a line
; outside the screen : su_copy goes through the list).
RT_MAX	equ	1024			; (words of rt_seg : 2 per line, 2 per segment, the end)
rt_build:
	movem.l	d0-d6/a0-a2,-(sp)
	sf	rt_ok
	lea	rt_cnt,a0
	moveq	#200/2-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	moveq	#0,d4			; pass 0 : counted, 1 : written
	moveq	#0,d6			; (words)
.p:	move.l	a1,a2
.w:	move.w	(a2)+,d1		; x
	cmp.w	#-1,d1
	beq.s	.we
	move.w	(a2)+,d2		; y
	move.w	(a2)+,d3		; n
.wl:	move.w	d1,d0			; (cut at the end of the line : su_copy's .sd)
	add.w	d3,d0
	sub.w	#320,d0
	bgt.s	.w1
	moveq	#0,d0
	bra.s	.w2
.w1:	sub.w	d0,d3
.w2:	cmp.w	#200,d2
	bhs	.x			; (outside the screen)
	tst.w	d4
	bne.s	.wf
	lea	rt_cnt,a0
	tst.w	(a0,d2.w*2)
	bne.s	.w3
	addq.w	#2,d6			; (the line's y, count)
.w3:	addq.w	#1,(a0,d2.w*2)
	addq.w	#2,d6
	bra.s	.wn
.wf:	lea	rt_pos,a0
	move.w	(a0,d2.w*2),d5
	addq.w	#4,(a0,d2.w*2)
	lea	rt_seg,a0
	move.w	d1,(a0,d5.w)
	move.w	d3,2(a0,d5.w)
.wn:	tst.w	d0
	ble.s	.w
	moveq	#0,d1			; (rest : the next line from x = 0)
	move.w	d0,d3
	addq.w	#1,d2
	bra.s	.wl
.we:	tst.w	d4
	bne.s	.ok
	cmp.w	#RT_MAX-1,d6
	bhi.s	.x
	lea	rt_cnt,a0		; headers ; rt_pos : first segment of each line (bytes)
	lea	rt_seg,a2
	moveq	#0,d1
.c:	move.w	(a0)+,d2
	beq.s	.c2
	move.w	d1,(a2)+		; y, count
	move.w	d2,(a2)+
	move.l	a2,d0
	sub.l	#rt_seg,d0
	move.w	d0,800-2(a0)		; (rt_pos)
	lsl.w	#2,d2
	add.w	d2,a2
.c2:	addq.w	#1,d1
	cmp.w	#200,d1
	blt.s	.c
	move.w	#-1,(a2)
	moveq	#1,d4
	bra	.p
.ok:	st	rt_ok
.x:	movem.l	(sp)+,d0-d6/a0-a2
	rts

; su_copy to the screen in true colour (disp_tc) through rt_seg : su_copy's .dir for the lines of the view
; written (vz_x0 / vz_x1) or of the screen (SCR_WRITTEN), each segment cut to the written extent ; the
; same bytes, true colour pixels, marks. A short loop (68030 : 256 bytes of instruction cache ; su_copy's
; whole path for a segment did not fit, each instruction read from the memory) : the rare parts (a group
; changed, the gauges' cells, the score) outside it. a2 = view, a3 its lines, a4 = screen, a6 its lines,
; d4 = ox, d5 = oy.
rt_copy:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	disp_tc,d0		; (the true colour pixel of the byte at A : rt_tcd + 2 A)
	move.l	a4,d1
	add.l	d1,d1
	sub.l	d1,d0
	move.l	d0,rt_tcd
	movem.l	a2-a4/a6,rt_vbase	; (the surfaces, ox, oy kept : a3 = rt_tcd, a6 = the palette, a4 =
	move.w	d4,rt_ox		;  vz_x0 for the loop ; d4, d5 : the changed groups' work)
	move.w	d5,rt_oy
	move.l	d0,a3
	move.l	disp_tc_pal,a6
	lea	vz_x0,a4
	lea	rt_seg,a1
.l:	move.w	(a1)+,d2		; y
	bmi	.e
	move.w	(a1)+,d3		; segments
	subq.w	#1,d3
	move.w	d2,d6
	sub.w	rt_oy,d6		; (line of the view)
	lea	disp_lines+SCR_WRITTEN,a0
	tst.b	(a0,d2.w)
	bne.s	.lw
	move.w	(a4,d6.w*2),d0		; written extent of the line of the view, in screen x
	move.w	512(a4,d6.w*2),d1
	cmp.w	d0,d1
	blt.s	.sk
	add.w	rt_ox,d0
	add.w	rt_ox,d1
.lh:	moveq	#0,d7			; rt_src : the view's byte of x = 0 of the screen ; rt_dst : the screen's
	move.l	rt_vtab,a0
	move.w	(a0,d6.w*2),d7
	move.l	rt_vbase,a0
	add.l	d7,a0
	sub.w	rt_ox,a0
	move.l	a0,rt_src
	move.l	rt_stab,a0
	move.w	(a0,d2.w*2),d7
	move.l	rt_sbase,a0
	add.l	d7,a0
	move.l	a0,rt_dst
	sf	rt_slow
	cmp.w	jg_by0,d2		; (cells of the gauges, score : rt_dirty for each segment)
	blt.s	.l1
	cmp.w	jg_by1,d2
	ble.s	.l2
.l1:
	ifd	SCORE_SCREEN
	cmp.w	#SC_Y1,d2
	bgt.s	.s
	else
	bra.s	.s
	endc
.l2:	st	rt_slow
	bra.s	.s
.lw:	move.w	#-$8000,d0		; (the whole segments)
	move.w	#$7fff,d1
	bra.s	.lh
.sk:	addq.w	#1,d3			; line skipped
	lsl.w	#2,d3
	add.w	d3,a1
	bra	.l
.s:	movem.w	(a1)+,d6-d7		; x, n -> x0 = max (x, d0), x1 = min (x + n - 1, d1)
	add.w	d6,d7
	subq.w	#1,d7
	cmp.w	d0,d6
	bge.s	.s1
	move.w	d0,d6
.s1:	cmp.w	d1,d7
	ble.s	.s2
	move.w	d1,d7
.s2:	sub.w	d6,d7			; n - 1
	bmi.s	.sn
	tst.b	rt_slow
	bne	.dirty
.sd:	move.l	rt_src,a0
	add.w	d6,a0
	move.l	rt_dst,a5
	add.w	d6,a5
	addq.w	#1,d7
	move.w	d7,d6
	lsr.w	#2,d6
	bra.s	.c2
.c:	cmpm.l	(a0)+,(a5)+
	bne	.chg
.c2:	dbra	d6,.c
	and.w	#3,d7
	bra.s	.b2
.b:	cmpm.b	(a0)+,(a5)+
	bne	.chb
.b2:	dbra	d7,.b
.sn:	dbra	d3,.s
	bra	.l
.e:	movem.l	(sp)+,d0-d7/a0-a6
	rts
; (rare parts)
.chg:	move.l	-4(a0),d4		; group changed : index and true colour (a6 : the palette, disp_tc_pal ;
	move.l	d4,-4(a5)		;  a3 : rt_tcd ; nothing saved : a close-up changes most groups)
	move.l	a5,d5			; (the shadow too : disp_tc_shd)
	add.l	disp_tc_shd,d5
	move.l	d5,a2
	move.l	d4,-4(a2)
	move.l	a5,d5
	add.l	d5,d5
	lea	-8(a3,d5.l),a2
	moveq	#0,d5
	rol.l	#8,d4
	move.b	d4,d5
	move.w	(a6,d5.w*2),(a2)+
	rol.l	#8,d4
	move.b	d4,d5
	move.w	(a6,d5.w*2),(a2)+
	rol.l	#8,d4
	move.b	d4,d5
	move.w	(a6,d5.w*2),(a2)+
	rol.l	#8,d4
	move.b	d4,d5
	move.w	(a6,d5.w*2),(a2)
	bra	.c2
.chb:	moveq	#0,d4			; byte changed
	move.b	-1(a0),d4
	move.b	d4,-1(a5)
	move.l	a5,d5
	add.l	d5,d5
	move.w	(a6,d4.w*2),-2(a3,d5.l)
	bra	.b2
.dirty:	movem.l	d0-d3,-(sp)		; cells of the gauges (and score) : x d6 to d6 + d7, line d2
	move.w	d6,d1
	move.w	d6,d0
	add.w	d7,d0
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	jg_dirty
	movem.l	(sp)+,d0-d3
	ifd	SCORE_SCREEN
	cmp.w	#SC_Y1,d2
	bgt.s	.dy
	movem.l	d0-d3,-(sp)
	move.w	d6,d1
	move.w	d6,d0
	add.w	d7,d0
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	sc_dirty
	movem.l	(sp)+,d0-d3
.dy:
	endc
	bra	.sd
	endc


; a0 = destination, d0.w + 1 bytes (nothing if d0 < 0) of colour d1.b, in longs (bus of
; the ST-RAM : 4 bytes per access instead of one). a0 advances ; d0-d1 destroyed.
fill_bytes:
	addq.w	#1,d0
	ble.s	.f
	move.l	d2,-(sp)
	and.l	#$ff,d1			; colour in the 4 bytes
	move.w	d1,d2
	lsl.w	#8,d2
	or.w	d2,d1
	move.w	d1,d2
	swap	d1
	move.w	d2,d1
	move.l	a0,d2			; (even address first)
	btst	#0,d2
	beq.s	.p
	move.b	d1,(a0)+
	subq.w	#1,d0
.p:	move.w	d0,d2
	lsr.w	#2,d2
	bra.s	.l2
.l:	move.l	d1,(a0)+
.l2:	dbra	d2,.l
	and.w	#3,d0
	bra.s	.b2
.b:	move.b	d1,(a0)+
.b2:	dbra	d0,.b
	move.l	(sp)+,d2
.f:	rts

; d1.w + 1 bytes (nothing if d1 < 0) from a1 to a0, in longs (the 68030 accepts odd
; addresses) then the rest. a0, a1 advance ; d1 destroyed.
copy_bytes:
	addq.w	#1,d1
	ble.s	.f
	move.w	d1,-(sp)
	lsr.w	#2,d1
	bra.s	.l2
.l:	move.l	(a1)+,(a0)+
.l2:	dbra	d1,.l
	move.w	(sp)+,d1
	and.w	#3,d1
	bra.s	.b2
.b:	move.b	(a1)+,(a0)+
.b2:	dbra	d1,.b
.f:	rts

; (d0, d1) - (d2, d3) limited to s_clip, filled with p_col (nothing if empty). Modifies d0-d3/a0-a1.
fill_rect:
	lea	s_clip,a1
	cmp.w	(a1),d0
	bge.s	.a
	move.w	(a1),d0
.a:	cmp.w	2(a1),d1
	bge.s	.b
	move.w	2(a1),d1
.b:	cmp.w	4(a1),d2
	ble.s	.c
	move.w	4(a1),d2
.c:	cmp.w	6(a1),d3
	ble.s	.d
	move.w	6(a1),d3
.d:	sub.w	d0,d2			; width - 1
	bmi.s	.f
	cmp.w	d1,d3
	blt.s	.f
	movem.l	d4-d5,-(sp)
	movem.l	d0-d3,-(sp)		; area : lines d1 to d3, columns d0 to d0 + d2
	exg	d0,d1			; (d0 = y0, d1 = x0)
	exg	d1,d3			; (d1 = y1, d3 = x0)
	add.w	d3,d2			; (d2 = x1)
	exg	d2,d3			; (d2 = x0, d3 = x1)
	bsr	mark_zone
	movem.l	(sp)+,d0-d3
	move.b	p_col+1,d5
	move.w	d1,d4
.l:	movem.w	d0/d2,-(sp)
	move.w	d0,d1
	move.w	d4,d2
	bsr	pixel_addr_raw
	movem.w	(sp)+,d0/d2
	move.w	d0,-(sp)
	move.w	d2,d0
	move.b	d5,d1
	bsr	fill_bytes
	move.w	(sp)+,d0
	addq.w	#1,d4
	cmp.w	d3,d4
	ble.s	.l
	movem.l	(sp)+,d4-d5
.f:	rts

; --- TM.DRV --------------------------------------------------------------------------------------
; Entry 6 (0xe86) : image p_img / p_idx without scale at (p_x, p_y) : segments of the image (opaque
; pixels), clipped ; segment with a null pointer or index outside the block : nothing.
tm_image:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq	.f
	movem.w	(a0),d4-d7		; area of the image marked once (extents : right,
	move.w	p_y,d0			; left, top, bottom around (p_x, p_y))
	move.w	d0,d1
	sub.w	d6,d0
	add.w	d7,d1
	move.w	p_x,d2
	move.w	d2,d3
	sub.w	d5,d2
	add.w	d4,d3
	bsr	mark_zone
	lea	8(a0),a2		; segments
	movem.w	s_clip,d4-d7		; x0, y0, x1, y1
	move.l	s_table,a3
	move.l	s_base,a4
	cmp.w	d4,d2			; whole image inside the clipping (extents : the segments are
	blt.s	.dec			;  all inside, checked by make_images.py) : nothing to clip
	cmp.w	d6,d3
	bgt.s	.dec
	cmp.w	d5,d0
	blt.s	.dec
	cmp.w	d7,d1
	bgt.s	.dec
	move.w	p_y,d0
	add.w	d0,d0
	add.w	d0,a3			; (table of the lines shifted by p_y)
	move.w	p_x,d4
.n:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	moveq	#0,d1
	move.w	(a3,d2.w*2),d1
	add.w	d0,d1
	add.w	d4,d1			; (16-bit offset, as below)
	cmp.w	#1,d3			; (a single point : most of the scenery's segments)
	bne.s	.n2
	move.b	(a2),(a4,d1.l)
	addq.l	#2,a2
	bra.s	.n
.n2:	lea	(a4,d1.l),a0
	move.w	d3,d1
	lsr.w	#2,d1
	bra.s	.nl2
.nl:	move.l	(a2)+,(a0)+
.nl2:	dbra	d1,.nl
	moveq	#3,d1
	and.w	d3,d1
	bra.s	.nb2
.nb:	move.b	(a2)+,(a0)+
.nb2:	dbra	d1,.nb
	btst	#0,d3			; (pixels rounded up to even)
	beq.s	.n
	addq.l	#1,a2
	bra.s	.n
.dec:	move.w	p_y,d0			; p_y outside +-$3F00 : y + p_y could overflow (16 bits)
	add.w	#$3F00,d0
	cmp.w	#$7E00,d0
	bhi	.s
	move.w	p_y,d0			; else : y of the image compared with y0 - p_y, y1 - p_y, table
	sub.w	d0,d5			; of the lines shifted by p_y, p_x in a6 (two reads
	sub.w	d0,d7			; less per segment)
	add.w	d0,d0
	add.w	d0,a3
	move.w	p_x,a6
.r:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	move.l	a2,a1			; pixels
	move.w	d3,d1
	addq.w	#1,d1
	and.w	#-2,d1
	add.w	d1,a2
	cmp.w	d5,d2
	blt	.r
	cmp.w	d7,d2
	bgt	.f			; (segments by increasing lines, make_images.py : the rest
				;  is also below the clipping)
	add.w	a6,d0			; X0
	cmp.w	#1,d3			; (a single point)
	bne.s	.r1
	cmp.w	d4,d0
	blt	.r
	cmp.w	d6,d0
	bgt	.r
	moveq	#0,d1
	move.w	(a3,d2.w*2),d1
	add.w	d0,d1
	move.b	(a1),(a4,d1.l)
	bra	.r
.r1:
	move.w	d0,d1
	add.w	d3,d1
	subq.w	#1,d1			; X1
	cmp.w	d4,d0
	bge.s	.rg
	sub.w	d0,a1			; (X0 < x0 : pixels skipped)
	add.w	d4,a1
	move.w	d4,d0
.rg:	cmp.w	d6,d1
	ble.s	.rd
	move.w	d6,d1
.rd:	sub.w	d0,d1
	bmi	.r
	moveq	#0,d3
	move.w	(a3,d2.w*2),d3
	add.w	d0,d3
	lea	(a4,d3.l),a0
	addq.w	#1,d1
	move.w	d1,d3
	lsr.w	#2,d3
	bra.s	.rl2
.rl:	move.l	(a1)+,(a0)+
.rl2:	dbra	d3,.rl
	and.w	#3,d1
	bra.s	.rb2
.rb:	move.b	(a1)+,(a0)+
.rb2:	dbra	d1,.rb
	bra	.r
.s:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	move.l	a2,a1			; pixels
	move.w	d3,d1
	addq.w	#1,d1
	and.w	#-2,d1
	add.w	d1,a2
	add.w	p_y,d2
	cmp.w	d5,d2
	blt	.s
	cmp.w	d7,d2
	bgt	.s
	add.w	p_x,d0			; X0
	move.w	d0,d1
	add.w	d3,d1
	subq.w	#1,d1			; X1
	cmp.w	d4,d0
	bge.s	.g
	sub.w	d0,a1			; (X0 < x0 : pixels skipped)
	add.w	d4,a1
	move.w	d4,d0
.g:	cmp.w	d6,d1
	ble.s	.dr
	move.w	d6,d1
.dr:	sub.w	d0,d1
	bmi	.s
	moveq	#0,d3
	move.w	(a3,d2.w*2),d3
	add.w	d0,d3
	lea	(a4,d3.l),a0
	addq.w	#1,d1			; (copy in place : short segments, no call)
	move.w	d1,d3
	lsr.w	#2,d3
	bra.s	.cl2
.cl:	move.l	(a1)+,(a0)+
.cl2:	dbra	d3,.cl
	and.w	#3,d1
	bra.s	.cb2
.cb:	move.b	(a1)+,(a0)+
.cb2:	dbra	d1,.cb
	bra	.s
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; extents of image p_img / p_idx -> d2 = ri, d3 = le, d4 = to, d5 = bo ; Z = 1 : image absent
image_extents:
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq.s	.f
	movem.w	(a0),d2-d5
	moveq	#1,d0
.f:	rts

	ifnd	NO_SC_FAST
; Small images of the view (the scenery's stars and fragments : 0x8939 / 0x8897, ~13 per frame) : tm_image and
; tm_erase_image without their frame (11 registers saved, a call per line), for an image wholly inside the
; clipping of the view : the same bytes written, the same marks of the view (mark_zone's) ; else the general
; routines. Keep the registers (like tm_*). An image wholly outside the clipping (more than half of the
; stars at a fight) is neither drawn nor marked.
sc_draw:
	movem.l	d0-d5/a0-a4,-(sp)
	bsr	surface
	cmp.b	#S_VIEW,s_kind
	bne	.g
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq	.f
	movem.w	(a0),d2-d5		; right, left, top, bottom
	bsr	scf_rect		; -> d0-d3 : y0, y1, x0, x1 ; Z = 1 : inside the clipping
	beq.s	.in
	bsr	scf_out			; wholly outside (most of the stars) : nothing drawn, no mark
	beq	.f			;  (tm_image marks its extents : copied for nothing)
	bra	.g
.in:
	bsr	scf_mark
	lea	8(a0),a2		; segments (tm_image's loop)
	move.l	s_table,a3
	move.l	s_base,a4
	move.w	p_y,d0
	add.w	d0,d0
	add.w	d0,a3
	move.w	p_x,d4
.n:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	moveq	#0,d1
	move.w	(a3,d2.w*2),d1
	add.w	d0,d1
	add.w	d4,d1
	cmp.w	#1,d3
	bne.s	.n2
	move.b	(a2),(a4,d1.l)
	addq.l	#2,a2
	bra	.n
.n2:	lea	(a4,d1.l),a0
	move.w	d3,d1
	lsr.w	#2,d1
	bra.s	.nl2
.nl:	move.l	(a2)+,(a0)+
.nl2:	dbra	d1,.nl
	moveq	#3,d1
	and.w	d3,d1
	bra.s	.nb2
.nb:	move.b	(a2)+,(a0)+
.nb2:	dbra	d1,.nb
	btst	#0,d3
	beq	.n
	addq.l	#1,a2
	bra	.n
.f:	movem.l	(sp)+,d0-d5/a0-a4
	rts
.g:	movem.l	(sp)+,d0-d5/a0-a4
	bra	tm_image

sc_erase:
	movem.l	d0-d5/a0-a3,-(sp)
	bsr	surface
	cmp.b	#S_VIEW,s_kind
	bne.s	.g
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_addr
	beq.s	.f
	movem.w	(a0),d2-d5
	bsr	scf_rect
	beq.s	.in
	bsr	scf_out			; wholly outside : nothing (fill_rect's clipping empties it)
	beq	.f
	bra	.g
.in:
	bsr	scf_mark
	move.b	p_col+1,d5		; lines y0 to y1, columns x0 to x1 in p_col (fill_rect's bytes)
	move.l	s_table,a1
	move.l	s_base,a2
	move.w	d3,d4
	sub.w	d2,d4			; width - 1
	sub.w	d0,d1			; lines - 1
.y:	moveq	#0,d2
	move.w	(a1,d0.w*2),d2
	add.w	d3,d2
	sub.w	d4,d2			; (x0)
	lea	(a2,d2.l),a0
	move.w	d4,d2
.x:	move.b	d5,(a0)+
	dbra	d2,.x
	addq.w	#1,d0
	dbra	d1,.y
.f:	movem.l	(sp)+,d0-d5/a0-a3
	rts
.g:	movem.l	(sp)+,d0-d5/a0-a3
	bra	tm_erase_image

; The scenery's images of a frame (0x8939 / 0x8897 : ~40 a frame at a fight, most of them outside the view) :
; the surface of the view, the block of the images (V_SCENERY), the clipping found once (scb_st : 0 at the
; start of the loop, 1 ready, 2 not usable : sc_draw / sc_erase) ; then for each one the index, its rectangle,
; nothing if wholly outside, drawn / erased here if wholly inside, else sc_draw / sc_erase. d1.w = index (p_idx,
; p_img, p_x, p_y set). Keep the registers.
scb_draw:
	movem.l	d0-d5/a0-a4,-(sp)
	bsr	scb_rect		; -> Z = 1 inside (d0-d3, a0), N = 1 outside, else partly / not usable
	bmi.s	.f
	bne.s	.g
	bsr	scf_mark
	lea	8(a0),a2		; segments (tm_image's loop)
	move.l	scb_table,a3
	move.l	scb_base,a4
	move.w	p_y,d0
	add.w	d0,d0
	add.w	d0,a3
	move.w	p_x,d4
.n:	move.w	(a2)+,d3		; n
	beq.s	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	moveq	#0,d1
	move.w	(a3,d2.w*2),d1
	add.w	d0,d1
	add.w	d4,d1
	cmp.w	#1,d3
	bne.s	.n2
	move.b	(a2),(a4,d1.l)
	addq.l	#2,a2
	bra.s	.n
.n2:	lea	(a4,d1.l),a0
	move.w	d3,d1
	lsr.w	#2,d1
	bra.s	.nl2
.nl:	move.l	(a2)+,(a0)+
.nl2:	dbra	d1,.nl
	moveq	#3,d1
	and.w	d3,d1
	bra.s	.nb2
.nb:	move.b	(a2)+,(a0)+
.nb2:	dbra	d1,.nb
	btst	#0,d3
	beq.s	.n
	addq.l	#1,a2
	bra.s	.n
.f:	movem.l	(sp)+,d0-d5/a0-a4
	rts
.g:	movem.l	(sp)+,d0-d5/a0-a4
	bra	sc_draw

scb_erase:
	movem.l	d0-d5/a0-a3,-(sp)
	bsr	scb_rect
	bmi.s	.f
	bne.s	.g
	bsr	scf_mark
	move.b	p_col+1,d5		; lines y0 to y1, columns x0 to x1 in p_col (fill_rect's bytes)
	move.l	scb_table,a1
	move.l	scb_base,a2
	move.w	d3,d4
	sub.w	d2,d4			; width - 1
	sub.w	d0,d1			; lines - 1
.y:	moveq	#0,d2
	move.w	(a1,d0.w*2),d2
	add.w	d3,d2
	sub.w	d4,d2			; (x0)
	lea	(a2,d2.l),a0
	move.w	d4,d2
.x:	move.b	d5,(a0)+
	dbra	d2,.x
	addq.w	#1,d0
	dbra	d1,.y
.f:	movem.l	(sp)+,d0-d5/a0-a3
	rts
.g:	movem.l	(sp)+,d0-d5/a0-a3
	bra	sc_erase

; d1.w = index -> a0 = image, d0-d3 = y0, y1, x0, x1 ; Z = 1 wholly inside the clipping, N = 1 wholly
; outside, else (partly, or not usable) N = 0 Z = 0. Modifies d0-d5/a0-a1.
scb_rect:
	cmp.w	#C_VIEW,p_desc		; (the view, its own clipping : else the general way)
	bne.s	.g
	tst.w	p_dclip
	bne.s	.g
	move.b	scb_st,d0
	beq.s	.i
	subq.b	#1,d0
	bne.s	.g
.k:	move.l	scb_blk,a0
	and.l	#$ffff,d1
	cmp.l	(a0),d1
	bhs.s	.g			; (index outside the block : the general way)
	add.l	4(a0,d1.l*4),a0
	movem.w	(a0),d2-d5		; right, left, top, bottom
	move.w	p_y,d0
	move.w	d0,d1
	sub.w	d4,d0			; y0
	add.w	d5,d1			; y1
	move.w	p_x,d4
	move.w	d4,d5
	sub.w	d3,d4			; x0
	add.w	d2,d5			; x1
	move.w	d4,d2
	move.w	d5,d3
	lea	scb_clip,a1		; x0, y0, x1, y1
	cmp.w	(a1),d2
	blt.s	.p
	cmp.w	2(a1),d0
	blt.s	.p
	cmp.w	4(a1),d3
	bgt.s	.p
	cmp.w	6(a1),d1
	bgt.s	.p
	cmp.w	d0,d0			; (Z = 1)
	rts
.p:	cmp.w	(a1),d3			; partly or wholly outside
	blt.s	.o
	cmp.w	4(a1),d2
	bgt.s	.o
	cmp.w	2(a1),d1
	blt.s	.o
	cmp.w	6(a1),d0
	bgt.s	.o
.g:	moveq	#1,d0			; (N = 0, Z = 0)
	rts
.o:	moveq	#-1,d0			; (N = 1)
	rts
.i:	move.b	#2,scb_st		; first image of the loop : the context
	bsr	surface
	cmp.b	#S_VIEW,s_kind
	bne.s	.g
	move.l	p_img,d0
	bsr	image_block
	beq.s	.g
	move.l	a0,scb_blk
	move.l	s_clip,scb_clip
	move.l	s_clip+4,scb_clip+4
	move.l	s_table,scb_table
	move.l	s_base,scb_base
	move.b	#1,scb_st
	move.w	p_idx,d1
	bra	.k

; d2-d5 = right, left, top, bottom -> d0 y0, d1 y1, d2 x0, d3 x1 ; Z = 1 if inside s_clip
scf_rect:
	move.w	p_y,d0
	move.w	d0,d1
	sub.w	d4,d0
	add.w	d5,d1
	move.w	p_x,d4
	move.w	d4,d5
	sub.w	d3,d4			; x0
	add.w	d2,d5			; x1
	move.w	d4,d2
	move.w	d5,d3
	cmp.w	s_clip,d2
	blt.s	.o
	cmp.w	s_clip+2,d0
	blt.s	.o
	cmp.w	s_clip+4,d3
	bgt.s	.o
	cmp.w	s_clip+6,d1
	bgt.s	.o
	cmp.w	d0,d0			; (Z = 1)
	rts
.o:	moveq	#1,d4			; (Z = 0)
	rts

; d0-d3 = y0, y1, x0, x1 -> Z = 1 if wholly outside s_clip (keeps the registers)
scf_out:
	cmp.w	s_clip,d3
	blt.s	.o
	cmp.w	s_clip+4,d2
	bgt.s	.o
	cmp.w	s_clip+2,d1
	blt.s	.o
	cmp.w	s_clip+6,d0
	bgt.s	.o
	andi.b	#$fb,ccr		; (Z = 0 ; not by a move of d0 : y0 = 0 gave Z = 1)
	rts
.o:	cmp.w	d0,d0			; (Z = 1)
	rts

; lines d0 to d1, columns d2 to d3 of the view marked (mark_zone's view part ; 0 <= d0 <= d1 <= 255). Keeps d0-d3.
scf_mark:
	movem.l	d1/d4/a1,-(sp)
	cmp.w	vz_ymin,d0
	bge.s	.a
	move.w	d0,vz_ymin
.a:	cmp.w	vz_ymax,d1
	ble.s	.b
	move.w	d1,vz_ymax
.b:	lea	vz_x0,a1
	add.w	d0,a1
	add.w	d0,a1
	move.w	d1,d4
	sub.w	d0,d4
.m:	cmp.w	(a1),d2
	bge.s	.m1
	move.w	d2,(a1)
.m1:	cmp.w	512(a1),d3
	ble.s	.m2
	move.w	d3,512(a1)
.m2:	addq.l	#2,a1
	dbra	d4,.m
	movem.l	(sp)+,d1/d4/a1
	rts
	endc

; Entry 9 (0x17cc) : rectangle of the extents of the image at (p_x, p_y), clipped, filled with p_col.
tm_erase_image:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	image_extents
	beq.s	.f
	move.w	p_x,d0
	sub.w	d3,d0			; x - le
	move.w	p_y,d1
	sub.w	d4,d1			; y - to
	move.w	p_x,d6
	add.w	d2,d6			; x + ri
	move.w	p_y,d3
	add.w	d5,d3			; y + bo
	move.w	d6,d2
	bsr	fill_rect
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 11 (0x192f) : the whole clipping filled with p_col.
tm_fill:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	s_clip,d0-d3
	bsr	fill_rect
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; [7A9E] (SUPERTM entry 5 ; a damaged screen) : d0.w passes, the clipping of p_desc filled with noise : p_col
; where a bit is 1, else 0. The original reads its bits in the PC's BIOS ROM (segment F000 : not reproducible) ;
; here bit 16 of s = s x 0x41C64E6D + 0x3039 (32 bits), like the model (pilots.su_noise).
su_noise:
	movem.l	d2-d7/a2-a6,-(sp)
	move.w	d0,d7
	bsr	surface
	move.w	s_clip+2,d0		; (lines y0 to y1, columns x0 to x1 marked)
	move.w	s_clip+6,d1
	move.w	s_clip,d2
	move.w	s_clip+4,d3
	bsr	mark_zone
	move.l	noise_state,d6
	bra.s	.pt
.p:	movem.w	s_clip,d4-d5		; (x0, y0)
.y:	move.w	d4,d1
	move.w	d5,d2
	bsr	pixel_addr_raw
	move.w	s_clip+4,d3
	sub.w	d4,d3			; (x1 - x0)
.x:	mulu.l	#$41C64E6D,d6
	add.l	#$3039,d6
	moveq	#0,d0
	btst	#16,d6
	beq.s	.z
	move.b	p_col+1,d0
.z:	move.b	d0,(a0)+
	dbra	d3,.x
	addq.w	#1,d5
	cmp.w	s_clip+6,d5
	ble.s	.y
.pt:	dbra	d7,.p
	move.l	d6,noise_state
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 12 (0x3762) : point (p_x, p_y) of colour p_col if it is inside the clipping.
tm_point:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	p_x,d1-d2		; (p_x, p_y consecutive)
	lea	s_clip,a1
	cmp.w	2(a1),d2
	blt.s	.f
	cmp.w	6(a1),d2
	bgt.s	.f
	cmp.w	(a1),d1
	blt.s	.f
	cmp.w	4(a1),d1
	bgt.s	.f
	move.w	d2,d0			; (area of one pixel)
	move.w	d1,d3
	exg	d1,d2
	move.w	d0,d1
	bsr	mark_zone
	exg	d1,d2			; (d1 = x, d2 = y)
	bsr	pixel_addr_raw
	move.b	p_col+1,(a0)
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 13 (0x37b4) : -> d0 = $FF00 + colour of point (p_x, p_y), $FFFF outside the clipping.
tm_read_point:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	p_x,d1-d2
	move.l	#$ffff,d3
	lea	s_clip,a1
	cmp.w	2(a1),d2
	blt.s	.f
	cmp.w	6(a1),d2
	bgt.s	.f
	cmp.w	(a1),d1
	blt.s	.f
	cmp.w	4(a1),d1
	bgt.s	.f
	bsr	pixel_addr_raw		; (read : nothing to mark)
	move.b	(a0),d3
.f:	move.l	d3,d0
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 17 (0x37f2) : filled rectangle (p_x, p_y) - (p_x2, p_y2) : x clipped (nothing if xa > x1 or
; xb < x0) ; lines ya to yb (only one if yb < ya), skipped above y0, stop below y1.
tm_rectangle:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	s_clip,d4-d7
	move.w	p_x,d0
	move.w	p_x2,d2
	cmp.w	d6,d0
	bgt.s	.f
	cmp.w	d4,d2
	blt.s	.f
	cmp.w	d4,d0
	bge.s	.a
	move.w	d4,d0
.a:	cmp.w	d6,d2
	ble.s	.b
	move.w	d6,d2
.b:	sub.w	d0,d2			; width - 1
	move.w	p_y,d3			; y
	move.w	p_y2,d6
	sub.w	d3,d6			; k = yb - ya
	move.b	p_col+1,d1
.l:	cmp.w	d7,d3
	bgt.s	.f
	cmp.w	d5,d3
	blt.s	.n
	movem.w	d0-d2,-(sp)
	move.w	d0,d1
	add.w	d2,d0			; end x
	move.w	d3,d2
	bsr	pixel_addr
	movem.w	(sp)+,d0-d2
	movem.w	d0-d1,-(sp)
	move.w	d2,d0
	bsr	fill_bytes
	movem.w	(sp)+,d0-d1
.n:	addq.w	#1,d3
	subq.w	#1,d6
	bpl.s	.l
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; horizontal line d0..d2 (bounds included, inside the clipping) at y d3, colour d5.b
line_h:
	movem.w	d0-d2,-(sp)
	move.w	d0,d1
	move.w	d2,d0
	move.w	d3,d2
	bsr	pixel_addr
	movem.w	(sp)+,d0-d2
	sub.w	d0,d2
	bmi.s	.f
	movem.w	d0-d1,-(sp)
	move.w	d2,d0
	move.b	d5,d1
	bsr	fill_bytes
	movem.w	(sp)+,d0-d1
.f:	rts

; point (d1, d2) inside the clipping, colour d5.b
point_c:
	move.w	d1,d0
	bsr	pixel_addr
	move.b	d5,(a0)
	rts

; Entry 18 (0x3896) : outline (p_x, p_y) - (p_x2, p_y2), y compared doubled (16 bits).
tm_frame:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.b	p_col+1,d5
	lea	s_clip,a1
	move.w	p_x,d0
	cmp.w	4(a1),d0
	bgt	.f
	move.w	p_x2,d2
	cmp.w	(a1),d2
	blt	.f
	cmp.w	(a1),d0			; xs, xe
	bge.s	.a
	move.w	(a1),d0
.a:	cmp.w	4(a1),d2
	ble.s	.b
	move.w	4(a1),d2
.b:	move.w	d0,cd_xs
	move.w	d2,cd_xe
	move.w	p_y,d6
	add.w	d6,d6
	move.w	6(a1),d7
	add.w	d7,d7
	cmp.w	d7,d6
	bgt	.f			; 2 ya > 2 y1
	move.w	p_y2,d6
	add.w	d6,d6
	move.w	2(a1),d7
	add.w	d7,d7
	cmp.w	d7,d6
	blt	.f			; 2 yb < 2 y0
	move.w	p_y,d6			; top
	move.w	d6,d4
	add.w	d4,d4
	move.w	2(a1),d7
	add.w	d7,d7
	cmp.w	d7,d4
	blt.s	.h
	move.w	cd_xs,d0
	move.w	cd_xe,d2
	move.w	d6,d3
	bsr	line_h
	lea	s_clip,a1
	addq.w	#1,d6
	bra.s	.h2
.h:	move.w	2(a1),d6
.h2:	move.w	p_y2,d7			; bottom
	move.w	d7,d4
	add.w	d4,d4
	move.w	6(a1),d3
	add.w	d3,d3
	cmp.w	d3,d4
	bgt.s	.bs
	move.w	cd_xs,d0
	move.w	cd_xe,d2
	move.w	d7,d3
	bsr	line_h
	lea	s_clip,a1
	subq.w	#1,d7
	bra.s	.bs2
.bs:	move.w	6(a1),d7
.bs2:	move.w	p_x,d1			; left side
	cmp.w	(a1),d1
	blt.s	.dr
	cmp.w	d7,d6
	bgt.s	.f
	move.w	d6,d4
.cg:	move.w	d4,d2
	bsr	point_c
	addq.w	#1,d4
	cmp.w	d7,d4
	ble.s	.cg
	lea	s_clip,a1
.dr:	move.w	p_x2,d1			; right side
	cmp.w	4(a1),d1
	bgt.s	.f
	move.w	d6,d4
	cmp.w	d7,d4
	bgt.s	.f
.cd:	move.w	d4,d2
	bsr	point_c
	addq.w	#1,d4
	cmp.w	d7,d4
	ble.s	.cd
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entry 19 (0x401d) : outline of an ellipse of centre (p_x, p_y), radii p_x2, p_y2, colour p_col
; (midpoint, two regions, computations on 32 bits : like pilots.py) ; at each step, the 4 symmetric
; points, each if it is inside the clipping ; zero radius : segment (x - rx, y - ry) - (x + rx, y + ry)
tm_ellipse:
	tst.w	p_x2
	beq.s	.seg
	tst.w	p_y2
	bne.s	.e
.seg:	move.w	p_x,d0			; (entry 14)
	move.w	p_x2,d1
	sub.w	d1,p_x
	add.w	d0,d1
	move.w	d1,p_x2
	move.w	p_y,d0
	move.w	p_y2,d1
	sub.w	d1,p_y
	add.w	d0,d1
	move.w	d1,p_y2
	bra	tm_line
.e:	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.b	p_col+1,d5
	move.w	p_x2,d0
	muls	d0,d0
	move.l	d0,el_a2
	move.w	p_y2,d0
	muls	d0,d0
	move.l	d0,el_b2
	move.l	el_a2,d0
	add.l	d0,d0
	move.l	d0,el_a2x2
	move.l	el_b2,d0
	add.l	d0,d0
	move.l	d0,el_b2x2
	clr.w	el_dx
	move.w	p_y2,el_dy
	move.w	p_y2,el_bx
	clr.l	el_px
	move.w	p_y2,d1
	ext.l	d1
	move.l	el_a2x2,d0
	muls.l	d1,d0
	move.l	d0,el_py
	move.l	el_a2,d0		; p = a2 / 4 + b2 - a2 ry
	asr.l	#2,d0
	add.l	el_b2,d0
	move.l	el_a2,d2
	muls.l	d1,d2
	sub.l	d2,d0
	move.l	d0,el_p
.r1:	move.l	el_px,d0		; region 1 : while px < py
	sub.l	el_py,d0
	bpl.s	.r2
	bsr	.four
	tst.l	el_p
	bmi.s	.s1
	subq.w	#1,el_dy
	subq.w	#1,el_bx
	move.l	el_a2x2,d0
	sub.l	d0,el_py
	move.l	el_py,d0
	sub.l	d0,el_p
.s1:	addq.w	#1,el_dx
	move.l	el_b2x2,d0
	add.l	d0,el_px
	move.l	el_px,d0
	add.l	el_b2,d0
	add.l	d0,el_p
	bra.s	.r1
.r2:	move.l	el_a2,d0		; region 2
	sub.l	el_b2,d0
	move.l	d0,d1
	asr.l	#1,d1
	add.l	d1,d0
	sub.l	el_px,d0
	sub.l	el_py,d0
	asr.l	#1,d0
	add.l	d0,el_p
.l2:	bsr.s	.four
	tst.l	el_p
	bpl.s	.s2
	addq.w	#1,el_dx
	move.l	el_b2x2,d0
	add.l	d0,el_px
	move.l	el_px,d0
	add.l	d0,el_p
.s2:	subq.w	#1,el_dy
	move.l	el_a2x2,d0
	sub.l	d0,el_py
	move.l	el_py,d0
	sub.l	el_a2,d0
	sub.l	d0,el_p
	subq.w	#1,el_bx
	bpl.s	.l2
	movem.l	(sp)+,d2-d7/a2-a6
	rts
.four:				; 4 points (x +- dx, y +- dy) inside the clipping
	lea	s_clip,a1
	move.w	p_x,d6
	add.w	el_dx,d6
	bsr.s	.col
	move.w	p_x,d6
	sub.w	el_dx,d6
.col:	cmp.w	(a1),d6
	blt.s	.cf
	cmp.w	4(a1),d6
	bgt.s	.cf
	move.w	p_y,d7
	add.w	el_dy,d7
	bsr.s	.pt
	move.w	p_y,d7
	sub.w	el_dy,d7
.pt:	cmp.w	2(a1),d7
	blt.s	.cf
	cmp.w	6(a1),d7
	bgt.s	.cf
	move.w	d6,d1
	move.w	d7,d2
	move.w	d6,d0
	bsr	pixel_addr
	move.b	d5,(a0)
	lea	s_clip,a1
.cf:	rts

; Entry 14 (0x3a12) : segment (p_x, p_y) - (p_x2, p_y2) ; horizontal and vertical clipped ;
; oblique inside the clipping : steps of the original (0x3c32) ; oblique to clip : not modelled.
tm_line:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.b	p_col+1,d5
	lea	s_clip,a1
	movem.w	p_x,d0-d1		; xa, ya
	movem.w	p_x2,d2-d3		; xb, yb
	cmp.w	d3,d1			; ya >= yb : swap
	blt.s	.o
	exg	d0,d2
	exg	d1,d3
.o:	move.w	d1,d4
	add.w	d4,d4
	move.w	6(a1),d6
	add.w	d6,d6
	cmp.w	d6,d4
	bgt	.f
	move.w	d3,d4
	add.w	d4,d4
	move.w	2(a1),d6
	add.w	d6,d6
	cmp.w	d6,d4
	blt	.f
	move.w	d0,d6			; mi, ma
	move.w	d2,d7
	cmp.w	d7,d6
	ble.s	.m
	exg	d6,d7
.m:	cmp.w	4(a1),d6
	bgt	.f
	cmp.w	(a1),d7
	blt	.f
	cmp.w	d3,d1
	bne.s	.v
	cmp.w	(a1),d6			; horizontal
	bge.s	.h1
	move.w	(a1),d6
.h1:	cmp.w	4(a1),d7
	ble.s	.h2
	move.w	4(a1),d7
.h2:	move.w	d6,d0
	move.w	d7,d2
	move.w	d1,d3
	bsr	line_h
	bra	.f
.v:	cmp.w	d2,d0
	bne.s	.ob
	cmp.w	(a1),d0			; vertical
	blt	.f
	cmp.w	4(a1),d0
	bgt	.f
	move.w	d1,d4
	cmp.w	2(a1),d4
	bge.s	.v1
	move.w	2(a1),d4
.v1:	move.w	d3,d7
	cmp.w	6(a1),d7
	ble.s	.v2
	move.w	6(a1),d7
.v2:	move.w	d0,d1
.vl:	cmp.w	d7,d4
	bgt	.f
	move.w	d4,d2
	bsr	point_c
	addq.w	#1,d4
	bra.s	.vl
.ob:	cmp.w	(a1),d0			; oblique : entirely inside the clipping ?
	blt	.nm
	cmp.w	4(a1),d0
	bgt	.nm
	cmp.w	(a1),d2
	blt	.nm
	cmp.w	4(a1),d2
	bgt	.nm
	cmp.w	6(a1),d3
	bgt	.nm
	cmp.w	2(a1),d1
	blt	.nm
	move.w	d0,d6
	sub.w	d2,d6			; e6a = xa - xb
	moveq	#1,d7			; step in x
	tst.w	d6
	ble.s	.ps
	moveq	#-1,d7
	bra.s	.ab
.ps:	neg.w	d6
.ab:	move.w	d3,d4
	sub.w	d1,d4			; dy
	move.w	d0,cd_xs		; x
	move.w	d1,cd_xe		; y
	cmp.w	d4,d6
	bhs.s	.xm
	move.w	d4,d3			; dy > dx : n = dy, acc = dy >> 1
	move.w	d4,d0
	lsr.w	#1,d0
.yl:	movem.w	d0/d3,-(sp)
	movem.w	cd_xs,d1-d2
	bsr	point_c
	movem.w	(sp)+,d0/d3
	subq.w	#1,d3
	bmi.s	.f
	addq.w	#1,cd_xe
	add.w	d6,d0
	cmp.w	d4,d0
	blt.s	.yl
	sub.w	d4,d0
	add.w	d7,cd_xs
	bra.s	.yl
.xm:	move.w	d6,d3			; n = dx, acc = dx >> 1
	move.w	d6,d0
	lsr.w	#1,d0
.xl:	movem.w	d0/d3,-(sp)
	movem.w	cd_xs,d1-d2
	bsr	point_c
	movem.w	(sp)+,d0/d3
	subq.w	#1,d3
	bmi.s	.f
	add.w	d7,cd_xs
	add.w	d4,d0
	cmp.w	d6,d0
	blt.s	.xl
	sub.w	d6,d0
	addq.w	#1,cd_xe
	bra.s	.xl
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts
.nm:	bsr	line_clipped		; (oblique, crossing the clipping)
	bra	.f

; TM.DRV 0x3ce7 : d0-d3 = xa, ya, xb, yb (ya < yb), a1 = s_clip, d5.b = colour : an oblique segment crossing the
; clipping : steep (dy > dx : 0x3cf5) or shallow (0x3eaa) ; the part before the clipping skipped by 16-bit
; products and divisions (the accumulator of Bresenham carried on), then the steps counted to the clipping's
; edge (model : pilots._line_clipped).
line_clipped:
	movem.w	(a1),d4/d6-d7/a2	; (x0, y0, x1, y1)
	movem.w	d4/d6-d7,lc_x0
	move.w	a2,lc_y1
	movem.w	d0-d3,lc_xa		; xa, ya, xb, yb
	move.w	d0,d4
	sub.w	d2,d4
	move.w	d4,lc_sgn		; xa - xb
	moveq	#1,d6			; inc
	tst.w	d4
	ble.s	.p
	moveq	#-1,d6
	neg.w	d4
.p:	neg.w	d4
	move.w	d6,lc_inc
	move.w	d4,lc_dxa		; |xa - xb|
	move.w	d3,d6
	sub.w	d1,d6
	move.w	d6,lc_dy		; yb - ya
	cmp.w	d6,d4
	bhs	.shallow
	; --- steep
	move.w	d4,lc_cnt
	move.w	d6,lc_cx
	lsr.w	#1,d6
	move.w	d6,lc_bx
	move.w	d6,lc_b0
	move.w	d0,lc_x
	move.w	d1,lc_y
	cmp.w	lc_y0,d1
	bge	.s1
	move.w	lc_y0,d4		; a = y0 - y
	sub.w	d1,d4
	sub.w	d4,lc_cx
	bmi	.f
	mulu.w	lc_dxa,d4
	divu.w	lc_dy,d4		; q (low), r (high)
	move.w	d4,d0
	muls.w	lc_inc,d0
	add.w	d0,lc_x
	sub.w	d4,lc_cnt
	swap	d4
	add.w	d4,lc_bx
	move.w	lc_bx,d0
	cmp.w	lc_dy,d0
	blt.s	.s0
	sub.w	lc_dy,d0
	move.w	d0,lc_bx
	move.w	lc_inc,d0
	add.w	d0,lc_x
	subq.w	#1,lc_cnt
.s0:	move.w	lc_y0,lc_y
	move.w	lc_x,d0
	tst.w	lc_sgn
	ble.s	.s0b
	cmp.w	lc_x0,d0
	blt	.f
	bra	.s1
.s0b:	cmp.w	lc_x1,d0
	bgt	.f
.s1:	tst.w	lc_sgn			; x clipped at the start ?
	bmi.s	.s1n
	move.w	lc_x,d0
	sub.w	lc_x1,d0
	move.w	lc_xa,d4
	sub.w	lc_x1,d4
	bra.s	.s1c
.s1n:	move.w	lc_x0,d0
	sub.w	lc_x,d0
	move.w	lc_x0,d4
	sub.w	lc_xa,d4
.s1c:	tst.w	d0
	ble	.s2
	move.w	lc_b0,lc_bx
	move.w	lc_dy,lc_cx
	move.w	lc_ya,lc_y
	mulu.w	lc_dy,d4		; a x dy / dxa
	divu.w	lc_dxa,d4
	move.l	d4,d0
	swap	d0			; r
	add.w	lc_bx,d0
	cmp.w	lc_dy,d0
	blo.s	.s1d
	addq.w	#1,d4			; di
.s1d:	moveq	#0,d0
	move.w	d4,d0
	mulu.w	lc_dxa,d0
	moveq	#0,d1
	move.w	lc_bx,d1
	add.l	d1,d0
	divu.w	lc_dy,d0
	clr.w	d0
	swap	d0			; (di x dxa + bx) % dy
	divu.w	lc_dxa,d0
	sub.w	d0,d4			; di - q2
	swap	d0
	move.w	d0,lc_bx
	sub.w	d4,lc_cx
	bmi	.f
	add.w	d4,lc_y
	move.w	lc_y,d0
	cmp.w	lc_y1,d0
	bgt	.f
	move.w	lc_x1,lc_x
	tst.w	lc_sgn
	bge.s	.s2
	move.w	lc_x0,lc_x
.s2:	move.w	lc_cnt,d0		; the steps in x left
	move.w	lc_xb,d1
	cmp.w	lc_x0,d1
	bge.s	.s2a
	sub.w	lc_x0,d1
	add.w	d1,d0
	bra.s	.s2c
.s2a:	cmp.w	lc_x1,d1
	ble.s	.s2c
	sub.w	lc_x1,d1
	sub.w	d1,d0
.s2c:	move.w	d0,lc_lim
	move.w	lc_yb,d0
	sub.w	lc_y1,d0
	ble.s	.sl
	sub.w	d0,lc_cx
.sl:	movem.w	lc_x,d1-d2		; (x, y)
	bsr	point_c
	subq.w	#1,lc_cx
	bmi	.f
	addq.w	#1,lc_y
	move.w	lc_bx,d0
	add.w	lc_dxa,d0
	move.w	d0,lc_bx
	cmp.w	lc_dy,d0
	blt.s	.sl
	subq.w	#1,lc_lim
	bmi	.f
	sub.w	lc_dy,d0
	move.w	d0,lc_bx
	move.w	lc_inc,d0
	add.w	d0,lc_x
	bra.s	.sl
	; --- shallow
.shallow:
	move.w	d4,lc_cx
	lsr.w	#1,d4
	move.w	d4,lc_bx
	move.w	d4,lc_b0
	move.w	d0,lc_x
	move.w	d1,lc_y
	tst.w	lc_sgn
	bmi.s	.h0n
	move.w	d0,d4
	sub.w	lc_x1,d4
	bra.s	.h0c
.h0n:	move.w	lc_x0,d4
	sub.w	d0,d4
.h0c:	tst.w	d4
	ble.s	.h1
	sub.w	d4,lc_cx
	bmi	.f
	mulu.w	lc_dy,d4
	divu.w	lc_dxa,d4
	add.w	d4,lc_y
	swap	d4
	add.w	lc_bx,d4
	cmp.w	lc_dxa,d4
	blt.s	.h0d
	sub.w	lc_dxa,d4
	addq.w	#1,lc_y
.h0d:	move.w	d4,lc_bx
	move.w	lc_y,d0
	cmp.w	lc_y1,d0
	bgt	.f
	move.w	lc_x0,lc_x
	tst.w	lc_sgn
	ble.s	.h1
	move.w	lc_x1,lc_x
.h1:	move.w	lc_y,d0			; clipped at the top ?
	cmp.w	lc_y0,d0
	bge	.h2
	move.w	lc_xa,lc_x
	move.w	lc_ya,lc_y
	move.w	lc_b0,lc_bx
	move.w	lc_dxa,lc_cx
	move.w	lc_y0,d4
	sub.w	lc_ya,d4
	mulu.w	lc_dxa,d4		; a x dxa / dy
	divu.w	lc_dy,d4
	move.l	d4,d0
	swap	d0
	add.w	lc_bx,d0
	cmp.w	lc_dxa,d0
	blo.s	.h1d
	addq.w	#1,d4			; si
.h1d:	moveq	#0,d0
	move.w	d4,d0
	mulu.w	lc_dy,d0
	moveq	#0,d1
	move.w	lc_bx,d1
	add.l	d1,d0
	divu.w	lc_dxa,d0
	clr.w	d0
	swap	d0			; (si x dy + bx) % dxa
	divu.w	lc_dy,d0
	sub.w	d0,d4
	swap	d0
	move.w	d0,lc_bx
	sub.w	d4,lc_cx
	bmi	.f
	move.w	d4,d0
	muls.w	lc_inc,d0
	add.w	d0,lc_x
	move.w	lc_x,d0
	tst.w	lc_sgn
	ble.s	.h1e
	cmp.w	lc_x0,d0
	blt	.f
	bra.s	.h1f
.h1e:	cmp.w	lc_x1,d0
	bgt	.f
.h1f:	move.w	lc_y0,lc_y
.h2:	move.w	lc_x0,d0		; the columns left
	sub.w	lc_xb,d0
	ble.s	.h2a
	sub.w	d0,lc_cx
.h2a:	move.w	lc_xb,d0
	sub.w	lc_x1,d0
	ble.s	.hl
	sub.w	d0,lc_cx
.hl:	movem.w	lc_x,d1-d2
	bsr	point_c
	subq.w	#1,lc_cx
	bmi.s	.f
	move.w	lc_inc,d0
	add.w	d0,lc_x
	move.w	lc_bx,d0
	add.w	lc_dy,d0
	move.w	d0,lc_bx
	cmp.w	lc_dxa,d0
	blt.s	.hl
	sub.w	lc_dxa,d0
	move.w	d0,lc_bx
	addq.w	#1,lc_y
	move.w	lc_y,d0
	cmp.w	lc_y1,d0
	ble.s	.hl
.f:	rts

	section	bss
lc_x0:		ds.w	1		; (the clipping)
lc_y0:		ds.w	1
lc_x1:		ds.w	1
lc_y1:		ds.w	1
lc_xa:		ds.w	1		; (the segment)
lc_ya:		ds.w	1
lc_xb:		ds.w	1
lc_yb:		ds.w	1
lc_x:		ds.w	1		; (the point)
lc_y:		ds.w	1
lc_sgn:		ds.w	1
lc_inc:		ds.w	1
lc_dxa:		ds.w	1
lc_dy:		ds.w	1
lc_cx:		ds.w	1
lc_bx:		ds.w	1
lc_b0:		ds.w	1
lc_cnt:		ds.w	1
lc_lim:		ds.w	1
	section	text

; Entry 7 (0x14a0) / 8 (0x1636, p_rest <> 0) : rectangle of image p_img / p_idx at (p_x, p_y),
; clipped, copy of the screen into the far buffer p_buf (lines of the width of the image), or
; the reverse.
tm_save:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	image_extents
	beq	.f
	lea	s_clip,a1
	move.w	d3,d6
	add.w	d2,d6
	addq.w	#1,d6			; W
	move.w	d4,d7
	add.w	d5,d7
	addq.w	#1,d7			; H
	movem.w	d6-d7,sv_W
	move.w	d6,d0			; w = W
	move.w	d7,d1			; h = H
	move.w	p_x,d6
	sub.w	d3,d6			; x0 = x - le
	cmp.w	4(a1),d6
	bgt	.f
	move.w	d6,sv_x0
	move.w	d6,sv_xs
	move.w	(a1),d7
	sub.w	d6,d7
	blt.s	.a
	sub.w	d7,d0
	move.w	(a1),sv_xs
.a:	move.w	p_y,d6
	sub.w	d4,d6			; y0 = y - to
	cmp.w	6(a1),d6
	bgt	.f
	move.w	d6,sv_y0
	move.w	d6,sv_ys
	move.w	2(a1),d7
	sub.w	d6,d7
	blt.s	.b
	sub.w	d7,d1
	move.w	2(a1),sv_ys
.b:	move.w	p_x,d6
	add.w	d2,d6			; x + ri
	cmp.w	(a1),d6
	blt	.f
	sub.w	4(a1),d6
	ble.s	.c
	sub.w	d6,d0
.c:	move.w	p_y,d6
	add.w	d5,d6			; y + bo
	cmp.w	2(a1),d6
	blt	.f
	sub.w	6(a1),d6
	ble.s	.d
	sub.w	d6,d1
.d:	movem.w	d0-d1,sv_w
	move.l	p_buf,d0
	bsr	far_addr
	move.w	sv_ys,d0
	sub.w	sv_y0,d0
	mulu	sv_W,d0
	move.w	sv_xs,d1
	sub.w	sv_x0,d1
	add.w	d1,d0			; (16-bit offset)
	and.l	#$ffff,d0
	add.l	d0,a0
	move.l	a0,a2			; buffer
	move.w	sv_h,d7
	subq.w	#1,d7
	move.w	sv_ys,d4
.l:	move.w	sv_xs,d1
	move.w	d4,d2
	tst.w	p_rest
	bne.s	.m
	bsr	pixel_addr_raw		; screen (read : nothing to mark)
	bra.s	.m2
.m:	move.w	d1,d0
	add.w	sv_w,d0
	subq.w	#1,d0
	bsr	pixel_addr		; screen (written)
.m2:	move.l	a2,a1
	move.w	sv_w,d3
	subq.w	#1,d3
	bmi.s	.n
	move.w	d3,d1
	tst.w	p_rest
	bne.s	.r
	exg	a0,a1			; (screen -> buffer)
	bsr	copy_bytes
	bra.s	.n
.r:	bsr	copy_bytes		; (buffer -> screen)
.n:	add.w	sv_W,a2
	addq.w	#1,d4
	dbra	d7,.l
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

	section	bss
p_desc:		ds.w	1
p_desc2:	ds.w	1
tc_x0:		ds.w	1		; (tm_copy)
tc_dy1:		ds.w	1
p_x:		ds.w	1		; (p_x, p_y consecutive)
p_y:		ds.w	1
p_x2:		ds.w	1
p_y2:		ds.w	1
p_img:		ds.l	1
p_buf:		ds.l	1
p_idx:		ds.w	1
p_angle:	ds.w	1
p_scl:		ds.w	1
p_flags:		ds.w	1
p_col:		ds.w	1
hand_buf1:	ds.b	$4000		; the hands' buffers (segments $B000, $B400 : A96E, 9F14 ; 51 lines of 320,
hand_buf2:	ds.b	$4000		;  the Scimitar's rectangle : 49)
noise_state:	ds.l	1		; (su_noise ; 0 at the start, like the model)
p_rect:		ds.w	1
p_rest:		ds.w	1
p_dclip:	ds.w	1
p_clip:		ds.w	4
s_base:		ds.l	1
el_a2:		ds.l	1		; tm_ellipse : rx^2, ry^2, their doubles, px, py, p ; dx, dy, count
el_b2:		ds.l	1
el_a2x2:	ds.l	1
el_b2x2:	ds.l	1
el_px:		ds.l	1
el_py:		ds.l	1
el_p:		ds.l	1
el_dx:		ds.w	1
el_dy:		ds.w	1
el_bx:		ds.w	1
s_dy:		ds.w	1		; screen : screen line of line 0 of the surface (marks)
s_kind:	ds.b	1		; S_SCREEN, S_VIEW or 0 (surface)
vz_ymin:	ds.w	1		; lines of the view marked (vz_erase)
vz_ymax:	ds.w	1
txm_n:		ds.b	1		; pending text mark (txm_clear) : 0 = none
txm_y0:		ds.w	1		; (y0, y1, x0, x1 consecutive)
txm_y1:		ds.w	1
txm_x0:		ds.w	1
txm_x1:		ds.w	1
s_table:	ds.l	1
s_clip:		ds.w	4
bd_W:		ds.w	1
bd_H:		ds.w	1
bd_lx:		ds.w	1
bd_ly:		ds.w	1
bd_q90:		ds.w	1
bd_x0:		ds.w	1
bd_y0:		ds.w	1
bd_x1:		ds.w	1
bd_y1:		ds.w	1
bd_fx:		ds.w	1
bd_fy:		ds.w	1
cd_xs:		ds.w	1
cd_xe:		ds.w	1
sv_W:		ds.w	1		; (sv_W, sv_H consecutive)
sv_H:		ds.w	1
sv_w:		ds.w	1		; (sv_w, sv_h consecutive)
sv_h:		ds.w	1
sv_x0:		ds.w	1
sv_y0:		ds.w	1
sv_xs:		ds.w	1
sv_ys:		ds.w	1
rc_rect:	ds.w	1		; entry of the last copy (su_copy)
sf_desc:	ds.w	1		; surface : last descriptor (0 : none) and its 12 bytes
sf_copy:	ds.l	3
rc_all:	ds.b	1
	even
rc_rest:	ds.w	1		; su_copy : rest of a segment of several lines, its line
rc_y:		ds.w	1
	even
	ifnd	NO_RT
	ifnd	NO_SC_FAST
scb_st:		ds.b	1		; scb_rect : 0 to find, 1 ready, 2 not usable
	even
scb_blk:	ds.l	1		; (block of the images, clipping of the view, its lines, its base)
scb_clip:	ds.w	4
scb_table:	ds.l	1
scb_base:	ds.l	1
	endc
rt_ok:		ds.b	1		; su_copy's segments by line (rt_build) : done
	ifd	CHECK_RT
rt_check:	ds.b	1
	even
rt_bad:		ds.l	1		; (groups and bytes the old copy wrote after rt_copy)
	endc
rt_slow:	ds.b	1		; (rt_copy : line of the gauges or the score)
rt_key:		ds.l	1		; ([9EB2], entry)
rt_tcd:		ds.l	1		; (rt_copy : disp_tc - 2 x screen ; the line's view and screen bytes at
rt_src:		ds.l	1		;  x = 0)
rt_dst:		ds.l	1
rt_vbase:	ds.l	1		; (rt_copy : a2-a4/a6 of su_copy : the view, its lines, the screen, its
rt_vtab:	ds.l	1		;  lines ; ox, oy)
rt_sbase:	ds.l	1
rt_stab:	ds.l	1
rt_ox:		ds.w	1
rt_oy:		ds.w	1
rt_cnt:		ds.w	200
		ds.w	200
rt_pos:		ds.w	200		; (rt_cnt + 800)
rt_seg:		ds.w	RT_MAX
	endc
disp_tc:		ds.l	1		; true colour screen (0 : none ; direct copy of the view)
disp_tc_shd:	ds.l	1		; disp_shadow - disp_screen : a direct copy writes the shadow too, or a pixel put back
					;  later to the shadow's value would stay wrong in true colour (death cinematic)
tc_direct:	ds.b	1		; (tm_copy : to the screen in true colour directly)
	even
disp_tc_pal:	ds.l	1		; its palette (256 RGB565 words, display.i)
disp_screen:	ds.l	1		; buffers in index
disp_view:	ds.l	1
disp_heap:	ds.l	1		; far heap (segments $8000-$8FFF)
disp_images:	ds.l	1		; images.bin (the cache : its header only, img_hdr)
img_on:		ds.b	1		; the cache of the blocks is on
		even
img_base:	ds.l	1
img_end:	ds.l	1
img_clock:	ds.l	1
img_old:	ds.l	1
img_n:		ds.w	1		; blocks in img_list
img_fh:		ds.w	1		; WCDATA\IMAGES.DAT, open
img_ptr:	ds.l	IMG_MAX		; each entry : its block in the cache, or 0
img_list:	ds.b	12*(IMG_MAX+1)
img_hdr:	ds.b	2+16*IMG_MAX
hdl_table:	ds.l	64*64		; (handles_init)
disp_derp:	ds.l	1		; last handle resolved
disp_dera:	ds.l	1
; (arrays after the variables : those fit in a few lines of the data cache)
disp_lines:	ds.b	200		; (unused ; SCR_WRITTEN : at +200)
		ds.b	200		; (SCR_WRITTEN) screen lines written other than by the copy
ec_x0:		ds.w	200		; written extent of each screen line since the last
ec_x1:		ds.w	200		;  conversion (x0 > x1 : nothing ; ec_x1 = ec_x0 + 400)
vz_x0:		ds.w	256		; written extent of each line of the view since the last
vz_x1:		ds.w	256		;  copy (x0 > x1 : nothing ; vz_x1 = vz_x0 + 512)
vz_mask:	ds.w	256		; blocks of 32 pixels written in each line (bit k : x 32 k to 32 k + 31 ;
					;  vz_mask = vz_x0 + 1024 ; -DVZ_BLOCKS : su_copy copies only them)
rs_mask:	ds.w	1		; (su_copy, VZ_BLOCKS : mask of the line, next x, end, line of the view)
rs_x:		ds.w	1
rs_end:		ds.w	1
rs_line:	ds.w	1
rs_on:		ds.b	1
	even
	section	text
