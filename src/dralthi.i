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
	lea	dral_places,a0
	bra.s	.p
.wc:	add.w	#DRAL_MOUNT,d3
.p:	lsl.w	#2,d3
	and.l	#$ffff,d3
	add.l	d3,a0
	rts
; SM2.EXE's data, read from the player's copy (WCDATA\SM2.DAT, make_sm2.py ; sm2_data, datafiles.i), in 68000 order :
; - dral_places, dral_points : its points of departure 33 to 39 (weapons screen, its 674C : x, y ; firing, its 65D2 :
;   right, top, front), DRAL_MOUNT + 0 to 6 here ;
; - dral_damage : damage of the fighter in the hangar (0x396c5, its 23AC) : image of block 5 of PCSHIP.V05, x, y (5 bytes,
;   like 20B0) ;
; - sm2_classes : its ship records (its 4CAC) where they differ from WC.EXE's, a list of changes of the DGROUP
;   (pt_set) : turning speeds of the Raptor and the Jalthi ; the Dralthi : energy, weapons, shields, armour ; the Hhriss
;   (WC.EXE's class 14 is a big ship, "Spikeri", unarmed) and the Snakeir : the whole ; the name of class 14 ("Spikeri",
;   which no mission of Vega or SM1 meets, -> "Hhriss") ;
; - dral_ck5 : cockpit 5's entries of the tables per cockpit, a list too, at the places of cockpit 4's (dral_tables) :
;   gauges, lights, fields, screens, radar, top of the view, cracks, weapons.
dral_places	equ	sm2_data+SM2_PLACES
dral_points	equ	sm2_data+SM2_POINTS
dral_damage	equ	sm2_data+SM2_DAMAGE
sm2_classes	equ	sm2_data+SM2_CLASSES
dral_ck5	equ	sm2_data+SM2_CK5

	section	bss
dral_ck4:	ds.b	400		; (the entries of cockpit 4)
sm2_wc:		ds.b	256		; (WC.EXE's bytes under sm2_classes)
sm2_on:		ds.b	1		; the records are SM2's
dral_disguise:	ds.b	1		; the Kilrathi are deceived ([0F27] = 0 in SM2.EXE)
	even
	section	text
