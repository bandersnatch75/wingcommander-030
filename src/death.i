; death.i - death of the player (0x3b300, after the flight loop : AE = 4 ; model : mission.F_3b300)
; AC = 1, cockpit released (0x3f459), music ; view 9 (full screen 320 x 200, camera at the player's
; place, looking back) : 7 steps with the broken cockpit (the cockpit's file, block 3) and the pilot
; protecting himself (PILOTANM.VGA, block 0, images 0 to 7 at (160, 199)), the 8th on the background
; (2E17) ; view 4 (chase) : 60 steps, the player explodes at the 3rd ; fade of the screen to colour 2E16
; (0xee9b : hook_fade, steps by fade_start / fade_step), screen filled. Images shown by hook_image
; (autopilot.i). Esc shortens it (the original : flag 0268:0023, set by its int 8 while Esc is held,
; tested after each image : end of the steps, view 4 skipped if already set) : cine_esc. With DISPLAY.

	section	text

; images of the types 13 released (0x30771).
F_30771:
	moveq	#0,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#13,O_TYPE(a5,d1.w)
	bne.s	.n
	move.w	#-1,O_BFE0(a5,d1.w)
	add.w	d1,d1
	clr.l	O_C754(a5,d1.w)
.n:	addq.w	#1,d0
	cmp.w	#10,d0
	blt.s	.s
	rts

; images of the escorts released : the view's buffer released, then the render (0x30cea).
F_30cea:
	move.l	d4,-(sp)
	move.l	#$5363,d0
	bsr	call_display
	bsr	F_30771
	moveq	#0,d4
.s:	move.w	d4,d0
	mulu	#$d,d0
	cmp.b	#-1,$c13a(a5,d0.l)
	beq.s	.n
	move.w	d4,d0
	bsr	f_30afb
.n:	addq.w	#1,d4
	cmp.w	#3,d4
	blt.s	.s
	move.l	#$5386,d0
	bsr	call_display
	move.l	(sp)+,d4
	rts

; images of the escorts loaded again (0x30d29).
F_30d29:
	move.l	d4,-(sp)
	move.l	#$5363,d0
	bsr	call_display
	bsr	F_30771
	moveq	#0,d4
.s:	move.w	d4,d0
	mulu	#$d,d0
	move.b	$c13a(a5,d0.l),d0
	ext.w	d0
	cmp.w	#-1,d0
	beq.s	.n
	move.w	d4,d1
	bsr	f_307f9
.n:	addq.w	#1,d4
	cmp.w	#3,d4
	blt.s	.s
	move.l	(sp)+,d4
	rts

; a0 = list (6 bytes per entry, pointer first ; end 0) : non-null pointers released (0x3e946).
F_3e946:
.l:	moveq	#0,d0
	move.w	(a0),d0
	beq.s	.f
	tst.l	(a5,d0.l)
	beq.s	.n
	clr.l	(a5,d0.l)
.n:	addq.l	#6,a0
	bra.s	.l
.f:	rts

; cockpit released (0x3f459) : the view's buffer, table of the views, images of the lists 2DD0 / 2DB2,
; of the cockpit (75B, 769, 75F, 926), of the radio (0x25f61, 0x31063) ; near heap, font : no effect here.
F_3f459:
	tst.w	$2e10(a5)
	beq	.f
	clr.w	$2e10(a5)
	move.l	#$5363,d0
	bsr	call_display
	clr.w	$9eb2(a5)
	move.b	$bff4(a5),d0
	bsr	cockpit_file
	move.b	d0,$9d64(a5)
	lea	$2dd0(a5),a0
	bsr	F_3e946
	lea	$2db2(a5),a0
	bsr	F_3e946
	tst.l	$A88C(a5)		; (the hands' buffers freed)
	beq.s	.hb
	clr.w	$A96E(a5)
	clr.w	$9F14(a5)
.hb:	clr.l	$75b(a5)
	clr.l	$769(a5)
	clr.l	$75f(a5)
	clr.l	$926(a5)
	move.w	$b08(a5),d0		; (0x25f61 : the radio's face and its images)
	lsl.w	#2,d0
	add.w	#$8e90,d0
	and.l	#$ffff,d0
	clr.l	(a5,d0.l)
	clr.l	$808(a5)
	clr.l	$810(a5)
	clr.l	$80c(a5)
	moveq	#-1,d0
	move.w	d0,$b06(a5)
	move.w	d0,$b04(a5)
	move.w	d0,$b08(a5)
	lea	$8ed6(a5),a0		; (0x31063 : texts and faces of the radio, 14 speakers)
	move.w	#14*11-1,d0
.r:	clr.l	(a0)+
	dbra	d0,.r
	lea	$8e90(a5),a0
	moveq	#14-1,d0
.v:	clr.l	(a0)+
	dbra	d0,.v
.f:	rts

; image d2.l / d3.w at (d0.w, d1.w) in the view (A812).
m_image_view:
	move.w	#$a812,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; buffer d0.w filled with colour (byte) d1.
m_fill:
	move.w	d0,p_desc
	clr.w	p_dclip
	and.w	#$ff,d1
	move.w	d1,p_col
	bra	tm_fill

; image of the cinematic shown (hook_image).
m_image_cine:
	move.l	hook_image,d0
	beq.s	.f
	move.l	d0,a0
	jmp	(a0)
.f:	rts

; Esc held (the original's flag 0268:0023 : hook_esc, VOL.PRG) -> Z = 0 if Esc. Keeps the registers.
cine_esc:
	movem.l	d0-d1/a0-a1,-(sp)
	move.l	hook_esc,d0
	beq.s	.f
	move.l	d0,a0
	jsr	(a0)
.f:	tst.w	d0
	movem.l	(sp)+,d0-d1/a0-a1
	rts

; Death of the player (0x3b300).
F_3b300:
	ENTER
	move.w	#1,$ac(a5)
	sf	disp_skip		; (images of the cinematic all drawn)
	bsr	F_30cea
	bsr	F_3f459
	move.l	#$7f11,d0		; (music, sounds : no effect here)
	bsr	call_display
	SND	$7f11			; the music of the death
	SND	$7eeb,#$20,#2,#1
	handle	#2,#0,d6		; explosion
	move.b	$9d64(a5),d1
	ext.w	d1
	handle	d1,#3,d7		; broken cockpit
	SFX	#$536,#0,#$7f,#$40,#$1e,#$a
	moveq	#9,d0
	moveq	#0,d1
	bsr	F_2a1bd
	move.w	#1,$b0(a5)
	moveq	#0,d4
.l1:	cmp.w	#7,d4
	bne.s	.i
	move.w	#$a812,d0
	move.b	$2e17(a5),d1
	bsr	m_fill
	bra.s	.e
.i:	bsr	F_6d7d
	moveq	#0,d0
	moveq	#0,d1
	move.l	d7,d2
	moveq	#0,d3
	bsr	m_image_view
.e:	move.w	#$a0,d0
	move.w	#$c7,d1
	move.l	d6,d2
	move.w	d4,d3
	bsr	m_image_view
	move.l	#$53bb,d0
	bsr	call_display
	bsr	m_image_cine
	bsr	cine_esc		; (Esc : end of the steps)
	bne.s	.x1
	addq.w	#1,d4
	cmp.w	#8,d4
	blt.s	.l1
.x1:	move.l	#$5363,d0
	bsr	call_display
	bsr	cine_esc		; (Esc already : no view 4)
	bne.s	.x2
	bsr	F_30d29
	moveq	#4,d0
	moveq	#0,d1
	bsr	F_2a1bd
	move.w	#1,$b0(a5)
	moveq	#0,d4
.l2:	bsr	F_6d7d
	tst.w	d0
	beq.s	.n
	move.l	#$53bb,d0
	bsr	call_display
.n:	cmp.w	#2,d4
	bne.s	.m
	moveq	#0,d0
	bsr	F_2e449
.m:	bsr	m_image_cine
	bsr	cine_esc
	bne.s	.x2
	addq.w	#1,d4
	cmp.w	#$3c,d4
	blt.s	.l2
.x2:	bsr	F_30cea
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.l	hook_fade,d1	; (0xee9b : fade to colour 2E16 ; display only ; palette
	beq.s	.fd			;  restored at the end : 0xcc00)
	move.l	d1,a0
	moveq	#0,d0
	move.b	$2e16(a5),d0
	jsr	(a0)
.fd:	move.w	#C_SCREEN,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	tst.l	hook_fade		; palette restored (0xcc00)
	beq.s	.r
	bsr	fade_restore
.r:	moveq	#0,d0			; (logic : -1 would be a branch not done)
	LEAVE

FD_DIR	equ	768*2			; (arrays of fd_cur)
FD_D	equ	768*4
FD_ERR	equ	768*6

; Fade 0xee9b (model : mission.fade). d0.b = target colour : colours present on the screen
; (0xefd6, in increasing order), DAC components led together towards those of the target (0xf039 :
; Bresenham, gaps |d|, greatest M, errors M / 2) ; M steps to do. Modifies d0-d7/a0-a4.
fade_start:
	move.l	d0,d6			; (target)
	lea	disp_dac,a0		; (palette kept : fade_restore)
	lea	fd_saved,a1
	move.w	#768/4-1,d1
.s:	move.l	(a0)+,(a1)+
	dbra	d1,.s
	lea	fd_marks,a0
	moveq	#256/4-1,d1
.z:	clr.l	(a0)+
	dbra	d1,.z
	lea	fd_marks,a0
	move.l	disp_screen,a1
	move.w	#64000/2-1,d1
	moveq	#0,d0
.m:	move.b	(a1)+,d0
	st	(a0,d0.w)
	move.b	(a1)+,d0
	st	(a0,d0.w)
	dbra	d1,.m
	lea	disp_dac,a2
	and.w	#$ff,d6
	move.w	d6,d0
	mulu	#3,d0
	lea	(a2,d0.w),a3		; (components of the target)
	lea	fd_idx,a1
	lea	fd_cur,a4
	moveq	#0,d5			; M
	moveq	#0,d0			; colour
	moveq	#0,d7			; components
.c:	tst.b	(a0,d0.w)
	beq.s	.nc
	move.b	d0,(a1)+
	move.w	d0,d1
	mulu	#3,d1
	moveq	#0,d2
.k:	moveq	#0,d3
	move.b	(a2,d1.w),d3		; d = component - target
	moveq	#0,d4
	move.b	(a3,d2.w),d4
	move.w	d3,(a4)+		; (fd_cur)
	sub.w	d4,d3
	move.w	#-1,FD_DIR-2(a4)
	tst.w	d3
	bge.s	.p
	neg.w	d3
	move.w	#1,FD_DIR-2(a4)
.p:	move.w	d3,FD_D-2(a4)
	cmp.w	d5,d3
	ble.s	.q
	move.w	d3,d5
.q:	addq.w	#1,d1
	addq.w	#1,d7
	addq.w	#1,d2
	cmp.w	#3,d2
	blt.s	.k
.nc:	addq.w	#1,d0
	cmp.w	#256,d0
	blt.s	.c
	move.w	d7,fd_n
	move.w	d5,fd_max
	move.w	d5,fd_cpt
	lsr.w	#1,d5			; (errors : M / 2)
	lea	fd_cur+FD_ERR,a0
	bra.s	.e2
.e:	move.w	d5,(a0)+
.e2:	dbra	d7,.e
	rts

; Fade in 0xf1e8 (the introduction) : d0.b = the colour of the start (the screen's corner) : the colours
; present on the screen set to it, then led to their values (disp_dac) by fade_step (0xf039).
; Modifies d0-d7/a0-a4.
fade_in_start:
	move.l	d0,d6
	lea	fd_marks,a0
	moveq	#256/4-1,d1
.z:	clr.l	(a0)+
	dbra	d1,.z
	lea	fd_marks,a0
	move.l	disp_screen,a1
	move.w	#64000/2-1,d1
	moveq	#0,d0
.m:	move.b	(a1)+,d0
	st	(a0,d0.w)
	move.b	(a1)+,d0
	st	(a0,d0.w)
	dbra	d1,.m
	lea	disp_dac,a2
	and.w	#$ff,d6
	move.w	d6,d0
	mulu	#3,d0
	lea	fd_start,a3		; (the start's components, kept : the colour is among those changed)
	move.b	(a2,d0.w),(a3)
	move.b	1(a2,d0.w),1(a3)
	move.b	2(a2,d0.w),2(a3)
	lea	fd_idx,a1
	lea	fd_cur,a4
	moveq	#0,d5			; M
	moveq	#0,d0			; colour
	moveq	#0,d7			; components
.c:	tst.b	(a0,d0.w)
	beq.s	.nc
	move.b	d0,(a1)+
	move.w	d0,d1
	mulu	#3,d1
	moveq	#0,d2
.k:	moveq	#0,d4
	move.b	(a3,d2.w),d4		; start
	moveq	#0,d3
	move.b	(a2,d1.w),d3		; target
	move.w	d4,(a4)+		; (fd_cur : the start)
	move.b	d4,(a2,d1.w)		; (disp_dac : the start)
	sub.w	d4,d3
	move.w	#1,FD_DIR-2(a4)
	tst.w	d3
	bge.s	.p
	neg.w	d3
	move.w	#-1,FD_DIR-2(a4)
.p:	move.w	d3,FD_D-2(a4)
	cmp.w	d5,d3
	ble.s	.q
	move.w	d3,d5
.q:	addq.w	#1,d1
	addq.w	#1,d7
	addq.w	#1,d2
	cmp.w	#3,d2
	blt.s	.k
.nc:	addq.w	#1,d0
	cmp.w	#256,d0
	blt.s	.c
	move.w	d7,fd_n
	move.w	d5,fd_max
	move.w	d5,fd_cpt
	lsr.w	#1,d5
	lea	fd_cur+FD_ERR,a0
	bra.s	.e2
.e:	move.w	d5,(a0)+
.e2:	dbra	d7,.e
	move.w	#1,disp_dac_change
	rts

; A step of the fade -> d0 = 0 (Z) when it is over ; else components advanced, disp_dac written
; (colours present), disp_dac_change. Modifies d0-d4/a0-a4.
fade_step:
	tst.w	fd_cpt
	bne.s	.s
	moveq	#0,d0
	rts
.s:	subq.w	#1,fd_cpt
	lea	fd_cur,a0
	lea	FD_D(a0),a1
	lea	FD_DIR(a0),a2
	lea	FD_ERR(a0),a3
	move.w	fd_max,d2
	move.w	fd_n,d1
	bra.s	.c2
.c:	move.w	(a1)+,d0
	add.w	(a3),d0
	cmp.w	d2,d0
	ble.s	.n
	sub.w	d2,d0
	move.w	(a2),d3
	add.w	d3,(a0)
.n:	move.w	d0,(a3)+
	addq.l	#2,a0
	addq.l	#2,a2
.c2:	dbra	d1,.c
	lea	fd_idx,a0		; components -> disp_dac
	lea	fd_cur,a1
	lea	disp_dac,a2
	move.w	fd_n,d1
	bra.s	.w2
.w:	moveq	#0,d0
	move.b	(a0)+,d0
	mulu	#3,d0
	lea	(a2,d0.w),a3
	move.b	1(a1),(a3)+
	move.b	3(a1),(a3)+
	move.b	5(a1),(a3)+
	addq.l	#6,a1
	subq.w	#3,d1
.w2:	tst.w	d1
	bgt.s	.w
	move.w	#1,disp_dac_change
	moveq	#1,d0
	rts

; Palette from before the fade restored (0xcc00 : palette restored from its shadow 7AA2).
fade_restore:
	lea	fd_saved,a0
	lea	disp_dac,a1
	move.w	#768/4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	move.w	#1,disp_dac_change
	rts

	section	bss
fd_saved:	ds.b	768
fd_start:	ds.b	4
hook_esc:	ds.l	1		; Esc held (VOL.PRG : flight_game.s) -> d0.w <> 0 ; 0 : never
hook_fade:	ds.l	1		; fade of the screen (VOL.PRG : flight_game.s) : d0 = target colour
fd_n:		ds.w	1		; components (3 per colour present)
fd_max:		ds.w	1		; M
fd_cpt:		ds.w	1		; steps left
fd_cur:		ds.w	768*4		; current components, then (FD_DIR) +1 / -1, (FD_D) |d|,
					;  (FD_ERR) errors
fd_idx:		ds.b	256		; colours present
fd_marks:	ds.b	256
	section	text
