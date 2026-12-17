; cockpit.i - display of the flight in 68030 (TrainSim) : objects of the view (sort 0x8818, drawing 0x8939,
; clearing 0x8897), sight and marks of the target (0x23c9e, 0x23753, 0x23de7) with the
; locking of the missiles (0x234a7), texts of the TrainSim (0x6bfa), view copied to the screen
; (0x53bb), "Get Ready" (0x3e516), dispatch of the displays called by the logic
; (disp_hook : offset in d0, like call_display). To the pixel like the model (view.py,
; cockpit.py, world.py). To include after pilots.i, text.i ; instruments : instruments.i.
; Conventions of ia.i (d0-d3/a0-a1 destroyed, d4-d7/a2-a4 kept, a5 = DGROUP).

C_VIEW		equ	$A812		; descriptors : view, screen
C_SCREEN		equ	$9EA2
C_BG		equ	$2E25		; colour of the background of the view (byte)
V_TAKEN		equ	$3C0F		; marks of the sort (words)
V_LIST		equ	$42E8		; objects to draw (bx), end -1
V_PROF		equ	$B862
V_X		equ	$ACC4		; position on screen (relative to the centre ; $7D00 : absent)
V_Y		equ	$AD44
V_TYPE		equ	$BD1A
V_SCL		equ	$B8F6
V_FLAGS		equ	$B7CA
V_VIEW		equ	$BB02
V_ANGLE		equ	$BEB2
V_EX		equ	$BC0E		; place of the last drawing
V_EY		equ	$BC8E
V_IMG		equ	$C754		; longs (4 i)
V_SCENERY		equ	$9F46		; images of the types 2 and 4
V_CURRENT	equ	$3C8F
V_CX		equ	$3BE4
V_CY		equ	$3BE6
C_TEAM	equ	$BE94

	section	text

; p_col = colour of the background of the view
col_bg:
	moveq	#0,d0
	move.b	C_BG(a5),d0
	move.w	d0,p_col
	rts

; --- objects of the view -----------------------------------------------------------------------------
; 0x8818 : selection sort of the deepest (the first one when equal), stop at depth
; 0 ; kept : X <> $7D00, type <> 0, and type <= 4 (unsigned) or scale > 4 (signed).
disp_8818:
	ENTER
	lea	-64*4(sp),sp		; (sorted keys : depth << 16 | 255 - bx, decreasing)
	move.l	sp,a3
	moveq	#0,d7			; number of keys
	moveq	#0,d4			; bx
.c:	moveq	#0,d0
	move.w	V_PROF(a5,d4.w),d0
	beq.s	.z
	move.w	#-1,V_TAKEN(a5,d4.w)	; (taken : any non-zero depth, like the original)
	swap	d0
	move.w	#255,d1
	sub.w	d4,d1
	move.w	d1,d0
	move.w	d7,d2
	lea	(a3,d7.w*4),a0
.i:	subq.w	#1,d2			; insertion (keys all different)
	bmi.s	.p
	cmp.l	-4(a0),d0
	bls.s	.p
	move.l	-4(a0),(a0)
	subq.l	#4,a0
	bra.s	.i
.p:	move.l	d0,(a0)
	addq.w	#1,d7
	bra.s	.s
.z:	clr.w	V_TAKEN(a5,d4.w)
.s:	addq.w	#2,d4
	cmp.w	#128,d4
	blo.s	.c
	lea	V_LIST(a5),a2		; objects to draw, from the deepest to the least deep
	move.l	a3,a0
.o:	subq.w	#1,d7
	bmi.s	.over
	move.l	(a0)+,d0
	move.w	#255,d5
	sub.w	d0,d5			; bx
	cmp.w	#$7D00,V_X(a5,d5.w)
	beq.s	.o
	move.w	V_TYPE(a5,d5.w),d0
	beq.s	.o
	cmp.w	#4,d0
	bls.s	.ret
	cmp.w	#4,V_SCL(a5,d5.w)
	ble.s	.o
.ret:	move.w	d5,(a2)+
	bra.s	.o
.over:	move.w	#-1,(a2)
	lea	64*4(sp),sp
	LEAVE

; (0x8818 of the original : while some are left, the largest depth among the 64 objects not
; taken, when equal the smallest index ; end at zero depth : 4 096 reads at worst. Here a
; single pass and an insertion sort of the non-zero depths : same list, same marks
; V_TAKEN ; real 030 : 2.15 ms per turn, 5.7 times Hatari, 2026-10-24.)

; parameters of object bx = d4 (view, angle, scale, flags, image)
param_object:
	move.w	V_VIEW(a5,d4.w),p_idx
	move.w	V_ANGLE(a5,d4.w),p_angle
	move.w	V_SCL(a5,d4.w),p_scl
	move.w	V_FLAGS(a5,d4.w),p_flags
	move.w	d4,d0
	add.w	d0,d0
	move.l	V_IMG(a5,d0.w),p_img
	rts

; 0x8939 : drawing of the objects of the list at the centre of the view + (X, Y), place kept in EX, EY.
disp_8939:
	ENTER
	lea	V_LIST(a5),a2
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	ifnd	NO_SC_FAST
	sf	scb_st
	endc
.o:	move.w	(a2)+,d4
	cmp.w	#-1,d4
	beq	.f
	move.w	V_TYPE(a5,d4.w),d5
	beq.s	.o
	move.w	d4,V_CURRENT(a5)
	move.w	V_Y(a5,d4.w),d0
	add.w	V_CY(a5),d0
	move.w	d0,V_EY(a5,d4.w)
	move.w	d0,p_y
	move.w	V_X(a5,d4.w),d0
	add.w	V_CX(a5),d0
	move.w	d0,V_EX(a5,d4.w)
	move.w	d0,p_x
	cmp.w	#2,d5
	beq.s	.d
	cmp.w	#4,d5
	beq.s	.d
	bsr	param_object
	ifd	NO_SU_MARK
	bsr	su_draw
	else
	bsr	su_draw_m		; (the drawing's own box marked)
	endc
	bra.s	.o
.d:	move.l	V_SCENERY(a5),p_img
	move.w	V_VIEW(a5,d4.w),p_idx
	ifd	NO_SC_FAST
	bsr	tm_image
	else
	move.w	V_VIEW(a5,d4.w),d1
	bsr	scb_draw		; (the scenery's images : the context found once a frame)
	endc
	bra	.o
.f:	LEAVE

; 0x8897 : clearing of each object of the list at the place of its last drawing (background).
disp_8897:
	ENTER
	lea	V_LIST(a5),a2
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	bsr	col_bg
	ifnd	NO_SC_FAST
	sf	scb_st
	endc
.o:	move.w	(a2)+,d4
	cmp.w	#-1,d4
	beq.s	.f
	cmp.w	#$7D00,V_X(a5,d4.w)
	beq.s	.o
	move.w	V_TYPE(a5,d4.w),d5
	beq.s	.o
	move.w	V_EX(a5,d4.w),p_x
	move.w	V_EY(a5,d4.w),p_y
	cmp.w	#2,d5
	beq.s	.d
	cmp.w	#4,d5
	beq.s	.d
	bsr	param_object
	bsr	su_erase
	bra.s	.o
.d:	move.l	V_SCENERY(a5),p_img
	move.w	V_VIEW(a5,d4.w),p_idx
	ifd	NO_SC_FAST
	bsr	tm_erase_image
	else
	move.w	V_VIEW(a5,d4.w),d1
	bsr	scb_erase
	endc
	bra.s	.o
.f:	LEAVE

; the whole view in the background colour (0x5415, [0x7A5E] : TM entry 11)
disp_fill_view:
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	bsr	col_bg
	bra	tm_fill

; [7A46] (TM.DRV entry 5 : a DAC register) : disp_arg = address of the components (3 words of 6 bits), disp_col
; = the colour (ia.i, set by the logic) : lights of the cockpit (A868 + 6 k, colours 185-190), background of the view after an impact (9EFC,
; colour 191 : the red flash). The palette changed only if the colour does (the lights : at each step).
disp_7a46:
	move.l	disp_arg,d1
	move.w	disp_col,d2
	ifd	FLASH_PAINT		; (-DFLASH_PAINT : the flash painted in the true colour screen, the palette
	cmp.w	#191,d2			;  unchanged : fl_want while 9EFC >= 0x24 ; display.i fl_update ; with
	bne.s	.np			;  INSTR_HALF : on the 68030 only, the CT60 shows the palette's flash)
	ifd	INSTR_HALF
	tst.b	instr_half
	beq.s	.np
	endc
	cmp.w	#$24,(a5,d1.l)
	sge	fl_want
	rts
.np:
	endc
	ifd	FLASH_SHORT		; (-DFLASH_SHORT : the red flash of an impact (colour 191, 9EFC : red 0x30 down to
	cmp.w	#191,d2			;  0 by 4 a frame, a palette changed at each frame) in two steps : full red
	bne.s	.nf			;  while it is at 0x24 or more, then 0 : two changes of the palette per impact)
	lea	disp_dac+3*191,a0
	moveq	#$30,d0
	cmp.w	#$24,(a5,d1.l)
	bge.s	.fr
	moveq	#0,d0
.fr:	cmp.b	(a0),d0
	beq.s	.ff
	move.b	d0,(a0)
	move.w	#1,disp_dac_change
.ff:	rts
.nf:
	endc
	lea	disp_dac,a0
	and.w	#$ff,d2
	mulu.w	#3,d2
	add.w	d2,a0
	moveq	#3-1,d2
.c:	move.b	1(a5,d1.l),d0
	and.b	#$3f,d0
	cmp.b	(a0),d0
	beq.s	.n
	move.b	d0,(a0)
	move.w	#1,disp_dac_change
.n:	addq.l	#1,a0
	addq.l	#2,d1
	dbra	d2,.c
	rts

; 0x24c6d (W, T, D, G, A, the fire on a target ; disp_arg = screen, disp_col = mode) : radio.i F_24c6d.
disp_24c6d:
	move.l	disp_arg,d0
	move.w	disp_col,d1
	bra	F_24c6d

; 0x62af (P : pause ; disp_col 0 : Ctrl P, the wait only) : the box of 0x37b40 on the screen (frame 2E1A, inside
; 2E18, "GAME PAUSED" (DGROUP:221) centred, font 1, colours 2E17 / 2E18 ; x 159 - w / 2 to 161 + w / 2, w its
; width ; lines of 1E5C (PC words) : 40 to 60 ; context FD80, descriptor FDA0), a key awaited (0x6137 :
; hook_pause), the screen given back (0x37c59). Model : world._62af. pz_text : the text (DGROUP ; 0 : $221).
PZ_CTX		equ	$FD80
PZ_DESC		equ	$FDA0
disp_62af:
	ENTER
	tst.w	pz_text
	bne.s	.tx
	move.w	#$221,pz_text
.tx:	tst.w	disp_col
	beq	.wait
	move.w	TX_CTX(a5),-(sp)
	lea	PZ_CTX(a5),a0
	moveq	#1,d0
	move.b	$2e17(a5),d1
	move.b	$2e18(a5),d2
	bsr	F_74e5
	moveq	#0,d0			; width of the text (0xd20d ; pz_text : "GAME PAUSED", or
	move.w	pz_text,d0		;  the version : Ctrl V, 0x62cf)
	lea	(a5,d0.l),a2
	moveq	#0,d4
.wl:	move.b	(a2)+,d0
	beq.s	.we
	bsr	tx_width_chr
	add.w	d0,d4
	bra.s	.wl
.we:	lsr.w	#1,d4
	move.w	#161,d6			; x1
	add.w	d4,d6
	neg.w	d4
	add.w	#159,d4			; x0
	moveq	#0,d5			; y0, y1 : PC words at 1E5E, 1E62
	move.b	$1e5f(a5),d5
	lsl.w	#8,d5
	move.b	$1e5e(a5),d5
	moveq	#0,d7
	move.b	$1e63(a5),d7
	lsl.w	#8,d7
	move.b	$1e62(a5),d7
	move.w	#C_SCREEN,p_desc	; the screen under the box kept
	clr.w	p_dclip
	bsr	surface
	move.l	s_base,a0
	move.w	d5,d0
	mulu.w	#320,d0
	add.l	d0,a0
	add.w	d4,a0
	lea	pz_save,a1
	move.w	d7,d1
	sub.w	d5,d1
.s:	move.w	d6,d0
	sub.w	d4,d0
	move.l	a0,a2
.s1:	move.b	(a2)+,(a1)+
	dbra	d0,.s1
	lea	320(a0),a0
	dbra	d1,.s
	lea	C_SCREEN(a5),a0		; descriptor of the box
	lea	PZ_DESC(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	lea	PZ_DESC(a5),a0
	movem.w	d4-d7,4(a0)		; (x0, y0, x1, y1)
	move.w	#PZ_DESC,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e1a(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	lea	PZ_DESC(a5),a0		; the inside
	addq.w	#1,4(a0)
	addq.w	#1,6(a0)
	subq.w	#1,8(a0)
	subq.w	#1,$a(a0)
	moveq	#0,d0
	move.b	$2e18(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	lea	PZ_DESC(a5),a0
	move.w	d4,4(a0)
	move.w	d5,6(a0)
	move.w	d6,8(a0)
	move.w	d7,$a(a0)
	lea	PZ_CTX(a5),a0		; "GAME PAUSED" (0x37ab9 : "%P")
	move.w	#PZ_DESC,(a0)
	move.w	d4,2(a0)
	move.w	d5,d0
	addq.w	#6,d0
	move.w	d0,4(a0)
	move.b	#2,$10(a0)
	move.l	#SEG_DS<<16,d0
	move.w	pz_text,d0
	bsr	txt_paragraph
	bsr	.wt
	move.w	#C_SCREEN,p_desc	; the screen given back, marked
	clr.w	p_dclip
	bsr	surface
	move.l	s_base,a0
	move.w	d5,d0
	mulu.w	#320,d0
	add.l	d0,a0
	add.w	d4,a0
	lea	pz_save,a1
	move.w	d7,d1
	sub.w	d5,d1
.r:	move.w	d6,d0
	sub.w	d4,d0
	move.l	a0,a2
.r1:	move.b	(a1)+,(a2)+
	dbra	d0,.r1
	lea	320(a0),a0
	dbra	d1,.r
	move.w	d5,d0
	move.w	d7,d1
	move.w	d4,d2
	move.w	d6,d3
	bsr	mark_zone
	move.w	(sp)+,TX_CTX(a5)
	LEAVE
.wait:	bsr.s	.wt
	LEAVE
.wt:	move.l	hook_pause,d0		; 0x6137 : the screen shown, a key awaited (VOL.PRG)
	beq.s	.wf
	move.l	d0,a0
	jsr	(a0)
.wf:	rts

; 0x30325 (jump out) : the view filled with 2E17 (the original : [7A5E](A812, [2E17])).
disp_flash:
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E17(a5),d0
	move.w	d0,p_col
	bra	tm_fill

; --- view on screen, texts of the TrainSim -------------------------------------------------------------
; 0x53bb : view copied to the screen (segments of the entry [3BEC] of the table of the views).
disp_53bb:
	move.b	$3BEE(a5),d0
	cmp.b	#4,d0
	beq.s	.v4
	cmp.b	#5,d0
	beq.s	.v5
	move.w	#C_VIEW,p_desc
	move.w	#C_SCREEN,p_desc2
	clr.w	p_dclip
	move.w	$3BEC(a5),p_rect
	bra	su_copy
.v4:	move.w	#$18,C_SCREEN+6(a5)	; full screen : view copied (TM [7A5A]), at y = 24 for the 4
.v5:
	ifd	DEMO_BOX		; (the attract demo : only the view's lines DEMO_BOX to 199 - DEMO_BOX
	tst.b	at_box			;  copied, at their place on the screen ; the view's rectangle
	beq.s	.v5n			;  given back after the copy : the drawing unchanged)
	move.l	C_VIEW+4(a5),-(sp)
	move.l	C_VIEW+8(a5),-(sp)
	move.w	#DEMO_BOX,C_VIEW+6(a5)
	move.w	#199-DEMO_BOX,C_VIEW+10(a5)
	move.w	#DEMO_BOX,C_SCREEN+6(a5)
	move.w	#C_VIEW,p_desc
	move.w	#C_SCREEN,p_desc2
	clr.w	p_dclip
	bsr	tm_copy
	move.l	(sp)+,C_VIEW+8(a5)
	move.l	(sp)+,C_VIEW+4(a5)
	bra.s	.v5e
.v5n:
	endc
	move.w	#C_VIEW,p_desc
	move.w	#C_SCREEN,p_desc2
	clr.w	p_dclip
	bsr	tm_copy
.v5e:	clr.w	C_SCREEN+6(a5)		; (BE : the original's debugging texts, 0x4e82 : set by its
	rts				;  debugging keys, B6 : never on the Falcon)

; 0x6cd6 : top strip of the view filled with the background (TM 17), under the texts of the TrainSim.
disp_strip:
	ifd	SCORE_SCREEN
	rts				; (variant : score outside the view, disp_6bae)
	endc
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	move.w	#10,p_x
	move.w	#10,p_y
	move.w	$A81A(a5),p_x2
	move.w	#$11,p_y2
	bsr	col_bg
	bra	tm_rectangle

; string of the DGROUP d0.w -> a0
ch_ds:	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	rts

; sprintf "%0ld" / "%ld" of the long d0 -> disp_nb (string), a0 = disp_nb
disp_ld:
	movem.l	d1-d2/a1,-(sp)
	moveq	#1,d1
	bsr	tx_dec
	lea	disp_nb,a1
	move.l	a1,-(sp)
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	move.l	(sp)+,a0
	movem.l	(sp)+,d1-d2/a1
	rts

; 0x6bae : "Score: %s0 %XTime: %u %X1 UP" (format 0x2c7) at (10, 10) : score [9D98].
	ifd	SCORE_SCREEN
; Performance variant (like Beast) : the line is written on the screen, centred on the wall above
; the frame of the view (same font, its own strip filled once), and only the changed end of the
; score and of the time is redone at each frame (positions by the table of the widths of the font).
; Another write into the strip (sc_dirty : mark_zone, pixel_addr, su_copy) makes it
; redone entirely. No more strip or text in the view ; the context of the text is left as
; the original leaves it (the view, after "1 UP", y = 10).
SC_DX		equ	44		; offset of the line (10 - end of "1 UP" ~222 : centred on 160)
SC_TY		equ	5		; y of the text
SC_X0		equ	50		; strip : centred, in the wall (the white frame starts at y 16)
SC_X1		equ	270
SC_Y0		equ	3
SC_Y1		equ	14
disp_6bae:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	$9D98(a5),d0		; score : "%s0"
	bsr	disp_ld
	lea	sc_ns,a1
.c1:	move.b	(a0)+,(a1)+
	bne.s	.c1
	move.b	#'0',-1(a1)
	clr.b	(a1)
	moveq	#0,d0			; time : "%u"
	move.w	$9D96(a5),d0
	moveq	#0,d1
	bsr	tx_dec
	lea	sc_nt,a1
.c2:	move.b	(a0)+,(a1)+
	bne.s	.c2
	bsr	tx_ctx			; a1 = context, a2 = font
	move.l	a1,a3
	move.w	(a3),-(sp)		; (descriptor of the view, given back at the end)
	move.w	#C_SCREEN,(a3)
	st	sc_owner
	tst.b	sc_ok
	bne.s	.inc
	move.w	#SC_X0,p_x		; everything : strip, labels, numbers
	move.w	#SC_Y0,p_y
	move.w	#SC_X1,p_x2
	move.w	#SC_Y1,p_y2
	bsr	sc_rect
	lea	sc_l1(pc),a0
	moveq	#10+SC_DX,d0
	bsr	sc_text
	move.w	d0,sc_xs
	lea	sc_ns,a0
	bsr	sc_text
	lea	sc_l2(pc),a0
	move.w	#10+$82+SC_DX,d0
	bsr	sc_text
	move.w	d0,sc_xt
	lea	sc_nt,a0
	bsr	sc_text
	lea	sc_l3(pc),a0
	move.w	#10+$BE+SC_DX,d0
	bsr	sc_text
	move.w	d0,sc_xf
	st	sc_ok
	bra.s	.cp
.inc:	lea	sc_vs,a0		; changed ends
	lea	sc_ns,a4
	move.w	sc_xs,d0
	bsr	sc_field
	lea	sc_vt,a0
	lea	sc_nt,a4
	move.w	sc_xt,d0
	bsr	sc_field
.cp:	lea	sc_ns,a0
	lea	sc_vs,a1
	moveq	#32-1,d0
.c3:	move.b	(a0)+,(a1)+
	dbra	d0,.c3
	bsr	txm_clear		; (its marks : its own)
	sf	sc_owner
	move.w	(sp)+,(a3)		; context as after the original
	move.w	sc_xf,d0
	sub.w	#SC_DX,d0
	moveq	#0,d1
	move.w	(a3),d1
	cmp.w	8(a5,d1.l),d0
	ble.s	.x
	move.w	8(a5,d1.l),d0
.x:	move.w	d0,2(a3)
	move.w	#10,4(a3)
	movem.l	(sp)+,d2-d7/a2-a4
	rts

sc_l1:	dc.b	"Score: ",0
sc_l2:	dc.b	"Time: ",0
sc_l3:	dc.b	"1 UP",0
	even

; rectangle p_x - p_x2, p_y - p_y2 of the screen (inside the screen) set back to the background of the view : lines
; filled in place, a single mark
sc_rect:
	movem.l	d2-d4/a2,-(sp)
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	bsr	surface
	move.w	p_y,d4
	move.w	p_y2,d3
	sub.w	d4,d3			; lines - 1
	move.l	s_table,a2
.l:	moveq	#0,d0
	move.w	(a2,d4.w*2),d0
	add.w	p_x,d0
	move.l	s_base,a0
	add.l	d0,a0
	move.w	p_x2,d0
	sub.w	p_x,d0
	move.b	C_BG(a5),d1
	bsr	fill_bytes
	addq.w	#1,d4
	dbra	d3,.l
	movem.w	p_x,d2-d3		; (p_x, p_y consecutive)
	move.w	d3,d0			; y0
	move.w	p_y2,d1
	move.w	p_x2,d3
	bsr	mark_zone
	movem.l	(sp)+,d2-d4/a2
	rts

; string a0 written at (d0.w, SC_TY) by context a3 -> d0.w = end x. Keeps d2-d7/a2-a6.
sc_text:
	move.l	a4,-(sp)
	move.l	a0,a4
	move.w	d0,2(a3)
	move.w	#SC_TY,4(a3)
.c:	moveq	#0,d0
	move.b	(a4)+,d0
	beq.s	.f
	bsr	tx_chr
	bra.s	.c
.f:	move.w	2(a3),d0
	move.l	(sp)+,a4
	rts

; width of string a0 (font a2) -> d1.w. Keeps the other registers.
sc_width:
	move.l	a0,-(sp)
	move.l	d0,-(sp)
	moveq	#0,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	beq.s	.f
	moveq	#0,d2
	move.b	4(a2,d0.w),d2
	add.w	d2,d1
	bra.s	.c
.f:	move.l	(sp)+,d0
	move.l	(sp)+,a0
	rts

; field : old string a0, new a4, at x d0.w : from the first different character,
; background set back up to the longer of the two ends, then the new end written.
sc_field:
.k:	move.b	(a0),d1
	cmp.b	(a4),d1
	bne.s	.d
	tst.b	d1
	beq.s	.f			; (identical)
	moveq	#0,d2
	move.b	d1,d2
	moveq	#0,d1
	move.b	4(a2,d2.w),d1
	add.w	d1,d0
	addq.l	#1,a0
	addq.l	#1,a4
	bra.s	.k
.d:	move.w	d0,d6			; x of the first different one
	bsr	sc_width			; ends : old, new
	move.w	d1,d7
	move.l	a4,a0
	bsr	sc_width
	cmp.w	d1,d7
	bge.s	.m
	move.w	d1,d7
.m:	tst.w	d7
	beq.s	.f
	move.w	d6,p_x
	move.w	#SC_TY,p_y
	move.w	d6,d0
	add.w	d7,d0
	subq.w	#1,d0
	move.w	d0,p_x2
	move.w	#SC_TY+7,p_y2
	bsr	sc_rect
	move.l	a4,a0
	move.w	d6,d0
	bra	sc_text
.f:	rts

; area of the screen written (x d2 to d3, y d0 to d1) by something else : is the score strip
; touched ? (redone entirely at the next frame). Keeps the registers.
sc_dirty:
	tst.b	sc_owner
	bne.s	.f
	cmp.w	#SC_Y1,d0
	bgt.s	.f
	cmp.w	#SC_Y0,d1
	blt.s	.f
	cmp.w	#SC_X1,d2
	bgt.s	.f
	cmp.w	#SC_X0,d3
	blt.s	.f
	sf	sc_ok
.f:	rts
	else
disp_6bae:
	move.l	$9D98(a5),d0
	bsr	disp_ld
	lea	txt_args,a1
	move.l	#10,(a1)+
	move.l	#10,(a1)+
	move.l	a0,d0
	bset	#31,d0			; (68030 address)
	move.l	d0,(a1)+
	move.l	#10+$82,(a1)+
	moveq	#0,d0
	move.w	$9D96(a5),d0
	move.l	d0,(a1)+
	move.l	#10+$BE,(a1)+
	move.w	#$2C7,d0
	bsr	ch_ds
	bra	txt_printf
	endc

; 0xd820 (TrainSim) : context of the texts of the view
disp_d820:
	move.w	#$9EE6,TX_CTX(a5)
	rts

; 0x109b2 of the pause (0x6c3e) : "Wave n complete. Bonus Points: %s0" (or "Mission n"), centred.
disp_pause:
	move.l	$9D9C(a5),d0
	bsr	disp_ld
	move.l	a0,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.w	$A816(a5),2(a1)		; (0xd83e : x, y)
	move.w	$A81C(a5),d0
	add.w	$A818(a5),d0
	ext.l	d0
	divs	#2,d0
	subq.w	#5,d0
	move.w	d0,4(a1)
	lea	txt_args,a1
	moveq	#0,d0
	cmp.w	#-1,$660B(a5)
	beq.s	.m
	move.w	$307B(a5),d0
	addq.w	#1,d0
	move.l	d0,(a1)+
	move.l	(sp)+,d0
	bset	#31,d0
	move.l	d0,(a1)+
	move.w	#$2ED,d0
	bra.s	.p
.m:	move.w	$3079(a5),d0
	addq.w	#1,d0
	move.l	d0,(a1)+
	move.l	(sp)+,d0
	bset	#31,d0
	move.l	d0,(a1)+
	move.w	#$314,d0
.p:	bsr	ch_ds
	bra	txt_buffer

; 0x83f6 : sounds cut (handles reset)
disp_83f6:
	clr.l	$9152(a5)
	clr.l	$8D98(a5)
	rts

; --- launch of a campaign mission : tube (0x3c000) -------------------------------------------------
; tube at distance tube_n (more than 10 : mission.i) : three pieces of image [9D58] (left,
; centre, right) in the view, at the scale 0x1a00 / n, around the centre of the view
disp_3c000:
	ENTER
	move.w	tube_n,d7
	cmp.w	#$A,d7
	ble	.f
	move.l	#$1A00,d6
	divs	d7,d6			; scale
	move.w	$3BE0(a5),d4
	asr.w	#1,d4			; x
	move.w	$3BE2(a5),d5
	asr.w	#1,d5			; y
	move.w	d4,d0
	moveq	#1,d1
	bsr	.p
	bsr	su_box
	tst.w	d0
	beq.s	.nm
	move.w	scl_raw,d2		; x0
	move.w	scl_raw+4,d3		; x1
	move.w	d3,-(sp)
	move.w	d2,d0
	subq.w	#1,d0
	moveq	#0,d1
	bsr	.p
	bsr	su_draw
	move.w	d4,d0
	moveq	#1,d1
	bsr	.p
	bsr	su_draw
	move.w	(sp)+,d0
	moveq	#2,d1
	bsr	.p
	bsr	su_draw
.f:	LEAVE
.p:	move.w	#C_VIEW,p_desc		; d0 = x, d1 = piece
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d5,p_y
	move.l	$9D58(a5),p_img
	move.w	d1,p_idx
	clr.w	p_angle
	move.w	d6,p_scl
	clr.w	p_flags
	rts
.nm:	LEAVE				; (outside the view : the original's rectangle not written ; never :
					;  the tube is around the centre)

disp_5363:				; 0x5363 : buffer of the view freed (0xe101)
	clr.w	C_VIEW(a5)
	rts

; --- "Get Ready" (0x3e516) ---------------------------------------------------------------------------
; box of letter d0.w at scale d1.w (at (0, 0) in the view) -> d0.w = x1
letter_x1:
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	clr.w	p_x
	clr.w	p_y
	move.l	$9D60(a5),p_img
	move.w	d0,p_idx
	clr.w	p_angle
	move.w	d1,p_scl
	clr.w	p_flags
	bsr	su_box
	tst.w	d0
	beq.s	.nm
	move.w	scl_raw+4,d0
	rts
.nm:	moveq	#0,d0			; (outside the view : the original's rectangle not written ; here 0 ;
	rts				;  never with the game's letters)

; advance after a letter : d0.w = x1 of its box, d1.w = e -> d0.w = x1 + 1 + (2 e >> 8)
letter_step:
	addq.w	#1,d0
	move.w	d1,d2
	add.w	d2,d2
	asr.w	#8,d2
	add.w	d2,d0
	rts

; 0x3e516 : "Get Ready" (string 0x2514) centred at ([3BE4], [3BE6]) at the scale 0xc800 / size
disp_get_ready:
	move.w	#$2514,d0
	move.w	launch_size,d1
; 0x3e516 : d0.w = text (DGROUP), d1.w = size : the text centred at ([3BE4], [3BE6]), at the scale
; 0xc800 / size (letters [9D60])
disp_scaled_text:
	ENTER
	moveq	#0,d2
	move.w	d0,d2
	lea	(a5,d2.l),a2		; string
	move.l	#$c800,d0
	ext.l	d1
	divs.l	d1,d0
	move.w	d0,d7			; e
	moveq	#0,d6			; width (0x3e490)
	move.l	a2,a3
.l1:	move.b	(a3)+,d0
	beq.s	.l2
	cmp.b	#10,d0
	beq.s	.l2
	cmp.b	#$41,d0
	blo.s	.e1
	cmp.b	#$7A,d0
	bhi.s	.e1
	and.w	#$ff,d0
	sub.w	#$41,d0
	move.w	d7,d1
	bsr	letter_x1
	move.w	d7,d1
	bsr	letter_step
	add.w	d0,d6
	bra.s	.l1
.e1:	cmp.b	#' ',d0
	bne.s	.l1
	move.w	d7,d0
	muls	#6,d0
	asr.w	#8,d0
	add.w	d0,d6
	bra.s	.l1
.l2:	move.w	V_CX(a5),d4		; si = x - width / 2
	ext.l	d6
	divs	#2,d6
	sub.w	d6,d4
	move.w	V_CY(a5),d5		; yy = y - (e << 4 >> 9)
	move.w	d7,d0
	lsl.w	#4,d0
	asr.w	#8,d0
	asr.w	#1,d0
	sub.w	d0,d5
.d:	move.b	(a2)+,d0
	beq	.f
	cmp.b	#10,d0
	beq.s	.f
	cmp.b	#$41,d0
	blo.s	.e2
	cmp.b	#$7A,d0
	bhi.s	.e2
	and.w	#$ff,d0
	sub.w	#$41,d0
	move.w	d0,d6
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	move.w	d4,p_x
	move.w	d5,p_y
	move.l	$9D60(a5),p_img
	move.w	d6,p_idx
	clr.w	p_angle
	move.w	d7,p_scl
	clr.w	p_flags
	bsr	su_draw
	move.w	d6,d0
	move.w	d7,d1
	bsr	letter_x1
	move.w	d7,d1
	bsr	letter_step
	add.w	d0,d4
	bra.s	.d
.e2:	cmp.b	#' ',d0
	bne.s	.d
	move.w	d7,d0
	muls	#6,d0
	asr.w	#8,d0
	add.w	d0,d4
	bra	.d
.f:	LEAVE

; --- sight, marks of the target, locking ----------------------------------------------------------
; 0x8465 : a sound if [654] (hook of the sound : d0 = 0 ; return value ignored)
disp_sound:
	tst.w	$654(a5)
	beq.s	.f
	movem.l	d1-d3/a0-a1,-(sp)
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	bsr	call_sound
	movem.l	(sp)+,d1-d3/a0-a1
.f:	rts

; --- messages of the cockpit screens (records 8D20 : left, 8D2F : right) ---------------------------
; Record : +0 text context, +2 x, +4 y, +6 colour, +8 colour shown (words), +A blinks
; left (byte, FF : endless), +B text (offset, segment : 0 none).

; 0x219d1 : a0 = record : message redrawn ; blinks (background colour 2E16 a third of the time :
; clock 84B4 in ticks of 60 Hz, periods of 40) ; at each return to the colour, one blink
; less (at 0 : background colour). -> d0 = 1 if drawn in the background colour (nothing outside the view of the
; cockpit : 1)
msg_219d1:
	ENTER
	move.l	a0,a2
	moveq	#1,d7
	tst.w	$6624(a5)
	bne	.f
	move.w	8(a2),d5		; previous colour
	moveq	#0,d6
	move.b	$2E16(a5),d6		; background
	move.l	$84B4(a5),d0
	divu.l	#40,d0
	divul.l	#3,d2:d0		; (d2 : remainder)
	move.w	d6,d0
	tst.l	d2
	beq.s	.a
	move.w	6(a2),d0
.a:	move.w	d0,8(a2)
	cmp.b	#$FF,$a(a2)
	beq.s	.d
	cmp.w	8(a2),d6
	bne.s	.e
	cmp.w	6(a2),d5
	bne.s	.e
	move.b	$a(a2),d0
	ext.w	d0
	subq.w	#1,d0
	bpl.s	.p
	moveq	#0,d0
.p:	move.b	d0,$a(a2)
.e:	tst.b	$a(a2)
	bne.s	.d
	move.w	d6,8(a2)
.d:	cmp.w	8(a2),d6
	seq	d7
	and.w	#1,d7
	moveq	#0,d1
	move.w	(a2),d1
	lea	(a5,d1.l),a3		; context : colour 1 taken for the time of the drawing
	move.b	$a(a3),d5
	move.b	9(a2),$a(a3)
	move.w	$b(a2),d0
	move.w	2(a2),d2
	move.w	4(a2),d3
	moveq	#2,d4
	bsr	txt_7597
	move.b	d5,$a(a3)
.f:	move.l	d7,d0
	LEAVE

; 0x21aa4 : a0 = record : message removed (drawn in the background colour)
disp_21aa4:
	clr.b	$a(a0)
	tst.l	$b(a0)
	beq.s	.z
	move.l	a0,-(sp)
	bsr	msg_219d1
	move.l	(sp)+,a0
.z:	clr.l	$b(a0)
	rts

; 0x21b55 : a0 = record : message redrawn at each frame ; removed when it has finished blinking
msg_21b55:
	tst.l	$b(a0)
	beq.s	.f
	move.l	a0,-(sp)
	bsr	msg_219d1
	move.l	(sp)+,a0
	tst.b	$a(a0)
	bne.s	.f
	tst.w	d0
	beq.s	.f
	bsr	disp_21aa4
.f:	rts

; 0x21bac : message of the right screen (8D2F) d0.w:d1.w (offset, segment), colour d2.w, d3.w
; blinks, if it is not there already ; 0x21b81 / 0x21b11 : at the bottom of the screen (y = [9F54] - 6),
; the old one removed
msg_21bac:
	cmp.w	$8D3C(a5),d1
	bne.s	msg_21b81
	cmp.w	$8D3A(a5),d0
	bne.s	msg_21b81
	rts
msg_21b81:
	movem.l	d0-d3,-(sp)
	lea	$8D2F(a5),a0
	tst.l	$b(a0)
	beq.s	.a
	bsr	disp_21aa4
.a:	movem.l	(sp)+,d0-d3
	lea	$8D2F(a5),a0
	move.w	#$9F24,(a0)
	move.w	$9F4E(a5),2(a0)
	move.w	$9F54(a5),4(a0)
	subq.w	#6,4(a0)
	move.w	d2,6(a0)
	move.w	d2,8(a0)
	move.w	d0,$b(a0)
	move.w	d1,$d(a0)
	move.b	d3,$a(a0)
	rts

; 0x2232d : a0 = text, d2.w = colour, d3.w = blinks : message of the left screen (8D20) : the text copied to 8CF7,
; at the bottom of the screen (y = [9F40] - 6) ; nothing in a view without the cockpit (3077) or with the screen
; damaged (mode 0). Keeps d2-d7/a2-a6.
disp_2232d:
	tst.w	$3077(a5)
	bne.s	.f
	move.l	a0,-(sp)
	moveq	#0,d0
	bsr	F_22029
	move.l	(sp)+,a1
	tst.w	d0
	beq.s	.f
	lea	$8D20(a5),a0
	tst.l	$b(a0)
	beq.s	.a
	movem.l	d2-d3/a1,-(sp)
	bsr	disp_21aa4		; (the old message removed : drawn in the background colour)
	movem.l	(sp)+,d2-d3/a1
.a:	lea	$8CF7(a5),a0
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	lea	$8D20(a5),a0
	move.w	#$9F02,(a0)
	move.w	$9F3A(a5),2(a0)
	move.w	$9F40(a5),4(a0)
	subq.w	#6,4(a0)
	move.w	d2,6(a0)
	move.w	d2,8(a0)
	move.w	#$8CF7,$b(a0)
	move.w	#SEG_DS,$d(a0)
	move.b	d3,$a(a0)
.f:	rts

; 0x23385 : end of the locking
disp_23385:
	cmp.w	#-1,$6638(a5)
	ble.s	.a
	move.w	#1,$6636(a5)
.a:	lea	$8D2F(a5),a0		; (0x21be4 -> 0x21aca)
	cmp.w	#SEG_DS,$d(a0)
	bne.s	.b
	move.w	$b(a0),d0
	cmp.w	$77D(a5),d0
	bne.s	.b
	bsr	disp_21aa4
.b:	move.w	#-1,$6638(a5)
	rts

; 0x2334c / 0x2336a : d0.w = n -> d0 = 1 if the locking starts
disp_2336a:
	cmp.w	#-1,$6638(a5)
	bne.s	.n
	move.w	d0,$6638(a5)
	clr.w	$6636(a5)
	move.w	#$167,d0
	bsr	m_random
	move.w	d0,$663A(a5)
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; 0x233a8 -> d0
disp_233a8:
	moveq	#5,d0
	bsr	F_222c0
	tst.w	d0
	beq.s	.f
	bsr	disp_23385
	moveq	#$1E,d0
	bsr	m_random
	add.w	#10,d0
	neg.w	d0
	move.w	d0,$6638(a5)
	SFX	#$54e,#0,#$7f,#$40,#2,#-1
	moveq	#1,d0
.f:	rts

; 0x233f9 : d0.w = distance (x of the target) -> d0
disp_233f9:
	move.l	d4,-(sp)
	add.w	d0,d0			; (the sounds' pan : 2 x / 5)
	ext.l	d0
	divs.w	#5,d0
	move.w	d0,d4
	tst.w	$6638(a5)
	ble	.z
	moveq	#5,d0
	bsr	F_222c0
	tst.w	d0
	bne.s	.u
	subq.w	#1,$6638(a5)
	seq	d0
	and.w	#1,d0
	move.w	d0,$663F(a5)
	beq.s	.so
	bsr	disp_233a8
	tst.w	d0
	bne.s	.u
	SFX	#$5c6,#0,#$7f,d4,#2,#-1
	move.w	$77D(a5),d0		; (0x21bac : message 77D)
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E1A(a5),d2
	moveq	#2,d3
	bsr	msg_21bac
	bra.s	.u
.so:	SFX	#$5be,#0,#$7f,d4,#2,#-1
.u:	moveq	#1,d0
	bra.s	.f
.z:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; 0x234a7 : locking of a missile on target d0.b (-1 : none)
disp_234a7:
	ENTER
	cmp.b	#-1,d0
	beq	.over
	ext.w	d0
	move.w	d0,d4			; o
	add.w	d4,d4			; 2 o
	move.w	C_TEAM(a5,d4.w),d0
	cmp.w	C_TEAM(a5),d0
	beq	.over
	cmp.b	#4,$D251(a5)
	bhs	.over
	move.w	V_X(a5,d4.w),d5		; si
	cmp.w	#-$7fff,d5
	beq	.r
	move.w	V_Y(a5,d4.w),d6		; di
	cmp.w	#-1,$6638(a5)
	bge.s	.a
	addq.w	#1,$6638(a5)
	bra	.r
.a:	move.w	d5,d0
	muls	d5,d0
	move.w	d6,d1
	muls	d6,d1
	add.w	d1,d0
	cmp.w	#$E10,d0
	bgt.s	.over
	move.w	$6632(a5),d0
	muls	#5,d0
	move.w	$C473(a5,d0.l),d0
	cmp.w	#$1D,d0
	bne.s	.b
	moveq	#0,d0
	move.w	d4,d1
	asr.w	#1,d1
	bsr	F_27ead
	cmp.w	#-$41,G_COS_J(a5)
	bgt.s	.over
	moveq	#$12,d0
	bra.s	.c
.b:	cmp.w	#$1F,d0
	bne.s	.over
	moveq	#$20,d0
.c:	bsr	disp_2336a
	tst.w	d0
	bne.s	.r
	move.w	d5,d0
	bsr	disp_233f9
	bra.s	.r
.over:	bsr	disp_23385
.r:	LEAVE

; cos / sin of the original (0x8b45 / 0x8ae9) : d0.w = angle -> d0.w ; outside 0..359 (after + 360
; once) : PC word read outside the table, like the original (pc_word).
disp_cos:
	tst.w	d0
	bpl.s	.a
	add.w	#$168,d0
.a:	cmp.w	#$5A,d0
	blo.s	.t
	cmp.w	#$B4,d0
	bhs.s	.b
	sub.w	#$5A,d0
	neg.w	d0
	add.w	#$5A,d0
	bsr.s	.t
	neg.w	d0
	rts
.b:	cmp.w	#$10E,d0
	bhs.s	.c
	sub.w	#$B4,d0
	bsr.s	.t
	neg.w	d0
	rts
.c:	sub.w	#$10E,d0
	neg.w	d0
	add.w	#$5A,d0
.t:	add.w	d0,d0
	add.w	#$3C92,d0
	bra	pc_word
disp_sin:
	tst.w	d0
	bpl.s	.a
	add.w	#$168,d0
.a:	cmp.w	#$5A,d0
	bhs.s	.b
	neg.w	d0
	add.w	#$5A,d0
	bra.s	.t
.b:	cmp.w	#$B4,d0
	bhs.s	.c
	sub.w	#$5A,d0
	bra.s	.t
.c:	cmp.w	#$10E,d0
	bhs.s	.d
	sub.w	#$B4,d0
	neg.w	d0
	add.w	#$5A,d0
	bsr.s	.t
	neg.w	d0
	rts
.d:	sub.w	#$10E,d0
	bsr.s	.t
	neg.w	d0
	rts
.t:	add.w	d0,d0
	add.w	#$3C92,d0
	bra	pc_word

; 0x23753 : marks around object o. Arguments : am_col, am_obj (byte), am_frame,
; am_lock, am_margin, am_rect (DGROUP : 4 words, x0 = $8001 : no mark).
disp_23753:
	ENTER
	move.b	am_obj+1,d0
	ext.w	d0
	move.w	d0,d4
	add.w	d4,d4			; 2 o (signed)
	moveq	#0,d0
	move.w	am_rect,d0
	lea	(a5,d0.l),a2		; rect
	moveq	#0,d1
	move.b	C_BG(a5),d1
	cmp.w	am_col,d1
	bne.s	.vis
	cmp.w	#-$7fff,(a2)		; clearing : previous marks
	beq	.non
	movem.w	(a2),d0-d3
	movem.w	d0-d3,am_loc
	bra	.ok
.vis:	cmp.b	#-1,am_obj+1
	beq	.non
	move.w	V_X(a5,d4.w),d0
	cmp.w	#-$7fff,d0
	beq	.non
	add.w	V_CX(a5),d0
	move.w	d0,am_px
	move.w	d0,p_x
	move.w	V_Y(a5,d4.w),d0
	add.w	V_CY(a5),d0
	move.w	d0,am_py
	move.w	d0,p_y
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	move.w	d4,d0
	add.w	d0,d0
	move.l	V_IMG(a5,d0.w),p_img
	move.w	V_VIEW(a5,d4.w),p_idx
	move.w	V_ANGLE(a5,d4.w),p_angle
	move.w	V_SCL(a5,d4.w),p_scl
	move.w	V_FLAGS(a5,d4.w),p_flags
	bsr	su_box
	tst.w	d0
	beq	.non
	movem.w	scl_raw,d0-d3
	move.w	am_margin,d5
	sub.w	d5,d0
	sub.w	d5,d1
	add.w	d5,d2
	add.w	d5,d3
	movem.w	d0-d3,am_loc
.ok:	moveq	#0,d0			; enemy of colour 2E1A in the player's team : 2E18
	move.b	$2E1A(a5),d0
	cmp.w	am_col,d0
	bne.s	.c
	move.w	C_TEAM(a5,d4.w),d0
	cmp.w	C_TEAM(a5),d0
	bne.s	.c
	moveq	#0,d0
	move.b	$2E18(a5),d0
	move.w	d0,am_col
.c:	move.w	am_col,p_col
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	tst.w	am_frame
	beq.s	.coins
	movem.w	am_loc,d0-d3
	movem.w	d0-d1,p_x
	movem.w	d2-d3,p_x2
	bsr	tm_frame
	bra	.lock
.coins:	movem.w	am_loc,d4-d7		; x0, y0, x1, y1
	move.w	d6,d0			; d = (x1 - x0) / 6 + 1
	sub.w	d4,d0
	ext.l	d0
	divs	#6,d0
	addq.w	#1,d0
	move.w	d0,d3
	move.w	d4,d0			; (x0, y0)-(x0 + d, y0)
	move.w	d5,d1
	move.w	d4,d2
	add.w	d3,d2
	move.w	d5,a3
	bsr	am_line
	move.w	d4,d0			; (x0, y1)-(x0 + d, y1)
	move.w	d7,d1
	move.w	d4,d2
	add.w	d3,d2
	move.w	d7,a3
	bsr	am_line
	move.w	d6,d0			; (x1, y0)-(x1 - d, y0)
	move.w	d5,d1
	move.w	d6,d2
	sub.w	d3,d2
	move.w	d5,a3
	bsr	am_line
	move.w	d6,d0			; (x1, y1)-(x1 - d, y1)
	move.w	d7,d1
	move.w	d6,d2
	sub.w	d3,d2
	move.w	d7,a3
	bsr	am_line
	move.w	d7,d0			; d = (y1 - y0) / 6 + 1
	sub.w	d5,d0
	ext.l	d0
	divs	#6,d0
	addq.w	#1,d0
	move.w	d0,d3
	move.w	d4,d0			; (x0, y0)-(x0, y0 + d)
	move.w	d5,d1
	move.w	d4,d2
	move.w	d5,a3
	add.w	d3,a3
	bsr	am_line
	move.w	d4,d0			; (x0, y1)-(x0, y1 - d)
	move.w	d7,d1
	move.w	d4,d2
	move.w	d7,a3
	sub.w	d3,a3
	bsr	am_line
	move.w	d6,d0			; (x1, y0)-(x1, y0 + d)
	move.w	d5,d1
	move.w	d6,d2
	move.w	d5,a3
	add.w	d3,a3
	bsr	am_line
	move.w	d6,d0			; (x1, y1)-(x1, y1 - d)
	move.w	d7,d1
	move.w	d6,d2
	move.w	d7,a3
	sub.w	d3,a3
	bsr	am_line
.lock:
	tst.w	am_lock
	beq	.r
	moveq	#0,d0
	move.b	C_BG(a5),d0
	cmp.w	am_col,d0
	bne.s	.vv
	cmp.w	#-$7fff,$794(a5)
	beq	.r
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	move.w	$794(a5),p_x
	move.w	$8D9C(a5),p_y
	move.l	$A84C(a5),p_img
	move.w	#1,p_idx
	move.w	d0,p_col
	bsr	tm_erase_image
	move.w	#-$7fff,$794(a5)
	bra	.r
.vv:	cmp.w	#-1,$6638(a5)
	ble	.r
	move.w	$BF42(a5),d0
	add.w	$D1AC(a5),d0
	add.w	d0,$663A(a5)
	move.w	$6638(a5),d5
	add.w	d5,d5			; r = 2 [6638]
	move.w	$663A(a5),d0
	bsr	disp_cos
	muls	d5,d0
	asr.l	#8,d0
	add.w	am_px,d0
	move.w	d0,p_x
	move.w	$663A(a5),d0
	bsr	disp_sin
	muls	d5,d0
	asr.l	#8,d0
	add.w	am_py,d0
	move.w	d0,p_y
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	move.l	$A84C(a5),p_img
	move.w	#1,p_idx
	bsr	tm_image
	move.w	p_x,$794(a5)
	move.w	p_y,$8D9C(a5)
.r:	moveq	#0,d0
	move.b	C_BG(a5),d0
	cmp.w	am_col,d0
	beq.s	.efface
	movem.w	am_loc,d0-d3
	movem.w	d0-d3,(a2)
	LEAVE
.non:
.efface:
	move.w	#-$7fff,(a2)
	LEAVE

; segment (d0, d1) - (d2, a3.w) of the view in colour p_col
am_line:
	move.w	d0,p_x
	move.w	d1,p_y
	move.w	d2,p_x2
	move.w	a3,p_y2
	bra	tm_line

; d0.w = colour, d1.b = object, d2 = frame, d3 = lock, a0.w = margin, a1.w = rect : 0x23753
am_call:
	move.w	d0,am_col
	move.b	d1,am_obj+1
	move.w	d2,am_frame
	move.w	d3,am_lock
	move.w	a0,am_margin
	move.w	a1,am_rect
	bra	disp_23753

; 0x23c9e : in the view, after the objects
disp_23c9e:
	move.b	$C284(a5),d0
	bsr	disp_234a7
	tst.w	$8D96(a5)
	ble.s	.a
	cmp.w	#-1,$B04(a5)
	beq.s	.a
	move.b	$B05(a5),$8CF6(a5)	; (low byte of the word B04)
	moveq	#0,d0
	move.b	$2E19(a5),d0
	move.b	$8CF6(a5),d1
	moveq	#0,d2
	moveq	#0,d3
	move.w	#2,a0
	move.w	#$79E,a1
	bsr	am_call
.a:	tst.w	$6638(a5)
	bne.s	.m
	move.w	$C752(a5),d0
	btst	#0,d0
	bne.s	.b
	eor.b	#1,$77F(a5)
.b:	cmp.b	#1,$77F(a5)
	bne.s	.v
.m:	moveq	#0,d0
	move.b	$2E1A(a5),d0
	move.b	$C284(a5),d1
	move.w	$6641(a5),d2
	moveq	#1,d3
	move.w	#1,a0
	move.w	#$796,a1
	bsr	am_call
.v:	move.w	#C_VIEW,p_desc		; sight
	clr.w	p_dclip
	move.w	V_CX(a5),p_x
	move.w	V_CY(a5),p_y
	move.l	$A84C(a5),p_img
	clr.w	p_idx
	bsr	tm_image
	clr.w	$6634(a5)
	move.l	$70A(a5),d0
	beq.s	.c
	move.w	$8CB0(a5),d1
	bsr	radio_235b0
.c:	cmp.w	#1,$C6(a5)
	bne.s	.f
	bsr	cursor_params
	clr.w	p_rest
	bsr	tm_save
	bsr	tm_image
.f:	rts

; mouse cursor : descriptor [8501], position 84EE, image [84F7] / [84FB], buffer [84FD]
cursor_params:
	move.w	$8501(a5),p_desc
	clr.w	p_dclip
	move.w	$84EE(a5),p_x
	move.w	$84F0(a5),p_y
	move.l	$84F7(a5),p_img
	move.w	$84FB(a5),p_idx
	move.l	$84FD(a5),p_buf
	rts

; cursor of the messages (cockpit screens) : screen, position 8D3E, image [763] / [767], buffer [75F]
cursor_msg_params:
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$8D3E(a5),p_x
	move.w	$8D40(a5),p_y
	move.l	$763(a5),p_img
	move.w	$767(a5),p_idx
	move.l	$75F(a5),p_buf
	rts

; 0x23de7 : after the copy of the view
disp_23de7:
	cmp.w	#1,$C6(a5)
	bne.s	.a
	bsr	cursor_params
	move.w	#1,p_rest
	bsr	tm_save
	clr.w	p_rest
.a:	cmp.b	#-1,$8CF6(a5)
	beq.s	.b
	moveq	#0,d0
	move.b	C_BG(a5),d0
	move.b	$8CF6(a5),d1
	moveq	#0,d2
	moveq	#0,d3
	move.w	#2,a0
	move.w	#$79E,a1
	bsr	am_call
	st	$8CF6(a5)
.b:	moveq	#0,d0
	move.b	C_BG(a5),d0
	move.b	$C284(a5),d1
	move.w	$6641(a5),d2
	moveq	#1,d3
	move.w	#1,a0
	move.w	#$796,a1
	bsr	am_call
	move.l	$70E(a5),d0
	cmp.l	$70A(a5),d0
	beq.s	.c
	tst.l	d0
	beq.s	.c
	moveq	#0,d0
	bsr	radio_2372e
.c:	cmp.w	#8,$767(a5)
	bge.s	.f
	tst.l	$75F(a5)
	beq.s	.f
	bsr	cursor_msg_params
	clr.w	p_rest
	bsr	tm_save
	bsr	tm_image
	st	$712(a5)
.f:	rts

; 0x23dcc / 0x246e6 : background under the cursor of the messages given back
disp_23dcc:
	cmp.w	#8,$767(a5)
	bge.s	.f
	tst.l	$75F(a5)
	beq.s	.f
	tst.l	$763(a5)
	beq.s	.f
	bsr	cursor_msg_params
	move.w	#1,p_rest
	bsr	tm_save
	clr.w	p_rest
.f:	rts

; 0x221e2 : duration of the target of the communications
disp_221e2:
	tst.w	$8D96(a5)
	ble.s	.f
	subq.w	#1,$8D96(a5)
	bgt.s	.f
	bra	radio_26004
.f:	rts

; --- radio messages (0x26230) : text at the top of the view, target of the communications (B04) -------
; Local variables of the original (on its stack) at the top of the DGROUP, like the model (cockpit.py) :
LOCALS		equ	$FC00		; 0x235b0 : context ($11), frame ($10), cut text ($52), copy
LOCALS_RADIO	equ	LOCALS+$D0	; 0x26230 : "name: text" ($5A)
DIGITS	equ	$9772		; text of the message after the $

; 0x235b0 : d0.l = message (far pointer), d1.w = colour (2E25 : clears) : at the top of the view
; (frame [780 + 4 k], k = cockpit BFF4 ; 0x13F - 2 x wide, 0x3C high), cut into lines of
; (width / 6) characters (new line after the last space : place computed like
; the original, ahead of the copied text) ; 70E = 70A
radio_235b0:
	ENTER
	move.w	d1,d7
	bsr	far_addr
	lea	LOCALS+$74(a5),a1
.c0:	move.b	(a0)+,(a1)+
	bne.s	.c0
	clr.b	LOCALS+$22(a5)
	moveq	#0,d0
	move.w	$9EE6(a5),d0		; frame of context 9EE6 (16 bytes), then the context (17)
	lea	(a5,d0.l),a0
	lea	LOCALS+$12(a5),a1
	moveq	#16-1,d0
.c1:	move.b	(a0)+,(a1)+
	dbra	d0,.c1
	lea	$9EE6(a5),a0
	lea	LOCALS(a5),a1
	moveq	#17-1,d0
.c2:	move.b	(a0)+,(a1)+
	dbra	d0,.c2
	move.w	#LOCALS+$12,LOCALS(a5)
	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$780(a5,d0.w),d2	; x
	move.w	$782(a5,d0.w),d3	; y
	lea	LOCALS+$12(a5),a0	; (0x2357e)
	move.w	d2,4(a0)
	move.w	d3,6(a0)
	move.w	#$13F,d0
	sub.w	d2,d0
	move.w	d0,8(a0)
	move.w	d3,d0
	add.w	#$3C,d0
	move.w	d0,$a(a0)
	move.b	d7,LOCALS+$a(a5)
	st	LOCALS+$b(a5)
	move.w	8(a0),d6
	sub.w	4(a0),d6
	ext.l	d6
	divs	#6,d6			; characters per line
	lea	LOCALS+$74(a5),a0
	lea	LOCALS+$22(a5),a1
	moveq	#0,d4			; i
	moveq	#-1,d5			; last space
.l:	move.b	(a0),d0
	beq.s	.e
	move.b	d0,(a1)
	cmp.b	#$20,d0
	bne.s	.x
	move.w	d4,d5
.x:	move.w	d4,d0
	addq.w	#1,d0
	ext.l	d0
	divs	d6,d0
	swap	d0
	tst.w	d0
	bne.s	.y
	cmp.w	#-1,d5
	bne.s	.z
	addq.l	#1,a1
	move.b	#$a,(a1)
	bra.s	.y
.z:	move.w	d4,d0
	sub.w	d5,d0
	move.b	#$a,(a1,d0.w)
.y:	addq.l	#1,a0
	addq.l	#1,a1
	addq.w	#1,d4
	bra.s	.l
.e:	clr.b	(a1)
	move.w	#LOCALS+$22,d0
	move.w	#LOCALS,d1
	moveq	#2,d4
	bsr	txt_7597
	move.l	$70A(a5),$70E(a5)
	LEAVE

; 0x26004 : end of the radio message : duration 8D96 at 0 (0x221b9), the screen of the face given back (mode 6 :
; 0x25fb7), 70A = 0
radio_26004:
	clr.w	$8D96(a5)
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#6,d0
	bne.s	.a
	bsr	face_25fb7
.a:	clr.l	$70A(a5)
	rts

; --- the faces of the radio messages (model : cockpit.py F_258f4...) --------------------------------------
; The original : with EMS (AE0 : here ems_on, 68040 / 68060) and the video images not suppressed (ADF = 0, key V).
; WINGMEN.VGA (file 0xB) : block 0 / 9 the background of the Confederation / of the Kilrathi (808 / 810), 0xB the
; noise of a dying speaker (80C), the faces at 8E90 + 4 speaker. Right screen in mode 6 (pushed), the face
; animated by 0x2486d.

; 0x258f4 : d0.w = speaker s : its face at 8E90 + 4 s (WINGMEN.VGA block s + 1 for 0-7 ; 0xA for 8-11 and 13 ;
; else none ; SM2 (SM2.EXE 0x2547e) : speakers 2 and 5 are Jazz and Doomsday : WINGMEN1.VGA blocks 1 and 0, here
; blocks 0xD and 0xC of WINGMEN.VGA)
face_258f4:
	cmp.w	#2,campaign_num
	bne.s	.wc
	moveq	#$D,d1
	cmp.w	#2,d0
	beq.s	.l
	moveq	#$C,d1
	cmp.w	#5,d0
	beq.s	.l
.wc:	move.w	d0,d1
	cmp.w	#7,d0
	bhi.s	.k
	addq.w	#1,d1
	bra.s	.l
.k:	moveq	#$A,d1
	cmp.w	#13,d0
	beq.s	.l
	cmp.w	#8,d0
	blt.s	.f
	cmp.w	#12,d0
	bge.s	.f
.l:	add.w	d0,d0
	add.w	d0,d0
	lea	$8E90(a5,d0.w),a0
	handle	#$B,d1,d0
	move.l	d0,(a0)
.f:	rts

; 0x26058 : d0.w = team : the images of the face's screen loaded if missing (team 0 : block 0 at 808 ; 1 :
; block 9 at 810 ; block 0xB at 80C) -> d0 = 1 if all are there
face_26058:
	moveq	#1,d1			; (all there)
	tst.w	d0
	bne.s	.a
	tst.l	$808(a5)
	bne.s	.a0
	handle	#$B,#0,d2
	move.l	d2,$808(a5)
.a0:	tst.l	$808(a5)
	sne	d1
	bra.s	.c
.a:	cmp.w	#1,d0
	bne.s	.c
	tst.l	$810(a5)
	bne.s	.a1
	handle	#$B,#9,d2
	move.l	d2,$810(a5)
.a1:	tst.l	$810(a5)
	sne	d1
.c:	tst.l	$80C(a5)
	bne.s	.c1
	handle	#$B,#$B,d2
	move.l	d2,$80C(a5)
.c1:	moveq	#0,d0
	tst.b	d1
	beq.s	.f
	tst.l	$80C(a5)
	sne	d0
	neg.b	d0
.f:	rts

; d0.w = speaker (B08, -1 : 8E8C, the values of the radio's menu, like the original) -> a0 = its face's long
face_addr:
	add.w	d0,d0
	add.w	d0,d0
	lea	$8E90(a5,d0.w),a0
	rts

; 0x25fb7 : the screen of the face given back : the noise (0x23f12, cleared again) if the face is loaded, the
; images freed (0x25f61 : 0x70c4, B06, B04, B08 = -1), mode 6 popped
face_25fb7:
	ENTER
	move.w	$B08(a5),d0
	bsr	face_addr
	tst.l	(a0)
	beq.s	.a
	moveq	#1,d0
	moveq	#1,d1
	moveq	#$C,d2
	moveq	#$17,d3
	bsr	scr_23f12_c
.a:	move.w	$B08(a5),d0		; (0x25f61)
	bsr	face_addr
	clr.l	(a0)
	clr.l	$808(a5)
	clr.l	$810(a5)
	clr.l	$80C(a5)
	moveq	#-1,d0
	move.w	d0,$B06(a5)
	move.w	d0,$B04(a5)
	move.w	d0,$B08(a5)
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#6,d0
	bne.s	.f
	moveq	#1,d0
	bsr	rd_pop
.f:	LEAVE

; d0.w = k -> d0.w = its team (k = -1 : the word before the array, the high word of the long energy BE90 of ship 9)
face_team:
	cmp.w	#-1,d0
	bne.s	.a
	move.w	$BE90(a5),d0
	rts
.a:	add.w	d0,d0
	move.w	C_TEAM(a5,d0.w),d0
	rts

; image d0.w of the block at a0 (DGROUP long) on the right screen (9F4A) at (9F4E, 9F50)
face_image:
	move.w	#$9F4A,p_desc
	clr.w	p_dclip
	move.l	(a0),p_img
	move.w	$9F4E(a5),d1
	move.w	$9F50(a5),d2
	bra	image_en

; 0x2486d : right screen in mode 6, each image : speaker gone (team 2) : 0x25fb7 ; one turn in two (C752 odd), the
; video images not suppressed : speaker in state 9 (dying) : noise image [BB8E] / 5 (team 0) or 2 of [80C] ; else
; 0xae23(7, 0) < 3 : the screen cleared, background and image 0-2 of the face (the mouth)
face_2486d:
	ENTER
	move.w	$B04(a5),d4		; k
	move.w	d4,d0
	bsr	face_team
	move.w	d0,d5
	cmp.w	#2,d5
	bne.s	.a
	bsr	face_25fb7
	bra	.f
.a:	btst	#0,$C752+1(a5)
	beq	.f
	cmp.w	#-1,$B08(a5)
	beq	.f
	tst.b	$ADF(a5)
	bne	.f
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#9,I_STATE(a5,d0.w)
	bne.s	.v
	moveq	#2,d1
	tst.w	d5
	bne.s	.d
	move.w	$BB8E(a5,d0.w),d1
	ext.l	d1
	divs	#5,d1
.d:	move.w	d1,d0
	lea	$80C(a5),a0
	bsr	face_image
	bra.s	.f
.v:	moveq	#7,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d6
	cmp.w	#3,d6
	bge.s	.f
	moveq	#1,d0
	bsr	screen_2211a
	lea	$808(a5),a0
	tst.w	d5
	beq.s	.b
	lea	$810(a5),a0
.b:	moveq	#0,d0
	bsr	face_image
	move.w	$B08(a5),d0
	bsr	face_addr
	move.w	d6,d0
	bsr	face_image
.f:	LEAVE

; 0x2372e : d0.w = end : message 70E cleared (background colour of the view) ; end : the current one
; stopped first
radio_2372e:
	tst.w	d0
	beq.s	.a
	bsr	radio_26004
.a:	move.l	$70E(a5),d0
	moveq	#0,d1
	move.b	C_BG(a5),d1
	bra	radio_235b0

; 0x23ee1 : new message in the view d0.l (far pointer), colour d1.w, duration d2.w (the old one
; stopped and cleared)
radio_23ee1:
	tst.w	$8D96(a5)
	ble.s	.a
	movem.l	d0-d2,-(sp)
	moveq	#1,d0
	bsr	radio_2372e
	movem.l	(sp)+,d0-d2
.a:	move.l	d0,$70A(a5)
	move.w	d1,$8CB0(a5)
	move.w	d2,$8D96(a5)
	rts

; a0 = string (address) appended to DIGITS. Modifies a0-a1.
radio_strcat:
	lea	DIGITS(a5),a1
.f:	tst.b	(a1)+
	bne.s	.f
	subq.l	#1,a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	rts

; 0x26108 : d0.w = text (DGROUP) -> DIGITS : codes replaced : $C call sign of the player (record
; [C240] + 0xE), $N and $P his name, $R his rank (table 17BE ; double '.' avoided) ; other : nothing
radio_26108:
	ENTER
	clr.b	DIGITS(a5)
	moveq	#0,d7
	move.w	$C240(a5),d7		; record of the player
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2		; text
.l:	move.l	a2,a3			; next '$'
.s:	move.b	(a3),d0
	beq	.over
	cmp.b	#'$',d0
	beq.s	.t
	addq.l	#1,a3
	bra.s	.s
.t:	lea	DIGITS(a5),a1		; text before the '$' appended
.e:	tst.b	(a1)+
	bne.s	.e
	subq.l	#1,a1
.c:	cmp.l	a2,a3
	beq.s	.c2
	move.b	(a2)+,(a1)+
	bra.s	.c
.c2:	clr.b	(a1)
	move.b	1(a3),d6		; code
	lea	2(a3),a2
	move.l	d7,d0
	cmp.b	#'C',d6
	bne.s	.n
	add.w	#$E,d0
	bra	.aj
.n:	cmp.b	#'N',d6
	beq	.aj
	cmp.b	#'P',d6
	beq	.aj
	cmp.b	#'R',d6
	bne	.l
	move.w	$1E(a5,d7.l),d0		; rank
	add.w	d0,d0
	move.w	$17BE(a5,d0.w),d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bsr	radio_strcat
	subq.l	#2,a1			; (last character)
	cmp.b	#'.',(a1)
	bne	.l
	cmp.b	#'.',(a2)
	bne	.l
	clr.b	(a1)
	bra	.l
.aj:	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bsr	radio_strcat
	bra	.l
.over:	move.l	a2,a0
	bsr	radio_strcat
	LEAVE

; 0x26230 : d0.w = k, d1.w = msg : radio message msg of ship k : target of the communications
; B04 = k, speaker (B06 : named pilot D1A2 + k ; B08 : 0x258c0 -> texts 8ED6 + 0x2C B08, read from
; COMMUNIC.DAT) ; "name: text" (name : call sign of the named pilot, name 9-12 of table ACF, or of the
; class), codes replaced, in the view during (min(5, length / 2) + 5) x (ADC + 1) turns ;
; face (AE0, ADF = 0) : face_show
radio_26230:
	ENTER
	move.w	d0,d4			; k
	move.w	d1,d5			; msg
	move.l	$70E(a5),d0		; (Falcon : a message expired, not yet cleared : 0x23de7 is skipped on a
	beq.s	.nc			;  turn without a frame, and 8DF8 is about to be written : its text would stay
	cmp.l	$70A(a5),d0		;  under the new one for ever)
	beq.s	.nc
	moveq	#0,d0
	bsr	radio_2372e
.nc:
	move.w	d4,$B04(a5)
	move.b	$D1A2(a5,d4.w),d6
	ext.w	d6			; p
	move.w	d6,$B06(a5)
	move.w	d4,d0
	add.w	d0,d0
	move.w	C_TEAM(a5,d0.w),d1	; (0x258c0)
	move.w	d6,d0
	cmp.w	#-1,d0
	bne.s	.p
	moveq	#$C,d0
	tst.w	d1
	beq.s	.q
	moveq	#$D,d0
	bra.s	.q
.p:	cmp.w	#1,d1
	bne.s	.q
	subq.w	#1,d0
.q:	move.w	d0,$B08(a5)
	cmp.w	#-1,d0
	beq	.f
	tst.b	$AE0(a5)
	beq.s	.sv
	tst.b	$ADF(a5)
	bne.s	.sv
	bsr	face_show
	move.w	$B08(a5),d0
.sv:	mulu	#$2C,d0
	add.w	d5,d0
	add.w	d5,d0
	add.w	d5,d0
	add.w	d5,d0
	move.l	$8ED6(a5,d0.l),d7	; text (far pointer)
	cmp.w	#7,d6			; name
	bhi.s	.n1
	move.w	d6,d0
	add.w	d0,d0
	move.w	$98CA(a5,d0.w),d0
	add.w	#$E,d0
	bra.s	.n3
.n1:	cmp.w	#9,d6
	blt.s	.n2
	cmp.w	#12,d6
	bgt.s	.n2
	move.w	d6,d0
	add.w	d0,d0
	move.w	$ACF(a5,d0.w),d0
	bra.s	.n3
.n2:	move.w	d4,d0
	add.w	d0,d0
	move.w	I_CLASS(a5,d0.w),d0
	mulu	#$6F,d0
	move.w	$49DC(a5,d0.l),d0
.n3:	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	lea	LOCALS_RADIO(a5),a2
.c1:	move.b	(a0)+,(a2)+
	bne.s	.c1
	move.b	#':',-1(a2)
	move.b	#' ',(a2)+
	move.l	d7,d0
	bsr	far_addr
.c2:	move.b	(a0)+,(a2)+
	bne.s	.c2
	move.w	#LOCALS_RADIO,d0
	bsr	radio_26108
	lea	LOCALS_RADIO(a5),a0	; (0x610a : length)
	moveq	#-1,d0
.c3:	addq.w	#1,d0
	tst.b	(a0)+
	bne.s	.c3
	lsr.w	#1,d0
	cmp.w	#5,d0
	ble.s	.d
	moveq	#5,d0
.d:	addq.w	#5,d0
	move.b	$ADC(a5),d1
	ext.w	d1
	addq.w	#1,d1
	muls	d1,d0
	move.w	d0,d2			; duration
	lea	DIGITS(a5),a0		; (0x2602d)
	lea	$8DF8(a5),a1
.c4:	move.b	(a0)+,(a1)+
	bne.s	.c4
	move.l	#(SEG_DS<<16)|$8DF8,d0
	moveq	#0,d1
	move.b	$2E19(a5),d1
	bsr	radio_23ee1
.f:	LEAVE

; 0x26230, the face (AE0, ADF = 0) : d4.w = k ; loaded if missing (0x258f4, 0x26058), right screen in mode 6
; (pushed), the noise (0x23f12, cleared again), background of the team and image 0 of the face
face_show:
	ENTER
	move.w	$B08(a5),d0
	bsr	face_addr
	tst.l	(a0)
	bne.s	.a
	move.w	$B08(a5),d0
	bsr	face_258f4
.a:	move.w	$B08(a5),d0
	bsr	face_addr
	tst.l	(a0)
	beq.s	.f
	move.w	d4,d0
	add.w	d0,d0
	move.w	C_TEAM(a5,d0.w),d5
	move.w	d5,d0
	bsr	face_26058
	tst.w	d0
	beq.s	.f
	moveq	#1,d0
	moveq	#6,d1
	bsr	rd_push
	moveq	#1,d0
	moveq	#3,d1
	moveq	#$C,d2
	moveq	#$17,d3
	bsr	scr_23f12_c
	lea	$808(a5),a0
	tst.w	d5
	beq.s	.b
	lea	$810(a5),a0
.b:	moveq	#0,d0
	bsr	face_image
	move.w	$B08(a5),d0
	bsr	face_addr
	moveq	#0,d0
	bsr	face_image
.f:	LEAVE

; 0x221a9 (0) then (1) : cockpit screens to redraw
disp_221a9:
	clr.w	$CA46(a5)
	clr.w	$CA48(a5)
	rts

; --- dispatch of the displays (hook_display) ---------------------------------------------------
; d0 = offset of the original's function -> d0 (0)
disp_hook:
	tst.b	disp_skip
	bne	.skip
.t:	move.l	d0,d1			; entry of the hash table (disp_hash_init) : one read
	lsr.l	#5,d1			; instead of going through disp_table (memory : the real 030 pays
	eor.l	d0,d1			; for each access)
	and.w	#127,d1
	lsl.w	#4,d1
	lea	disp_hash,a0
	add.w	d1,a0
	cmp.l	(a0),d0
	bne.s	.z			; (display without effect)
	move.l	4(a0),a1
	movem.l	d4-d7/a2-a4,-(sp)
	ifd	BENCH
	move.w	8(a0),-(sp)		; (measure : Timer C accumulated per display, disp_prof)
	move.l	$4ba.w,-(sp)
	jsr	(a1)
	move.l	$4ba.w,d0
	sub.l	(sp)+,d0
	move.w	(sp)+,d1
	lea	disp_prof,a0
	add.l	d0,(a0,d1.w)
	else
	jsr	(a1)
	endc
	movem.l	(sp)+,d4-d7/a2-a4
.z:	moveq	#0,d0
	rts

; turn without a frame (disp_skip, flight_game.s : catching up) : the displays that only draw
; are skipped ; the instruments are reduced to what changes the state of the game (disp_24bba_logic :
; target, damage ; campaign : navigation, alarm, AUTO, communications, end of mission),
; 0x23c9e to the locking (0x234a7, timer 6638) : what they change of the state of the game (world.py,
; 1 000 turns, 4 opponents, one frame in 2, 3 or 4 : identical logic). The rest goes on.
.skip:	cmp.l	#$24BBA,d0
	beq.s	.si
	cmp.l	#$23C9E,d0
	beq.s	.sv
	lea	disp_skipped,a0
.s:	move.l	(a0)+,d1
	beq.s	.t
	cmp.l	d1,d0
	bne.s	.s
	moveq	#0,d0
	rts
.si:	movem.l	d4-d7/a2-a4,-(sp)
	bsr	disp_24bba_logic
	movem.l	(sp)+,d4-d7/a2-a4
	moveq	#0,d0
	rts
.sv:	movem.l	d4-d7/a2-a4,-(sp)
	move.b	$C284(a5),d0
	bsr	disp_234a7
	movem.l	(sp)+,d4-d7/a2-a4
	moveq	#0,d0
	rts

; 0x48610 : object box_obj on the view ? -> box_ans = 0 : off the view (its box outside the clipping of A812, or not
; projected) : an asteroid or a stray missile then just goes ; else it strikes (combat.i). Its box : su_box.
disp_48610:
	move.w	box_obj,d1
	OW	O_SCREEN_X,d1,d0
	cmp.w	#-$7fff,d0
	bne.s	.v
	rts
.v:	add.w	$3BE4(a5),d0
	move.w	d0,p_x
	OW	$AD44,d1,d0
	add.w	$3BE6(a5),d0
	move.w	d0,p_y
	move.w	#$A812,p_desc
	clr.w	p_dclip
	OL	O_C754,d1,d0
	move.l	d0,p_img
	OW	$BB02,d1,d0
	move.w	d0,p_idx
	OW	O_BEB2,d1,d0
	move.w	d0,p_angle
	OW	$B8F6,d1,d0
	move.w	d0,p_scl
	OW	O_B7CA,d1,d0
	move.w	d0,p_flags
	bsr	su_box
	move.w	d0,box_ans
	rts

; (hook_fast, ia.i) like disp_hook, but keeps d1-d3/a0-a1 itself (call_display has
; nothing left to save) : nothing for a skipped display or one without effect, everything for a real display.
disp_hook_r:
	movem.l	d1/a0,-(sp)		; entry of the hash table (disp_hash_init)
	move.l	d0,d1
	lsr.l	#5,d1
	eor.l	d0,d1
	and.w	#127,d1
	lsl.w	#4,d1
	lea	disp_hash,a0
	add.w	d1,a0
	cmp.l	(a0),d0
	bne.s	.empty			; (display without effect)
	tst.b	disp_skip
	beq.s	.p0
	tst.w	10(a0)			; (turn without a frame : 1 = skipped)
	beq.s	.p0
.empty:	movem.l	(sp)+,d1/a0
	moveq	#0,d0
	rts
.p0:	movem.l	(sp)+,d1/a0
	movem.l	d1-d3/a0-a1,-(sp)
	bsr	disp_hook
	movem.l	(sp)+,d1-d3/a0-a1
	rts

disp_nothing:
	rts

; hash table of the displays (128 entries of 16 bytes : offset, routine, rank * 8 in
; disp_table ; empty : 0), key (offset ^ offset >> 5) & 127, without collision for disp_table (checked here :
; collision -> INTERR 200).
disp_hash_init:
	lea	disp_hash,a0
	move.w	#128*4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	disp_table,a1
	moveq	#0,d2			; rank * 8
.e:	move.l	(a1),d0
	beq.s	.f
	move.l	d0,d1
	lsr.l	#5,d1
	eor.l	d0,d1
	and.w	#127,d1
	lsl.w	#4,d1
	lea	disp_hash,a0
	add.w	d1,a0
	tst.l	(a0)
	bne.s	.nm
	move.l	d0,(a0)
	move.l	4(a1),4(a0)
	move.w	d2,8(a0)
	movem.l	a1,-(sp)		; (skipped in a turn without a frame : in disp_skipped)
	lea	disp_skipped,a1
.sa:	move.l	(a1)+,d1
	beq.s	.sa2
	cmp.l	d1,d0
	bne.s	.sa
	move.w	#1,10(a0)
.sa2:	movem.l	(sp)+,a1
	addq.l	#8,a1
	addq.w	#8,d2
	bra.s	.e
.f:	rts
.nm:	INTERR	200

	section	data
disp_skipped:				; (turns without a frame : nothing)
	dc.l	$8818,$8939,$6BAE,$23DCC,$53BB,$23DE7,$7A76,$8897,0
disp_table:
	dc.l	$24C6D,disp_24c6d
	dc.l	$62AF,disp_62af
	dc.l	$7A46,disp_7a46
	dc.l	$48610,disp_48610
	dc.l	$5415,disp_fill_view
	dc.l	$7A5E,disp_fill_view
	dc.l	$8818,disp_8818
	dc.l	$8939,disp_8939
	dc.l	$8897,disp_8897
	dc.l	$23C9E,disp_23c9e
	dc.l	$221E2,disp_221e2
	dc.l	$D820,disp_d820
	dc.l	$6BAE,disp_6bae
	dc.l	$109B2,disp_pause
	dc.l	$23DCC,disp_23dcc
	dc.l	$53BB,disp_53bb
	dc.l	$23DE7,disp_23de7
	dc.l	$7A76,disp_strip
	dc.l	$24BBA,disp_24bba
	dc.l	$3E516,disp_get_ready
	dc.l	$83F6,disp_83f6
	dc.l	$221A9,disp_221a9
	dc.l	$247FE,disp_247fe
	dc.l	$3C000,disp_3c000
	dc.l	$5363,disp_5363
	dc.l	$5386,view_5386
	dc.l	$30325,disp_flash
	dc.l	0

	section	bss
	ifd	SCORE_SCREEN
sc_ns:		ds.b	32		; score and time, new then shown (sc_vs, sc_vt)
sc_nt:		ds.b	32
sc_vs:		ds.b	32
sc_vt:		ds.b	32
sc_xs:		ds.w	1		; x of the numbers, from the end of the line
sc_xt:		ds.w	1
sc_xf:		ds.w	1
sc_ok:		ds.b	1		; strip on the screen, up to date
sc_owner:	ds.b	1
	even
	endc
am_col:	ds.w	1
am_obj:		ds.w	1
am_frame:	ds.w	1
am_lock:	ds.w	1
am_margin:	ds.w	1
am_rect:	ds.w	1
am_px:		ds.w	1
am_py:		ds.w	1
am_loc:		ds.w	4
disp_nb:		ds.b	16
disp_skip:	ds.b	1		; 1 : turn without a frame (flight_game.s)
	even
hook_freeze:	ds.l	1		; 0x4843d (F12) : frozen until F9 (VOL.PRG : flight_game.s)
hook_pause:	ds.l	1		; 0x6137 (P) : the screen shown, a key awaited (VOL.PRG : flight_game.s)
pz_save:	ds.b	320*32		; the screen under the box of the pause
pz_text:	ds.w	1		; its text (DGROUP ; 0 : "GAME PAUSED", $221)
	even
disp_hash:	ds.l	128*4		; (disp_hash_init)
	ifd	BENCH
disp_prof:	ds.l	2*32		; (measure : Timer C ticks per entry of disp_table, 1 in 2)
	endc
	section	text
