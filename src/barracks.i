; barracks.i - the barracks (0x38a1d ; model : tools-py/wc/barracks.py) :
; background (RECROOM.VGA block 0xC, image 0), the 8 slots of SAVEGAME.WLD (savegame.i), "View your
; medals" (the dress uniform : ending.i en_uniform), animated : the
; slots' blinking lights, a drop falling from the tap (a sound when it lands, then a splash), a
; flickering lamp ; status line (the text of the zone under the mouse). Each
; routine is one step of the model (aff68 BARRACKS=1 compares them) ; the interactive loop is in
; flight_game.s (barracks_play). The scene is the screen itself (the original : a buffer off the screen,
; copied : same pixels). To include after bar.i.

BR_ZONES	equ	$1D12		; 21 entries of 10 bytes : value, x0, y0, x1, y1 ; end -1 (0-15 : slots)
BR_TEXTS	equ	$1E0C		; far pointer of each zone's text (2 per slot, then 16-19)
BR_EMPTY_SLOT	equ	$1E04		; far pointer : "Save this campaign  "
BR_PICTURES	equ	$1DE4		; (x, y) of each slot's picture
BR_HANGAR	equ	16
BR_BAR		equ	17
BR_DOS		equ	18
BR_SLOT		equ	0		; (barracks_click's results : 0 a slot's zone (br_zone), 1 "Load a game
BR_FIRST	equ	1		;  first.", 2 "View your medals", 7 the mission, 8 back to the bar, 9 quit)
BR_MEDALS	equ	2
BR_MEDALS_Z	equ	19
BR_MISSION	equ	7
BR_BACK		equ	8
BR_QUIT		equ	9

	section	text

; image d3.w of the barracks' block at (d0.w, d1.w) into the scene
br_image:
	move.l	#HANDLE_BAR+$c,d2
	move.w	#BAR_SCENE,d4
	bra	bar_image

; 0x38a1d until its loop : scene = the whole screen ; status line (context 9900, zones 1D12, texts
; 1E0C) ; slots : each one's counter 0xae23(13) and period 13 + 0xae23(12) ; drop off (-99), its
; countdown 20, splash ended (0x31), lamp on ; SAVEGAME.WLD (sg_open : made again if it is not
; there) ; the slots' texts (sg_slot_texts) ; the scene (bk_scene) ; mouse at (160, 100).
barracks_start:
	ENTER
	SND	$7eeb,#$23,#2,#1	; the barracks' music
	move.w	#BAR_SCENE,d0		; scene = the whole screen
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	clr.w	BAR_SCENE+4(a5)
	clr.w	BAR_SCENE+6(a5)
	move.w	#$13f,BAR_SCENE+8(a5)
	move.w	#$c7,BAR_SCENE+$a(a5)
	move.w	#BAR_STATUS_DESC,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	moveq	#0,d0
	bsr	f_3eeda
	move.w	#BR_ZONES,$98f8(a5)
	move.w	#BR_TEXTS,$98fa(a5)
	move.w	BAR_DEFAULT(a5),$98fc(a5)
	move.w	#BAR_STATUS_DESC,BAR_STATUS_CTX(a5)
	move.w	#$a8a6,BAR_STATUS_CTX+$c(a5)
	move.w	#$a8a6,BAR_STATUS_CTX+$e(a5)
	move.b	#2,BAR_STATUS_CTX+$10(a5)
	clr.b	$a8a6(a5)
	lea	BAR_STATUS_CTX(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	moveq	#-1,d2
	bsr	F_74e5
	clr.w	$98f6(a5)
	moveq	#0,d7			; slots' counters and periods
.c:	moveq	#$d,d0
	moveq	#0,d1
	bsr	F_ae23
	lea	br_count,a0
	move.w	d0,(a0,d7.w*2)
	moveq	#$c,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	#$d,d0
	lea	br_period,a0
	move.w	d0,(a0,d7.w*2)
	lea	br_last,a0
	clr.l	(a0,d7.w*4)
	addq.w	#1,d7
	cmp.w	#8,d7
	blt.s	.c
	move.w	#-99,br_drop_y
	clr.w	br_drop_v
	move.w	#$14,br_wait
	move.w	#$31,br_splash
	clr.w	br_lamp_count
	move.w	#1,br_lamp
	clr.w	br_tick
	clr.w	br_text
	clr.l	br_medal_t
	bsr	sg_open
	bsr	sg_slot_texts
	bsr	bk_scene
	move.w	#$a0,$84a4(a5)
	move.w	#$64,$84a6(a5)
	move.w	#$a0,$84ee(a5)
	move.w	#$64,$84f0(a5)
	LEAVE

; 0x38429 : the background, each slot's light 0xA, or its picture and light 9 when used
bk_scene:
	ENTER
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d3
	bsr	br_image
	moveq	#0,d7
.s:	moveq	#$a,d6
	lea	br_used,a0
	tst.b	(a0,d7.w)
	beq.s	.l
	move.w	BR_PICTURES(a5,d7.w*4),d0
	move.w	BR_PICTURES+2(a5,d7.w*4),d1
	move.w	d7,d3
	addq.w	#1,d3
	bsr	br_image
	moveq	#9,d6
.l:	move.w	d7,d0			; light at (0x8F + (i % 2) 0x1F, 0xA7 + (i / 2) 5)
	and.w	#1,d0
	mulu	#$1f,d0
	add.w	#$8f,d0
	move.w	d7,d1
	lsr.w	#1,d1
	mulu	#5,d1
	add.w	#$a7,d1
	move.w	d6,d3
	bsr	br_image
	addq.w	#1,d7
	cmp.w	#8,d7
	blt.s	.s
	LEAVE

; "View your medals" with a game (0x38be4) : the mission's data (0x3601a(C256, C255) : the subtitle's system
; and date) ; unless the double click's delay ([84C0] ticks of [84B4]) has not passed since the last time (->
; d0.w = 0) : the screen filled (2E16), the scene the screen from line 24 (db_542b ; the original : 9ED6 cut
; at y 0x7F, the screen's clipping lines 24 to 151), the dress uniform and its subtitle (en_uniform, 0x33479
; until its key) -> 1.
br_medals_start:
	ENTER
	move.b	$c256(a5),d0
	ext.w	d0
	move.b	$c255(a5),d1
	ext.w	d1
	bsr	F_3601a
	move.l	$84b4(a5),d0
	sub.l	br_medal_t,d0
	cmp.l	$84c0(a5),d0
	bgt.s	.go
	moveq	#0,d0
	LEAVE
.go:	bsr	db_542b
	bsr	en_uniform
	moveq	#1,d0
	LEAVE

; after the uniform's key : the time kept ; the screen filled with 2E16 ; the whole screen's clipping, the
; scene the whole screen again ; the scene (0x38429), a step (0x389f0).
br_medals_end:
	ENTER
	move.l	$84b4(a5),br_medal_t
	move.w	#C_SCREEN,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.w	#BAR_SCENE,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	clr.w	BAR_SCENE+4(a5)
	clr.w	BAR_SCENE+6(a5)
	move.w	#$13f,BAR_SCENE+8(a5)
	move.w	#$c7,BAR_SCENE+$a(a5)
	bsr	bk_scene
	bsr	barracks_step
	LEAVE

; end of 0x38943 (a slot's zone, savegame.i) : the slots' texts (0x38385), the scene (0x38429)
br_slot_end:
	ENTER
	bsr	sg_slot_texts
	bsr	bk_scene
	LEAVE

; 0x389f0, every 2 ticks of 60 Hz : the lights' panel (0x19), the tap's wall (0x24) ; t = [84B4] / 3 ;
; each slot's light (used : its counter, + 1 when t / 4 changes, back to 0 every period ; image 0x18 -
; counter, at least 0xB... ; empty : 0xB) ; when t changes (its word kept, sign-extended), the drop :
; its countdown, falling (y += v, v + 1), landed below 0x73 (sound, splash, countdown 20) ; the drop
; (0x1B + y / 40) and the tap (0x23) ; the splash (0x25-0x30) ; the lamp (0x31 on, 0x1A off) ; the
; status line.
barracks_step:
	ENTER
	move.w	#$93,d0
	move.w	#$a7,d1
	moveq	#$19,d3
	bsr	br_image
	move.w	#$130,d0
	move.w	#$90,d1
	moveq	#$24,d3
	bsr	br_image
	move.l	$84b4(a5),d5
	divu.l	#3,d5			; t
	moveq	#0,d7
.s:	moveq	#$b,d3
	lea	br_used,a0
	tst.b	(a0,d7.w)
	beq.s	.d
	move.l	d5,d0
	lsr.l	#2,d0			; t / 4
	lea	br_last,a0
	cmp.l	(a0,d7.w*4),d0
	beq.s	.i
	move.l	d0,(a0,d7.w*4)
	lea	br_count,a1
	addq.w	#1,(a1,d7.w*2)
	lea	br_period,a0
	moveq	#0,d1
	move.w	(a0,d7.w*2),d1
	divul.l	d1,d1:d0		; (t / 4) % period
	tst.l	d1
	bne.s	.i
	clr.w	(a1,d7.w*2)
.i:	lea	br_count,a1
	move.w	(a1,d7.w*2),d0
	moveq	#$18,d3
	cmp.w	#$d,d0
	bge.s	.d
	sub.w	d0,d3
.d:	move.w	d7,d0			; at (0x94 + (i % 2) 0xE, 0xA6 + (i / 2) 5)
	and.w	#1,d0
	mulu	#$e,d0
	add.w	#$94,d0
	move.w	d7,d1
	lsr.w	#1,d1
	mulu	#5,d1
	add.w	#$a6,d1
	bsr	br_image
	addq.w	#1,d7
	cmp.w	#8,d7
	blt	.s
	move.w	br_tick,d0		; the drop
	ext.l	d0
	cmp.l	d5,d0
	beq	.dr
	move.w	d5,br_tick
	subq.w	#1,br_wait
	bne.s	.w
	move.w	#-5,br_drop_y
	move.w	#3,br_drop_v
.w:	cmp.w	#-99,br_drop_y
	beq.s	.dr
	move.w	br_drop_v,d0
	add.w	d0,br_drop_y
	addq.w	#1,br_drop_v
	cmp.w	#$73,br_drop_y
	ble.s	.dr
	move.w	#-99,br_drop_y
	move.w	#$25,br_splash
	move.w	#$14,br_wait
	SFX	#$62e,#0,#$7f,#$78,#1,#$a
.dr:	move.w	br_drop_y,d1
	cmp.w	#-99,d1
	beq.s	.sp
	ext.l	d1
	divs.w	#$28,d1
	moveq	#$1b,d3
	add.w	d1,d3
	move.w	#$12a,d0
	move.w	br_drop_y,d1
	bsr	br_image
	move.w	#$131,d0
	moveq	#$2e,d1
	moveq	#$23,d3
	bsr	br_image
.sp:	move.w	br_splash,d3		; the splash
	cmp.w	#$31,d3
	beq.s	.la
	addq.w	#1,br_splash
	move.w	#$12a,d0
	move.w	#$8b,d1
	bsr	br_image
.la:	tst.w	br_lamp_count		; the lamp : flickering for 2-17 steps, now and then
	beq.s	.l0
	eor.w	#1,br_lamp
	subq.w	#1,br_lamp_count
	bne.s	.ld
	moveq	#$64,d0
	moveq	#0,d1
	bsr	F_ae23
	cmp.w	#$5a,d0
	bcc.s	.ld
	move.w	#1,br_lamp
	bra.s	.ld
.l0:	moveq	#$46,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	bne.s	.ld
	moveq	#$f,d0
	moveq	#0,d1
	bsr	F_ae23
	addq.w	#2,d0
	move.w	d0,br_lamp_count
.ld:	moveq	#$1a,d3
	tst.w	br_lamp
	beq.s	.lp
	moveq	#$31,d3
.lp:	moveq	#$2d,d0
	moveq	#0,d1
	bsr	br_image
	bsr	barracks_status
	LEAVE

; the text of the zone under the mouse (0x7038 : [98FC], else " ") ; when it changes, the background of
; the status line (image 0x32) ; the text (0x36875) ; bar_cursor : the zone's value (cursor image)
barracks_status:
	ENTER
	move.w	$84ee(a5),d0
	move.w	$84f0(a5),d1
	lea	BR_ZONES(a5),a0
	bsr	zone_at_a0
	clr.w	bar_cursor
	moveq	#0,d7
	tst.w	d0
	bmi.s	.d
	move.w	d0,d2
	mulu	#10,d2
	move.w	BR_ZONES(a5,d2.l),bar_cursor
	move.w	BR_TEXTS(a5,d0.w*4),d7
.d:	tst.w	d7
	bne.s	.t
	move.w	BAR_DEFAULT(a5),d7
.t:	cmp.w	br_text,d7
	beq.s	.s
	move.w	d7,br_text
	move.w	#$13f,d0
	move.w	#$c7,d1
	moveq	#$32,d3
	bsr	br_image
.s:	move.w	d7,d1
	bsr	status_text
	LEAVE

; d0.w = x, d1.w = y : a click, Enter or Space (0x3693e : the first zone holding it) -> d0.w =
; BR_SLOT (a slot's zone, br_zone : 0x38943, savegame.i), BR_MISSION ("Mission Hangar", with a game :
; [300C]), BR_BACK ("Return to the Bar", likewise ; without a game, BR_FIRST : "Load a game first."),
; BR_MEDALS ("View your medals", with a game ; else BR_FIRST), BR_QUIT ("Exit to DOS" ; the original asks
; first), else -1
barracks_click:
	lea	BR_ZONES(a5),a0
	moveq	#0,d2
.l:	cmp.w	#-1,(a0)
	beq.s	.no
	cmp.w	2(a0),d0
	blt.s	.n
	cmp.w	6(a0),d0
	bgt.s	.n
	cmp.w	4(a0),d1
	blt.s	.n
	cmp.w	8(a0),d1
	bgt.s	.n
	moveq	#BR_SLOT,d0
	move.w	d2,br_zone
	cmp.w	#16,d2
	blt.s	.r
	moveq	#BR_QUIT,d0
	cmp.w	#BR_DOS,d2
	beq.s	.r
	cmp.w	#BR_HANGAR,d2
	beq.s	.g
	cmp.w	#BR_BAR,d2
	beq.s	.g
	cmp.w	#BR_MEDALS_Z,d2
	bne.s	.no
	moveq	#BR_FIRST,d0
	tst.w	$300c(a5)
	beq.s	.r
	moveq	#BR_MEDALS,d0
	rts
.g:	moveq	#BR_FIRST,d0
	tst.w	$300c(a5)
	beq.s	.r
	moveq	#BR_MISSION,d0
	cmp.w	#BR_HANGAR,d2
	beq.s	.r
	moveq	#BR_BACK,d0
	cmp.w	#BR_BAR,d2
	beq.s	.r
	bra.s	.no
.n:	lea	10(a0),a0
	addq.w	#1,d2
	bra.s	.l
.no:	moveq	#-1,d0
.r:	rts

	section	bss
br_count:	ds.w	8		; each slot's light : counter, period, last t / 4
br_period:	ds.w	8
br_last:	ds.l	8
br_used:	ds.b	8		; slot used (a saved game)
br_drop_y:	ds.w	1		; the drop : y (-99 : none), speed, countdown
br_drop_v:	ds.w	1
br_wait:	ds.w	1
br_splash:	ds.w	1		; image of the splash (0x31 : none)
br_lamp_count:	ds.w	1
br_lamp:	ds.w	1
br_tick:	ds.w	1		; t's word at the last drop step
br_text:	ds.w	1		; the status line's text
br_zone:	ds.w	1		; the slot's zone clicked (BR_SLOT)
br_medal_t:	ds.l	1		; [84B4] when the medals were seen last
	section	text
