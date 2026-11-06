; text.i - Wing Commander's texts in 68030 (fonts, the game's printf, paragraphs), to the pixel
; like the model tools-py/wc/wctext.py. To include after pilots.i.
;
; Context of the current text : [0x80CC] = address in the DGROUP of : +0 descriptor, +2 x, +4 y,
; +6 font (far pointer), +$A / +$B colours 1 and 2, +$C buffer of a string, +$E its end,
; +$10 alignment. Font (PC bytes) : +0 height (little-endian word), +2 / +3 colours of the
; drawing, +4 + c width of character c, +$104 + c / +$204 + c low / high bytes of the position of
; its drawing. Recolouring table of the characters of TM.DRV : disp_recol (256 bytes, images.bin).
;
; printf (txt_printf) : a0 = format (bytes, 0 at the end), arguments in txt_args (longs : one
; word per argument on the PC ; %s : offset in the DGROUP, or 68030 address with bit 31) ; output :
; txt_output = 0 the screen (characters), 1 the context's buffer (0x109b2).

TX_CTX		equ	$80CC
TX_WIDTH		equ	$80DE		; word added to x for the right edge test (0xd91e)

	section	text

; context -> a1 (address), font -> a2 (address). Modifies d0-d1/a0.
tx_ctx:
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.l	6(a1),d0
	cmp.l	tx_pol_key,d0		; (same font as the previous time : address kept)
	bne.s	.c
	move.l	tx_pol_addr,a2
	IMG_TOUCH	a2		; (the cache : not the oldest while it is in use)
	rts
.c:	move.l	d0,tx_pol_key
	bsr	far_addr
	move.l	a0,a2
	move.l	a0,tx_pol_addr
	rts

; height of font a2 -> d0.w
tx_top:
	moveq	#0,d0
	move.b	1(a2),d0
	lsl.w	#8,d0
	move.b	(a2),d0
	rts

; descriptor of context a1 -> a0 (keeps d0)
tx_desc:
	move.l	d0,-(sp)
	moveq	#0,d0
	move.w	(a1),d0
	lea	(a5,d0.l),a0
	move.l	(sp)+,d0
	rts

; 0xd948 : x = x0 of the descriptor
tx_return:
	move.l	a1,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	bsr	tx_desc
	move.w	4(a0),2(a1)
	move.l	(sp)+,a1
	rts

; 0xd955 : x = x0 ; y += height (bottom of the area reached : the area scrolls, y kept)
tx_line:
	movem.l	d2/a1-a2,-(sp)
	bsr	tx_return
	bsr	tx_ctx
	bsr	tx_top
	add.w	4(a1),d0
	bsr	tx_desc
	cmp.w	$a(a0),d0
	bge.s	.s
	move.w	d0,4(a1)
.f:	movem.l	(sp)+,d2/a1-a2
	rts
.s:	bsr	tx_scroll
	bra.s	.f

; 0xd996 : the area of the descriptor goes up by the height h of the font : lines y0 + h to y1 copied to
; y - h (TM entry 1, x0 to x1), then the lines from y1 - h + 1 filled with colour 2 of the context (0x10a00,
; TM entry 2), h of them cut at y1 (the last line, y1, not cleared : like the original). a1 = context,
; a2 = font.
tx_scroll:
	movem.l	d2-d7/a1-a4,-(sp)
	move.l	a1,a4
	bsr	tx_top
	move.w	d0,d7			; h
	move.w	(a4),p_desc
	clr.w	p_dclip
	bsr	surface
	movem.w	s_clip,d4-d6/a3		; x0, y0, x1, y1 (a3.w)
	sub.w	d4,d6			; width - 1
	move.w	d5,d3
	add.w	d7,d3			; y = y0 + h
.c:	cmp.w	a3,d3
	bgt.s	.e
	move.w	d4,d1
	move.w	d3,d2
	bsr	pixel_addr_raw
	move.l	a0,a1			; source
	sub.w	d7,d2
	move.w	d4,d0
	add.w	d6,d0
	bsr	pixel_addr
	move.w	d6,d0
.cb:	move.b	(a1)+,(a0)+
	dbra	d0,.cb
	addq.w	#1,d3
	bra.s	.c
.e:	move.w	a3,d3
	sub.w	d7,d3
	addq.w	#1,d3		; y = y1 - h + 1
	move.w	d7,d5			; k = h, minus 1 if y + h > y1
	move.w	d3,d0
	add.w	d7,d0
	cmp.w	a3,d0
	ble.s	.k
	subq.w	#1,d5
.k:	tst.w	d5
	ble.s	.f
.l:	move.w	d4,d1
	move.w	d3,d2
	move.w	d4,d0
	add.w	d6,d0
	bsr	pixel_addr
	move.w	d6,d0
	moveq	#0,d1
	move.b	$b(a4),d1
	bsr	fill_bytes
	addq.w	#1,d3
	subq.w	#1,d5
	bne.s	.l
.f:	move.w	d3,$80DA(a5)		; (variables of 0x10a00 : the line, the lines left)
	clr.w	$80DC(a5)
	movem.l	(sp)+,d2-d7/a1-a4
	rts

; 0xd8f2 : character d0.b (13 : return, 10 : next line). Keeps d2-d7/a2-a6.
tx_chr:
	and.w	#$ff,d0
	cmp.w	#13,d0
	beq	tx_return
	cmp.w	#10,d0
	beq	tx_line
	movem.l	d2/d4-d7/a2-a4,-(sp)
	move.w	d0,d7			; character
	ifd	PROF_SUB		; (measure : characters per context, tx_prof : 16 x (context, count))
	movem.l	d0/a0,-(sp)
	lea	tx_prof,a0
	move.w	TX_CTX(a5),d0
.pc:	tst.l	(a0)
	beq.s	.pn
	cmp.w	(a0),d0
	beq.s	.pa
	addq.l	#4,a0
	cmp.l	#tx_prof+64,a0
	blo.s	.pc
	bra.s	.pz
.pn:	move.w	d0,(a0)
.pa:	addq.w	#1,2(a0)
.pz:	movem.l	(sp)+,d0/a0
	endc
.r:	moveq	#0,d0			; (tx_ctx in place when the font is the same)
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.l	6(a1),d0
	cmp.l	tx_pol_key,d0
	bne.s	.rc
	move.l	tx_pol_addr,a2
	bra.s	.rk
.rc:	bsr	tx_ctx
.rk:	moveq	#0,d0			; (tx_desc)
	move.w	(a1),d0
	lea	(a5,d0.l),a0
	move.w	2(a1),d0
	add.w	TX_WIDTH(a5),d0
	subq.w	#1,d0
	cmp.w	8(a0),d0
	ble.s	.ok
	bsr	tx_line
	bra.s	.r
.ok:	moveq	#0,d0			; (tx_top)
	move.b	1(a2),d0
	lsl.w	#8,d0
	move.b	(a2),d0
	move.w	d0,d6			; height
	move.w	4(a1),d5		; y
	add.w	d5,d0
	cmp.w	$a(a0),d0
	bgt	.f
	; glyph (TM entry 0, 0x4925)
	move.w	(a1),p_desc
	clr.w	p_dclip
	move.l	a1,a4			; (surface only changes d0-d1/a0-a1)
	bsr	surface
	move.l	a4,a1
	moveq	#0,d4
	move.b	4(a2,d7.w),d4		; width
	subq.w	#1,d6			; (height - 1)
	bmi	.x
	tst.b	s_kind		; area of the character to mark : lines y to y + h - 1, columns
	beq.s	.mf			; x to x + width - 1 (display.i, copy of the view) ; merged
	move.w	d5,d1			; with the pending mark if same lines and adjacent columns
	add.w	d6,d1			; (txm_clear)
	move.w	2(a1),d2
	move.w	d2,d0
	add.w	d4,d0
	subq.w	#1,d0
	tst.b	txm_n
	beq.s	.mn
	cmp.w	txm_y0,d5
	bne.s	.mv
	cmp.w	txm_y1,d1
	bne.s	.mv
	move.w	txm_x1,a0
	addq.w	#1,a0
	cmp.w	a0,d2			; (start at most at the column after the mark
	bgt.s	.mv
	move.w	txm_x0,a0		;  and end at least at the column before it)
	subq.w	#1,a0
	cmp.w	a0,d0
	blt.s	.mv
	addq.w	#1,a0
	cmp.w	a0,d2
	bge.s	.m1
	move.w	d2,txm_x0
.m1:	cmp.w	txm_x1,d0
	ble.s	.mf
	move.w	d0,txm_x1
	bra.s	.mf
.mv:	bsr	txm_clear
.mn:	move.w	d5,txm_y0
	move.w	d1,txm_y1
	move.w	d2,txm_x0
	move.w	d0,txm_x1
	st	txm_n
.mf:
	move.w	$a(a1),d0		; glyph already compiled ? (set font / colours, then
	cmp.l	txg_derp,a2		;  character ; without saving registers) ; same set as
	bne.s	.gc			;  the previous character : its pointers
	cmp.w	txg_derc,d0
	bne.s	.gc
	move.l	txg_dert,a3
	bra.s	.gp
.gc:	lea	txg_sets,a4
	moveq	#TXG_SETS-1,d1
.gj:	cmp.l	(a4),a2
	bne.s	.gn
	cmp.w	4(a4),d0
	beq.s	.gt
.gn:	addq.l	#8,a4
	dbra	d1,.gj
	bra.s	.gl
.gt:	move.l	a4,d1
	sub.l	#txg_sets,d1
	lsl.l	#7,d1
	lea	txg_ptrs,a3
	add.l	d1,a3
	move.l	a2,txg_derp
	move.w	d0,txg_derc
	move.l	a3,txg_dert
.gp:	move.l	(a3,d7.w*4),d1
	beq.s	.gl
	move.l	d1,a3
	bra.s	.gd
.gl:	bsr	tx_glyph		; -> a3 : compiled glyph (opaque points, line by line)
.gd:
	moveq	#0,d0
	move.l	s_table,a0
	move.w	(a0,d5.w*2),d0
	add.w	2(a1),d0		; (like pixel_addr : 16-bit offset)
	move.l	s_base,a0
	add.l	d0,a0			; first line ; the next ones STEP bytes apart (linear tables)
	moveq	#0,d2
.row:	move.w	(a3)+,d1		; number of opaque points of the line
	bra.s	.p2
.p:	move.b	(a3)+,d2		; column, then colour
	move.b	(a3)+,(a0,d2.w)
.p2:	dbra	d1,.p
	lea	STEP(a0),a0
	addq.w	#1,d5
	dbra	d6,.row
.x:	move.w	2(a1),d0		; x += width, bounded by x1
	add.w	d4,d0
	moveq	#0,d1			; (tx_desc)
	move.w	(a1),d1
	lea	(a5,d1.l),a0
	cmp.w	8(a0),d0
	ble.s	.b
	move.w	8(a0),d0
.b:	move.w	d0,2(a1)
.f:	movem.l	(sp)+,d2/d4-d7/a2-a4
	rts

; Compiled glyphs (memory : the real 030 pays for each access) : for a font, two context
; colours and a character, only the opaque points, line by line : (number, then column << 8 |
; colour per point), in words. Colour : the font's if the context's colours are those
; of the font (direct copy, all the points), else the recolouring table of TM.DRV (colours
; 1 and 2 of the font replaced, $FF transparent), like 0x4925 : same points by construction.
; TXG_SETS sets (font, colours) kept, replaced in turn ; reserve of TXG_RESERVE bytes (all
; cleared when it is full).
TXG_SETS	equ	4
TXG_RESERVE	equ	32768

; a1 = context, a2 = font, d7.w = character, d4.w = width, d6.w = height - 1 -> a3 = compiled
; glyph. Keeps the other registers.
tx_glyph:
	movem.l	d0-d7/a0-a2/a4,-(sp)
.deb:	move.w	$a(a1),d0		; colours of the context
	lea	txg_sets,a4
	moveq	#TXG_SETS-1,d1
.j:	cmp.l	(a4),a2
	bne.s	.jn
	cmp.w	4(a4),d0
	beq.s	.jt
.jn:	addq.l	#8,a4
	dbra	d1,.j
	bsr	txg_new		; -> a4 : new set (font, colours)
.jt:	move.l	a4,d1			; set k : pointers txg_ptrs + 1024 k, table txg_tables + 256 k
	sub.l	#txg_sets,d1
	move.l	d1,d2
	lsl.l	#7,d1
	lsl.l	#5,d2
	lea	txg_ptrs,a3
	add.l	d1,a3
	move.l	(a3,d7.w*4),d3
	bne	.ok
	move.l	txg_free,a0		; compile : room for (1 + width) x height words at most
	move.w	d4,d1
	addq.w	#1,d1
	move.w	d6,d0
	addq.w	#1,d0
	mulu	d0,d1
	add.l	d1,d1
	add.l	a0,d1
	cmp.l	#txg_reserve+TXG_RESERVE,d1
	bls.s	.place
	bsr	txg_clear		; (reserve full : everything starts again)
	bra	.deb
.place:	move.l	a0,(a3,d7.w*4)
	move.l	a0,d3
	lea	txg_tables,a3
	add.l	d2,a3			; recolouring table of the set
	moveq	#0,d0			; drawing of the character in the font
	move.b	$204(a2,d7.w),d0
	lsl.w	#8,d0
	move.b	$104(a2,d7.w),d0
	lea	(a2,d0.l),a1
	move.w	6(a4),d5		; 1 : direct copy
.l:	move.l	a0,a2			; (number of points of the line, filled in at the end)
	addq.l	#2,a0
	moveq	#0,d2			; count
	moveq	#0,d7			; column
	bra.s	.c2
.c:	moveq	#0,d0
	move.b	(a1)+,d0
	tst.w	d5
	bne.s	.cp
	move.b	(a3,d0.w),d0
	cmp.b	#$ff,d0
	beq.s	.cn
.cp:	move.w	d7,d1
	lsl.w	#8,d1
	move.b	d0,d1
	move.w	d1,(a0)+
	addq.w	#1,d2
.cn:	addq.w	#1,d7
.c2:	cmp.w	d4,d7
	blo.s	.c
	move.w	d2,(a2)
	dbra	d6,.l
	move.l	a0,txg_free
.ok:	move.l	d3,txg_res
	movem.l	(sp)+,d0-d7/a0-a2/a4
	move.l	txg_res,a3
	rts

; new set (font a2, colours of context a1) at the next place -> a4. Destroys d0-d1/a0.
txg_new:
	moveq	#0,d0
	move.w	txg_turn,d0
	addq.w	#1,txg_turn
	and.w	#TXG_SETS-1,txg_turn
	clr.l	txg_derp		; (set replaced)
	move.l	d0,d1
	lsl.l	#3,d0
	lea	txg_sets,a4
	add.l	d0,a4
	move.l	a2,(a4)
	move.w	$a(a1),4(a4)
	lsl.l	#7,d0			; (8 k << 7 = 1024 k) : pointers of the set cleared
	lea	txg_ptrs,a0
	add.l	d0,a0
	move.w	#256-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lsl.l	#8,d1			; recolouring table : TM.DRV's, colours 1 and 2 of the
	lea	txg_tables,a0		; font replaced by those of the context
	add.l	d1,a0
	move.l	a0,-(sp)
	lea	disp_recol,a3
	moveq	#64-1,d0
.t:	move.l	(a3)+,(a0)+
	dbra	d0,.t
	move.l	(sp)+,a0
	moveq	#0,d0
	move.b	2(a2),d0
	move.b	$a(a1),(a0,d0.w)
	moveq	#0,d0
	move.b	3(a2),d0
	move.b	$b(a1),(a0,d0.w)
	clr.w	6(a4)			; direct copy if the colours are the font's
	move.b	$a(a1),d0
	cmp.b	2(a2),d0
	bne.s	.f
	move.b	$b(a1),d0
	cmp.b	3(a2),d0
	bne.s	.f
	move.w	#1,6(a4)
.f:	rts

; all the sets and the reserve cleared (init_display, reserve full). Keeps the registers.
txg_clear:
	movem.l	d0/a0,-(sp)
	lea	txg_sets,a0
	moveq	#TXG_SETS*2-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	move.l	#txg_reserve,txg_free
	clr.w	txg_turn
	clr.l	txg_derp
	movem.l	(sp)+,d0/a0
	rts

; character d0.b added to the context's buffer (0xd8bc). Keeps the registers except d0.
tx_buffer:
	movem.l	d1/a0-a1,-(sp)
	moveq	#0,d1
	move.w	TX_CTX(a5),d1
	lea	(a5,d1.l),a1
	moveq	#0,d1
	move.w	$e(a1),d1
	addq.w	#1,$e(a1)
	lea	(a5,d1.l),a0
	move.b	d0,(a0)+
	clr.b	(a0)
	movem.l	(sp)+,d1/a0-a1
	rts

; output of a character d0.b according to txt_output
tx_output:
	tst.w	txt_output
	bne	tx_buffer
	bra	tx_chr

; string of bytes a0 (0 at the end) to the output
tx_string:
	move.l	a0,-(sp)
.c:	move.l	(sp),a0
	move.b	(a0),d0
	beq.s	.f
	addq.l	#1,(sp)
	bsr	tx_output
	bra.s	.c
.f:	addq.l	#4,sp
	rts

; next argument -> d0.l (txt_parg)
tx_arg:
	move.l	txt_parg,a0
	move.l	(a0)+,d0
	move.l	a0,txt_parg
	rts

; d0.l = value, d1.w = 1 : signed -> decimal string in txt_number, a0 = its start
tx_dec:
	lea	txt_number+16,a0
	clr.b	-(a0)
	moveq	#0,d2
	tst.w	d1
	beq.s	.u
	tst.l	d0
	bpl.s	.u
	neg.l	d0
	moveq	#1,d2
.u:	divul.l	#10,d1:d0
	add.b	#'0',d1
	move.b	d1,-(a0)
	tst.l	d0
	bne.s	.u
	tst.w	d2
	beq.s	.f
	move.b	#'-',-(a0)
.f:	rts

; d0.w -> hexadecimal string (upper case) in txt_number, a0
tx_hex:
	lea	txt_number+16,a0
	clr.b	-(a0)
	and.l	#$ffff,d0
.h:	move.w	d0,d1
	and.w	#15,d1
	move.b	.digits(pc,d1.w),-(a0)
	lsr.w	#4,d0
	bne.s	.h
	rts
.digits:	dc.b	"0123456789ABCDEF"

; 0x1074e : format a0, arguments txt_args. Keeps d2-d7/a2-a6.
txt_printf:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	#txt_args,txt_parg
	move.l	a0,a3
.c:	move.b	(a3)+,d0
	beq	.f
	cmp.b	#'%',d0
	beq.s	.pc
	bsr	tx_output
	bra.s	.c
.pc:	move.b	(a3)+,d3		; code
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a4		; context
	cmp.b	#'X',d3
	bne.s	.y
	bsr	tx_arg
	move.w	d0,2(a4)
	bra.s	.c
.y:	cmp.b	#'Y',d3
	bne.s	.cc
	bsr	tx_arg
	move.w	d0,4(a4)
	bra.s	.c
.cc:	cmp.b	#'c',d3
	bne.s	.d
	bsr	tx_arg
	bsr	tx_output
	bra.s	.c
.d:	cmp.b	#'d',d3
	bne.s	.u
	bsr	tx_arg
	ext.l	d0
	moveq	#1,d1
	bra.s	.nb
.u:	cmp.b	#'u',d3
	bne.s	.x
	bsr	tx_arg
	and.l	#$ffff,d0
	moveq	#0,d1
.nb:	bsr	tx_dec
.ch:	bsr	tx_string
	bra.s	.c
.x:	cmp.b	#'x',d3
	bne.s	.s
	bsr	tx_arg
	bsr	tx_hex
	bra.s	.ch
.s:	cmp.b	#'s',d3
	bne.s	.b
	bsr	tx_arg
	bclr	#31,d0
	bne.s	.sa
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bra.s	.ch
.sa:	move.l	d0,a0
	bra.s	.ch
.b:	cmp.b	#'B',d3
	bne.s	.ff
	bsr	tx_arg
	move.b	d0,$b(a4)
	bra	.c
.ff:	cmp.b	#'F',d3
	bne.s	.j
	bsr	tx_arg
	move.b	d0,$a(a4)
	bra	.c
.j:	cmp.b	#'J',d3
	bne.s	.dd
	bsr	tx_arg
	move.b	d0,$10(a4)
	bra	.c
.dd:	cmp.b	#'D',d3
	bne.s	.uu
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	moveq	#1,d1
	bra	.nb
.uu:	cmp.b	#'U',d3
	bne.s	.ss
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	moveq	#0,d1
	bra	.nb
.ss:	cmp.b	#'S',d3
	bne.s	.p
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	bsr	far_addr
	bra	.ch
.p:	cmp.b	#'P',d3
	bne.s	.other
	move.w	#SEG_DS,d0
	swap	d0
	move.w	$c(a4),d0
	bsr	txt_paragraph
	bra	.c
.other:	move.b	d3,d0
	bsr	tx_output
	bra	.c
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts

; 0x109b2 : like txt_printf, to the context's buffer (+$C, end at +$E)
txt_buffer:
	movem.l	d0/a1,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.w	$c(a1),$e(a1)
	movem.l	(sp)+,d0/a1
	move.w	#1,txt_output
	bsr	txt_printf
	clr.w	txt_output
	rts

; width of character d0.b of the context's font -> d0.w
tx_width_chr:
	movem.l	d1/a0-a2,-(sp)
	move.w	d0,-(sp)
	bsr	tx_ctx
	move.w	(sp)+,d0
	and.w	#$ff,d0
	move.b	4(a2,d0.w),d0
	and.w	#$ff,d0
	movem.l	(sp)+,d1/a0-a2
	rts

; 0xd596 / 0xd5a9 : paragraph, string d0.l (far pointer) ; alignment [ctx + $10] : 0
; left, 1 right, 2 centre, other : justified. Variables of the original (DGROUP) : 80E2
; (string), 80E6 (position), 80E8 / 80EA (line), 80EC / 80EE (x0, x1), 80F0 (alignment), 80F3
; (room), 80F5 (width).
txt_paragraph:
	movem.l	d2-d7/a2-a4,-(sp)
	move.w	d0,$80E2(a5)		; (two PC words : offset, segment)
	swap	d0
	move.w	d0,$80E4(a5)
	swap	d0
	bsr	far_addr
	move.l	a0,a3			; string (bytes)
	clr.w	$80E6(a5)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a4		; context
	move.b	$10(a4),$80F0(a5)
	moveq	#0,d0
	move.w	(a4),d0
	lea	(a5,d0.l),a0
	move.w	8(a0),$80EE(a5)
	move.w	4(a0),$80EC(a5)
.line:	moveq	#0,d6
	move.w	$80E6(a5),d6		; si
	move.w	d6,$80E8(a5)
	tst.b	(a3,d6.l)
	beq.s	.e
.m:	move.b	(a3,d6.l),d0
	addq.w	#1,d6
	tst.b	d0
	beq.s	.e
	cmp.b	#10,d0
	beq.s	.e
	cmp.b	#' ',d0
	bne.s	.m
	subq.w	#1,d6
.e:	move.w	d6,$80EA(a5)
	move.w	2(a4),d5		; cx = x
	moveq	#0,d6
	move.w	$80E6(a5),d6
.w:	move.b	(a3,d6.l),d0
	beq.s	.over
	cmp.b	#10,d0
	beq.s	.over
	cmp.b	#' ',d0
	bne.s	.w2
	move.w	d6,$80EA(a5)
.w2:	addq.w	#1,d6
	bsr	tx_width_chr
	add.w	d0,d5
	cmp.w	$80EE(a5),d5
	blo.s	.w
	bra.s	.pl
.over:	addq.w	#1,d6
	move.w	d6,$80EA(a5)
.pl:	move.w	$80EE(a5),d0		; room = x1 - x + 1
	sub.w	2(a4),d0
	addq.w	#1,d0
	move.w	d0,$80F3(a5)
	moveq	#0,d5			; width of the line
	moveq	#0,d6
	move.w	$80E8(a5),d6
.lg:	cmp.w	$80EA(a5),d6
	bhs.s	.lg2
	move.b	(a3,d6.l),d0
	bsr	tx_width_chr
	add.w	d0,d5
	addq.w	#1,d6
	bra.s	.lg
.lg2:	move.w	d5,$80F5(a5)
	moveq	#0,d6
	move.w	$80E8(a5),d6		; start
	move.b	$80F0(a5),d0
	cmp.b	#1,d0
	bne.s	.c2
	tst.b	(a3,d6.l)		; right
	beq.s	.d0
	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhi.s	.d0
	move.w	$80EE(a5),d1
	sub.w	$80F5(a5),d1
	addq.w	#1,d1
	move.w	d1,2(a4)
	bra.s	.tr
.d0:	move.w	$80EC(a5),2(a4)
	bra.s	.tr
.c2:	cmp.b	#2,d0
	bne.s	.c0
	tst.b	(a3,d6.l)		; centre
	beq.s	.tr
	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhi.s	.tr
	move.w	$80F3(a5),d1
	sub.w	$80F5(a5),d1
	addq.w	#1,d1
	lsr.w	#1,d1
	add.w	d1,2(a4)
	bra.s	.tr
.c0:	tst.b	d0
	bne	.jus
.tr:	cmp.w	$80EA(a5),d6		; characters of the line
	bhs.s	.tf
	move.b	(a3,d6.l),d0
	beq.s	.tf
	bsr	tx_chr
	addq.w	#1,d6
	bra.s	.tr
.tf:	moveq	#0,d6
	move.w	$80EA(a5),d6
	move.w	d6,$80E6(a5)
	move.b	-1(a3,d6.l),d0
	beq.s	.f
	cmp.b	#10,d0
	beq	.line
	bsr	tx_line
.sp:	moveq	#0,d6
	move.w	$80E6(a5),d6
	cmp.b	#' ',(a3,d6.l)
	bne	.line
	addq.w	#1,$80E6(a5)
	bra.s	.sp
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts
; justified (0xd72f) : not the last line of the paragraph, nor one that does not fit : the spaces at its
; start, then its first word, as they are ; the room left shared between the next spaces (quotient 80F2,
; one more pixel for the first ones : remainder 80F1)
.jus:	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhs	.tj
	moveq	#0,d0
	move.w	$80EA(a5),d0
	move.b	-1(a3,d0.l),d1
	beq	.tj
	cmp.b	#10,d1
	beq	.tj
.js:	moveq	#0,d6			; the spaces
	move.w	$80E8(a5),d6
	cmp.b	#' ',(a3,d6.l)
	bne.s	.jw
	bsr.s	.jc
	bra.s	.js
.jw:	moveq	#0,d6			; the word
	move.w	$80E8(a5),d6
	cmp.b	#' ',(a3,d6.l)
	beq.s	.jn
	bsr.s	.jc
	bra.s	.jw
.jc:	move.b	(a3,d6.l),d0		; character d6 written, 80F5 minus its width, 80E8 + 1
	bsr	tx_chr
	move.b	(a3,d6.l),d0
	bsr	tx_width_chr
	sub.w	d0,$80F5(a5)
	addq.w	#1,$80E8(a5)
	rts
.jn:	move.w	$80EE(a5),d4		; room left : x1 - x + 1 - 80F5
	sub.w	2(a4),d4
	addq.w	#1,d4
	sub.w	$80F5(a5),d4
	moveq	#0,d2			; spaces of the rest
	moveq	#0,d6
	move.w	$80E8(a5),d6
.jk:	cmp.w	$80EA(a5),d6
	bhs.s	.jq
	cmp.b	#' ',(a3,d6.l)
	bne.s	.jk2
	addq.w	#1,d2
.jk2:	addq.w	#1,d6
	bra.s	.jk
.jq:	and.w	#$ff,d2			; (div cl)
	beq.s	.tj
	and.l	#$ffff,d4
	divu	d2,d4
	move.b	d4,$80F2(a5)
	swap	d4
	move.b	d4,$80F1(a5)
	moveq	#0,d6
	move.w	$80E8(a5),d6
.jt:	cmp.w	$80EA(a5),d6
	bhs	.tf
	move.b	(a3,d6.l),d3
	beq	.tf
	move.b	d3,d0
	bsr	tx_chr
	cmp.b	#' ',d3
	bne.s	.jt2
	moveq	#0,d0
	move.b	$80F2(a5),d0
	add.w	d0,2(a4)
	tst.b	$80F1(a5)
	beq.s	.jt2
	subq.b	#1,$80F1(a5)
	addq.w	#1,2(a4)
.jt2:	addq.w	#1,d6
	bra.s	.jt
.tj:	moveq	#0,d6			; the line as it is, from 80E8
	move.w	$80E8(a5),d6
	bra	.tr

; 0x7597 : paragraph of a string of the DGROUP d0.w with context d1.w at (d2.w, d3.w), alignment
; d4.b ; +$C and +$10 of the context given back afterwards.
txt_7597:
	movem.l	d2-d7/a2-a4,-(sp)
	moveq	#0,d5
	move.w	d1,d5
	move.w	d5,TX_CTX(a5)		; (0xd820)
	lea	(a5,d5.l),a4
	move.w	d2,2(a4)		; (0xd83e)
	move.w	d3,4(a4)
	move.w	$c(a4),-(sp)
	move.b	$10(a4),-(sp)
	move.w	d0,$c(a4)
	move.b	d4,$10(a4)
	swap	d0
	move.w	#SEG_DS,d0
	swap	d0
	bsr	txt_paragraph
	move.b	(sp)+,$10(a4)
	move.w	(sp)+,$c(a4)
	movem.l	(sp)+,d2-d7/a2-a4
	rts

; 0x32b1 : signed d0.w -> decimal string in the DGROUP d1.w (0 at the end) -> d0.w = d1
txt_itoa:
	movem.l	d1-d2/a0-a1,-(sp)
	ext.l	d0
	move.w	d1,-(sp)
	moveq	#1,d1
	bsr	tx_dec
	moveq	#0,d1
	move.w	(sp)+,d1
	lea	(a5,d1.l),a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	movem.l	(sp)+,d1-d2/a0-a1
	move.w	d1,d0
	rts

	section	bss
txt_args:	ds.l	16
txt_parg:	ds.l	1
txt_output:	ds.w	1
txt_number:	ds.b	16
tx_table:	ds.b	256
tx_key_p:	ds.l	1		; font and colours of tx_table
tx_key_c:	ds.w	1
txg_sets:	ds.l	TXG_SETS*2	; (font.l, colours.w, copy.w) per set
txg_derp:	ds.l	1		; last set found by tx_chr : font (0 : none),
txg_dert:	ds.l	1		;  its pointers, its colours
txg_derc:	ds.w	1
txg_ptrs:	ds.l	TXG_SETS*256	; compiled glyph of each character (0 : not yet)
txg_tables:	ds.b	TXG_SETS*256	; recolouring table of each set
txg_free:	ds.l	1
txg_res:	ds.l	1
txg_turn:	ds.w	1
txg_reserve:	ds.b	TXG_RESERVE
	even
tx_pol_key:	ds.l	1		; font (far pointer) and its address (tx_ctx)
tx_pol_addr:	ds.l	1
disp_recol:	ds.b	256		; recolouring of the characters (TM.DRV cs:0x4819)
	even
	section	text

	ifd	PROF_SUB
	section	bss
tx_prof:	ds.l	16
	section	text
	endc
