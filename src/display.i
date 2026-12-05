; display.i - the game's index screen (disp_screen : 320 x 200, one byte per pixel, like the PC's
; VGA) shown by the Falcon, within the extents written since the previous conversion (ec_x0 / ec_x1,
; marked by pilots.i), only what changed (shadow copy disp_shadow).
; - SCREEN8 : 8-bit screen in interleaved planes ; the changed groups of 16 pixels converted by runs by
;   c2p_kalms.i (Kalms's c2p1x1_8, ~10 times faster than c2p8.i) ; the DAC's palette written
;   to the Videl's registers at the start of the VBL after each change (pal8_vbl ; asked again after
;   each VBL by the program : disp_palette_write), with no reconversion. The Videl reads half as much as in true colour.
; - else (SCREEN16) : true colour, changed longs (4 pixels) converted to RGB565 ; palette
;   changed : the whole screen.
; To include after departure.i.

	section	text

	ifd	SCREEN8
	include	"c2p_kalms.i"

; a0 = screen (interleaved planes, 320 bytes per line : a group of 16 pixels in index has the same
; offset in the planes). In each line's extent, the groups of 16 pixels changed (compared with the
; shadow copy disp_shadow) : each run of them converted in one go by c2p_kalms.i.
disp_convert:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	txm_clear		; (text mark pending)
	move.l	a0,-(sp)		; (screen)
	tst.w	disp_dac_change
	beq	.p
	clr.w	disp_dac_change
	bsr	disp_palette_tos
.p:	move.l	(sp)+,c8_scr
	move.l	disp_screen,c8_idx
	move.l	#disp_shadow,c8_shd
	move.l	#ec_x0,c8_ec
	sf	c8_all
	tst.b	c8_done			; first time : the whole screen
	bne.s	.d
	st	c8_done
	st	c8_all
.d:	C2P_MASKS
	move.w	#200-1,c8_y
.y:	move.l	c8_ec,a5		; lines : only the extent written (ec_x0 / ec_x1)
	move.w	(a5),d0
	move.w	400(a5),d1
	move.w	#$7FFF,(a5)
	move.w	#-$8000,400(a5)
	addq.l	#2,c8_ec
	tst.b	c8_all
	beq.s	.y1
	moveq	#0,d0
	move.w	#319,d1
.y1:	tst.w	d0
	bpl.s	.k0
	moveq	#0,d0
.k0:	cmp.w	#319,d1
	ble.s	.k1
	move.w	#319,d1
.k1:	cmp.w	d0,d1
	blt	.ny			; (nothing written)
	and.w	#-16,d0
	or.w	#15,d1
	addq.w	#1,d1
	move.l	c8_idx,a3		; a3 = index, a4 = shadow, a5 = end of the extent
	lea	(a3,d1.w),a5
	add.w	d0,a3
	move.l	c8_shd,a4
	add.w	d0,a4
	tst.b	c8_all
	beq.s	.g0
	move.l	a3,a6			; (whole screen : one run)
.al:	move.l	(a3)+,(a4)+
	move.l	(a3)+,(a4)+
	move.l	(a3)+,(a4)+
	move.l	(a3)+,(a4)+
	cmp.l	a3,a5
	bne.s	.al
	bra.s	.eol
.g0:	sub.l	a6,a6			; a6 = start of the run of changed groups (0 : none)
.g:	cmp.l	a3,a5
	beq.s	.eol
	move.l	(a3),d0
	cmp.l	(a4),d0
	bne.s	.chg
	move.l	4(a3),d0
	cmp.l	4(a4),d0
	bne.s	.chg
	move.l	8(a3),d0
	cmp.l	8(a4),d0
	bne.s	.chg
	move.l	12(a3),d0
	cmp.l	12(a4),d0
	bne.s	.chg
	move.l	a6,d0			; unchanged : the run before converted
	bne.s	.cv
	lea	16(a3),a3
	lea	16(a4),a4
	bra.s	.g
.cv:	bsr.s	.run
	bra.s	.g
.chg:	move.l	a6,d0
	bne.s	.in
	move.l	a3,a6
.in:	move.l	(a3)+,(a4)+		; shadow updated
	move.l	(a3)+,(a4)+
	move.l	(a3)+,(a4)+
	move.l	(a3)+,(a4)+
	bra.s	.g
.eol:	move.l	a6,d0
	beq.s	.ny
	bsr.s	.run
.ny:	add.l	#320,c8_idx
	add.l	#320,c8_scr
	add.l	#320,c8_shd
	subq.w	#1,c8_y
	bpl	.y
	movem.l	(sp)+,d2-d7/a2-a6
	rts
; the run a6 -> a3 converted to the screen (a6 cleared ; a3-a5 kept)
.run:	movem.l	a3-a5,c8_regs
	move.l	a6,a0
	move.l	a3,a2
	move.l	a6,d0
	sub.l	c8_idx,d0
	move.l	c8_scr,a1
	add.l	d0,a1
	bsr	c2p_run
	movem.l	c8_regs,a3-a5
	sub.l	a6,a6
	rts

; disp_dac (256 x 3 bytes of 6 bits) -> disp_pal_v (the Videl's format : RRRRRRxx GGGGGGxx 00000000
; BBBBBBxx), then written to the registers (like Beast : never VsetRGB, the return to the desktop
; crashed on the real Falcon with it). Modifies d0-d3/a0-a1.
disp_palette_tos:
	lea	disp_dac,a0
	lea	disp_pal_v,a1
	move.w	#256-1,d2
.l:	moveq	#0,d0
	move.b	(a0)+,d0		; red
	lsl.w	#8,d0
	move.b	(a0)+,d0		; green
	swap	d0
	moveq	#0,d1
	move.b	(a0)+,d1		; blue
	or.w	d1,d0
	lsl.l	#2,d0
	move.l	d0,(a1)+
	dbra	d2,.l
	tst.w	machine_tt		; TT : the palette given with the screen (tt_show, at the VBL that shows
	beq.s	disp_palette_write	;  it), not now while the previous screen is shown
	move.l	#disp_pal_v,tt_pal_src
	st	tt_pal_staged
	rts
; disp_pal_v -> colour registers. Falcon : at the start of the next VBL (pal8_vbl ; written during the
; picture, the real Falcon shows noise on the lines being displayed, V49) ; TT : into pal_shadow
; (palette_addr, converted by tt_vbl). Keeps the registers.
disp_palette_write:
	tst.w	machine_tt
	bne.s	.tt
	st	pal8_pend
	rts
.tt:	movem.l	d0/a0-a1,-(sp)
	lea	disp_pal_v,a0
	move.l	palette_addr,a1
	move.w	#256-1,d0
.e:	move.l	(a0)+,(a1)+
	dbra	d0,.e
	movem.l	(sp)+,d0/a0-a1
	rts

; Falcon : the VBL ($70) writes disp_pal_v to the Videl first thing when pal8_pend is set (movem : ~0.2 ms
; at 16 MHz, in the blank above the picture), then the TOS's VBL. pal8_on : installed (main, after the
; desktop's palette is saved) ; pal8_off : removed before that palette is given back (falcon.i also
; puts $70 back at the exit). No-op on the TT (tt_vbl).
pal8_on:
	tst.w	machine_tt
	bne.s	.r
	tst.b	pal8_inst
	bne.s	.r
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	$70.w,pal8_old70
	move.l	#pal8_vbl,$70.w
	st	pal8_inst
	move.w	(sp)+,sr
.r:	rts
pal8_off:
	tst.b	pal8_inst
	beq.s	.r
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	pal8_old70,$70.w
	sf	pal8_inst
	sf	pal8_pend
	move.w	(sp)+,sr
.r:	rts
pal8_vbl:
	tst.b	pal8_pend
	beq.s	.j
	movem.l	d0-d7/a0-a2,-(sp)
	sf	pal8_pend
	lea	disp_pal_v,a0
	lea	$ffff9800.w,a1
	moveq	#256/8-1,d4
.c:	movem.l	(a0)+,d0-d3/d5-d7/a2
	movem.l	d0-d3/d5-d7/a2,(a1)
	lea	32(a1),a1
	dbra	d4,.c
	movem.l	(sp)+,d0-d7/a0-a2
.j:	move.l	pal8_old70,-(sp)
	rts

	section	bss
disp_pal_v:	ds.l	256		; the game's palette in the Videl's format
disp_shadow:	ds.b	64000		; indexes already converted
c8_scr:		ds.l	1		; (line : screen, index, shadow, extent)
c8_idx:		ds.l	1
c8_shd:		ds.l	1
c8_ec:		ds.l	1
c8_regs:	ds.l	3
c8_y:		ds.w	1
c8_all:	ds.b	1
c8_done:	ds.b	1
pal8_old70:	ds.l	1		; (the $70 vector before pal8_vbl)
pal8_pend:	ds.b	1		; -1 : disp_pal_v to write at the next VBL
pal8_inst:	ds.b	1		; -1 : pal8_vbl installed
	even
	section	text

	else

; a0 = true colour screen (320 x 200 x 2)
disp_convert:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	txm_clear		; (text mark pending)
	move.l	a0,a2
	ifd	FLASH_PAINT
	move.l	a0,fl_tc
	endc
	lea	disp_pal565,a3
	tst.w	disp_dac_change
	beq.s	.d
	clr.w	disp_dac_change
	ifd	NO_PAL_PART		; (-DNO_PAL_PART : a palette changed : the whole screen converted again)
	bsr	disp_palette565
	bra	.whole
	else
	bsr	pal_part		; (a few colours changed : only their pixels written again, the screen in
	tst.w	d0			;  index read once ; more than PAL_PART_MAX : the whole screen)
	bne	.whole
	endc
.d:	move.l	disp_screen,a0		; lines : only the extent written (ec_x0 / ec_x1, by 4 pixels)
	lea	disp_shadow,a1
	moveq	#0,d4			; (2 y)
	move.w	#200-1,d5
.y:	lea	ec_x0,a4
	move.w	(a4,d4.l),d2
	move.w	400(a4,d4.l),d3
	cmp.w	d2,d3
	blt.s	.n			; (nothing written)
	move.w	#$7FFF,(a4,d4.l)
	move.w	#-$8000,400(a4,d4.l)
	tst.w	d2
	bpl.s	.k0
	moveq	#0,d2
.k0:	cmp.w	#319,d3
	ble.s	.k1
	move.w	#319,d3
.k1:	lsr.w	#2,d2
	lsr.w	#2,d3
	sub.w	d2,d3			; (longs - 1)
	bmi.s	.n
	moveq	#0,d0
	move.w	d2,d0
	lsl.l	#2,d0
	lea	(a0,d0.l),a5
	lea	(a1,d0.l),a6
	add.l	d0,d0
	lea	(a2,d0.l),a4
.l:	cmpm.l	(a5)+,(a6)+
	bne.s	.cv
	addq.l	#8,a4
	dbra	d3,.l
	bra.s	.n
.cv:	move.l	-4(a5),d0		; 4 pixels changed : shadow and true colour
	move.l	d0,-4(a6)
	moveq	#0,d1
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	dbra	d3,.l
.n:	lea	320(a0),a0
	lea	320(a1),a1
	lea	640(a2),a2
	addq.l	#2,d4
	dbra	d5,.y
.over:
	ifd	FLASH_PAINT
	bsr	fl_update
	endc
	movem.l	(sp)+,d2-d7/a2-a6
	rts
.whole:
	ifd	FIGHT_TRACE		; (whole conversions counted at $3e8)
	addq.l	#1,$3e8.w
	endc
	ifnd	NO_PAL_PART
	bsr	pp_reset
	endc
	bsr	ec_erase		; the whole screen (palette changed)
	move.l	disp_screen,a0
	lea	disp_shadow,a1
	move.w	#64000/4-1,d7
	moveq	#0,d1
.t:	move.l	(a0)+,d0
	move.l	d0,(a1)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	dbra	d7,.t
	ifd	FLASH_PAINT
	sf	fl_on			; (the whole screen as the palette : no flash painted any more)
	bsr	fl_update
	endc
	movem.l	(sp)+,d2-d7/a2-a6
	rts

	ifd	FLASH_PAINT
; -DFLASH_PAINT=1 / 2 : the red flash of an impact without the palette (colour 191, the view's background ; the
; whole view written again in true colour took more than a frame on the 68030, its filling seen) : painted in the
; true colour screen over the pixels of colour 191 of the view (its segments by line, rt_seg) : 1 one line in two,
; 2 a frame of FL_W pixels along the view's edges ; given back the same way (the palette's colour) at its end.
; disp_7a46 sets fl_want ; at the end of disp_convert : fl_update. Between, the copy of the view writes the
; palette's colour (holes in the red) ; given back exactly : the pixels of colour 191 then.
FL_COL	equ	191
FL_W	equ	6
FL_RED	equ	$C000			; (red 0x30 of 6 bits, RGB565)
fl_update:
	move.b	fl_want,d0
	cmp.b	fl_on,d0
	beq	.r
	tst.b	rt_ok			; (the view's segments by line : else nothing)
	beq	.r
	movem.l	d0-d7/a0-a4,-(sp)
	move.b	d0,fl_on
	move.w	disp_pal565+2*FL_COL,d5	; the colour : the palette's, or red
	tst.b	d0
	beq.s	.c
	move.w	#FL_RED,d5
.c:	move.w	d5,d6
	swap	d5
	move.w	d6,d5
	move.l	#FL_COL*$01010101,d4
	lea	rt_seg,a2		; first and last lines of the view : d2, d3
	move.w	(a2),d2
	bmi	.f
	move.l	a2,a3
.l0:	move.w	(a3)+,d0
	bmi.s	.l1
	move.w	d0,d3
	move.w	(a3)+,d0
	lsl.w	#2,d0
	add.w	d0,a3
	bra.s	.l0
.l1:
.y:	move.w	(a2)+,d1		; line
	bmi	.f
	move.w	(a2)+,a4		; segments
	move.w	d1,d0
	mulu.w	#320,d0
	move.l	disp_screen,a0
	add.l	d0,a0			; (index of x = 0)
	move.l	fl_tc,a1
	add.l	d0,a1
	add.l	d0,a1			; (true colour of x = 0)
	ifeq	FLASH_PAINT-1
	move.w	d1,d0			; one line in two : the whole segments
	sub.w	d2,d0
	btst	#0,d0
	bne	.skip
.s:	movem.w	(a2)+,d0/d7		; x, n
	bsr	fl_span
	subq.w	#1,a4
	cmp.w	#0,a4
	bne.s	.s
	bra.s	.y
	else
	move.w	d1,d0			; a frame : the lines near the first and the last : the whole segments
	sub.w	d2,d0
	cmp.w	#FL_W,d0
	blt.s	.s
	move.w	d3,d0
	sub.w	d1,d0
	cmp.w	#FL_W,d0
	bge.s	.e
.s:	movem.w	(a2)+,d0/d7		; x, n
	bsr	fl_span
	subq.w	#1,a4
	cmp.w	#0,a4
	bne.s	.s
	bra	.y
.e:	move.w	(a2),d0			; the others : FL_W pixels at the line's left end and right end
	moveq	#FL_W,d7
	bsr	fl_span
	move.w	a4,d0
	subq.w	#1,d0
	lsl.w	#2,d0
	movem.w	(a2,d0.w),d0/d7		; (last segment : x, n)
	add.w	d7,d0
	moveq	#FL_W,d7
	sub.w	d7,d0
	bsr	fl_span
	endc
.skip:	move.w	a4,d0
	lsl.w	#2,d0
	add.w	d0,a2
	bra	.y
.f:	movem.l	(sp)+,d0-d7/a0-a4
.r:	rts

; pixels d0.w (x) to d0 + d7 - 1 of the line (a0 : index of x = 0, a1 : its true colour) : those of colour FL_COL
; (d4 : 4 times) in d5 (2 pixels). Keeps d2-d5/a0-a4.
fl_span:
	tst.w	d7
	ble	.r
	movem.l	d6/a0-a1,-(sp)
	add.w	d0,a0
	add.w	d0,a1
	add.w	d0,a1
.h:	move.l	a0,d0			; (bytes until the index is long aligned)
	and.w	#3,d0
	beq.s	.l4
	cmp.b	#FL_COL,(a0)+
	bne.s	.h1
	move.w	d5,(a1)
.h1:	addq.l	#2,a1
	subq.w	#1,d7
	bgt.s	.h
	bra.s	.x
.l4:	move.w	d7,d6
	lsr.w	#2,d6
	bra.s	.l2
.l:	move.l	(a0)+,d0
	cmp.l	d4,d0
	bne.s	.m
	move.l	d5,(a1)+
	move.l	d5,(a1)+
	bra.s	.l2
.m:	rol.l	#8,d0
	cmp.b	#FL_COL,d0
	bne.s	.m1
	move.w	d5,(a1)
.m1:	rol.l	#8,d0
	cmp.b	#FL_COL,d0
	bne.s	.m2
	move.w	d5,2(a1)
.m2:	rol.l	#8,d0
	cmp.b	#FL_COL,d0
	bne.s	.m3
	move.w	d5,4(a1)
.m3:	rol.l	#8,d0
	cmp.b	#FL_COL,d0
	bne.s	.m4
	move.w	d5,6(a1)
.m4:	addq.l	#8,a1
.l2:	dbra	d6,.l
	and.w	#3,d7
	bra.s	.t2
.t:	cmp.b	#FL_COL,(a0)+
	bne.s	.t1
	move.w	d5,(a1)
.t1:	addq.l	#2,a1
.t2:	dbra	d7,.t
.x:	movem.l	(sp)+,d6/a0-a1
.r:	rts
	section	bss
fl_tc:		ds.l	1		; (disp_convert : the true colour screen)
fl_want:	ds.b	1		; the flash wanted (disp_7a46), painted (fl_update)
fl_on:		ds.b	1
	even
	section	text
	endc

	ifd	CHECK_TC
; (check) true colour screen a0 computed again from the index screen : pixels differing
; added to check_tc (an updated shadow is not required : only the image counts)
disp_check:
	movem.l	d0-d3/a0-a3,-(sp)
	tst.w	disp_dac_change		; (palette changed, not yet converted : nothing)
	bne.s	.f
	ifd	FLASH_PAINT
	tst.b	fl_on			; (the flash painted over the palette's colours : not checked)
	bne.s	.f
	endc
	move.l	disp_screen,a1
	lea	disp_pal565,a2
	move.l	#64000-1,d2
	moveq	#0,d1
.p:	move.b	(a1)+,d1
	move.w	(a2,d1.w*2),d3
	cmp.w	(a0)+,d3
	beq.s	.n
	addq.l	#1,check_tc
.n:	subq.l	#1,d2
	bpl.s	.p
.f:	movem.l	(sp)+,d0-d3/a0-a3
	rts
	section	bss
check_tc:	ds.l	1
	section	text
	endc

	ifnd	NO_PAL_PART
; The palette changed (a light of the cockpit, the red flash of the view : one or a few colours) : disp_pal565
; computed again ; the colours changed flagged (pp_flags) ; if there are at most PAL_PART_MAX of them, the pixels
; of these colours (the screen in index, disp_screen) written again in true colour (a2 = the true colour screen)
; -> d0.w = 0 ; more : d0.w = 1 (the whole screen to convert : .whole). Keeps a2-a3.
PAL_PART_MAX	equ	16
pal_part:
	movem.l	d2-d7/a0-a1/a4-a6,-(sp)
	lea	pp_old,a0		; the previous palette kept
	lea	disp_pal565,a1
	move.w	#256/2-1,d0
.k:	move.l	(a1)+,(a0)+
	dbra	d0,.k
	bsr	disp_palette565
	lea	pp_old,a0
	lea	disp_pal565,a1
	lea	pp_flags,a4
	moveq	#0,d5			; colours changed
	move.w	#256-1,d0
.c:	move.w	(a0)+,d1
	cmp.w	(a1)+,d1
	sne	(a4)+
	beq.s	.c1
	addq.w	#1,d5
.c1:	dbra	d0,.c
	move.w	d5,pp_count
	moveq	#0,d0
	tst.w	d5
	beq	.f
	moveq	#1,d0
	cmp.w	#PAL_PART_MAX,d5
	bhi	.f
	moveq	#0,d6			; lines to read : those of the changed colours seen before (pp_lo, pp_hi),
	move.w	#199,d2			;  all if one of them was not (its lines noted then)
	moveq	#0,d3			; (first, last)
	lea	pp_flags,a4
	lea	pp_lo,a5
	move.w	#$7FFF,d4		; (min of the lo)
	move.w	#-1,d5			; (max of the hi)
	moveq	#0,d0
.r:	tst.b	(a4,d0.w)
	beq.s	.r1
	move.w	(a5,d0.w*2),d1
	cmp.w	#$7FFF,d1
	beq	.all
	cmp.w	d4,d1
	bge.s	.r2
	move.w	d1,d4
.r2:	move.w	512(a5,d0.w*2),d1
	cmp.w	d5,d1
	ble.s	.r1
	move.w	d1,d5
.r1:	addq.w	#1,d0
	cmp.w	#256,d0
	blo.s	.r
	move.w	d4,d3
	move.w	d5,d2
	sf	pp_rec			; (lines known : not noted again)
	bra.s	.go
.all:	moveq	#0,d3
	move.w	#199,d2
	st	pp_rec
.go:	sub.w	d3,d2			; (lines - 1)
	bmi	.done
	move.l	disp_screen,a0
	move.w	d3,d0
	mulu.w	#320,d0
	add.l	d0,a0
	move.l	a2,a1
	add.l	d0,a1
	add.l	d0,a1
	moveq	#0,d1
	ifnd	NO_PP_ONE
	cmp.w	#1,pp_count		; one colour changed (the red flash : the view's background) : by groups
	beq	.one			;  of 4 pixels, those all of it written as 2 longs
	endc
.y:	moveq	#320/4-1,d7
.p:	move.l	(a0)+,d0
	rol.l	#8,d0
	move.b	d0,d1
	tst.b	(a4,d1.w)
	beq.s	.p1
	move.w	(a3,d1.w*2),(a1)
	tst.b	pp_rec
	beq.s	.p1
	bsr	.seen
.p1:	rol.l	#8,d0
	move.b	d0,d1
	tst.b	(a4,d1.w)
	beq.s	.p2
	move.w	(a3,d1.w*2),2(a1)
	tst.b	pp_rec
	beq.s	.p2
	bsr	.seen
.p2:	rol.l	#8,d0
	move.b	d0,d1
	tst.b	(a4,d1.w)
	beq.s	.p3
	move.w	(a3,d1.w*2),4(a1)
	tst.b	pp_rec
	beq.s	.p3
	bsr	.seen
.p3:	rol.l	#8,d0
	move.b	d0,d1
	tst.b	(a4,d1.w)
	beq.s	.p4
	move.w	(a3,d1.w*2),6(a1)
	tst.b	pp_rec
	beq.s	.p4
	bsr	.seen
.p4:	addq.l	#8,a1
	dbra	d7,.p
	addq.w	#1,d3
	dbra	d2,.y
.done:
	moveq	#0,d0
.f:	movem.l	(sp)+,d2-d7/a0-a1/a4-a6
	rts
.seen:	cmp.w	(a5,d1.w*2),d3		; colour d1.w seen on line d3.w : its lines widened
	bge.s	.s1
	move.w	d3,(a5,d1.w*2)
.s1:	cmp.w	512(a5,d1.w*2),d3
	ble.s	.s2
	move.w	d3,512(a5,d1.w*2)
.s2:	rts
	ifnd	NO_PP_ONE
; one colour changed : d4.l = its index in the 4 bytes, d5.l = its true colour in 2 words ; a group of 4 pixels
; equal to d4 : 2 longs written, else its pixels one by one (.y's steps, without the table pp_flags)
.one:	lea	pp_flags,a6		; the colour
	moveq	#0,d4
.o0:	tst.b	(a6,d4.w)
	bne.s	.o1
	addq.w	#1,d4
	bra.s	.o0
.o1:	move.w	(a3,d4.w*2),d5
	move.w	d5,d6
	swap	d5
	move.w	d6,d5
	move.b	d4,d6			; (byte, then the 4 bytes)
	lsl.w	#8,d4
	move.b	d6,d4
	move.w	d4,d6
	swap	d4
	move.w	d6,d4
	move.l	#$01010101,a4
.oy:	moveq	#320/4-1,d7
	sub.l	a6,a6			; (the colour seen on the line : noted once at its end, pp_rec)
.op:	move.l	(a0)+,d0
	eor.l	d4,d0			; (bytes 0 : the colour)
	beq.s	.oa
	move.l	d0,d6			; a byte 0 ? (x - $01010101) & ~x & $80808080
	sub.l	a4,d6
	not.l	d6
	or.l	d0,d6
	not.l	d6
	and.l	#$80808080,d6
	bne.s	.om
	addq.l	#8,a1			; (none : nothing written)
.on:	dbra	d7,.op
	cmp.w	#0,a6
	beq.s	.ol
	tst.b	pp_rec
	beq.s	.ol
	move.b	d4,d1			; (lines of the colour noted)
	bsr	.seen
.ol:	addq.w	#1,d3
	dbra	d2,.oy
	bra	.done
.oa:	move.l	d5,(a1)+		; the 4 of the colour
	move.l	d5,(a1)+
	move.w	#1,a6
	bra.s	.on
.om:	moveq	#4-1,d6			; some of the colour (d0 : their bytes 0)
	move.w	#1,a6
.oq:	rol.l	#8,d0
	tst.b	d0
	bne.s	.or
	move.w	d5,(a1)
.or:	addq.l	#2,a1
	dbra	d6,.oq
	bra.s	.on
	endc

; the lines of the colours forgotten (a new view, a whole conversion : they may be anywhere). Keeps the registers.
pp_reset:
	movem.l	d0/a0,-(sp)
	lea	pp_lo,a0
	move.w	#256-1,d0
.l:	move.w	#$7FFF,(a0)
	move.w	#-1,512(a0)
	addq.l	#2,a0
	dbra	d0,.l
	movem.l	(sp)+,d0/a0
	rts
	section	bss
pp_old:		ds.w	256
pp_flags:	ds.b	256
pp_lo:		ds.w	256		; first and last line where each colour was seen ($7FFF : unknown)
pp_hi:		ds.w	256
pp_rec:		ds.b	1		; (pal_part : the lines of the colours noted during this reading)
	even
pp_count:	ds.w	1		; (pal_part : colours changed)
	even
	section	text
	endc

; disp_dac (256 x 3 bytes of 6 bits) -> disp_pal565
disp_palette565:
	lea	disp_dac,a0
	lea	disp_pal565,a1
	move.w	#256-1,d2
.c:	moveq	#0,d0
	move.b	(a0)+,d0		; red 6 -> 5 bits
	lsr.w	#1,d0
	lsl.w	#6,d0
	or.b	(a0)+,d0		; green 6 bits
	lsl.w	#5,d0
	moveq	#0,d1
	move.b	(a0)+,d1		; blue 6 -> 5 bits
	lsr.w	#1,d1
	or.w	d1,d0
	move.w	d0,(a1)+
	dbra	d2,.c
	rts

	section	bss
disp_pal565:	ds.w	256
disp_shadow:	ds.b	64000		; indexes already converted
	even
	section	text
	endc
