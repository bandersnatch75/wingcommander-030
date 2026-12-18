; departure.i - display of the start of a stage in 68030 : screen and text contexts set at
; the start of the game (init_screen : 0x3fd1b, cursor 0xe3cb), loading of the cockpit (0x3f068 : images,
; table of the views, descriptors, contexts, fields, buffers), cockpit on screen (0x3ea73), colours
; (0x3e9f7) ; boundaries the Falcon's way (world.py : handles, near heap in the DGROUP,
; far heap, buffer of the view). pc_word : PC word at any address of the DGROUP (map).
; To the pixel like the model (cockpit.py, instruments.py, world.py). To include after
; instruments.i.

TM_SEG		equ	$3DD4		; ([7A4C] : segment of the driver TM.DRV, like world.py)

	section	text

; --- boundaries -------------------------------------------------------------------------------------
; near heap : d0.w = bytes -> d0.w = address in the DGROUP
alloc_near:
	move.w	disp_near,d1
	addq.w	#3,d0
	add.w	d1,d0
	and.w	#-2,d0
	move.w	d0,disp_near
	move.w	d1,d0
	rts

; far heap : d0.w = bytes -> d0.l = far pointer (segment : 0)
alloc_far:
	move.w	disp_far,d1
	add.w	#15,d0
	lsr.w	#4,d0
	add.w	d1,d0
	move.w	d0,disp_far
	move.w	d1,d0
	swap	d0
	clr.w	d0
	rts

; 0xdc35 : buffer of the view (descriptor A812, clipping already set) : segment VIEW_SEG, table of the
; lines TABLE_VIEW (STEP bytes per line), filled with the background
alloc_view:
	lea	C_VIEW(a5),a0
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
	move.w	#C_VIEW,p_desc
	clr.w	p_dclip
	bsr	col_bg
	bra	tm_fill

; size of the save of image d0.w of block d1.l (0xd2c2) -> d0.l
size_image:
	move.l	d2,-(sp)
	exg	d0,d1
	bsr	image_addr		; (d1 = index)
	beq.s	.nm
	move.w	(a0),d0			; width = right + left + 1, + 3 below 12
	add.w	2(a0),d0
	addq.w	#1,d0
	cmp.w	#$C,d0
	bhs.s	.a
	addq.w	#3,d0
.a:	move.w	4(a0),d1
	add.w	6(a0),d1
	addq.w	#1,d1
	mulu	d1,d0
	move.l	(sp)+,d2
	rts
.nm:	move.l	(sp)+,d2
	DATAERR	100

; --- text contexts -----------------------------------------------------------------------------------
; 0x74e5 : context d0.w, font d1.w (block of file 0, kept at 9EB4 + 4 n), colours d2.b, d3.b
ctx_74e5:
	and.l	#$ffff,d0
	lea	(a5,d0.l),a1
	move.w	d1,d0
	lsl.w	#2,d0
	lea	$9EB4(a5,d0.w),a0
	tst.l	(a0)
	bne.s	.a
	handle	#0,d1,d0
	move.l	d0,(a0)
.a:	move.l	(a0),6(a1)
	move.b	d2,$a(a1)
	move.b	d3,$b(a1)
	move.l	a1,d0
	sub.l	a5,d0
	move.w	d0,TX_CTX(a5)
	rts

; 0x3fd1b : contexts of the start (A890 : whole screen ; 9EE6 : texts of the view), screen cleared
init_3fd1b:
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	lea	C_SCREEN(a5),a0
	lea	$A83C(a5),a1
	moveq	#4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	move.w	#$A83C,$A890(a5)
	move.w	#$A8A6,$A89C(a5)
	move.w	#$A890,d0
	moveq	#1,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#C_VIEW,$9EE6(a5)
	move.w	#$A8A6,$9EF2(a5)
	move.b	#2,$9EF6(a5)
	move.w	#$9EE6,d0
	moveq	#1,d1
	move.b	$2E1A(a5),d2
	moveq	#-1,d3
	bra	ctx_74e5

; 0xe3cb : mouse cursor (image : block 0 of ARROW.VGA, file 14), buffer the size of the
; largest of its images, image 1 at rest
init_e3cb:
	movem.l	d4-d5,-(sp)
	handle	#14,#0,d0
	move.l	d0,$84F7(a5)
	bsr	far_addr
	move.l	(a0),d4			; number of images
	moveq	#0,d5			; largest size
.i:	subq.l	#1,d4
	bmi.s	.a
	move.w	d4,d0
	move.l	$84F7(a5),d1
	bsr	size_image
	cmp.l	d5,d0
	bls.s	.i
	move.l	d0,d5
	bra.s	.i
.a:	move.w	d5,d0
	bsr	alloc_far
	move.l	d0,$84FD(a5)
	move.w	#1,$84FB(a5)
	movem.l	(sp)+,d4-d5
	rts

; Screen of the game at the start (world.init_screen) : descriptor 9EA2 (screen 320 x 200, table of the
; lines TABLE_VGA), [7A4C], text contexts, cursor ; near and far heaps.
init_screen:
	move.w	#HEAP_NEAR,disp_near
	move.w	#HEAP_FAR,disp_far
	lea	TABLE_VGA(a5),a0
	moveq	#0,d0
	move.w	#200-1,d1
.t:	move.w	d0,(a0)+
	add.w	#STEP,d0
	dbra	d1,.t
	lea	C_SCREEN(a5),a0
	move.w	#$A000,(a0)+
	move.w	#TABLE_VGA,(a0)+
	clr.l	(a0)+
	move.w	#319,(a0)+
	move.w	#199,(a0)+
	clr.l	(a0)
	move.w	#TM_SEG,$7A4C(a5)
	bsr	init_3fd1b
	bsr	init_e3cb
	move.w	disp_near,heap_near0	; (the heaps' marks : given back at each cockpit, disp_3f068)
	move.w	disp_far,heap_far0
	rts

; --- loading of the cockpit (0x3f068) ----------------------------------------------------------------
; 0x3efc2 : left screens (9F36, context 9F02, mode 1) and right screens (9F4A, 9F24, mode 3 / 5)
screens_3efc2:
	lea	C_SCREEN(a5),a0
	lea	$9F4A(a5),a1
	moveq	#4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	lea	$9F4A(a5),a0
	lea	$9F36(a5),a1
	moveq	#4-1,d0
.d:	move.l	(a0)+,(a1)+
	dbra	d0,.d
	move.w	#$9F02,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#$9F36,$9F02(a5)
	move.w	#$A8A6,$9F0E(a5)
	moveq	#0,d0
	moveq	#1,d1
	bsr	f_22048
	clr.w	$CA46(a5)
	move.w	#$9F24,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#$9F4A,$9F24(a5)
	move.w	#$A8A6,$9F30(a5)
	moveq	#1,d0
	moveq	#5,d1
	tst.w	$3077(a5)
	beq.s	.m
	moveq	#3,d1
.m:	bsr	f_22048
	clr.w	$CA48(a5)
	rts

; largest save size of the images d0.w (first) to d1.w (last) of block d2.l ;
; a0 : table of the indices (0 : sequence d0..d1) -> d0.l
max_sizes:
	rts

; 0x3f068 : cockpit of class d0.w
disp_3f068:
	ENTER
	move.w	d0,d4
	cmp.w	#DRAL_CLASS,d4		; (SM2, 0x3ef53 : the captured Dralthi : cockpit 5)
	bne.s	.k
	moveq	#DRAL_COCKPIT,d4
.k:	bsr	dral_tables		; (BFF4 set by the TrainSim : cockpit 4's entries back, dralthi.i)
	cmp.w	#1,$2E10(a5)
	bne.s	.a
	cmp.b	$BFF4(a5),d4
	beq	.f
	bsr	F_3f459			; (another cockpit loaded : freed first)
.a:	move.w	#1,$2E10(a5)
	ifnd	HEAP_LEAK		; (the heaps as init_screen left them : the original frees with the cockpit,
	move.w	heap_near0,disp_near	;  F_3f459, what it allocates here and the radio's texts ; the capsule's table
	move.w	heap_far0,disp_far	;  of an ejection too. Without it (1.0.10 and before, -DHEAP_LEAK) : the
	endc				;  Hornet's table of the views takes $EC2 bytes of the near heap at each
					;  mission, the third one of a launch past $FFFF : each next one copied a
					;  little further into the DGROUP, over the game's data)
	move.b	d4,$BFF4(a5)
	bsr	dral_tables
	move.b	d4,d0
	bsr	cockpit_file
	move.b	d0,$9D64(a5)
	clr.l	$8CB2(a5)		; (0x245ab)
	clr.l	$8CB6(a5)
	bsr	F_21aea
	moveq	#7-1,d0			; (0x21ccb)
.z:	clr.b	$8CA8(a5,d0.w)
	clr.b	I_FLAGS(a5,d0.w)
	dbra	d0,.z
	tst.w	$8D96(a5)		; (0x5363 ; a radio message in progress : stopped, 0x26004)
	ble.s	.nr
	bsr	radio_26004
.nr:
	tst.w	C_VIEW(a5)
	beq.s	.b
	clr.w	C_VIEW(a5)		; (0xe101)
.b:	move.w	#$2DD0,d0		; images of the cockpit
	move.b	$9D64(a5),d1
	ext.w	d1
	bsr	f_3e8f0
	move.w	d4,d0			; table of the views (block 6) in the near heap (0x724c)
	bsr	views_cockpit
	move.l	a0,a2
	addq.l	#2,a2			; (intended destination : E464)
	move.w	(a2)+,d5		; size
	move.w	d5,d0
	bsr	alloc_near
	move.w	d0,$9EB2(a5)
	and.l	#$ffff,d0
	lea	(a5,d0.l),a1
	bra.s	.cs
.cp:	move.b	(a2)+,(a1)+
.cs:	dbra	d5,.cp
	lea	C_SCREEN(a5),a0		; A854 = 9EA2
	lea	$A854(a5),a1
	moveq	#4-1,d0
.r:	move.l	(a0)+,(a1)+
	dbra	d0,.r
	bsr	screens_3efc2
	move.w	#$9EC4,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#C_SCREEN,$9EC4(a5)
	move.w	#$9EC4,TX_CTX(a5)
	CK_SLOT	d5
	lsl.w	#2,d5			; 4 k
	lea	.champs(pc),a2
.ch:	move.w	(a2)+,d0		; field
	bmi.s	.ch2
	move.w	(a2)+,d1		; table of the positions
	add.w	d5,d1
	lea	(a5,d1.w),a0
	lea	$9EC4(a5),a1
	move.w	(a0),2(a1)		; (0xd83e : x, y)
	move.w	2(a0),4(a1)
	move.w	#$9EC4,d1
	bsr	field_21838
	bra.s	.ch
.ch2:	CK_SLOT	d0			; attachment points
	lsl.w	#3,d0
	lea	$470C(a5,d0.w),a0
	lea	$9F3A(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	lea	$4734(a5,d0.w),a0
	lea	$9F4E(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	bsr	hands_load		; (the Falcon : the hands of a PC with EMS)
	tst.l	$A88C(a5)
	beq.s	.nh
	bsr	hands_3f20f
.nh:	move.w	#$2DB2,d0		; images (default file 0)
	moveq	#0,d1
	bsr	f_3e8f0
	moveq	#2,d0			; buffer of the navigation point (near heap)
	move.l	$A84C(a5),d1
	bsr	size_image
	bsr	alloc_near
	move.w	#SEG_DS,$8CBE(a5)
	move.w	d0,$8CC0(a5)
	clr.l	$769(a5)		; weapons : buffer of the image that leaves (769, 76B : words)
	moveq	#0,d6
	moveq	#0,d7
.w:	move.b	$C472(a5),d0
	ext.w	d0
	cmp.w	d0,d7
	bge.s	.w2
	move.w	d7,d0
	mulu	#5,d0
	move.w	$C473(a5,d0.l),d2
	move.w	d2,d0
	mulu	#$6F,d0
	cmp.w	#$B,$49DE(a5,d0.l)
	bne.s	.wn
	move.w	d2,d0
	sub.w	#$18,d0
	add.w	d0,d0
	addq.w	#1,d0
	move.l	$A864(a5),d1
	bsr	size_image
	cmp.w	d6,d0
	ble.s	.wn
	move.w	d0,d6
.wn:	addq.w	#1,d7
	bra.s	.w
.w2:	tst.w	d6
	beq.s	.x
	move.w	d6,d0
	bsr	alloc_far
	swap	d0
	move.l	d0,$769(a5)
.x:	clr.l	$75F(a5)		; cursor of the messages
	tst.l	$763(a5)
	beq.s	.y
	moveq	#0,d6
	moveq	#0,d7
.y1:	move.w	d7,d0
	move.l	$763(a5),d1
	bsr	size_image
	cmp.w	d6,d0
	ble.s	.y2
	move.w	d0,d6
.y2:	addq.w	#1,d7
	cmp.w	#8,d7
	blt.s	.y1
	tst.w	d6
	beq.s	.y
	move.w	d6,d0
	bsr	alloc_far
	move.l	d0,$75F(a5)
.y:	clr.l	$926(a5)
	moveq	#0,d6
	moveq	#0,d7
.z1:	move.w	d7,d0
	move.l	$A864(a5),d1
	bsr	size_image
	cmp.w	d6,d0
	ble.s	.z2
	move.w	d0,d6
.z2:	addq.w	#1,d7
	cmp.w	#9,d7
	blt.s	.z1
	tst.w	d6
	beq.s	.z3
	move.w	d6,d0
	bsr	alloc_far
	move.l	d0,$926(a5)
.z3:	moveq	#20,d0			; (0x22ff2)
.p:	clr.w	I_PX(a5,d0.w)
	subq.w	#2,d0
	bgt.s	.p
	move.w	#-1,$77B(a5)
	bsr	texts_radio		; (0x3118d)
	clr.b	$ADE(a5)
	move.w	#8,$767(a5)
	clr.b	$AE0(a5)
	tst.b	ems_on			; (the Falcon : a PC with EMS on the 68040 / 68060)
	bne.s	.ae
	cmp.w	#2,$9D86(a5)
	beq.s	.ae
	cmp.l	#$59D8,$9D88(a5)
	ble.s	.f
.ae:	move.b	#1,$AE0(a5)
.f:
	ifd	HEAP_TRACE		; (test : the heaps after each cockpit, at $3f8 near, $3fa far ; $3fc : their count)
	move.w	disp_near,$3f8.w
	move.w	disp_far,$3fa.w
	addq.w	#1,$3fc.w		; (the cockpits loaded)
	endc
	LEAVE
.champs:	dc.w	4,$46BC,5,$46D0,2,$46E4,3,$46F8,-1

; 0x3118d (preparation of the mission) : radio texts of the named pilots of the 32 records (class 6EA0 - 5 :
; 0-7, and from 8 on : speaker - 1 and flags of the pilot 0x44dc4), then of speakers 13 and 12
; (Kilrathi, Confederation) ; faces not loaded (like the original without paged memory : AE0 = 0)
texts_radio:
	ENTER
	moveq	#0,d4
.l:	move.w	d4,d0
	mulu	#$2A,d0
	move.w	$6EA0(a5,d0.l),d5
	subq.w	#5,d5
	bmi.s	.n
	cmp.w	#8,d5
	beq.s	.n
	bgt.s	.g
	move.w	d5,d0
	bsr.s	texts_speaker
	bra.s	.n
.g:	move.w	d5,d0
	subq.w	#1,d0
	bsr.s	texts_speaker
	move.w	d5,d0			; (0x44dc4)
	sub.w	#9,d0
	moveq	#$1A,d1
	bsr	F_44d2b
	move.w	d5,d0
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d44
.n:	addq.w	#1,d4
	cmp.w	#32,d4
	blt.s	.l
	moveq	#$D,d0
	bsr.s	texts_speaker
	moveq	#$C,d0
	bsr.s	texts_speaker
	LEAVE

; 0x3107a : d0.w = p : the 11 radio texts of speaker p (COMMUNIC.DAT, in mission.bin : 80 bytes
; per text, 11 per speaker), each in the far heap (its length + 1), pointers at 8ED6 + 0x2C p
; + 4 k ; a speaker already loaded : texts copied to the same place (the original frees and
; reallocates them)
texts_speaker:
	ENTER
	move.w	d0,d4
	moveq	#0,d5			; k
.l:	move.l	ms_base,a2
	add.l	16(a2),a2
	move.w	d4,d0
	mulu	#$370,d0
	add.l	d0,a2
	move.w	d5,d0
	mulu	#$50,d0
	add.l	d0,a2			; text
	moveq	#0,d6			; length (80 at most)
.n:	cmp.w	#$50,d6
	beq.s	.m
	tst.b	(a2,d6.w)
	beq.s	.m
	addq.w	#1,d6
	bra.s	.n
.m:	move.w	d4,d0
	mulu	#$2C,d0
	lea	$8ED6(a5,d0.l),a3
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	d0,a3
	tst.l	(a3)
	bne.s	.h
	move.w	d6,d0
	addq.w	#1,d0
	bsr	alloc_far
	move.l	d0,(a3)
.h:	move.l	(a3),d0
	bsr	far_addr
	move.w	d6,d0
	bra.s	.c1
.c:	move.b	(a2)+,(a0)+
.c1:	dbra	d0,.c
	clr.b	(a0)
	addq.w	#1,d5
	cmp.w	#11,d5
	blt.s	.l
	LEAVE

; --- cockpit on screen (0x3ea73) ---------------------------------------------------------------------
; 0x3e9f7 : colours of the lights (B9 to BE) and of the background of the view from 2E00 (DAC)
colours_3e9f7:
	lea	$2E00(a5),a0
	lea	$A868(a5),a1
	moveq	#6-1,d1
.c:	move.l	(a0),(a1)
	move.w	4(a0),4(a1)
	addq.l	#6,a1
	dbra	d1,.c
	lea	$9EFC(a5),a1
	move.l	(a0),(a1)
	move.w	4(a0),4(a1)
	move.w	#8,$9F00(a5)
	move.w	#$B9,d0
	lea	$A868(a5),a0
	moveq	#6-1,d1
.d:	bsr	dac_word
	addq.l	#6,a0
	addq.w	#1,d0
	dbra	d1,.d
	moveq	#0,d0
	move.b	C_BG(a5),d0
	lea	$9EFC(a5),a0
	bra	dac_word

; DAC register d0.w <- low bytes of the words (a0), 2(a0), 4(a0)
dac_word:
	move.l	a1,-(sp)
	move.w	d0,-(sp)
	mulu	#3,d0
	lea	disp_dac,a1
	add.l	d0,a1
	move.b	1(a0),d0
	and.b	#$3f,d0
	move.b	d0,(a1)+
	move.b	3(a0),d0
	and.b	#$3f,d0
	move.b	d0,(a1)+
	move.b	5(a0),d0
	and.b	#$3f,d0
	move.b	d0,(a1)
	move.w	#1,disp_dac_change
	move.w	(sp)+,d0
	move.l	(sp)+,a1
	rts

; 0x245c7 : the cracks of the cockpit (8CB2 + 2 i = 1 : image i of block 4 of the cockpit's file, at 7B8 / 7BA +
; 0x10 cockpit + 4 i) ; the block freed (handles : nothing)
lights_245c7:
	movem.l	d4-d5,-(sp)
	tst.l	$75B(a5)
	bne.s	.a
	move.b	$9D64(a5),d0
	ext.w	d0
	handle	d0,#4,d1
	move.l	d1,$75B(a5)
.a:	CK_SLOT	d5
	lsl.w	#4,d5
	moveq	#0,d4
.i:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#1,$8CB2(a5,d0.w)
	bne.s	.n
	move.w	d4,d0
	lsl.w	#2,d0
	add.w	d5,d0
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.l	$75B(a5),p_img
	move.w	$7BA(a5,d0.w),d2
	move.w	$7B8(a5,d0.w),d1
	move.w	d4,d0
	bsr	image_en
.n:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.i
	clr.l	$75B(a5)		; (0x70c4)
	movem.l	(sp)+,d4-d5
	rts

; 0x5386 : buffer of the view allocated (0xdc35), if it does not exist
view_5386:
	tst.w	$C2(a5)
	beq.s	.f
	tst.w	C_VIEW(a5)
	bne.s	.f
	bra	alloc_view
.f:	rts

; 0x3ea73 : view d0.w of the cockpit (0 at the start of the stage)
disp_3ea73:
	ENTER
	ifd	SCREEN16
	ifnd	NO_PAL_PART
	bsr	pp_reset		; (a new view : the lines of the colours forgotten, display.i)
	endc
	endc
	move.w	d0,d4
	tst.w	$8D96(a5)		; (radio message in progress : stopped, 0x26004)
	ble.s	.r0
	bsr	radio_26004
.r0:	cmp.b	$3BEE(a5),d4
	bne.s	.a
	tst.w	C_VIEW(a5)
	beq	.v
	bsr	disp_fill_view
	bra	.f
.v:	bsr	view_5386
	bra	.f
.a:	tst.w	C_VIEW(a5)		; (0x5363)
	beq.s	.b
	clr.w	C_VIEW(a5)
.b:	lea	C_SCREEN(a5),a0		; 9EA2 saved, clipping of the whole screen
	lea	ea_saved,a1
	moveq	#4-1,d0
.s:	move.l	(a0)+,(a1)+
	dbra	d0,.s
	clr.l	$9EA6(a5)
	move.w	#$13F,$9EAA(a5)
	move.w	#$C7,$9EAC(a5)
	move.w	#$A83C,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	move.b	d4,$3BEE(a5)
	move.b	$BFF4(a5),d0
	bsr	cockpit_file
	move.b	d0,$9D64(a5)
	tst.w	d4
	bne	.v4
	move.w	#C_SCREEN,p_desc
	move.l	$9D66(a5),d0
	bne.s	.c
	move.b	$9D64(a5),d1
	ext.w	d1
	handle	d1,#0,d0
.c:	move.l	d0,p_img
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	bsr	image_en
	bsr	colours_3e9f7
	bsr	lights_245c7
	moveq	#7-1,d0			; (0x21ccb)
.z:	clr.b	$8CA8(a5,d0.w)
	clr.b	I_FLAGS(a5,d0.w)
	dbra	d0,.z
	clr.w	$CA46(a5)
	clr.w	$CA48(a5)
	bsr	screens_24a1f
	bsr	radar_23013
	bsr	hands_243eb
	moveq	#0,d0
	bsr	F_87c1
	move.w	#1,$C2(a5)
	clr.l	$A816(a5)
	move.w	$3BE0(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81A(a5)
	move.w	$3BE2(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81C(a5)
	bsr	view_5386
	lea	ea_saved,a0
	lea	C_SCREEN(a5),a1
	moveq	#4-1,d0
.r:	move.l	(a0)+,(a1)+
	dbra	d0,.r
.f:	LEAVE
.v4:	cmp.w	#3,d4			; 1-3 (right, left, rear) : image 0 of block v of the
	bhi.s	.v4d			;  cockpit's file (kept at 9D66 + 4 v), geometry v
	move.w	d4,d5
	move.w	#C_SCREEN,p_desc
	move.w	d4,d0
	lsl.w	#2,d0
	move.l	$9D66(a5,d0.w),d0
	bne	.v4c
	move.b	$9D64(a5),d1
	ext.w	d1
	handle	d1,d4,d0
	bra.s	.v4c
.v4d:	moveq	#5,d5			; full screen : 6 (death) 320 x 200, geometry 5
	cmp.w	#6,d4
	beq.s	.v4g
	cmp.w	#7,d4			; 7 (ejection pod) : COCKPIT.VGA block 7 (or 9D7A),
	bne.s	.v4a			;  geometry 0 of the pod's table (9EB2)
	moveq	#0,d5
	move.w	#C_SCREEN,p_desc
	move.l	$9D7A(a5),d0
	bne.s	.v4c
	handle	#8,#7,d0
	bra.s	.v4c
.v4a:	cmp.w	#4,d4			; 4 (autopilot) 320 x 128 at y = 24 : frame
	bne	.v5			;  (COCKPIT.VGA block 6, if 2E06 = 1)
	moveq	#4,d5
	cmp.w	#1,$2E06(a5)
	bne.s	.v4g
	move.w	#C_SCREEN,p_desc
	move.l	$9D76(a5),d0
	bne.s	.v4c
	handle	#8,#6,d0
.v4c:	move.l	d0,p_img
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	bsr	image_en
.v4g:	move.w	d5,d0
	bsr	F_87c1
	move.w	#1,$C2(a5)
	clr.l	$A816(a5)
	move.w	$3BE0(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81A(a5)
	move.w	$3BE2(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81C(a5)
	bsr	view_5386
	lea	ea_saved,a0
	lea	C_SCREEN(a5),a1
	moveq	#4-1,d0
.r4:	move.l	(a0)+,(a1)+
	dbra	d0,.r4
	bra	.f
.v5:	moveq	#4,d5			; 5 : like 4 without its frame (geometry 4) ; beyond 7 : nothing (never)
	cmp.w	#5,d4
	beq	.v4g
	lea	ea_saved,a0
	lea	C_SCREEN(a5),a1
	moveq	#4-1,d0
.r5:	move.l	(a0)+,(a1)+
	dbra	d0,.r5
	bra	.f

; --- PC word at any address (map) --------------------------------------------------------------------
; d0.w = address in the DGROUP -> d0.w = little-endian PC word that is there (the fields of the
; map are in 68000 order : disp_map gives, for each PC byte, its place in a5)
pc_word:
	movem.l	d1/a0,-(sp)
	move.l	disp_map,a0
	and.l	#$ffff,d0
	move.w	d0,d1
	addq.w	#1,d1
	move.w	(a0,d1.l*2),d1		; place of the high byte
	move.w	(a0,d0.l*2),d0		; place of the low byte
	and.l	#$ffff,d0
	and.l	#$ffff,d1
	move.b	(a5,d1.l),d1
	lsl.w	#8,d1
	move.b	(a5,d0.l),d1
	move.w	d1,d0
	movem.l	(sp)+,d1/a0
	rts

; disp_map (64 K words) from the map of images.bin (file $FFFF, block 2 : (address, number,
; size) in words, end 0)
init_map:
	move.l	disp_map,a0
	moveq	#0,d0
.i:	move.w	d0,(a0)+
	addq.l	#1,d0
	cmp.l	#$10000,d0
	blo.s	.i
	move.l	#$FFFF0003,d0		; (handle : file $FFFF, block 2)
	bsr	images_block
	move.l	disp_map,a1
.e:	move.w	(a0)+,d0		; address
	beq.s	.f
	move.w	(a0)+,d1		; number
	move.w	(a0)+,d2		; size (2 or 4)
	subq.w	#1,d1
.k:	moveq	#0,d3
	move.w	d0,d3
	cmp.w	#2,d2
	bne.s	.l
	move.w	d3,d4
	addq.w	#1,d4
	move.w	d4,(a1,d3.l*2)		; low PC byte -> +1
	move.w	d3,2(a1,d3.l*2)		; high byte -> +0
	bra.s	.n
.l:	move.w	d3,d4
	addq.w	#3,d4
	move.w	d4,(a1,d3.l*2)
	subq.w	#1,d4
	move.w	d4,2(a1,d3.l*2)
	subq.w	#1,d4
	move.w	d4,4(a1,d3.l*2)
	move.w	d3,6(a1,d3.l*2)
.n:	add.w	d2,d0
	dbra	d1,.k
	bra.s	.e
.f:	rts

; d0.l = ($FFFF << 16) + block + 1 : special entry of images.bin -> a0 (without the cache of the handles)
images_block:
	move.l	d0,d1
	subq.w	#1,d1
	move.l	disp_images,a0
	move.w	(a0)+,d2
	subq.w	#1,d2
.e:	cmp.w	#$FFFF,(a0)
	bne.s	.n
	cmp.w	2(a0),d1
	beq.s	.ok
.n:	lea	16(a0),a0
	dbra	d2,.e
	INTERR	107			; (a special block missing from images.bin)
.ok:	tst.b	img_on
	bne	img_get			; (the cache : there for good)
	move.l	8(a0),d0
	move.l	disp_images,a0
	add.l	d0,a0
	rts

; Display ready : images.bin at disp_images, buffers disp_screen / disp_view / disp_heap, disp_map
; (128 KB) ; recolouring table, starting palette, trigonometry of SUPERTM, map.
init_display:
	movem.l	d2-d4/a2,-(sp)
	ifd	IMG_STRESS
	bsr	img_start
	endc
	move.l	#$FFFF0001,d0		; recolouring of the characters
	bsr	images_block
	lea	disp_recol,a1
	move.w	#256-1,d0
.r:	move.b	(a0)+,(a1)+
	dbra	d0,.r
	move.l	#$FFFF0002,d0		; palette (768 bytes)
	bsr	images_block
	lea	disp_dac,a1
	move.w	#768-1,d0
.p:	move.b	(a0)+,(a1)+
	dbra	d0,.p
	move.w	#1,disp_dac_change
	move.l	#$FFFF0004,d0		; |cos|, |sin| of SUPERTM (2 x 360 bytes)
	bsr	images_block
	move.l	a0,scl_trig
	bsr	init_map
	clr.l	disp_derp
	clr.w	scl_state
	clr.l	tx_key_p
	clr.l	tx_pol_key
	bsr	txg_clear
	clr.w	sf_desc
	sf	txm_n
	bsr	jg_clear
	ifd	SCORE_SCREEN
	sf	sc_ok
	endc
	bsr	vz_erase_all
	bsr	ec_erase
	bsr	disp_hash_init
	bsr	handles_init
	movem.l	(sp)+,d2-d4/a2
	rts

	section	bss
disp_near:	ds.w	1
disp_far:	ds.w	1
heap_near0:	ds.w	1		; (the heaps after init_screen)
heap_far0:	ds.w	1
ea_saved:	ds.l	4
disp_map:	ds.l	1		; table of 64 K words
disp_dac:	ds.b	768		; DAC registers (6 bits)
disp_dac_change:	ds.w	1
	even
	section	text
