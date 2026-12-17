; bar.i - the bar (0x36a71 ; model : tools-py/wc/bar.py ; the conversations and the pilot scores come
; later) : background (RECROOM.VGA block 0), Shotglass (block 0xB) and the two pilots of the mission
; (blocks pilot + 3 ; who : mission.bin, 9th part, CAMP.000 block 2) animated by scripts of bytes,
; stars behind the window (funeral.i), status line (the text of the zone under the mouse). Each
; routine is one step of the model (aff68 BAR=1 compares them) ; the interactive loop is in flight_game.s
; (bar_play). The scene is the screen itself (the original : a buffer off the screen, copied by
; pieces : same pixels). To include after funeral.i, trainsim.i (ts_copy_desc, ts_rect).

BAR_SCENE	equ	$9ED6
BAR_WINDOW	equ	$9D46		; the stars behind the window : the scene cut to (54, 35)-(146, 72)
BAR_ZONES	equ	$1B52		; 6 entries of 10 bytes : value, x0, y0, x1, y1 ; end -1
BAR_PLACES	equ	$1B42		; (x, y) of Shotglass and the two pilots
BAR_SCRIPTS	equ	$1B28		; script of each pilot, then Shotglass's 9-12
BAR_STATUS_CTX	equ	$9900		; status line : its text context, on the screen (desc 98B8)
BAR_STATUS_DESC	equ	$98B8
BAR_TEXTS	equ	$1B9E		; text of each zone (far pointers : the near words used)
BAR_DEFAULT	equ	$17BA		; " "
BAR_CLIP_A	equ	$FD40		; (the original : descriptors on its stack)
BAR_CLIP_B	equ	$FD50
BAR_KILLBOARD	equ	3
BAR_DOOR	equ	4
BAR_TRAINSIM	equ	5
HANDLE_BAR	equ	$01050001	; RECROOM.VGA (file 5), block 0 ; + block
BAR_DOOMSDAY	equ	$B		; SM2's new pilots : $B Doomsday, $C Jazz (SM2.EXE 0x3692c, 0x36a27)
BAR_ORDER	equ	$1BBC		; the killboard's order : 9 pilots (8 : the player)

	section	text

; zone d0.w = rectangle of image d1.w of block d2.l at its place (0xd306). Modifies d0-d3/a0.
bar_set_zone:
	movem.l	d4-d7,-(sp)
	move.w	d0,d6
	move.l	d2,p_img
	move.w	d1,p_idx
	bsr	image_extents		; (d2 right, d3 left, d4 top, d5 bottom)
	move.w	d6,d0
	lsl.w	#2,d0
	move.w	BAR_PLACES(a5,d0.w),d1	; x
	move.w	BAR_PLACES+2(a5,d0.w),d7	; y
	mulu	#10,d6
	lea	BAR_ZONES+2(a5,d6.l),a0
	move.w	d1,d0
	sub.w	d3,d0
	move.w	d0,(a0)+		; x - left
	move.w	d7,d0
	sub.w	d4,d0
	move.w	d0,(a0)+		; y - top
	add.w	d2,d1
	move.w	d1,(a0)+		; x + right
	add.w	d5,d7
	move.w	d7,(a0)			; y + bottom
	movem.l	(sp)+,d4-d7
	rts

; d0-d3 (x0, y0, x1, y1) united with bar_u (0xd3cc) -> bar_u
bar_union:
	tst.w	bar_has_u
	bne.s	.u
	movem.w	d0-d3,bar_u
	st	bar_has_u
	rts
.u:	cmp.w	bar_u,d0
	bge.s	.a
	move.w	d0,bar_u
.a:	cmp.w	bar_u+2,d1
	bge.s	.b
	move.w	d1,bar_u+2
.b:	cmp.w	bar_u+4,d2
	ble.s	.c
	move.w	d2,bar_u+4
.c:	cmp.w	bar_u+6,d3
	ble.s	.d
	move.w	d3,bar_u+6
.d:	rts

; descriptor d0.w = the scene cut to d1-d4 (x0, y0, x1, y1)
bar_clip:
	movem.l	d1-d4,-(sp)
	move.w	d0,-(sp)
	move.w	#BAR_SCENE,d1
	bsr	ts_copy_desc
	move.w	(sp)+,d0
	movem.l	(sp)+,d1-d4
	bra	ts_rect

; image d3.w of block d2.l at (d0.w, d1.w) into descriptor d4.w
bar_image:
	move.w	d4,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; 0x36a71 until its loop : Shotglass's first idle gesture drawn (0xae23(3) + 9 : used by nothing) ;
; zones 0-2 off the screen, Shotglass and his zone ; each pilot present and alive (C260) : his images,
; zone, "Talk to <callsign>.", else no text ; seats ; scene = the whole screen ; stars behind the
; window ; scripts ; status line (context 9900, font 0, 2E17 / FF) ; background ; mouse at (160,
; 100) ; rectangles redrawn each step (pilots ; Shotglass with the window).
bar_start:
	ENTER
	SND	$7eeb,#$1e,#2,#1	; the bar's music
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	lea	$1b54(a5),a0		; zones 0-2 off the screen
	moveq	#3-1,d1
.z:	move.l	#$01900190,(a0)
	move.l	#$01910191,4(a0)
	lea	10(a0),a0
	dbra	d1,.z
	clr.l	bar_img_b
	clr.l	bar_img_b+4
	clr.l	bar_img_b+8
	handle	#5,#$b,d2
	move.l	d2,bar_img_b
	moveq	#0,d0
	moveq	#0,d1
	bsr	bar_set_zone
	move.b	$c256(a5),d0		; the two pilots (CAMP.000 block 2)
	ext.w	d0
	subq.w	#1,d0
	lsl.w	#3,d0
	move.b	$c255(a5),d1
	ext.w	d1
	add.w	d1,d1
	add.w	d1,d0
	move.l	ms_base,a0
	add.l	32(a0),a0
	move.b	(a0,d0.w),d1
	ext.w	d1
	move.w	d1,bar_pilot
	move.b	1(a0,d0.w),d1
	ext.w	d1
	move.w	d1,bar_pilot+2
	moveq	#1,d4			; k
.p:	move.w	d4,d0
	add.w	d0,d0
	move.w	bar_pilot-2(pc,d0.w),d5	; p
	bmi	.pn
	moveq	#0,d6
	move.w	$1b98(a5,d0.w),d6	; text buffer
	move.w	d5,d0
	moveq	#0,d2
	move.w	d5,d2
	add.l	#HANDLE_BAR+3,d2
	cmp.w	#BAR_DOOMSDAY,d5	; (SM2 : their own file ; alive : the flags of 5 and 2, whose places they take)
	blt.s	.pw
	add.l	#HANDLE_FACE-HANDLE_BAR,d2
	moveq	#5,d0
	cmp.w	#BAR_DOOMSDAY,d5
	beq.s	.pw
	moveq	#2,d0
.pw:	add.w	d0,d0
	tst.w	$c260(a5,d0.w)
	bne.s	.dead
	move.w	d4,d0
	lsl.w	#2,d0
	lea	bar_img_b,a0
	move.l	d2,(a0,d0.w)
	move.w	d4,d0
	moveq	#0,d1
	bsr	bar_set_zone
	lea	(a5,d6.l),a1		; "Talk to <callsign>."
	lea	.talk(pc),a0
.t1:	move.b	(a0)+,(a1)+
	bne.s	.t1
	subq.l	#1,a1
	lea	bar_n_doomsday(pc),a0	; (SM2's two : no record in WC.EXE)
	cmp.w	#BAR_DOOMSDAY,d5
	beq.s	.t2
	lea	bar_n_jazz(pc),a0
	bgt.s	.t2
	move.w	d5,d0
	add.w	d0,d0
	moveq	#0,d1
	move.w	$98ca(a5,d0.w),d1
	add.w	#$e,d1
	lea	(a5,d1.l),a0
.t2:	move.b	(a0)+,(a1)+
	bne.s	.t2
	move.b	#'.',-1(a1)
	clr.b	(a1)
	bra.s	.pn
.dead:	clr.b	(a5,d6.l)
.pn:	addq.w	#1,d4
	cmp.w	#3,d4
	blt	.p
	clr.w	bar_seats		; seats : pilot 2 -> 1, pilot 1 -> 2, both -> 3
	tst.l	bar_img_b+8
	beq.s	.s1
	move.w	#1,bar_seats
.s1:	tst.l	bar_img_b+4
	beq.s	.s2
	move.w	#2,bar_seats
	tst.l	bar_img_b+8
	beq.s	.s2
	move.w	#3,bar_seats
.s2:	move.w	#BAR_SCENE,d0		; scene = the whole screen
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
	move.w	#BAR_WINDOW,d0
	moveq	#$36,d1
	moveq	#$23,d2
	move.w	#$92,d3
	moveq	#$48,d4
	bsr	bar_clip
	move.w	#BAR_WINDOW,d0
	moveq	#-1,d1
	moveq	#6,d2
	bsr	fu_stars_init
	move.l	#$1a97,bar_script	; scripts
	move.w	bar_pilot,d0
	bsr	bar_script_of
	move.l	d0,bar_script+4
	move.w	bar_pilot+2,d0
	bsr	bar_script_of
	move.l	d0,bar_script+8
	lea	BAR_TEXTS(a5),a0	; texts of zones 0-2
	move.w	$1b98(a5),(a0)
	move.w	$1b9a(a5),4(a0)
	move.w	$1b9c(a5),8(a0)
	move.w	#BAR_ZONES,$98f8(a5)
	move.w	#BAR_TEXTS,$98fa(a5)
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
	move.l	#HANDLE_BAR,bar_background
	move.w	#$a0,$84a4(a5)
	move.w	#$64,$84a6(a5)
	move.w	#$a0,$84ee(a5)
	move.w	#$64,$84f0(a5)
	clr.w	bar_has_u		; pilots' rectangle (pilot 2, then 1)
	moveq	#2,d4
.r:	move.w	d4,d0
	lsl.w	#2,d0
	lea	bar_img_b,a0
	tst.l	(a0,d0.w)
	beq.s	.r2
	move.l	bar_script(pc,d4.w*4),d1
	move.b	(a5,d1.l),d1
	and.w	#$ff,d1
	move.w	d4,d0
	bsr	bar_rect_b
	bsr	bar_union
.r2:	subq.w	#1,d4
	bne.s	.r
	move.w	bar_has_u,bar_has_p
	move.l	bar_u,bar_pilots
	move.l	bar_u+4,bar_pilots+4
	move.l	bar_script,d1		; Shotglass's rectangle, united with the window
	move.b	(a5,d1.l),d1
	and.w	#$ff,d1
	moveq	#0,d0
	bsr	bar_rect_b
	movem.w	d0-d3,bar_u
	st	bar_has_u
	moveq	#$36,d0
	moveq	#$23,d1
	move.w	#$92,d2
	moveq	#$48,d3
	bsr	bar_union
	move.l	bar_u,bar_shotglass
	move.l	bar_u+4,bar_shotglass+4
	st	bar_first
	LEAVE
.talk:	dc.b	"Talk to ",0
	even
bar_pilot:	dc.w	-1,-1		; (in text : pc-relative ; written here)
bar_script:	dc.l	0,0,0		; (from a5)

; d0.w = p (-1 : none, its script not read) -> d0.l = its script from a5 : the original's, or for SM2's two (in SM2.EXE
; only, which the player does not have to copy) this port's own : images 0-5 of their blocks, $ff : end
bar_script_of:
	cmp.w	#BAR_DOOMSDAY,d0
	blt.s	bar_script_wc
	move.l	a0,-(sp)
	lea	bar_s_doomsday(pc),a0
	beq.s	.o
	lea	bar_s_jazz(pc),a0
.o:	move.l	a0,d0
	sub.l	a5,d0
	move.l	(sp)+,a0
	rts
; d0.w = entry of the original's table (BAR_SCRIPTS) -> d0.l = its script from a5
bar_script_wc:
	add.w	d0,d0
	move.w	BAR_SCRIPTS(a5,d0.w),d0
	and.l	#$ffff,d0
	rts
bar_s_doomsday:				; (still, a word with the hand, the hand to the chin, the head down)
	dc.b	0,0,0,0,0,0,1,1,0,1,1,1,0,0,0,0,0,2,2,2,2,2,2,3,3,3,4,4,5,5,5,5,4,4,3,3,2,2,0,0,$ff
bar_s_jazz:				; (still, a few words, a tune on the keyboard)
	dc.b	0,0,0,0,0,1,0,1,1,0,0,0,0,2,3,2,3,3,2,4,5,4,5,5,4,2,3,2,4,5,4,0,0,0,$ff
bar_n_doomsday:	dc.b	"DOOMSDAY",0
bar_n_jazz:	dc.b	"JAZZ",0
	even

; d0.w = k, d1.w = image -> d0-d3.w = its rectangle (x0, y0, x1, y1) at the place of k (0xd306)
bar_rect_b:
	movem.l	d4-d5/a0,-(sp)
	move.w	d0,-(sp)
	lsl.w	#2,d0
	lea	bar_img_b,a0
	move.l	(a0,d0.w),p_img
	move.w	d1,p_idx
	bsr	image_extents
	move.w	(sp)+,d0
	lsl.w	#2,d0
	move.w	BAR_PLACES(a5,d0.w),d1	; x
	move.w	BAR_PLACES+2(a5,d0.w),d0	; y
	move.w	d0,-(sp)
	sub.w	d4,(sp)			; y0
	add.w	d5,d0			; y1
	move.w	d0,-(sp)
	move.w	d1,d0
	sub.w	d3,d0			; x0
	add.w	d1,d2			; x1
	move.w	(sp)+,d3		; y1
	move.w	(sp)+,d1		; y0
	movem.l	(sp)+,d4-d5/a0
	rts

; a step of the animation (every 9 ticks of 60 Hz) : first, the background and the seats ; the pilots'
; part redrawn ; each character : its script's next image (Shotglass : stars, background over the
; window and him, his image ; a pilot : image 0, then his image) ; ended : Shotglass a gesture drawn,
; a pilot his own again ; then the status line.
bar_step:
	ENTER
	tst.b	bar_first
	beq.s	.f
	moveq	#0,d0
	moveq	#0,d1
	move.l	bar_background,d2
	moveq	#0,d3
	move.w	#BAR_SCENE,d4
	bsr	bar_image
	move.w	bar_seats,d3
	beq.s	.f
	move.w	#$9e,d0
	move.w	#$80,d1
	move.l	bar_background,d2
	move.w	#BAR_SCENE,d4
	bsr	bar_image
.f:	tst.w	bar_has_p
	beq.s	.c
	bsr	.pclip
	moveq	#0,d0
	moveq	#0,d1
	move.l	bar_background,d2
	moveq	#0,d3
	move.w	#BAR_CLIP_A,d4
	bsr	bar_image
.c:	moveq	#0,d7			; k
.k:	move.w	d7,d0
	lsl.w	#2,d0
	lea	bar_img_b,a0
	tst.l	(a0,d0.w)
	beq	.n
	lea	bar_script(pc),a2
	lea	(a2,d7.w*4),a2		; (script pointer)
	move.l	(a2),d1
	cmp.b	#$ff,(a5,d1.l)
	bne.s	.go
	tst.w	d7
	bne.s	.own
	moveq	#3,d0			; Shotglass : a gesture drawn
	moveq	#0,d1
	bsr	F_ae23
	add.w	#9,d0
	move.w	d0,d5
	cmp.w	#$b,d5
	bne.s	.g
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	beq.s	.g
	subq.w	#1,d5
	bra.s	.g
.own:	move.w	d7,d0
	add.w	d0,d0
	lea	bar_pilot-2(pc),a0
	move.w	(a0,d0.w),d5
.g:	move.w	d5,d0
	tst.w	d7
	bne.s	.gp
	bsr	bar_script_wc		; (Shotglass : 9-11 of the table)
	bra.s	.gs
.gp:	bsr	bar_script_of
.gs:	move.l	d0,(a2)
.go:	move.l	(a2),d1
	moveq	#0,d6
	move.b	(a5,d1.l),d6		; image
	addq.l	#1,(a2)
	move.w	d7,d0
	lsl.w	#2,d0
	move.w	BAR_PLACES(a5,d0.w),bar_x
	move.w	BAR_PLACES+2(a5,d0.w),bar_y
	lea	bar_img_b,a0
	move.l	(a0,d0.w),bar_cur
	tst.w	d7
	beq.s	.sh
	bsr	.pclip			; a pilot : image 0, then his image
	move.w	bar_x,d0
	move.w	bar_y,d1
	move.l	bar_cur,d2
	moveq	#0,d3
	move.w	#BAR_CLIP_A,d4
	bsr	bar_image
	move.w	bar_x,d0
	move.w	bar_y,d1
	move.l	bar_cur,d2
	move.w	d6,d3
	move.w	#BAR_CLIP_A,d4
	bsr	bar_image
	bra.s	.n
.sh:	bsr	fu_stars		; Shotglass : stars, background over the window and him, image
	move.w	#BAR_CLIP_B,d0
	movem.w	bar_shotglass,d1-d4
	bsr	bar_clip
	moveq	#0,d0
	moveq	#0,d1
	move.l	bar_background,d2
	moveq	#0,d3
	move.w	#BAR_CLIP_B,d4
	bsr	bar_image
	move.w	bar_x,d0
	move.w	bar_y,d1
	move.l	bar_cur,d2
	move.w	d6,d3
	move.w	#BAR_CLIP_B,d4
	bsr	bar_image
.n:	addq.w	#1,d7
	cmp.w	#3,d7
	blt	.k
	sf	bar_first
	bsr	bar_status
	LEAVE
.pclip:	move.w	#BAR_CLIP_A,d0
	movem.w	bar_pilots,d1-d4
	bra	bar_clip

; d0.w = x, d1.w = y -> d0.w = the last zone holding the point (bounds included), or -1. Modifies
; d1-d3/a0. zone_at_a0 : in the table at a0 (10 bytes an entry : value, x0, y0, x1, y1 ; end -1).
bar_zone_at:
	lea	BAR_ZONES(a5),a0
zone_at_a0:
	moveq	#0,d2			; k
	moveq	#-1,d3			; found
.l:	cmp.w	#-1,(a0)
	beq.s	.f
	cmp.w	2(a0),d0
	blt.s	.n
	cmp.w	6(a0),d0
	bgt.s	.n
	cmp.w	4(a0),d1
	blt.s	.n
	cmp.w	8(a0),d1
	bgt.s	.n
	move.w	d2,d3
.n:	lea	10(a0),a0
	addq.w	#1,d2
	bra.s	.l
.f:	move.w	d3,d0
	rts

; 0x36875 : the background's strip of the status line, the text of the zone under the mouse (else
; " ") centred at y 0xBC (context 9900, "%X%Y%s%P") ; bar_cursor : the zone's value (cursor image)
bar_status:
	ENTER
	move.w	#BAR_CLIP_A,d0
	moveq	#0,d1
	move.w	#$bb,d2
	move.w	#$13f,d3
	move.w	#$c7,d4
	bsr	bar_clip
	moveq	#0,d0
	moveq	#0,d1
	move.l	bar_background,d2
	moveq	#0,d3
	move.w	#BAR_CLIP_A,d4
	bsr	bar_image
	move.w	$84ee(a5),d0
	move.w	$84f0(a5),d1
	bsr	bar_zone_at
	clr.w	bar_cursor
	moveq	#0,d1
	tst.w	d0
	bmi.s	.d
	move.w	d0,d2
	mulu	#10,d2
	move.w	BAR_ZONES(a5,d2.l),bar_cursor
	lsl.w	#2,d0
	move.w	BAR_TEXTS(a5,d0.w),d1
.d:	tst.w	d1
	bne.s	.t
	move.w	BAR_DEFAULT(a5),d1
.t:	bsr	status_text
	LEAVE

; d1.w = a text (DGROUP) : written on the status line, centred at y 0xBC (context 9900, "%X%Y%s%P")
status_text:
	ENTER
	and.l	#$ffff,d1
	lea	(a5,d1.l),a0		; text -> 9772 (0x40 bytes : the text, then zeros)
	lea	$9772(a5),a1
	moveq	#$40-1,d0
	st	d2
.c:	tst.b	d2
	beq.s	.z
	move.b	(a0)+,d2
	move.b	d2,(a1)+
	bra.s	.e
.z:	clr.b	(a1)+
.e:	dbra	d0,.c
	move.w	#BAR_STATUS_CTX,TX_CTX(a5)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$bc,(a1)+
	move.l	#$9772,(a1)+
	move.w	#$1c18,d0		; "%X%Y%s%P"
	bsr	ch_ds
	bsr	txt_buffer
	LEAVE

; d0.w = x, d1.w = y : a click, Enter or Space (0x3693e : the first zone holding it) -> d0.w = 4 the
; door, 5 the TrainSim, 3 the killboard, 0-2 a conversation (Shotglass, a pilot, if there), else -1
bar_click:
	lea	BAR_ZONES(a5),a0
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
	cmp.w	#BAR_KILLBOARD,d2
	bge.s	.r
	cmp.w	#3,d2			; (0-2 : the character there)
	bge.s	.no
	lea	bar_img_b,a0
	tst.l	(a0,d2.w*4)
	beq.s	.no
.r:	move.w	d2,d0
	rts
.n:	lea	10(a0),a0
	addq.w	#1,d2
	bra.s	.l
.no:	moveq	#-1,d0
	rts

; end : the stars' images (0x3ef82), screen filled with 2E16
bar_finish:
	SND	$7f11			; the music stopped
	bsr.s	bar_3ef82
	move.w	#C_SCREEN,d0
	move.b	$2e16(a5),d1
	bra	m_fill

; 0x3ef82 : the series' scenery (the stars' images 9F46, objects 2E08) released
bar_3ef82:
	movem.l	d4-d5,-(sp)
	clr.l	$9f46(a5)
	moveq	#0,d4
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	$2e08(a5,d0.w),d5
	cmp.w	#-1,d5
	beq.s	.d1
	move.w	#-1,$2e08(a5,d0.w)
	OLS	$c754,d5,#0,d0
	move.w	d5,d0
	bsr	F_286e6
.d1:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.d
	movem.l	(sp)+,d4-d5
	rts

; 0x375d5 if the double click's delay ([84C0] ticks of [84B4]) has passed since the last one (model :
; bar.killboard) : the order 1BBC sorted (key : kills x 1000 + 1 - sorties ; each pilot swapped with
; any later one of a greater key) ; 1BB8 = the long at [9558] ; RECROOM.VGA block 2 on the screen ; a
; text context (LOCALS : font 3, colours 2E17 / FF, paragraph 2) : title, headers, each pilot's rank
; and name in capitals, sorties and kills or "KIA" (a dead wingman : C260) ; font released, context
; back. -> d0.w = 1 shown (then a key, bar_killboard_end), 0 not.
bar_killboard:
	ENTER
	move.l	$84b4(a5),d0
	sub.l	bar_kb_time,d0
	cmp.l	$84c0(a5),d0
	bgt.s	.go
	moveq	#0,d0
	LEAVE
.go:	moveq	#0,d6			; i
.i:	move.w	d6,d7			; j
.j:	move.w	BAR_ORDER(a5,d7.w*2),d0
	bsr	.key
	move.l	d0,d4
	move.w	BAR_ORDER(a5,d6.w*2),d0
	bsr	.key
	cmp.l	d0,d4
	ble.s	.n
	move.w	BAR_ORDER(a5,d7.w*2),d0
	move.w	BAR_ORDER(a5,d6.w*2),BAR_ORDER(a5,d7.w*2)
	move.w	d0,BAR_ORDER(a5,d6.w*2)
.n:	addq.w	#1,d7
	cmp.w	#9,d7
	blt.s	.j
	addq.w	#1,d6
	cmp.w	#9,d6
	blt.s	.i
	moveq	#0,d0
	move.w	$9558(a5),d0
	move.l	(a5,d0.l),$1bb8(a5)
	move.w	TX_CTX(a5),d5		; (context kept)
	lea	LOCALS(a5),a0
	move.w	#$a83c,(a0)
	moveq	#3,d0
	move.b	$2e17(a5),d1
	moveq	#-1,d2
	bsr	F_74e5
	move.w	#$a8a6,LOCALS+$c(a5)
	moveq	#0,d0
	moveq	#0,d1
	move.l	#HANDLE_BAR+2,d2
	moveq	#0,d3
	move.w	#$a83c,d4
	bsr	bar_image
	move.b	#2,LOCALS+$10(a5)
	move.w	#LOCALS,TX_CTX(a5)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a,(a1)+
	move.w	#$1cb4,d0		; "CARRIER - TIGER'S CLAW", centred
	bsr	ch_ds
	bsr	txt_buffer
	move.w	#$1cd1,d0		; "PILOT"
	move.l	#$3c,d1
	bsr	.head
	move.w	#$1cdb,d0		; "SORTIES KILLS"
	move.l	#$b9,d1
	bsr	.head
	moveq	#$2e,d6			; y
	moveq	#0,d7			; k
.p:	move.w	BAR_ORDER(a5,d7.w*2),d4	; p
	move.w	d4,d0
	mulu	#$26,d0
	lea	$9912(a5,d0.l),a2	; its record
	lea	bar_kb_name,a1		; name in capitals
	move.l	a2,a0
.c:	move.b	(a0)+,d0
	cmp.b	#'a',d0
	blo.s	.c1
	cmp.b	#'z',d0
	bhi.s	.c1
	sub.b	#$20,d0
.c1:	move.b	d0,(a1)+
	bne.s	.c
	lea	txt_args,a1
	move.l	#$a,(a1)+
	move.l	d6,(a1)+
	move.w	$1e(a2),d0		; rank
	moveq	#0,d1
	move.w	$17be(a5,d0.w*2),d1
	move.l	d1,(a1)+
	move.l	#bar_kb_name,d0
	bset	#31,d0
	move.l	d0,(a1)+
	move.w	#$1ced,d0		; "%X%Y%s %s"
	bsr	ch_ds
	bsr	txt_printf
	lea	txt_args,a1
	move.l	#$e6,(a1)+
	move.l	d6,(a1)+
	cmp.w	#8,d4
	beq.s	.al
	tst.w	$c260(a5,d4.w*2)
	beq.s	.al
	move.l	#$1d0e,(a1)+		; "KIA"
	move.w	#$1d02,d0
	bra.s	.pr
.al:	moveq	#0,d0
	move.w	$20(a2),d0
	move.l	d0,(a1)+		; sorties
	move.l	#$118,(a1)+
	move.w	$22(a2),d0
	move.l	d0,(a1)+		; kills
	move.w	#$1cf7,d0		; "%X%Y%d%X%d"
.pr:	bsr	ch_ds
	bsr	txt_printf
	add.w	#$10,d6
	addq.w	#1,d7
	cmp.w	#9,d7
	blt	.p
	move.w	d5,TX_CTX(a5)		; (font 3 released, 0x7550 : nothing here)
	moveq	#1,d0
	LEAVE
.head:	lea	txt_args,a1		; d0.w = format, d1.l = x ; y 0x18
	move.l	d1,(a1)+
	move.l	#$18,(a1)+
	bsr	ch_ds
	bra	txt_printf
.key:	mulu	#$26,d0			; d0.w = p -> d0.l = kills x 1000 + 1 - sorties
	lea	$9912(a5,d0.l),a0
	move.w	$22(a0),d0
	ext.l	d0
	muls.l	#1000,d0
	addq.l	#1,d0
	move.w	$20(a0),d1
	ext.l	d1
	sub.l	d1,d0
	rts

; after the key : screen filled with 2E16, the time kept ; the next step redraws everything
bar_killboard_end:
	move.w	#C_SCREEN,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.l	$84b4(a5),bar_kb_time
	st	bar_first
	rts

; d0.w = k : before the conversation k (0x37301 ; model : bar.talk_start) : the stars' images and the
; background released ; scene : the screen from line 24, screen filled with 2E16 (0x542b) ;
; subtitles (0x54aa) ; RECROOM.VGA block 1 (backgrounds of the close-ups) in [988C] ; [9770] = 2 ;
; db_m = its replies (mission.bin, parts 9-11 : Shotglass, pilot 1, pilot 2), played by debrief_un.
bar_talk_start:
	ENTER
	move.w	d0,d4
	bsr	bar_3ef82
	bsr	db_542b
	bsr	F_54aa
	move.l	#HANDLE_BAR+1,$988c(a5)
	move.w	#2,$9770(a5)
	move.b	$c256(a5),d0
	ext.w	d0
	move.b	$c255(a5),d1
	ext.w	d1
	move.l	ms_base,a0
	move.l	36(a0,d4.w*4),d2
	bsr	br_mission
	move.l	a0,db_m
	beq.s	.nm
	moveq	#0,d0
	LEAVE
.nm:	DATAERR	210			; (no conversation for this mission : another campaign)

; after the replies (model : bar.talk_end) : 0x34b2e's end (subtitle, faces ; the close-ups' stars) ;
; the bar back : [988C] released, whole screen, the window and its stars (6, to the left),
; background, screen filled with 2E16 ; the next step redraws everything.
bar_talk_end:
	ENTER
	bsr	fu_eulogy_end
	cmp.w	#1,$165f(a5)
	bne.s	.s
	bsr	bar_3ef82
	clr.w	$165f(a5)
.s:	clr.l	$988c(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.w	#BAR_SCENE,d0
	move.w	#C_SCREEN,d1
	bsr	ts_copy_desc
	clr.w	BAR_SCENE+4(a5)
	clr.w	BAR_SCENE+6(a5)
	move.w	#$13f,BAR_SCENE+8(a5)
	move.w	#$c7,BAR_SCENE+$a(a5)
	move.w	#BAR_WINDOW,d0
	moveq	#$36,d1
	moveq	#$23,d2
	move.w	#$92,d3
	moveq	#$48,d4
	bsr	bar_clip
	moveq	#0,d0
	bsr	f_3eeda
	move.w	#BAR_WINDOW,d0
	moveq	#-1,d1
	moveq	#6,d2
	bsr	fu_stars_init
	move.l	#HANDLE_BAR,bar_background
	move.w	#C_SCREEN,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	st	bar_first
	LEAVE

	section	bss
bar_img_b:	ds.l	3		; images of Shotglass and the two pilots (0 : none)
bar_background:	ds.l	1
bar_seats:	ds.w	1
bar_cursor:	ds.w	1		; cursor image (the value of the zone under the mouse)
bar_u:		ds.w	4		; (union being made)
bar_has_u:	ds.w	1
bar_pilots:	ds.w	4		; pilots' rectangle (redrawn each step)
bar_has_p:	ds.w	1
bar_shotglass:	ds.w	4		; Shotglass's rectangle with the window
bar_x:		ds.w	1
bar_y:		ds.w	1
bar_cur:	ds.l	1
bar_first:	ds.b	1
	even
bar_kb_time:	ds.l	1		; [84B4] at the killboard's last end
bar_kb_name:	ds.b	32		; (a name in capitals)
	section	text
