; mission_end.i - end of a campaign mission (0x40514 : 0x3f63c before the debriefing, 0x40143 and
; 0x40301 after ; model : mission.F_3f63c, F_40143, F_40301)
; Release (view, scenery, asteroids, objects, images), records of the player and the wingmen (missions,
; kills, thresholds), outcome of the mission (points, next mission or series, medal). The scenes
; that follow : the commander's debriefing (briefing.i), a wingman's funeral (funeral.i) ;
; ceremonies, return to the bar : to do.

	section	text

; End of the mission (0x3f63c, if 2E12) : the view's buffer, scenery (9F46, objects 2E08), asteroids
; (0x487be), objects 0 to 63 (0x286e6), images of the lists 2CDA / 2D22, escort 3, image pointers of the
; classes reset.
F_3f63c:
	tst.w	$2e12(a5)
	beq	.f
	ENTER
	clr.w	$2e12(a5)
	move.l	#$5363,d0
	bsr	call_display
	clr.w	$c2(a5)
	clr.l	$9f46(a5)		; (0x3ef82 : 0x70c4)
	moveq	#0,d4
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	$2e08(a5,d0.w),d5
	cmp.w	#-1,d5
	beq.s	.d1
	move.w	#-1,$2e08(a5,d0.w)
	OLS	$c754,d5,#0,d0		; (0x3eeb7 : image released, end of the object)
	move.w	d5,d0
	bsr	F_286e6
.d1:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.d
	bsr	F_487be
	moveq	#0,d4
.o:	move.w	d4,d0
	bsr	F_286e6
	addq.w	#1,d4
	cmp.w	#$40,d4
	blt.s	.o
	lea	$2cda(a5),a0		; (0x3f66b)
	bsr	F_3e946
	lea	$2d22(a5),a0
	bsr	F_3e946
	moveq	#3,d0
	bsr	f_30afb
	moveq	#0,d0
	move.l	d0,$5667(a5)
	move.l	d0,$57b4(a5)
	move.l	d0,$5745(a5)
	move.l	d0,$5618(a5)
	move.l	d0,$5765(a5)
	move.l	d0,$56f6(a5)
	move.l	$5ea4(a5),d0
	move.l	d0,$5e35(a5)
	move.l	d0,$5dc6(a5)
	move.l	d0,$5c79(a5)
	move.l	d0,$5c0a(a5)
	move.l	$5ce8(a5),$5d57(a5)
	LEAVE
.f:	rts

; d0.w = p, d1.w = n, d2.w = k : record of pilot p (98CA + 2 p) : missions + n, kills + k (0x40120).
F_40120:
	add.w	d0,d0
	moveq	#0,d3
	move.w	$98ca(a5,d0.w),d3
	add.w	d1,$20(a5,d3.l)
	add.w	d2,$22(a5,d3.l)
	rts

; Records (0x40143) : player (C240) : kill thresholds 5 (C250) and 25 (C251), class flown (C24C),
; missions (1, 5, 10, 15 : C24B, C252 to C254), kills (+ 9E12 ; step of 5 -> C27C + 1) ; wingmen
; 0-7 : the mission's one (662C, D1A2) one mission and 9E16 kills, the others alive (C260) :
; draw of 0 to 2 missions (0 : nothing), kills 0 to 9E12.
F_40143:
	ENTER
	moveq	#0,d6
	move.w	$c240(a5),d6		; the player's record
	lea	(a5,d6.l),a2
	move.w	$22(a2),d4		; kills
	move.w	$9e12(a5),d5		; of the mission
	move.w	d4,d0
	add.w	d5,d0
	cmp.w	#5,d4
	bge.s	.v2
	cmp.w	#5,d0
	blt.s	.v2
	move.b	#1,$c250(a5)
	bra.s	.v3
.v2:	cmp.w	#$19,d4
	bge.s	.v3
	cmp.w	#$19,d0
	blt.s	.v3
	move.b	#1,$c251(a5)
.v3:	move.w	$c242(a5),d0
	tst.b	$c24c(a5,d0.w)
	bne.s	.c
	move.b	#1,$c24c(a5,d0.w)
.c:	ext.l	d4
	divs	#5,d4			; (steps of 5)
	addq.w	#1,$20(a2)
	move.w	$20(a2),d0
	cmp.w	#1,d0
	bne.s	.m5
	move.b	#1,$c24b(a5)
	move.b	#1,$c252(a5)
	bra.s	.m
.m5:	cmp.w	#5,d0
	bne.s	.m10
	move.b	#1,$c252(a5)
	bra.s	.m
.m10:	cmp.w	#10,d0
	bne.s	.m15
	move.b	#1,$c253(a5)
	bra.s	.m
.m15:	cmp.w	#15,d0
	bne.s	.m
	move.b	#1,$c254(a5)
.m:	add.w	d5,$22(a2)
	move.w	$22(a2),d0
	ext.l	d0
	divs	#5,d0
	cmp.w	d4,d0
	ble.s	.a
	addq.w	#1,$c27c(a5)
.a:	moveq	#0,d7			; wingmen
.al:	move.w	$662c(a5),d0
	cmp.w	#-1,d0
	beq.s	.a2
	move.b	$d1a2(a5,d0.w),d0
	ext.w	d0
	cmp.w	d7,d0
	bne.s	.a2
	move.w	d7,d0
	moveq	#1,d1
	move.w	$9e16(a5),d2
	bsr	F_40120
	bra.s	.a4
.a2:	move.w	d7,d0
	add.w	d0,d0
	tst.w	$c260(a5,d0.w)
	bne.s	.a4
	moveq	#2,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d4			; missions
	moveq	#0,d2
	tst.w	d4
	beq.s	.a3
	move.w	$9e12(a5),d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d2
.a3:	move.w	d7,d0
	move.w	d4,d1
	bsr	F_40120
.a4:	addq.w	#1,d7
	cmp.w	#8,d7
	blt.s	.al
	LEAVE

; 0x406e0 : next series and mission kept, those of the mission (fm_a, fm_b) put back ; without
; ejection (2FFE), promotion (0x406fa) -> d0 = 1 : the commander's debriefing follows, 0 else.
fm_before_debrief:
	move.b	$c256(a5),fm_ns
	move.b	$c255(a5),fm_nm
	move.b	fm_a,$c256(a5)
	move.b	fm_b,$c255(a5)
	moveq	#0,d0
	tst.w	$2ffe(a5)
	bne.s	.f
	ENTER
	moveq	#5,d0			; (draw of 0 to 5 ; C27C + draw > 7 : promotion possible)
	moveq	#0,d1
	bsr	F_ae23
	add.w	$c27c(a5),d0
	cmp.w	#7,d0
	bls.s	.p
	clr.w	$c27c(a5)
	moveq	#0,d1
	move.w	$c240(a5),d1
	move.w	$1e(a5,d1.l),d1		; rank
	moveq	#0,d0
	tst.w	$9d90(a5)
	bne.s	.p1
	cmp.w	#3,d1
	blt.s	.p2
	bra.s	.p3
.p1:	ble.s	.p3
	cmp.w	#4,d1
	bge.s	.p3
.p2:	moveq	#1,d0
.p3:	move.w	d0,$2ffc(a5)
	tst.w	$2ffa(a5)
	bne.s	.p4
	tst.w	d0
	beq.s	.p5
.p4:	moveq	#1,d0
.p5:	move.w	d0,$2ffa(a5)
.p:	moveq	#1,d0
	LEAVE
.f:	rts

; d0.w = debriefing played : promoted (2FFC) -> rank + 1. (Then the scenes that follow, the series and
; mission of the one just ended : a wingman's funeral... ; finally fm_next.)
fm_after_debrief:
	tst.w	d0
	beq.s	.r
	tst.w	$2ffc(a5)
	beq.s	.r
	moveq	#0,d1
	move.w	$c240(a5),d1
	addq.w	#1,$1e(a5,d1.l)
.r:	rts

; Start of a loop of 0x40514 (before the bar) : flags of the end of the mission reset (3006, 3008 = -1 ;
; 2FFA to 3000, 2FFE = 0), 1BB6 = 0.
fm_loop_start:
	move.w	#-1,$3006(a5)
	move.w	#-1,$3008(a5)
	clr.l	$2ffa(a5)		; (2FFA, 2FFC)
	clr.l	$2ffe(a5)		; (2FFE, 3000)
	clr.w	$1bb6(a5)
	rts

; After the debriefing, a wingman's funeral and the colonel's office (0x35e33 if 2FFA = 1 : briefing.i
; office_*, played before by the caller), the medal ceremony (0x33511 if 3006 : briefing.i medal_*, the same)
; and the cinematic of the end of the series (0x4847b if 3008 : briefing.i cine_*, the same) (0x4077a to
; 0x40845) ; the end of the campaign (next series -1) : flight_game.s end_play, not here ; date
; (0x40473), the other pilots in the TrainSim (0x40c66), 1BB6 = 1.
; -> d0 = 0
fm_between:
	bsr	F_40473
	bsr	sm2_between
	bsr	F_40c66
	move.w	#1,$1bb6(a5)
	moveq	#0,d0
	rts

; Secret Missions 2, its two new pilots (SM2.EXE 0x3fff3, called here ; WC.EXE has nothing of it) : as the
; series opens (mission 0), 3 : Bossman (2) killed ; 4 : Jazz takes his record, 5 : Doomsday Paladin's (5), alive.
sm2_between:
	cmp.w	#2,campaign_num
	bne.s	.f
	tst.b	$c255(a5)
	bne.s	.f
	cmp.b	#4,$c256(a5)
	beq	sm2_jazz
	bgt.s	.d
	cmp.b	#3,$c256(a5)
	bne.s	.f
	movem.l	d0-d2,-(sp)
	moveq	#2,d0
	bsr	F_30447
	movem.l	(sp)+,d0-d2
.f:	rts
.d:	cmp.b	#5,$c256(a5)
	bne.s	.f
sm2_doomsday:
	movem.l	d0/a0-a1,-(sp)
	lea	sm2_r_doomsday,a0
	lea	$9912+5*$26(a5),a1
	clr.w	$c260+2*5(a5)
	bra.s	sm2_copy
sm2_jazz:
	movem.l	d0/a0-a1,-(sp)
	lea	sm2_r_jazz,a0
	lea	$9912+2*$26(a5),a1
	clr.w	$c260+2*2(a5)
sm2_copy:
	moveq	#$26-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	movem.l	(sp)+,d0/a0-a1
	rts

; A game of SM2 loaded (campaign_num set) : a save from before sm2_between has the old pilots in series 3 and
; more : put right. (The original, 0x364c0, copies the records at every load : the new pilots' missions and kills
; lost ; here kept.) A death noted since the series opened (C260 : 4 x series + mission) : kept, his own.
sm2_loaded:
	cmp.w	#2,campaign_num
	bne.s	.f
	move.w	d0,-(sp)
	cmp.b	#3,$c256(a5)
	blt.s	.e
	bgt.s	.j
	tst.w	$c260+2*2(a5)		; series 3 : Bossman dead since its first mission
	bne.s	.e
	move.w	#4*3,$c260+2*2(a5)
	bra.s	.e
.j:	cmp.b	#'J',$9912+2*$26+$e(a5)
	beq.s	.d
	move.w	$c260+2*2(a5),d0
	bsr	sm2_jazz
	cmp.w	#4*4,d0
	blt.s	.d
	move.w	d0,$c260+2*2(a5)
.d:	cmp.b	#5,$c256(a5)
	blt.s	.e
	cmp.b	#'D',$9912+5*$26+$e(a5)
	beq.s	.e
	move.w	$c260+2*5(a5),d0
	bsr	sm2_doomsday
	cmp.w	#4*5,d0
	blt.s	.e
	move.w	d0,$c260+2*5(a5)
.e:	move.w	(sp)+,d0
.f:	rts

; Their records, as in 9912 : name, callsign (+ $E), rank, missions, kills (+ $1E ; the words at + $1C and + $24,
; read by nothing here, in the file's order). Facts about them, written here : the player need not copy SM2.EXE.
	even
sm2_r_doomsday:	dc.b	"MONTCLAIR",0,0,0,0,0
		dc.b	"DOOMSDAY",0,0,0,0,0,0, 0,0
		dc.w	0,7,11
		dc.b	2,0
sm2_r_jazz:	dc.b	"COLSON",0,0,0,0,0,0,0,0
		dc.b	"JAZZ",0,0,0,0,0,0,0,0,0,0, 1,0
		dc.w	1,4,5
		dc.b	2,0

; Date (0x40473) : record [9558] (day, year) + 0 or 1 day, + 5 more at the start of a series (C255 = 0) ;
; past day 365, the next year.
F_40473:
	moveq	#1,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.b	$c255(a5)
	bne.s	.a
	addq.w	#5,d0
.a:	moveq	#0,d1
	move.w	$9558(a5),d1
	add.w	d0,(a5,d1.l)
	cmp.w	#$16e,(a5,d1.l)
	blt.s	.f
	sub.w	#$16d,(a5,d1.l)
	addq.w	#1,2(a5,d1.l)
.f:	rts

; Between two missions, 3 pilots play the TrainSim (0x40c66) : pilot drawn among 14 (0xae23(14) : not the
; player 8, not a dead wingman C260 ; one absent from the table only 20 times in 100, rand() of C) ; his
; score (his entry, else entry 0xae23(5)) + 50 + 0x86b6(gap / d) x d, gap = first score + 2000 - that
; score, d doubled while gap / d > 30 000 (kept from one pilot to the next) ; written (0x40b68).
F_40c66:
	ENTER
	moveq	#1,d6			; d
	moveq	#3-1,d7
.p:	moveq	#$e,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d4			; pilot
	cmp.w	#8,d4
	beq.s	.p
	bgt.s	.t
	add.w	d0,d0
	tst.w	$c260(a5,d0.w)		; (dead wingman)
	bne.s	.p
.t:	move.w	d4,d0
	bsr	ts_40b42
	tst.w	d0
	bpl.s	.k
	bsr	percent			; (absent from the table : 20 times in 100)
	cmp.w	#$14,d0
	bgt.s	.p
	move.w	d4,d0
	bsr	ts_40b42
	tst.w	d0
	bpl.s	.k
	moveq	#5,d0
	moveq	#0,d1
	bsr	F_ae23
.k:	move.w	d0,d5			; entry
	moveq	#0,d0
	bsr	ts_score
	move.l	d0,d3
	add.l	#$7d0,d3
	move.w	d5,d0
	bsr	ts_score
	move.l	d0,a2			; (his score)
	sub.l	d0,d3			; gap
.d:	move.l	d3,d0
	move.w	d6,d1
	ext.l	d1
	divs.l	d1,d0
	cmp.l	#$7530,d0
	ble.s	.r
	add.w	d6,d6
	bra.s	.d
.r:	bsr	m_random		; (0x86b6 : d0.w = n)
	move.w	d6,d1
	ext.l	d1
	muls.l	d1,d0
	add.l	a2,d0
	add.l	#$32,d0
	move.l	d0,d1
	move.w	d4,d0
	bsr	ts_40b68
	dbra	d7,.p
	LEAVE

; 0x4082a : next series and mission put back.
fm_next:
	move.b	fm_ns,$c256(a5)
	move.b	fm_nm,$c255(a5)
	rts

; -> a0 = record of the current mission (9A88 + 0x5A (series - 1) + 0x14 mission + 0xA)
fm_record:
	move.b	$c256(a5),d0
	ext.w	d0
	subq.w	#1,d0
	muls	#$5a,d0
	move.b	$c255(a5),d1
	ext.w	d1
	muls	#$14,d1
	add.w	d1,d0
	add.w	#$a,d0
	add.w	$9a88(a5),d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	rts

; -> d0.w = points possible in the mission (0x4026e : 16 objectives, bytes +4) ; d1.w = points of the
; objectives met (0x402af : 0x227ac, D25E + 0x19 i, bit 1).
fm_points:
	movem.l	d2-d4,-(sp)
	bsr	fm_record
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2			; i
	lea	$d25e(a5),a1
.l:	move.b	4(a0,d2.w),d3
	ext.w	d3
	add.w	d3,d0
	btst	#1,(a1)
	beq.s	.n
	add.w	d3,d1
.n:	lea	$19(a1),a1
	addq.w	#1,d2
	cmp.w	#$10,d2
	blt.s	.l
	movem.l	(sp)+,d2-d4
	rts

; Outcome (0x40301) : date (12E6) ; points (all -> C27C + 1) accumulated (C280) ; next mission (C255) ;
; end of the series : next series and class by the points (record of the series : +2 missions, +3
; threshold, +5 cinematic 3008, +6/+7 if reached, +8/+9 else ; 300A), series done (C258, C257),
; change of fighter (3000, 2FFA) ; medal (3006) : threshold of the mission (+2), 9D94.
F_40301:
	ENTER
	moveq	#0,d0
	move.w	$9558(a5),d0
	move.l	(a5,d0.l),$12e6(a5)	; (date : two words)
	move.b	$c256(a5),d0		; record of the series
	ext.w	d0
	subq.w	#1,d0
	muls	#$5a,d0
	add.w	$9a88(a5),d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
	bsr	fm_record
	move.l	a0,a3			; record of the mission
	bsr	fm_points
	cmp.w	d0,d1
	bne.s	.p
	addq.w	#1,$c27c(a5)
.p:	add.w	d1,$c280(a5)
	addq.b	#1,$c255(a5)
	move.b	$c255(a5),d0
	cmp.b	2(a2),d0
	blt	.md
	move.w	$c242(a5),$3002(a5)	; end of the series
	move.b	5(a2),d0
	ext.w	d0
	move.w	d0,$3008(a5)
	move.b	$c257(a5),d0
	ext.w	d0
	move.b	$c256(a5),$c258(a5,d0.w)
	addq.b	#1,$c257(a5)
	move.w	3(a2),d0
	cmp.w	$c280(a5),d0
	bgt.s	.e
	move.b	6(a2),$c256(a5)
	move.b	7(a2),d0
	ext.w	d0
	move.w	d0,$c242(a5)
	clr.w	$300a(a5)
	bra.s	.e2
.e:	move.b	8(a2),$c256(a5)
	move.b	9(a2),d0
	ext.w	d0
	move.w	d0,$c242(a5)
	move.w	#1,$300a(a5)
.e2:	move.w	$3002(a5),d0
	cmp.w	$c242(a5),d0
	beq.s	.e3
	move.w	#1,$3000(a5)
	move.w	#1,$2ffa(a5)
.e3:	clr.w	$c280(a5)
	clr.b	$c255(a5)
	move.b	$c256(a5),d0		; (record of the new series, without - 1)
	ext.w	d0
	muls	#$5a,d0
	add.w	$9a88(a5),d0
	and.l	#$ffff,d0
	move.b	5(a5,d0.l),d0
	ext.w	d0
	cmp.w	$3008(a5),d0
	bne.s	.md
	cmp.w	#$40,$3008(a5)
	bge.s	.md
	move.w	#-1,$3008(a5)
.md:	tst.w	$9e42(a5)		; medal
	beq.s	.m2
	move.w	$c27e(a5),d0
	sub.w	#$f,d0
	bpl.s	.m1
	moveq	#0,d0
.m1:	move.w	d0,$9d94(a5)
.m2:	move.w	2(a3),d0
	cmp.w	$9d94(a5),d0
	bgt.s	.f
	cmp.w	#-1,$3006(a5)
	bne.s	.f
	moveq	#0,d0
	move.w	$9558(a5),d0
	move.l	(a5,d0.l),$12e6(a5)
	move.w	(a3),$3006(a5)
.f:	LEAVE

	section	bss
fm_a:	ds.b	1			; series and mission played (before 0x40301)
fm_b:	ds.b	1
fm_ns:	ds.b	1			; next series and mission (kept during the debriefing)
fm_nm:	ds.b	1
	section	text
