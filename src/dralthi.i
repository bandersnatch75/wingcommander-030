; dralthi.i - the captured Dralthi of Secret Missions 2 (class 10 flown by the player : missions 4-1, 4-2, 5-2,
; 7-1 ; docs/decisions.md 2026-12-17). SM2.EXE gives it the cockpit 5 (PCSHIP.V05, 0x3ef53) : a sixth entry in its
; tables per cockpit, which WC.EXE's DGROUP (the port's a5 segment) does not have, the next table following at once.
; - The tables : cockpit 5's entries take the place of cockpit 4's (the TrainSim's) while it is loaded (dral_tables) ;
;   CK_SLOT gives the entry of the loaded cockpit. BFF4 itself is 5, as in SM2.EXE.
; - The ships : SM2.EXE's records where they differ (the Dralthi's guns, missiles, energy, shields, armour ; the Hhriss,
;   the Snakeir ; the Raptor's and Jalthi's turns), in SM2 only (sm2_records) ; the Dralthi's points of departure are
;   numbered from DRAL_MOUNT (WC.EXE's own tables are full).
; - The disguise (its [0F27]) : at a navigation point whose record says so, the Kilrathi (team 1) do not see a ship of
;   class 10 of the other side, until one of its shots hits one of them (dral_seen).
; Included before ia.i (macros).

DRAL_CLASS	equ	10
DRAL_COCKPIT	equ	5
DRAL_MOUNT	equ	$40		; (points of departure $40 to $46 : dral_points, dral_places)
DRAL_POINTS	equ	7		; (others, beyond: WC.EXE's tables read as it would)

; \1 = data register : entry of the loaded cockpit (BFF4) in the tables per cockpit
CK_SLOT	macro
	move.b	$bff4(a5),\1
	ext.w	\1
	cmp.w	#DRAL_COCKPIT,\1
	bne.s	.ck\@
	moveq	#4,\1
.ck\@:
	endm

; d0.w = 2 s, d1.w = 2 i : to \1 if the disguise hides s from i. Keeps the registers.
DRAL_HIDDEN macro
	tst.b	dral_disguise
	beq.s	.dr\@
	bsr	dral_hidden
	beq	\1
.dr\@:
	endm

; -> Z = 1 if hidden (dral_disguise set)
dral_hidden:
	cmp.w	#DRAL_CLASS,O_CLASS(a5,d0.w)
	bne.s	.f
	cmp.w	#1,O_TEAM(a5,d1.w)
.f:	rts

; d0.w = shooter, d1.w = the ship its shot hits (0x2b5ac) : a Kilrathi hit by the Dralthi : the disguise is over.
; Keeps the registers.
dral_seen:
	tst.b	dral_disguise
	beq.s	.f
	movem.l	d0-d1,-(sp)
	add.w	d0,d0
	add.w	d1,d1
	tst.w	O_TEAM(a5,d0.w)
	bne.s	.n
	bsr.s	dral_hidden
	bne.s	.n
	sf	dral_disguise
.n:	movem.l	(sp)+,d0-d1
.f:	rts

; The cockpit BFF4 : its entries in the tables (cockpit 5 : in those of cockpit 4, saved first ; another : cockpit
; 4's back). Which ones are there is read in the tables (DRAL_MARK), whatever reloaded the DGROUP. Keeps the registers.
DRAL_MARK	equ	$470c+8*4	; (left screen of cockpit 4 : 48 for the TrainSim, 0 for the Dralthi)
dral_tables:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	dral_ck5,a0
	lea	dral_ck4,a2
	cmp.b	#DRAL_COCKPIT,$bff4(a5)
	bne.s	.back
	tst.w	DRAL_MARK(a5)
	beq.s	.f
	bsr.s	pt_save
	bsr.s	pt_set
	bra.s	.f
.back:	tst.w	DRAL_MARK(a5)
	bne.s	.f
	bsr.s	pt_back
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; Lists of changes of the DGROUP (address in a5, size, data ; even ; 0, 0 : the end). a0 = the list, a2 = a buffer :
; pt_save : the bytes to change into the buffer ; pt_set : the list's data put in ; pt_back : the buffer's put back.
; Modify d0-d2/a1 (a0, a2 kept).
pt_save:
	movem.l	a0/a2,-(sp)
	bsr.s	pt_next
	beq.s	.f
.c:	move.b	(a1)+,(a2)+
	subq.w	#1,d0
	bne.s	.c
	add.w	d1,a0			; (the data not read)
	bsr.s	pt_even
	bne.s	.c
.f:	movem.l	(sp)+,a0/a2
	rts
pt_even:
	move.l	a0,d2			; (to the next even address)
	addq.l	#1,d2
	bclr	#0,d2
	move.l	d2,a0
; a0 = an entry -> a0 = its data, a1 = its place, d0.w = d1.w = its size ; Z = 1 : the end
pt_next:
	moveq	#0,d0
	move.w	(a0)+,d0
	lea	(a5,d0.l),a1
	move.w	(a0)+,d1
	move.w	d1,d0
	rts
pt_set:
	move.l	a0,-(sp)
	bsr.s	pt_next
	beq.s	.f
.c:	move.b	(a0)+,(a1)+
	subq.w	#1,d0
	bne.s	.c
	bsr.s	pt_even
	bne.s	.c
.f:	move.l	(sp)+,a0
	rts
pt_back:
	movem.l	a0/a2,-(sp)
	bsr.s	pt_next
	beq.s	.f
.c:	move.b	(a2)+,(a1)+
	subq.w	#1,d0
	bne.s	.c
	add.w	d1,a0
	bsr.s	pt_even
	bne.s	.c
.f:	movem.l	(sp)+,a0/a2
	rts

; Preparation of a mission : the records of the classes as in SM2.EXE (SM2 : sm2_classes, its table at 0x4CAC) or as
; in WC.EXE (Vega, SM1 ; also SM2.EXE's for the other classes : the Tiger's Claw and the Star post only numbered their
; points of departure otherwise). Keeps the registers.
sm2_records:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	sm2_classes,a0
	lea	sm2_wc,a2
	cmp.w	#2,campaign_num
	bne.s	.back
	tst.b	sm2_on
	bne.s	.set
	st	sm2_on
	bsr	pt_save
.set:	bsr	pt_set			; (again after a DGROUP loaded)
	bra.s	.f
.back:	tst.b	sm2_on
	beq.s	.f
	sf	sm2_on
	bsr	pt_back
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; d3.w = point of departure -> a0 = its place (x, y) on the weapons screen (WC.EXE's table at 6452). Modifies d3.
dral_place:
	lea	$6452(a5),a0
	sub.w	#DRAL_MOUNT,d3
	bmi.s	.wc
	cmp.w	#DRAL_POINTS,d3
	bhs.s	.wc
	lea	dral_places(pc),a0
	bra.s	.p
.wc:	add.w	#DRAL_MOUNT,d3
.p:	lsl.w	#2,d3
	and.l	#$ffff,d3
	add.l	d3,a0
	rts
dral_places:	dc.w	30,23, 40,23, 17,24, 25,30, 35,35, 46,30, 52,24	; (its 674C, entries 33 to 39)
dral_points:	dc.w	-40,30,20, 40,30,20, -100,30,-20, -60,30,-30		; right, top, front (its 65D2)
	dc.w	0,30,-50, 60,30,-30, 100,30,-20

; Damage of the fighter in the hangar (0x396c5, its 23AC) : image of block 5 of PCSHIP.V05, x, y (5 bytes, like 20B0)
dral_damage:
	dc.b	3,0,8,0,60, 3,0,5,0,63, 3,0,67,0,58, 3,0,135,0,69, 3,0,158,0,76, 3,0,205,0,59, 3,0,238,0,62, 3,0,250,0,60
	dc.b	3,1,92,0,63, 3,1,134,0,58, 4,0,20,0,9, 4,0,24,0,39, 4,0,39,0,35, 4,0,40,0,55, 4,0,48,0,48, 4,0,49,0,29
	dc.b	4,0,56,0,25, 4,0,54,0,47, 4,0,75,0,46, 4,0,93,0,47, 4,0,136,0,49, 4,0,174,0,54, 4,0,183,0,44, 5,0,3,0,23
	dc.b	5,0,25,0,20, 5,0,8,0,52, 5,0,53,0,37, 6,0,172,0,44, 7,0,134,0,49, 1,0,53,0,32, 0,0,2,0,15, 2,0,2,0,34
	even
; SM2.EXE's records (its table at 0x4CAC) where they differ from WC.EXE's, in 68000 order : turning speeds of the Raptor
; and the Jalthi (+0x20 pitch, +0x22 yaw, +0x24 roll) ; the Dralthi : energy, weapons (+0x28 : count ; 5 bytes each :
; type, point of departure, state), shields (+0x5B), armour (+0x5F) ; the Hhriss (WC.EXE's class 14 is a big ship, "Spikeri",
; unarmed) and the Snakeir : the whole. Points of departure 33 to 39 : DRAL_MOUNT and on (dral_points).
sm2_classes:
; class 3, Raptor
	dc.w	$49dc+$6f*3+$20,6
	dc.b	0,8,0,7,0,8		; +$20:8 +$22:7 +$24:8
; class 10, Dralthi
	dc.w	$49dc+$6f*10+$c,4
	dc.b	0,4,69,192		; +$c:280000
	dc.w	$49dc+$6f*10+$29,4
	dc.b	0,26,0,64		; +$29:26 +$2b:64
	dc.w	$49dc+$6f*10+$2e,4
	dc.b	0,26,0,65		; +$2e:26 +$30:65
	dc.w	$49dc+$6f*10+$33,14
	dc.b	0,29,0,67,1,0,29,0,68,0,0,29,0,69		; +$33:29 +$35:67 +$37:1 +$38:29 +$3a:68 +$3c:0 +$3d:29 +$3f:69
	dc.w	$49dc+$6f*10+$42,9
	dc.b	0,28,0,66,1,0,28,0,70		; +$42:28 +$44:66 +$46:1 +$47:28 +$49:70
	even
	dc.w	$49dc+$6f*10+$5b,2
	dc.b	0,60		; +$5b:60
	dc.w	$49dc+$6f*10+$5f,8
	dc.b	0,75,0,70,0,55,0,55		; +$5f:75 +$61:70 +$63:55 +$65:55
; class 13, Jalthi
	dc.w	$49dc+$6f*13+$20,6
	dc.b	0,7,0,7,0,7		; +$20:7 +$22:7 +$24:7
; class 14, Hhriss
	dc.w	$49dc+$6f*14+$2,22
	dc.b	0,12,0,160,0,180,4,0,0,3,0,4,69,192,0,7,31,64,0,38,0,30		; +$2:12 +$4:160 +$6:180 +$8:1024 +$a:3 +$c:280000 +$10:7 +$12:8000 +$14:38 +$16:30
	dc.w	$49dc+$6f*14+$1c,17
	dc.b	0,0,3,76,0,12,0,10,0,15,5,120,8,0,25,0,41		; +$1c:844 +$20:12 +$22:10 +$24:15 +$26:1400 +$28:8 +$29:25 +$2b:41
	even
	dc.w	$49dc+$6f*14+$2e,4
	dc.b	0,25,0,44		; +$2e:25 +$30:44
	dc.w	$49dc+$6f*14+$33,4
	dc.b	0,26,0,42		; +$33:26 +$35:42
	dc.w	$49dc+$6f*14+$38,4
	dc.b	0,26,0,43		; +$38:26 +$3a:43
	dc.w	$49dc+$6f*14+$3d,9
	dc.b	0,31,0,31,1,0,29,0,31		; +$3d:31 +$3f:31 +$41:1 +$42:29 +$44:31
	even
	dc.w	$49dc+$6f*14+$5b,12
	dc.b	0,150,0,180,0,180,0,140,0,170,0,170		; +$5b:150 +$5d:180 +$5f:180 +$61:140 +$63:170 +$65:170
; class 19, Snakeir
	dc.w	$49dc+$6f*19+$4,6
	dc.b	1,244,58,152,16,0		; +$4:500 +$6:15000 +$8:4096
	dc.w	$49dc+$6f*19+$26,7
	dc.b	58,152,8,0,31,0,47		; +$26:15000 +$28:8 +$29:31 +$2b:47
	even
	dc.w	$49dc+$6f*19+$2e,4
	dc.b	0,31,0,47		; +$2e:31 +$30:47
	dc.w	$49dc+$6f*19+$33,4
	dc.b	0,27,0,48		; +$33:27 +$35:48
	dc.w	$49dc+$6f*19+$38,4
	dc.b	0,27,0,49		; +$38:27 +$3a:49
	dc.w	$49dc+$6f*19+$3d,4
	dc.b	0,27,0,50		; +$3d:27 +$3f:50
	dc.w	$49dc+$6f*19+$42,4
	dc.b	0,27,0,51		; +$42:27 +$44:51
	dc.w	$49dc+$6f*19+$47,4
	dc.b	0,27,0,52		; +$47:27 +$49:52
	dc.w	$49dc+$6f*19+$4c,4
	dc.b	0,27,0,53		; +$4c:27 +$4e:53
	dc.w	$49dc+$6f*19+$5b,12
	dc.b	1,114,1,114,1,24,0,240,1,104,1,104		; +$5b:370 +$5d:370 +$5f:280 +$61:240 +$63:360 +$65:360
; the name of class 14 (WC.EXE's "Spikeri", which no mission of Vega or SM1 meets)
	dc.w	$6551,7
	dc.b	"Hhriss",0
	even
	dc.w	0,0

; Cockpit 5 : place (the entry of cockpit 4), size, data of each table
dral_ck5:
	dc.w	$463c,128			; gauges (8 x 16 bytes : 6 words, 4 bytes)
	dc.w	2,206,6,252,8,47
	dc.b	10,0,1,0
	dc.w	3,66,6,112,8,47
	dc.b	10,0,1,0
	dc.w	3,274,10,283,14,9
	dc.b	11,0,2,0
	dc.w	3,274,27,283,30,9
	dc.b	15,0,6,0
	dc.w	3,262,19,270,22,9
	dc.b	13,0,4,0
	dc.w	3,286,19,294,22,9
	dc.b	14,0,5,0
	dc.w	3,269,5,287,9,19
	dc.b	9,0,0,0
	dc.w	3,269,32,287,36,19
	dc.b	16,0,7,0
	dc.w	$43a2,14
	dc.w	-99,-99,117,-99,112,-99,-99		; lights : x
	dc.w	$43e8,14
	dc.w	-99,-99,13,-99,134,-99,-99		; y
	dc.w	$4412,7
	dc.b	1,1,12,1,17,1,1		; images, off
	even
	dc.w	$4435,7
	dc.b	1,1,3,1,8,1,1		; on
	even
	dc.w	$46cc,4
	dc.w	-99,-99		; fields
	dc.w	$46e0,4
	dc.w	-99,-99
	dc.w	$46f4,4
	dc.w	-99,-99
	dc.w	$4708,4
	dc.w	51,99
	dc.w	$472c,8
	dc.w	0,124,73,189		; left screen
	dc.w	$4754,8
	dc.w	246,124,319,189		; right screen
	dc.w	$478c,12
	dc.w	159,20,145,7,173,33		; radar
	dc.w	$47b8,8
	dc.w	120,152,203,199		; additional screen
	dc.w	$47d0,4
	dc.b	154,0,187,0		; its middle (PC words)
	dc.w	$790,4
	dc.w	18,34		; top of the view
	dc.w	$7f8,16
	dc.w	35,20,90,146,209,151,229,180		; cracks
	dc.w	$64de,4
	dc.w	0,16		; weapons
	dc.w	0,0

	section	bss
dral_ck4:	ds.b	400		; (the entries of cockpit 4)
sm2_wc:		ds.b	256		; (WC.EXE's bytes under sm2_classes)
sm2_on:		ds.b	1		; the records are SM2's
dral_disguise:	ds.b	1		; the Kilrathi are deceived ([0F27] = 0 in SM2.EXE)
	even
	section	text
