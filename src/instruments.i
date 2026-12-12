; instruments.i - instruments of the cockpit in 68030 (0x24bba, at each turn of the flight loop) and
; cockpit at the start of a stage (0x3ea73), loading of the cockpit (0x3f068), text contexts of the
; start (0x3fd1b), mouse cursor (0xe3cb) ; boundaries the Falcon's way (world.py :
; image handles, fixed heaps, buffer of the view). To the pixel like the model
; (tools-py/wc/instruments.py, cockpit.py). To include after cockpit.i.

I_TYPE		equ	$BD1A
I_PROF		equ	$B862
I_CLASS	equ	$BFF8
I_STATE		equ	$CA56
I_FLAGS		equ	$8D8E		; blinkers / lights (bytes) ; 8CA8 : last state drawn
I_BUFFER	equ	$9772		; work string (numbers)
I_PX		equ	$8CC8		; points of the radar (x, y ; colour underneath)
I_PY		equ	$8CDE
I_SUB		equ	$8D78
HEAP_NEAR	equ	$E464		; allocations in the DGROUP (like world.py)
HEAP_FAR	equ	$8000		; segments of the far buffers
TABLE_VIEW	equ	$FE70		; table of the lines of the view (DGROUP, outside the near heap ; 200 lines at most)
TABLE_VGA	equ	$830C		; table of the lines of the screen (DGROUP)

	section	text

; C division (quotient truncated towards 0) : d0.l / d1.w -> d0.w (divs) ; remainder : d0 high
; (used inline : divs, swap)

; record of the player's class -> a0 (0x49DC + 0x6F [BFF8])
cls_player:
	move.w	I_CLASS(a5),d0
	mulu	#$6F,d0
	lea	$49DC(a5,d0.l),a0
	rts

; d0.w = (C step : period) blinker d1.w : 0x21ce6 (C0B8 current step)
; d0.w = period, d1.w = index
blinker:
	cmp.w	#$14,d0
	blt.s	.a
	clr.b	I_FLAGS(a5,d1.w)
	rts
.a:	tst.w	d0
	beq.s	.b
	move.w	$C0B8(a5),d2
	ext.l	d2
	divs	d0,d2
	swap	d2
	tst.w	d2
	bne.s	.f
.b:	eor.b	#1,I_FLAGS(a5,d1.w)
.f:	rts

; --- choice of the target (0x240b1) --------------------------------------------------------------------
; 0x24022 : T again (the right screen in the targetting) : the candidates (0x23f78), the one after the target
; (C284) in their list (looping ; the first if the target is not there) ; with an enemy among them, the friends
; (team of the player, BE94) skipped ; none : no target ; a new target : 6638 = -1.
tgt_24022:
	movem.l	d4-d7,-(sp)
	move.b	$C284(a5),d7		; (the target before)
	bsr	cand_23f78
	move.w	d0,d6			; (an enemy)
	move.b	$6649(a5),d5
	ext.w	d5
	bne.s	.c
	st	$C284(a5)
	bra.s	.e
.c:	moveq	#0,d4
.l:	cmp.w	d5,d4
	bge.s	.n
	move.b	$D240(a5,d4.w),d0
	cmp.b	$C284(a5),d0
	beq.s	.n
	addq.w	#1,d4
	bra.s	.l
.n:	addq.w	#1,d4			; (k + 1) % n
	ext.l	d4
	divs.w	d5,d4
	swap	d4
	move.b	$D240(a5,d4.w),d0
	move.b	d0,$C284(a5)
	tst.w	d6
	beq.s	.e
	ext.w	d0
	add.w	d0,d0
	move.w	$BE94(a5,d0.w),d0
	cmp.w	$BE94(a5),d0
	beq.s	.n
.e:	cmp.b	$C284(a5),d7
	beq.s	.f
	move.w	#-1,$6638(a5)
.f:	movem.l	(sp)+,d4-d7
	rts

; 0x23f78 -> d0 = 1 if a candidate is an enemy
cand_23f78:
	movem.l	d4-d6,-(sp)
	moveq	#0,d6
	clr.b	$6649(a5)
	moveq	#1,d4
.i:	move.w	d4,d5
	add.w	d5,d5
	cmp.w	#$C,I_TYPE(a5,d5.w)
	blt.s	.n
	cmp.w	#9,I_STATE(a5,d5.w)
	beq.s	.n
	cmp.w	#-$7fff,V_X(a5,d5.w)
	beq.s	.n
	move.w	I_PROF(a5,d5.w),d1
	cmp.w	#$2EE0,d1
	bhs.s	.n
	move.b	$6649(a5),d0
	ext.w	d0
	move.b	d4,$D240(a5,d0.w)
	add.w	d0,d0
	move.w	d1,$BE58(a5,d0.w)
	addq.b	#1,$6649(a5)
	move.w	C_TEAM(a5,d5.w),d0
	cmp.w	C_TEAM(a5),d0
	beq.s	.n
	moveq	#1,d6
.n:	addq.w	#1,d4
	cmp.w	#9,d4
	ble.s	.i
	cmp.b	#1,$6649(a5)
	ble.s	.f
	bsr	F_2d245
.f:	move.w	d6,d0
	movem.l	(sp)+,d4-d6
	rts

; 0x240b1 : target of the player (C284)
target_240b1:
	ENTER
	move.b	$C284(a5),d4
	ext.w	d4			; si
	moveq	#1,d7			; choose
	cmp.w	#-1,d4
	beq.s	.a
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#9,I_STATE(a5,d0.w)
	bne.s	.a
	st	$C284(a5)
	moveq	#-1,d4
.a:	move.w	d4,d5			; front
	tst.w	$6641(a5)
	beq.s	.b
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#8,d0
	swap	d0
	tst.w	d0
	bne.s	.b
	moveq	#5,d0
	bsr	F_222c0
	tst.w	d0
	beq.s	.b
	clr.w	$6641(a5)
	SFX	#$60e,#0,#$7f,#$64,#1,#1	; (0x2229e)
.b:	cmp.w	#-1,d4
	beq.s	.c
	move.w	d4,d0
	add.w	d0,d0
	tst.w	$6641(a5)
	bne.s	.r0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	beq.s	.c
	move.w	C_TEAM(a5,d0.w),d1
	cmp.w	C_TEAM(a5),d1
	bne.s	.r0
	bra.s	.c
.r0:	LEAVE
.c:	cmp.w	#-1,d4
	bne.s	.c2
	clr.w	$6641(a5)
.c2:	bsr	cand_23f78
	move.w	d0,d6			; enemy
	move.b	$6649(a5),d3
	ext.w	d3			; n
	bne.s	.d
	tst.w	$6641(a5)
	beq.s	.c3
	move.b	d5,$C284(a5)
	bra	.over
.c3:	st	$C284(a5)
	bra	.over
.d:	tst.w	d6
	bne.s	.e
	cmp.w	#-1,d5
	beq.s	.e
	move.w	d5,d0
	add.w	d0,d0
	move.w	C_TEAM(a5,d0.w),d1
	cmp.w	C_TEAM(a5),d1
	bne.s	.e
	tst.w	$6641(a5)
	bne.s	.d2
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	beq.s	.e
.d2:	move.b	d5,$C284(a5)
	moveq	#0,d7
.e:	tst.w	d7
	beq.s	.over
	moveq	#0,d2			; di
.e1:	cmp.w	d3,d2
	bge.s	.e2
	move.b	$D240(a5,d2.w),d0
	ext.w	d0
	add.w	d0,d0
	move.w	C_TEAM(a5,d0.w),d1
	cmp.w	C_TEAM(a5),d1
	bne.s	.e2
	addq.w	#1,d2
	bra.s	.e1
.e2:	move.w	d2,d0
	ext.l	d0
	divs	d3,d0
	swap	d0
	move.b	$D240(a5,d0.w),$C284(a5)
.over:	move.b	$C284(a5),d0
	ext.w	d0
	cmp.w	d5,d0
	beq.s	.r
	cmp.w	#-1,d5
	beq.s	.g
	cmp.b	#-1,$C284(a5)
	beq.s	.g0
	move.w	d5,d0
	add.w	d0,d0
	move.w	C_TEAM(a5,d0.w),d1
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	C_TEAM(a5,d0.w),d1
	beq.s	.g
.g0:	clr.w	$6641(a5)
.g:	move.w	#-1,$6638(a5)
.r:	LEAVE

; --- random damage (0x2deda) : d0.w = si (register of 0x6e29) -----------------------------------------
failures_2deda:
	ENTER
	sub.w	#$2DB4,d0
	and.l	#$ffff,d0
	cmp.b	#4,(a5,d0.l)
	bge.s	.f
	move.w	#$1F4,d0
	bsr	m_random
	cmp.w	#2,d0
	bge.s	.f
	moveq	#2,d0
	bsr	m_random
	tst.w	d0
	bne.s	.u
	moveq	#2,d0			; repair of the shield generator (above 1)
	moveq	#1,d1
	bsr	repair_2de87
	bra.s	.f
.u:	cmp.w	#1,d0
	bne.s	.d
	moveq	#0,d0			; repair of the ion drive (above 2), then the engine 0x26ba5 (0, -1, 3)
	moveq	#2,d1
	bsr	repair_2de87
	tst.w	d0
	beq.s	.f
	moveq	#0,d0
	moveq	#-1,d1
	moveq	#3,d2
	bsr	F_26ba5
	bra.s	.f
.d:	bsr	cls_player		; fuel D22C
	move.w	$10(a0),d0
	subq.w	#3,d0
	move.b	$D22C(a5),d1
	ext.w	d1
	cmp.w	d1,d0
	bge.s	.f
	subq.b	#1,$D22C(a5)
.f:	LEAVE

; 0x2de87 : d0.w = i, d1.w = lim : repair of system i of the player : its damage (byte D24C + i) above lim : one
; level less, message of the left screen (format [D7D] with the system's name [94E + 2 i] : "<name> FIXD", colour
; [2E1A], 8 blinks) -> d0 = 1 ; else d0 = 0. Keeps d2-d7/a2-a6.
repair_2de87:
	movem.l	d2-d3/a2,-(sp)
	move.b	$D24C(a5,d0.w),d2
	ext.w	d2
	cmp.w	d1,d2
	ble.s	.no
	subq.b	#1,$D24C(a5,d0.w)
	add.w	d0,d0			; the text (the stack of the original : rp_buf)
	moveq	#0,d1
	move.w	$94E(a5,d0.w),d1	; name
	lea	$D7D(a5),a1		; format : its "%s" replaced by the name
	lea	rp_buf,a0
	lea	rp_buf+RP_LEN-1,a2
.c:	move.b	(a1)+,d0
	beq.s	.e
	cmp.b	#'%',d0
	bne.s	.k
	cmp.b	#'s',(a1)
	bne.s	.k			; (another % : as it is)
	addq.l	#1,a1
	move.l	a1,-(sp)
	lea	(a5,d1.l),a1
.n:	move.b	(a1)+,d0
	beq.s	.n2
	cmp.l	a2,a0
	bhs.s	.n3
	move.b	d0,(a0)+
	bra.s	.n
.n3:	addq.l	#4,sp			; (79 characters at most)
	bra.s	.e
.n2:	move.l	(sp)+,a1
	bra.s	.c
.k:	cmp.l	a2,a0
	bhs.s	.e
	move.b	d0,(a0)+
	bra.s	.c
.e:	clr.b	(a0)
	lea	rp_buf,a0
	moveq	#0,d2
	move.b	$2E1A(a5),d2		; colour
	moveq	#8,d3			; blinks
	bsr	disp_2232d
	moveq	#1,d0
	bra.s	.f
.no:	moveq	#0,d0
.f:	movem.l	(sp)+,d2-d3/a2
	rts
RP_LEN	equ	80			; (the original's buffer : 0x50 bytes)
	section	bss
rp_buf:		ds.b	RP_LEN
	even
	section	text

; --- gauges -------------------------------------------------------------------------------------------
; 0x21636 : gauge d0.w at d1.w per cent
jauge:
	ENTER
	moveq	#-1,d5			; cell of jg_image (two per gauge, 0-7 ; else without cache)
	cmp.w	#JG_G/2,d0
	bhs.s	.c
	move.w	d0,d5
	add.w	d5,d5
.c:	move.b	$BFF4(a5),d2
	ext.w	d2
	lsl.w	#7,d2
	lsl.w	#4,d0
	add.w	d0,d2
	lea	$443C(a5,d2.w),a2	; table of the gauge
	move.w	$A(a2),d4		; maximum
	muls	d4,d1
	divs	#100,d1			; si
	move.w	2(a2),d0		; x0
	move.w	d0,$A858(a5)
	cmp.w	#-$63,d0
	beq	.f
	move.w	6(a2),$A85C(a5)
	move.w	4(a2),$A85A(a5)
	move.w	8(a2),$A85E(a5)
	move.b	$E(a2),d6		; im1
	ext.w	d6
	move.b	$C(a2),d7		; im2
	ext.w	d7
	move.w	#$A854,p_desc
	clr.w	p_dclip
	move.w	2(a2),p_x
	move.w	4(a2),p_y
	move.l	$9EF8(a5),p_img
	move.w	(a2),d0			; kind
	cmp.w	#2,d0
	bge.s	.h
	cmp.w	#1,d0
	bne.s	.v
	neg.w	d1
	add.w	d4,d1
	exg	d6,d7
.v:	sub.w	d1,$A85E(a5)
	move.w	$A85E(a5),d0
	cmp.w	$A85A(a5),d0
	blt.s	.v1
	move.w	d7,p_idx
	move.w	d5,d0
	bsr	jg_image
.v1:	move.w	$A85E(a5),d0
	addq.w	#1,d0
	move.w	d0,$A85A(a5)
	move.w	8(a2),$A85E(a5)
	move.w	$A85E(a5),d0
	cmp.w	$A85A(a5),d0
	blt.s	.f
	move.w	d6,p_idx
	move.w	d5,d0
	bsr	jg_image1
	bra.s	.f
.h:	cmp.w	#3,d0
	bne.s	.h0
	neg.w	d1
	add.w	d4,d1
	exg	d6,d7
.h0:	sub.w	d1,$A85C(a5)
	move.w	$A85C(a5),d0
	cmp.w	$A858(a5),d0
	blt.s	.h1
	move.w	d7,p_idx
	move.w	d5,d0
	bsr	jg_image
.h1:	move.w	$A85C(a5),d0
	addq.w	#1,d0
	move.w	d0,$A858(a5)
	move.w	6(a2),$A85C(a5)
	move.w	$A85C(a5),d0
	cmp.w	$A858(a5),d0
	blt.s	.f
	move.w	d6,p_idx
	move.w	d5,d0
	bsr	jg_image1
.f:	LEAVE

; Images of the gauges (clipping of the descriptor A854, on the screen) : an image skipped if this cell
; (gauge x 2 + part) has already drawn it with the same descriptor (clipping included), the same
; position, the same image, and nothing else has written into its clipping since (jg_dirty, called
; by mark_zone, pixel_addr and su_copy) : same paint operations on the same area, same
; points. d0.w = cell (< 0 : tm_image) ; jg_image1 : part 1.
JG_G		equ	16		; cells of the gauges, then 8 of the fields (field, fc_same)
JG_N		equ	JG_G+8
JG_T		equ	40		; descriptor (12 bytes), p_x/p_y, p_img, p_idx, valid, dirty ; (field :
					;  string at 24)
jg_image1:
	tst.w	d0
	bmi	tm_image
	addq.w	#1,d0
jg_image:
	tst.w	d0
	bmi	tm_image
	cmp.w	#$A000,$A854(a5)	; (on the screen only : marks of the screen)
	bne	tm_image
	lea	jg_cells,a0
	mulu.w	#JG_T,d0
	add.l	d0,a0
	lea	$A854(a5),a1
	tst.b	22(a0)
	beq.s	.d
	tst.b	23(a0)
	bne.s	.d
	move.l	(a1),d1
	cmp.l	(a0),d1
	bne.s	.d
	move.l	4(a1),d1
	cmp.l	4(a0),d1
	bne.s	.d
	move.l	8(a1),d1
	cmp.l	8(a0),d1
	bne.s	.d
	move.l	p_x,d1
	cmp.l	12(a0),d1
	bne.s	.d
	move.l	p_img,d1
	cmp.l	16(a0),d1
	bne.s	.d
	move.w	p_idx,d1
	cmp.w	20(a0),d1
	bne.s	.d
	rts				; (already on the screen)
.d:	move.l	a0,jg_owner		; (its own marks do not make it dirty)
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.l	(a1),(a0)+
	move.l	p_x,(a0)+
	move.l	p_img,(a0)+
	move.w	p_idx,(a0)+
	st	(a0)+
	sf	(a0)
	movem.w	$A858(a5),d0-d1		; box of the cells (x0, y0 ; then x1, y1)
	cmp.w	jg_bx0,d0
	bge.s	.b1
	move.w	d0,jg_bx0
.b1:	cmp.w	jg_by0,d1
	bge.s	.b2
	move.w	d1,jg_by0
.b2:	movem.w	$A85C(a5),d0-d1
	cmp.w	jg_bx1,d0
	ble.s	.b3
	move.w	d0,jg_bx1
.b3:	cmp.w	jg_by1,d1
	ble.s	.b4
	move.w	d1,jg_by1
.b4:	bsr	tm_image
	clr.l	jg_owner
	rts

; cells of jg_image all empty. Keeps the registers.
jg_clear:
	movem.l	d0/a0,-(sp)
	lea	jg_cells,a0
	move.w	#JG_N*JG_T/2-1,d0
.z:	clr.w	(a0)+
	dbra	d0,.z
	lea	jg_cells+10,a0		; y1 of the empty cells = -$8000 (jg_dirty : never touched)
	moveq	#JG_N-1,d0
.y:	move.w	#-$8000,(a0)
	lea	JG_T(a0),a0
	dbra	d0,.y
	clr.l	jg_owner
	move.l	#$7FFF7FFF,jg_bx0
	move.l	#$80008000,jg_bx1
	movem.l	(sp)+,d0/a0
	rts

; area of the screen written (x d2 to d3, y d0 to d1, included) : cells of jg_image it touches made dirty
; (except the one drawing). Keeps the registers.
jg_dirty:
	cmp.w	jg_by1,d0
	bgt.s	.f
	cmp.w	jg_by0,d1
	blt.s	.f
	cmp.w	jg_bx1,d2
	bgt.s	.f
	cmp.w	jg_bx0,d3
	blt.s	.f
	movem.l	d4/a0,-(sp)
	lea	jg_cells,a0
	moveq	#JG_N-1,d4
.c:	cmp.w	10(a0),d0		; (empty cell : y1 = -$8000)
	bgt.s	.n
	cmp.w	6(a0),d1
	blt.s	.n
	cmp.w	8(a0),d2
	bgt.s	.n
	cmp.w	4(a0),d3
	blt.s	.n
	cmp.l	jg_owner,a0
	beq.s	.n
	st	23(a0)
.n:	lea	JG_T(a0),a0
	dbra	d4,.c
	movem.l	(sp)+,d4/a0
.f:	rts

; 0x21e3e : fuel (gauge 0, blinker 6), energy of the guns (gauge 1)
gauges_21e3e:
	move.l	d4,-(sp)
	bsr	cls_player
	move.l	$BE6C(a5),d0
	muls.l	#100,d0
	move.l	$C(a0),d1
	divs.l	d1,d0
	move.w	d0,d4
	moveq	#6,d1
	bsr	blinker
	moveq	#0,d0
	move.w	d4,d1
	bsr	jauge
	moveq	#1,d0
	move.w	$BE3A(a5),d1
	bsr	jauge
	move.l	(sp)+,d4
	; (then the alarm)

; alarm of the shields (campaign, end of 0x21e3e) : light 3, sound (8D98)
alarm:
	tst.w	$3077(a5)
	bne	.f
	bsr	damage_6f38
	cmp.w	#3,d0
	blt.s	.ar
	move.w	$C430(a5),d0
	add.w	$C432(a5),d0
	cmp.w	#10,d0
	bge.s	.ar
	moveq	#2,d0
	moveq	#3,d1
	bsr	blinker
	tst.l	$8D98(a5)
	beq.s	.s
	move.w	$C0B8(a5),d0
	ext.l	d0
	divs	#10,d0
	swap	d0
	tst.w	d0
	bne.s	.f
.s:	SFX	#$616,#0,#$7f,#$40,#1,#1	; the shields' alarm
	move.l	d0,$8D98(a5)
	rts
.ar:	tst.l	$8D98(a5)		; (sound stopped : 0x8494)
	beq.s	.f
	SNDREL	$8D98,#1
	clr.l	$8D98(a5)
	clr.b	$8D91(a5)
.f:	rts

; 0x6f38 : level of the player's damage (0 to 3) -> d0 : engine (C17A x 5), structure (D22C x 30 /
; [+0x10] of the class), armours (4 x (max - left) / max, x 2)
damage_6f38:
	movem.l	d2-d4,-(sp)
	bsr	cls_player
	move.w	$C17A(a5),d4
	mulu	#5,d4
	move.b	$D22C(a5),d0
	ext.w	d0
	muls	#30,d0
	ext.l	d0
	divs	$10(a0),d0
	add.w	d0,d4
	moveq	#0,d3
	moveq	#0,d2
.k:	move.w	$5F(a0,d2.w),d1
	move.w	d1,d0
	sub.w	$C85E(a5,d2.w),d0
	lsl.w	#2,d0
	ext.l	d0
	divs	d1,d0
	add.w	d0,d3
	addq.w	#2,d2
	cmp.w	#8,d2
	blt.s	.k
	add.w	d3,d3
	add.w	d3,d4
	moveq	#0,d0
	cmp.w	#5,d4
	blt.s	.f
	moveq	#1,d0
	cmp.w	#$28,d4
	blt.s	.f
	moveq	#2,d0
	cmp.w	#$46,d4
	blt.s	.f
	moveq	#3,d0
.f:	movem.l	(sp)+,d2-d4
	rts

; v = d0.w x 100 / d1.w -> d0.w
pour_cent:
	muls	#100,d0
	divs	d1,d0
	rts

; 0x21f2b : shields and armour
gauges_21f2b:
	ENTER
	bsr	cls_player
	move.l	a0,a2
	move.w	$C85E(a5),d0
	move.w	$5F(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#2,d0
	bsr	jauge
	move.w	$C860(a5),d0
	move.w	$61(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#3,d0
	bsr	jauge
	move.w	$C862(a5),d0
	move.w	$65(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#4,d0
	bsr	jauge
	move.w	$C864(a5),d0
	move.w	$63(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#5,d0
	bsr	jauge
	move.w	$C430(a5),d0
	move.w	$5B(a2),d1
	bsr	pour_cent
	move.w	d0,d4
	moveq	#0,d1
	bsr	blinker
	moveq	#6,d0
	move.w	d4,d1
	bsr	jauge
	move.w	$C430(a5),d0
	move.w	#I_BUFFER,d1
	bsr	txt_itoa
	moveq	#4,d0
	move.w	#I_BUFFER,d1
	bsr	field
	move.w	$C432(a5),d0
	move.w	$5D(a2),d1
	bsr	pour_cent
	move.w	d0,d4
	moveq	#1,d1
	bsr	blinker
	moveq	#7,d0
	move.w	d4,d1
	bsr	jauge
	move.w	$C432(a5),d0
	move.w	#I_BUFFER,d1
	bsr	txt_itoa
	moveq	#5,d0
	move.w	#I_BUFFER,d1
	bsr	field
	LEAVE

; 0x21d42 : lights 0 to 6, redrawn on change
lights_21d42:
	ENTER
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#4,d0
	swap	d0
	tst.w	d0
	bne.s	.a
	bsr	auto_21c4e
	move.b	d0,$8D92(a5)
.a:	move.b	$BFF4(a5),d5
	ext.w	d5			; class of the cockpit
	moveq	#0,d4
.i:	move.b	$8CA8(a5,d4.w),d0
	cmp.b	I_FLAGS(a5,d4.w),d0
	beq.s	.n
	move.w	d5,d0
	mulu	#14,d0
	move.w	d4,d1
	add.w	d1,d1
	add.w	d1,d0
	move.w	$436A(a5,d0.w),p_x
	move.w	$43B0(a5,d0.w),p_y
	move.w	d5,d0
	mulu	#7,d0
	add.w	d4,d0
	lea	$43F6(a5),a0
	cmp.b	#1,I_FLAGS(a5,d4.w)
	bne.s	.e
	lea	$4419(a5),a0
.e:	move.b	(a0,d0.w),d0
	ext.w	d0
	move.w	d0,p_idx
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.l	$9EF8(a5),p_img
	bsr	tm_image
	move.b	I_FLAGS(a5,d4.w),$8CA8(a5,d4.w)
.n:	addq.w	#1,d4
	cmp.w	#7,d4
	blt	.i
	LEAVE

; 0x21c4e (0) -> d0 = 1 if the autopilot is allowed (light AUTO) : not near the navigation
; point (8 000), no enemy (team 1) closer than 16 000 (0x21bfa, 0x2840a), no C362 ;
; auto_21c4e_msg (0x21c4e (1), key A) : refusal announced at the bottom of the right screen (0x21b81 :
; texts 0x814, 0x821, 0x82C).
auto_21c4e:
	moveq	#0,d0
auto_21c4e_msg:
	movem.l	d4-d5/a2,-(sp)
	move.w	d0,d5			; (message)
	lea	-12(sp),sp
	moveq	#0,d0
	tst.b	NAV_N(a5)
	beq	.f
	move.b	$660D(a5),d1
	ext.w	d1
	mulu	#$19,d1
	lea	$D263(a5,d1.l),a0
	moveq	#0,d0
	bsr	F_27de1
	move.w	#$814,d4
	cmp.w	#$1F40,d0
	blt.s	.non
	moveq	#0,d4
.s:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.sn
	cmp.w	#1,C_TEAM(a5,d0.w)
	bne.s	.sn
	move.w	d4,d0
	muls	#12,d0
	lea	O_POS(a5,d0.l),a0
	lea	O_POS(a5),a1
	move.l	sp,a2
	moveq	#3-1,d1
.v:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.v
	move.l	sp,a0
	move.w	#$3E80,d0
	bsr	F_8ee0
	tst.w	d0
	beq.s	.sn
	move.w	#$821,d4
	bra.s	.non
.sn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.s
	move.w	#$82C,d4
	tst.w	$C362(a5)
	bne.s	.non
	moveq	#1,d0
	bra.s	.f
.non:	tst.w	d5
	beq.s	.n0
	move.w	d4,d0
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#3,d3
	bsr	msg_21b81
.n0:	moveq	#0,d0
.f:	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts

; 0x24217 : light 2 (enemy missile locked on the player)
light_24217:
	moveq	#0,d0
	bsr	F_45589
	tst.w	d0
	beq.s	.n
	moveq	#1,d0
	moveq	#2,d1
	bra	blinker			; (music 0x7eeb : without effect)
.n:	clr.b	$8D90(a5)
	rts

; --- text fields --------------------------------------------------------------------------------------
; 0x215e6 : rectangle (d0, d1) - (d2, d3) of the screen filled with p_col (TM 11 on a copy of the
; descriptor), if it is not empty
rect_215e6:
	cmp.w	d2,d0
	bgt.s	.f
	cmp.w	d3,d1
	bgt.s	.f
	movem.w	d0-d3,p_clip
	move.w	#1,p_dclip
	bsr	tm_fill
	clr.w	p_dclip
.f:	rts

; 0x21889 : field d0.w (table 8D48 + 8 field : context, x, y, end of the previous one ; x = -0x63 :
; absent), string of the DGROUP d1.w : text, then background (2E16) up to the end of the previous one
field:
	ENTER
	move.w	d0,d7			; (cell of the field : JG_G + d0 & 7)
	lsl.w	#3,d0
	lea	$8D48(a5,d0.w),a4	; table of the field
	cmp.w	#-$63,2(a4)
	beq	.f
	move.w	d1,d4
	move.w	(a4),TX_CTX(a5)
	moveq	#0,d0
	move.w	(a4),d0
	lea	(a5,d0.l),a3		; context
	move.w	2(a4),2(a3)
	move.w	4(a4),4(a3)
	bsr	fc_same			; (same text, drawn and untouched since : the state only)
	move.l	a0,d6			; (cell, or 0)
	bne.s	.d
	bsr	tx_ctx
	bsr	tx_top
	move.w	4(a4),d1
	move.w	d1,d3
	add.w	d0,d3
	subq.w	#1,d3
	move.w	6(a4),d0		; (x after the text : that of the previous time)
	move.w	d0,2(a3)
	move.w	d0,d2
	move.w	#C_SCREEN,p_desc
	moveq	#0,d5
	move.b	$2E16(a5),d5
	move.w	d5,p_col
	movem.w	d0-d3,p_clip		; (rect_215e6 : a column, x = the end ; its surface : the
	move.w	#1,p_dclip		;  state left as the drawing leaves it)
	bsr	surface
	clr.w	p_dclip
	bra	.f
.d:	move.l	d6,jg_owner		; (its own marks do not make it dirty)
	move.w	d4,d0
	bsr	ch_ds
	bsr	txt_printf
	bsr	tx_ctx
	bsr	tx_top
	move.w	4(a4),d1		; y
	move.w	d1,d3
	add.w	d0,d3
	subq.w	#1,d3
	move.w	d3,fc_y1
	move.w	2(a3),d0
	move.w	6(a4),d2
	move.w	#C_SCREEN,p_desc
	moveq	#0,d5
	move.b	$2E16(a5),d5
	move.w	d5,p_col
	bsr	rect_215e6
	bsr	txm_clear		; (its marks, before the owner is given up)
	clr.l	jg_owner
	move.w	2(a3),d0		; box of the cell : x of the field to max(end, previous end)
	move.w	6(a4),d2
	cmp.w	d0,d2
	bge.s	.m
	move.w	d0,d2
.m:	move.w	2(a3),6(a4)
	move.w	4(a4),d1
	move.w	fc_y1,d3
	move.l	d6,a0
	bsr	fc_set
.f:	LEAVE

; Cache of the fields 2 and 3 (speeds ; a page of jg_cells after the gauges : JG_G + field & 7) : a field is not drawn
; again if the same string (no code, < FC_LEN), the same context (descriptor C_SCREEN, colours, font,
; position), the same background (2E16) and the same end of the previous text (that of this text)
; were drawn by it and nothing has written into its box since (jg_dirty).
; fc_same : d7.w = field, d4.w = string of the DGROUP, a3 = context, a4 = field -> a0 = 0 : same
; (state only), else a0 = cell to draw into (1 : no cache). Modifies d0-d2/a0-a1.
FC_LEN		equ	16
fc_same:
	ifd	NO_FIELD_CACHE		; (-DNO_FIELD_CACHE : always drawn)
	bra.s	.no
	endc
	ifd	FC_ONLY			; (test : only field FC_ONLY)
	cmp.w	#FC_ONLY,d7
	bne	.no
	else
	cmp.w	#2,d7			; (the speeds only : the shields' fields 4, 5 share pixels with
	blo	.no			;  their gauges, drawn in turn : the order counts)
	cmp.w	#3,d7
	bhi	.no
	endc
	cmp.w	#C_SCREEN,(a3)
	bne.s	.no
	moveq	#0,d0			; (string without code, shorter than FC_LEN)
	move.w	d4,d0
	lea	(a5,d0.l),a1
	moveq	#FC_LEN-1,d1
.l:	move.b	(a1)+,d0
	beq.s	.ok
	cmp.b	#'%',d0
	beq.s	.no
	cmp.b	#' ',d0
	blo.s	.no
	dbra	d1,.l
.no:	move.w	#1,a0
	rts
.ok:	lea	jg_cells+JG_G*JG_T,a0
	moveq	#7,d0
	and.w	d7,d0
	mulu.w	#JG_T,d0
	add.l	d0,a0
	tst.b	22(a0)
	beq	.nv
	tst.b	23(a0)
	bne	.nv
	move.w	(a4),d0
	cmp.w	(a0),d0
	bne	.nv
	moveq	#0,d0
	move.b	$2E16(a5),d0
	cmp.w	2(a0),d0
	bne	.nv
	move.w	2(a4),d0
	cmp.w	4(a0),d0
	bne	.nv
	move.w	4(a4),d0
	cmp.w	6(a0),d0
	bne	.nv
	move.w	6(a4),d0
	cmp.w	12(a0),d0
	bne	.nv
	move.w	$a(a3),d0
	cmp.w	14(a0),d0
	bne	.nv
	move.l	6(a3),d0
	cmp.l	16(a0),d0
	bne	.nv
	move.l	a0,d2
	moveq	#0,d0
	move.w	d4,d0
	lea	(a5,d0.l),a1
	lea	24(a0),a0
.c:	move.b	(a1)+,d0
	cmp.b	(a0)+,d0
	bne	.nv1
	tst.b	d0
	bne.s	.c
	sub.l	a0,a0			; (same)
	rts
.nv1:	move.l	d2,a0
.nv:	rts

; fc_set : a0 = cell (1 : nothing), d2.w = x1 of the box ; d1.w / d3.w = y0 / y1 (field, a3, a4, d4 as
; fc_same, 6(a4) = the end of this text). Modifies d0/a0-a1.
fc_set:
	cmp.w	#1,a0
	beq	.f
	move.w	(a4),(a0)
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,2(a0)
	move.w	2(a4),4(a0)		; box x0, y0, x1, y1
	move.w	d1,6(a0)
	move.w	d2,8(a0)
	move.w	d3,10(a0)
	move.w	6(a4),12(a0)
	move.w	$a(a3),14(a0)
	move.l	6(a3),16(a0)
	st	22(a0)
	sf	23(a0)
	moveq	#0,d0
	move.w	d4,d0
	lea	(a5,d0.l),a1
	lea	24(a0),a0
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	movem.l	d0-d1,-(sp)		; box of the cells
	move.w	2(a4),d0
	cmp.w	jg_bx0,d0
	bge.s	.b1
	move.w	d0,jg_bx0
.b1:	cmp.w	jg_by0,d1
	bge.s	.b2
	move.w	d1,jg_by0
.b2:	cmp.w	jg_bx1,d2
	ble.s	.b3
	move.w	d2,jg_bx1
.b3:	cmp.w	jg_by1,d3
	ble.s	.b4
	move.w	d3,jg_by1
.b4:	movem.l	(sp)+,d0-d1
.f:	rts

; 0x21838 : field d0.w on context d1.w (current position, end 0)
field_21838:
	lsl.w	#3,d0
	lea	$8D48(a5,d0.w),a0
	move.w	d1,(a0)
	and.l	#$ffff,d1
	lea	(a5,d1.l),a1
	move.w	2(a1),2(a0)
	move.w	4(a1),4(a0)
	clr.w	6(a0)
	rts

; 0x221fa : speeds (set point B9F6 >> 8 x 10 : field 2 ; real |CAE2| x 10 : field 3)
speeds_221fa:
	move.w	#$9EC4,TX_CTX(a5)
	move.l	$B9F6(a5),d0
	asr.l	#8,d0
	muls	#10,d0
	move.w	#I_BUFFER,d1
	bsr	txt_itoa
	moveq	#2,d0
	move.w	#I_BUFFER,d1
	bsr	field
	lea	$CAE2(a5),a0
	bsr	m_long
	move.l	#$A00,d1
	bsr	m_fmul
	asr.l	#8,d0
	move.w	#I_BUFFER,d1
	bsr	txt_itoa
	moveq	#3,d0
	move.w	#I_BUFFER,d1
	bra	field

; --- radar (0x231de) -----------------------------------------------------------------------------------
; point (d1, d2) of the screen in colour d0.w
point_screen:
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	d1,p_x
	move.w	d2,p_y
	move.w	d0,p_col
	bra	tm_point

; 0x23013 : points of the radar cleared (saved colour given back), mark of the navigation point given back
radar_23013:
	move.l	d4,-(sp)
	move.w	$77B(a5),d4
	cmp.w	#-1,d4
	beq.s	.a
	add.w	d4,d4
	move.w	I_PX(a5,d4.w),d1
	move.w	I_PY(a5,d4.w),d2
	move.w	I_SUB(a5,d4.w),d0
	bsr	point_screen
	clr.w	I_PX(a5,d4.w)
.a:	tst.w	$8CDC(a5)		; mark of the navigation point given back
	beq.s	.b
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$8CDC(a5),p_x
	move.w	$8CF2(a5),p_y
	move.l	$A84C(a5),p_img
	move.w	#2,p_idx
	move.l	$8CBE(a5),p_buf
	move.w	#1,p_rest
	bsr	tm_save
	clr.w	p_rest
	clr.w	$8CDC(a5)
.b:	moveq	#18,d4
.i:	tst.w	I_PX(a5,d4.w)
	beq.s	.n
	move.w	I_PX(a5,d4.w),d1
	move.w	I_PY(a5,d4.w),d2
	move.w	I_SUB(a5,d4.w),d0
	bsr	point_screen
	clr.w	I_PX(a5,d4.w)
.n:	subq.w	#2,d4
	bgt.s	.i
	move.w	#-1,$77B(a5)
	move.l	(sp)+,d4
	rts

; 0x2314b : colour of the point of object d0.w -> d0.w, or -1 (no point)
radar_colour:
	move.w	d0,d1
	add.w	d1,d1
	move.w	I_TYPE(a5,d1.w),d2
	cmp.w	#$B,d2
	blt.s	.non
	move.w	C_TEAM(a5,d1.w),d3
	cmp.w	#$C,d2
	bne.s	.d
	move.w	#$2E1A,a0
	cmp.w	#1,d3
	beq.s	.o
	move.w	#$2E18,a0
	tst.w	d3
	beq.s	.o
	move.w	#$2E1C,a0
	bra.s	.o
.d:	cmp.w	#$D,d2
	bne.s	.m
	move.w	#$2E1D,a0
	cmp.w	#1,d3
	beq.s	.o
	move.w	#$2E17,a0
	cmp.w	#8,I_CLASS(a5,d1.w)
	beq.s	.o
	move.w	#$2E1F,a0
	bra.s	.o
.m:	tst.b	$C284(a5,d0.w)
	bne.s	.non
	move.w	#$2E19,a0
.o:	moveq	#0,d0
	move.b	(a5,a0.w),d0
	rts
.non:	moveq	#-1,d0
	rts

; 0x231de : radar
radar_231de:
	ENTER
	bsr	radar_23013
	move.b	$C284(a5),d0
	ext.w	d0
	move.w	d0,$77B(a5)
	cmp.w	#-1,d0
	beq.s	.a
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	bge.s	.a
	move.w	#-1,$77B(a5)
.a:	moveq	#1,d4
.i:	move.w	d4,d0
	bsr	radar_colour
	tst.w	d0
	bmi	.n
	move.w	d0,d7			; colour
	move.w	d4,d0
	muls	#12,d0
	lea	$CE9A(a5,d0.l),a0
	bsr	p_spherical		; d0 = L, d1 = az, d2 = el (zero : 0, 0)
	cmp.l	#$EA6000,d0
	bge	.n
	move.w	d4,d0
	bsr	point_22ed7
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	d1,p_x
	move.w	d2,p_y
	bsr	tm_read_point
	move.w	d4,d1
	add.w	d1,d1
	move.w	d0,I_SUB(a5,d1.w)
	cmp.w	$77B(a5),d4
	beq.s	.n
	move.w	$8CBA(a5),d1
	move.w	$8CBC(a5),d2
	move.w	d7,d0
	bsr	point_screen
.n:	addq.w	#1,d4
	cmp.w	#9,d4
	ble	.i
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0			; chosen navigation point : image 2 of [A84C]
	bne.s	.cb
	moveq	#1,d0
	bsr	F_230d2			; (zero : 0, 0)
	moveq	#10,d0
	bsr	point_22ed7
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$8CBA(a5),p_x
	move.w	$8CBC(a5),p_y
	move.l	$A84C(a5),p_img
	move.w	#2,p_idx
	move.l	$8CBE(a5),p_buf
	clr.w	p_rest
	bsr	tm_save
	bsr	tm_image
.cb:	move.w	$77B(a5),d4
	cmp.w	#-1,d4
	beq.s	.f
	move.w	d4,d0
	bsr	radar_colour
	tst.w	d0
	bmi.s	.f
	move.w	$C0B8(a5),d1		; (the target's point blinks : on at an odd step, off at an even one)
	ifd	INSTR_HALF		; (instr_half : the radar drawn one turn in two ; every turn drawn, always the
	tst.b	instr_half		;  same parity : the point never on, or never off (a tester's DFB1X in VGA) ;
	beq.s	.bk			;  its own phase instead, toggled at each drawing)
	not.b	rb_phase
	move.b	rb_phase,d1
.bk:
	endc
	btst	#0,d1
	bne.s	.c
	moveq	#0,d0
	move.b	$2E16(a5),d0
	ifd	RADAR_TRACE		; (VOLRB : the target's point drawn off at $3e0, on at $3e4)
	addq.l	#1,$3e0.w
	subq.l	#1,$3e4.w
	endc
.c:
	ifd	RADAR_TRACE
	addq.l	#1,$3e4.w
	endc
	add.w	d4,d4
	move.w	I_PX(a5,d4.w),d1
	move.w	I_PY(a5,d4.w),d2
	bsr	point_screen
.f:	LEAVE

; 0x22ed7 : radar point of object d0.w (10 : navigation point) for azimuth d1.w and
; elevation d2.w : x = az / 4 (|az| < 45) or az / 6, y = -el / 3, + centre, bounds (475C + 12
; cockpit) -> d1, d2 ; 8CBA, 8CBC, PX / PY of the object
point_22ed7:
	movem.l	d0/a2,-(sp)
	move.b	$BFF4(a5),d3
	ext.w	d3
	mulu	#12,d3
	lea	$475C(a5,d3.w),a2
	move.w	d1,d0
	bpl.s	.p
	neg.w	d0
.p:	ext.l	d1
	cmp.w	#$2D,d0
	bge.s	.q6
	divs	#4,d1
	bra.s	.q
.q6:	divs	#6,d1
.q:	add.w	(a2),d1			; x
	neg.w	d2
	ext.l	d2
	divs	#3,d2
	add.w	2(a2),d2		; y
	cmp.w	8(a2),d1
	ble.s	.x1
	move.w	8(a2),d1
.x1:	cmp.w	4(a2),d1
	bge.s	.x2
	move.w	4(a2),d1
.x2:	cmp.w	$A(a2),d2
	ble.s	.y1
	move.w	$A(a2),d2
.y1:	cmp.w	6(a2),d2
	bge.s	.y2
	move.w	6(a2),d2
.y2:	move.w	d1,$8CBA(a5)
	move.w	d2,$8CBC(a5)
	move.l	(sp)+,d0
	add.w	d0,d0
	move.w	d1,I_PX(a5,d0.w)
	move.w	d2,I_PY(a5,d0.w)
	move.l	(sp)+,a2
	rts

; --- left and right screens (0x24a1f) -------------------------------------------------------------------
; 0x2211a : screen d0.w cleared (2E16) ; mode kept at CA46 + 2 i
; --- the pilot's hands (docs/analysis.md "The pilot's hands" ; model : instruments.py hands_*) ------------
; The original : with EMS only (0x3fee5 : PILOTANM.VGA block 3 at A88C) ; the Falcon : with ems_on (68040 / 68060 ;
; hands_load, at the cockpit). Buffers A96E (the drawing) and 9F14 (the cockpit under the hands) : segments HAND_SEG1 / 2 (pilots.i
; far_addr : hand_buf1 / 2), lines of 320 (table 830C), like the model.
HAND_SEG1	equ	$B000
HAND_SEG2	equ	$B400

hands_load:
	ifd	NO_HANDS		; (-DNO_HANDS : without them, like a PC without EMS)
	rts
	endc
	tst.b	ems_on			; (68040 / 68060 only)
	beq.s	.f
	tst.l	$A88C(a5)
	bne.s	.c
	handle	#2,#3,d0
	move.l	d0,$A88C(a5)
.c:	tst.l	$763(a5)		; (the EMS list 2D5E : the cracks' animation too, COCKPIT.VGA block 5)
	bne.s	.f
	handle	#8,#5,d0
	move.l	d0,$763(a5)
.f:	rts

; 0x3f20f : A97E = the screen's descriptor clipped to the class's rectangle (4798 + 8 c -> A982) ; buffers
; A96E, 9F14 of its size, filled with 2E16.
hands_3f20f:
	movem.l	d2-d4/a2,-(sp)
	lea	C_SCREEN(a5),a0
	lea	$A97E(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#3,d0
	lea	$4798(a5,d0.w),a2
	move.l	(a2),$A982(a5)
	move.l	4(a2),$A986(a5)
	move.w	4(a2),d2		; w = x1 - x0
	sub.w	(a2),d2
	move.w	6(a2),d3		; h = y1 - y0
	sub.w	2(a2),d3
	lea	$A96E(a5),a0
	move.w	#HAND_SEG1,d4
	bsr.s	.d
	lea	$9F14(a5),a0
	move.w	#HAND_SEG2,d4
	bsr.s	.d
	movem.l	(sp)+,d2-d4/a2
	rts
.d:	move.w	d4,(a0)
	move.w	#TABLE_VGA,2(a0)
	clr.l	4(a0)
	move.w	d2,8(a0)
	move.w	d3,$A(a0)
	clr.w	$C(a0)
	move.w	d4,$E(a0)
	move.l	a0,d0
	sub.l	a5,d0
	move.w	d0,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bra	tm_fill

; 0x24250 : 8D46 = the hands' image from the stick (yaw C3AC / 2, else pitch C3AA / 2)
hands_24250:
	move.w	$C3AC(a5),d0
	ext.l	d0
	divs.w	#2,d0
	tst.w	d0
	ble.s	.y1
	addq.w	#8,d0
	cmp.w	#12,d0
	ble.s	.s
	moveq	#12,d0
	bra.s	.s
.y1:	bge.s	.p
	neg.w	d0
	addq.w	#4,d0
	cmp.w	#8,d0
	ble.s	.s
	moveq	#8,d0
	bra.s	.s
.p:	move.w	$C3AA(a5),d0
	ext.l	d0
	divs.w	#2,d0
	tst.w	d0
	ble.s	.p1
	add.w	#12,d0
	cmp.w	#16,d0
	ble.s	.s
	moveq	#16,d0
	bra.s	.s
.p1:	bge.s	.s
	neg.w	d0
	cmp.w	#4,d0
	ble.s	.s
	moveq	#4,d0
.s:	move.b	d0,$8D46(a5)
	rts

; 0x242b7 : the hands drawn : 9F14 into A96E, image 8D46 of [A88C] at (47C0 + 4 c) - A982, image 0x11 offset
; by (717 + 4 x 8D46) (PC words), A96E to the screen (A97E) ; 712 = 8D46.
hands_242b7:
	movem.l	d2-d5,-(sp)
	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$47C0(a5,d0.w),d4	; (47C0 : PC words)
	ror.w	#8,d4
	sub.w	$A982(a5),d4
	move.w	$47C2(a5,d0.w),d5
	ror.w	#8,d5
	sub.w	$A984(a5),d5
	move.w	#$9F14,p_desc
	move.w	#$A96E,p_desc2
	clr.w	p_dclip
	bsr	tm_copy
	move.w	#$A96E,p_desc
	clr.w	p_dclip
	move.l	$A88C(a5),p_img
	moveq	#0,d0
	move.b	$8D46(a5),d0
	move.w	d4,d1
	move.w	d5,d2
	bsr	image_en
	moveq	#0,d0
	move.b	$8D46(a5),d0
	lsl.w	#2,d0
	move.w	$717(a5,d0.w),d1	; (PC words)
	ror.w	#8,d1
	add.w	d4,d1
	move.w	$719(a5,d0.w),d2
	ror.w	#8,d2
	add.w	d5,d2
	moveq	#$11,d0
	bsr	image_en
	move.w	#$A96E,p_desc
	move.w	#$A97E,p_desc2
	clr.w	p_dclip
	bsr	tm_copy
	move.b	$8D46(a5),$712(a5)
	movem.l	(sp)+,d2-d5
	rts

; 0x243cc : each step, the hands redrawn if their image changes
hands_243cc:
	tst.l	$A88C(a5)
	beq.s	.f
	bsr	hands_24250
	move.b	$8D46(a5),d0
	cmp.b	$712(a5),d0
	beq.s	.f
	bsr	hands_242b7
.f:	rts

; 0x243eb : start of the stage : the cockpit under the hands kept (A97E -> 9F14), the hands drawn
hands_243eb:
	tst.l	$A88C(a5)
	beq.s	.f
	st	$712(a5)
	move.w	#$A97E,p_desc
	move.w	#$9F14,p_desc2
	clr.w	p_dclip
	bsr	tm_copy
	bra	hands_243cc
.f:	rts

; 0x2435d (TrainSim) : the right screen's part inside the hands' rectangle (7A8 : A97E, x 9F4E to A986, y A984
; to 9F54, made once) copied into the kept cockpit (9F14 offset to its place)
hands_2435d:
	movem.l	d2-d3,-(sp)
	tst.w	$7AC(a5)
	bne.s	.k
	lea	$A97E(a5),a0
	lea	$7A8(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	move.w	$9F4E(a5),$7AC(a5)
	move.w	$A986(a5),$7B0(a5)
	move.w	$A984(a5),$7AE(a5)
	move.w	$9F54(a5),$7B2(a5)
.k:	move.w	$9F18(a5),d2		; (9F14's clipping changed for the copy, then given back)
	move.w	$9F1E(a5),d3
	move.w	$7AC(a5),d0
	sub.w	$A982(a5),d0
	move.w	d0,$9F18(a5)
	move.w	$7B2(a5),d0
	sub.w	$A984(a5),d0
	move.w	d0,$9F1E(a5)
	move.w	#$7A8,p_desc
	move.w	#$9F14,p_desc2
	clr.w	p_dclip
	bsr	tm_copy
	move.w	d2,$9F18(a5)
	move.w	d3,$9F1E(a5)
	movem.l	(sp)+,d2-d3
	rts

; 0x23f12 : d0.w = screen i, d1.w = passes, d2.w = colour, d3.w = message (-1 : none ; its sound 0x516 + 8 msg, pan
; i) : screen i damaged, its noise (su_noise) ; the flag (the screen cleared again, 0x2211a) : scr_23f12_c.
scr_23f12:
	movem.l	d4-d7,-(sp)
	movem.w	d0-d3,-(sp)
	cmp.w	#-1,d3
	beq.s	.n
	moveq	#0,d6
	move.w	d3,d6
	lsl.l	#3,d6
	add.l	#$516,d6
	moveq	#0,d7
	move.w	d0,d7
	SFX	d6,#0,#$7f,d7,#0,#1
.n:	movem.w	(sp),d0-d3
	move.w	#$9F36,p_desc
	tst.w	d0
	beq.s	.d
	move.w	#$9F4A,p_desc
.d:	clr.w	p_dclip
	and.w	#$ff,d2
	move.w	d2,p_col
	move.w	d1,d0
	bsr	su_noise
	movem.w	(sp)+,d0-d3
	movem.l	(sp)+,d4-d7
	rts

; 0x23f12 with its flag : the same, then the screen cleared again (0x2211a)
scr_23f12_c:
	move.w	d0,-(sp)
	bsr	scr_23f12
	move.w	(sp)+,d0
	bra	screen_2211a

; 0x249ca : d0.w = screen i in mode 0 (damaged) : the noise, its sound (0x17)
scr_249ca:
	moveq	#1,d1
	moveq	#0,d2
	move.b	$2E1B(a5),d2
	moveq	#$17,d3
	bra	scr_23f12

; 0x222fa : d0.w = screen i, d1.w = message : a mode asked, the screen damaged (0x24c6d) : the noise and the
; message (cockpit view only), then mode 0 (0x22048).
scr_222fa:
	move.l	d4,-(sp)
	move.w	d0,d4
	tst.w	$6624(a5)
	bne.s	.b
	move.w	d1,d3
	moveq	#1,d1
	moveq	#0,d2
	move.b	$2E1B(a5),d2
	bsr	scr_23f12
.b:	move.w	d4,d0
	moveq	#0,d1
	bsr	rd_set_base
	move.l	(sp)+,d4
	rts

screen_2211a:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_22029
	tst.w	d0
	bne.s	.c
	move.w	d4,d0			; (mode 0 : the noise, 0x23f12)
	bsr	scr_249ca
	bra.s	.k
.c:	move.w	#$9F36,p_desc
	tst.w	d4
	beq.s	.a
	move.w	#$9F4A,p_desc
.a:	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
.k:	move.w	d4,d0
	bsr	F_22029
	add.w	d4,d4
	move.w	d0,$CA46(a5,d4.w)
	move.l	(sp)+,d4
	rts

; 0x22178 : d0.w = screen -> d0 = 1 if its mode has changed (cleared)
screen_22178:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_22029
	move.w	d4,d1
	add.w	d1,d1
	cmp.w	$CA46(a5,d1.w),d0
	beq.s	.n
	move.w	d4,d0
	bsr	screen_2211a
	moveq	#1,d0
	bra.s	.f
.n:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; image p_img / d0.w on the screen desc p_desc at (d1, d2)
image_en:
	move.w	d0,p_idx
	move.w	d1,p_x
	move.w	d2,p_y
	bra	tm_image

; 0x25480 : right screen, mode 3 (target)
target_25480:
	ENTER
	move.w	#$A70,d0		; (0x7597 : empty paragraph, centred)
	move.w	#$9F24,d1
	move.w	$9F4E(a5),d2
	move.w	$9F50(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	lea	txt_args,a1
	tst.w	$6641(a5)
	beq.s	.a
	moveq	#0,d0
	move.b	$2E1A(a5),d0
	move.l	d0,(a1)+
	move.l	#$A78,(a1)+
	move.b	$2E22(a5),d0
	move.l	d0,(a1)+
	move.w	#$A71,d0
	bra.s	.b
.a:	moveq	#0,d0
	move.b	$2E22(a5),d0
	move.l	d0,(a1)+
	move.l	#$A8E,(a1)+
	move.w	#$A89,d0
.b:	bsr	ch_ds
	bsr	txt_printf
	move.b	$C284(a5),d4
	ext.w	d4			; c
	cmp.w	#-1,d4
	beq.s	.c
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.c0
	cmp.w	#9,I_STATE(a5,d0.w)
	bne.s	.c
.c0:	st	$C284(a5)
	moveq	#-1,d4
.c:	move.b	d4,$663C(a5)
	move.w	#$AA0,d0
	bsr	ch_ds
	bsr	txt_printf
	cmp.w	#-1,d4
	bne.s	.d
	move.w	#$AA9,d0
	bsr	ch_ds
	bsr	txt_printf
	bra	.f
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	I_CLASS(a5,d0.w),d0
	mulu	#$6F,d0
	lea	$49DC(a5,d0.l),a2	; di
	move.b	$D1A2(a5,d4.w),d0
	ext.w	d0
	lea	txt_args,a1
	tst.w	d0
	bmi.s	.n3
	cmp.w	#7,d0
	bgt.s	.n2
	add.w	d0,d0
	move.w	$98CA(a5,d0.w),d1
	add.w	#$E,d1
	move.l	d1,(a1)
	and.l	#$ffff,(a1)
	move.w	#$AAF,d0
	bra.s	.n4
.n2:	cmp.w	#9,d0
	blt.s	.n3
	cmp.w	#12,d0
	bgt.s	.n3
	add.w	d0,d0
	moveq	#0,d1
	move.w	$ACF(a5,d0.w),d1
	move.l	d1,(a1)
	move.w	#$AB3,d0
	bra.s	.n4
.n3:	moveq	#0,d1
	move.w	(a2),d1
	move.l	d1,(a1)
	move.w	#$AB7,d0
.n4:	bsr	ch_ds
	bsr	txt_printf
	move.w	#$ABB,d0
	bsr	ch_ds
	bsr	txt_printf
	moveq	#1,d0
	move.w	#$9F24,d1
	bsr	field_21838
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	bne.s	.e
	st	$663C(a5)
	bra	.f
.e:	move.w	$9F4E(a5),d5
	add.w	#$25,d5			; x
	move.w	$9F50(a5),d6
	add.w	#$26,d6			; y
	move.w	d4,d0
	lsl.w	#2,d0
	move.w	$C432(a5,d0.w),d0
	muls	#6,d0
	divs	$5D(a2),d0
	cmp.w	#3,d0
	ble.s	.k1
	moveq	#3,d0
.k1:	neg.w	d0
	addq.w	#3,d0
	add.w	d0,d0
	cmp.w	#6,d0
	bge.s	.k2
	move.w	#$9F4A,p_desc
	clr.w	p_dclip
	move.l	$A99E(a5),p_img
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
.k2:	moveq	#0,d7			; 4 parts
.pa:	move.w	d7,d0
	lsl.w	#3,d0
	move.w	$A50(a5,d0.w),d1
	add.w	d5,d1
	move.w	d1,p_clip
	move.w	$A52(a5,d0.w),d1
	add.w	d6,d1
	move.w	d1,p_clip+2
	move.w	$A54(a5,d0.w),d1
	add.w	d5,d1
	move.w	d1,p_clip+4
	move.w	$A56(a5,d0.w),d1
	add.w	d6,d1
	move.w	d1,p_clip+6
	move.w	d4,d0
	lsl.w	#3,d0
	move.w	d7,d1
	add.w	d1,d1
	add.w	d1,d0
	move.w	$C85E(a5,d0.w),d0
	move.w	d7,d1
	add.w	d1,d1
	move.w	$5F(a2,d1.w),d1
	asr.w	#1,d1
	moveq	#1,d2			; full if the protection is not above half
	cmp.w	d1,d0
	ble.s	.pl
	moveq	#0,d2
.pl:	move.w	#$9F4A,p_desc
	move.w	#1,p_dclip
	move.l	$6B(a2),p_img
	move.w	d2,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
	clr.w	p_dclip
	addq.w	#1,d7
	cmp.w	#4,d7
	blt	.pa
	move.w	#$9F4A,p_desc
	move.l	$6B(a2),p_img
	moveq	#2,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
	move.w	d4,d0
	lsl.w	#2,d0
	move.w	$C430(a5,d0.w),d0
	muls	#6,d0
	divs	$5B(a2),d0
	cmp.w	#3,d0
	ble.s	.k3
	moveq	#3,d0
.k3:	neg.w	d0
	addq.w	#3,d0
	add.w	d0,d0
	cmp.w	#6,d0
	bge.s	.f
	addq.w	#1,d0
	move.w	#$9F4A,p_desc
	move.l	$A99E(a5),p_img
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
.f:	LEAVE

; strcpy in the DGROUP : d0.w = destination, d1.w = source
strcpy_ds:
	and.l	#$ffff,d0
	and.l	#$ffff,d1
	lea	(a5,d0.l),a0
	lea	(a5,d1.l),a1
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	rts

; 0x2575d : right screen, mode 3, at each turn
target_2575d:
	ENTER
	move.b	$C284(a5),d4
	ext.w	d4
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#9,I_STATE(a5,d0.w)
	beq	.nm
	cmp.w	#-1,d4
	beq.s	.a
	cmp.w	#$C,I_TYPE(a5,d0.w)
	bge.s	.a
	st	$C284(a5)
	moveq	#-1,d4
.a:	move.b	$663C(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	bne.s	.r
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#8,d0
	swap	d0
	tst.w	d0
	bne.s	.b
.r:	moveq	#1,d0
	bsr	screen_2211a
	bsr	target_25480
.b:	cmp.w	#-1,d4
	beq	.f
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	beq.s	.far
	move.w	I_PROF(a5,d0.w),d0
	cmp.w	#$7530,d0
	bls.s	.nb
	move.w	#I_BUFFER,d0
	move.w	#$AC5,d1
	bsr	strcpy_ds
	bra.s	.ch
.nb:	move.w	#I_BUFFER,d1
	bsr	txt_itoa
	lea	I_BUFFER(a5),a0
	moveq	#0,d0
.l:	tst.b	(a0,d0.w)
	beq.s	.l2
	addq.w	#1,d0
	bra.s	.l
.l2:	add.w	#I_BUFFER,d0
	move.w	#$ACD,d1
	bsr	strcpy_ds
	bra.s	.ch
.far:	move.w	#I_BUFFER,d0
	move.w	#$AD0,d1
	bsr	strcpy_ds
.ch:	moveq	#1,d0
	move.w	#I_BUFFER,d1
	bsr	field
	tst.w	$6638(a5)
	bne.s	.v
	cmp.w	#1,$663F(a5)
	bne.s	.f
	clr.w	$663F(a5)
	bra.s	.f
.v:	tst.w	$6636(a5)
	beq.s	.f
	move.w	#$9F4A,p_desc
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	move.w	$9F4E(a5),d0
	move.w	$9F54(a5),d1
	subq.w	#6,d1
	move.w	$9F52(a5),d2
	move.w	$9F54(a5),d3
	bsr	rect_215e6
	clr.w	$6636(a5)
.f:	LEAVE
.nm:	st	$C284(a5)		; target destroyed : no more target, the screen redrawn at the next
	clr.w	$CA48(a5)		;  image (0x221a9 (1)), the mode kept
	bra	.f

; --- damage report (mode 2 of screen 0, key D) -------------------------------------------------------------
DMG_SYS		equ	$D24C		; damage of the player's 9 systems (0 : none ; 1 to 4 : Light... Destroyed)

; -> d0.w = the number of the systems damaged. Modifies d1.
dmg_count:
	moveq	#0,d0
	moveq	#9-1,d1
.l:	tst.b	DMG_SYS(a5,d1.w)
	ble.s	.n
	addq.w	#1,d0
.n:	dbra	d1,.l
	rts

; 0x25100 : left screen, mode 2 : the systems damaged counted (8DF7) ; title "DAMAGE REPORT" (0x9EC, centred),
; line ; none : "NO INTERNAL / DAMAGE" (0x9FA) from y0 + 0x14 ; else the silhouette (image 0 of [A864] at
; 8DE6 / 8DE8), the cycle started (8DF2 = 1, 8DEA = 1), "%d Unit%c Damaged" at the bottom of the screen
; (0x2232d, colour 2E1C, blinking -1).
dmg_25100:
	ENTER
	clr.w	$8DF4(a5)
	bsr	dmg_count
	move.b	d0,$8DF7(a5)
	move.w	d0,d7
	moveq	#0,d0
	bsr	screen_2211a
	move.w	#$9EC,d0
	move.w	#$9F02,d1
	move.w	$9F3A(a5),d2
	move.w	$9F3C(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	move.w	#$9F36,p_desc
	clr.w	p_dclip
	move.w	$9F3A(a5),d0
	addq.w	#2,d0
	move.w	d0,p_x
	move.w	$9F3C(a5),d0
	addq.w	#6,d0
	move.w	d0,p_y
	move.w	d0,p_y2
	move.w	$9F3E(a5),d0
	subq.w	#2,d0
	move.w	d0,p_x2
	moveq	#0,d0
	move.b	$2E1C(a5),d0
	move.w	d0,p_col
	bsr	tm_line
	tst.w	d7
	bne.s	.d
	move.w	#$9FA,d0
	move.w	#$9F02,d1
	move.w	$9F3A(a5),d2
	move.w	$9F3C(a5),d3
	add.w	#$14,d3
	moveq	#2,d4
	bsr	txt_7597
	LEAVE
.d:	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$9F3A(a5),d1
	add.w	$64CE(a5,d0.w),d1
	move.w	d1,$8DE6(a5)
	move.w	$9F3C(a5),d1
	add.w	$64D0(a5,d0.w),d1
	move.w	d1,$8DE8(a5)
	move.w	#$9F36,p_desc
	clr.w	p_dclip
	move.l	$A864(a5),p_img
	moveq	#0,d0
	move.w	$8DE6(a5),d1
	move.w	$8DE8(a5),d2
	bsr	image_en
	move.w	#1,$8DF2(a5)
	move.w	#1,$8DEA(a5)
	lea	dmg_buf,a0		; "%d Unit%c Damaged" (0xA0E)
	move.b	d7,d0
	add.b	#'0',d0
	move.b	d0,(a0)+
	lea	.u(pc),a1
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	move.b	#'s',-10(a0)
	cmp.w	#1,d7
	bne.s	.p
	move.b	#' ',-10(a0)
.p:	lea	dmg_buf,a0
	moveq	#0,d2
	move.b	$2E1C(a5),d2
	moveq	#-1,d3
	bsr	disp_2232d
	LEAVE
.u:	dc.b	" Unit_ Damaged",0
	even

; 0x2523f : left screen, mode 2, the next images : the count changed : redrawn (0x221a9(0)) ; else, each 0x19
; images (8DF2), the next damaged system (8DF0, looping) : "%s\nDamage: %s" (0xA42 : its name [94E + 2 k], its
; level [969 + 2 level] ; in 8DA0) centred from (x0 + 1, y0 + 7), its part of the silhouette (image [960 + k]
; of [A864] at 8DE6 / 8DE8 + [92A + 4 k] : 8DEC / 8DEE ; the screen under it kept in [926]), a line from (x0 +
; 0x24, y0 + 0x16) to it (colour 0xA9) ; 2 images later all of it rubbed out (the part given back, the text and
; the line in 2E16) ; 8DEA alternates.
dmg_2523f:
	ENTER
	move.b	$8DF7(a5),d6
	ext.w	d6
	bsr	dmg_count
	move.b	d0,$8DF7(a5)
	cmp.w	d6,d0
	beq.s	.s
	moveq	#0,d0
	bsr	rd_221a9
	LEAVE
.s:	tst.w	d0
	beq	.f
	subq.w	#1,$8DF2(a5)
	bgt	.f
	cmp.w	#1,$8DEA(a5)
	bne	.off
	move.w	#$19,$8DF2(a5)
	move.b	$8DF0(a5),d4		; the next damaged system
	ext.w	d4
	moveq	#0,d5
	moveq	#9-1,d3
.k:	addq.w	#1,d4
	cmp.w	#9,d4
	blt.s	.k1
	moveq	#0,d4
.k1:	move.b	DMG_SYS(a5,d4.w),d5
	ext.w	d5
	cmp.w	#1,d5
	blt.s	.k2
	move.b	d4,$8DF0(a5)
	bra.s	.k3
.k2:	dbra	d3,.k
.k3:	move.b	$8DF0(a5),d4
	ext.w	d4
	move.w	d4,d0
	add.w	d0,d0
	moveq	#0,d1
	move.w	$94E(a5,d0.w),d1
	lea	(a5,d1.l),a3		; its name
	move.w	d5,d0
	add.w	d0,d0
	moveq	#0,d1
	move.w	$969(a5,d0.w),d1
	lea	(a5,d1.l),a4		; its level
	lea	$A42(a5),a2		; "%s\nDamage: %s"
	lea	$8DA0(a5),a1
.fm:	move.b	(a2)+,d0
	beq.s	.fe
	cmp.b	#'%',d0
	bne.s	.fc
	addq.l	#1,a2
.fa:	move.b	(a3)+,(a1)+
	bne.s	.fa
	subq.l	#1,a1
	exg	a3,a4
	bra.s	.fm
.fc:	move.b	d0,(a1)+
	bra.s	.fm
.fe:	clr.b	(a1)
	bsr	.text
	move.b	$8DF0(a5),d4
	ext.w	d4
	move.b	$960(a5,d4.w),$8DF6(a5)
	move.w	d4,d0
	lsl.w	#2,d0
	move.w	$92A(a5,d0.w),d1
	add.w	$8DE6(a5),d1
	move.w	d1,$8DEC(a5)
	move.w	$92C(a5,d0.w),d1
	add.w	$8DE8(a5),d1
	move.w	d1,$8DEE(a5)
	bsr	.part
	clr.w	p_rest
	bsr	tm_save
	moveq	#0,d0
	move.b	#$A9,d0
	bsr	.line
	bsr	.part
	bsr	tm_image
	bra.s	.t
.off:	bsr	.part			; rubbed out
	move.w	#1,p_rest
	bsr	tm_save
	move.b	$2E16(a5),$9F0C(a5)
	bsr	.text
	move.b	$2E1C(a5),$9F0C(a5)
	moveq	#0,d0
	move.b	$2E16(a5),d0
	bsr	.line
	move.w	#2,$8DF2(a5)
.t:	tst.w	$8DEA(a5)
	seq	d0
	and.w	#1,d0
	move.w	d0,$8DEA(a5)
.f:	LEAVE
.text:	move.w	#$8DA0,d0
	move.w	#$9F02,d1
	move.w	$9F3A(a5),d2
	addq.w	#1,d2
	move.w	$9F3C(a5),d3
	addq.w	#7,d3
	moveq	#2,d4
	bra	txt_7597
.part:	move.w	#$9F36,p_desc		; the system's part : image [8DF6] of [A864] at 8DEC / 8DEE, buffer [926]
	clr.w	p_dclip
	move.l	$A864(a5),p_img
	moveq	#0,d0
	move.b	$8DF6(a5),d0
	ext.w	d0
	move.w	d0,p_idx
	move.w	$8DEC(a5),p_x
	move.w	$8DEE(a5),p_y
	move.l	$926(a5),p_buf
	rts
.line:	move.w	#$9F36,p_desc		; d0.w = colour : from (x0 + 0x24, y0 + 0x16) to 8DEC / 8DEE
	clr.w	p_dclip
	move.w	d0,p_col
	move.w	$9F3A(a5),d0
	add.w	#$24,d0
	move.w	d0,p_x
	move.w	$9F3C(a5),d0
	add.w	#$16,d0
	move.w	d0,p_y
	move.w	$8DEC(a5),p_x2
	move.w	$8DEE(a5),p_y2
	bra	tm_line

; 0x225d3 : left screen, mode 1 (weapons)
weapons_225d3:
	ENTER
	moveq	#0,d0
	bsr	screen_2211a
	move.w	#$83F,d0
	move.w	#$9F02,d1
	move.w	$9F3A(a5),d2
	move.w	$9F3C(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	move.w	#$9F36,p_desc
	clr.w	p_dclip
	move.w	$9F3A(a5),d0
	addq.w	#2,d0
	move.w	d0,p_x
	move.w	$9F3C(a5),d0
	addq.w	#5,d0
	move.w	d0,p_y
	move.w	d0,p_y2
	move.w	$9F3E(a5),d0
	subq.w	#2,d0
	move.w	d0,p_x2
	moveq	#0,d0
	move.b	$2E1C(a5),d0
	move.w	d0,p_col
	bsr	tm_line
	lea	txt_args,a1
	move.w	#$770,d1
	move.w	$6632(a5),d0
	cmp.w	#-1,d0
	beq.s	.a
	muls	#5,d0
	move.w	$C473(a5,d0.l),d0
	mulu	#$6F,d0
	move.w	$49DC(a5,d0.l),d1
.a:	and.l	#$ffff,d1
	move.l	d1,(a1)
	move.w	#$858,d0
	bsr	ch_ds
	bsr	txt_printf
	lea	txt_args,a1
	move.w	$6630(a5),d0
	move.w	#$770,d1
	cmp.w	#-1,d0
	beq.s	.b
	move.w	#$84E,d1
	cmp.w	#$80,d0
	beq.s	.b
	mulu	#$6F,d0
	move.w	$49DC(a5,d0.l),d1
.b:	and.l	#$ffff,d1
	move.l	d1,(a1)
	move.w	#$864,d0
	bsr	ch_ds
	bsr	txt_printf
	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$9F3A(a5),d1
	add.w	$64CE(a5,d0.w),d1
	move.w	d1,$8DE6(a5)
	move.w	$9F3C(a5),d1
	add.w	$64D0(a5,d0.w),d1
	move.w	d1,$8DE8(a5)
	move.w	#$9F36,p_desc
	move.l	$A864(a5),p_img
	moveq	#0,d0
	move.w	$8DE6(a5),d1
	move.w	$8DE8(a5),d2
	bsr	image_en
	lea	$C473(a5),a2		; weapons of the player
	moveq	#0,d4
.w:	move.b	$C472(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	ble.s	.f
	move.w	(a2),d0			; type
	sub.w	#$18,d0
	add.w	d0,d0
	move.b	4(a2),d1
	ext.w	d1
	add.w	d1,d0
	addq.w	#1,d0			; image
	move.w	2(a2),d3		; slot
	lsl.w	#2,d3
	move.w	$8DE6(a5),d1
	add.w	$6452(a5,d3.w),d1
	move.w	$8DE8(a5),d2
	add.w	$6454(a5,d3.w),d2
	move.w	#$9F36,p_desc
	move.l	$A864(a5),p_img
	bsr	image_en
	addq.w	#1,d4
	addq.l	#5,a2
	bra.s	.w
.f:	LEAVE

; 0x24a1f : screens of the cockpit (0 : left, context 9F02 ; 1 : right, 9F24)
screens_24a1f:
	bsr	screens_left
.d:	move.w	#$9F24,TX_CTX(a5)
	moveq	#1,d0
	bsr	screen_22178
	move.l	d0,-(sp)
	moveq	#1,d0
	bsr	F_22029
	move.l	(sp)+,d1
	cmp.w	#3,d0
	bne.s	.e
	tst.w	d1
	beq.s	.e1
	bsr	target_25480
	bra.s	.g
.e1:	bsr	target_2575d
	bra.s	.g
.e:	tst.w	d0
	bne.s	.e0
	moveq	#1,d0			; (mode 0 : damaged, the noise)
	bsr	scr_249ca
	bra	.g
.e0:	cmp.w	#5,d0
	bne.s	.e5
	tst.w	d1
	beq.s	.e6
	bsr	nav_2288d
	bra.s	.g
.e6:	bsr	nav_22e95
	bra.s	.g
.e5:	cmp.w	#4,d0			; the radio (radio.i)
	bne.s	.e7
	tst.w	d1
	beq.s	.e8
	bsr	rd_25e36
	bra.s	.g
.e8:	bsr	rd_25dc4
	bra.s	.g
.e7:	cmp.w	#6,d0			; the face of the radio message (cockpit.i)
	bne.s	.g
	bsr	face_2486d
.g:	moveq	#1,d0
	bsr	F_22029
	tst.w	d0
	beq.s	.h
	cmp.w	#6,d0
	bne.s	.h2
.h:	clr.l	$8D3A(a5)
	bra.s	.i
.h2:	lea	$8D2F(a5),a0
	bsr	msg_21b55
.i:	tst.w	$3077(a5)
	beq.s	.f
	tst.l	$A88C(a5)
	beq.s	.f
	bsr	hands_2435d
.f:	rts

; left screen of 0x24a1f (context 9F02 ; screens_part)
screens_left:
	move.w	#$9F02,TX_CTX(a5)
	moveq	#0,d0
	bsr	screen_22178
	move.l	d0,-(sp)
	moveq	#0,d0
	bsr	F_22029
	move.l	(sp)+,d1
	cmp.w	#1,d0
	bne.s	.a
	tst.w	d1
	beq.s	.b
	bsr	weapons_225d3
	bra.s	.b
.a:	tst.w	d0
	bne.s	.a2
	moveq	#0,d0			; (mode 0 : damaged, the noise)
	bsr	scr_249ca
	bra.s	.b
.a2:	cmp.w	#2,d0			; D : the damage report
	bne.s	.a8
	tst.w	d1
	beq.s	.a3
	bsr	dmg_25100
	bra.s	.b
.a3:	bsr	dmg_2523f
	bra.s	.b
.a8:					; (mode 8 : the original's "INFO DISPLAY", 0x439b0 : set by its
					;  debugging keys, B6 : never on the Falcon)
.b:	moveq	#0,d0
	bsr	F_22029
	tst.w	d0
	bne.s	.c
	clr.l	$8D2B(a5)
	rts
.c:	lea	$8D20(a5),a0
	bsr	msg_21b55
	rts

	ifd	RIGHT_EVERY
; -DRIGHT_EVERY=n (with INSTR_HALF, on the 68030 : instr_half) : in the instruments' frames, the right screen
; (target, navigation, radio : its texts) drawn one in n ; the others : the left screen, what the right one
; changes in the game (right_logic, as for a turn without a frame), the hands. The radar and the rest drawn.
screens_part:
	tst.b	instr_half
	beq	screens_24a1f
	addq.b	#1,rs_phase
	cmp.b	#RIGHT_EVERY,rs_phase
	blo.s	.k
	clr.b	rs_phase
	bra	screens_24a1f
.k:	bsr	screens_left
	bsr	right_logic
	tst.w	$3077(a5)
	beq.s	.f
	tst.l	$A88C(a5)
	beq.s	.f
	bsr	hands_2435d
.f:	rts
	section	bss
rs_phase:	ds.b	1
	even
	section	text
	endc

; --- cursor of the messages, miscellaneous ----------------------------------------------------------
; 0x2472c
messages_2472c:
	cmp.w	#$7FFF,$767(a5)
	bne.s	.a
	clr.w	$767(a5)
.a:	cmp.w	#8,$767(a5)
	blt.s	.b
	clr.l	$763(a5)		; (over : the animation's block freed, 0x70c4 ; the next cracks at once)
	rts
.b:	tst.w	$767(a5)
	bne.s	.c
	move.l	d4,-(sp)
	move.w	$8D3E(a5),d4		; (pan : 2 x / 5)
	add.w	d4,d4
	ext.l	d4
	divs.w	#5,d4
	SFX	#$5ee,#0,#$7f,d4,#3,#1
	move.l	(sp)+,d4
.c:	addq.w	#1,$767(a5)
	cmp.w	#3,$767(a5)
	bne.s	.c3
	bsr	crack_24660
.c3:
	cmp.w	#8,$767(a5)
	bge.s	.f
	tst.l	$763(a5)
	beq.s	.f
	tst.l	$75F(a5)
	beq.s	.f
	bsr	cursor_msg_params
	clr.w	p_rest
	bsr	tm_save
	bsr	tm_image
	st	$712(a5)
.f:	rts

; 0x247fe (disp_arg = si, 0-3 at random ; a hit of more than 1) : a crack of the cockpit : once each (8CB2 + 2 si),
; in the cockpit's view of the campaign (6624 = 0, 3077 = 0) : 8D8C = si ; without its animation (763 : with EMS,
; the 68040 / 68060) : the cracks drawn at once (0x245c7) ; else, none animating : its place (7B8 / 7BA + 0x10
; cockpit + 4 si : 8D3E, 8D40), the animation from its start (767 = 0x7FFF).
disp_247fe:
	move.l	disp_arg,d0
	tst.w	$6624(a5)
	bne.s	.f
	tst.w	$3077(a5)
	bne.s	.f
	move.w	d0,d1
	add.w	d1,d1
	tst.w	$8CB2(a5,d1.w)
	bne.s	.f
	move.w	#1,$8CB2(a5,d1.w)
	move.w	d0,$8D8C(a5)
	tst.l	$763(a5)
	beq	lights_245c7
	cmp.w	#8,$767(a5)		; (one animating : 0x215d3)
	blt.s	.f
	move.b	$BFF4(a5),d1
	ext.w	d1
	lsl.w	#4,d1
	lsl.w	#2,d0
	add.w	d0,d1
	move.w	$7B8(a5,d1.w),$8D3E(a5)
	move.w	$7BA(a5,d1.w),$8D40(a5)
	move.w	#$7FFF,$767(a5)
.f:	rts

; 0x24660 : frame 3 of the crack's animation : the crack (image 8D8C of block 4 of the cockpit's file) drawn at
; 8D3E / 8D40 on the screen, and in the hands' buffer 9F14 (with them : A88C ; minus A982 / A984)
crack_24660:
	movem.l	d0-d2/a0-a1,-(sp)
	move.b	$9D64(a5),d0
	ext.w	d0
	handle	d0,#4,d1
	move.l	d1,p_img
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$8D8C(a5),d0
	move.w	$8D3E(a5),d1
	move.w	$8D40(a5),d2
	bsr	image_en
	tst.l	$A88C(a5)
	beq.s	.f
	move.w	#$9F14,p_desc
	clr.w	p_dclip
	move.w	$8D8C(a5),d0
	move.w	$8D3E(a5),d1
	sub.w	$A982(a5),d1
	move.w	$8D40(a5),d2
	sub.w	$A984(a5),d2
	bsr	image_en
.f:	movem.l	(sp)+,d0-d2/a0-a1
	rts

; 0x224e6 : weapon leaving on the weapons screen (76D : image in [A864])
weapon_224e6:
	cmp.b	#-1,$76D(a5)
	beq	.f
	moveq	#0,d1			; see
	tst.w	$6624(a5)
	bne.s	.v
	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne.s	.v
	moveq	#1,d1
.v:	move.w	d1,-(sp)
	move.w	#$9F36,p_desc
	clr.w	p_dclip
	move.w	$8CC2(a5),p_x
	move.w	$8CC4(a5),p_y
	move.l	$A864(a5),p_img
	move.b	$76D(a5),d0
	ext.w	d0
	move.w	d0,p_idx
	move.l	$769(a5),d0		; (769 and 76B : words of the DGROUP)
	swap	d0
	move.l	d0,p_buf
	tst.b	$76F(a5)
	beq.s	.a
	move.w	#1,p_rest
	bsr	tm_save
	clr.w	p_rest
.a:	move.w	$9F3C(a5),d0
	sub.w	#10,d0
	cmp.w	$8CC4(a5),d0
	bge.s	.over
	move.w	$8CC4(a5),d0
	cmp.w	$9F40(a5),d0
	bge.s	.over
	move.b	$76E(a5),d0
	ext.w	d0
	cmp.w	#$21,$8D9E(a5)
	beq.s	.b
	neg.w	d0
.b:	add.w	d0,$8CC4(a5)
	addq.b	#1,$76E(a5)
	tst.w	(sp)
	beq.s	.c
	move.w	$8CC4(a5),p_y
	bsr	tm_save
	bsr	tm_image
.c:	move.w	(sp)+,d0
	move.b	d0,$76F(a5)
	rts
.over:	addq.l	#2,sp
	st	$76D(a5)
.f:	rts

; (measure, -DPROF_SUB : 200 Hz ticks of each part of 0x24bba in sub_prof, printed by mesurer)
SUBP	macro
	ifd	PROF_SUB
	move.l	$4ba.w,-(sp)
	endc
	bsr	\1
	ifd	PROF_SUB
	move.l	d0,-(sp)
	move.l	$4ba.w,d0
	sub.l	4(sp),d0
	add.l	d0,sub_prof+4*\2
	move.l	(sp)+,d0
	addq.l	#4,sp
	endc
	endm
	ifd	PROF_SUB
	section	bss
sub_prof:	ds.l	16
	section	text
	endc
	section	bss
ems_on:		ds.b	1		; 1 : the features of a PC with EMS (faces of the radio : AE0, the pilot's
					;  hands) : an accelerated machine, machine_full (flight_game.s ; -DEMS_ON : always)
	even
	section	text
	ifd	INSTR_HALF
	section	bss
instr_half:	ds.b	1		; 1 : the instruments one frame in two (68030)
ih_phase:	ds.b	1
rb_phase:	ds.b	1		; (radar_231de : the target's point on / off with instr_half)
	even
	section	text
	endc

; 0x24bba : instruments, at each turn of the flight loop (0x6ee3)
disp_24bba:
	ifd	INSTR_HALF		; (-DINSTR_HALF, 68030 : one drawn frame in two, only what changes the
	tst.b	instr_half		;  state of the game : disp_24bba_logic, as for a turn without a
	beq.s	.d			;  frame ; the instruments then show the previous frame's values ;
	ifd	INSTR_EVERY		;  -DINSTR_EVERY=n : one in n)
	addq.b	#1,ih_phase
	cmp.b	#INSTR_EVERY,ih_phase
	blo	disp_24bba_logic
	clr.b	ih_phase
	else
	not.b	ih_phase
	beq	disp_24bba_logic
	endc
.d:
	endc
	SUBP	target_240b1,0
	move.w	si_6e29,d0
	SUBP	failures_2deda,1
	move.b	NAV_N(a5),d1		; one navigation point per turn (C0B8 modulo their number)
	ext.w	d1
	beq.s	.n0
	move.w	$C0B8(a5),d0
	ext.l	d0
	divs	d1,d0
	swap	d0
	SUBP	nav_22d87,2
.n0:	tst.w	$6624(a5)
	bne	.a
	SUBP	disp_23dcc,3		; (0x246e6)
	SUBP	gauges_21e3e,4
	SUBP	light_24217,5
	SUBP	radar_231de,6
	SUBP	speeds_221fa,7
	ifd	RIGHT_EVERY
	SUBP	screens_part,8
	else
	SUBP	screens_24a1f,8
	endc
	SUBP	hands_243cc,9
	SUBP	gauges_21f2b,10
	SUBP	lights_21d42,11
	SUBP	messages_2472c,12
	tst.w	$AC(a5)			; (0x2449b : campaign)
	bne	.a
	tst.w	$3077(a5)
	bne	.a
	SUBP	com_2449b,13
.a:	SUBP	weapon_224e6,14
	SUBP	end_249ea,15
	rts

; Turn without a frame (disp_skip : catching up of VOL.PRG) : from 0x24bba, only what changes the state of
; the game (world.py, instruments.F_24bba_logic) : target, damage, navigation points, and in the cockpit
; view : alarm, distance of the radar (0x230d2), following of the chosen point (right screen already in
; mode 5), light AUTO, communications ; end of mission.
disp_24bba_logic:
	bsr	target_240b1
	move.w	si_6e29,d0
	bsr	failures_2deda
	move.b	NAV_N(a5),d1
	ext.w	d1
	beq.s	.n0
	move.w	$C0B8(a5),d0
	ext.l	d0
	divs	d1,d0
	swap	d0
	bsr	nav_22d87
.n0:	tst.w	$6624(a5)
	bne	.a
	bsr	alarm
	bsr	right_logic
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#4,d0
	swap	d0
	tst.w	d0
	bne.s	.c
	bsr	auto_21c4e
	move.b	d0,$8D92(a5)
.c:	tst.w	$AC(a5)
	bne.s	.a
	tst.w	$3077(a5)
	bne.s	.a
	bsr	com_2449b
.a:	bra	end_249ea

; the right screen's part of a turn without a frame (disp_24bba_logic ; screens_part) : following of the
; chosen point (mode 5), distance of the radar, the radio's menu, the face
right_logic:
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	bne.s	.b
	moveq	#1,d0
	bsr	F_230d2
	cmp.w	#5,$CA48(a5)
	bne.s	.b
	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22e38
	tst.w	d0
	beq.s	.b0
	bsr	nav_22a5f
	clr.w	$CA48(a5)
	bra.s	.b
.b0:	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22d87
.b:	moveq	#1,d0			; (the radio's menu refreshed)
	bsr	F_22029
	cmp.w	#4,d0
	bne.s	.b1
	cmp.w	#4,$CA48(a5)
	bne.s	.b1
	bsr	rd_25dc4
.b1:	moveq	#1,d0			; (the face : its random draw, its end)
	bsr	F_22029
	cmp.w	#6,d0
	bne.s	.b2
	bsr	face_2486d
.b2:	rts

; --- navigation points (0x22d87 : one per turn) --------------------------------------------------
; d0.w = n : position (0x22b25), seen closer than 16 000 if its ship is on screen (0x22d18 : bit
; 4 of D25E), arrival (0x22d4f : 6 000 for a ship of type 3 or 4, else 1 500 ; not modelled)
nav_22d87:
	ENTER_L 12
	move.w	d0,d4			; n
	bsr	F_22b25
	move.w	d0,d5			; j (1, 0 or -1 : return value of 0x460dc, taken for an object)
	move.w	d4,d6
	mulu	#$19,d6
	move.b	$D25E(a5,d6.l),d0
	and.b	#5,d0
	cmp.b	#5,d0
	bne.s	.a
	move.b	$660D(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	bne	.f
.a:	lea	$D263(a5,d6.l),a0
	lea	O_POS(a5),a1
	lea	-12(a6),a2
	moveq	#3-1,d1
.v:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.v
	lea	-12(a6),a0
	bsr	m_long
	bsr	en_word
	move.w	d0,d7			; d
	btst	#2,$D25E(a5,d6.l)
	bne.s	.b
	cmp.w	#$3E80,d7
	bge.s	.b
	cmp.w	#-1,d5
	beq.s	.seen
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#NO_SCREEN,O_SCREEN_X(a5,d0.w)
	beq.s	.b
.seen:	or.b	#4,$D25E(a5,d6.l)
.b:	move.w	$D25B(a5,d6.l),d0	; ship (types 1 to 4 : 0x22fc2) ?
	beq.s	.w
	cmp.w	#4,d0
	bhi.s	.w
	cmp.w	#-1,d5
	beq.s	.f
	bra.s	.arr
.w:	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	muls	#$4D,d0
	cmp.b	#1,$689A(a5,d0.l)
	blt.s	.f
.arr:	move.w	#$5DC,d0
	move.w	$D25B(a5,d6.l),d1
	cmp.w	#3,d1
	beq.s	.g
	cmp.w	#4,d1
	bne.s	.h
.g:	move.w	#$1770,d0
.h:	cmp.w	d7,d0
	ble.s	.f
	move.w	d4,d0
	moveq	#0,d1
	bsr	nav_22bb7
.f:	LEAVE_L

; 0x22b64 -> d0 : a ship 0-9 in flight (type >= 12) in mode 10 (AE4C) whose point (C8AE) is not
; beyond the current point of the list (C684) ; 0x22b9c : or the player in mode 1
nav_22b9c:
	cmp.w	#1,$AE4C(a5)
	beq.s	.o
	moveq	#0,d1
	moveq	#0,d0
.l:	cmp.w	#$C,I_TYPE(a5,d1.w)
	blt.s	.n
	cmp.w	#$A,$AE4C(a5,d1.w)
	bne.s	.n
	move.w	d1,d0
	lsr.w	#1,d0
	move.b	$C8AE(a5,d0.w),d0
	cmp.b	$C684(a5),d0
	ble.s	.o
.n:	addq.w	#2,d1
	cmp.w	#20,d1
	blt.s	.l
	moveq	#0,d0
	rts
.o:	moveq	#1,d0
	rts

; 0x22a5f -> d0 : next point of the list (C684 + 1) ; after three turns of the list without a valid
; point : back to the first one (C684 = 0, 660D = C462) ; 1 if a point was found
nav_22a5f:
	move.l	d4,-(sp)
	moveq	#0,d4
.l:	cmp.w	#3,d4
	bge.s	.t
	move.b	$C684(a5),d0
	ext.w	d0
	addq.w	#1,d0
	bsr	F_229d5
	tst.w	d0
	bne.s	.t
	tst.b	$C684(a5)
	bne.s	.l
	addq.w	#1,d4
	bra.s	.l
.t:	moveq	#1,d0
	cmp.w	#3,d4
	blt.s	.f
	clr.b	$C684(a5)
	move.b	$C462(a5),$660D(a5)
	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; 0x22ab4 : objective reached : first point of the list (C462) neither to skip nor already visited ; at the end
; of the list : the first one, then the next valid one (0x22a5f) ; right screen to redraw
nav_22ab4:
	moveq	#0,d0
	bsr	F_229d5
.l:	move.b	$C684(a5),d0
	ext.w	d0
	bsr	F_229d5
	tst.w	d0
	beq.s	.s
	move.b	$C684(a5),d0
	ext.w	d0
	move.b	$C462(a5,d0.w),d0
	ext.w	d0
	mulu	#$19,d0
	btst	#0,$D25E(a5,d0.l)
	beq.s	.b
.s:	addq.b	#1,$C684(a5)
	bsr.s	.over
	bne.s	.l
.b:	bsr.s	.over
	bne.s	.r
	moveq	#0,d0
	bsr	F_229d5
	bsr	nav_22a5f
.r:	clr.w	$CA48(a5)		; (0x221a9 (1))
	rts
.over:	move.b	$C684(a5),d0		; -> Z : at the end of the list
	cmp.b	NAV_N(a5),d0
	bge.s	.z
	ext.w	d0
	cmp.b	#-1,$C462(a5,d0.w)
	beq.s	.z
	moveq	#1,d0
	rts
.z:	moveq	#0,d0
	rts

; 0x22bb7 : d0.w = n, d1.w = force : arrival at point n. Chosen point (660D) : "Objective Reached"
; (or "Already Visited"), next objective (0x22ab4) ; unless a ship of the group (D3E6) is waiting
; (0x22b9c) and the point has another one : "Wait for <class>" (type 1 : nothing if its ship
; 0x6EA6 is in state 1). Point of another type than 1, not chosen or reached : visited (bit 1 of
; D25E) ; radio message 6 of its ship if it belongs to the group and was not yet visited.
nav_22bb7:
	ENTER
	move.w	d0,d4			; n
	move.w	d1,a4			; force
	move.w	d4,d6
	mulu	#$19,d6			; r
	move.w	$D3E6(a5),d0
	bsr	F_45353
	move.w	d0,d5			; di
	moveq	#0,d7			; (bit 0 : other ; bit 1 : continuation)
	move.b	$660D(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	beq.s	.choisi
	moveq	#1,d7
	bra	.v
.choisi:
	tst.w	a4
	bne.s	.msg
	bsr	nav_22b9c
	tst.w	d0
	beq.s	.msg
	cmp.w	#-1,d5
	beq.s	.msg
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	cmp.w	$D3E6(a5),d0
	bne.s	.att
.msg:	move.w	#$8F6,d0		; Objective Reached
	btst	#0,$D25E(a5,d6.l)
	beq.s	.m1
	move.w	#$8E6,d0		; Already Visited
.m1:	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#4,d3
	bsr	msg_21bac
	moveq	#3,d7
	bra.s	.v
.att:	cmp.w	#1,$D25B(a5,d6.l)
	bne.s	.w
	move.w	$D3E6(a5),d0
	mulu	#$2A,d0
	cmp.b	#1,$6EA6(a5,d0.l)
	beq.s	.v
.w:	moveq	#0,d0			; "Wait for " + name of the class of ship di
	move.w	$779(a5),d0
	lea	(a5,d0.l),a1
	lea	.wait(pc),a0
.c1:	move.b	(a0)+,(a1)+
	bne.s	.c1
	subq.l	#1,a1
	move.w	d5,d0
	add.w	d0,d0
	move.w	I_CLASS(a5,d0.w),d0
	mulu	#$6F,d0
	moveq	#0,d1
	move.w	$49DC(a5,d0.l),d1
	lea	(a5,d1.l),a0
.c2:	move.b	(a0)+,(a1)+
	bne.s	.c2
	move.w	$779(a5),d0
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#4,d3
	bsr	msg_21bac
.v:	cmp.w	#1,$D25B(a5,d6.l)
	beq.s	.s
	btst	#0,d7
	beq.s	.s
	btst	#0,$D25E(a5,d6.l)
	bne.s	.vis
	cmp.w	#-1,d5
	beq.s	.vis
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	cmp.w	$D3E6(a5),d0
	bne.s	.vis
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#8,I_CLASS(a5,d0.w)
	beq.s	.vis
	move.w	d5,d0
	moveq	#6,d1
	bsr	F_24410
.vis:	or.b	#1,$D25E(a5,d6.l)
.s:	btst	#1,d7
	beq.s	.f
	bsr	nav_22ab4
.f:	LEAVE
.wait:	dc.b	"Wait for ",0
	even

; --- navigation screen (mode 5 of the right screen) ---------------------------------------------
; d0.w = n -> d0.w : name of the point (NONE beyond the table, UNKNOWN : text in '?' not yet seen)
nav_22848:
	move.b	NAV_N(a5),d1
	ext.w	d1
	cmp.w	d0,d1
	bgt.s	.a
	move.w	#$87D,d0
	rts
.a:	move.w	d0,d1
	mulu	#$19,d1
	moveq	#0,d2
	move.w	$D261(a5,d1.l),d2
	cmp.b	#$3F,(a5,d2.l)
	bne.s	.n
	btst	#2,$D25E(a5,d1.l)
	bne.s	.n
	move.w	#$882,d0
	rts
.n:	move.w	$D25F(a5,d1.l),d0
	rts

; 0x227e5 : distance to the point (field 0) : "n km" (C686 > 0) or CALCULATING ; 775 = C686
nav_227e5:
	move.l	$C686(a5),d0
	ble.s	.c
	bsr	disp_ld			; (a0 = string)
	lea	I_BUFFER(a5),a1
.cp:	move.b	(a0)+,(a1)+
	bne.s	.cp
	subq.l	#1,a1
	move.b	#' ',(a1)+
	move.b	#'k',(a1)+
	move.b	#'m',(a1)+
	clr.b	(a1)
	moveq	#0,d0
	move.w	#I_BUFFER,d1
	bsr	field
	bra.s	.s
.c:	moveq	#0,d0
	move.w	#$86D,d1
	bsr	field
.s:	move.l	$C686(a5),$775(a5)
	rts

; 0x2288d : right screen, mode 5 : COMP NAVIGATION, destination, distance (field 0), (N)ew
; Objective
nav_2288d:
	ENTER
	move.w	#$88A,d0
	move.w	#$9F24,d1
	move.w	$9F4E(a5),d2
	move.w	$9F50(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22848
	and.l	#$ffff,d0
	move.l	d0,txt_args
	move.w	#$89A,d0
	bsr	ch_ds
	bsr	txt_printf
	move.w	#$8AD,d0
	bsr	ch_ds
	bsr	txt_printf
	moveq	#0,d0
	move.w	#$9F24,d1
	bsr	field_21838
	move.w	#$8B8,d0
	bsr	ch_ds
	bsr	txt_printf
	bsr	nav_227e5
	LEAVE

; d0.w = n -> d0 = 1 if point n is a lost ship (types 2, 3 : record +0x26 not zero ; 4 :
; +0x26 = 3) (0x22e38)
nav_22e38:
	mulu	#$19,d0
	move.b	$D25D(a5,d0.l),d1
	ext.w	d1
	muls	#$2A,d1
	move.b	$6EA6(a5,d1.l),d1
	move.w	$D25B(a5,d0.l),d2
	cmp.w	#2,d2
	beq.s	.v
	cmp.w	#3,d2
	beq.s	.v
	cmp.w	#4,d2
	bne.s	.non
	cmp.b	#3,d1
	bne.s	.non
	bra.s	.aye
.v:	tst.b	d1
	beq.s	.non
.aye:	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts

; 0x22e95 : update of the navigation screen : chosen point followed (0x22d87), distance
; redrawn when it changes
nav_22e95:
	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22e38
	tst.w	d0
	beq.s	.s
	bsr	nav_22a5f
	clr.w	$CA48(a5)
	bra.s	.d
.s:	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22d87
.d:	move.l	$775(a5),d0
	cmp.l	$C686(a5),d0
	beq.s	.f
	bsr	nav_227e5
.f:	rts

; --- communications, end of mission (campaign) -------------------------------------------------------
; 0x2449b : waiting radio messages (D236 + k) said ; rarely (1 in 5 000), an enemy in combat
; (modes 4, 6 ; named pilot, or 1 time in 5) prepares one (2, 3)
com_2449b:
	move.l	d4,-(sp)
	moveq	#1,d4
.l:	tst.w	$8D96(a5)
	bgt.s	.ins
	cmp.w	#9,d4
	bgt.s	.ins
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.n
	cmp.b	#-1,$D236(a5,d4.w)
	beq.s	.n
	bsr	com_2498d
	st	$D236(a5,d4.w)
.n:	addq.w	#1,d4
	bra.s	.l
.ins:	move.w	#$1388,d0
	bsr	m_random
	cmp.w	#$1386,d0
	ble.s	.f
	moveq	#1,d4
.i:	cmp.w	#-1,$B04(a5)
	bne.s	.f
	cmp.w	#9,d4
	bgt.s	.f
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.in
	cmp.w	#1,C_TEAM(a5,d0.w)
	bne.s	.in
	move.w	O_MODE(a5,d0.w),d1
	cmp.w	#6,d1
	beq.s	.m
	cmp.w	#4,d1
	bne.s	.in
.m:	cmp.b	#-1,$D1A2(a5,d4.w)
	bne.s	.d
	moveq	#100,d0
	bsr	m_random
	cmp.w	#$14,d0
	bge.s	.in
.d:	moveq	#2,d0
	bsr	m_random
	addq.w	#2,d0
	move.b	d0,$D236(a5,d4.w)
	bra.s	.f
.in:	addq.w	#1,d4
	bra.s	.i
.f:	move.l	(sp)+,d4
	rts

; 0x2498d : radio message of ship d4 shown (0x26230) if the right screen
; is not in mode 4, outside TrainSim and launch, cockpit view, no message in progress
com_2498d:
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	beq.s	.f
	tst.w	$3077(a5)
	bne.s	.f
	tst.w	$AC(a5)
	bne.s	.f
	tst.w	$6624(a5)
	bne.s	.f
	tst.w	$8D96(a5)
	bgt.s	.f
	move.w	d4,d0
	move.b	$D236(a5,d4.w),d1
	ext.w	d1
	bra	radio_26230
.f:	rts

; 0x249ea : campaign : the ship of record 8CF4 (carrier) lost and no more enemy closer
; than 30 000 to the player : end of the flight (AE = 3)
end_249ea:
	tst.w	$3077(a5)
	bne.s	.f
	move.w	$8CF4(a5),d0
	muls	#$2A,d0
	cmp.b	#3,$6EA6(a5,d0.l)
	bne.s	.f
	moveq	#0,d0
	move.w	#$7530,d1
	bsr	F_45afa
	tst.w	d0
	bne.s	.f
	move.w	#3,$AE(a5)
.f:	rts

	section	bss
dmg_buf:	ds.b	24		; "%d Unit%c Damaged" (the original : on its stack)
jg_cells:	ds.b	JG_N*JG_T	; (jg_image)
jg_owner:	ds.l	1		; cell drawing (0 : none)
fc_y1:		ds.w	1		; (field : y1 of the box)
jg_bx0:		ds.w	1		; box of the cells (jg_dirty ; empty : jg_clear)
jg_by0:		ds.w	1
jg_bx1:		ds.w	1
jg_by1:		ds.w	1
si_6e29:	ds.w	1		; register si of 0x6e29 : [8501] before the loop (read by 0x2deda)
	section	text
