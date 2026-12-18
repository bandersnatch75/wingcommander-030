; briefing.i - briefing of a campaign mission (model : tools-py/wc/briefing.py) : the
; lines of BRIEFING.000, scenes (room, commander, close-ups, navigation map) and their
; animations, subtitles. Subtitle like the original (check_briefing.py : 24 lines out of 24 to
; the pixel) : font 0 of FONTS.FNT (kept at 9EB4), paragraph centred at y = 160, colour of the
; speaker (table 2E34), codes replaced (0x355e4). Animations (check_anim.py) : brief_step, one step per
; vertical retrace of the original's VGA (70 Hz), durations in ticks of 60 Hz (steps = duration x 7 / 6).
; Data : mission.bin, 6th part (make_mission.py) : per mission, series, number, number of
; lines, size of the strings (bytes) ; lines of 12 bytes (scene, speaker, c, 0, duration in
; ticks of 60 Hz, offsets of the text, of the phonetics, of the animation) ; strings. To include after
; cockpit.i (LOCALS, DIGITS) and ia.i (m_random).

BR_Y		equ	160		; top of the subtitle
BR_END		equ	254		; end scene
BR_SCENE	equ	$9ED6		; buffer of the scene (Falcon : the screen from line 24)
BR_PLAN		equ	4		; scene of the navigation map (navmap.i)
HANDLE_FRAME	equ	$01080003	; COCKPIT.VGA (file 8) block 2 : frame of the map
HANDLE_BRIEF	equ	$01040001	; handle of block 0 of BRIEFING.VGA (file 4) ; + block
HANDLE_FACE	equ	$01060001	; TALKING.VGA (file 6)

	section	text

; d0.w = series, d1.w = number -> a0 = briefing of the mission (0 : none). Modifies d2-d3.
brief_mission:
	move.l	ms_base,a0
	move.l	20(a0),d2
	bra.s	br_mission
; d0.w = series, d1.w = number -> a0 = debriefing of the commander (same format). Modifies d2-d3.
debrief_mission:
	move.l	ms_base,a0
	move.l	24(a0),d2
br_mission:
	add.l	d2,a0
	move.w	(a0)+,d2		; number of missions
	bra.s	.t
.l:	cmp.w	(a0),d0
	bne.s	.s
	cmp.w	2(a0),d1
	beq.s	.f
.s:	move.w	4(a0),d3
	mulu	#14,d3
	add.w	6(a0),d3
	lea	8(a0,d3.w),a0
.t:	dbra	d2,.l
	sub.l	a0,a0
.f:	rts

; a0 = briefing, d0.w = k -> a1 = line k, a2 = its text, a0 = its strings. Modifies d1.
brief_reply:
	move.w	d0,d1
	mulu	#14,d1
	lea	8(a0,d1.l),a1
	move.w	4(a0),d1
	mulu	#14,d1
	lea	8(a0,d1.l),a0
	moveq	#0,d1
	move.w	6(a1),d1
	lea	(a0,d1.l),a2
	rts

; screen cleared (black) before the first line ; buffer of the scene = the screen from line 24
; (the original : off-screen buffer copied at y = 24) ; images of the room
brief_start:
	SND	$7eeb,#$18,#2,#1	; (0x33365 : the music of the briefing, faded in 1 tick ; scene 0 queues
	move.w	#C_SCREEN,p_desc	;  0x19 after it)
	clr.w	p_dclip
	clr.w	p_col
	bsr	tm_fill
	lea	BR_SCENE(a5),a0
	lea	.desc(pc),a1
	moveq	#8-1,d0
.d:	move.w	(a1)+,(a0)+
	dbra	d0,.d
	lea	$988C(a5),a0		; (images : backgrounds, wall screen, gestures, bodies, heads)
	moveq	#0,d0
	bsr.s	.c
	lea	$975A(a5),a0
	moveq	#1,d0
	bsr.s	.c
	lea	$975E(a5),a0
	moveq	#3,d0
	bsr.s	.c
	lea	$987E(a5),a0
	moveq	#4,d0
	bsr.s	.c
	lea	$9872(a5),a0
	moveq	#5,d0
.c:	tst.l	(a0)			; a0 = pointer, d0 = block of BRIEFING.VGA : loaded if it is null
	bne.s	.cf
	add.l	#HANDLE_BRIEF,d0
	move.l	d0,(a0)
.cf:	rts
.desc:	dc.w	$A000,TABLE_VGA+48,0,0,319,127,0,$A000

; a0 = briefing, d0.w = k : line k ready to be played (brief_step ; scene of the previous one : -1
; for the first one)
brief_play:
	movem.l	d4/a3,-(sp)
	tst.w	br_post			; (a line skipped by Space, its end not reached : the commander freed
	beq.s	.np			;  now, else the next close-up of the same speaker draws his image)
	clr.w	br_post
	clr.l	$9888(a5)
.np:	move.l	a0,a3
	move.w	d0,d4
	moveq	#-1,d1			; (previous scene : that of the last line played ; the
	tst.w	d0			;  conditions of the debriefing skip lines)
	beq.s	.p
	move.w	br_last_scene,d1
.p:	move.w	d1,br_prev
	move.l	a3,a0
	move.w	d4,d0
	bsr	brief_reply
	move.l	a1,br_rep
	move.l	a2,br_txt
	moveq	#0,d0
	move.w	8(a1),d0
	lea	(a0,d0.l),a2
	move.l	a2,br_phon
	move.w	10(a1),d0
	lea	(a0,d0.l),a2
	move.l	a2,br_anim
	moveq	#0,d0
	move.b	(a1),d0
	cmp.b	#$ff,d0			; accessory : bit 0x40 of the scene (1661 ; 0xff : unchanged)
	beq.s	.ac
	clr.w	$1661(a5)
	btst	#6,d0
	beq.s	.ac
	move.w	#1,$1661(a5)
.ac:	moveq	#$3f,d1			; (beyond 0x3b, 6 bits, and 18, 19, 33 to 49 : no preparation, the
	and.w	d0,d1			;  scene of the previous one goes on ; 255 : continuation of a close-up)
	cmp.w	#$3b,d1
	bhi.s	.pv
	cmp.w	#18,d1
	beq.s	.pv
	cmp.w	#19,d1
	beq.s	.pv
	cmp.w	#33,d1			; (31, 32 : SM2.EXE's close-ups of Doomsday and Jazz)
	blt.s	.sc
	cmp.w	#49,d1
	bgt.s	.sc
.pv:	move.w	br_prev,d1
.sc:	move.w	d1,br_scene
	move.w	d1,br_last_scene
	move.b	1(a1),d0		; colour of the speaker at 9886 (0xff : that of the previous one)
	cmp.b	#$ff,d0
	beq.s	.cp
	and.w	#$ff,d0
	bsr	brief_colour
	move.w	d0,$9886(a5)
.cp:
	move.w	4(a1),d0
	mulu	#7,d0			; (steps of 70 Hz)
	divu	#6,d0
	move.w	d0,br_duration
	clr.w	br_phase
	movem.l	(sp)+,d4/a3
	rts

; end of scene 4 : screen filled with 2E16 from lines 4 to 151 (descriptor LOCALS + $12)
brief_end_plan:
	lea	C_SCREEN(a5),a0
	lea	LOCALS+$12(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	lea	LOCALS+$12(a5),a0
	clr.w	4(a0)
	move.w	#4,6(a0)
	move.w	#319,8(a0)
	move.w	#$97,$a(a0)
	move.w	#LOCALS+$12,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_col
	bra	tm_fill

; d0.w = series, d1.w = number : before the briefing (like the original at its start), data of the
; mission (0x3601a) and navigation points (0x31c3e), which the map shows
brief_prepare:
	bsr	F_3601a
	bra	F_31c3e

; scene 4 (0x3633b, 0x32c84) : area of the scene cleared (2E16), chosen point 660D = [1659], navigation
; map (navmap.i) : the original draws it off screen and copies it at y = 4 ; here on the screen from
; line 4 (descriptor of the scene kept and given back ; font 2 given back : 0x7550)
brief_plan:
	movem.l	d4,-(sp)
	move.b	$2E16(a5),d0
	bsr	brief_fill
	move.b	$1659+1(a5),$660D(a5)
	lea	BR_SCENE(a5),a0
	lea	brief_desc,a1
	moveq	#16-1,d0
.s:	move.b	(a0)+,(a1)+
	dbra	d0,.s
	move.l	#HANDLE_FRAME,$117C(a5)
	lea	BR_SCENE(a5),a0
	lea	.desc(pc),a1
	moveq	#8-1,d0
.d:	move.w	(a1)+,(a0)+
	dbra	d0,.d
	move.b	$2E16(a5),d0
	bsr	brief_fill
	moveq	#0,d4			; (0x22b25 : positions of the ship points)
.p:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.c
	move.w	d4,d0
	bsr	F_22b25
	addq.w	#1,d4
	bra.s	.p
.c:	move.w	#$12C4,d0		; "Briefing Nav Map"
	bsr	map_32a62
	clr.l	$9EBC(a5)
	lea	brief_desc,a0
	lea	BR_SCENE(a5),a1
	moveq	#16-1,d0
.r:	move.b	(a0)+,(a1)+
	dbra	d0,.r
	movem.l	(sp)+,d4
	rts
.desc:	dc.w	$A000,TABLE_VGA+8,0,0,$103,$9B,0,$A000

; a1 = line, a2 = text, d0.w = scene of the previous one (-1 at the start) : 1659 = 3rd byte (except
; FE), scene redrawn if it changes (the map : at each line), subtitle
brief_reply_play:
	movem.l	a1-a2,-(sp)
	move.b	2(a1),d1
	cmp.b	#$FE,d1
	beq.s	.c
	ext.w	d1
	move.w	d1,$1659(a5)
.c:	moveq	#0,d1
	move.b	(a1),d1
	cmp.w	#BR_PLAN,d0		; (we leave the map : lines 4 to 151 cleared, 0x3633b)
	bne.s	.c1
	cmp.w	#BR_PLAN,d1
	beq.s	.c1
	movem.l	d0-d1,-(sp)
	bsr	brief_end_plan
	movem.l	(sp)+,d0-d1
.c1:	cmp.w	#BR_PLAN,d1
	bne.s	.c2
	bsr	brief_plan		; (at each line : the chosen point follows 1659)
	bra.s	.t
.c2:	cmp.w	d1,d0
	beq.s	.t
	move.w	d1,d0
	bsr	brief_scene
.t:	movem.l	(sp)+,a1-a2
	bra	brief_subtitle

; --- scenes (first image ; model : briefing.py, check_scenes.py) ---------------------------------

; image d2.l / d3.w at (d0.w, d1.w) in the buffer of the scene. Modifies d0-d1/a0-a1.
brief_image:
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; buffer of the scene filled with colour (byte) d0. Modifies d0-d1/a0-a1.
brief_fill:
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	and.w	#$ff,d0
	move.w	d0,p_col
	bra	tm_fill

; 0x35151 : d0.w = pilot p of the audience, d1.w = frame f, d2.w = v : head (SUPERTM, image [1379]
; (+ v if v < [137A]), angle 14E8 + 0x18 p + 2 f, scale [1376], offsets 1428 / 1488 + 0xC p + f)
; then body (image f, without angle) ; nothing if absent (1378 = 0)
brief_pilot:
	ENTER
	move.w	d1,d5			; f
	move.w	d0,d4
	lsl.w	#4,d0
	lea	$136E(a5,d0.w),a2
	tst.b	$a(a2)
	beq	.f
	move.b	$b(a2),d7
	ext.w	d7
	move.b	$c(a2),d0
	ext.w	d0
	cmp.w	d2,d0
	ble.s	.n
	add.w	d2,d7
.n:	move.w	d4,d0
	mulu	#$18,d0
	add.w	d5,d0
	add.w	d5,d0
	move.w	$14E8(a5,d0.w),p_angle
	move.w	d4,d0
	mulu	#$C,d0
	add.w	d5,d0
	move.b	$1428(a5,d0.w),d1
	ext.w	d1
	add.w	4(a2),d1
	move.w	d1,p_x
	move.b	$1488(a5,d0.w),d1
	ext.w	d1
	add.w	6(a2),d1
	move.w	d1,p_y
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	move.l	$9872(a5),p_img
	move.w	d7,p_idx
	move.w	8(a2),p_scl
	clr.w	p_flags
	bsr	su_draw
	move.w	(a2),p_x
	move.w	2(a2),d0
	add.w	#$A,d0
	move.w	d0,p_y
	move.l	$987E(a5),p_img
	move.w	d5,p_idx
	clr.w	p_angle
	move.w	8(a2),p_scl
	clr.w	p_flags
	bsr	su_draw
.f:	LEAVE

; room : d0.w = image of the wall screen, d1.w = frame if >= 0 : v of the audience read from its table
; ([137B] + si), -1 : v = 0 (0x33c57, 0x33da0, 0x33e5e)
brief_room:
	ENTER
	move.w	d0,d6
	move.w	d1,d7
	lea	$987E(a5),a0		; (audience freed by a scene of the commander : reload)
	moveq	#4,d0
	bsr	.c
	lea	$9872(a5),a0
	moveq	#5,d0
	bsr	.c
	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#0,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$3C,d1
	move.l	$975A(a5),d2
	move.w	d6,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$40,d1
	move.l	$975A(a5),d2
	moveq	#$16,d3
	bsr	brief_image
	moveq	#0,d4
.p:	moveq	#0,d2
	tst.w	d7
	bmi.s	.v
	move.w	d4,d0
	lsl.w	#4,d0
	moveq	#0,d1
	move.w	$137B(a5,d0.w),d1
	add.w	d7,d1
	move.b	(a5,d1.l),d2
	ext.w	d2
.v:	move.w	d4,d0
	moveq	#0,d1
	bsr	brief_pilot
	addq.w	#1,d4
	cmp.w	#8,d4
	blt.s	.p
	LEAVE
.c:	tst.l	(a0)
	bne.s	.cf
	add.l	#HANDLE_BRIEF,d0
	move.l	d0,(a0)
.cf:	rts

; commander in front of the screen (0x35061, 0x34037) : d0.w = his image (block 2 of BRIEFING.VGA)
brief_commander:
	move.l	d4,-(sp)
	move.w	d0,d4
	clr.l	$9888(a5)		; (images freed)
	clr.l	$987E(a5)
	clr.l	$9872(a5)
	move.l	#HANDLE_BRIEF+2,$9888(a5)
	move.w	#-$60,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#1,d3
	bsr	brief_image
	move.w	#$E0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#2,d3
	bsr	brief_image
	move.w	#$F0,d0
	moveq	#$7F,d1
	move.l	$9888(a5),d2
	move.w	d4,d3
	bsr	brief_image
	move.w	#$FC,d0
	moveq	#$7F,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	move.l	(sp)+,d4
	rts

; close-up of speaker d0.w (0x357c2, 0x35b0c(-1, -1)) : background [165D] (according to 1659), face (TALKING.VGA
; block si, image 0 ; SM2 (SM2.EXE 0x354b9) : speakers 0xB Doomsday, 0xC Jazz : TALKING1.VGA blocks 0, 1, here
; blocks 0xC, 0xD of TALKING.VGA, whose 0xB is the accessories), foregrounds [9AE0] (1659 = 5, 6) ; zoom (1659 = 2, 8), effect or accessory : not
; modelled
brief_face:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4			; si
	move.w	$1659(a5),d5		; c
	cmp.w	#2,d5
	beq.s	.st
	cmp.w	#8,d5
	beq.s	.st
	moveq	#-1,d0
	cmp.w	#13,d5
	bhi.s	.f0
	move.b	.bgs(pc,d5.w),d0
	ext.w	d0
.f0:	move.w	d0,$165D(a5)
	bra.s	.f1
.st:	move.w	d5,d0			; stars behind the character (the bar) : 2 : background 0, stars in
	lsr.w	#3,d0			;  the scene cut at y 0x4C (9D46) ; 8 : background 1, stars in the
	move.w	d0,$165D(a5)		;  whole scene
	moveq	#0,d0
	bsr	f_3eeda
	move.w	#BR_SCENE,d0
	cmp.w	#2,d5
	bne.s	.s8
	lea	BR_SCENE(a5),a0
	lea	$9D46(a5),a1
	moveq	#16-1,d0
.sc:	move.b	(a0)+,(a1)+
	dbra	d0,.sc
	move.w	#$4C,$9D50(a5)
	move.w	#$9D46,d0
.s8:	moveq	#-1,d1
	moveq	#$10,d2
	bsr	fu_stars_init
	move.w	#1,$165F(a5)
.f1:
	cmp.l	#HANDLE_BRIEF+2,$9888(a5)	; (the commander's image, his line skipped by Space : not a face)
	beq.s	.lc
	cmp.w	$165B(a5),d4
	beq.s	.l
.lc:	clr.l	$9888(a5)
.l:	tst.l	$9888(a5)
	bne.s	.l2
	moveq	#0,d0
	move.w	d4,d0
	cmp.w	#$B,d4			; (TALKING1's follow the accessories)
	blt.s	.l1
	addq.w	#1,d0
.l1:	add.l	#HANDLE_FACE,d0
	move.l	d0,$9888(a5)
.l2:	move.w	d4,$165B(a5)
	tst.l	$9890(a5)
	bne.s	.l3
	move.l	#HANDLE_FACE+$B,$9890(a5)
.l3:	move.w	d4,d0
	lsl.w	#3,d0
	lea	$12EA(a5,d0.w),a0
	cmp.w	#$B,d4			; (WC.EXE's table ends at 0xA)
	blt.s	.l4
	lea	.sm2(pc,d0.w),a0
.l4:	move.w	(a0)+,$98A4(a5)
	move.w	(a0)+,$98A6(a5)
	move.w	(a0)+,$98A0(a5)
	move.w	(a0)+,$98A2(a5)
	movem.l	(sp)+,d4-d5
	moveq	#-1,d0
	moveq	#-1,d1
	bra	brief_face_image
.bgs:	dc.b	4,5,-1,1,2,-1,-1,-1,-1,2,0,1,0,1
.sm2	equ	*-8*$B			; places of the eyes, of the mouth (speakers 0xB, 0xC)
	dc.w	161,60,160,90
	dc.w	161,60,160,89

; 0x35b0c : d0.w = mouth, d1.w = eyes : image of a close-up : background (according to [9770] and [165D]), face
; [9888] image 0, eyes (image eyes + 0xB at (98A4, 98A6)) and mouth (image mouth + 1 at (98A0,
; 98A2)) if > -1, accessory ([9890] image min(165B, 1), 1661), foregrounds [9AE0] (1659 = 5 : image
; 10 ; 6 : 10 and 11) ; stars first when 165F (0x3b07b)
brief_face_image:
	movem.l	d4-d7,-(sp)
	move.w	d0,d6
	move.w	d1,d7
	move.w	$1659(a5),d5
	cmp.w	#1,$165F(a5)
	bne.s	.e
	bsr	fu_stars
.e:	move.w	$9770(a5),d0
	cmp.w	#3,d0
	bne.s	.t1
	move.b	C_BG(a5),d0
	bsr	brief_fill
	bra.s	.v
.t1:	cmp.w	#5,d0
	bhi.s	.t2
	move.w	$165D(a5),d3
	cmp.w	#-1,d3
	beq.s	.t2
	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	bsr	brief_image
	bra.s	.v
.t2:	move.b	$2E16(a5),d0
	bsr	brief_fill
.v:	moveq	#0,d0
	moveq	#0,d1
	move.l	$9888(a5),d2
	moveq	#0,d3
	bsr	brief_image
	tst.w	d7
	bmi.s	.b
	move.w	$98A4(a5),d0
	move.w	$98A6(a5),d1
	move.l	$9888(a5),d2
	moveq	#$B,d3
	add.w	d7,d3
	bsr	brief_image
.b:	tst.w	d6
	bmi.s	.o
	move.w	$98A0(a5),d0
	move.w	$98A2(a5),d1
	move.l	$9888(a5),d2
	moveq	#1,d3
	add.w	d6,d3
	bsr	brief_image
.o:	tst.w	$1661(a5)
	beq.s	.o2
	moveq	#0,d0
	moveq	#0,d1
	move.l	$9890(a5),d2
	move.w	$165B(a5),d3		; (min, 0x70a0 : the colonel, 0 : image 0)
	cmp.w	#1,d3
	ble.s	.o1
	moveq	#1,d3
.o1:	bsr	brief_image
.o2:	cmp.w	#5,d5
	beq.s	.a5
	cmp.w	#6,d5
	bne.s	.f
	moveq	#0,d0
	moveq	#0,d1
	move.l	$9AE0(a5),d2
	moveq	#$A,d3
	bsr	brief_image
	moveq	#$B,d3
	bra.s	.a
.a5:	moveq	#$A,d3
.a:	moveq	#0,d0
	moveq	#0,d1
	move.l	$9AE0(a5),d2
	bsr	brief_image
.f:	movem.l	(sp)+,d4-d7
	rts

; d0.w = scene : first image (0 room and wall screen, 1 room, 5 end, 2 and 3 commander in front of
; the screen, 20 to 32 close-up) ; others : not modelled
; --- debriefing of the commander (0x35cf8) ------------------------------------------------------------
; d0.w = series, d1.w = number : before the lines : data of the mission (0x3601a), scene and context
; of the subtitles (0x542b, 0x54aa ; A98E filled with 2E16), room (BRIEFING.VGA block 6 at [988C]),
; lines of the debriefing (db_m). (Music : without effect here.)
debrief_start:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	bsr	fm_points		; the music : 0x21 if no point or more than 70 % met, else 0x22
	moveq	#$21,d2
	tst.w	d0
	beq.s	.mu
	mulu.w	#100,d1
	divu.w	d0,d1
	cmp.w	#$46,d1
	bhi.s	.mu
	moveq	#$22,d2
.mu:	moveq	#0,d1
	move.w	d2,d1
	SND	$7eeb,d1,#2,#1
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_3601a
	bsr	db_542b
	bsr	F_54aa
	move.w	$a82a(a5),p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	move.w	#$a82a,TX_CTX(a5)
	move.l	#HANDLE_BRIEF+6,$988C(a5)
	move.w	d4,d0
	move.w	d5,d1
	bsr	debrief_mission
	move.l	a0,db_m
	LEAVE

; d0.w = k -> d0.w = line played (conditions : brief_condition, jumps without playing), -1 at the end ;
; the line is ready (brief_play).
debrief_reply:
	ENTER
	move.w	d0,d4
.l:	move.l	db_m,a0
	move.w	d4,d0
	bsr	brief_reply
	cmp.b	#BR_END,(a1)
	beq.s	.over
	moveq	#0,d0
	move.w	12(a1),d0		; condition
	tst.b	(a0,d0.l)
	beq.s	.j
	lea	(a0,d0.l),a0
	bsr	brief_condition
	tst.w	d0
	bmi.s	.j
	cmp.w	d4,d0
	beq.s	.j
	move.w	d0,d4
	bra.s	.l
.j:	move.l	db_m,a0
	move.w	d4,d0
	bsr	brief_play
	move.w	d4,d0
	LEAVE
.over:	moveq	#-1,d0
	LEAVE

; after the lines : room freed, scene freed, clipping of the whole screen (0x5490).
debrief_end:
	SND	$7f11			; the music stopped
	clr.l	$988C(a5)
	clr.w	$9ed6(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	rts

; --- the colonel's office (0x35e33 ; model : briefing.office) -------------------------------------------
; before the lines : music 0x24, scene and subtitles (0x542b, 0x54aa), the office (BRIEFING.VGA block 7 at
; [988C]), 0x34b2e mode 4 ([9770]) ; db_m = its lines (mission.bin, part 12), played by debrief_un. -> d0 = 0
office_start:
	SND	$7eeb,#$24,#2,#1
	bsr	db_542b
	bsr	F_54aa
	move.l	#HANDLE_BRIEF+7,$988C(a5)
	move.w	#4,$9770(a5)
	move.l	ms_base,a0
	move.l	48(a0),d0
	lea	2(a0,d0.l),a0		; (one list)
	move.l	a0,db_m
	moveq	#0,d0
	rts

; after the lines : 0x34b2e's end (subtitle, faces ; the stars' images if 165F), [988C] released, the
; music stopped, scene released, clipping of the whole screen (0x5490). -> d0 = 0
office_end:
	bsr	fu_eulogy_end
	cmp.w	#1,$165f(a5)
	bne.s	.s
	bsr	bar_3ef82
	clr.w	$165f(a5)
.s:	clr.l	$988C(a5)
	SND	$7f11
	clr.w	$9ed6(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	moveq	#0,d0
	rts

; --- the cinematics between two systems (0x4847b ; model : briefing.cinematic) -------------------------------
; MIDGAME.V0c in IMAGES.DAT (blocks 0 to 6, file 63 + c) ; the objects (block 1 + v) copied to cn_obj, words in the
; PC's order (CRW / CWW), their pointers (+4, +8, +C : 68030 addresses in cn_obj) and images (+14 : handle) ours.
CN_REC		equ	$36
CN_MAX		equ	8192		; (the largest block of objects : 7 262 bytes, MIDGAME.V08 block 1 ; Vega's : 2 305)
CRW	macro				; PC's word at \1 (displacement form) -> \2.w
	move.b	1+\1,\2
	lsl.w	#8,\2
	move.b	\1,\2
	endm
CWW	macro				; \1.w (data register, kept) -> PC's word at \2 (displacement form)
	move.b	\1,\2
	ror.w	#8,\1
	move.b	\1,1+\2
	rol.w	#8,\1
	endm

; d0.w = c (3008), d1.w = v (300A) : before the title : piece 0x21 + v (0x7eeb(p, 2, 1)), scene and subtitles
; (0x542b, 0x54aa), the blocks of MIDGAME.V0c (0x47a60 : [9E4C] block 0, [9E58] 1 + v, [9E50] 3 + v, [9E54] 5 + v ;
; [9E48] / [9E62] the lines / the texts at its words +0 / +4, [9E5C] = [9E58] + 2), the objects copied, the
; screen filled ([A82A]'s descriptor, 2E16 ; 0xd820), "Meanwhile..." (TITLE.VGA block 1 at [9D60], 0x3e665) in the
; scene, [9D60] released. -> d0 = 0 (the title : shown by the caller, then 100 ticks, then cine_title_end)
cine_start:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	move.w	d4,cn_c
	move.w	d5,cn_v
	moveq	#$21,d1
	add.w	d5,d1
	SND	$7eeb,d1,#2,#1
	bsr	db_542b
	bsr	F_54aa
	moveq	#63,d6
	add.w	d4,d6			; (the file)
	moveq	#0,d7
	handle	d6,d7,d0
	move.l	d0,$9E4C(a5)
	moveq	#1,d7
	add.w	d5,d7
	handle	d6,d7,d0
	move.l	d0,$9E58(a5)
	addq.w	#2,d7
	handle	d6,d7,d0
	move.l	d0,$9E50(a5)
	addq.w	#2,d7
	handle	d6,d7,d0
	move.l	d0,$9E54(a5)
	bsr	far_addr		; (the lines' block : its words +0, +4)
	CRW	0(a0),d1
	move.l	$9E54(a5),d0
	add.w	d1,d0
	move.l	d0,$9E48(a5)
	CRW	4(a0),d1
	move.l	$9E54(a5),d0
	add.w	d1,d0
	move.l	d0,$9E62(a5)
	move.l	$9E58(a5),d0
	addq.w	#2,d0
	move.l	d0,$9E5C(a5)
	move.l	$9E58(a5),d0		; the objects copied
	bsr	far_addr
	moveq	#1,d7
	add.w	d5,d7
	move.l	disp_images,a1		; (its size : the header of IMAGES.DAT, file d6, block d7)
	move.w	(a1)+,d1
	bra.s	.ht
.h:	cmp.w	(a1),d6
	bne.s	.hn
	cmp.w	2(a1),d7
	beq.s	.hf
.hn:	lea	16(a1),a1
.ht:	dbra	d1,.h
	INTERR	65			; (the block missing)
.hf:	move.l	12(a1),d0
	cmp.l	#CN_MAX,d0
	bls.s	.cs
	INTERR	65			; (larger than cn_obj : its scripts cut would never end)
.cs:	lea	cn_obj,a1
	bra.s	.ct
.c:	move.b	(a0)+,(a1)+
.ct:	dbra	d0,.c
	move.w	$A82A(a5),p_desc	; the screen filled, "Meanwhile..."
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	move.w	#$a82a,TX_CTX(a5)
	handle	#9,#1,d0
	move.l	d0,$9d60(a5)
	lea	$3995(a5),a0
	move.w	#BR_SCENE,d1
	bsr	ej_text
	clr.l	$9d60(a5)		; (0x70c4)
	moveq	#0,d0
	LEAVE

; after the title's wait : A83C filled (2E16), 0x34b2e mode 6 ([9770]) ; db_m = the lines of (c, v) (mission.bin,
; part 14). -> d0 = 0
cine_title_end:
	move.w	#$a83c,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_col
	bsr	tm_fill
	move.w	#6,$9770(a5)
	move.w	cn_c,d0
	move.w	cn_v,d1
	move.l	ms_base,a0
	move.l	56(a0),d2
	bsr	br_mission
	move.l	a0,db_m
	moveq	#0,d0
	rts

; after the lines : 0x34b2e's end (subtitle, faces ; the stars' images if 165F), the music faded (0xc2ee) and the
; screen faded out (0xee9b : hook_fade, display only ; ending.i en_fade_out), A83C filled, the palette restored (0xcc00), font 0, scene released
; (0x5490), the blocks released (0x47b11), the music stopped. -> d0 = 0
cine_end:
	bsr	fu_eulogy_end
	cmp.w	#1,$165f(a5)
	bne.s	.s
	bsr	bar_3ef82
	clr.w	$165f(a5)
.s:	bsr	en_fade_out		; (0xc2ee, 0xee9b : faded out, A83C filled, 0xcc00)
	SND	$7f11
	clr.w	$9ed6(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	moveq	#0,d0
	rts

; d0.w = k : the objects of scene k at their start (0x48243) : images (+14 : [9E4C] for a background (kind 0),
; else [9E50]), their script (+4 = +8 : the block + word +2).
cine_init:
	movem.l	d0-d4/a0-a2,-(sp)
	lea	cn_obj,a0
	CRW	0(a0),d4		; N
	move.w	d0,d1
	mulu	d4,d1
	mulu	#CN_REC,d1
	lea	2(a0,d1.l),a1
	bra.s	.t
.l:	CRW	0(a1),d0
	move.l	$9E50(a5),d2
	tst.w	d0
	bne.s	.i
	move.l	$9E4C(a5),d2
.i:	move.l	d2,$14(a1)
	moveq	#0,d0
	CRW	2(a1),d0
	lea	(a0,d0.l),a2
	move.l	a2,4(a1)
	move.l	a2,8(a1)
	lea	CN_REC(a1),a1
.t:	dbra	d4,.l
	movem.l	(sp)+,d0-d4/a0-a2
	rts

; d0.w = k : a step of every object of scene k -> d0.w = 1 if one of them ends the scene (or of their results).
cine_objects:
	movem.l	d1-d4/a2,-(sp)
	lea	cn_obj,a2
	CRW	0(a2),d4
	move.w	d0,d1
	mulu	d4,d1
	mulu	#CN_REC,d1
	lea	2(a2,d1.l),a2
	moveq	#0,d3
	bra.s	.t
.l:	bsr	cine_object
	or.w	d0,d3
	lea	CN_REC(a2),a2
.t:	dbra	d4,.l
	move.w	d3,d0
	movem.l	(sp)+,d1-d4/a2
	rts

; a2 = object : a step of its script (0x47c2e ; model : briefing._cine_object) -> d0.w = 1 if it ends the scene.
; d7 = di, d6 = the steps to wait, d5 = the end of the step, a3 = the script.
cine_object:
	movem.l	d1-d7/a0-a4,-(sp)
	moveq	#0,d7
	CRW	$12(a2),d6
	move.l	8(a2),a3
	tst.w	d6
	beq.s	.go
	move.l	$C(a2),a3
.go:	moveq	#0,d5
.l:	tst.b	d5
	bne	.e
	tst.b	(a3)
	beq	.e
	moveq	#0,d0
	move.b	(a3)+,d0
	cmp.b	#'R',d0
	bne.s	.d
	move.b	(a3)+,d0		; R a b : the place of object b of scene a
	ext.w	d0
	move.b	(a3)+,d1
	ext.w	d1
	lea	cn_obj,a0
	CRW	0(a0),d2
	muls	d2,d0
	add.w	d1,d0
	muls	#CN_REC,d0
	lea	2+$18(a0,d0.l),a0
	lea	$18(a2),a1
	moveq	#10-1,d0
.rc:	move.b	(a0)+,(a1)+
	dbra	d0,.rc
	bra.s	.l
.d:	cmp.b	#'D',d0
	beq.s	.de
	cmp.b	#'E',d0
	bne	.x
.de:	lea	-1(a3),a4		; D / E : the images (bytes up to 0xFF), the end of the step
	cmp.b	#'D',d0
	bne.s	.de1
	move.l	a4,$C(a2)
	bra.s	.de2
.de1:	moveq	#1,d7
.de2:	move.b	d0,d2			; (D or E)
	moveq	#0,d4			; si
	CRW	0(a2),d3		; kind
.dl:	moveq	#0,d0
	move.b	(a3)+,d0
	cmp.b	#$ff,d0
	beq.s	.dd
	bsr	cn_draw
	cmp.b	#'E',d2
	beq.s	.da
	tst.w	d3
	bne.s	.dl
.da:	add.w	#$140,d4
	bra.s	.dl
.dd:	cmp.b	#'E',d2
	bne.s	.dd2
	move.l	a4,a3
.dd2:	st	d5
	bra	.l
.x:	cmp.b	#'X',d0
	bne.s	.lq
	lea	$18(a2),a1		; X x y angle scale flags
	moveq	#10-1,d0
.xc:	move.b	(a3)+,(a1)+
	dbra	d0,.xc
	bra	.l
.lq:	cmp.b	#'L',d0
	beq.s	.v
	cmp.b	#'A',d0
	beq.s	.v
	cmp.b	#'Q',d0
	bne	.p
.v:	move.b	(a3)+,d2		; L / A / Q c v
	CRW	0(a3),d1
	addq.l	#2,a3
	cmp.b	#'Q',d0
	bne.s	.vt
	lea	.qt(pc),a0		; Q : a target
.q:	tst.b	(a0)
	beq	.l
	cmp.b	(a0),d2
	beq.s	.q1
	addq.l	#3,a0
	bra.s	.q
.q1:	moveq	#0,d3
	move.b	1(a0),d3
	CWW	d1,0(a2,d3.w)
	move.b	2(a0),d3
	or.b	d3,$10(a2)
	bra	.l
.vt:	cmp.b	#'T',d2			; T : the steps to wait
	bne.s	.vf
	cmp.b	#'A',d0
	beq.s	.vt1
	moveq	#0,d6
.vt1:	add.w	d1,d6
	bra	.l
.vf:	lea	.vtab(pc),a0		; X Y F S R : the value, its addition (A)
.vs:	tst.b	(a0)
	beq	.l
	cmp.b	(a0),d2
	beq.s	.vs1
	addq.l	#3,a0
	bra.s	.vs
.vs1:	moveq	#0,d3
	move.b	1(a0),d3
	lea	(a2,d3.w),a1		; (the value)
	cmp.b	#'A',d0
	bne.s	.vl
	CRW	0(a1),d4
	add.w	d1,d4
	CWW	d4,0(a1)
	moveq	#0,d3
	move.b	2(a0),d3
	CWW	d1,0(a2,d3.w)
	bra.s	.vc
.vl:	CWW	d1,0(a1)
.vc:	cmp.b	#'S',d2			; (the scale : 0x40 to 0x1FFF ; the angle : 0 to 359)
	bne.s	.vr
	CRW	0(a1),d4
	cmp.w	#$40,d4
	bge.s	.vs2
	move.w	#$40,d4
.vs2:	cmp.w	#$1fff,d4
	ble.s	.vs3
	move.w	#$1fff,d4
.vs3:	CWW	d4,0(a1)
	bra	.l
.vr:	cmp.b	#'R',d2
	bne	.l
	CRW	0(a1),d4
.vr1:	tst.w	d4
	bpl.s	.vr2
	add.w	#$168,d4
	bra.s	.vr1
.vr2:	cmp.w	#$168,d4
	blt.s	.vr3
	sub.w	#$168,d4
	bra.s	.vr2
.vr3:	CWW	d4,0(a1)
	bra	.l
.qt:	dc.b	'X',$2C,4,'Y',$2E,8,'S',$32,2,'R',$30,1,'F',$34,$10,0
.vtab:	dc.b	'X',$18,$22,'Y',$1A,$24,'F',$20,$2A,'S',$1E,$28,'R',$1C,$26,0
	even
.p:	cmp.b	#'P',d0			; P : the end of the step
	bne.s	.w
	st	d5
	bra	.l
.w:	cmp.b	#'W',d0			; W v : [9E60] = v, [3988] = 1
	bne.s	.b
	CRW	0(a3),d1
	addq.l	#2,a3
	move.w	d1,$9E60(a5)
	move.w	#1,$3988(a5)
	bra	.l
.b:	cmp.b	#'B',d0			; B v : a label
	bne.s	.j
	addq.l	#2,a3
	bra	.l
.j:	cmp.b	#'J',d0			; J v : the end of the step, to label v ; G v : to label v
	beq.s	.j1
	cmp.b	#'G',d0
	bne	.l
	bra.s	.j2
.j1:	st	d5
.j2:	CRW	0(a3),d3
	move.l	4(a2),a0
.js:	moveq	#'B',d0
	bsr	cn_skip
	addq.l	#1,a0
	CRW	0(a0),d2
	addq.l	#2,a0
	cmp.w	d3,d2
	bne.s	.js
	move.l	a0,a3
	bra	.l
.e:	CRW	$12(a2),d0		; the end of the step : the wait counted down, or +12 = the steps to
	tst.w	d0			;  wait, +8 = here, the targets tested (0x47bfa)
	beq.s	.n
	subq.w	#1,d0
	CWW	d0,$12(a2)
	moveq	#0,d0
	bra	.r
.n:	CWW	d6,$12(a2)
	move.l	a3,8(a2)
	tst.w	d7
	bne	.rd
	moveq	#0,d4
	move.b	$10(a2),d4
	beq	.rd
	lea	.tt(pc),a0
.tl:	move.b	(a0)+,d0		; (bit, target, value, addition)
	beq.s	.rd
	moveq	#0,d1
	move.b	(a0)+,d1
	moveq	#0,d2
	move.b	(a0)+,d2
	moveq	#0,d3
	move.b	(a0)+,d3
	and.b	d4,d0
	beq.s	.tl
	lea	(a2,d1.w),a1		; target
	CRW	0(a1),d1
	lea	(a2,d2.w),a1		; value
	CRW	0(a1),d2
	lea	(a2,d3.w),a1		; addition
	CRW	0(a1),d3
	tst.w	d3
	bmi.s	.tm
	bgt.s	.tp
	cmp.w	d1,d2
	bne.s	.tl
	moveq	#1,d7
	bra.s	.tl
.tm:	cmp.w	d1,d2
	bgt.s	.tl
	moveq	#1,d7
	bra.s	.tl
.tp:	cmp.w	d1,d2
	blt.s	.tl
	moveq	#1,d7
	bra.s	.tl
.rd:	move.w	d7,d0
.r:	movem.l	(sp)+,d1-d7/a0-a4
	rts
.tt:	dc.b	$10,$34,$20,$2A,4,$2C,$18,$22,8,$2E,$1A,$24,2,$32,$1E,$28,1,$30,$1C,$26,0
	even

; a2 = object, d0.w = image (byte), d4.w = si : the image at (x + si, y), its angle, scale, flags (SUPERTM) ;
; not for a kind 2, nor while [B0] > 0. Keeps the registers.
cn_draw:
	movem.l	d0-d3/a0-a1,-(sp)
	CRW	0(a2),d1
	cmp.w	#2,d1
	beq.s	.f
	tst.w	$B0(a5)
	bgt.s	.f
	ext.w	d0
	move.w	d0,p_idx
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	CRW	$18(a2),d1
	add.w	d4,d1
	move.w	d1,p_x
	CRW	$1A(a2),d1
	move.w	d1,p_y
	move.l	$14(a2),p_img
	CRW	$1C(a2),d1
	move.w	d1,p_angle
	CRW	$1E(a2),d1
	move.w	d1,p_scl
	CRW	$20(a2),d1
	move.w	d1,p_flags
	bsr	su_draw
.f:	movem.l	(sp)+,d0-d3/a0-a1
	rts

; a0 = script, d0.b = opcode : the next one (0x47b52 : the others skipped) -> a0 = its address (0 at the end).
; Modifies d1.
cn_skip:
.l:	move.b	(a0),d1
	beq.s	.z
	addq.l	#1,a0
	cmp.b	d0,d1
	beq.s	.f
	sub.b	#'A',d1
	cmp.b	#23,d1
	bhi.s	.l
	ext.w	d1
	move.b	.s(pc,d1.w),d1
	bmi.s	.d
	ext.w	d1
	add.w	d1,a0
	bra.s	.l
.d:	move.b	(a0)+,d1		; (D : up to 0xFF)
	cmp.b	#$ff,d1
	bne.s	.d
	bra.s	.l
.f:	subq.l	#1,a0
	rts
.z:	sub.l	a0,a0
	rts
.s:	dc.b	3,2,0,-1,1,0,2,0,0,2,0,3,0,0,0,1,3,2,1,0,0,0,2,10
	even

; --- the medal ceremony (0x33511 ; model : briefing.medal) ---------------------------------------------
; d0.w = the medal k (3006) : the Golden Sun (3) a second time : nothing (-> d0 = 1 ; 3006 = -1) ; else music
; 0x25, scene and subtitles (0x542b, 0x54aa), BRIEFING.VGA blocks 8 at [1422] and 10 at [988C], [976E] = k, one
; more of it (C244 + k), 0x34b2e mode 5 ([9770]) ; db_m = its lines (mission.bin, part 13). -> d0 = 0
medal_start:
	cmp.w	#3,d0
	bne.s	.a
	tst.b	$C247(a5)
	ble.s	.a
	move.w	#-1,$3006(a5)
	moveq	#1,d0
	rts
.a:	move.w	d0,$976E(a5)
	addq.b	#1,$C244(a5,d0.w)
	SND	$7eeb,#$25,#2,#1
	bsr	db_542b
	bsr	F_54aa
	move.l	#HANDLE_BRIEF+8,$1422(a5)
	move.l	#HANDLE_BRIEF+10,$988C(a5)
	move.w	#5,$9770(a5)
	move.l	ms_base,a0
	move.l	52(a0),d0
	lea	2(a0,d0.l),a0		; (one list)
	move.l	a0,db_m
	moveq	#0,d0
	rts

; after the lines : 0x34b2e's end (subtitle, faces ; the stars' images if 165F), [988C] and [1422] released,
; the music stopped, scene released, clipping of the whole screen (0x5490) ; 3006 = -1 (0x4080e). -> d0 = 0
medal_end:
	bsr	fu_eulogy_end
	cmp.w	#1,$165f(a5)
	bne.s	.s
	bsr	bar_3ef82
	clr.w	$165f(a5)
.s:	clr.l	$988C(a5)
	clr.l	$1422(a5)
	SND	$7f11
	clr.w	$9ed6(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.w	#-1,$3006(a5)
	moveq	#0,d0
	rts

; 0x33af9 : the dress uniform ([988C] image 1, [1422] image 0xB), the rank ([1422] image rank + 0x21 at (0xFD,
; 0x26), mirrored at (0x43, 0x26)), the ribbons (C249 + k, k < 12 : image k + 0xD, rows of 0xB pixels from x 0xBC,
; 3 lines lower beyond 0xE8), the medals (C244 + k, k < 5 : x [140E + 2 k] ; k < 3 : an image k + 0x19 per medal,
; 2 lines apart, then image k + 0x1C). Keeps d4-d7.
brief_decorations:
	movem.l	d4-d7,-(sp)
	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#1,d3
	bsr	brief_image
	moveq	#0,d0
	moveq	#0,d1
	move.l	$1422(a5),d2
	moveq	#$b,d3
	bsr	brief_image
	moveq	#0,d0
	move.w	$C240(a5),d0
	move.w	$1E(a5,d0.l),d4
	add.w	#$21,d4			; (rank + 0x21)
	move.w	#$fd,d0
	moveq	#$26,d1
	move.l	$1422(a5),d2
	move.w	d4,d3
	bsr	brief_image
	moveq	#$43,d0
	moveq	#$26,d1
	move.w	d4,d3
	move.w	#$ff,d6
	moveq	#$10,d7
	bsr	brief_su
	move.w	#$bc,d4			; x
	moveq	#$4e,d5			; y
	moveq	#0,d6			; k
.r:	tst.b	$C249(a5,d6.w)
	beq.s	.r1
	cmp.w	#$e8,d4
	blt.s	.r0
	addq.w	#3,d5
	move.w	#$bc,d4
.r0:	move.w	d4,d0
	move.w	d5,d1
	move.l	$1422(a5),d2
	move.w	d6,d3
	add.w	#$d,d3
	bsr	brief_image
	add.w	#$b,d4
.r1:	addq.w	#1,d6
	cmp.w	#12,d6
	blt.s	.r
	addq.w	#5,d5			; (y0 of the medals)
	moveq	#0,d6
.m:	moveq	#0,d7
	move.b	$C244(a5,d6.w),d7
	beq.s	.m3
	move.w	d6,d0
	add.w	d0,d0
	move.w	$140E(a5,d0.w),d4	; x
	move.w	d5,-(sp)
	cmp.w	#3,d6
	bge.s	.m2
	ext.w	d7
	bra.s	.m1b
.m1:	move.w	d4,d0
	move.w	d5,d1
	move.l	$1422(a5),d2
	move.w	d6,d3
	add.w	#$19,d3
	bsr	brief_image
	addq.w	#2,d5
.m1b:	dbra	d7,.m1
.m2:	move.w	d4,d0
	move.w	d5,d1
	move.l	$1422(a5),d2
	move.w	d6,d3
	add.w	#$1c,d3
	bsr	brief_image
	move.w	(sp)+,d5
.m3:	addq.w	#1,d6
	cmp.w	#5,d6
	blt.s	.m
	movem.l	(sp)+,d4-d7
	rts

; SUPERTM's image [1422] d3.w at (d0.w, d1.w) in the buffer of the scene, angle 0, scale d6.w, flags d7.w
; (su_draw). Modifies d0-d1/a0-a1.
brief_su:
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	$1422(a5),p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d6,p_scl
	move.w	d7,p_flags
	bra	su_draw

; a0 = condition (bytes, 0 at the end) -> d0.w = line aimed at by the first true operation, or -1
; (0x3455c ; operations : briefing.condition). Keeps the other registers.
brief_condition:
	movem.l	d1-d7/a0-a2,-(sp)
	move.l	a0,a2
.op:	moveq	#0,d4
	move.b	(a2)+,d4
	beq	.non
	cmp.w	#1,d4			; go to
	bne.s	.o2
	bsr	.nb
	bra	.aye
.o2:	lea	.two(pc),a1		; operations with two numbers
.o2l:	move.b	(a1)+,d0
	beq.s	.un
	cmp.b	d0,d4
	bne.s	.o2l
	bsr	.nb
	move.w	d0,d5			; a
	bsr	.nb
	move.w	d0,d6			; n
	bsr	.two_v
	tst.w	d0
	bne	.true
	bra.s	.op
.un:	cmp.w	#6,d4
	blt.s	.op
	cmp.w	#38,d4
	bgt.s	.op
	bsr	.nb
	move.w	d0,d6
	bsr	.un_v
	tst.w	d0
	bmi.s	.op			; (without effect)
	bne	.true
	bra.s	.op
.true:	move.w	d6,d0
.aye:	movem.l	(sp)+,d1-d7/a0-a2
	rts
.non:	moveq	#-1,d0
	bra.s	.aye
.two:	dc.b	2,3,4,5,11,12,27,28,29,30,31,32,33,34,0
	even

; next number (up to ',' or ')', 0x34518 / atoi) -> d0.w ; a2 advances after the separator
.nb:	moveq	#0,d0
	moveq	#0,d1			; sign
.nl:	moveq	#0,d2
	move.b	(a2)+,d2
	cmp.b	#',',d2
	beq.s	.nf
	cmp.b	#')',d2
	beq.s	.nf
	cmp.b	#'-',d2
	bne.s	.nc
	moveq	#1,d1
	bra.s	.nl
.nc:	sub.b	#'0',d2
	bcs.s	.nl
	cmp.b	#9,d2
	bhi.s	.nl
	mulu	#10,d0
	add.w	d2,d0
	bra.s	.nl
.nf:	tst.w	d1
	beq.s	.nr
	neg.w	d0
.nr:	rts

; d4 = operation, d5 = a -> d0.w = 1 true, 0 false
.two_v:
	cmp.w	#2,d4
	bne.s	.d3
	cmp.w	$c27e(a5),d5
	bgt	.v1
	bra	.v0
.d3:	cmp.w	#3,d4
	bne.s	.d4
	cmp.w	$c27e(a5),d5
	ble	.v1
	bra	.v0
.d4:	cmp.w	#11,d4			; objective a (D25E + 0x19 a) : bit 1, bit 2
	beq.s	.dob
	cmp.w	#12,d4
	beq.s	.dob
	cmp.w	#27,d4
	beq.s	.dob
	cmp.w	#28,d4
	beq.s	.dob
	cmp.w	#31,d4			; flags of wingman a (C270 + a)
	bge.s	.dfl
	move.w	d5,d0			; 4, 5, 29, 30 : state of wingman a (0x344c2)
	bsr	.ailier
	cmp.w	#4,d4
	bne.s	.d5
	cmp.w	#3,d0
	bne	.v1
	bra	.v0
.d5:	cmp.w	#5,d4
	bne.s	.d29
	cmp.w	#3,d0
	beq	.v1
	bra	.v0
.d29:	cmp.w	#29,d4
	bne.s	.d30
	cmp.w	#2,d0
	beq	.v1
	bra	.v0
.d30:	cmp.w	#1,d0
	beq	.v1
	bra	.v0
.dob:	move.w	d5,d0
	muls	#$19,d0
	add.w	#$d25e,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d0
	moveq	#2,d1
	cmp.w	#27,d4
	blt.s	.dob2
	moveq	#4,d1
.dob2:	and.b	d1,d0
	cmp.w	#11,d4
	beq.s	.dnul
	cmp.w	#28,d4
	beq.s	.dnul
	tst.b	d0
	bne	.v1
	bra	.v0
.dnul:	tst.b	d0
	beq	.v1
	bra	.v0
.dfl:	move.w	d5,d0
	add.w	#$c270,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d0
	cmp.w	#31,d4
	bne.s	.f32
	btst	#0,d0
	beq	.v1
	bra	.v0
.f32:	cmp.w	#32,d4
	bne.s	.f33
	btst	#0,d0
	bne	.v1
	bra	.v0
.f33:	cmp.w	#33,d4
	bne.s	.f34
	and.b	#3,d0
	beq	.v1
	bra	.v0
.f34:	btst	#1,d0
	bne	.v1
.v0:	moveq	#0,d0
	rts
.v1:	moveq	#1,d0
	rts

; d0.w = wingman p -> d0.w = his state (0x344c2 : 3 alive, 1 dead during this mission, 2 before ;
; later : C255)
.ailier:
	add.w	d0,d0
	move.w	$c260(a5,d0.w),d1
	bne.s	.a1
	moveq	#3,d0
	rts
.a1:	move.b	$c256(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.b	$c255(a5),d2
	ext.w	d2
	add.w	d2,d0
	cmp.w	d1,d0
	bne.s	.a2
	moveq	#1,d0
	rts
.a2:	bgt.s	.a3
	move.w	d2,d0
	rts
.a3:	moveq	#2,d0
	rts

; d4 = operation (6 to 38, one number) -> d0.w = 1 true, 0 false, -1 without effect
.un_v:
	move.w	d4,d0
	sub.w	#6,d0
	add.w	d0,d0
	move.w	.ut(pc,d0.w),d0
	jmp	.ut(pc,d0.w)
.ut:	dc.w	.u6-.ut,.u7-.ut,.u8-.ut,.u9-.ut,.u10-.ut,.ux-.ut,.ux-.ut,.u13-.ut,.u14-.ut
	dc.w	.u15-.ut,.u16-.ut,.u17-.ut,.u18-.ut,.u19-.ut,.u20-.ut,.u21-.ut,.u22-.ut,.u23-.ut
	dc.w	.u24-.ut,.u25-.ut,.u26-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut
	dc.w	.ux-.ut,.u35-.ut,.u36-.ut,.u37-.ut,.u38-.ut
.ux:	moveq	#-1,d0
	rts
.u6:	tst.w	$9e12(a5)
	beq	.w1
	bra	.w0
.u7:	tst.w	$9e12(a5)
	bne	.w1
	bra	.w0
.u8:	tst.w	$9e16(a5)
	beq	.w1
	bra	.w0
.u9:	tst.w	$9e16(a5)
	bne	.w1
	bra	.w0
.u10:	tst.w	$2ffa(a5)
	beq	.w1
	bra	.w0
.u13:	cmp.w	#4,$976e(a5)
	beq	.w1
	bra	.w0
.u14:	cmp.w	#3,$976e(a5)
	blt	.w1
	bra	.w0
.u15:	cmp.w	#3,$976e(a5)
	beq	.w1
	bra	.w0
.u16:	cmp.w	#1,$2ffc(a5)
	bne	.w1
	bra	.w0
.u17:	tst.w	$2ffe(a5)
	beq	.w1
	bra	.w0
.u18:	cmp.w	#1,$2ffe(a5)
	bne	.w0
	cmp.w	#1,$c27a(a5)
	beq	.w1
	bra	.w0
.u19:	cmp.w	#1,$3000(a5)
	bne	.w1
	bra	.w0
.u20:	tst.w	$c242(a5)
	bne	.w1
	bra	.w0
.u21:	cmp.w	#2,$c242(a5)
	bne	.w1
	bra	.w0
.u22:	cmp.w	#3,$c242(a5)
	bne	.w1
	bra	.w0
.u23:	cmp.w	#1,$c242(a5)
	bne	.w1
	bra	.w0
.u24:	cmp.w	#1,$c242(a5)
	beq	.w0
	move.w	$c242(a5),d0
	cmp.w	$3002(a5),d0
	blt	.w1
	bra	.w0
.u25:	cmp.w	#1,$c242(a5)
	beq	.w1
	move.w	$c242(a5),d0
	cmp.w	$3002(a5),d0
	bge	.w1
	bra	.w0
.u26:	cmp.w	#1,$2ffe(a5)
	bne	.w0
	cmp.w	#1,$c27a(a5)
	bgt	.w1
	bra	.w0
.u35:	bsr	fm_points		; (d0 possible, d1 completed)
	cmp.w	d0,d1
	beq	.w1
	bra	.w0
.u36:	bsr	fm_points
	cmp.w	d0,d1
	blt	.w1
	bra	.w0
.u37:	bsr	.every
	bne	.w1
	bra	.w0
.u38:	bsr	.every
	beq	.w1
.w0:	moveq	#0,d0
	rts
.w1:	moveq	#1,d0
	rts
; -> Z = 0 if the objectives 0 to BD18 - 1 are all completed (0x34494)
.every:	moveq	#0,d1
	lea	$d25e(a5),a1
.tl:	move.b	NAV_N(a5),d2		; (the byte BD18 : NAV_N)
	ext.w	d2
	cmp.w	d2,d1
	bge.s	.tv
	btst	#1,(a1)
	beq.s	.tf
	lea	$19(a1),a1
	addq.w	#1,d1
	bra.s	.tl
.tv:	moveq	#1,d0
	rts
.tf:	moveq	#0,d0
	rts

; 0x3422f : room of the debriefing (BRIEFING.VGA block 6, [988C]) : background (images 2, 3 at x [164F]),
; layers (4, 5 at [1651] ; 8 at [1657] ; 7 at [1653]), the wingman of the series (D90 : image D90 + 9, and 6,
; at [1655]) if he is alive (C260).
brief_room_debrief:
	movem.l	d4,-(sp)
	move.l	$988C(a5),d2
	move.w	$164F(a5),d0
	moveq	#0,d1
	moveq	#2,d3
	bsr	brief_image
	move.w	$164F(a5),d0
	add.w	#$140,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	move.w	$1651(a5),d0
	subq.w	#1,d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#4,d3
	bsr	brief_image
	move.w	$1651(a5),d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#5,d3
	bsr	brief_image
	move.w	$1657(a5),d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#8,d3
	bsr	brief_image
	move.w	$D90(a5),d4		; wingman of the series
	move.w	d4,d0
	add.w	d0,d0
	tst.w	$C260(a5,d0.w)
	bne.s	.m
	tst.w	d4
	beq.s	.a6
	bsr.s	.ai
.a6:	move.w	$1655(a5),d0
	moveq	#$20,d1
	move.l	$988C(a5),d2
	moveq	#6,d3
	bsr	brief_image
	tst.w	d4
	bne.s	.m
	bsr.s	.ai
.m:	move.w	$1653(a5),d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#7,d3
	bsr	brief_image
	movem.l	(sp)+,d4
	rts
.ai:	move.w	$1655(a5),d0
	moveq	#$20,d1
	move.l	$988C(a5),d2
	move.w	d4,d3
	add.w	#9,d3
	bra	brief_image

brief_scene:
	cmp.w	#20,d0
	blt.s	.s
	cmp.w	#32,d0
	bgt	.no
	sub.w	#20,d0
	bra	brief_face
.s:	tst.w	d0
	bne	.s1
	moveq	#0,d0
	moveq	#0,d1
	bra	brief_room
.s1:	cmp.w	#1,d0
	bne.s	.s5
	moveq	#$15,d0
	moveq	#-1,d1
	bra	brief_room
.s5:	cmp.w	#5,d0
	bne	.s2
	moveq	#0,d0
	moveq	#-1,d1
	bra	brief_room
.s2:	cmp.w	#2,d0
	bne	.s3
	moveq	#0,d0
	bsr	brief_commander
	clr.l	$9888(a5)		; (freed after the image : 0x35061)
	rts
.s3:	cmp.w	#3,d0
	bne	.no
	move.b	$15FA(a5),d0
	ext.w	d0
	bra	brief_commander
.no:	rts				; (other scenes : nothing drawn before their animation)

; d0.w = speaker -> d0.w = his colour : [2E34 + 2 p] ; SM2 (SM2.EXE's table, 0x2E38) : 11 and 12 are Doomsday and
; Jazz (7, $50), WC.EXE's entries from 11 on two further (13 : the titles)
brief_colour:
	cmp.w	#2,campaign_num
	bne.s	.t
	cmp.w	#11,d0
	blt.s	.t
	beq.s	.d
	cmp.w	#12,d0
	beq.s	.j
	subq.w	#2,d0
.t:	add.w	d0,d0
	move.w	$2E34(a5,d0.w),d0
	rts
.d:	moveq	#7,d0
	rts
.j:	moveq	#$50,d0
	rts

; a1 = line, a2 = text : area of the subtitle (y 160 to 199) cleared, text centred (font 0,
; colour of the speaker [2E34 + 2 p]) ; context and descriptor in LOCALS (copies of 9EE6 and 9EA2)
brief_subtitle:
	ENTER
	move.l	a1,a3
	move.l	a2,a4
	lea	C_SCREEN(a5),a0
	lea	LOCALS+$12(a5),a1
	moveq	#16-1,d0
.c1:	move.b	(a0)+,(a1)+
	dbra	d0,.c1
	lea	LOCALS+$12(a5),a0
	clr.w	4(a0)
	move.w	#BR_Y,6(a0)
	move.w	#319,8(a0)
	move.w	#199,$a(a0)
	move.w	#LOCALS+$12,p_desc
	clr.w	p_dclip
	clr.w	p_col
	bsr	tm_fill
	lea	$9EE6(a5),a0
	lea	LOCALS(a5),a1
	moveq	#17-1,d0
.c2:	move.b	(a0)+,(a1)+
	dbra	d0,.c2
	move.w	#LOCALS+$12,LOCALS(a5)
	tst.l	$9EB4(a5)		; font 0 (handle : file 0, block 0), kept at 9EB4
	bne.s	.p
	move.l	#$01000001,$9EB4(a5)
.p:	move.l	$9EB4(a5),LOCALS+6(a5)
	moveq	#0,d0
	move.b	1(a3),d0		; speaker (0xff : colour of the previous one, 9886)
	cmp.b	#$ff,d0
	bne.s	.pc
	move.w	$9886(a5),d0
	bra.s	.pd
.pc:	bsr	brief_colour
.pd:	move.b	d0,LOCALS+$a(a5)
	move.l	a4,a0
	bsr	brief_codes
	move.w	#DIGITS,d0
	move.w	#LOCALS,d1
	moveq	#0,d2
	move.w	#BR_Y,d3
	moveq	#2,d4
	bsr	txt_7597
	LEAVE

; 0x355e4 : a0 = text (address) -> DIGITS, codes replaced : $C call sign of the player ([C240] + 0xE),
; $N / $P his name, $R his rank (17BE ; double '.' avoided), $S series (9574), $T time ([9556] : %02d:%02d
; of the bytes hour, minutes), $D date ([9558] : %03d.%03d of the year then of the day), $E (12E8, 12E6),
; $K / $L (9E12, 9E16 : %d), $A the medal, $W k the string [986A + 2 k] ; other : nothing
brief_codes:
	ENTER
	lea	DIGITS(a5),a1
	moveq	#0,d7
	move.w	$C240(a5),d7		; record of the player
.l:	move.b	(a0)+,d0
	beq	.over
	cmp.b	#'$',d0
	beq.s	.code
	move.b	d0,(a1)+
	bra.s	.l
.code:	move.b	(a0)+,d0
	beq	.over
	cmp.b	#'C',d0
	bne.s	.n
	lea	$E(a5,d7.l),a2
	bsr	.cat
	bra.s	.l
.n:	cmp.b	#'N',d0
	beq.s	.np
	cmp.b	#'P',d0
	bne.s	.r
.np:	lea	(a5,d7.l),a2
	bsr	.cat
	bra.s	.l
.r:	cmp.b	#'R',d0
	bne.s	.s
	move.w	$1E(a5,d7.l),d1
	add.w	d1,d1
	moveq	#0,d2
	move.w	$17BE(a5,d1.w),d2
	lea	(a5,d2.l),a2
	bsr	.cat
	cmp.b	#'.',-1(a1)
	bne.s	.l
	cmp.b	#'.',(a0)
	bne.s	.l
	subq.l	#1,a1
	bra.s	.l
.s:	cmp.b	#'S',d0
	bne.s	.t
	lea	$9574(a5),a2
	bsr	.cat
	bra	.l
.t:	cmp.b	#'T',d0
	bne.s	.d
	moveq	#0,d2
	move.w	$9556(a5),d2
	lea	(a5,d2.l),a2
	move.b	(a2),d0
	ext.w	d0
	moveq	#2,d1
	bsr	brief_dec
	move.b	#':',(a1)+
	move.b	1(a2),d0
	ext.w	d0
	moveq	#2,d1
	bsr	brief_dec
	bra	.l
.d:	cmp.b	#'D',d0
	bne.s	.e
	moveq	#0,d2
	move.w	$9558(a5),d2
	lea	(a5,d2.l),a2
	move.w	2(a2),d0
	moveq	#3,d1
	bsr	brief_dec
	move.b	#'.',(a1)+
	move.w	(a2),d0
	moveq	#3,d1
	bsr	brief_dec
	bra	.l
.e:	cmp.b	#'E',d0
	bne.s	.k
	move.w	$12E8(a5),d0
	moveq	#3,d1
	bsr	brief_dec
	move.b	#'.',(a1)+
	move.w	$12E6(a5),d0
	moveq	#3,d1
	bsr	brief_dec
	bra	.l
.k:	cmp.b	#'K',d0
	bne.s	.k2
	move.w	$9E12(a5),d0
	moveq	#0,d1
	bsr	brief_dec
	bra	.l
.k2:	cmp.b	#'L',d0
	bne.s	.a
	move.w	$9E16(a5),d0
	moveq	#0,d1
	bsr	brief_dec
	bra	.l
.a:	cmp.b	#'A',d0			; the medal's name ([1418 + 2 [976E]])
	bne.s	.w
	move.w	$976E(a5),d1
	add.w	d1,d1
	moveq	#0,d2
	move.w	$1418(a5,d1.w),d2
	lea	(a5,d2.l),a2
	bsr	.cat
	bra	.l
.w:	cmp.b	#'W',d0		; the string [986A + 2 k], k : the next character ('0' + n : the
	bne	.l			;  name of pilot n, 98CA + 2 n)
	move.b	(a0)+,d1
	ext.w	d1
	add.w	d1,d1
	moveq	#0,d2
	move.w	$986A(a5,d1.w),d2
	lea	(a5,d2.l),a2
	bsr	.cat
	tst.b	-1(a0)
	beq.s	.over
	bra	.l
.over:	clr.b	(a1)
	LEAVE
.cat:	move.b	(a2)+,(a1)+		; a2 appended at a1 (a1 : on the final 0)
	bne.s	.cat
	subq.l	#1,a1
	rts

; d0.w = value (signed), d1.w = width (zeros on the left, sign included ; 0 : none) : digits
; appended at a1 (like printf %0nd). Modifies d0-d1.
brief_dec:
	movem.l	d2-d3/a2,-(sp)
	ext.l	d0
	lea	brief_digits+8,a2
	moveq	#0,d2			; sign
	tst.l	d0
	bpl.s	.p
	neg.l	d0
	moveq	#1,d2
.p:	moveq	#0,d3			; digits
.c:	divu	#10,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a2)
	addq.w	#1,d3
	clr.w	d0
	swap	d0
	tst.w	d0
	bne.s	.c
.z:	move.w	d3,d0
	add.w	d2,d0
	cmp.w	d1,d0
	bge.s	.g
	move.b	#'0',-(a2)
	addq.w	#1,d3
	bra.s	.z
.g:	tst.w	d2
	beq.s	.k
	move.b	#'-',-(a2)
	addq.w	#1,d3
.k:	subq.w	#1,d3
.cp:	move.b	(a2)+,(a1)+
	dbra	d3,.cp
	clr.b	(a1)
	movem.l	(sp)+,d2-d3/a2
	rts

; --- animations (model : briefing.play ; check_anim.py) ------------------------------------------

BR_IMAGE	equ	2		; brief_step : image to show
BR_STEP		equ	1		; step without image
BR_LMAX		equ	128		; elements of a list (phonetics, animation : 67 at most)

; A step of the line prepared by brief_play (the original : one vertical retrace of the VGA, 70 Hz)
; -> d0 = BR_IMAGE, BR_STEP, or 0 (line finished). First step : 1659, end of the map, scene prepared if
; it changes (close-ups, commander, room : image shown), subtitle ; then the animation of the
; scene ; finally the wait for the duration (0x7adb).
brief_step:
	ENTER
	move.w	br_phase,d0
	beq.s	.begin
	cmp.w	#1,d0
	beq	.anim
	cmp.w	#2,d0
	beq	.wait
	moveq	#0,d0
	LEAVE
.begin:	move.l	br_rep,a1
	move.b	2(a1),d1
	cmp.b	#$FE,d1
	beq.s	.c
	ext.w	d1
	move.w	d1,$1659(a5)
.c:	move.w	br_scene,d1
	move.w	br_prev,d0
	cmp.w	#BR_PLAN,d0		; (we leave the map : lines 4 to 151 cleared, 0x3633b)
	bne.s	.c1
	cmp.w	#BR_PLAN,d1
	beq.s	.c1
	bsr	brief_end_plan
.c1:	move.w	br_scene,d1
	cmp.w	#17,d1			; (funeral : ceremony)
	beq	.s17d
	cmp.w	#50,d1			; (the cinematics : 50 to 59)
	blt.s	.c1c
	cmp.w	#59,d1
	ble	.cnd
.c1c:	cmp.w	#6,d1			; (the medal ceremony : 6, 7, 8, 16)
	blt.s	.c1m
	cmp.w	#8,d1
	ble	.mdd
.c1m:	cmp.w	#16,d1
	beq	.mdd
	cmp.w	#9,d1			; (the colonel's office : 9, 12 to 15)
	beq	.ofd
	cmp.w	#12,d1
	blt.s	.c1b
	cmp.w	#15,d1
	ble	.ofd
.c1b:
	cmp.w	#BR_PLAN,d1
	bne.s	.c2
	bsr	brief_plan		; (at each line : the chosen point follows 1659)
	bsr	.st
	bsr	.waiting
	bra	.image
.c2:	cmp.w	br_prev,d1		; (change : close-ups, commander, room : image shown)
	beq.s	.c4
	cmp.w	#1,d1
	beq.s	.c3
	cmp.w	#2,d1
	beq.s	.c3
	cmp.w	#20,d1
	blt.s	.c4
	cmp.w	#32,d1
	bgt.s	.c4
.c3:	move.w	d1,d0
	bsr	brief_scene
	bsr	.st
	bsr	.init
	bra	.image
.c4:	bsr	.st
	bsr	.init
	bra	.anim

.st:	move.l	br_rep,a1		; subtitle
	move.l	br_txt,a2
	bra	brief_subtitle

.init:	move.w	#1,br_phase		; start of the animation of the scene
	clr.w	br_n
	clr.w	br_iterated
	move.w	#-1,br_mint
	move.w	br_scene,d0
	cmp.w	#20,d0			; (close-ups, and before any scene : B0 = 1, 0x3595f)
	bge.s	.ic
	tst.w	d0
	bpl.s	.i0
.ic:	move.w	#1,$B0(a5)
.i0:
	cmp.w	#10,d0			; (debriefing : tracking shot of the room)
	bne.s	.i11
	clr.w	$164F(a5)
	move.w	#$50,$1651(a5)
	move.w	#$116,$1653(a5)
	move.w	#$C8,$1655(a5)
	move.w	#$158,$1657(a5)
	rts
.i11:	cmp.w	#11,d0			; (debriefing : gestures in this room)
	beq.s	.i2
	cmp.w	#2,d0
	bne.s	.i3
.i2:
	move.l	br_phon,a0
	lea	br_lph,a1
	bra	br_lphon
.i3:	cmp.w	#3,d0
	bne.s	.i5
	move.w	#-$60,br_x0
	move.w	#$F0,br_xc
	move.w	#$FC,br_xf
	clr.w	br_di
	clr.w	br_v8
	clr.w	br_va
	clr.w	br_vc
	move.b	$15FA(a5),d0
	and.w	#$ff,d0
	bra	brief_commander
.i5:	cmp.w	#5,d0
	bne.s	.iv
	lea	$15A8(a5),a0
	lea	br_standing,a1
	moveq	#8-1,d0
.id:	move.b	(a0)+,(a1)+
	dbra	d0,.id
	lea	$137D(a5),a0
	moveq	#8-1,d0
.iz:	clr.b	(a0)
	lea	16(a0),a0
	dbra	d0,.iz
	rts
.iv:	cmp.w	#20,d0			; (close-ups, and before any scene : the original's default)
	bge.s	.iv2
	tst.w	d0
	bpl.s	.if
.iv2:
	move.l	br_phon,a0
	lea	br_lph,a1
	bsr	br_lphon
	move.l	br_anim,a0
	lea	br_lan,a1
	bra	br_lanim
.if:	rts

.waiting:			; wait for the duration (steps of 70 Hz)
	move.w	br_duration,br_n
	move.w	#2,br_phase
	rts

.anim:	move.w	br_scene,d0
	beq	.s0
	cmp.w	#1,d0
	beq	.s1
	cmp.w	#2,d0
	beq	.s2
	cmp.w	#3,d0
	beq	.s3
	cmp.w	#5,d0
	beq	.s5
	cmp.w	#10,d0
	beq	.s10
	cmp.w	#11,d0
	beq	.s11
	cmp.w	#17,d0
	beq	.s17
	cmp.w	#12,d0
	blt.s	.a6
	cmp.w	#15,d0
	ble	.s12
.a6:	cmp.w	#50,d0
	blt.s	.a6b
	cmp.w	#59,d0
	ble	.cn
.a6b:	cmp.w	#6,d0
	beq	.m6
	cmp.w	#7,d0
	beq	.m7
	cmp.w	#8,d0
	beq	.m8
	cmp.w	#16,d0
	beq	.m16
.a20:	bra	.sv			; (close-ups 20 to 30, and the original's default : no scene yet)

.s1:	bsr	.waiting		; 0x36424 (1) : nothing, wait
	bra	.wait

.s0:	move.w	br_n,d0			; 0x33c57 : 22 frames (wall screen si, heads of the audience)
	cmp.w	#$16,d0
	bne.s	.s0i
	bsr	.waiting
	bra	.wait
.s0i:	move.w	d0,d1
	bsr	brief_room
	addq.w	#1,br_n
	cmp.w	#$16,br_n
	bne	.image
	SND	$7eeb,#$19,#1,#-1	; (0x33d99, after the 22 frames : the music, after the current piece)
	bra	.image

.s2:	lea	br_ph,a0		; 0x36424 (2) : gestures of the commander (block 3)
	bsr	br_done
	bne.s	.s2i
	tst.w	br_iterated		; (end read : timer expired, exit without waiting)
	beq.s	.s2a
	tst.w	br_duration
	beq	.over
.s2a:	bsr	.waiting
	bra	.wait
.s2i:	st	br_iterated
	lea	br_ph,a0
	bsr	br_lpas
	move.w	br_ph+8,d3
	bmi	.image
	move.w	#$E1,d0
	moveq	#$22,d1
	move.l	$975E(a5),d2
	bsr	brief_image
	bra	.image

.s10:	move.w	br_n,d4			; 0x3436e : tracking shot of the debriefing room (48 frames)
	cmp.w	#$30,d4
	bne.s	.s10i
	bsr	.waiting
	bra	.wait
.s10i:	move.b	$161D(a5,d4.w),d4
	ext.w	d4
	lea	.s10t(pc),a2
	moveq	#5-1,d5
.s10l:	move.w	(a2)+,d0		; (offset of the layer, addition)
	move.w	(a2)+,d1
	add.w	d4,d1
	bpl.s	.s10p
	moveq	#0,d1
.s10p:	sub.w	d1,(a5,d0.w)
	dbra	d5,.s10l
	bsr	brief_room_debrief
	addq.w	#1,br_n
	bra	.image
.s10t:	dc.w	$164F,0,$1651,1,$1657,2,$1655,3,$1653,3

.s11:	lea	br_ph,a0		; 0x36424 (11) : gestures of the commander in the debriefing room
	bsr	br_done
	bne.s	.s11i
	tst.w	br_iterated
	beq.s	.s11a
	tst.w	br_duration
	beq	.over
.s11a:	bsr	.waiting
	bra	.wait
.s11i:	st	br_iterated
	lea	br_ph,a0
	bsr	br_lpas
	bsr	brief_room_debrief
	move.w	br_ph+8,d3
	bmi	.image
	add.w	#$11,d3
	move.w	$1657(a5),d0
	moveq	#$35,d1
	move.l	$988C(a5),d2
	bsr	brief_image
	bra	.image

.s17d:	move.l	br_rep,a1		; scene 17 (preparation : 165B = -1 ; 0x3a314) : subtitle (A98E
	cmp.b	#17,(a1)		;  filled with 2E16 ; 0x109b2 "%X%Y%F%s%P" : x 0, y 160, colour [9886])
	bne.s	.s17s
	move.w	#-1,$165B(a5)
.s17s:	move.l	br_txt,a0
	bsr	brief_codes
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$a82a,TX_CTX(a5)	; (context of the scenes : the other subtitles, LOCALS)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$9886+1(a5),d0
	move.l	d0,(a1)+
	move.l	#DIGITS,(a1)+
	move.w	#$246a,d0
	bsr	ch_ds
	bsr	txt_buffer
	move.w	#1,$b0(a5)
	move.w	br_duration,br_n
	move.w	#1,br_phase
.s17:	tst.w	br_n			; one image of the ceremony (F_3a15e) per step, until the end of
	beq	.over			; the duration
	subq.w	#1,br_n
	bsr	F_3a15e
	tst.w	d0
	bne	.image
	moveq	#BR_STEP,d0
	LEAVE

.ofd:	cmp.w	#9,d1			; the colonel's office : preparation (0x34c77 / 0x34c82) : 165B = -1 ;
	beq.s	.of1			;  12 to 15, when the scene changes : stars over the whole scene
	cmp.w	br_prev,d1		;  (0x3eeda(0), 9ED6 copied to 9D46, 0x3af36(9D46, -1, 0x10), 165F = 1)
	beq.s	.of2
	move.w	#-1,$165B(a5)
	moveq	#0,d0
	bsr	f_3eeda
	lea	BR_SCENE(a5),a0
	lea	$9D46(a5),a1
	moveq	#16-1,d0
.ofc:	move.b	(a0)+,(a1)+
	dbra	d0,.ofc
	move.w	#$9D46,d0
	moveq	#-1,d1
	moveq	#$10,d2
	bsr	fu_stars_init
	move.w	#1,$165F(a5)
	bra.s	.of2
.of1:	move.w	#-1,$165B(a5)
.of2:	move.l	br_txt,a0		; (0x34d82 : a line without text : its preparation only)
	tst.b	(a0)
	beq	.over
	bsr	brief_codes		; 0x35232 : subtitle like the ceremony's (A98E filled with 2E16 ;
	move.w	#$a98e,d0		;  0x109b2 "%X%Y%F%s%P" at 1730 : x 0, y 160, colour [9886])
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$a82a,TX_CTX(a5)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$9886+1(a5),d0
	move.l	d0,(a1)+
	move.l	#DIGITS,(a1)+
	move.w	#$1730,d0
	bsr	ch_ds
	bsr	txt_buffer
	move.w	br_duration,br_n
	move.w	#1,br_phase
	cmp.w	#9,br_scene
	bne.s	.s12
	moveq	#0,d0			; 9 : image 0 of [988C] (the title), shown, wait (0x7adb)
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#0,d3
	bsr	brief_image
	bsr	.waiting
	bra	.image
.s12:	tst.w	br_n			; 12 to 15 : until the timer of the line ends, an image per step :
	beq	.over			;  stars (0x3b07b), images 3 and s - 8 (the colonel) of [988C], image 8
	subq.w	#1,br_n			;  at (0x50, 0x7F)
	cmp.w	#1,$165F(a5)
	bne.s	.s12a
	bsr	fu_stars
.s12a:	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	move.w	br_scene,d3
	subq.w	#8,d3
	bsr	brief_image
	moveq	#$50,d0
	moveq	#$7F,d1
	move.l	$988C(a5),d2
	moveq	#8,d3
	bsr	brief_image
	bra	.image

.cnd:	move.w	#-1,$165B(a5)		; the cinematics : preparation 0x34c38 (165B = -1) ; a line without text :
	move.l	br_txt,a0		;  nothing more (0x34d82)
	tst.b	(a0)
	beq	.over
	move.w	#-1,$9E60(a5)		; 0x48243 : [9E60] = -1, [3988] = 0, the subtitle (0x355e4 ; A98E filled with
	clr.w	$3988(a5)		;  2E16 ; 0x109b2 at 398A : x 0, y 160, colour [9886])
	bsr	brief_codes
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$9886+1(a5),d0
	move.l	d0,(a1)+
	move.l	#DIGITS,(a1)+
	move.w	#$398a,d0
	bsr	ch_ds
	bsr	txt_buffer
	move.w	br_scene,d0		; the objects of scene k (50 + k) at their start
	sub.w	#50,d0
	move.w	d0,cn_k
	bsr	cine_init
	move.w	#1,$B0(a5)
	clr.w	cn_di
	sf	cn_post
	move.w	#1,br_phase
.cn:	tst.b	cn_post			; a step per image : (after the previous one : [9E60] counted down, then
	beq.s	.cnr			;  the end ; [B0] set again ; an object done : the end, the wait of the
	cmp.w	#-1,$9E60(a5)		;  line without [9E60]) ; [B0] - 1, every object (0x47c2e)
	beq.s	.cn1
	tst.w	$9E60(a5)
	bne.s	.cn0
	addq.w	#1,cn_di
	bra.s	.cn1
.cn0:	subq.w	#1,$9E60(a5)
.cn1:	tst.w	$B0(a5)
	bne.s	.cn2
	move.w	$B2(a5),d0
	tst.w	$2E14(a5)
	beq.s	.cn3
	addq.w	#1,d0
.cn3:	move.w	d0,$B0(a5)
.cn2:	tst.w	cn_di
	beq.s	.cnr
	cmp.w	#-1,$9E60(a5)
	bne	.over
	bsr	.waiting
	bra	.wait
.cnr:	st	cn_post
	subq.w	#1,$B0(a5)
	move.w	cn_k,d0
	bsr	cine_objects
	or.w	d0,cn_di
	bra	.image

.mdd:	move.w	#-1,$165B(a5)		; the medal ceremony : preparation 0x34c77 (165B = -1) ; a line without
	move.l	br_txt,a0		;  text : nothing more (0x34d82)
	tst.b	(a0)
	beq	.over
	bsr	brief_codes		; subtitle (0x355e4 ; A98E filled with 2E16 ; 0x109b2 at 16D8 / 16E3 /
	move.w	#$a98e,d0		;  16EE / 16F9 for 16, 6, 7, 8 : x 0, y 160, colour [9886])
	move.b	$2e16(a5),d1
	bsr	m_fill
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$9886+1(a5),d0
	move.l	d0,(a1)+
	move.l	#DIGITS,(a1)+
	move.w	br_scene,d1
	move.w	#$16d8,d0
	cmp.w	#16,d1
	beq.s	.mdf
	move.w	#$16e3,d0
	cmp.w	#6,d1
	beq.s	.mdf
	move.w	#$16ee,d0
	cmp.w	#7,d1
	beq.s	.mdf
	move.w	#$16f9,d0
.mdf:	bsr	ch_ds
	bsr	txt_buffer
	move.w	#1,br_phase
	clr.w	br_n
	move.w	br_scene,d0
	cmp.w	#6,d0
	bne.s	.mdi7
	move.l	br_phon,a0		; 6 : the phonetics (like scene 2)
	lea	br_lph,a1
	bsr	br_lphon
	bra	.m6
.mdi7:	cmp.w	#7,d0
	bne.s	.mdi8
	move.w	$976E(a5),d0		; 7 : from (x [140E + 2 [976E]], 0x57), n = 200
	add.w	d0,d0
	move.w	$140E(a5,d0.w),md_x
	move.w	#$57,md_y
	move.w	#200,md_c
	bra	.m7
.mdi8:	cmp.w	#8,d0
	bne	.m16
	move.b	$2e16(a5),d0		; 8 : the scene filled, the timer of the line, si = 8 (0x33a1d : the
	bsr	brief_fill		;  dispatcher's si, the scene)
	move.w	br_duration,md_t
	move.w	#8,md_si
	bra	.m8

.m16:	move.w	br_n,d4			; 0x33681 : the hangar's doors open (81 images, si = 2 n), then the wait,
	cmp.w	#$51,d4			;  then the medal's piece (0x7eeb(p, 1, -1) : table at cs:0x4ca)
	bne.s	.m16i
	move.w	$976E(a5),d0
	cmp.w	#4,d0
	bhi.s	.m16w
	move.b	.m16t(pc,d0.w),d0
	move.w	d0,md_music
.m16w:	bsr	.waiting
	bra	.wait
.m16t:	dc.b	$27,$27,$28,$26,$28,0
.m16i:	move.w	d4,d5
	add.w	d5,d5
	moveq	#0,d0
	moveq	#0,d1
	move.l	$1422(a5),d2
	moveq	#$29,d3
	bsr	brief_image
	moveq	#$5c,d0
	sub.w	d5,d0
	moveq	#$40,d1
	move.l	$1422(a5),d2
	moveq	#$2b,d3
	bsr	brief_image
	move.w	d5,d0
	add.w	#$e4,d0
	moveq	#$40,d1
	move.l	$1422(a5),d2
	moveq	#$2c,d3
	bsr	brief_image
	moveq	#0,d0
	moveq	#$40,d1
	move.l	$1422(a5),d2
	moveq	#$2a,d3
	bsr	brief_image
	move.w	#$13f,d0
	moveq	#$40,d1
	moveq	#$2a,d3
	move.w	#$100,d6
	moveq	#$10,d7
	bsr	brief_su
	addq.w	#1,br_n
	bra	.image

.m6:	lea	br_ph,a0		; 0x337e4 : the speaker's mouth (phonetics), [1422] image v + 1 at (0x79, 8)
	bsr	br_done
	beq.s	.m6e
	lea	br_ph,a0
	bsr	br_lpas
	bsr	.m6bg
	move.w	br_ph+8,d3
	bmi	.image
	addq.w	#1,d3
	moveq	#$79,d0
	moveq	#8,d1
	move.l	$1422(a5),d2
	bsr	brief_image
	bra	.image
.m6e:	bsr	.m6bg			; (the end : the mouth closed, then the wait)
	bsr	.waiting
	bra	.image
.m6bg:	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#0,d3
	bsr	brief_image
	moveq	#0,d0
	moveq	#0,d1
	move.l	$1422(a5),d2
	moveq	#0,d3
	bra	brief_image

.m7:	cmp.w	#$20,br_n		; 0x33941 : the medal zoomed in (32 images, scale 51 200 / n), then the wait
	bne.s	.m7i
	bsr	.waiting
	bra	.wait
.m7i:	bsr	brief_decorations
	move.l	#$c800,d6
	divu.w	md_c,d6
	move.w	md_x,d0
	move.w	md_y,d1
	moveq	#$c,d3
	moveq	#0,d7
	bsr	brief_su
	subq.w	#1,md_x
	addq.w	#2,md_y
	subq.w	#1,md_c
	addq.w	#1,br_n
	bra	.image

.m8:	tst.w	md_t			; 0x33a1d : the applause until the timer of the line ends ([1422] image
	beq.s	.m8e			;  0x26 + si % 3), then the wait
	subq.w	#1,md_t
	addq.w	#1,md_si
	bsr	.m6bg
	moveq	#0,d3
	move.w	md_si,d3
	divu.w	#3,d3
	swap	d3
	add.w	#$26,d3
	moveq	#0,d0
	moveq	#0,d1
	move.l	$1422(a5),d2
	bsr	brief_image
	bra	.image
.m8e:	bsr	.waiting
	bra	.wait

.s3:	move.w	br_n,d4			; 0x34037 : tracking shot (32 frames)
	beq	.s3d
	subq.w	#1,d4			; (step si of the previous frame)
	cmp.w	#$22,br_di
	bge.s	.s3a
	addq.w	#1,br_di
.s3a:	cmp.w	#$C,d4
	bge.s	.s3b
	move.w	d4,d0
	add.w	d0,d0
	move.w	$15B2(a5,d0.w),br_v8
	move.w	$15CA(a5,d0.w),br_va
	move.w	$15E2(a5,d0.w),br_vc
.s3b:	cmp.w	#$18,d4
	ble.s	.s3c
	moveq	#$23,d0
	sub.w	d4,d0
	add.w	d0,d0
	move.w	$15B2(a5,d0.w),br_v8
.s3c:	move.w	br_v8,d0
	add.w	d0,br_x0
	move.w	br_va,d0
	add.w	d0,br_xc
	move.w	br_vc,d0
	add.w	d0,br_xf
	cmp.w	#$20,br_n
	bne.s	.s3d
	move.w	#1,br_post		; (after the wait : commander freed)
	bsr	.waiting
	bra	.wait
.s3d:	move.w	br_x0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#1,d3
	bsr	brief_image
	move.w	br_x0,d0
	add.w	#$140,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#2,d3
	bsr	brief_image
	move.w	br_di,d0
	moveq	#0,d3
	move.b	$15FA(a5,d0.w),d3
	move.w	br_xc,d0
	moveq	#$7F,d1
	move.l	$9888(a5),d2
	bsr	brief_image
	move.w	br_xf,d0
	moveq	#$7F,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	addq.w	#1,br_n
	bra	.image

.s5:	cmp.w	#$28,br_n		; 0x33e5e : the audience stands up (40 frames)
	bne.s	.s5i
	bsr	.waiting
	bra	.wait
.s5i:	tst.w	br_n
	bne.s	.s5m
	SND	$7eeb,#$1a,#1,#-1	; (0x33e84, at the start : the music of the end of the briefing)
.s5m:	lea	$987E(a5),a0		; (audience freed by a scene of the commander : reload)
	tst.l	(a0)
	bne.s	.s5r
	move.l	#HANDLE_BRIEF+4,(a0)
.s5r:	lea	$9872(a5),a0
	tst.l	(a0)
	bne.s	.s5f
	move.l	#HANDLE_BRIEF+5,(a0)
.s5f:	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#0,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$3C,d1
	move.l	$975A(a5),d2
	moveq	#0,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$40,d1
	move.l	$975A(a5),d2
	moveq	#$16,d3
	bsr	brief_image
	moveq	#0,d4			; p
	lea	br_standing,a3
.s5p:	tst.b	(a3,d4.w)
	bne.s	.s5d
	moveq	#5,d0
	bsr	m_random
	tst.w	d0
	bne.s	.s5d
	move.b	#1,(a3,d4.w)
.s5d:	move.w	d4,d0
	lsl.w	#4,d0
	lea	$137D(a5,d0.w),a4
	moveq	#0,d5
	move.b	(a4),d5			; f
	move.w	d4,d0
	move.w	d5,d1
	moveq	#0,d2
	bsr	brief_pilot
	cmp.b	#1,(a3,d4.w)
	bne.s	.s5s
	cmp.w	#$B,d5
	bge.s	.s5s
	addq.b	#1,(a4)
.s5s:	addq.w	#1,d4
	cmp.w	#8,d4
	blt.s	.s5p
	addq.w	#1,br_n
	bra	.image

.sv:	tst.w	br_iterated		; 0x3595f : close-up, mouth and eyes
	beq.s	.sv1
	move.w	br_mint,d0		; (after the image : timer 0x260:6)
	bmi.s	.sv1
	beq	.over
	subq.w	#1,br_mint
.sv1:	lea	br_ph,a0
	bsr	br_done
	bne.s	.svi
	lea	br_an,a0
	bsr	br_done
	bne.s	.svi
	tst.w	br_mint			; (lists finished : timer started, end)
	bpl	.over
	moveq	#-1,d0
	moveq	#-1,d1
	bsr	brief_face_image
	bsr	.waiting
	bra	.image
.svi:	st	br_iterated
	lea	br_ph,a0
	bsr	br_lpas
	tst.w	d0
	beq.s	.sv2
	tst.w	br_mint
	bpl.s	.sv2
	move.w	br_duration,br_mint
.sv2:	lea	br_an,a0
	bsr	br_lpas
	cmp.w	#$A,br_an+8
	bne.s	.sv3
	move.w	#-1,br_an+8
.sv3:	subq.w	#1,$B0(a5)		; (an image every [B2] steps)
	bgt.s	.svp
	move.w	$B2(a5),$B0(a5)
	move.w	br_ph+8,d0
	move.w	br_an+8,d1
	bsr	brief_face_image
	bra.s	.image
.svp:	moveq	#BR_STEP,d0
	LEAVE

.wait:	tst.w	br_n			; wait
	beq.s	.over
	subq.w	#1,br_n
	moveq	#BR_STEP,d0
	LEAVE
.over:	tst.w	md_music		; (scene 16 : the medal's piece, after the wait)
	beq.s	.ov2
	moveq	#0,d1
	move.w	md_music,d1
	clr.w	md_music
	SND	$7eeb,d1,#1,#-1
.ov2:	tst.w	br_post
	beq.s	.fin2
	clr.w	br_post
	clr.l	$9888(a5)		; (commander freed)
.fin2:	move.w	#3,br_phase
	moveq	#0,d0
	LEAVE
.image:	moveq	#BR_IMAGE,d0
	LEAVE

; Lists (0x3553e, 0x354a0) : elements of 2 words (value, number of steps), end : -1 ; reading : br_ph,
; br_an (address of the list, offset of the current element, counter, current value).

; a0 = phonetics, a1 = list (br_lph) : mouth of each letter (table 167A ; '$' : 9) and its number
; of steps (digits that follow, 1 else) ; other characters : nothing. Initialises br_ph.
br_lphon:
	move.l	a1,br_ph
	clr.l	br_ph+4
	clr.w	br_ph+8
.l:	move.b	(a0)+,d0
	beq.s	.f
	cmp.b	#'$',d0
	bne.s	.a
	moveq	#9,d1
	bra.s	.n
.a:	cmp.b	#'a',d0
	blo.s	.l
	cmp.b	#'z',d0
	bhi.s	.l
	and.w	#$ff,d0
	add.w	d0,d0
	move.w	$167A(a5,d0.w),d1
.n:	move.w	d1,(a1)+
	moveq	#1,d2
	moveq	#0,d1
.c:	move.b	(a0),d0
	cmp.b	#'0',d0
	blo.s	.e
	cmp.b	#'9',d0
	bhi.s	.e
	addq.l	#1,a0
	mulu	#10,d1
	sub.b	#'0',d0
	and.w	#$f,d0
	add.w	d0,d1
	move.w	d1,d2
	bra.s	.c
.e:	move.w	d2,(a1)+
	bra.s	.l
.f:	move.l	#$FFFF0000,(a1)
	rts

; a0 = animation ("RA45,81,01,..."), a1 = list (br_lan) : R : restart (-2) ; else hexadecimal
; digit (eyes) and number (atoi) up to the comma. Initialises br_an.
br_lanim:
	move.l	a1,br_an
	clr.l	br_an+4
	clr.w	br_an+8
	moveq	#0,d3			; elements
.l:	move.b	(a0)+,d0
	beq.s	.f
	ext.w	d0
	cmp.w	#'R',d0
	bne.s	.h
	move.w	#-2,(a1)+
	move.w	d3,(a1)+
	bra.s	.l
.h:	cmp.w	#'A',d0
	blt.s	.d
	cmp.w	#'F',d0
	bgt.s	.d
	sub.w	#$37,d0
	bra.s	.v
.d:	sub.w	#$30,d0
.v:	move.w	d0,(a1)+
	moveq	#0,d1
	moveq	#0,d2			; (1 : end of the digits)
.c:	move.b	(a0),d0
	beq.s	.e
	addq.l	#1,a0
	cmp.b	#',',d0
	beq.s	.e
	tst.w	d2
	bne.s	.c
	cmp.b	#'0',d0
	blo.s	.x
	cmp.b	#'9',d0
	bhi.s	.x
	mulu	#10,d1
	sub.b	#'0',d0
	and.w	#$f,d0
	add.w	d0,d1
	bra.s	.c
.x:	moveq	#1,d2
	bra.s	.c
.e:	move.w	d1,(a1)+
	addq.w	#1,d3
	bra.s	.l
.f:	move.l	#$FFFF0000,(a1)
	rts

; a0 = reading : current element = the end (-1) ? -> Z = 1 if so. Modifies d0/a1.
br_done:
	move.l	(a0),a1
	move.w	4(a0),d0
	cmp.w	#-1,(a1,d0.w)
	rts

; a0 = reading : one step (0x3595f, 0x36424) : counter elapsed -> next element (the first one is skipped,
; like the original), -2 : restart at the start -> d0 = 1 if the end has just been read, 0 else. Modifies
; d1/a1.
br_lpas:
	move.w	6(a0),d0
	subq.w	#1,6(a0)
	tst.w	d0
	bne.s	.r
	move.l	(a0),a1
	move.w	4(a0),d1
	cmp.w	#-1,(a1,d1.w)
	beq.s	.l
	addq.w	#4,d1
.l:	cmp.w	#-2,(a1,d1.w)
	bne.s	.l2
	moveq	#0,d1
.l2:	move.w	d1,4(a0)
	move.w	(a1,d1.w),d0
	move.w	d0,8(a0)
	cmp.w	#-1,d0
	bne.s	.v
	moveq	#1,d0
	rts
.v:	move.w	2(a1,d1.w),d0
	add.w	d0,d0
	move.w	d0,6(a0)
.r:	moveq	#0,d0
	rts

	section	bss
brief_digits:	ds.b	8
brief_desc:	ds.b	16		; (descriptor of the scene kept during the map)
	even
br_rep:		ds.l	1		; current line (brief_play)
br_txt:		ds.l	1		; its text, its phonetics, its animation
br_phon:	ds.l	1
br_anim:	ds.l	1
br_scene:	ds.w	1
br_prev:	ds.w	1		; scene of the previous one (-1 : first)
br_last_scene:	ds.w	1		; scene of the last line played (brief_play)
db_m:		ds.l	1		; lines of the debriefing (debrief_start)
br_duration:	ds.w	1		; duration in steps of 70 Hz
br_phase:	ds.w	1		; 0 start, 1 animation, 2 wait, 3 finished
br_n:		ds.w	1		; frame, or wait steps left
br_iterated:	ds.w	1		; (gestures, close-ups : at least one step done)
br_mint:	ds.w	1		; timer of the close-ups (steps ; -1 : not started)
br_post:	ds.w	1		; (1 : commander freed at the end)
md_x:		ds.w	1		; the medal ceremony : scene 7's place, its counter (n), scene 8's
md_y:		ds.w	1		;  timer and si, the piece after scene 16 (0 : none)
md_c:		ds.w	1
md_t:		ds.w	1
md_si:		ds.w	1
md_music:	ds.w	1
cn_c:		ds.w	1		; the cinematic : c, v, the scene k, its result (di), the step after an
cn_v:		ds.w	1		;  image to finish
cn_k:		ds.w	1
cn_di:		ds.w	1
cn_post:	ds.b	1
	even
cn_obj:		ds.b	CN_MAX		; (the objects, changed by their scripts)
br_x0:		ds.w	1		; tracking shot (0x34037)
br_xc:		ds.w	1
br_xf:		ds.w	1
br_di:		ds.w	1
br_v8:		ds.w	1
br_va:		ds.w	1
br_vc:		ds.w	1
br_ph:		ds.w	5		; readings : list (l), element (offset), counter, value
br_an:		ds.w	5
br_standing:	ds.b	8		; (scene 5 : pilot standing up)
br_lph:		ds.l	BR_LMAX
br_lan:		ds.l	BR_LMAX
	section	text
