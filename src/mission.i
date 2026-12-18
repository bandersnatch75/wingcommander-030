; mission.i - start of a TrainSim stage or of a campaign mission in 68030, to the bit
; like the model (mission.py, boundaries.py ; same names F_xxxxx) : preparation of the mission
; (0x305c7 : missions file, objects reset, scenery of the series, ships, navigation
; points and choice of the first one), launch (0x3b4ee, 40 steps ; campaign : 0x3c0bb, 25 steps), start
; of the loop (0x30e9f, view 0x2a1bd, scenery), and the boundaries the Falcon's way : image
; pointers = non-zero handles ((file | 0x100) << 16 | block + 1), image budget of the reference
; machine, geometry of the view in the cockpit's file. To include after flight.i, ia.i,
; combat.i, loop.i.
; Data (tools-py/wc/make_mission.py, from the player's copy), at the label data_mission :
;   +0 : 3 longs, offsets to each campaign's section (Vega, SM1, SM2) ;
;   each section :
;     +0 : 15 longs, offsets of the parts (relative to the section) : missions, cockpits,
;       sizes of the blocks, scenery, radio, briefings, debriefings, eulogies, bar pilots,
;       bar conversations (3), office, medal, cinematics ;
;     missions : word (count), per mission : series, number, 6 blocks : destination, size
;       (words), bytes (even) ; cockpits : count, per cockpit : class, destination, size,
;       bytes ; sizes : count, (file, block : words, size : long) ; scenery : series x 4 x
;       (image, yaw, pitch, roll).
;   The blocks are in 68000 order (map of the state, state68.py).
;   ms_base (set by ms_set_campaign from campaign_num) : address of the current campaign's
;   section ; all part offsets are read from ms_base.

NAV_N	equ	$bd19			; number of navigation points : byte BD18 of the original,
					; in the word BD18 (type of object -1) : low byte, at BD19

; ms_set_campaign : set ms_base to the current campaign's section in data_mission, from
; campaign_num (0 Vega, 1 SM1, 2 SM2). Call before any access to the mission data of a
; campaign (new_campaign, F_mission). Preserves all registers.
; With little memory (MISSION_DISK, ms_low : datafiles.i) only one section is there : read from the disk when the
; campaign changes.
ms_set_campaign:
	ifd	MISSION_DISK
	movem.l	d0-d2/a0-a2,-(sp)
	moveq	#0,d0
	move.w	campaign_num,d0
	tst.b	ms_low
	bne.s	.low
	lea	ms_head,a0
	move.l	(a0,d0.l*4),d0
	add.l	mission_ptr,d0
	move.l	d0,ms_base
.r:	movem.l	(sp)+,d0-d2/a0-a2
	rts
.low:	move.l	mission_ptr,ms_base
	cmp.w	ms_loaded,d0
	beq.s	.r
	bsr	mission_section
	beq.s	.r
	movem.l	(sp)+,d0-d2/a0-a2
	INTERR	63			; (WCDATA\MISSION.DAT unreadable : a disk error)
	else
	movem.l	d0/a0,-(sp)
	moveq	#0,d0
	move.w	campaign_num,d0
	lsl.l	#2,d0
	lea	data_mission,a0
	add.l	(a0,d0.l),a0
	move.l	a0,ms_base
	movem.l	(sp)+,d0/a0
	rts
	endc
; The same, for logique (a disk error : -1) : d0 = 0.
ms_select:
	bsr	ms_set_campaign
	moveq	#0,d0
	rts

; --- boundaries -------------------------------------------------------------------------------------
; (handle : macro of ia.i)

; d0.w = list (pointer of the field, file (-1 : d1), block ; end 0) : images loaded (0x3e8f0).
f_3e8f0:
	movem.l	d4/a2,-(sp)
	move.w	d1,d4
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
	bra	.s
.l:	moveq	#0,d0
	move.w	(a2),d0
	tst.l	(a5,d0.l)
	bne	.n
	move.w	2(a2),d1
	cmp.w	#-1,d1
	bne	.f
	move.w	d4,d1
.f:	handle_l	d1,4(a2),d2
	move.l	d2,(a5,d0.l)
.n:	addq.l	#6,a2
.s:	tst.w	(a2)
	bne	.l
	movem.l	(sp)+,d4/a2
	rts

; d0.w = list, d1.l = budget -> d0.l = budget left : like 0x3e8f0, within the limit of the
; budget (size of the blocks : table of the data) (0x3e96f).
f_3e96f:
	movem.l	d4/a2-a3,-(sp)
	move.l	d1,d4
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a2
	bra	.s
.l:	moveq	#0,d0
	move.w	(a2),d0
	tst.l	(a5,d0.l)
	bne	.n
	move.l	ms_base,a3		; (sizes)
	move.l	8(a3),d1
	add.l	d1,a3
	move.w	(a3)+,d1
	bra	.ts
.t:	move.l	(a3)+,d2
	move.l	(a3)+,d3
	swap	d2
	cmp.w	2(a2),d2		; file
	bne	.ts
	swap	d2
	cmp.w	4(a2),d2		; block
	beq	.tt
.ts:	dbra	d1,.t
	DATAERR	120			; unknown size of a block
.tt:	cmp.l	d4,d3
	bge	.n
	handle_l	2(a2),4(a2),d1
	move.l	d1,(a5,d0.l)
	sub.l	d3,d4
.n:	addq.l	#6,a2
.s:	tst.w	(a2)
	bne	.l
	move.l	d4,d0
	movem.l	(sp)+,d4/a2-a3
	rts

; d0.w = a : images of the planets (file 0xC) ; campaign (series a > 0) : up to 4 scenery objects
; of the series (table of CAMP.000, block 0 : data, scenery part ; objects in 2E08)
; (0x3eeda).
f_3eeda:
	movem.l	d4-d6,-(sp)
	tst.l	$9f46(a5)
	bne	.f
	handle_l	#$c,#0,d1
	move.l	d1,$9f46(a5)
	tst.w	$3077(a5)
	bne	.f
	subq.w	#1,d0
	bmi	.f
	and.l	#$ffff,d0
	lsl.l	#5,d0			; (4 entries of 8 bytes per series)
	move.l	ms_base,a0
	move.l	12(a0),d4
	add.l	a0,d4
	add.l	d0,d4			; entry
	moveq	#0,d5			; si
.e:	moveq	#-1,d6			; object
	move.l	d4,a0
	cmp.w	#-1,(a0)
	beq	.k
	bsr	F_286b8
	move.w	d0,d6
	cmp.w	#-1,d6
	beq	.k
	move.l	d4,a0
	bsr	f_3ede9
.k:	move.w	d5,d0
	add.w	d0,d0
	move.w	d6,$2e08(a5,d0.w)
	addq.l	#8,d4
	addq.w	#1,d5
	cmp.w	#4,d5
	blt	.e
.f:	movem.l	(sp)+,d4-d6
	rts

; d0.w = k, a0 = entry (image of PLANETS.VGA, yaw, pitch, roll) : scenery object k (type 3),
; 0x753000 ahead in the direction of the three angles (axes of object 63) (0x3ede9).
f_3ede9:
	movem.l	d4/a2-a3,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	OWS	O_TYPE,d4,#3,d0
	moveq	#$3f,d0
	bsr	F_27ae2
	moveq	#$3f,d0
	move.w	2(a2),d1
	neg.w	d1
	moveq	#1,d2			; yaw (0x27d50)
	bsr	p_rotate_object
	moveq	#$3f,d0
	move.w	4(a2),d1
	neg.w	d1
	moveq	#0,d2			; pitch (0x27d1f)
	bsr	p_rotate_object
	moveq	#$3f,d0
	move.w	6(a2),d1
	moveq	#2,d2			; roll (0x27d81)
	bsr	p_rotate_object
	move.w	(a2),d0			; image
	addq.w	#1,d0
	handle_l	#$c,d0,d1
	OLS	O_C754,d4,d1,d0
	lea	O_FRONT+12*$3f(a5),a2
	OV	O_POS,d4,a3,d0
	moveq	#3-1,d0
.p:	move.w	d0,-(sp)
	move.l	(a2)+,d0
	move.l	#$753000,d1
	bsr	m_fmul
	move.l	d0,(a3)+
	move.w	(sp)+,d0
	dbra	d0,.p
	OWS	O_BEB2,d4,#0,d0
	OWS	O_IMAGE,d4,#0,d0
	OWS	O_CLASS,d4,#0,d0
	OWS	$b8f6,d4,#$ff,d0
	movem.l	(sp)+,d4/a2-a3
	rts

; Images of the common objects (0x3f587) : list 2CDA, copied between classes, places (0x307f9).
f_3f587:
	move.w	#$2cda,d0
	moveq	#-1,d1
	bsr	f_3e8f0
	move.l	$5ea4(a5),d0
	move.l	d0,$5e35(a5)
	move.l	d0,$5dc6(a5)
	move.l	d0,$5c79(a5)
	move.l	d0,$5c0a(a5)
	move.l	$54ab(a5),$55f8(a5)
	move.l	$545c(a5),$55a9(a5)
	moveq	#$1d,d0
	moveq	#3,d1
	bsr	f_307f9
	move.l	$56d6(a5),d0
	move.l	d0,$5667(a5)
	move.l	d0,$57b4(a5)
	move.l	d0,$5745(a5)
	move.l	$5687(a5),d0
	move.l	d0,$5618(a5)
	move.l	d0,$5765(a5)
	move.l	d0,$56f6(a5)
	rts

; d0.w = c, d1.w = place : images of class c in the place (C13A + 0xD place : class, three
; pointers) (0x307f9).
f_307f9:
	movem.l	d4-d6/a2-a3,-(sp)
	move.w	d0,d4
	cmp.w	#-1,d4
	beq	.f
	cmp.w	#$39,d4
	bgt.s	.outside
	cmp.w	#-1,d4
	bge.s	.inside
.outside:	DATAERR	143			; class outside the table
.inside:	mulu.w	#$d,d1
	lea	$c13a(a5,d1.l),a2
	tst.l	1(a2)
	bne	.f
	move.b	d4,(a2)
	move.w	d4,d5
	add.w	#$16,d5			; file
	move.b	d5,$955a(a5)
	cmp.w	#$16,d4
	bne	.a
	handle_l	#3,#$d,d0		; asteroids : file 3 (classes 0x22 to 0x28)
	move.l	d0,$5b9b(a5)
	handle_l	#3,#$10,d0
	move.l	d0,$5abd(a5)
	move.l	d0,$59df(a5)
	move.l	d0,$5901(a5)
	move.l	d0,1(a2)
	cmp.w	#2,$9d86(a5)
	bne.s	.a16
	handle_l	#3,#$11,d0
	move.l	d0,$5b2c(a5)
	move.l	d0,$5a4e(a5)
	move.l	d0,$5970(a5)
.a16:	moveq	#10,d6
.a17:	OW	O_TYPE,d6,d0
	cmp.w	#9,d0
	bne.s	.a18
	OW	O_CLASS,d6,d0
	bsr	record_class
	OLS	$c754,d6,$67(a0),d0
.a18:	addq.w	#1,d6
	cmp.w	#$3d,d6
	blt.s	.a17
	bra	.f
.a:	cmp.w	#$17,d4
	beq	.f
	move.w	d4,d0
	bsr	record_class
	move.l	a0,a3
	move.w	2(a3),d0
	cmp.w	#$b,d0
	beq	.cap
	cmp.w	#$c,d0
	beq	.cap
	bra	.b			; ([7680] : the original's images in EMS pages ; not on the Falcon)
.b:	handle_l	d5,#$25,d0
	move.l	d0,9(a2)
	move.l	d0,$6b(a3)
	moveq	#1,d6
.o:	OW	O_CLASS,d6,d0
	cmp.w	d4,d0
	bne	.on
	OLS	$c754,d6,#0,d0
	OWS	$bfe0,d6,#-1,d0
.on:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.o
	bra	.f
.cap:	handle_l	d5,#0,d0		; capital ships : +0x67, +0x18, +0x6B
	move.l	d0,1(a2)
	move.l	d0,$67(a3)
	handle_l	d5,#2,d0
	move.l	d0,5(a2)
	swap	d0			; (+0x18, +0x1A : two words)
	move.l	d0,$18(a3)
	handle_l	d5,#1,d0
	move.l	d0,9(a2)
	move.l	d0,$6b(a3)
	moveq	#0,d6
.c:	OW	O_TYPE,d6,d0
	cmp.w	#$b,d0
	blt	.cn
	OW	O_CLASS,d6,d0
	cmp.w	d4,d0
	bne	.cn
	OLS	$c754,d6,1(a2),d0
.cn:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.c
.f:	movem.l	(sp)+,d4-d6/a2-a3
	rts

f_70c4:					; d0.w = address : memory freed, null pointer
	and.l	#$ffff,d0
	clr.l	(a5,d0.l)
	rts

; d0.w = place : images of the class of the place (C13A + 0xD place) freed (0x30afb) : class of
; type 0xD (0x307ab : images of the ships of the class ; r + 9) ; then, if loaded (r + 1), the
; three pointers, those of the class record (+0x67, +0x18, +0x6B) and those of the ships of type
; >= 0xB of the class ; 0x16 : not modelled, 0x17 : nothing more ; -1 (empty place) : nothing.
f_30afb:
	movem.l	d4-d6/a2-a3,-(sp)
	mulu.w	#$d,d0
	lea	$c13a(a5,d0.l),a2
	move.b	(a2),d4
	ext.w	d4			; class
	cmp.w	#-1,d4			; (-1, an empty place : the original reads the "record" before the
	bne.s	.n1			;  table, [496F] = 0x200, not 0xD, then finds no pointer : nothing)
	tst.l	1(a2)
	beq	.f
	bra	.outside
.n1:	cmp.w	#$39,d4
	bhi	.outside			; (unsigned : negative too)
	move.w	d4,d0
	bsr	record_class
	move.l	a0,a3
	cmp.w	#$d,2(a3)
	bne.s	.c
	moveq	#1,d6			; (0x307ab)
.v:	OW	O_CLASS,d6,d0
	cmp.w	d4,d0
	bne.s	.vn
	OLS	$c754,d6,#0,d0
	OWS	$bfe0,d6,#-1,d0
.vn:	addq.w	#1,d6
	cmp.w	#10,d6
	blt.s	.v
					; ([7680] : the original's images in EMS pages ; not on the Falcon)
.v2:	clr.l	9(a2)
	clr.l	$6b(a3)
.c:	tst.l	1(a2)
	beq	.f
	clr.l	1(a2)
	cmp.w	#$16,d4
	bne.s	.c2
	lea	.ast(pc),a0		; asteroids : images of the classes 0x22 to 0x28 freed
	moveq	#7-1,d0
.c16:	move.w	(a0)+,d1
	clr.l	(a5,d1.l)
	dbra	d0,.c16
	moveq	#10,d6
.c17:	OW	O_CLASS,d6,d0
	cmp.w	#$28,d0
	bne.s	.c18
	move.w	d6,d0
	bsr	F_286e6
	bra.s	.c19
.c18:	OW	O_TYPE,d6,d0
	cmp.w	#9,d0
	bne.s	.c19
	OLS	$c754,d6,#0,d0
.c19:	addq.w	#1,d6
	cmp.w	#$3d,d6
	blt.s	.c17
	bra	.f
.c2:	cmp.w	#$17,d4
	beq.s	.f
	clr.l	$67(a3)
	clr.l	5(a2)
	clr.l	$18(a3)
	clr.l	9(a2)
	clr.l	$6b(a3)
	moveq	#0,d6
.o:	OW	O_TYPE,d6,d0
	cmp.w	#$b,d0
	blt.s	.on
	OW	O_CLASS,d6,d0
	cmp.w	d4,d0
	bne.s	.on
	OLS	$c754,d6,#0,d0
.on:	addq.w	#1,d6
	cmp.w	#10,d6
	blt.s	.o
.f:	movem.l	(sp)+,d4-d6/a2-a3
	rts
.outside:	DATAERR	143			; class outside the table
.ast:	dc.w	$5b9b,$5970,$5b2c,$5abd,$5a4e,$59df,$5901

; d0.w = screen, d1.w = mode : mode of a cockpit screen (stack reset) (0x22048).
f_22048:
	clr.b	$d1a0(a5,d0.w)
	lsl.w	#3,d0
	move.w	d1,$bf32(a5,d0.w)
	rts

; d0.w = class : cockpit (0x3f068) : file, table of the views (E464), modes of the screens,
; attachment points (470C, 4734), images (list 2DD0).
f_3f068:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	cmp.w	#DRAL_CLASS,d4		; (SM2, 0x3ef53 : the captured Dralthi : cockpit 5)
	bne.s	.k
	moveq	#DRAL_COCKPIT,d4
.k:	bsr	dral_tables		; (BFF4 set by the TrainSim : cockpit 4's entries back, dralthi.i)
	cmp.w	#1,$2e10(a5)
	bne	.a
	cmp.b	$bff4(a5),d4
	beq	.f
	clr.w	$2e10(a5)		; (another cockpit loaded : freed first, 0x3f459 ; here its flag)
.a:	move.w	#1,$2e10(a5)
	move.b	d4,$bff4(a5)
	bsr	dral_tables
	move.b	d4,d0
	bsr	cockpit_file
	move.b	d0,$9d64(a5)
	bsr	F_21aea
	moveq	#7-1,d0			; (0x21ccb)
.z:	clr.b	$8ca8(a5,d0.w)
	clr.b	$8d8e(a5,d0.w)
	dbra	d0,.z
	move.w	#$2dd0,d0
	move.b	$9d64(a5),d1
	ext.w	d1
	bsr	f_3e8f0
	move.w	d4,d0			; table of the views of the class's cockpit
	bsr	views_cockpit
	moveq	#0,d0
	move.w	(a0)+,d0		; destination
	move.w	d0,$9eb2(a5)
	lea	(a5,d0.l),a1
	move.w	(a0)+,d0
	bra	.cs
.cp:	move.b	(a0)+,(a1)+
.cs:	dbra	d0,.cp
	lea	$9ea2(a5),a0		; (A854 : rectangle of 9EA2)
	lea	$a854(a5),a1
	moveq	#16-1,d0
.r:	move.b	(a0)+,(a1)+
	dbra	d0,.r
	moveq	#0,d0			; modes of the screens (0x3efc2)
	moveq	#1,d1
	bsr	f_22048
	clr.w	$ca46(a5)
	moveq	#1,d0
	moveq	#5,d1
	tst.w	$3077(a5)
	beq	.m
	moveq	#3,d1
.m:	bsr	f_22048
	clr.w	$ca48(a5)
	CK_SLOT	d0			; attachment points
	lsl.w	#3,d0
	lea	$470c(a5,d0.w),a0
	lea	$9f3a(a5),a1
	moveq	#8-1,d1
.p1:	move.b	(a0)+,(a1)+
	dbra	d1,.p1
	lea	$4734(a5,d0.w),a0
	lea	$9f4e(a5),a1
	moveq	#8-1,d1
.p2:	move.b	(a0)+,(a1)+
	dbra	d1,.p2
	move.b	$9d64(a5),d0
	ext.w	d0
	handle_l	d0,#5,d1
	swap	d1			; (769 and 76B : read as words by 0x2244c)
	move.l	d1,$769(a5)
.f:	movem.l	(sp)+,d4/a2
	rts

; d0.b = class or cockpit -> d0.b = file of the cockpit (+ $11 ; cockpit 5, class 10 : $49, PCSHIP.V05).
cockpit_file:
	cmp.b	#DRAL_COCKPIT,d0
	beq.s	.d
	cmp.b	#DRAL_CLASS,d0
	bne.s	.n
.d:	moveq	#FILE_PCSHIP_V05,d0
	rts
.n:	add.b	#$11,d0
	rts

FILE_PCSHIP_V05	equ	73		; PCSHIP.V05 (cockpit 5 : the captured Dralthi, dralthi.i)

; d0.w = class -> a0 = table of the views of its cockpit in the data (destination, size,
; bytes) ; not modelled if it is not there.
views_cockpit:
	move.l	ms_base,a0
	move.l	4(a0),d1
	add.l	d1,a0
	move.w	(a0)+,d1
	bra	.ts
.t:	cmp.w	(a0)+,d0
	beq	.f
	addq.l	#2,a0
	moveq	#0,d2
	move.w	(a0)+,d2
	add.l	d2,a0
.ts:	dbra	d1,.t
	DATAERR	133			; cockpit missing from the data
.f:	rts

; d0.w = v : geometry of view v (0x87c1) : table of the views of the cockpit ([9EB2] : offset of
; entry v at +2 + 2 v) or 3BEF / 3BFF (views 4, 5).
F_87c1:
	move.b	d0,$3bee(a5)
	move.w	#$3bff,d1
	cmp.w	#5,d0
	beq	.e
	move.w	#$3bef,d1
	cmp.w	#4,d0
	beq	.e
	moveq	#0,d1
	move.w	$9eb2(a5),d1
	add.w	d0,d0
	move.l	d1,d2
	add.w	d0,d2
	add.w	2(a5,d2.l),d1
.e:	and.l	#$ffff,d1
	lea	(a5,d1.l),a0
	move.w	(a0),d0
	move.w	d0,$3be0(a5)
	lsr.w	#1,d0
	move.w	d0,$3be4(a5)
	move.w	2(a0),d0
	move.w	d0,$3be2(a5)
	lsr.w	#1,d0
	move.w	d0,$3be6(a5)
	move.w	4(a0),$3be8(a5)
	move.w	6(a0),$3bea(a5)
	move.w	d1,$3bec(a5)
	ifd	DISPLAY
	ifnd	NO_RT
	sf	rt_ok			; (su_copy's segments by line built again : the cockpit may have changed)
	endc
	endc
	rts

; d0.w = v : view v of the cockpit (0x3ea73) : geometry, rectangle of the view (A816..A81C), view 0 :
; start of the weapons (8DE6 / 8DE8).
f_3ea73:
	move.l	d4,-(sp)
	move.w	d0,d4
	cmp.b	$3bee(a5),d4
	beq	.f
	move.b	d4,$3bee(a5)
	move.b	$bff4(a5),d0
	bsr	cockpit_file
	move.b	d0,$9d64(a5)
	tst.w	d4
	bne	.v
	CK_SLOT	d0
	lsl.w	#2,d0
	move.w	$9f3a(a5),d1
	add.w	$64ce(a5,d0.w),d1
	move.w	d1,$8de6(a5)
	move.w	$9f3c(a5),d1
	add.w	$64d0(a5,d0.w),d1
	move.w	d1,$8de8(a5)
.v:	cmp.w	#4,d4			; (4 : full screen ; frame 2E06 : display only ; 6 : full
	bls	.g			;  screen 320 x 200, geometry 5)
	cmp.w	#6,d4
	bne.s	.n7
	moveq	#5,d4
	bra.s	.g
.n7:	cmp.w	#7,d4			; (7 : the ejection pod, geometry 0 ; 5 : like 4 ; beyond : nothing)
	bne.s	.n5
	moveq	#0,d4
	bra.s	.g
.n5:	cmp.w	#5,d4
	bne	.f
	moveq	#4,d4
.g:	move.w	d4,d0
	bsr	F_87c1
	move.w	#1,$c2(a5)
	clr.l	$a816(a5)
	move.w	$3be0(a5),d0
	subq.w	#1,d0
	move.w	d0,$a81a(a5)
	move.w	$3be2(a5),d0
	subq.w	#1,d0
	move.w	d0,$a81c(a5)
.f:	move.l	(sp)+,d4
	rts

; --- preparation of the mission (0x305c7) ------------------------------------------------------------
; d0.w = a, d1.w = b : data of mission b of series a (0x3601a) : six blocks of the missions
; file, taken from the data (already in 68000 order ; missions identified by a, b).
F_3601a:
	move.l	d4,-(sp)
	move.l	ms_base,a0
	move.l	(a0),d2
	add.l	d2,a0
	move.w	(a0)+,d2		; number of missions
	bra	.ms
.m:	move.l	(a0)+,d3		; series, number
	cmp.w	d3,d1
	bne	.s
	swap	d3
	cmp.w	d3,d0
	beq	.t
.s:	moveq	#6-1,d3			; six blocks to skip
.mb:	addq.l	#2,a0
	moveq	#0,d4
	move.w	(a0)+,d4
	addq.l	#1,d4
	and.w	#$fffe,d4
	add.l	d4,a0
	dbra	d3,.mb
.ms:	dbra	d2,.m
	DATAERR	128			; mission missing from the data
.t:	move.l	(sp)+,d4
	moveq	#6-1,d3
.c:	moveq	#0,d0
	move.w	(a0)+,d0
	lea	(a5,d0.l),a1
	move.w	(a0)+,d0
	move.w	d0,d2
	bra	.cs
.cp:	move.b	(a0)+,(a1)+
.cs:	dbra	d0,.cp
	btst	#0,d2
	beq	.cn
	addq.l	#1,a0
.cn:	dbra	d3,.c
	rts

; d0.w = a : objects reset (0x286e6, 0 to 63) and flight variables ; images (0x3f51e).
F_3f51e:
	move.l	d4,-(sp)
	move.w	d0,d4
	cmp.w	#1,$2e12(a5)
	beq	.f
	move.w	#1,$2e12(a5)
	st	$3bee(a5)
	moveq	#0,d0
.o:	move.w	d0,-(sp)
	bsr	F_286e6
	move.w	(sp)+,d0
	addq.w	#1,d0
	cmp.w	#$40,d0
	blt	.o
	clr.w	$c752(a5)
	clr.w	$c0b8(a5)
	clr.w	$3bce(a5)
	clr.w	$6643(a5)
	move.w	#-1,$6626(a5)
	move.w	#-1,$662a(a5)
	move.w	#-1,$662e(a5)
	st	$c13a(a5)
	st	$c13a+$d(a5)
	st	$c13a+$1a(a5)
	st	$c13a+$27(a5)
	move.w	d4,d0
	bsr	f_3eeda
	bsr	f_3f587
.f:	move.l	(sp)+,d4
	rts

; d0.w = p -> d0 = wave containing the record p : the first active one (+0x1E = 1), else the active
; wave preceding the first one that contains it ; -1 (0x46068).
F_46068:
	movem.l	d4-d6,-(sp)
	moveq	#-1,d6			; first
	moveq	#0,d4			; v
.v:	move.w	d4,d1
	mulu.w	#$4d,d1
	add.w	#$687c,d1
	and.l	#$ffff,d1
	moveq	#0,d5
.k:	moveq	#0,d2
	move.w	d5,d2
	add.w	d2,d2
	add.w	#$39,d2
	add.l	d1,d2
	cmp.w	(a5,d2.l),d0
	bne	.kn
	cmp.b	#1,$1e(a5,d1.l)
	bne	.k1
	move.w	d4,d0
	bra	.f
.k1:	cmp.w	#-1,d6
	bne	.kn
	move.w	d4,d6
.kn:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.k
	addq.w	#1,d4
	cmp.w	#16,d4
	blt	.v
	move.w	d6,d0
	cmp.w	#-1,d0
	beq	.f
.r:	move.w	d0,d1
	mulu.w	#$4d,d1
	add.w	#$687c+$1e,d1
	and.l	#$ffff,d1
	cmp.b	#1,(a5,d1.l)
	ble	.f
	subq.w	#1,d0
	bra	.r
.f:	ext.l	d0
	movem.l	(sp)+,d4-d6
	rts

; d0.w = n (0x19 n at D256) : x, y of the map (position / 100 / 256) (0x319f2).
p_map:
	move.w	d0,d1
	mulu.w	#$19,d1
	lea	$d256(a5,d1.l),a0
	move.l	$d263-$d256(a0),d0
	divs.l	#100,d0
	asr.l	#8,d0
	move.w	d0,(a0)
	move.l	$d263+8-$d256(a0),d0
	divs.l	#100,d0
	asr.l	#8,d0
	move.w	d0,2(a0)
	tst.w	$1114(a5)
	beq	.f
	movem.l	d0-d2,-(sp)		; (the map's scale, 0x319c3 : x / e + 0x4B, 0x43 - y / e ; 1114 is
	move.w	$1116(a5),d2		;  cleared before the only call : like the original all the same)
	move.w	(a0),d0
	sub.w	$95C6(a5),d0
	ext.l	d0
	divs	d2,d0
	add.w	#$4B,d0
	move.w	d0,(a0)
	move.w	2(a0),d1
	sub.w	$95C8(a5),d1
	ext.l	d1
	divs	d2,d1
	neg.w	d1
	add.w	#$43,d1
	move.w	d1,2(a0)
	movem.l	(sp)+,d0-d2
.f:	rts

; Navigation points of the mission (records of 0x40 bytes at 9156, end -1) -> table of 0x19
; bytes at D256 ; selectable points at C462 (0x31c3e).
F_31c3e:
	ENTER_L 12
	clr.w	$1114(a5)
	clr.b	NAV_N(a5)
	moveq	#0,d6			; si
	move.l	#$9156,d4		; di
	clr.l	-12(a6)
	clr.l	-8(a6)
	clr.l	-4(a6)
	moveq	#0,d7			; (bp-6)
.l:	cmp.w	#-1,(a5,d4.l)
	beq	.over
	move.w	(a5,d4.l),d5		; t
	move.b	NAV_N(a5),d0
	ext.w	d0
	mulu.w	#$19,d0
	lea	(a5,d0.l),a2		; record - D256
	clr.b	$d25e(a2)
	cmp.w	#4,d5
	bhi	.e
	tst.w	d5
	bne	.v
	move.w	2(a5,d4.l),d0		; navigation point p
	mulu.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	-12(a6),a1
	bsr	v_copy
	move.w	2(a5,d4.l),d7
	mulu.w	#$4d,d7
	add.w	#$687c,d7
	bra	.s
.v:	move.w	2(a5,d4.l),d0		; ship of record p
	mulu.w	#$2a,d0
	lea	$6e80(a5,d0.l),a3
	move.w	(a3),d0
	bsr	record_class
	move.w	(a0),d7
	move.b	8(a3),d0
	ext.w	d0
	mulu.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	-12(a6),a1
	bsr	v_copy
	lea	9(a3),a0
	bsr	v_plus
.s:	move.b	NAV_N(a5),$c462(a5,d6.w)
	addq.w	#1,d6
.e:	move.w	d5,$d25b(a2)
	move.b	3(a5,d4.l),$d25d(a2)	; (low byte of the word +2)
	move.w	d4,d0
	addq.w	#4,d0
	move.w	d0,$d261(a2)
	lea	-12(a6),a0
	lea	$d263(a2),a1
	bsr	v_copy
	move.b	NAV_N(a5),d0
	ext.w	d0
	bsr	p_map
	move.w	d7,$d25f(a2)
	addq.b	#1,NAV_N(a5)
	add.l	#$40,d4
	bra	.l
.over:	st	$c462(a5,d6.w)
	move.b	NAV_N(a5),d0
	ext.w	d0
	mulu.w	#$19,d0
	move.w	#-1,$d25b(a5,d0.l)
	clr.b	$c684(a5)
	clr.b	$660d(a5)
	tst.b	NAV_N(a5)
	beq	.f
.ch:	move.b	$c684(a5),d0		; first selectable point (0x229d5)
	ext.w	d0
	bsr	F_229d5
	tst.w	d0
	bne	.f
	addq.b	#1,$c684(a5)
	bra	.ch
.f:	LEAVE_L

; d0.w = n -> d0 = 1 if navigation point n is to be skipped : name ([D25F], [D261]) starting
; with '.', ship of a named pilot, or ship of type 7 present when the last point of the
; table is of type 0 (0x228ee).
F_228ee:
	movem.l	d4-d5,-(sp)
	mulu.w	#$19,d0
	lea	(a5,d0.l),a0
	moveq	#0,d1
	move.w	$d25f(a0),d1
	cmp.b	#$2e,(a5,d1.l)
	beq	.aye
	move.w	$d261(a0),d1
	cmp.b	#$2e,(a5,d1.l)
	beq	.aye
	move.b	$d25d(a0),d5
	ext.w	d5			; p
	move.w	$d25b(a0),d1		; ship (types 1 to 4 : 0x22fc2) ?
	beq	.non
	cmp.w	#4,d1
	bhi	.non
	move.w	d5,d0
	mulu.w	#$2a,d0
	tst.b	$6ea6(a5,d0.l)
	bne	.aye
	move.b	NAV_N(a5),d0
	ext.w	d0
	mulu.w	#$19,d0
	tst.w	$d25b(a5,d0.l)
	bne	.non
	move.w	d5,d0
	bsr	F_45353
	move.w	d0,d4
	move.w	d5,d0
	mulu.w	#$2a,d0
	cmp.w	#7,$6e86(a5,d0.l)
	bne	.non
	cmp.w	#-1,d4
	beq	.non
.aye:	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5
	rts

; d0.w = n -> d0 : choice of navigation point n (C684 ; brought back into the list C462, -1 : the
; last one) ; 0 if the point is to be skipped, else 660D, type of the point in CDE2, distance (0x229d5).
F_229d5:
	move.l	d4,-(sp)
	move.w	d0,d4
	bpl	.a
	moveq	#0,d4
.b:	cmp.b	#-1,$c462(a5,d4.w)
	beq	.c
	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	ble	.c
	addq.w	#1,d4
	bra	.b
.c:	subq.w	#1,d4
.a:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	bge	.d
	moveq	#0,d4
.d:	cmp.b	#-1,$c462(a5,d4.w)
	bne	.e
	moveq	#0,d4
.e:	move.b	d4,$c684(a5)
	move.b	$c462(a5,d4.w),d0
	ext.w	d0
	bsr	F_228ee
	tst.w	d0
	bne	.z
	move.b	$c684(a5),d0
	ext.w	d0
	move.b	$c462(a5,d0.w),d0
	move.b	d0,$660d(a5)
	ext.w	d0
	mulu.w	#$19,d0
	move.w	$d25b(a5,d0.l),O_MODE(a5)
	moveq	#0,d0
	bsr	F_230d2
	moveq	#1,d0
	bra	.f
.z:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; d0.w = f : distance to the chosen navigation point (660D) : C686 = length of the vector from the player
; to the point, in his frame, >> 8 ; returns d0 = length, d1 = azimuth, d2 = elevation (0x230d2 ;
; f : radar point 0x22ed7, done by the caller : instruments.i).
F_230d2:
	ENTER_L 24
	move.b	$660d(a5),d4
	ext.w	d4
	move.w	d4,d0
	bsr	F_22b25
	move.w	d4,d0
	mulu.w	#$19,d0
	lea	$d263(a5,d0.l),a0
	lea	O_POS(a5),a1
	lea	-24(a6),a2
	moveq	#3-1,d1
.v:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.v
	moveq	#0,d0
	lea	-24(a6),a0
	lea	-12(a6),a1
	bsr	v_frame
	lea	-12(a6),a0
	bsr	p_spherical
	move.l	d0,d3
	asr.l	#8,d3
	move.l	d3,$c686(a5)
	LEAVE_L

; Ships of the mission (0x30627) : the player (record 9560), the records 9562.. available and
; outside the waves ; navigation points ; 8CF4.
F_30627:
	ENTER
	clr.w	$c27e(a5)
	clr.w	$9d94(a5)
	clr.w	$9e16(a5)
	clr.w	$9e12(a5)
	clr.w	$9e42(a5)
	clr.w	$9e2c(a5)
	move.w	$9560(a5),d4		; di
	move.w	d4,d0
	mulu.w	#$2a,d0
	lea	$6e80(a5,d0.l),a2	; record
	move.w	(a2),$c242(a5)
	move.w	$c242(a5),d0
	moveq	#0,d1
	bsr	f_307f9
	moveq	#0,d0
	move.w	$c242(a5),d1
	moveq	#-1,d2
	bsr	F_2cacc
	move.b	$955d(a5),8(a2)		; (low byte of the word 955C)
	tst.w	$3077(a5)
	bne	.a
	cmp.w	#-1,$c0(a5)
	beq	.a
	move.b	$c1(a5),8(a2)
.a:	moveq	#0,d0
	move.w	d4,d1
	moveq	#-1,d2
	bsr	F_314aa
	moveq	#9-1,d0
.p:	clr.b	$d24c(a5,d0.w)
	dbra	d0,.p
	move.w	#1,$d92(a5)
	move.w	#-1,$662c(a5)
	moveq	#0,d5			; k
.k:	move.w	d5,d0
	add.w	d0,d0
	move.w	$9562(a5,d0.w),d6	; p
	cmp.w	#-1,d6
	beq	.kn
	move.w	d6,d0
	mulu.w	#$2a,d0
	move.w	$6e80+$20(a5,d0.l),d7	; v
	move.w	d7,d0
	bsr	F_30538
	tst.w	d0
	beq	.kn
	move.w	d6,d0
	bsr	F_46068
	cmp.w	#-1,d0
	bne	.kn
	move.w	d6,d0
	move.w	$955c(a5),d1
	bsr	F_3166d
	cmp.w	#-1,$662c(a5)
	bne	.kn
	cmp.w	#4,d7
	ble	.kn
	cmp.w	#14,d7
	bge	.kn
	move.w	$6607(a5),$662c(a5)
.kn:	addq.w	#1,d5
	cmp.w	#8,d5
	blt	.k
	clr.w	$d92(a5)
	bsr	F_31c3e
	moveq	#0,d0			; 8CF4 : first record of type 8 among the 32 of
.h:	move.w	d0,d1			; the mission (the original goes further : no use
	mulu.w	#$2a,d1			; in the TrainSim), -1 if none
	cmp.w	#8,$6e80(a5,d1.l)
	beq	.h1
	addq.w	#1,d0
	cmp.w	#32,d0
	blt	.h
	moveq	#-1,d0
.h1:	move.w	d0,$8cf4(a5)
	clr.b	$c9c(a5)
	clr.w	$6641(a5)
	LEAVE

; d0.w = a, d1.w = b : preparation of mission b of series a (0x305c7).
F_305c7:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_3601a
	bsr	sm2_records		; (SM2.EXE's ship records, dralthi.i)
	move.w	d4,d0
	bsr	F_3f51e
	move.w	#$2d22,d0
	move.l	$9d7e(a5),d1
	bsr	f_3e96f
	move.l	d0,$9d88(a5)
	move.l	$5ce8(a5),$5d57(a5)
	bsr	F_30627
	moveq	#4,d0
	tst.w	d4
	beq	.c
	move.w	$c242(a5),d0
.c:	ifd	DISPLAY
	bsr	disp_3f068		; (cockpit drawn : departure.i)
	else
	bsr	f_3f068
	endc
	LEAVE

; --- start of the flight loop (0x6e29) ---------------------------------------------------------------
F_3f6f7:
	move.w	#1,$65a(a5)
	move.w	#1,$656(a5)
	clr.w	$658(a5)
	rts

; d0.w = p -> d0 = 1 if record p is missing or destroyed (+0x26 = 3) (0x45f74).
F_45f74:
	cmp.w	#-1,d0
	beq	.o
	mulu.w	#$2a,d0
	cmp.b	#3,$6e80+$26(a5,d0.l)
	beq	.o
	moveq	#0,d0
	rts
.o:	moveq	#1,d0
	rts

; d0.w = p, a0 = output -> d0 = 1 if the position of the ship of record p is known (0x460dc).
F_460dc:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	bsr	F_45353
	cmp.w	#-1,d0
	beq	.a
	OV	O_POS,d0,a0,d1
	move.l	a2,a1
	bsr	v_copy
	moveq	#1,d0
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45f74
	tst.w	d0
	bne	.z0
	move.w	d4,d0
	bsr	F_46068
	cmp.w	#-1,d0
	beq	.z
	mulu.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	move.l	a2,a1
	bsr	v_copy
	move.w	d4,d0
	mulu.w	#$2a,d0
	lea	$6e89(a5,d0.l),a0
	bsr	v_plus
	moveq	#1,d0
	bra	.f
.z:	move.l	a2,a0
	bsr	v_zero
.z0:	moveq	#0,d0
.f:	movem.l	(sp)+,d4/a2
	rts

F_22b25:				; d0.w = n : position of navigation point n (ships)
	mulu.w	#$19,d0
	lea	(a5,d0.l),a0
	move.w	$d25b(a0),d1
	beq	.n
	cmp.w	#4,d1
	bhi	.n
	move.b	$d25d(a0),d0
	ext.w	d0
	lea	$d263(a0),a0
	bra	F_460dc
.n:	moveq	#-1,d0
	rts

F_21aea:
	clr.l	$8d2b(a5)
	clr.b	$8d2a(a5)
	clr.l	$8d3a(a5)
	clr.b	$8d39(a5)
	rts

F_304a9:				; wingman : order 8 (flies with the player)
	clr.w	$6641(a5)
	st	$c284(a5)
	move.w	$662c(a5),d0
	cmp.w	#-1,d0
	beq	.f
	st	$c284(a5,d0.w)
	move.w	#-1,$6647(a5)
	moveq	#8,d1
	bsr	F_457a6
.f:	bra	F_21aea

; d0.w = v : start of wave v (0x30e9f).
F_30e9f:
	ENTER
	move.w	d0,d4
	move.w	d4,$c178(a5)
	move.w	d4,d0
	mulu.w	#$4d,d0
	add.w	#$687c,d0
	and.l	#$ffff,d0
	move.l	d0,d6			; f
	move.w	#-1,$660b(a5)
	cmp.b	#2,$6b(a5,d6.l)
	bne	.a
	move.w	#2,$660b(a5)
.a:	move.w	#$7fff,$31c2(a5)
	moveq	#1,d5
.i:	OW	O_TYPE,d5,d7
	beq	.in
	cmp.b	#-1,$c16e(a5,d5.w)
	beq	.in
	cmp.w	#12,d7
	blt	.b
	OW	$ae4c,d5,d0
	cmp.w	#5,d0
	bne	.b
	OW	$c974,d5,d0
	mulu.w	#$2a,d0
	move.b	#3,$6ea6(a5,d0.l)
.b:	cmp.w	#13,d7
	bne	.c
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	#$c754,d0
	bsr	f_70c4
.c:	OW	O_SCREEN_X,d5,d0
	cmp.w	#NO_SCREEN,d0
	beq	.d
	moveq	#-1,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.in
.d:	move.w	d5,d0
	bsr	F_286e6
.in:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.i
	bsr	F_487be
	clr.w	$bff6(a5)
	move.l	d6,d0
	bsr	F_30dfc
	moveq	#0,d5
.k:	moveq	#0,d0
	move.w	d5,d0
	add.w	d0,d0
	add.w	#$39,d0
	add.l	d6,d0
	move.w	(a5,d0.l),d0
	cmp.w	#-1,d0
	beq	.kn
	move.w	d4,d1
	bsr	F_3166d
.kn:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.k
	sf	dral_disguise
	moveq	#0,d5
.e:	move.b	$2d(a5,d6.l),d0
	cmp.b	#-1,d0
	beq	.en
	move.b	$2e(a5,d6.l),d1
	ext.w	d1
	tst.b	d0			; (SM2, 0x30c63 : a wave naming itself : the captured Dralthi is taken for a
	beq.s	.nd			;  Kilrathi's there, dralthi.i)
	cmp.w	$c178(a5),d1
	bne.s	.nd
	cmp.w	#DRAL_CLASS,$c242(a5)
	bne.s	.nd
	st	dral_disguise
	bra.s	.en
.nd:
	mulu.w	#$4d,d1
	move.b	d0,$687c+$1e(a5,d1.l)
.en:	addq.l	#2,d6
	addq.w	#2,d5
	cmp.w	#8,d5
	blt	.e
	moveq	#0,d5
	bra	.ns
.n:	move.w	d5,d0
	bsr	F_22b25
	addq.w	#1,d5
.ns:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d5
	blt	.n
	bsr	F_304a9
	clr.b	$c9c(a5)
	LEAVE

; d0.w = v, d1.w = object : view v on the object (0x2a1bd).
F_2a1bd:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	cmp.w	$6624(a5),d4
	bne	.a
	cmp.w	#4,d4
	bne	.f
	moveq	#1,d0
	sub.w	$c9d(a5),d0
	move.w	d0,$c9d(a5)
	bra	.f
.a:	cmp.w	#6,d4
	bne	.b
	cmp.w	#-1,$6626(a5)
	beq	.f
.b:	move.b	d5,$6600(a5)
	cmp.w	#4,d4
	bne	.c
	move.b	d5,d0
	ext.w	d0
	add.w	d0,d0
	cmp.w	#13,O_TYPE(a5,d0.w)
	bne	.c
	moveq	#8,d4
.c:	move.w	d4,$6624(a5)
	moveq	#10,d0
	cmp.w	#-1,d5
	beq	.r
	OW	O_RADIUS,d5,d1
	cmp.w	d0,d1
	ble	.r
	move.w	d1,d0
.r:	move.w	d0,$c42a(a5)
	cmp.w	#3,d4
	bls	.v
	ifd	DISPLAY
	cmp.w	#12,d4
	beq	.v12
	cmp.w	#9,d4
	beq	.v9
	cmp.w	#4,d4
	beq	.v4
	cmp.w	#10,d4
	beq	.v10
	cmp.w	#11,d4
	beq	.v11
	cmp.w	#15,d4			; (landing : like 11)
	beq	.v11
	cmp.w	#13,d4
	beq	.v13
	cmp.w	#7,d4
	beq	.v7
	cmp.w	#14,d4
	beq	.v14
	cmp.w	#6,d4
	beq	.v6
	cmp.w	#8,d4
	beq	.v8
	endc
	bra	.c2			; (view 5, 0x2a27d : only the attract demo's camera script could set it,
					;  it does not : nothing)
	ifd	DISPLAY
.v6:	moveq	#4,d0			; camera on the decoy (Return, 6643 = 1 ; 0x2a636) : full screen ;
	bsr	disp_3ea73		;  camera 600 to the right of the decoy 6626, the player's top, its
	move.w	$6626(a5),d4		;  front towards the decoy, still
	OV	O_RIGHT,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$25800,d0
	bsr	v_times
	OV	O_POS,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_plus
	OV	O_POS,d4,a0,d0		; front = pos(decoy) - camera
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_POS+12*CAMERA_OBJECT(a5),a0
	bsr	v_minus
	lea	O_TOP(a5),a0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	move.w	#$20,$9ea0(a5)
	clr.w	$9150(a5)
	bra	.c2
.v14:	moveq	#1,d0			; tactical (F6) : full screen, camera placed (0x2c530)
	bsr	p_view_tactical
	bra	.c2
.v8:	moveq	#4,d0			; (F5 / F9 on a capital ship, 0x2a5b6) full screen ; the camera's
	bsr	disp_3ea73		;  axes : right = 6600's, top = - its front, front = its top ; still
	move.b	$6600(a5),d4
	ext.w	d4
	OV	O_RIGHT,d4,a0,d0
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	OV	O_FRONT,d4,a0,d0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	bsr	v_neg
	OV	O_TOP,d4,a0,d0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	bra	.c2
.v7:	moveq	#4,d0			; target (F7) : full screen, axes of the camera = the
	bsr	disp_3ea73		;  player's, speed zero (camera : 0x2988d)
	moveq	#0,d0
	moveq	#CAMERA_OBJECT,d1
	bsr	F_27bc4
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	bra	.c2
.v4:	moveq	#4,d0			; chase (death of the player) : full screen ; camera 1 200
	bsr	disp_3ea73		;  behind object 6600, its axes, still
	tst.w	$3bce(a5)
	bne	.c2
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_FRONT,d0,a0,d1
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#-$4b000,d0
	bsr	v_times
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_POS,d0,a0,d1
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	bsr	v_plus
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_TOP,d0,a0,d1
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	moveq	#CAMERA_OBJECT,d0
	bsr	o_reorthonormalise
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	bra	.c2
.v9:	moveq	#6,d0			; (death of the player) full screen 320 x 200
	bsr	disp_3ea73
	bra	.c2
.v10:	moveq	#7,d0			; (ejection) inside the pod
	bsr	disp_3ea73
	bra	.c2
.v11:	moveq	#4,d0			; (ejection) towards the pod ; rotations of the camera zero
	bsr	disp_3ea73
	clr.w	$ce98(a5)
	clr.w	$ca3a(a5)
	clr.w	$d24a(a5)
	moveq	#1,d0
	move.w	d0,$6605(a5)
	move.w	d0,$6603(a5)
	move.w	d0,$6601(a5)
	bra	.c2
.v13:	moveq	#4,d0			; (pilot lost) player and 662C still ; camera with the axes
	bsr	disp_3ea73		;  of 6600, towards the leader of the player's wave (0x45353),
	lea	O_SPEED(a5),a0		;  10 below and 400 behind it, moving back by 35 per step
	bsr	v_zero
	move.w	$662c(a5),d0
	cmp.w	#-1,d0
	beq.s	.v13a
	OV	O_SPEED,d0,a0,d1
	bsr	v_zero
.v13a:	move.b	$6600(a5),d0
	ext.w	d0
	moveq	#CAMERA_OBJECT,d1
	bsr	F_27bc4
	move.w	$8cf4(a5),d0
	bsr	F_45353
	OV	O_POS,d0,a0,d1		; (0x26c90)
	moveq	#CAMERA_OBJECT,d0
	bsr	p_orient
	moveq	#CAMERA_OBJECT,d0
	moveq	#0,d1
	moveq	#-10,d2
	move.w	#-400,d3
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	F_26cfa
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#-$2300,d0
	bsr	v_times
	bra	.c2
.v12:	moveq	#4,d0			; (autopilot) full screen, camera ahead of the player
	bsr	disp_3ea73		;  (500 to the right, 2000 ahead), still, on him
	moveq	#0,d0
	moveq	#CAMERA_OBJECT,d1
	bsr	F_27bc4
	moveq	#0,d0
	move.w	#$1f4,d1
	moveq	#0,d2
	move.w	#$7d0,d3
	lea	O_POS+12*CAMERA_OBJECT(a5),a1
	bsr	F_26cfa
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	bsr	v_zero
	moveq	#CAMERA_OBJECT,d0	; (0x26c90)
	lea	O_POS(a5),a0
	bsr	p_orient
	bra.s	.c2
	endc
.v:	move.w	d4,d0
	ifd	DISPLAY
	bsr	disp_3ea73		; (cockpit on screen : departure.i)
	else
	bsr	f_3ea73
	endc
.c2:	cmp.w	#1,$3bce(a5)
	bne	.k
	clr.w	$3bce(a5)
	bsr	F_2988d
	move.w	#1,$3bce(a5)
	bra	.d
.k:	bsr	F_2988d
.d:	bsr	F_2a893
.f:	movem.l	(sp)+,d4-d5
	rts

; 0x5f6c : 6600 = the next ship (type >= 12) among the objects 0-9 after it (circular)
F_5f6c:
	move.b	$6600(a5),d0
	ext.w	d0
.n:	addq.w	#1,d0
	cmp.w	#9,d0
	ble.s	.t
	moveq	#0,d0
.t:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#$C,O_TYPE(a5,d1.w)
	blt.s	.n
	move.b	d0,$6600(a5)
	rts

F_2a1a4:				; view imposed (even the current one)
	move.w	#-1,$6624(a5)
	bra	F_2a1bd

F_6d7d:					; step, screen copied (B0 <= 1), rendering -> d0
	bsr	F_5515
	cmp.w	#1,$b0(a5)
	bgt	.r
	move.l	#$5415,d0
	bsr	call_display
.r:	bra	F_6b06

; Launch (0x3b4ee) : 40 steps (0x6d7d), the name of the mission growing (0x3e516, 0x53bb :
; display) ; in three parts so that a program can show each step : F_3b4ee_start,
; F_3b4ee_step (40 times), F_3b4ee_end.
LAUNCH_STEP	equ	$28
F_3b4ee:
	move.l	d4,-(sp)
	bsr	F_3b4ee_start
	moveq	#LAUNCH_STEP-1,d4
.l:	bsr	F_3b4ee_step
	dbra	d4,.l
	move.l	(sp)+,d4
	bra	F_3b4ee_end
F_3b4ee_start:
	handle_l	#9,#1,d0
	move.l	d0,$9d60(a5)
	move.w	#1,$ac(a5)
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1a4
	move.w	#$190,launch_size
	move.w	#1,$b0(a5)
	rts
F_3b4ee_step:
	bsr	F_6d7d
	tst.w	d0
	beq	.s
	move.l	#$3e516,d0
	bsr	call_display
	move.l	#$53bb,d0
	bsr	call_display
.s:	cmp.w	#$64,launch_size
	ble	.f
	sub.w	#10,launch_size
.f:	rts
F_3b4ee_end:
	move.l	#$5415,d0
	bsr	call_display
	clr.w	$ac(a5)
	SND	$b76f			; (0x83f6 : the sound effects stopped)
	move.l	#$83f6,d0
	bra	call_display

; d0.w = di : start of the flight loop (0x6e29, before the first turn).
F_loop_start:
	move.l	d4,-(sp)
	move.w	d0,d4
	move.w	#1,$b0(a5)
	move.w	#$a812,$8501(a5)
	bsr	F_3f6f7
	cmp.w	#-1,d4
	bne	.a
	move.w	$9560(a5),d0
	mulu.w	#$2a,d0
	move.b	$6e88(a5,d0.l),d4
	ext.w	d4
.a:	move.w	d4,d0
	bsr	F_30e9f
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1bd
	moveq	#0,d0
	moveq	#$3e,d1
	bsr	F_27bc4
	bsr	cursor_center
	clr.w	$c6(a5)
	clr.w	$ae(a5)
	move.l	(sp)+,d4
	rts

; Launch of a campaign mission (0x3c0bb) : music, cockpit view imposed, sound, 25 steps
; (0x6d7d) with the launch tube (0x3c000, 0x53bb, 0x24bba : display) ; AC = 1 during the
; launch (a key stops it : not modelled).
LAUNCH_C	equ	$19
F_3c0bb:
	move.l	d4,-(sp)
	bsr	F_3c0bb_start
	moveq	#LAUNCH_C-1,d4
.l:	bsr	F_3c0bb_step
	dbra	d4,.l
	move.l	(sp)+,d4
	bra	F_3c0bb_end
; (in three parts, so that a program can show each step : F_3c0bb_start, F_3c0bb_step
; 25 times, F_3c0bb_end)
F_3c0bb_start:
	move.l	d4,-(sp)		; the music (0x80db's piece, after the current one)
	bsr	F_80db
	moveq	#0,d4
	move.w	d0,d4
	SND	$7eeb,d4,#1,#0
	move.l	(sp)+,d4
	handle_l	#1,#7,d0
	move.l	d0,$9d58(a5)
	move.w	#1,$ac(a5)
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1a4
	SFX	#$5b6,#0,#$7f,#$40,#0,#$a	; the launch
	move.w	#1,$b0(a5)
	move.l	$25ba(a5),tube_v	; (local copy of the 4 words of 25BA ; growing step)
	move.l	$25be(a5),tube_v+4
	move.w	#1,tube_step
	clr.w	tube_k
	rts
F_3c0bb_step:
	move.l	a2,-(sp)
	bsr	F_6d7d
	tst.w	d0
	beq	.n
	lea	tube_v,a2
	moveq	#4-1,d0
.t:	move.w	d0,-(sp)
	move.w	(a2),tube_n		; (tube at distance tube_n : disp_3c000, cockpit.i)
	move.l	#$3c000,d0
	bsr	call_display
	move.w	tube_step,d0
	sub.w	d0,(a2)+
	move.w	(sp)+,d0
	dbra	d0,.t
	move.l	#$53bb,d0
	bsr	call_display
	move.l	#$24bba,d0
	bsr	call_display
.n:	move.w	tube_k,d0
	ext.l	d0
	divs	#5,d0
	swap	d0
	tst.w	d0
	bne.s	.p
	addq.w	#1,tube_step
.p:	addq.w	#1,tube_k
	move.l	(sp)+,a2
	rts
F_3c0bb_end:
	move.l	#$5415,d0
	bsr	call_display
	clr.w	$ac(a5)
	SND	$b76f			; (0x83f6 : the sound effects stopped)
	move.l	#$83f6,d0
	bra	call_display

; d0.w = a, d1.w = b : mission b of series a of the campaign (0x40514 : a = C256, b = C255) :
; preparation, launch, start of the loop (0x6e29(-1)) ; in three parts too : F_mission_start
; (d0, d1 : preparation, start of the launch), F_3c0bb_step (25 times), F_mission_end.
; d0.w = series, d1.w = mission : state of the campaign before the mission (the original : loading of the
; saved game) : table of the series (mission.bin, key $200 : CAMP.000 block 1) at DFCE (9A88), C256, C255.
; Keeps d0-d1.
campaign_state:
	movem.l	d0-d2/a0-a1,-(sp)
	move.b	d0,$c256(a5)
	move.b	d1,$c255(a5)
	move.w	#$200,d0
	bsr	views_cockpit
	moveq	#0,d0
	move.w	(a0)+,d0		; destination
	move.w	d0,$9a88(a5)
	lea	(a5,d0.l),a1
	move.w	(a0)+,d0
	bra.s	.s
.c:	move.b	(a0)+,(a1)+
.s:	dbra	d0,.c
	movem.l	(sp)+,d0-d2/a0-a1
	rts

F_mission:
	bsr	ms_set_campaign
	bsr	campaign_state
	bsr	F_305c7
	bsr	F_3c0bb
	moveq	#-1,d0
	bra	F_loop_start
F_mission_start:
	bsr	ms_set_campaign
	bsr	campaign_state
	bsr	F_305c7
	bra	F_3c0bb_start
F_mission_end:
	bsr	F_3c0bb_end
	moveq	#-1,d0
	bra	F_loop_start

; A TrainSim stage (0x41adb), up to the first turn of the loop ; in three parts too :
; F_stage_start (preparation, start of the launch), F_3b4ee_step (40 times), F_stage_end.
F_stage_trainsim:
	move.l	d4,-(sp)
	bsr	F_stage_start
	moveq	#LAUNCH_STEP-1,d4
.l:	bsr	F_3b4ee_step
	dbra	d4,.l
	move.l	(sp)+,d4
	bra	F_stage_end
F_stage_start:
	move.w	#1,$3077(a5)
	bsr	F_6b9b
	moveq	#0,d0
	move.w	$3079(a5),d1
	bsr	F_305c7
	bra	F_3b4ee_start
; New campaign ([3004], after the launch of the stage) : time 100, D22C = byte [49EC + 0x6F [BFF8]] + 1,
; D24E = 4, C430 = C988 = C432 = C98A = 0, next wave forced (660B = 2, 0x312dd), time 25.
ts_forced_wave:
	move.w	#$64,$9d96(a5)
	moveq	#0,d0
	move.w	$bff8(a5),d0
	mulu	#$6f,d0
	move.b	$49ec+1(a5,d0.l),d1	; (low byte of the word +0x10 of the class record)
	addq.b	#1,d1
	move.b	d1,$d22c(a5)
	move.b	#4,$d24e(a5)
	clr.w	$c430(a5)
	clr.w	$c988(a5)
	clr.w	$c432(a5)
	clr.w	$c98a(a5)
	move.w	#2,$660b(a5)
	bsr	F_312dd
	move.w	#$19,$9d96(a5)
	rts

F_stage_end:
	bsr	F_3b4ee_end
	tst.w	$3004(a5)
	beq	.a
	bsr	ts_forced_wave		; (new campaign : forced wave, trainsim.i)
.a:	move.l	#$221a9,d0
	bsr	call_display
	move.l	#$221a9,d0
	bsr	call_display
	move.w	$307b(a5),d0
	bra	F_loop_start

	section	bss
ms_base:	ds.l	1		; address of the current campaign's section in data_mission
launch_size: ds.w	1		; size of the name of the mission (400 to 100)
tube_v:		ds.w	4		; launch of the campaign : distances of the tube (0x3c0bb)
tube_step:	ds.w	1
tube_k:		ds.w	1		; (number of the launch step)
tube_n:		ds.w	1		; (distance passed to the display of the tube : disp_3c000)
	section	text
