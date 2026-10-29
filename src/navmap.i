; navmap.i - navigation map (overlay 0x31940 of WC.EXE ; model : tools-py/wc/navmap.py, checked
; to the pixel against the original by check_map.py) : the briefing's (scene 4). Buffer 9ED6 :
; frame and stars (COCKPIT.VGA block 2, [117C]), asteroid and mine areas of the waves, navigation
; points (symbol of the type : table 1118), names placed without overlapping, text panel.
; To include after instruments.i (nav_22848) and mission.i.

CT_BUFFER	equ	$9ED6		; descriptor of the map
CT_NAMES		equ	$9692		; context of the names (font 2)
CT_PANEL	equ	$96A4		; context of the panel (font 1)
CT_BOXES	equ	$95F2		; occupied rectangles (x0, y0, x1, y1)
CT_NN		equ	$96B6		; names (x, y, colour, text)
CT_NB_BOXES	equ	$1182
CT_NB_NAMES	equ	$1180
CT_SCALE	equ	$1116
CT_CX		equ	$95C6
CT_CY		equ	$95C8

	section	text

; 0x319c3 : d0.w = x, d1.w = y of the map -> buffer : x / e + 0x4B, 0x43 - y / e (centre 95C6 / 95C8)
map_319c3:
	move.w	d2,-(sp)
	move.w	CT_SCALE(a5),d2
	sub.w	CT_CX(a5),d0
	ext.l	d0
	divs	d2,d0
	add.w	#$4B,d0
	sub.w	CT_CY(a5),d1
	ext.l	d1
	divs	d2,d1
	neg.w	d1
	add.w	#$43,d1
	move.w	(sp)+,d2
	rts

; 0x319f2 : d0.l = x, d1.l = z -> d0.w = (x / 100) >> 8, d1.w = (z / 100) >> 8 ; to scale if 1114
map_319f2:
	divs.l	#100,d0
	asr.l	#8,d0
	divs.l	#100,d1
	asr.l	#8,d1
	tst.w	$1114(a5)
	bne.s	map_319c3
	rts

; 0x31a4b : extent (95EE, 95EA, 95F0, 95EC) extended to the point d0.w, d1.w
map_extend:
	cmp.w	$95EE(a5),d0
	bge.s	.a
	move.w	d0,$95EE(a5)
.a:	cmp.w	$95EA(a5),d0
	ble.s	.b
	move.w	d0,$95EA(a5)
.b:	cmp.w	$95F0(a5),d1
	bge.s	.c
	move.w	d1,$95F0(a5)
.c:	cmp.w	$95EC(a5),d1
	ble.s	.d
	move.w	d1,$95EC(a5)
.d:	rts

; 0x31ac5 : extent of the points and of the player, centre and scale of the map (150 x 135, margin of 50 % ;
; 100 if zero) ; ship points at the position of the ship in flight
map_31ac5:
	ENTER
	clr.w	$1114(a5)
	move.w	$D256(a5),d0
	move.w	d0,$95EE(a5)
	move.w	d0,$95EA(a5)
	move.w	$D258(a5),d0
	move.w	d0,$95F0(a5)
	move.w	d0,$95EC(a5)
	moveq	#0,d4
.l:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.p
	move.w	d4,d6
	mulu	#$19,d6
	move.w	$D25B(a5,d6.l),d0	; (0x22fc2 : types 1 to 4)
	beq.s	.x
	cmp.w	#4,d0
	bhi.s	.x
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	bsr	F_45353
	cmp.w	#-1,d0
	beq.s	.x
	OV	O_POS,d0,a0,d1
	lea	$D263(a5,d6.l),a1
	bsr	v_copy
.x:	move.l	$D263(a5,d6.l),d0
	move.l	$D26B(a5,d6.l),d1
	bsr	map_319f2
	move.w	d0,$D256(a5,d6.l)
	move.w	d1,$D258(a5,d6.l)
	bsr	map_extend
	addq.w	#1,d4
	bra	.l
.p:	move.l	O_POS(a5),d0
	move.l	O_POS+8(a5),d1
	bsr	map_319f2
	bsr	map_extend
	move.w	$95EA(a5),d2
	sub.w	$95EE(a5),d2		; dx
	move.w	$95EC(a5),d3
	sub.w	$95F0(a5),d3		; dy
	move.w	d2,d0
	ext.l	d0
	divs	#2,d0
	add.w	$95EE(a5),d0
	move.w	d0,CT_CX(a5)
	move.w	d3,d0
	ext.l	d0
	divs	#2,d0
	add.w	$95F0(a5),d0
	move.w	d0,CT_CY(a5)
	move.w	d2,d0
	ext.l	d0
	divs	#2,d0
	add.w	d2,d0
	ext.l	d0
	divs	#$96,d0
	move.w	d3,d1
	ext.l	d1
	divs	#2,d1
	add.w	d3,d1
	ext.l	d1
	divs	#$87,d1
	cmp.w	d1,d0
	bge.s	.m
	move.w	d1,d0
.m:	tst.w	d0
	bne.s	.e
	moveq	#$64,d0
.e:	move.w	d0,CT_SCALE(a5)
	move.w	#1,$1114(a5)
	LEAVE

; 0x31e2c : d0.w x, d1.w y, d2.w w, d3.w h -> d0 = 1 if inside the map (x, y > 0, x + w < 0x96,
; y + h < 0x87). Keeps d1-d3.
map_31e2c:
	tst.w	d0
	ble.s	.n
	tst.w	d1
	ble.s	.n
	add.w	d2,d0
	cmp.w	#$96,d0
	bge.s	.n
	move.w	d1,d0
	add.w	d3,d0
	cmp.w	#$87,d0
	bge.s	.n
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; 0x31e5a : d0.w x, d1.w y, d2.w w, d3.w h -> d0 = 1 if the place is free (inside the map, no point of an
; occupied rectangle)
map_31e5a:
	ENTER
	movem.w	d0-d3,-(sp)
	bsr	map_31e2c
	movem.w	(sp)+,d4-d7		; x, y, l, h
	cmp.w	#1,d0
	bne.s	.f
	moveq	#0,d3			; box k
	lea	CT_BOXES(a5),a2
.k:	cmp.w	CT_NB_BOXES(a5),d3
	bge.s	.o
	move.w	d4,d1			; xx
.x:	move.w	d4,d0
	add.w	d6,d0
	cmp.w	d1,d0
	ble.s	.kn
	move.w	d5,d2			; yy
.y:	move.w	d5,d0
	add.w	d7,d0
	cmp.w	d2,d0
	ble.s	.xn
	cmp.w	(a2),d1
	blt.s	.yn
	cmp.w	4(a2),d1
	bgt.s	.yn
	cmp.w	2(a2),d2
	blt.s	.yn
	cmp.w	6(a2),d2
	bgt.s	.yn
	moveq	#0,d0
	bra.s	.f
.yn:	addq.w	#1,d2
	bra.s	.y
.xn:	addq.w	#1,d1
	bra.s	.x
.kn:	addq.w	#1,d3
	addq.l	#8,a2
	bra.s	.k
.o:	moveq	#1,d0
.f:	LEAVE

; 0x31eec : d0.w x, d1.w y, d2.w w, d3.w h : occupied rectangle added. Modifies a0.
map_31eec:
	move.l	d4,-(sp)
	move.w	CT_NB_BOXES(a5),d4
	lsl.w	#3,d4
	lea	CT_BOXES(a5,d4.w),a0
	move.w	d0,(a0)
	move.w	d1,2(a0)
	move.w	d0,d4
	add.w	d2,d4
	move.w	d4,4(a0)
	move.w	d1,d4
	add.w	d3,d4
	move.w	d4,6(a0)
	addq.w	#1,CT_NB_BOXES(a5)
	move.l	(sp)+,d4
	rts

; 0x31f4a : d0.w x, d1.w y, d2.w w, d3.w force -> d0 = 1 : name at (x, y) (free place, or inside the map
; if force) ; position kept in the current name
map_31f4a:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.w	d3,d7
	moveq	#6,d3
	bsr	map_31e5a
	tst.w	d0
	bne.s	.o
	tst.w	d7
	beq.s	.f
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	moveq	#6,d3
	bsr	map_31e2c
	tst.w	d0
	beq.s	.f
.o:	move.w	CT_NB_NAMES(a5),d0
	lsl.w	#3,d0
	lea	CT_NN(a5,d0.w),a0
	move.w	d4,(a0)
	move.w	d5,2(a0)
	moveq	#1,d0
.f:	movem.l	(sp)+,d4-d7
	rts

; 0x31fae : d0.w x, d1.w y, d2.w colour, d3.w text (DGROUP) : name near (x, y) (to the right, below,
; to the left, below aligned, above, further and further ; 12 tries, at the last one even if occupied)
map_31fae:
	ENTER
	move.w	d0,d4			; x
	move.w	d1,d5			; y
	moveq	#0,d0
	move.w	d3,d0
	lea	(a5,d0.l),a0
	moveq	#-1,d6
.n:	addq.w	#1,d6
	tst.b	(a0)+
	bne.s	.n
	lsl.w	#2,d6
	addq.w	#2,d6			; w = length x 4 + 2
	move.w	CT_NB_NAMES(a5),d0
	lsl.w	#3,d0
	lea	CT_NN(a5,d0.w),a2
	move.w	d2,4(a2)
	move.w	d3,6(a2)
	moveq	#-1,d7			; try
.l:	addq.w	#1,d7
	moveq	#0,d3			; (force at the 12th try)
	cmp.w	#$C,d7
	bne.s	.f0
	moveq	#1,d3
.f0:	move.w	d3,a3
	move.w	d4,d0			; to the right
	add.w	d7,d0
	addq.w	#4,d0
	move.w	d5,d1
	move.w	d6,d2
	moveq	#0,d3
	bsr	map_31f4a
	tst.w	d0
	bne	.ok
	move.w	d6,d0			; below, centred
	asr.w	#1,d0
	neg.w	d0
	add.w	d4,d0
	move.w	d5,d1
	add.w	d7,d1
	addq.w	#5,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	map_31f4a
	tst.w	d0
	bne.s	.ok
	move.w	d4,d0			; to the left
	sub.w	d6,d0
	subq.w	#3,d0
	sub.w	d7,d0
	move.w	d5,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	map_31f4a
	tst.w	d0
	bne.s	.ok
	move.w	d4,d0			; below
	move.w	d5,d1
	add.w	d7,d1
	addq.w	#5,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	map_31f4a
	tst.w	d0
	bne.s	.ok
	move.w	d6,d0			; above, centred
	asr.w	#1,d0
	neg.w	d0
	add.w	d4,d0
	move.w	d5,d1
	sub.w	#9,d1
	sub.w	d7,d1
	move.w	d6,d2
	move.w	a3,d3
	bsr	map_31f4a
	tst.w	d0
	bne.s	.ok
	cmp.w	#$C,d7
	bne	.l
.ok:	move.w	(a2),d0
	move.w	2(a2),d1
	move.w	d6,d2
	moveq	#6,d3
	bsr	map_31eec
	addq.w	#1,CT_NB_NAMES(a5)
	LEAVE

; 0x321ca : names drawn ("%X%Y%F%s", current context)
map_321ca:
	movem.l	d4/a2,-(sp)
	moveq	#0,d4
	lea	CT_NN(a5),a2
.l:	cmp.w	CT_NB_NAMES(a5),d4
	bge.s	.f
	lea	txt_args,a1
	moveq	#3-1,d1
.a:	move.w	(a2)+,d0
	ext.l	d0
	move.l	d0,(a1)+
	dbra	d1,.a
	moveq	#0,d0
	move.w	(a2)+,d0
	move.l	d0,(a1)+
	move.w	#$11A8,d0
	bsr	ch_ds
	bsr	txt_printf
	addq.w	#1,d4
	bra.s	.l
.f:	movem.l	(sp)+,d4/a2
	rts

; --- symbols : d0.w x, d1.w y, d2.w r, d3.w colour ; occupied rectangle added if r < 5 ------------
map_occupy:
	cmp.w	#5,d2
	bge.s	.f
	movem.w	d0-d3,-(sp)
	sub.w	d2,d0
	sub.w	d2,d1
	add.w	d2,d2
	addq.w	#1,d2
	move.w	d2,d3
	bsr	map_31eec
	movem.w	(sp)+,d0-d3
.f:	rts

map_param:				; p_desc = [9692], p_col = d3
	move.w	CT_NAMES(a5),p_desc
	clr.w	p_dclip
	move.w	d3,p_col
	rts

; 0x32219 : circle (ellipse r x r 7 / 8, entry 19)
map_circle:
	movem.w	d0-d3,-(sp)
	bsr	map_param
	move.w	d0,p_x
	move.w	d1,p_y
	move.w	d2,p_x2
	move.w	d2,d0
	mulu	#7,d0
	lsr.w	#3,d0
	move.w	d0,p_y2
	bsr	tm_ellipse
	movem.w	(sp)+,d0-d3
	bra.s	map_occupy

; 0x322c9 : square (4 points if r = 0, outline else)
map_square:
	move.l	d4,-(sp)
	movem.w	d0-d3,-(sp)
	bsr	map_param
	tst.w	d2
	bne.s	.c
	move.w	d0,p_x
	move.w	d1,p_y
	bsr	tm_point
	addq.w	#1,p_x
	bsr	tm_point
	subq.w	#1,p_x
	addq.w	#1,p_y
	bsr	tm_point
	addq.w	#1,p_x
	bsr	tm_point
	bra.s	.f
.c:	move.w	d0,d4
	sub.w	d2,d4
	move.w	d4,p_x
	move.w	d1,d4
	sub.w	d2,d4
	move.w	d4,p_y
	move.w	d0,d4
	add.w	d2,d4
	move.w	d4,p_x2
	move.w	d1,d4
	add.w	d2,d4
	move.w	d4,p_y2
	bsr	tm_frame
.f:	movem.w	(sp)+,d0-d3
	move.l	(sp)+,d4
	bra	map_occupy

; segment (d4.w, d5.w) - (d6.w, d7.w) (p_desc, p_col set)
map_seg:
	move.w	d4,p_x
	move.w	d5,p_y
	move.w	d6,p_x2
	move.w	d7,p_y2
	bra	tm_line

; 0x323e5 : triangle, point upwards
map_triangle:
	movem.l	d4-d7,-(sp)
	movem.w	d0-d3,-(sp)
	bsr	map_param
	move.w	d0,d4			; (x, y - r) - (x + r, y + r)
	move.w	d1,d5
	sub.w	d2,d5
	move.w	d0,d6
	add.w	d2,d6
	move.w	d1,d7
	add.w	d2,d7
	bsr	map_seg
	movem.w	(sp),d0-d3
	move.w	d0,d4			; (x + r, y + r) - (x - r, y + r)
	add.w	d2,d4
	move.w	d1,d5
	add.w	d2,d5
	move.w	d0,d6
	sub.w	d2,d6
	move.w	d5,d7
	bsr	map_seg
	movem.w	(sp),d0-d3
	move.w	d0,d4			; (x - r, y + r) - (x, y - r)
	sub.w	d2,d4
	move.w	d1,d5
	add.w	d2,d5
	move.w	d0,d6
	move.w	d1,d7
	sub.w	d2,d7
	bsr	map_seg
	movem.w	(sp)+,d0-d3
	movem.l	(sp)+,d4-d7
	bra	map_occupy

; 0x3242f : cross (two diagonals)
map_cross:
	movem.l	d4-d7,-(sp)
	movem.w	d0-d3,-(sp)
	bsr	map_param
	move.w	d0,d4
	sub.w	d2,d4
	move.w	d1,d5
	sub.w	d2,d5
	move.w	d0,d6
	add.w	d2,d6
	move.w	d1,d7
	add.w	d2,d7
	bsr	map_seg
	movem.w	(sp),d0-d3
	move.w	d0,d4
	sub.w	d2,d4
	move.w	d1,d5
	add.w	d2,d5
	move.w	d0,d6
	add.w	d2,d6
	move.w	d1,d7
	sub.w	d2,d7
	bsr	map_seg
	movem.w	(sp)+,d0-d3
	movem.l	(sp)+,d4-d7
	bra	map_occupy

; 0x2357e / 0x324af : clipping of the map (d0.w x0, d1.w y0, d2.w x1, d3.w y1)
map_324af:
	movem.w	d0-d3,CT_BUFFER+4(a5)
	rts

; 0x324cc : area of a wave : a0 = point of the wave, a1 = offset of the pilot (vectors), d0.w =
; radius, d1.w = colour, d2.w = name : circle of radius r / (100 x scale) at a + b, name
map_zone:
	ENTER
	move.w	d1,d6			; colour
	move.w	d2,d7			; name
	ext.l	d0
	move.w	CT_SCALE(a5),d1
	muls	#100,d1
	divs.l	d1,d0
	move.w	d0,d5			; r
	move.l	(a0),d0
	add.l	(a1),d0
	move.l	8(a0),d1
	add.l	8(a1),d1
	bsr	map_319f2
	move.w	d0,d3
	move.w	d1,d4
	move.w	d5,d2
	move.w	d3,d0
	move.w	d4,d1
	move.w	d6,d3
	bsr	map_circle
	move.w	d6,d2
	move.w	d7,d3
	bsr	map_31fae
	LEAVE

; 0x3259c : map (without the player : briefing) : frame and stars, names (font 2), areas of the waves,
; navigation points (symbol of the type ; ship lost, point seen (2) or to skip : not), names
map_3259c:
	ENTER
	moveq	#1,d0
	moveq	#1,d1
	move.w	#$99,d2
	move.w	#$8A,d3
	bsr	map_324af
	move.w	#CT_BUFFER,p_desc
	clr.w	p_dclip
	move.w	#1,p_x
	move.w	#1,p_y
	move.l	$117C(a5),p_img
	clr.w	p_idx
	bsr	tm_image
	moveq	#2,d0
	moveq	#2,d1
	move.w	#$98,d2
	move.w	#$89,d3
	bsr	map_324af
	move.w	#CT_BUFFER,CT_NAMES(a5)
	move.w	#$A8A6,CT_NAMES+$C(a5)
	move.w	#CT_NAMES,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	moveq	#-1,d3
	bsr	ctx_74e5
	clr.b	CT_NAMES+$10(a5)
	clr.w	CT_NB_NAMES(a5)
	clr.w	CT_NB_BOXES(a5)
	bsr	map_31ac5
	lea	$687C(a5),a2		; waves : areas (asteroids 0x16, mines 0x17)
.v:	tst.b	$1E(a2)
	beq.s	.vf
	moveq	#0,d4
.k:	move.w	d4,d0
	add.w	d0,d0
	move.w	$39(a2,d0.w),d0
	cmp.w	#-1,d0
	beq.s	.kn
	mulu	#$2A,d0
	lea	$6E80(a5,d0.l),a3
	move.w	(a3),d0
	move.w	#$11B1,d2
	move.b	$2E24(a5),d1
	cmp.w	#$16,d0
	beq.s	.z
	move.w	#$11BB,d2
	move.b	$2E1A(a5),d1
	cmp.w	#$17,d0
	bne.s	.kn
.z:	and.w	#$ff,d1
	move.w	$1C(a3),d0
	lea	$1F(a2),a0
	lea	9(a3),a1
	bsr	map_zone
.kn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.k
	lea	$4D(a2),a2
	bra.s	.v
.vf:	moveq	#0,d4			; navigation points
.n:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge	.nf
	move.w	d4,d6
	mulu	#$19,d6			; r
	move.w	$D25B(a5,d6.l),d0	; (0x22fc2)
	beq.s	.n1
	cmp.w	#4,d0
	bhi.s	.n1
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	mulu	#$2A,d0
	tst.b	$6EA6(a5,d0.l)
	bne	.nn
	btst	#1,$D25E(a5,d6.l)	; (0x227ac : flag 2)
	bne	.nn
.n1:	move.w	$D256(a5,d6.l),d0
	move.w	$D258(a5,d6.l),d1
	bsr	map_319c3
	move.w	d0,d5			; x
	move.w	d1,d7			; y
	move.w	d4,d0
	bsr	F_228ee
	tst.w	d0
	bne	.nn
	move.w	$D25B(a5,d6.l),d0
	mulu	#$A,d0
	lea	$1118(a5,d0.l),a3	; symbol of the type
	btst	#0,$D25E(a5,d6.l)	; (0x22789 : not seen yet : point)
	bne.s	.s
	move.w	#CT_BUFFER,p_desc
	clr.w	p_dclip
	move.w	d5,p_x
	move.w	d7,p_y
	moveq	#0,d0
	move.w	4(a3),d0
	moveq	#0,d1
	move.b	(a5,d0.l),d1
	move.w	d1,p_col
	bsr	tm_point
.s:	moveq	#0,d0
	move.w	6(a3),d0
	moveq	#0,d3
	move.b	(a5,d0.l),d3
	move.w	2(a3),d2
	move.w	d5,d0
	move.w	d7,d1
	move.w	(a3),a0
	cmp.w	#1,a0
	bne.s	.s2
	bsr	map_square
	bra.s	.sf
.s2:	cmp.w	#2,a0
	bne.s	.s3
	bsr	map_circle
	bra.s	.sf
.s3:	cmp.w	#3,a0
	bne.s	.s4
	bsr	map_triangle
	bra.s	.sf
.s4:	cmp.w	#4,a0
	bne.s	.sf
	bsr	map_cross
.sf:	moveq	#0,d2			; colour of the name (2E19 : chosen point)
	move.b	$2E19(a5),d2
	move.b	$660D(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	beq.s	.c
	moveq	#0,d0
	move.w	8(a3),d0
	move.b	(a5,d0.l),d2
.c:	move.w	d4,d0
	add.w	d0,d0
	move.w	CT_NB_NAMES(a5),$95CA(a5,d0.w)
	move.b	$D25D(a5,d6.l),d1	; (0x320ef : name once per ship)
	ext.w	d1
	cmp.w	#-1,d1
	beq.s	.t
	moveq	#0,d0
	moveq	#0,d3
.u:	cmp.w	d4,d3
	bge.s	.t
	cmp.b	$D25D(a5,d0.l),d1
	beq.s	.nn
	add.w	#$19,d0
	addq.w	#1,d3
	bra.s	.u
.t:	move.w	d2,-(sp)
	move.w	d4,d0
	bsr	nav_22848
	move.w	d0,d3
	move.w	(sp)+,d2
	move.w	d5,d0
	move.w	d7,d1
	bsr	map_31fae
.nn:	addq.w	#1,d4
	bra	.n
.nf:	bsr	map_321ca
	moveq	#0,d0
	moveq	#0,d1
	move.w	#$103,d2
	move.w	#$9B,d3
	bsr	map_324af
	LEAVE

; panel : d0.w alignment, d1.w colour, d2.w format (DGROUP), arguments in txt_args : printf
; into the context's buffer then paragraph (0x31940)
map_text:
	moveq	#0,d3
	move.w	TX_CTX(a5),d3
	lea	(a5,d3.l),a1
	move.b	d1,$a(a1)
	move.b	d0,$10(a1)
	move.w	d2,d0
	bsr	ch_ds
	bsr	txt_buffer
	moveq	#0,d3
	move.w	TX_CTX(a5),d3
	move.w	#SEG_DS,d0
	swap	d0
	move.w	$c(a5,d3.l),d0
	bra	txt_paragraph

; 0x32a62 : d0.w = title : full map (without the player) : background 2E16, panel on the right (clipping
; 0x9B-0x103, font 1 : title, sector, system, wing, order, notes of the chosen point), map
map_32a62:
	ENTER
	move.w	d0,d7
	move.w	#CT_BUFFER,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	move.w	#$9B,d0
	moveq	#2,d1
	move.w	#$103,d2
	move.w	#$9B,d3
	bsr	map_324af
	move.w	#CT_BUFFER,CT_PANEL(a5)
	move.w	#$A8A6,CT_PANEL+$C(a5)
	move.w	#CT_PANEL,d0
	moveq	#1,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	clr.b	CT_PANEL+$10(a5)
	clr.w	CT_PANEL+2(a5)
	clr.w	CT_PANEL+4(a5)
	moveq	#0,d6
	move.b	$2E22(a5),d6		; colour
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1250,d2
	bsr	map_text
	moveq	#0,d0
	move.w	d7,d0
	move.l	d0,txt_args
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1252,d2
	bsr	map_text
	move.l	#$1184,txt_args
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1257,d2
	bsr	map_text
	move.l	#$9574,txt_args
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1263,d2
	bsr	map_text
	move.l	#$959C,txt_args
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1270,d2
	bsr	map_text
	move.w	$9560(a5),d0		; order of the player (table 1192)
	mulu	#$2A,d0
	move.w	$6E86(a5,d0.l),d0
	add.w	d0,d0
	moveq	#0,d1
	move.w	$1192(a5,d0.w),d1
	move.l	d1,txt_args
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1278,d2
	bsr	map_text
	moveq	#2,d0
	move.w	d6,d1
	move.w	#$1280,d2
	bsr	map_text
	move.b	$660D(a5),d0		; (0x32a29 : note of the chosen point, without the leading '?')
	ext.w	d0
	muls	#$19,d0
	moveq	#0,d1
	move.w	$D261(a5,d0.l),d1
	cmp.b	#'?',(a5,d1.l)
	bne.s	.n
	addq.w	#1,d1
.n:	move.l	d1,txt_args
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$1288,d2
	bsr	map_text
	bsr	map_3259c
	LEAVE
