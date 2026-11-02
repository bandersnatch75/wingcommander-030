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
.nf:	tst.b	map_player		; (in flight : the player, his name)
	beq.s	.np
	moveq	#0,d0
	move.b	$2E17(a5),d0
	moveq	#1,d1
	bsr	map_3253b
	move.l	O_POS(a5),d0
	move.l	O_POS+8(a5),d1
	bsr	map_319f2
	moveq	#0,d2
	move.b	$2E20(a5),d2
	move.w	$C240(a5),d3
	add.w	#$E,d3
	bsr	map_31fae
.np:	bsr	map_321ca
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
	tst.b	map_player
	beq.s	.m
	bsr	map_329d3
.m:	bsr	map_3259c
	tst.b	map_player
	beq.s	.f
	move.w	#CT_PANEL,TX_CTX(a5)	; (in flight : the player's location under the map)
	lea	txt_args,a0
	move.l	#8,(a0)+
	move.l	#$8E,(a0)+
	move.w	O_POS+2(a5),d0		; (PC words of the position : x low, x high, y low)
	move.l	d0,(a0)+
	move.w	O_POS(a5),d0
	move.l	d0,(a0)+
	move.w	O_POS+6(a5),d0
	move.l	d0,(a0)+
	moveq	#0,d0
	move.w	d6,d1
	move.w	#$128C,d2
	bsr	map_text
	cmp.w	#$A000,CT_BUFFER(a5)	; buffer copied to the screen (TM [7A5A] ; the briefing's map is
	beq.s	.f			;  drawn on the screen itself)
	move.w	#CT_BUFFER,p_desc
	move.w	#C_SCREEN,p_desc2
	bsr	tm_copy
.f:	LEAVE

; --- the map in flight (key N, the right screen in navigation : 0x32e7f ; model : navmap.flight_*) --------
; Modal screen : the flight is suspended ; map_fl_start, then for each turn map_fl_draw and
; map_fl_event (an event of the input module : class, code ; the mouse at 84EE / 84F0, the clock
; 84B4), map_fl_finish at the end. The mouse cursor is the Falcon's (drawn by the caller).

; d0.w = colour, d1.w = 1 : place occupied : the player (0x3253b) : a point at his map position +
; the origin of the clipping of the names' descriptor, then the 4 points of a square
map_3253b:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.l	O_POS(a5),d0
	move.l	O_POS+8(a5),d1
	bsr	map_319f2
	moveq	#0,d2
	move.w	CT_NAMES(a5),d2
	add.w	4(a5,d2.l),d0
	add.w	6(a5,d2.l),d1
	move.w	d0,d6
	move.w	d1,d7
	bsr	map_param_pt
	move.w	d4,p_col
	bsr	tm_point
	move.w	d6,d0
	move.w	d7,d1
	moveq	#0,d2
	move.w	d4,d3
	tst.w	d5
	beq.s	.n
	bsr	map_square		; (with the place occupied)
	bra.s	.f
.n:	bsr	map_param_pt		; (4 points, no place)
	bsr	tm_point
	addq.w	#1,p_x
	bsr	tm_point
	subq.w	#1,p_x
	addq.w	#1,p_y
	bsr	tm_point
	addq.w	#1,p_x
	bsr	tm_point
.f:	movem.l	(sp)+,d4-d7
	rts
map_param_pt:				; p_desc = [9692], p_x = d6, p_y = d7, p_col = d4
	move.w	CT_NAMES(a5),p_desc
	clr.w	p_dclip
	move.w	d6,p_x
	move.w	d7,p_y
	move.w	d4,p_col
	rts

; 0x329d3 : "MISSION FLIGHT PATH" if the selected entry (C684) is the first point neither visited (bit
; 0) nor to skip, "HOME BASE" if it is the last one ; at y = 0x78 of the panel
map_329d3:
	movem.l	d4,-(sp)
	moveq	#0,d4
.l:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.t
	move.w	d4,d0
	mulu	#$19,d0
	btst	#0,$D25E(a5,d0.l)
	bne.s	.n
	move.w	d4,d0
	bsr	F_228ee
	tst.w	d0
	beq.s	.t
.n:	addq.w	#1,d4
	bra.s	.l
.t:	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	move.w	CT_BUFFER+4(a5),2(a5,d0.l)
	move.w	#$78,4(a5,d0.l)
	move.w	#$1232,d0
	move.w	d4,d1
	bsr.s	.title
	move.b	NAV_N(a5),d1
	ext.w	d1
	subq.w	#1,d1
	move.w	#$1246,d0
	bsr.s	.title
	movem.l	(sp)+,d4
	rts
.title:	move.b	$C684(a5),d2		; (0x3299a : title d0 if C684 = d1, then a new line)
	ext.w	d2
	cmp.w	d1,d2
	bne.s	.tf
	move.w	d0,d2
	moveq	#0,d1
	move.b	$2E19(a5),d1
	move.w	d1,-(sp)
	moveq	#0,d0
	bsr	map_text
	move.w	(sp)+,d1
	moveq	#0,d0
	move.w	#$1230,d2
	bra	map_text
.tf:	rts

; d0.w = descriptor, d1-d4.w = clipping x0, y0, x1, y1 (0x2357e)
map_clip:
	and.l	#$ffff,d0
	lea	4(a5,d0.l),a0
	move.w	d1,(a0)+
	move.w	d2,(a0)+
	move.w	d3,(a0)+
	move.w	d4,(a0)+
	rts

; d0.w = x, d1.w = y : the mouse (0xca76 : cursor of the game and of the input module)
map_mouse_to:
	move.w	d0,$84A4(a5)
	move.w	d1,$84A6(a5)
	move.w	d0,$84EE(a5)
	move.w	d1,$84F0(a5)
	rts

; 0x32c1c : frame and stars (COCKPIT.VGA block 2 at [117C]), buffer of the map (260 x 156 : like
; 0xdc35 : segment VIEW_SEG, table TABLE_VIEW, filled with 2E16), positions of the ship points
map_32c1c:
	movem.l	d4,-(sp)
	handle	#8,#2,d0
	move.l	d0,$117C(a5)
	moveq	#0,d0
	moveq	#0,d1
	move.w	#$103,d2
	move.w	#$9B,d3
	bsr	map_324af
	lea	CT_BUFFER(a5),a0
	move.w	#VIEW_SEG,(a0)
	move.w	#TABLE_VIEW,2(a0)
	clr.w	$c(a0)
	move.w	#VIEW_SEG,$e(a0)
	move.w	$a(a0),d1		; y1
	moveq	#0,d0
	lea	TABLE_VIEW(a5),a1
.t:	move.w	d0,(a1)+
	add.w	#STEP,d0
	dbra	d1,.t
	move.w	#CT_BUFFER,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	moveq	#0,d4
.p:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.f
	move.w	d4,d0
	bsr	F_22b25
	addq.w	#1,d4
	bra.s	.p
.f:	movem.l	(sp)+,d4
	rts

; 0x32e2e : the map redrawn, at (0x1E, 0x16) of the screen
map_32e2e:
	movem.l	d4,-(sp)
	move.w	#C_SCREEN,d0
	moveq	#$1E,d1
	moveq	#$16,d2
	move.w	#$121,d3
	move.w	#$B1,d4
	bsr	map_clip
	movem.l	(sp)+,d4
	st	map_player
	move.w	#$12D5,d0
	bsr	map_32a62
	sf	map_player
	move.w	#C_SCREEN,d0
	bra	map_clip_full
map_clip_full:
	movem.l	d4,-(sp)
	moveq	#0,d1
	moveq	#0,d2
	move.w	#$13F,d3
	move.w	#$C7,d4
	bsr	map_clip
	movem.l	(sp)+,d4
	rts

; d0.w = k : (x, y) of the map of entry k of the list C462 -> d0.w, d1.w
map_point:
	move.b	$C462(a5,d0.w),d0
	ext.w	d0
	mulu	#$19,d0
	move.w	$D258(a5,d0.l),d1
	move.w	$D256(a5,d0.l),d0
	bra	map_319c3

; 0x32dcc : the mouse on the selected point
map_32dcc:
	move.b	$C684(a5),d0
	ext.w	d0
	bsr	map_point
	add.w	#$1E,d0
	add.w	#$16,d1
	bra	map_mouse_to

; 0x32133 : d0.w = name k (96B6 : x, y, colour, text), d1.w = x, d2.w = y -> d0.w = 1 if the name is
; under (x, y) : 4 pixels per character, 6 high
map_32133:
	movem.l	d3/a0,-(sp)
	lsl.w	#3,d0
	lea	$96B6(a5,d0.w),a0
	cmp.w	(a0),d1
	blt.s	.n
	moveq	#0,d0
	move.w	6(a0),d0
	movem.l	a0,-(sp)
	lea	(a5,d0.l),a0
	moveq	#-1,d0
.l:	addq.w	#1,d0
	tst.b	(a0)+
	bne.s	.l
	movem.l	(sp)+,a0
	lsl.w	#2,d0
	add.w	(a0),d0
	cmp.w	d1,d0			; (unsigned, like the original)
	blo.s	.n
	cmp.w	2(a0),d2
	blt.s	.n
	move.w	2(a0),d0
	addq.w	#6,d0
	cmp.w	d2,d0
	blt.s	.n
	moveq	#1,d0
	bra.s	.f
.n:	moveq	#0,d0
.f:	movem.l	(sp)+,d3/a0
	rts

; 0x32d10 : d0.w = x, d1.w = y : the point under the mouse (closer than 6, or its name) selected
; (0x229d5) ; stops on the one selected before
map_32d10:
	movem.l	d4-d7,-(sp)
	sub.w	#$1E,d0
	sub.w	#$16,d1
	move.w	d0,d6			; x
	move.w	d1,d7			; y
	moveq	#0,d4			; si
	move.b	$C684(a5),d5
	ext.w	d5			; the selected one at the start
.l:	cmp.b	#-1,$C462(a5,d4.w)
	beq	.f
	move.b	$C462(a5,d4.w),d0
	ext.w	d0
	bsr	F_228ee
	tst.w	d0
	bne.s	.n
	move.w	d4,d0
	bsr	map_point		; d0, d1 = px, py
	move.w	d6,d2
	sub.w	d0,d2
	bpl.s	.a
	neg.w	d2
.a:	move.w	d7,d3
	sub.w	d1,d3
	bpl.s	.b
	neg.w	d3
.b:	add.w	d3,d2
	cmp.w	#6,d2
	blt.s	.s
	move.w	d4,d0
	add.w	d0,d0
	move.w	$95CA(a5,d0.w),d0
	move.w	d6,d1
	move.w	d7,d2
	bsr	map_32133
	tst.w	d0
	beq.s	.n
.s:	move.w	d4,d0
	bsr	F_229d5
	cmp.w	d5,d4
	beq.s	.f
.n:	addq.w	#1,d4
	bra.s	.l
.f:	movem.l	(sp)+,d4-d7
	rts

; 0x32977 + 0x328d0 : d0.w = colon : under the map, "Standard time HH" then ":" (blinking) "MM" ; time
; of the mission (0xcd16 : ticks 84B0 + 84B4, 60 per second) : hours, minutes at [9556]
map_time:
	movem.l	d4-d5,-(sp)
	move.w	d0,d5
	move.l	$84B0(a5),d0
	add.l	$84B4(a5),d0
	divu.l	#60*60,d0		; minutes
	divul.l	#60,d1:d0		; d1 = minutes, d0 = hours
	divul.l	#24,d2:d0		; (hours % 24 : d2)
	moveq	#0,d3
	move.w	$9556(a5),d3
	move.b	d2,(a5,d3.l)
	move.b	d1,1(a5,d3.l)
	move.w	#CT_PANEL,TX_CTX(a5)
	moveq	#0,d0
	move.w	CT_PANEL(a5),d0		; descriptor
	lea	(a5,d0.l),a0
	move.w	4(a0),d0
	addq.w	#2,d0
	ext.l	d0
	move.w	6(a0),d1
	add.w	#$8C,d1
	ext.l	d1
	lea	txt_args,a1
	move.l	d0,(a1)+
	move.l	d1,(a1)+
	move.b	(a5,d3.l),d0		; hours : 2 digits
	bsr	.two
	lea	mt_hh,a0
	move.b	d0,1(a0)
	lsr.w	#8,d0
	move.b	d0,(a0)
	move.l	a0,d0
	bset	#31,d0
	move.l	d0,(a1)
	moveq	#0,d0
	move.w	#$11C6,d0		; "%X%YStandard time %s"
	lea	(a5,d0.l),a0
	bsr	ts_print
	move.w	CT_PANEL+2(a5),d4	; x
	tst.w	d5
	bne.s	.c
	lea	mt_sp,a0		; " "
	bsr	ts_print
	bra.s	.m
.c:	addq.w	#4,CT_PANEL+2(a5)
.m:	move.b	1(a5,d3.l),d0		; minutes, then 2 spaces
	bsr	.two
	lea	mt_mm,a0
	move.b	d0,1(a0)
	lsr.w	#8,d0
	move.b	d0,(a0)
	bsr	ts_print
	move.w	d4,CT_PANEL+2(a5)
	tst.w	d5
	beq.s	.f
	lea	mt_colon,a0		; ":"
	bsr	ts_print
.f:	movem.l	(sp)+,d4-d5
	rts
.two:	and.l	#$ff,d0			; d0.b -> d0.w = 2 ASCII digits (tens in the high byte)
	divu	#10,d0
	move.l	d0,d1
	swap	d1
	add.b	#'0',d0
	add.b	#'0',d1
	lsl.w	#8,d0
	move.b	d1,d0
	rts

; map_fl_start : 0x32e7f up to its loop : the state of the input module kept (84EE, 0x1A bytes),
; radio message stopped, buffer of the view freed, screen : frame (COCKPIT.VGA block 1), the map, the
; mouse on the selected point
map_fl_start:
	ENTER
	lea	$84EE(a5),a0
	lea	mf_inputs,a1
	moveq	#$1A/2-1,d0
.i:	move.w	(a0)+,(a1)+
	dbra	d0,.i
	clr.b	mf_done
	clr.b	mf_esc
	move.b	$C684(a5),mf_prev
	move.b	$C684(a5),mf_orig
	tst.w	$8D96(a5)		; (radio message in progress : stopped, 0x26004)
	ble.s	.r
	bsr	radio_26004
.r:	clr.w	C_VIEW(a5)		; (0x5363)
	move.b	#-1,$3BEE(a5)
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	handle	#8,#1,d0
	move.l	d0,p_img
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	bsr	image_en
	bsr	map_32c1c
	bsr	map_32e2e
	moveq	#0,d4			; (a point to select ? else -> 1 : 0x32f39, a key awaited, the end)
.p:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.nm
	move.w	d4,d0
	bsr	F_228ee
	tst.w	d0
	beq.s	.ok
	addq.w	#1,d4
	bra.s	.p
.ok:	bsr	map_32dcc
	moveq	#0,d0
	LEAVE
.nm:	moveq	#1,d0			; (no point to select : map_play waits for a key or a click, then 20
	LEAVE				;  ticks, then map_fl_finish)

; map_fl_draw : top of the loop (0x32fdf) : the map redrawn if the selection changed (with a sound),
; the player (blinking : 2E17 / 2E1F, clock / 15), the time (colon : clock / 60)
map_fl_draw:
	ENTER
	move.b	$C684(a5),d0
	cmp.b	mf_prev,d0
	beq.s	.s
	move.b	d0,mf_prev
	SFX	#$5de,#0,#$7f,#$40,#1,#1
	bsr	map_32e2e
.s:	move.w	#C_SCREEN,d0
	moveq	#$20,d1
	moveq	#$18,d2
	move.w	#$121,d3
	move.w	#$B1,d4
	bsr	map_clip
	move.l	$84B4(a5),d4
	divs.l	#15,d4			; t
	move.w	#C_SCREEN,CT_NAMES(a5)
	moveq	#0,d0
	move.b	$2E1F(a5),d0
	btst	#0,d4
	beq.s	.c
	move.b	$2E17(a5),d0
.c:	moveq	#0,d1
	bsr	map_3253b
	move.w	#C_SCREEN,CT_PANEL(a5)
	move.l	d4,d0
	divs.l	#4,d0
	and.w	#1,d0
	bsr	map_time
	move.w	#C_SCREEN,d0
	bsr	map_clip_full
	moveq	#0,d0
	LEAVE

; map_fl_event : d0.w = class, d1.w = code of the event, then the point under the mouse (0x32d10)
; -> d0.l = 1 at the end (click, Return, Space, Esc)
map_fl_event:
	ENTER
	cmp.w	#2,d0
	beq.s	.done
	cmp.w	#10,d0
	beq.s	.done
	cmp.w	#3,d0
	beq.s	.k
	cmp.w	#5,d0
	bne.s	.m
.k:	cmp.w	#$1C,d1			; Return, Space : the end
	beq.s	.done
	cmp.w	#$39,d1
	beq.s	.done
	cmp.w	#$31,d1			; N : the next point
	bne.s	.o
	bsr	nav_22a5f
	bsr	map_32dcc
	bra.s	.m
.o:	cmp.w	#1,d1			; Esc (flag of the keyboard interrupt) ; other keys : 0x7ba1
	bne.s	.o2
	st	mf_esc
.o2:	move.w	d1,d0
	bsr	map_7ba1
	bra.s	.m
.done:	st	mf_done
.m:	move.w	$84EE(a5),d0
	move.w	$84F0(a5),d1
	bsr	map_32d10
	moveq	#0,d0
	tst.b	mf_done
	bne.s	.e
	tst.b	mf_esc
	beq.s	.f
.e:	moveq	#1,d0
.f:	LEAVE

; 0x7ba1 : d0.w = a key : keypad 5 : speed of the keyboard cursor 35F (1 / 4) ; keypad 7 8 9 4 6 1 2 3 :
; the mouse moved by 2, [35F] times ; then the cursor of the game = the mouse
map_7ba1:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	cmp.w	#$4C,d4
	bne.s	.a
	moveq	#1,d0
	cmp.w	#1,$35F(a5)
	bne.s	.s
	moveq	#4,d0
.s:	move.w	d0,$35F(a5)
	bra	.f
.a:	move.w	$35F(a5),d5
	bra	.n
.l:	move.w	$84EE(a5),d0		; x
	move.w	$84F0(a5),d1		; y
	cmp.w	#$47,d4
	beq.s	.ul
	cmp.w	#$49,d4
	beq.s	.ur
	cmp.w	#$4F,d4
	beq.s	.dl
	cmp.w	#$51,d4
	beq.s	.dr
	cmp.w	#$48,d4
	beq.s	.up
	cmp.w	#$50,d4
	beq.s	.dn
	cmp.w	#$4B,d4
	beq.s	.lf
	cmp.w	#$4D,d4
	beq.s	.rt
	bra.s	.w
.ul:	bsr.s	.yu			; (up first, then left / right)
	bsr.s	.xl
	bra.s	.w
.ur:	bsr.s	.yu
	bsr.s	.xr
	bra.s	.w
.dl:	bsr.s	.xl			; (left / right first, then down)
	bsr.s	.yd
	bra.s	.w
.dr:	bsr.s	.xr
	bsr.s	.yd
	bra.s	.w
.up:	bsr.s	.yu
	bra.s	.w
.dn:	bsr.s	.yd
	bra.s	.w
.lf:	bsr.s	.xl
	bra.s	.w
.rt:	bsr.s	.xr
.w:	move.w	d0,$84EE(a5)
	move.w	d1,$84F0(a5)
	move.w	d0,$84A4(a5)
	move.w	d1,$84A6(a5)
.n:	dbra	d5,.l
.f:	movem.l	(sp)+,d4-d5
	rts
.yu:	cmp.w	#2,d1
	blt.s	.r
	subq.w	#2,d1
.r:	rts
.yd:	cmp.w	#$C6,d1
	bgt.s	.r
	addq.w	#2,d1
	rts
.xl:	cmp.w	#2,d0
	blt.s	.r
	subq.w	#2,d0
	rts
.xr:	cmp.w	#$13E,d0
	bgt.s	.r
	addq.w	#2,d0
	rts

; map_fl_finish : Esc : the selection put back ; buffer freed, font of the names, the state of the
; input module put back, the mouse, back to the cockpit (0x2a1a4(0, 0))
map_fl_finish:
	ENTER
	tst.b	mf_esc
	beq.s	.a
	move.b	mf_orig,$C684(a5)
	move.b	mf_orig,d0
	ext.w	d0
	bsr	F_229d5
.a:	clr.w	CT_BUFFER(a5)		; (0xe101)
	move.w	#$A890,TX_CTX(a5)
	SFX	#$5de,#0,#$7f,#$40,#1,#1
	lea	mf_inputs,a0
	lea	$84EE(a5),a1
	moveq	#$1A/2-1,d0
.i:	move.w	(a0)+,(a1)+
	dbra	d0,.i
	move.w	$84EE(a5),d0
	move.w	$84F0(a5),d1
	bsr	map_mouse_to
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1a4
	moveq	#0,d0
	LEAVE

	section	data
mt_hh:		dc.b	"00",0
mt_mm:		dc.b	"00  ",0
mt_sp:		dc.b	" ",0
mt_colon:	dc.b	":",0
	section	bss
map_player:	ds.b	1		; 1 : map in flight (the player, the location)
mf_done:	ds.b	1
mf_esc:		ds.b	1
mf_prev:	ds.b	1
mf_orig:	ds.b	1
	even
mf_inputs:	ds.b	$1A
	section	text
