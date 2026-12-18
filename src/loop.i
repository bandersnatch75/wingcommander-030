; loop.i - flight loop of Wing Commander in 68030, to the bit like the original (model :
; tools-py/wc/ia.py, same names F_xxxxx) : commands of the player (0x6347 : event queue, stick,
; firing, set point, afterburner), minimal rendering (0x6b06 : projection 0x28d7b, views of the ships,
; scenery following the camera 0x2a9a6 / 0x2a893, time of the TrainSim 0x6bfa / 0x6ca0) and loop
; turn (0x6ec3). To include after flight.i, ia.i, combat.i (same conventions).
; Outside the model, by hooks of the program : input module (hook_entry : d0 = kind, d1 / d2
; = arguments, a0 = event to fill (8 words : class, code, y gap, time (long),
; buttons, x, y) -> d0), drawing and cockpit (hook_display), sounds (hook_sound). Engine
; flames (0x2f8ea, 0x2fab7) : display calls, to do with the real rendering (the space
; dust, 0x2a9a6, drawn at random : modelled).

ENT_KEYBOARD	equ	0		; -> bytes 0, 1, 2 of the event : Ctrl, Alt, Shift
ENT_PEEK	equ	1		; current state (0xcfc:0x7d0) -> d0 = class, event
ENT_POLL	equ	2		; next event (0xd8e:0xa) -> d0 = class (0 : nothing left)
ENT_STATE	equ	3		; d1 = n -> d0 = state of command n (0xcfc:0x795)
ENT_D8D		equ	4		; (0xd8d:0 : class, code, y gap)
ENT_CURSOR	equ	5		; cursor put back : d1 = x, d2 = y (0xb87:6)
STICK_T	equ	$C3AA		; notches of the stick, -9..9
STICK_L	equ	$C3AC
STICK_R	equ	$C3AE
KEY		equ	$6609		; key of the step (byte ; 660A : that of the previous step)
CLASS_PLAYER	equ	$C242
CAMERA_TOP	equ	O_TOP+12*CAMERA_OBJECT
OBJ63		equ	$3f		; work object of the views

; d0 = kind, d1 / d2 = arguments -> d0 (word, extended) ; event in bc_ev. Keeps d1-d7/a1-a6.
call_entry:
	movem.l	d1-d3/a1,-(sp)
	lea	bc_ev,a0
	move.l	hook_entry,a1
	jsr	(a1)
	ext.l	d0
	movem.l	(sp)+,d1-d3/a1
	rts

; --- commands of the player (03BE, 1135) -------------------------------------------------------------
; Stick on the keyboard (0x5725, flight.stick_keyboard) : arrows, . , Del Ins (roll), keypad 7 9 1
; 3 (diagonals), keypad 5 (centre, cursor put back) ; Shift : notch 9 ; at 9 the notch alternates 8 / 9
; while the key stays down.
F_5725:
	ENTER
	moveq	#1,d7			; rendering
	move.b	KEY(a5),d5
	ext.w	d5
	moveq	#0,d6			; second key
	lea	.diag(pc),a0
.dg:	move.b	(a0)+,d0
	beq	.une
	cmp.b	d5,d0
	beq	.dg1
	addq.l	#2,a0
	bra	.dg
.dg1:	move.b	(a0)+,d5
	move.b	(a0)+,d6
.une:	move.w	d5,d0
	bsr	.axis
	tst.w	d6
	beq	.f
	move.w	d6,d0
	bsr	.axis
.f:	move.w	d7,d0
	ext.l	d0
	LEAVE
.axis:	cmp.w	#$4c,d0			; keypad 5
	bne	.a0
	move.w	$a816(a5),d1
	add.w	$a81a(a5),d1
	ext.l	d1
	divs.w	#2,d1
	move.w	$a81c(a5),d2
	add.w	$a818(a5),d2
	ext.l	d2
	divs.w	#2,d2
	moveq	#ENT_CURSOR,d0
	bsr	call_entry
	clr.w	STICK_R(a5)
	clr.w	STICK_T(a5)
	clr.w	STICK_L(a5)
	rts
.a0:	lea	.axes(pc),a0
.a1:	move.b	(a0)+,d1
	beq	.inc
	moveq	#0,d2
	move.b	(a0)+,d2		; address of the notch (low)
	move.b	(a0)+,d3		; direction
	cmp.b	d0,d1
	bne	.a1
	ext.w	d3
	or.w	#STICK_T&$ff00,d2
	and.l	#$ffff,d2
	clr.w	$c6(a5)
	move.w	(a5,d2.l),d4
	muls.w	d3,d4			; v
	tst.w	d4
	bpl	.a2
	moveq	#0,d4
	bra	.a5
.a2:	tst.b	bc_keyboard+2		; Shift
	beq	.a3
	moveq	#9,d4
.a3:	cmp.w	#9,d4
	blt	.a4
	tst.b	KEY+1(a5)		; (previous : bit 7 = released)
	bmi	.a4
	subq.w	#1,d4
	bra	.a5
.a4:	addq.w	#1,d4
.a5:	muls.w	d3,d4
	move.w	d4,(a5,d2.l)
	rts
.inc:	subq.w	#1,d7			; unknown key
	rts
.diag:	dc.b	$47,$48,$4b, $49,$48,$4d, $4f,$50,$4b, $51,$50,$4d, 0
.axes:	dc.b	$48,STICK_T&$ff,1, $50,STICK_T&$ff,-1, $4d,STICK_L&$ff,1
	dc.b	$4b,STICK_L&$ff,-1, $34,STICK_R&$ff,1, $53,STICK_R&$ff,1
	dc.b	$33,STICK_R&$ff,-1, $52,STICK_R&$ff,-1, 0
	even
; Rotation speeds of the player from the stick (0x5a2e, flight.rotations_player) : maxima of his
; class (+0x22 pitch, +0x20 yaw, +0x24 roll) x notch / 8 ; state 8 : exit if the three
; maxima exceed the speeds, else the stick brakes.
F_5a2e:
	move.w	CLASS_PLAYER(a5),d0
	bsr	record_class
	cmp.w	#8,O_STATE(a5)
	bne	.n
	cmp.w	#-1,O_BB8E(a5)
	bne	.f
	move.w	$20(a0),d0
	cmp.w	O_YAW(a5),d0
	ble	.fr
	move.w	$22(a0),d0
	cmp.w	O_PITCH(a5),d0
	ble	.fr
	move.w	$24(a0),d0
	cmp.w	O_ROLL(a5),d0
	ble	.fr
	move.w	#-1,O_STATE(a5)
	rts
.fr:	move.w	STICK_L(a5),d0
	sub.w	d0,O_YAW(a5)
	move.w	STICK_T(a5),d0
	sub.w	d0,O_PITCH(a5)
.f:	rts
.n:	move.w	$22(a0),d0
	move.w	STICK_T(a5),d1
	muls.w	d1,d0
	ext.l	d0
	divs.w	#8,d0
	move.w	d0,O_PITCH(a5)
	move.w	$20(a0),d0
	move.w	STICK_L(a5),d1
	muls.w	d1,d0
	neg.w	d0
	ext.l	d0
	divs.w	#8,d0
	move.w	d0,O_YAW(a5)
	move.w	$24(a0),d0
	move.w	STICK_R(a5),d1
	muls.w	d1,d0
	neg.w	d0
	ext.l	d0
	divs.w	#8,d0
	move.w	d0,O_ROLL(a5)
	rts
; d0.w = i : firing of all the ready weapons of category 8 (0x2f726) ; d0 = -1 if a shot fails.
F_2f726:
	ENTER
	move.w	d0,d4
	moveq	#0,d5			; k
.k:	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_WEAPONS(a5,d0.l),a2
	move.b	(a2),d0
	ext.w	d0
	cmp.w	d0,d5
	bge	.f
	move.w	d5,d0
	muls.w	#5,d0
	lea	(a2,d0.l),a3
	move.w	1(a3),d0
	bsr	record_class
	cmp.w	#8,2(a0)
	bne	.n
	tst.b	5(a3)
	bne	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2f228
	cmp.w	#-1,d0
	beq	.r
.n:	addq.w	#1,d5
	bra	.k
.f:	moveq	#0,d0
.r:	ext.l	d0
	LEAVE
; Firing of the player (0x59ea) : delay elapsed and energy of the guns ; display of the target.
F_59ea:
	cmp.w	#-1,O_BB8E(a5)
	bne	.f
	tst.w	O_BE3A(a5)
	ble	.f
	moveq	#0,d0
	bsr	F_2f726
	cmp.b	#-1,O_TARGET(a5)
	beq	.f
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	bne	.f
	move.l	#1,disp_arg		; (0x24c6d(1, 3) : the right screen on the target)
	move.w	#3,disp_col
	move.l	#$24c6d,d0
	bsr	call_display
.f:	rts
; d0.w = d : set point of the player + d x 256 (0x2fe2e ; command damaged : d - 2, a sound one step
; in three).
F_2fe2e:
	move.l	d4,-(sp)
	move.w	d0,d4
	moveq	#0,d0
	bsr	F_222c0
	tst.w	d0
	beq	.c
	subq.w	#2,d4
	move.w	G_STEP(a5),d0
	ext.l	d0
	divs.w	#3,d0
	swap	d0
	tst.w	d0
	bne	.c
	bsr	sound_failure
.c:	move.w	d4,d1
	ext.l	d1
	asl.l	#8,d1
	moveq	#0,d0
	bsr	o_setpoint
	move.l	(sp)+,d4
	rts
sound_failure:				; (sound of the damaged command, 0x8465)
	SFX	#$52e,#0,#$7f,#$40,#1,#1
	rts
; Tab : afterburner of the player (0x2fe88).
F_2fe88:
	tst.l	O_ENERGY(a5)
	ble	.f
	moveq	#0,d0
	bsr	F_222c0
	tst.w	d0
	bne	sound_failure
	moveq	#8,d1
	cmp.w	#1,O_STATE(a5)
	bne	.p
	tst.w	O_TIMER(a5)
	beq	.p
	cmp.w	#2,O_TIMER(a5)
	bgt	.f
	moveq	#2,d1
.p:	moveq	#0,d0
	bsr	F_2f80d
	tst.l	G_SOUND_PC(a5)
	beq	.s
	tst.w	G_STEP(a5)
	bne	.f
.s:	SFX	#$576,#0,#$7f,#$40,#0,#1	; sound of the afterburner
	move.l	d0,G_SOUND_PC(a5)
.f:	rts
; d0 = x, d1 = y (cursor) -> d0 = notch x, d1 = notch y (flight.stick_mouse : thresholds DGROUP:00D1
; and 00DD, +-8 at 4 pixels from the edges of the view, bounded to +-8).
stick_mouse:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4			; x
	move.w	d1,d5			; y
	move.w	$a81a(a5),d0		; dx = x - (x1 - x0) / 2 + 1
	sub.w	$a816(a5),d0
	ext.l	d0
	divs.w	#2,d0
	move.w	d4,d6
	sub.w	d0,d6
	addq.w	#1,d6
	move.w	$a81c(a5),d0		; dy = y - (y1 - y0) / 2
	sub.w	$a818(a5),d0
	ext.l	d0
	divs.w	#2,d0
	move.w	d5,d7
	sub.w	d0,d7
	move.w	d6,d0
	move.w	#$d1,d1
	bsr	.notch
	move.w	d0,d6			; notch x
	move.w	d7,d0
	move.w	#$dd,d1
	bsr	.notch
	move.w	d0,d7			; notch y
	move.w	d4,d0
	subq.w	#4,d0
	cmp.w	$a816(a5),d0
	bgt	.b1
	moveq	#-8,d6
.b1:	move.w	d4,d0
	addq.w	#4,d0
	cmp.w	$a81a(a5),d0
	blt	.b2
	moveq	#8,d6
.b2:	move.w	d5,d0
	subq.w	#4,d0
	cmp.w	$a818(a5),d0
	bgt	.b3
	moveq	#-8,d7
.b3:	move.w	d5,d0
	addq.w	#4,d0
	cmp.w	$a81c(a5),d0
	blt	.b4
	moveq	#8,d7
.b4:	move.w	d6,d0
	bsr	.borne
	move.w	d0,d6
	move.w	d7,d0
	bsr	.borne
	move.w	d0,d1
	move.w	d6,d0
	movem.l	(sp)+,d4-d7
	rts
.notch:	move.w	d0,d2			; d0 = gap, d1 = table -> d0 = notch
	bpl	.c0
	neg.w	d2
.c0:	moveq	#0,d3
	and.l	#$ffff,d1
.c1:	cmp.w	(a5,d1.l),d2
	blt	.c2
	addq.w	#1,d3
	addq.w	#2,d1
	bra	.c1
.c2:	tst.w	d0
	bpl	.c3
	neg.w	d3
.c3:	move.w	d3,d0
	rts
.borne:	cmp.w	#9,d0
	blt	.o1
	moveq	#8,d0
.o1:	cmp.w	#-9,d0
	bgt	.o2
	moveq	#-8,d0
.o2:	rts
; Mouse (0x5aed, class 13) : d4 = buttons at the start of the step ; event in bc_ev.
p_mouse:
	movem.l	d4-d7,-(sp)
	moveq	#0,d6			; roll (right button)
	btst	#2,d4
	beq	.a
	cmp.w	#1,O_STATE(a5)
	beq	.a
	moveq	#1,d6
.a:	tst.w	$c6(a5)
	bne	.b
	bsr	cursor_center
	move.w	#1,$c6(a5)
	move.w	#2,$84fb(a5)
.b:	move.w	bc_ev+12,d0		; x
	move.w	bc_ev+14,d1		; y
	move.w	d0,$84ee(a5)
	move.w	d1,$84f0(a5)
	bsr	stick_mouse
	move.w	d0,d4			; notch x
	move.w	d1,d5			; notch y
	tst.w	d6
	beq	.c
	move.w	#1,$cf(a5)
	move.w	d4,$ef(a5)
	move.w	d4,STICK_R(a5)
	neg.w	d5
	move.w	d5,$f1(a5)
	move.w	d5,d0
	ext.l	d0
	divs.w	#2,d0
	bsr	F_2fe2e
	bra	.f
.c:	cmp.w	#1,$cf(a5)
	bne	.d
	clr.w	$cf(a5)
	clr.w	STICK_R(a5)
	clr.w	$ef(a5)
	clr.w	STICK_L(a5)
	clr.w	$f1(a5)
	clr.w	STICK_T(a5)
	bsr	cursor_center
	bra	.f
.d:	clr.w	STICK_R(a5)
	move.w	d4,$ef(a5)
	move.w	d4,STICK_L(a5)
	move.w	d5,$f1(a5)
	move.w	d5,STICK_T(a5)
.f:	movem.l	(sp)+,d4-d7
	rts
cursor_center:				; cursor at the centre of the view (0xb87:6)
	move.w	$a816(a5),d1
	add.w	$a81a(a5),d1
	ext.l	d1
	divs.w	#2,d1
	move.w	$a81c(a5),d2
	add.w	$a818(a5),d2
	ext.l	d2
	divs.w	#2,d2
	moveq	#ENT_CURSOR,d0
	bra	call_entry
; Joystick (0x5aed, class 6) : axes C9, CB, buttons CD.
p_joystick:
	clr.w	$cf(a5)
	clr.w	$c6(a5)
	move.w	$cd(a5),d0
	and.w	#3,d0
	cmp.w	#3,d0
	bne	.a
	cmp.w	#1,O_STATE(a5)
	beq	.fire
	move.b	#$1c,KEY(a5)
	bra	.b
.a:	btst	#0,$cd+1(a5)
	beq	.b
.fire:	bsr	F_59ea
.b:	btst	#1,$cd+1(a5)
	beq	.nr
	cmp.w	#1,O_STATE(a5)
	beq	.nr
	move.w	$c9(a5),STICK_R(a5)	; roll and set point
	move.w	$cb(a5),d0
	neg.w	d0
	ext.l	d0
	divs.w	#2,d0
	bsr	F_2fe2e
	bra	.t
.nr:	tst.w	STICK_R(a5)
	beq	.c
	tst.b	$ed(a5)
	bne	.c
	clr.w	STICK_R(a5)
	move.w	#-1,$89b6(a5)
.c:	move.w	$c9(a5),d0
	cmp.w	$89b6(a5),d0
	bne	.m
	move.w	$cb(a5),d0
	cmp.w	$89b8(a5),d0
	beq	.t
.m:	move.w	$c9(a5),STICK_L(a5)
	move.w	$cb(a5),d0
	neg.w	d0
	move.w	d0,STICK_T(a5)
.t:	moveq	#0,d0
	move.w	$76d6(a5),d0
	add.w	d0,d0
	add.w	#$80bc,d0
	tst.w	(a5,d0.l)
	beq	.u
	move.b	#$f,KEY(a5)
.u:	cmp.b	#$f,KEY+1(a5)
	bne	.v
	btst	#1,$cd+1(a5)
	beq	.v
	move.b	#$f,KEY(a5)
.v:	rts
; Mouse buttons (0x5aed, class 2) : 1 fire (Space), 3 Return, 2 on double click Tab.
p_buttons:
	move.w	bc_ev+2,d0		; code
	cmp.w	#1,d0
	bne	.a
	move.b	#$39,KEY(a5)
	btst	#2,bc_ev+11
	beq	.a
	cmp.w	#1,O_STATE(a5)
	bne	.e
	bsr	F_59ea
	bra	.a
.e:	move.b	#$1c,KEY(a5)
.a:	cmp.w	#3,bc_ev+2
	bne	.b
	move.b	#$1c,KEY(a5)
.b:	cmp.w	#2,bc_ev+2
	bne	.c
	tst.b	$ee(a5)
	bne	.c
	bsr	time_ev
	sub.l	$e9(a5),d0
	cmp.l	$84c0(a5),d0
	bhi	.b1
	move.b	#$f,KEY(a5)
.b1:	move.b	#1,$ee(a5)
.c:	cmp.b	#$f,KEY+1(a5)
	bne	.d
	cmp.w	#2,bc_ev+2
	bne	.d
	move.b	#$f,KEY(a5)
.d:	bsr	time_ev
	move.l	d0,$e9(a5)
	rts
time_ev:				; -> d0 = time of the event (low word, then high word)
	move.w	bc_ev+8,d0
	swap	d0
	move.w	bc_ev+6,d0
	rts
; Event queue -> stick, key of the step (0x5aed).
F_5aed:
	movem.l	d4-d5,-(sp)
	move.b	KEY(a5),KEY+1(a5)
	move.w	STICK_L(a5),$d19c(a5)
	move.w	STICK_T(a5),$d19a(a5)
	move.w	STICK_R(a5),$d19e(a5)
	moveq	#ENT_PEEK,d0
	bsr	call_entry
	move.w	bc_ev+10,d4		; buttons at the start of the step
	move.w	d4,$84da(a5)
	moveq	#ENT_D8D,d0
	bsr	call_entry
	moveq	#ENT_STATE,d0
	moveq	#6,d1
	bsr	call_entry
	move.w	d0,$89c4(a5)
	moveq	#ENT_STATE,d0
	moveq	#$d,d1
	bsr	call_entry
	move.w	d0,$89bc(a5)
	moveq	#ENT_STATE,d0
	moveq	#3,d1
	bsr	call_entry
	move.w	d0,d5
	moveq	#ENT_STATE,d0
	moveq	#5,d1
	bsr	call_entry
	or.w	d0,d5
	move.w	d5,$89be(a5)
	moveq	#ENT_STATE,d0
	moveq	#2,d1
	bsr	call_entry
	move.w	d0,$89c0(a5)
	tst.w	$89bc(a5)
	bne	.a
	or.b	#$80,KEY(a5)
.a:	tst.w	d5
	bne	.b
	or.b	#$80,KEY(a5)
	tst.w	$89c4(a5)
	bne	.b
	tst.w	$c6(a5)
	bne	.b
	clr.b	$ed(a5)
	clr.w	STICK_R(a5)
	clr.w	STICK_T(a5)
	clr.w	STICK_L(a5)
.b:	tst.w	$89c0(a5)
	bne	.ev
	clr.b	$ee(a5)
.ev:	moveq	#ENT_POLL,d0
	bsr	call_entry
	tst.w	d0
	beq	.over
	cmp.w	#13,d0
	bne	.e6
	bsr	p_mouse
	bra	.ev
.e6:	cmp.w	#6,d0
	bne	.e2
	bsr	p_joystick
	bra	.ev
.e2:	cmp.w	#2,d0
	bne	.e3
	bsr	p_buttons
	bra	.ev
.e3:	cmp.w	#3,d0
	beq	.t
	cmp.w	#5,d0
	bne	.ev
.t:	clr.w	$cf(a5)
	move.b	bc_ev+3,KEY(a5)
	bsr	F_5725
	bra	.ev
.over:	lea	$c9(a5),a0		; (6 bytes : C9..CE -> 89B6..89BB)
	lea	$89b6(a5),a1
	moveq	#6-1,d0
.cp:	move.b	(a0)+,(a1)+
	dbra	d0,.cp
	movem.l	(sp)+,d4-d5
	rts
; 0x5fce : view 8 (the chase view on a capital ship, F9) : its keys (the key of the step taken, 6609 = 0) :
; Return : 6609 = 0x29, 6600 - 1 ; Insert : the camera's axes reset (right x, front y, top -z) ; Home / End :
; the distance C98 -/+ 0x3200 ; up / down : pitch -7 / 7 (top and front), left / right : yaw 7 / -7 (right
; and front) ; another key : left.
F_5fce:
	cmp.w	#8,$6624(a5)
	bne	.f
	moveq	#0,d0
	move.b	KEY(a5),d0
	clr.b	KEY(a5)
	cmp.w	#$1c,d0
	bne.s	.i
	move.b	#$29,KEY(a5)
	subq.b	#1,$6600(a5)
	rts
.i:	cmp.w	#$52,d0
	bne.s	.h
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a0
	move.l	#$100,(a0)+
	clr.l	(a0)+
	clr.l	(a0)
	lea	O_TOP+12*CAMERA_OBJECT(a5),a0
	clr.l	(a0)+
	clr.l	(a0)+
	move.l	#-$100,(a0)
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	clr.l	(a0)+
	move.l	#$100,(a0)+
	clr.l	(a0)
	rts
.h:	cmp.w	#$47,d0
	bne.s	.e
	sub.l	#$3200,$c98(a5)
	rts
.e:	cmp.w	#$4f,d0
	bne.s	.u
	add.l	#$3200,$c98(a5)
	rts
.u:	moveq	#-7,d1
	cmp.w	#$48,d0
	beq.s	.p
	moveq	#7,d1
	cmp.w	#$50,d0
	bne.s	.l
.p:	move.w	d1,d0			; pitch (0x27641 : top, front)
	lea	O_TOP+12*CAMERA_OBJECT(a5),a0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	moveq	#0,d1
	bra	m_rotate
.l:	moveq	#7,d1
	cmp.w	#$4b,d0
	beq.s	.y
	moveq	#-7,d1
	cmp.w	#$4d,d0
	bne.s	.o
.y:	move.w	d1,d0			; yaw (0x277cc : right, front)
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	moveq	#1,d1
	bra	m_rotate
.o:	move.b	d0,KEY(a5)		; (another key : left)
.f:	rts

; Commands of the step (0x6347 ; TrainSim, and campaign without its own keys) -> d0 = 0, or -1
; (Esc in the TrainSim : end).
F_6347:
	ENTER
	moveq	#ENT_KEYBOARD,d0
	bsr	call_entry
	move.l	bc_ev,bc_keyboard	; Ctrl, Alt, Shift
	bsr	F_5aed
	bsr	F_5a2e
	moveq	#0,d4			; si : new key
	move.b	KEY+1(a5),d0
	cmp.b	KEY(a5),d0
	beq	.s
	moveq	#1,d4
.s:	bsr	F_5fce			; (view 8 : its keys)
	tst.w	G_TRAINSIM(a5)		; keys of the campaign (jump table 0x6392 ; without
	bne	.ts			; new press : nothing, except F7 and F12)
	move.b	KEY(a5),d0
	ext.w	d0
	bmi	.ts
	cmp.w	#$58,d0			; F12 : the game frozen until F9 (0x4843d ; VOL.PRG : hook_freeze)
	beq	.f12
	cmp.w	#$3b,d0			; F1-F7 : front, left, right, rear views, chase (again :
	blt.s	.tf			;  C9D toggled), tactical, target (if any) ; no new press needed
	cmp.w	#$41,d0			;  (0x6690...)
	bgt.s	.tf
	cmp.w	#$41,d0
	bne.s	.tf1
	cmp.b	#-1,$C284(a5)
	beq	.ts
.tf1:	clr.w	$C6(a5)
	move.b	.fviews-$3b(pc,d0.w),d0
	ext.w	d0
	moveq	#0,d1
	bsr	F_2a1bd
	bra	.ts
.tf:	tst.w	d4
	beq	.ts
	cmp.w	#$12,d0			; Ctrl E : ejection (0x64c0), if the seat (system 7, D253) is not
	bne.s	.tk0			;  destroyed : draw, 0 -> AE = 2 ; else sound of the failure
	tst.b	bc_keyboard		;  (0x2229e)
	beq	.ts
	cmp.w	#DRAL_CLASS,CLASS_PLAYER(a5)	; (SM2, 0x63fb : no ejection from the captured Dralthi)
	beq	.ts
	cmp.b	#4,$d253(a5)
	beq	.ts
	move.b	$d253(a5),d0
	ext.w	d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	bne.s	.ej
	move.w	#2,$ae(a5)
	bra	.ts
.ej:	tst.w	$654(a5)
	beq	.ts
	SFX	#$60e,#0,#$7f,#$64,#1,#1	; (0x2229e : the failure)
	bra	.ts
.tk0:
	ifd	DISPLAY
	cmp.w	#2,d0			; 1-9 : the radio's option (0x6607 ; radio.i)
	blt.s	.tc0
	cmp.w	#$a,d0
	bgt.s	.tc0
	move.w	d0,d5
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	bne	.ts
	tst.w	$6624(a5)
	bne	.ts
	move.w	$AD8(a5),d0
	addq.w	#2,d0
	cmp.w	d0,d5
	bgt	.ts
	move.w	d5,d0
	subq.w	#2,d0
	bsr	rd_25ed8
	bra	.ts
.tc0:	cmp.w	#$2e,d0			; C : the radio (0x647d)
	bne.s	.tc1
	tst.w	$8D96(a5)
	ble.s	.tc2
	bsr	radio_26004
	bra	.ts
.tc2:	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	beq.s	.tc3
	moveq	#1,d0			; (0x24c6d(1, 4))
	moveq	#4,d1
	bsr	F_24c6d
	bra	.ts
.tc3:	bsr	rd_close
	bra	.ts
.tc1:	cmp.w	#$23,d0			; H : "Form on my wing." (wingman not in formation, 0x65c8)
	beq.s	.th
	cmp.w	#$30,d0			; B : "Break and attack." (in formation and an enemy closer
	bne.s	.tv			;  than 14 000, 0x657b)
.th:	move.w	$662C(a5),d1
	bmi	.ts
	move.w	d1,d2
	add.w	d2,d2
	cmp.w	#8,$CDE2(a5,d2.w)
	beq.s	.tb
	cmp.w	#$23,d0
	bne	.ts
	moveq	#9,d2
	bra.s	.tr
.tb:	cmp.w	#$30,d0
	bne	.ts
	moveq	#0,d0
	move.w	#$36B0,d1
	bsr	F_45afa
	tst.w	d0
	beq	.ts
	move.w	$662C(a5),d1
	moveq	#7,d2
.tr:	moveq	#0,d0
	bsr	rd_267f7
	bra	.ts
.tv:	cmp.w	#$42,d0			; F8 : camera on the missiles 6643 (0x673e)
	bne.s	.tv1
	clr.w	$C6(a5)
	eor.w	#1,$6643(a5)
	move.w	$6643(a5),d0
	move.l	#(SEG_DS<<16)|$29D,d3	; "MISSILE CAMERA ON" / "OFF"
	move.l	#(SEG_DS<<16)|$2AF,d6
	bra.s	.tm
.tv1:	cmp.w	#$2F,d0			; V (without Ctrl) : video images (faces) suppressed ADF (0x6529)
	bne.s	.tv2
	tst.b	bc_keyboard
	bne	.ts
	tst.b	$ADF(a5)
	seq	d0
	and.w	#1,d0
	move.b	d0,$ADF(a5)
	move.l	#(SEG_DS<<16)|$271,d3	; "VIDEO IMAGES SUPRESSED" / "ENABLED"
	move.l	#(SEG_DS<<16)|$288,d6
.tm:	moveq	#0,d1
	tst.w	d0
	beq.s	.tm0
	move.l	d3,d0
	move.b	$2E1A(a5),d1
	bra.s	.tm1
.tm0:	move.l	d6,d0
	move.b	$2E1C(a5),d1
.tm1:	moveq	#$14,d2
	bsr	radio_23ee1
	bra	.ts
.tv2:	cmp.w	#$32,d0			; M (without Ctrl) : speed of the messages ADC (0x62e7) :
	bne.s	.tv3			;  "MESSAGES SPEED IS NOW %d." (0x61db)
	tst.b	bc_keyboard
	bne	.ts
	move.b	$ADC(a5),d0
	addq.b	#1,d0
	cmp.b	#5,d0
	blt.s	.tv4
	moveq	#0,d0
.tv4:	move.b	d0,$ADC(a5)
	moveq	#1,d0
	bsr	radio_2372e		; (old message stopped and cleared)
	lea	$244(a5),a0
	lea	$8DF8(a5),a1
	moveq	#0,d2			; length
.tv5:	move.b	(a0)+,d0
	cmp.b	#'%',d0
	bne.s	.tv6
	addq.l	#1,a0			; (%d : 1 to 5)
	move.b	$ADC(a5),d0
	add.b	#'1',d0
.tv6:	move.b	d0,(a1)+
	beq.s	.tv7
	addq.w	#1,d2
	bra.s	.tv5
.tv7:	lsr.w	#1,d2			; duration (0x610a)
	cmp.w	#5,d2
	ble.s	.tv8
	moveq	#5,d2
.tv8:	addq.w	#5,d2
	move.b	$ADC(a5),d0
	ext.w	d0
	addq.w	#1,d0
	muls	d0,d2
	move.l	#(SEG_DS<<16)|$8DF8,d0
	moveq	#0,d1
	move.b	$2E1A(a5),d1
	bsr	radio_23ee1
	bra	.ts
.tv3:	cmp.w	#$43,d0			; F9 : chase view on the next ship (0x6787)
	bne.s	.tv9
	clr.w	$C6(a5)
	bsr	F_5f6c
	moveq	#4,d0
	move.b	$6600(a5),d1
	ext.w	d1
	bsr	F_2a1a4
	bra	.ts
.tv9:	cmp.w	#$31,d0			; N : the right screen in navigation (0x24c6d(1, 5)) ; already :
	bne	.tvn			;  the navigation map (0x32e7f : played by the caller, map_request)
	tst.w	d4
	beq	.ts
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	beq.s	.tvm
	move.l	#1,disp_arg
	move.w	#5,disp_col
	move.l	#$24c6d,d0
	bsr	call_display
	bra	.ts
.tvm:
	tst.w	$6624(a5)
	bne	.ts
	moveq	#3,d0
	bsr	F_222c0
	tst.w	d0
	bne.s	.nmn
	SFX	#$5de,#0,#$7f,#1,#1,#1	; (0x24c6d(1, 5) : its sound, pan i = 1)
	st	map_request
	bra	.ts
.nmn:	moveq	#1,d0			; (screen damaged : 0x24c6d's noise and message, 0x222fa)
	moveq	#$17,d1
	bsr	scr_222fa
	bra	.ts
.tvn:
	endc
	cmp.w	#$1f,d0			; Ctrl S : the sound effects off / on (0x8418 / 0x8427 : those
	bne.s	.tsn			;  playing stopped, 0x83f6 ; 654)
	tst.w	d4
	beq	.ts
	tst.b	bc_keyboard
	beq	.ts
	SND	$b76f
	move.l	#$83f6,d0
	bsr	call_display
	moveq	#1,d0
	cmp.w	#1,$654(a5)
	bne.s	.tss
	moveq	#0,d0
.tss:	move.w	d0,$654(a5)
	bra	.ts
.tsn:	lea	.campagne(pc),a0
.tk:	move.b	(a0)+,d1
	beq	.ts
	cmp.b	d1,d0
	bne	.tk
.f12:
	ifd	DISPLAY
	move.l	hook_freeze,d0
	beq	.ts
	move.l	d0,a0
	jsr	(a0)
	endc
	bra	.ts
.tc:	bra	.ts			; (a key of the campaign not handled : nothing)
.ts:	move.b	KEY(a5),d5
	ext.w	d5
	lea	.cockpit(pc),a0
.ck:	move.b	(a0)+,d0
	beq	.k1
	cmp.b	d0,d5
	bne	.ck
	tst.w	d4
	beq	.b6
	sub.l	#.cockpit+1,a0		; (0x24c6d(i, mode) : W 0 1, T 1 3, D 0 2, G 0 1)
	add.l	a0,a0
	moveq	#0,d0
	move.b	.ck_im(pc,a0.l),d0
	move.l	d0,disp_arg
	move.b	.ck_im+1(pc,a0.l),d0
	move.w	d0,disp_col
	move.l	#$24c6d,d0
	bsr	call_display
	bra	.b6
.ck_im:	dc.b	0,1, 1,3, 0,2, 0,1
.k1:	cmp.w	#1,d5			; Esc (0x68d1) : end of the TrainSim ; the campaign : the radio's menu closed
	bne	.k2
	ifnd	AUTOTEST		; (the test variants : the end, whatever the flight)
	ifd	DISPLAY
	tst.w	$3077(a5)
	bne.s	.k1e
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	bne	.b6
	bsr	rd_close
	bra	.b6
.k1e:
	endc
	endc
	moveq	#-1,d0
	bra	.f
.k2:	lea	.cons(pc),a0
.cs:	move.b	(a0)+,d0
	beq	.k3
	move.b	(a0)+,d1
	cmp.b	d0,d5
	bne	.cs
	tst.b	bc_keyboard
	beq	.cs1
	ext.w	d1			; Ctrl + / - (0x630f) : one frame in B2 (1 to 5), "%d FRAMES SKIPPED."
	add.w	$b2(a5),d1		;  (B2 - 1 ; 0x61db)
	bgt.s	.cf1
	moveq	#1,d1
.cf1:	cmp.w	#5,d1
	ble.s	.cf2
	moveq	#5,d1
.cf2:	move.w	d1,$b2(a5)
	ifd	DISPLAY
	move.b	d1,d0
	add.b	#'0'-1,d0
	lea	$25e(a5),a0
	bsr	lp_61db
	endc
	bra	.b6
.cs1:	move.b	d1,d0
	ext.w	d0
	bsr	F_2fe2e
	bra	.b6
.k3:	cmp.w	#$e,d5			; Backspace : set point 0
	bne	.k4
	clr.l	O_SETPOINT(a5)
	bra	.b6
.k4:	cmp.w	#$f,d5			; Tab, keypad * : afterburner
	beq	.pc
	cmp.w	#$37,d5
	bne	.k5
.pc:	bsr	F_2fe88
	bra	.b6
.k5:	cmp.w	#$19,d5
	bne	.k6
	tst.b	bc_keyboard		; P : pause (0x62af ; Ctrl P : without the box), then 0xee5e(1)
	seq	d0
	and.w	#1,d0
	move.w	d0,disp_col
	move.l	#$62af,d0
	bsr	call_display
	move.w	#1,$84c4(a5)
	clr.l	$84b8(a5)
	bra	.b6
.k6:	cmp.w	#$1c,d5			; Return : missile or decoy
	bne	.k7
	tst.w	d4
	beq	.b6
	move.w	$6632(a5),d0
	cmp.w	#-1,d0
	beq	.b6
	muls.w	#5,d0
	cmp.w	#$21,O_WEAPONS+1(a5,d0.l)
	bne	.k6b
	moveq	#0,d0			; missile of the player (0x303cf)
	bsr	F_303cf
	bra	.b6
.k6b:	cmp.w	#-1,$6626(a5)
	bne	.b6
	moveq	#0,d0
	bsr	F_2f67e			; decoy of the player
	move.w	d0,$6626(a5)
	cmp.w	#1,$6643(a5)
	bne	.b6
	cmp.w	#-1,d0
	beq	.b6
	move.w	d0,d1			; camera on the decoy (0x2a1bd(6, s))
	moveq	#6,d0
	bsr	F_2a1bd
	bra	.b6
.k7:	cmp.w	#$26,d5			; L : the manual locking 6641 toggled, sound 0x5de ; the right screen in
	bne	.k8			;  targetting (3) : 0x221a9(1) (0x6993)
	tst.w	d4
	beq	.b6
	tst.w	$6641(a5)
	seq	d0
	and.w	#1,d0
	move.w	d0,$6641(a5)
	SFX	#$5de,#0,#$7f,#$40,#1,#1
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#3,d0
	bne	.b6
	move.l	#$221a9,d0
	bsr	call_display
	bra	.b6
.k8:	cmp.w	#$32,d5			; Ctrl M : the music off (0x8436 : stopped, 652 = 0, 0xc9cf(0)) / on
	bne.s	.k8v			;  (0x844f : 652 = 1, 0xc9cf(1))
	tst.w	d4
	beq	.b6
	tst.b	bc_keyboard
	beq	.b6
	cmp.w	#1,$652(a5)
	bne.s	.mon
	SND	$7f11
	move.l	#$7f11,d0
	bsr	call_display
	clr.w	$652(a5)
	SND	$c9cf,#0
	bra	.b6
.mon:	move.w	#1,$652(a5)
	SND	$c9cf,#1
	bra	.b6
.k8v:	cmp.w	#$2f,d5
	ifnd	FIXED_RATE
	bne	.ksl
	else
	bne	.kinv
	endc
	tst.w	d4
	beq	.b6
	tst.b	bc_keyboard
	beq	.b6
	ifd	DISPLAY
	lea	VERSION_TEXT(a5),a1	; Ctrl V (0x62cf) : 0x61db(9999, "WING COMMANDER VER. %s", [A8]) : the
	lea	$22d(a5),a0		;  box of the pause with this text, a key
.cv:	move.b	(a0)+,d0
	cmp.b	#'%',d0
	bne.s	.cv2
	addq.l	#1,a0
	move.w	#$a8,d0			; ([A8] : not in the map, the PC's order)
	bsr	pc_word
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
.cv1:	move.b	(a2)+,(a1)+
	bne.s	.cv1
	subq.l	#1,a1
	bra.s	.cv
.cv2:	move.b	d0,(a1)+
	bne.s	.cv
	move.w	#VERSION_TEXT,pz_text
	move.w	#1,disp_col
	move.l	#$62af,d0
	bsr	call_display
	clr.w	pz_text
	endc
	bra	.b6
	ifnd	FIXED_RATE
.ksl:	cmp.w	#$44,d5			; F10 : speed limiter (the non-accelerated rate on an accelerated machine ;
	bne	.kinv			;  flight_game.s)
	tst.w	d4
	beq	.b6
	tst.b	speed_limiter
	seq	d0
	and.b	#1,d0
	move.b	d0,speed_limiter
	ifd	RATE_SLACK
	tst.b	mfull_flag
	beq.s	.sld
	tst.b	d0
	beq.s	.sloff
	move.l	#RATE_TICK*(100-RATE_SLACK)/100,rate_tick
	bra.s	.sld
.sloff:	move.l	#RATE_TICK,rate_tick
.sld:	clr.l	credit
	endc
	ifd	DISPLAY
	lea	$8DF8(a5),a1
	lea	sl_on(pc),a0
	tst.b	d0
	bne.s	.slc
	lea	sl_off(pc),a0
.slc:	move.b	(a0)+,(a1)+
	bne.s	.slc
	move.l	#(SEG_DS<<16)|$8DF8,d0
	moveq	#0,d1
	move.b	$2E1A(a5),d1
	moveq	#$14,d2
	bsr	radio_23ee1
	endc
	bra	.b6
	endc
.kinv:	cmp.w	#$25,d5			; Ctrl K : the player's target destroyed (cheat, debug ; the way of a
	bne	.kinv0			;  shot's direct destruction : cheat_kill, then 0x2d2b8)
	tst.w	d4
	beq	.b6
	tst.b	bc_keyboard
	beq	.b6
	moveq	#0,d1
	move.b	O_TARGET(a5),d1
	cmp.b	#-1,d1
	beq	.b6
	move.w	d1,d0
	add.w	d0,d0
	cmp.w	#9,O_STATE(a5,d0.w)	; (already dying)
	beq	.b6
	cmp.w	#11,O_TYPE(a5,d0.w)	; (a shot, a debris : nothing to destroy)
	blt	.b6
	move.w	O_TEAM(a5,d0.w),d0	; (a ship of the player's side : never ; the targeting
	cmp.w	O_TEAM(a5),d0		;  computer also aims at them)
	beq	.b6
	move.w	d1,-(sp)
	move.w	d1,d0
	bsr	cheat_kill
	move.w	(sp)+,d1
	cmp.w	#1,d0
	bne	.b6
	moveq	#0,d0
	bsr	F_2d2b8
	bra	.b6
.kinv0:	cmp.w	#$17,d5			; Ctrl I : invulnerability cheat (debug ; F11 is Hatari's full screen,
	bne	.k9			;  and the Atari keyboard has no F11)
	tst.w	d4
	beq	.b6
	tst.b	bc_keyboard
	beq	.b6
	tst.b	cheat_invul
	seq	d0
	and.b	#1,d0
	move.b	d0,cheat_invul
	ifd	DISPLAY
	lea	$8DF8(a5),a1
	lea	inv_on(pc),a0
	tst.b	d0
	bne.s	.inv
	lea	inv_off(pc),a0
.inv:	move.b	(a0)+,(a1)+
	bne.s	.inv
	move.l	#(SEG_DS<<16)|$8DF8,d0
	moveq	#0,d1
	move.b	$2E1A(a5),d1
	moveq	#$14,d2
	bsr	radio_23ee1
	endc
	bra	.b6
.k9:	cmp.w	#$39,d5			; Space : fire
	bne	.k10
	bsr	F_59ea
	bra	.b6
.k10:
	ifd	DISPLAY
	cmp.w	#$1e,d5			; A : autopilot (right screen : navigation)
	bne	.b6
	tst.w	G_TRAINSIM(a5)
	bne	.b6
	tst.w	d4
	beq	.b6
	clr.w	$c6(a5)
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	beq.s	.k10b
	move.l	#1,disp_arg		; (0x24c6d(1, 5))
	move.w	#5,disp_col
	move.l	#$24c6d,d0
	bsr	call_display
.k10b:	bsr	F_210be
	endc
.b6:					; (B6 : the original's debugging keys, with its command line's
.z:	moveq	#0,d0			;  option : never on the Falcon)
.f:	ext.l	d0
	LEAVE
.cockpit:
	dc.b	$11,$14,$20,$22,0
.fviews:
	dc.b	0,2,1,3,4,14,7
	ifd	DISPLAY
AP_KEY	equ	$7f		; (A : autopilot, autopilot.i ; code never read)
	else
AP_KEY	equ	$1e
	endc
.campagne:				; (1-9, E, A, S, H, C, V, B, N, M, F1-F9, F12)
	dc.b	2,3,4,5,6,7,8,9,10,$12,AP_KEY,$1f,$23,$2e,$2f,$30,$31,$32
	dc.b	$3b,$3c,$3d,$3e,$3f,$40,$41,$42,$43,$58,0
.cons:	dc.b	$c,-1,$4a,-1,$d,1,$4e,1,0
	ifnd	FIXED_RATE
sl_on:	dc.b	"SPEED LIMITER ON",0
sl_off:	dc.b	"SPEED LIMITER OFF",0
	endc
inv_on:	dc.b	"INVULNERABILITY ON",0
inv_off:	dc.b	"INVULNERABILITY OFF",0
	even

VERSION_TEXT	equ	$F8E0		; (Ctrl V : the version's text ; the original : on its stack)

	ifd	DISPLAY
; a0 = format (one %d), d0.b = the digit : 0x61db(0, format, n) : the old message stopped and cleared, the
; text in 8DF8, colour 2E1A, duration (min(5, length / 2) + 5) x (ADC + 1) (0x610a)
lp_61db:
	movem.l	d2-d3/a0-a1,-(sp)
	movem.l	d0/a0,-(sp)
	moveq	#1,d0
	bsr	radio_2372e		; (modifies d3, a0)
	movem.l	(sp)+,d0/a0
	move.b	d0,d3
	lea	$8DF8(a5),a1
	moveq	#0,d2
.c:	move.b	(a0)+,d0
	cmp.b	#'%',d0
	bne.s	.c1
	addq.l	#1,a0
	move.b	d3,d0
.c1:	move.b	d0,(a1)+
	beq.s	.e
	addq.w	#1,d2
	bra.s	.c
.e:	lsr.w	#1,d2
	cmp.w	#5,d2
	ble.s	.e1
	moveq	#5,d2
.e1:	addq.w	#5,d2
	move.b	$ADC(a5),d0
	ext.w	d0
	addq.w	#1,d0
	muls	d0,d2
	move.l	#(SEG_DS<<16)|$8DF8,d0
	moveq	#0,d1
	move.b	$2E1A(a5),d1
	bsr	radio_23ee1
	movem.l	(sp)+,d2-d3/a0-a1
	rts
	endc

; --- minimal rendering : projection (110B), time of the TrainSim (03BE) ------------------------------
m_rotate:				; d0.w = angle, a0, a1 = vectors, d1.w = yaw
	movem.l	d4-d7,-(sp)
	bsr	flight_rotate
	movem.l	(sp)+,d4-d7
	rts
; d0.w = i, a0 = vector (towards the object, frame of the camera not yet applied) : angle of an
; object of type 3 seen from the camera (0x29178).
p_view_object:
	ENTER_L 24
	move.w	d0,d4
	move.l	a0,a1			; V = -v
	lea	-12(a6),a2
	move.l	(a1)+,d0
	neg.l	d0
	move.l	d0,(a2)+
	move.l	(a1)+,d0
	neg.l	d0
	move.l	d0,(a2)+
	move.l	(a1),d0
	neg.l	d0
	move.l	d0,(a2)
	lea	-12(a6),a0
	bsr	p_spherical		; (zero vector : 0, 0 ; the original : uninitialised variables)
.a:	move.w	d1,d5			; azimuth
	move.w	d2,d6			; elevation
	moveq	#OBJ63,d0
	bsr	F_27ae2
	moveq	#OBJ63,d0
	move.w	d5,d1
	neg.w	d1
	moveq	#1,d2
	bsr	p_rotate_object
	moveq	#OBJ63,d0
	move.w	d6,d1
	neg.w	d1
	moveq	#0,d2
	bsr	p_rotate_object
	lea	CAMERA_TOP(a5),a0
	lea	O_RIGHT+12*OBJ63(a5),a1
	bsr	m_scal
	move.l	d0,-24(a6)
	lea	CAMERA_TOP(a5),a0
	lea	O_TOP+12*OBJ63(a5),a1
	bsr	m_scal
	move.l	d0,-20(a6)
	clr.l	-16(a6)
	lea	-24(a6),a0
	bsr	m_norm
	move.l	-20(a6),d0
	bsr	m_acos
	ext.l	d0
	divs.w	#360,d0
	swap	d0			; remainder
	tst.l	-24(a6)
	bmi	.b
	neg.w	d0
	add.w	#360,d0
.b:	OWS	$beb2,d4,d0,d1
	OWS	$b8f6,d4,#$ff,d1
	LEAVE_L
; d0.w = i, a0 = vector (camera -> object, world) : view of a ship (0x29246) : image BB02,
; flags B7CA, angle BEB2 ; type 13 : not modelled.
F_29246:
	ENTER_L 72
	move.w	d0,d4
	lea	-12(a6),a1		; V = -v
	moveq	#3-1,d1
.n:	move.l	(a0)+,d0
	neg.l	d0
	move.l	d0,(a1)+
	dbra	d1,.n
	lea	$c74(a5),a0		; A, B, C
	lea	-24(a6),a1
	bsr	v_copy
	lea	$c80(a5),a0
	lea	-36(a6),a1
	bsr	v_copy
	lea	$c8c(a5),a0
	lea	-48(a6),a1
	bsr	v_copy
	lea	-12(a6),a0
	bsr	p_spherical		; (zero vector : 0, 0 ; the original : uninitialised variables)
.a:	move.w	d2,d6			; elevation
	move.w	d1,d0			; yaw -azimuth : A, C
	neg.w	d0
	moveq	#1,d1
	lea	-24(a6),a0
	lea	-48(a6),a1
	bsr	m_rotate
	move.w	d6,d0			; pitch -elevation : B, C
	neg.w	d0
	moveq	#0,d1
	lea	-36(a6),a0
	lea	-48(a6),a1
	bsr	m_rotate
	lea	-36(a6),a0
	bsr	m_norm
	lea	-48(a6),a0
	bsr	m_norm
	move.w	d4,d0			; w1 = C in the frame of i
	lea	-48(a6),a0
	lea	-60(a6),a1
	bsr	v_frame
	move.w	d4,d0			; w2 = top of the camera in the frame of i
	lea	CAMERA_TOP(a5),a0
	lea	-72(a6),a1
	bsr	v_frame
	lea	-60(a6),a0
	bsr	p_spherical		; (zero vector : 0, 0 ; the original : uninitialised variables)
.b:	move.w	d2,d0			; elevation band
	ext.l	d0
	divs.w	#30,d0
	move.w	d0,d6
	addq.w	#3,d6
	swap	d0
	cmp.w	#15,d0
	ble	.b1
	addq.w	#1,d6
	cmp.w	#6,d6
	ble	.b3
	moveq	#6,d6
	bra	.b3
.b1:	cmp.w	#-15,d0
	bge	.b3
	subq.w	#1,d6
	bpl	.b3
	moveq	#0,d6
.b3:	move.w	d1,d0			; direction
	ext.l	d0
	divs.w	#30,d0
	move.w	d0,d7
	swap	d0
	move.w	d0,d3			; remainder
	moveq	#12,d0
	sub.w	d7,d0
	ext.l	d0
	divs.w	#12,d0
	swap	d0
	move.w	d0,d7			; direction
	cmp.w	#15,d3
	ble	.d1
	add.w	#11,d7
	bra	.d2
.d1:	cmp.w	#-15,d3
	bge	.d3
	addq.w	#1,d7
.d2:	ext.l	d7
	divs.w	#12,d7
	swap	d7
.d3:	moveq	#0,d5			; view
	tst.w	d6
	beq	.e
	moveq	#$3d,d5
	cmp.w	#6,d6
	beq	.e
	move.w	d6,d5
	subq.w	#1,d5
	mulu.w	#12,d5
	add.w	d7,d5
	addq.w	#1,d5
.e:	move.w	d5,d0			; angle : tables of the views 9F5A / A242
	mulu.w	#12,d0
	lea	-72(a6),a0
	lea	$9f5a(a5,d0.l),a1
	bsr	m_scal
	move.l	d0,-24(a6)		; (A no longer useful)
	move.w	d5,d0
	mulu.w	#12,d0
	lea	-72(a6),a0
	lea	$a242(a5,d0.l),a1
	bsr	m_scal
	move.l	d0,-20(a6)
	clr.l	-16(a6)
	lea	-24(a6),a0
	bsr	m_norm
	move.l	-20(a6),d0
	bsr	m_acos
	move.w	d0,d6			; angle
	tst.l	-24(a6)
	bmi	.g
	neg.w	d6
	add.w	#360,d6
.g:	OW	O_TYPE,d4,d7		; t
	cmp.w	#11,d7
	beq	.g1
	OW	O_CLASS,d4,d0
	cmp.w	#$1b,d0
	beq	.g1
	cmp.w	#$15,d0
	bne	.h
	add.w	#$7c,d5
	bra	.h
.g1:	add.w	#$3e,d5
.h:	move.b	$4174(a5,d5.w),d3	; image
	ext.w	d3
	bne	.h1
	add.w	#$5a,d6
.h1:	cmp.w	#$24,d3
	bne	.h2
	cmp.w	#11,d7
	beq	.h2
	sub.w	#$5a,d6
.h2:	move.b	$422e(a5,d5.w),d0
	ext.w	d0
	lsl.w	#4,d0
	OWS	O_B7CA,d4,d0,d1
	move.w	d6,d0
	ext.l	d0
	divs.w	#360,d0
	swap	d0
	tst.w	d0
	bpl	.h3
	add.w	#360,d0
.h3:	OWS	O_BEB2,d4,d0,d1
	cmp.w	#13,d7
	bne	.i
	move.w	d4,d0
	move.w	d3,d1
	bsr	images_type13
	LEAVE_L
.i:	OWS	O_IMAGE,d4,d3,d1
	LEAVE_L

; d0.w = i, d1.w = image : big ship (0x294c0) : when its image changes (BFE0), pointer of the
; new one (C754 + 4 i) taken from the cache of its class (D94 + 0x94 k, k : place C13A + 0xD k of the
; class, 1 or 2), or read from file 0x16 + class ; memory, screen : outside the model.
images_type13:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OW	O_CLASS,d4,d6
	OW	O_BFE0,d4,d0
	cmp.w	d5,d0
	beq	.f
	moveq	#1,d2			; k
.k:	move.w	d2,d0
	mulu.w	#$d,d0
	move.b	$c13a(a5,d0.l),d0
	ext.w	d0
	cmp.w	d6,d0
	beq	.kf
	addq.w	#1,d2
	cmp.w	#3,d2
	blt	.k
.kf:	OWS	O_IMAGE,d4,#0,d0
	OWS	O_BFE0,d4,d5,d0
	move.w	d4,d1
	lsl.w	#2,d1
	tst.w	$a812(a5)
	beq	.p
	move.b	O_C754(a5,d1.w),d0	; (0x9a66 : paged pointer ?)
	and.b	#$c0,d0
	cmp.b	#$c0,d0
	beq	.p
	move.l	#$5363,d0
	bsr	call_display
.p:	clr.l	O_C754(a5,d1.w)		; (0x70c4 : memory freed)
	mulu.w	#$94,d2
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	d0,d2
	add.w	#$d94,d2
	and.l	#$ffff,d2
	move.l	(a5,d2.l),d0
	bne	.m
	tst.w	$a812(a5)
	beq	.l
	move.l	#$5363,d0
	bsr	call_display
.l:	move.w	d6,d0
	add.w	#$16,d0
	move.b	d0,$914a(a5)
	handle_l	d0,d5,d2
	move.l	d2,d0
.m:	move.l	d0,O_C754(a5,d1.w)
	move.l	#$5386,d0
	bsr	call_display
.f:	movem.l	(sp)+,d4-d6
	rts
; Projection of the objects 0-60 (0x28d7b) : CE9A (frame of the camera), ACC4 / AD44 (screen ; 0x8001 :
; not drawn), B862 (depth ; C8C2 : the previous one), B8F6 (scale) ; views of the types 3, 4,
; 11-13. Start : locking of the cockpit's target (0x23aa2, hook).
F_28d7b:
	ifd	DSP_GEOM
	tst.b	dsp_geom
	bne	F_28d7b_dsp
	endc
	ENTER_L 20
	move.w	#-1,$662a(a5)
	move.l	#$23aa2,d0
	bsr	call_display
	move.w	$3be0(a5),d7
	asr.w	#1,d7			; l2 (half width of the view)
	moveq	#0,d4			; i
.s:	OW	O_TYPE,d4,d5		; t
	tst.w	d5
	beq	.n
	cmp.w	#7,d5
	beq	.n
	cmp.w	$7a6(a5),d4
	beq	.n
	move.w	d4,d6
	add.w	d6,d6			; (word index)
	move.w	$b862(a5,d6.w),$c8c2(a5,d6.w)
	clr.w	$b862(a5,d6.w)
	cmp.w	#1,d5
	beq	.cache
	OV	O_POS,d4,a0,d0		; v (-12) : position, minus the camera (ac9e) except types 2, 3
	cmp.w	#2,d5			; (v_copy, v_minus of the original, written in place)
	beq.s	.v0
	cmp.w	#3,d5
	beq.s	.v0
	lea	$ac9e(a5),a1
	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,-12(a6)
	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,-8(a6)
	move.l	(a0),d0
	sub.l	(a1),d0
	move.l	d0,-4(a6)
	bra.s	.v
.v0:	move.l	(a0)+,-12(a6)
	move.l	(a0)+,-8(a6)
	move.l	(a0),-4(a6)
.v:	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,a2			; d
	move.w	$c42a(a5),d0
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,a3			; lim
	cmp.l	a2,d0
	bgt	.cache
	cmp.w	#4,d5
	bne	.c
	cmp.l	#$57800,a2
	bgt	.cache
.c:	OV	G_CAMERA,d4,a4,d0	; frame of the camera
	moveq	#CAMERA_OBJECT,d0
	lea	-12(a6),a0
	move.l	a4,a1
	bsr	v_frame
	cmp.l	8(a4),a3
	bgt	.cache
	move.l	8(a4),d0
	move.l	a2,d1
	bsr	m_fdiv
	cmp.l	#$94,d0
	blt	.cache
	move.w	O_RADIUS(a5,d6.w),d0	; r
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-16(a6)
	cmp.l	a2,d0
	blt	.r
	addq.l	#1,d0
	move.l	d0,a2
.r:	cmp.w	#5,d5
	blt	.p
	move.w	d7,d0			; scale
	ext.l	d0
	swap	d0
	clr.w	d0
	move.l	a2,d1
	sub.l	-16(a6),d1
	bsr	m_fdiv
	moveq	#0,d1
	move.w	O_SIZE(a5,d6.w),d1
	bsr	m_fmul
	asr.l	#8,d0
	cmp.w	#$2000,d0
	ble	.e1
	move.w	#$2000,d0
.e1:	tst.w	d0
	bpl	.e2
	moveq	#0,d0
.e2:	move.w	d0,$b8f6(a5,d6.w)
	cmp.w	#4,d0
	bls	.cache
.p:	move.l	a2,d0			; depth, position on screen
	asr.l	#8,d0
	move.w	d0,$b862(a5,d6.w)
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-20(a6)
	move.l	(a4),d1
	bsr	m_fmul
	move.l	8(a4),d1
	bsr	m_fdiv
	asr.l	#8,d0
	move.w	d0,O_SCREEN_X(a5,d6.w)
	move.l	-20(a6),d0
	move.l	4(a4),d1
	bsr	m_fmul
	move.l	8(a4),d1
	bsr	m_fdiv
	asr.l	#8,d0
	move.w	d0,$ad44(a5,d6.w)
	cmp.w	#3,d5			; views
	bne	.t4
	cmp.w	#$ff,$b8f6(a5,d6.w)
	bne	.n
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	p_view_object
	bra	.n
.t4:	cmp.w	#4,d5
	bne	.t11
	move.w	$c42a(a5),d0		; image of a fragment according to the distance
	ext.l	d0
	asl.l	#8,d0
	move.l	a2,d1
	bsr	m_fdiv
	move.l	#$900,d1
	bsr	m_fmul
	asr.l	#8,d0
	cmp.w	#3,d0
	ble	.t4a
	moveq	#3,d0
.t4a:	moveq	#3,d1
	sub.w	d0,d1
	lsl.w	#2,d1
	move.w	O_BEB2(a5,d6.w),d0
	and.w	#$10,d0
	add.w	d1,d0
	move.w	O_BB8E(a5,d6.w),d1
	add.w	G_STEP(a5),d1
	and.w	#3,d1
	add.w	d1,d0
	move.w	d0,O_IMAGE(a5,d6.w)
	bra	.n
.t11:	cmp.w	#11,d5
	blt	.n
	cmp.w	#13,d5
	bgt	.n
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_29246
	bra	.n
.cache:	move.w	#NO_SCREEN,O_SCREEN_X(a5,d6.w)
.n:	addq.w	#1,d4
	cmp.w	#$3d,d4
	blt	.s
	LEAVE_L
;
	ifd	DSP_GEOM
; F_28d7b with the projection on the DSP (command 7 of geom.a56, docs/dsp_geometry.md) : pass A
; (object by object, same tests as the original) : type, v, radius, size sent ; pass B (in
; the order of the objects, interleaved with A as soon as a result has arrived) : all the writes of
; the original, in the same order (F_29246 and p_view_object only write into object i and object
; 63 : the entries of the following objects, read earlier by pass A, are the same).
; Entry of the list : i, type, on the DSP (0 : type 1, hidden), 0, v (3 longs).
PL_T	equ	20
; wait for bit \1 of the host port ; -DDG_DIAG (real machine) : after DG_LIMIT polls without it, an
; illegal instruction (ex_trap : "Exception 4, PC" of the wait that failed, on the desktop)
DG_WAIT	macro
.\@:	btst	#\1,HOST_ISR.w
	ifd	DG_DIAG
	bne.s	.o\@
	subq.l	#1,dg_cnt
	bne.s	.\@
	move.l	$ffffa200.w,dg_regs	; ("address" of the message : the DSP's PC (host command, 16 bits),
	move.b	d4,dg_regs+3		;  ISR, d4.b : the object in dg_object)
	bsr	dg_hcmd
	move.w	dg_pc+2,dg_regs
	illegal
.o\@:	move.l	#DG_LIMIT,dg_cnt
	else
	beq.s	.\@
	endc
	endm
	ifd	DG_DIAG
; host command (CVR $92 : geom.a56 hcmd) : the DSP sends the PC of the code it was running -> dg_pc (-1 : none)
dg_hcmd:
	movem.l	d0-d2,-(sp)
	move.l	#-1,dg_pc
.e:	btst	#0,$ffffa202.w
	beq.s	.g
	move.l	$ffffa204.w,d0
	bra.s	.e
.g:	move.b	#$92,$ffffa201.w
	move.l	#300000,d2
.w:	btst	#0,$ffffa202.w
	bne.s	.o
	subq.l	#1,d2
	bne.s	.w
	bra.s	.f
.o:	move.l	$ffffa204.w,d0
	and.l	#$ffffff,d0
	move.l	d0,dg_pc
	moveq	#7-1,d1			; (the 7 other words : not shown)
.r:	move.l	#300000,d2
.w2:	btst	#0,$ffffa202.w
	bne.s	.o2
	subq.l	#1,d2
	bne.s	.w2
	bra.s	.f
.o2:	move.l	$ffffa204.w,d0
	dbra	d1,.r
.f:	movem.l	(sp)+,d0-d2
	rts
	section	bss
dg_pc:		ds.l	1
	section	text
DG_LIMIT	equ	3000000		; (~2 s of polls)
	section	data
dg_cnt:		dc.l	DG_LIMIT
dg_regs:	dc.l	0
dg_nread:	dc.l	0
	section	text
	endc
DGE	macro
	DG_WAIT	1
	move.l	d0,HOST_DATA.w
	endm
DGL	macro
	DG_WAIT	0
	move.l	HOST_DATA.w,\1
	ifd	DG_DIAG
	addq.l	#1,dg_nread
	endc
	endm
F_28d7b_dsp:
	ENTER_L 0
	move.w	#-1,$662a(a5)
	move.l	#$23aa2,d0
	bsr	call_display
	move.w	$3be0(a5),d7
	asr.w	#1,d7			; l2 (half width of the view)
	moveq	#7,d0			; turn : LIM, K, L16, axes of the camera
	bsr	dg_write
	move.w	$c42a(a5),d0
	ext.l	d0
	asl.l	#8,d0
	bsr	dg_write32
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	bsr	dg_write32
	move.w	d7,d0
	ext.l	d0
	swap	d0
	clr.w	d0
	bsr	dg_write32
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a0
	bsr	dg_write_v
	lea	O_TOP+12*CAMERA_OBJECT(a5),a0
	bsr	dg_write_v
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	bsr	dg_write_v
	lea	pl_list,a3		; a3 : write, a4 : read (pass B)
	move.l	a3,a4
	moveq	#0,d4			; i
.s:	OW	O_TYPE,d4,d5		; t
	tst.w	d5
	beq	.n
	cmp.w	#7,d5
	beq	.n
	cmp.w	$7a6(a5),d4
	beq	.n
	move.w	d4,(a3)
	move.w	d5,2(a3)
	clr.l	4(a3)
	cmp.w	#1,d5
	beq	.e
	move.w	#1,4(a3)
	move.w	d4,d6			; object (packed) : type << 16 | size, low 24 bits of v0,
	add.w	d6,d6			;  v1, v2, their high bytes, radius
	moveq	#0,d0
	move.w	d5,d0
	swap	d0
	move.w	O_SIZE(a5,d6.w),d0
	DGE
	OV	O_POS,d4,a0,d0		; v : position, minus the camera (ac9e) except types 2, 3
	cmp.w	#2,d5
	beq	.v0
	cmp.w	#3,d5
	beq	.v0
	lea	$ac9e(a5),a2
	move.l	(a0)+,d1
	sub.l	(a2)+,d1
	move.l	(a0)+,d2
	sub.l	(a2)+,d2
	move.l	(a0),d3
	sub.l	(a2),d3
	bra	.v
.v0:	movem.l	(a0),d1-d3
.v:	movem.l	d1-d3,8(a3)
	move.l	d1,d0			; (the port only takes the low 24 bits)
	DGE
	move.l	d2,d0
	DGE
	move.l	d3,d0
	DGE
	moveq	#0,d0
	move.b	8(a3),d0
	lsl.w	#8,d0
	move.b	12(a3),d0
	lsl.l	#8,d0
	move.b	16(a3),d0
	DGE
	move.w	O_RADIUS(a5,d6.w),d0
	ext.l	d0
	DGE
.e:	lea	PL_T(a3),a3
.b:	cmp.l	a3,a4			; pass B of the objects whose result is there
	beq	.n
	tst.w	4(a4)
	beq	.b1
	btst	#0,HOST_ISR.w
	beq	.n
.b1:	bsr	dg_object
	lea	PL_T(a4),a4
	bra	.b
.n:	addq.w	#1,d4
	cmp.w	#$3d,d4
	blt	.s
	moveq	#-1,d0			; end of the turn
	DGE
.r:	cmp.l	a3,a4			; pass B of the last ones
	beq	.f
	bsr	dg_object
	lea	PL_T(a4),a4
	bra	.r
.f:	LEAVE_L

; pass B of entry a4 (result of the DSP read if it went there). Keeps d4-d7/a2-a4.
; Answer : state | scale << 8 ; frame : low 24 bits of each value, then their high bytes ;
; visible : depth << 8 | x >> 8, (x & $ff) << 16 | y ; fragment : its word.
dg_object:
	movem.l	d4-d7,-(sp)
	move.w	(a4),d4			; i
	move.w	2(a4),d5		; t
	move.w	d4,d6
	add.w	d6,d6
	move.w	$b862(a5,d6.w),$c8c2(a5,d6.w)
	clr.w	$b862(a5,d6.w)
	tst.w	4(a4)
	beq	.cache			; (type 1)
	DGL	d7			; state
	btst	#1,d7			; frame of the camera
	beq	.a
	DGL	d1
	DGL	d2
	DGL	d3
	DGL	d0
	rol.l	#8,d3			; high byte (bits 24-31 read : anything) replaced
	move.b	d0,d3
	ror.l	#8,d3
	lsr.l	#8,d0
	rol.l	#8,d2
	move.b	d0,d2
	ror.l	#8,d2
	lsr.l	#8,d0
	rol.l	#8,d1
	move.b	d0,d1
	ror.l	#8,d1
	move.w	d6,a0			; G_CAMERA + 12 i
	add.w	d6,a0
	add.w	d6,a0
	add.l	a0,a0
	lea	G_CAMERA(a5,a0.l),a0
	movem.l	d1-d3,(a0)
.a:	btst	#2,d7			; scale
	beq	.b
	move.l	d7,d0
	lsr.l	#8,d0
	move.w	d0,$b8f6(a5,d6.w)
.b:	btst	#0,d7
	beq	.cache
	DGL	d1			; depth, position on screen
	DGL	d2
	move.l	d1,d0
	lsr.l	#8,d0
	move.w	d0,$b862(a5,d6.w)
	move.b	d1,d0
	lsl.w	#8,d0
	swap	d2
	move.b	d2,d0
	swap	d2
	move.w	d0,O_SCREEN_X(a5,d6.w)
	move.w	d2,$ad44(a5,d6.w)
	cmp.w	#3,d5			; views
	bne	.t4
	cmp.w	#$ff,$b8f6(a5,d6.w)
	bne	.f
	move.w	d4,d0
	lea	8(a4),a0
	bsr	p_view_object
	bra	.f
.t4:	cmp.w	#4,d5
	bne	.t11
	DGL	d0			; image of a fragment according to the distance
	cmp.w	#3,d0
	ble	.t4a
	moveq	#3,d0
.t4a:	moveq	#3,d1
	sub.w	d0,d1
	lsl.w	#2,d1
	move.w	O_BEB2(a5,d6.w),d0
	and.w	#$10,d0
	add.w	d1,d0
	move.w	O_BB8E(a5,d6.w),d1
	add.w	G_STEP(a5),d1
	and.w	#3,d1
	add.w	d1,d0
	move.w	d0,O_IMAGE(a5,d6.w)
	bra	.f
.t11:	cmp.w	#11,d5
	blt	.f
	cmp.w	#13,d5
	bgt	.f
	move.w	d4,d0
	lea	8(a4),a0
	bsr	F_29246
	bra	.f
.cache:	move.w	#NO_SCREEN,O_SCREEN_X(a5,d6.w)
.f:	movem.l	(sp)+,d4-d7
	rts

; host port of the DSP (the 68030 waits : interrupts of the DSP on its side) ; DGE : d0 sent (low 24
; bits), DGL : word received -> \1 (bits 24-31 anything), in place
HOST_ISR	equ	$ffffa202	; bit 0 word received, bit 1 transmitter free
HOST_DATA	equ	$ffffa204	; (long : bytes 1-3 = the 24-bit word)
dg_write:
	DG_WAIT	1
	move.l	d0,HOST_DATA.w
	rts
dg_write32:				; bits 24-31 (sign extended), then 0-23
	move.l	d0,-(sp)
	asr.l	#8,d0
	asr.l	#8,d0
	asr.l	#8,d0
	bsr.s	dg_write
	move.l	(sp)+,d0
	and.l	#$ffffff,d0
	bra.s	dg_write
dg_write_v:				; vector a0 (3 longs)
	move.l	(a0)+,d0
	bsr.s	dg_write32
	move.l	(a0)+,d0
	bsr.s	dg_write32
	move.l	(a0),d0
	bra.s	dg_write32
dg_read:
	DG_WAIT	0
	move.l	HOST_DATA.w,d0
	ifd	DG_DIAG
	addq.l	#1,dg_nread
	endc
	and.l	#$ffffff,d0
	rts
dg_lire32:
	move.l	d1,-(sp)
	bsr.s	dg_read
	move.l	d0,d1
	lsl.l	#8,d1
	lsl.l	#8,d1
	lsl.l	#8,d1
	bsr.s	dg_read
	or.l	d1,d0
	move.l	(sp)+,d1
	rts
	endc

; Shaking of the screen (0x556c).
F_556c:
	tst.w	$9efc(a5)
	beq	.f
	move.w	$80f8(a5),d0
	cmp.w	#9,d0
	beq	.a
	cmp.w	#$d,d0
	bne	.b
.a:	move.l	#$7a5e,d0
	bsr	call_display
	move.w	#1,$b4(a5)
	clr.w	$9efc(a5)
	rts
.b:	cmp.w	#$13,d0
	bne	.f
	subq.w	#4,$9efc(a5)
	move.l	#$9efc,disp_arg		; (for the display : components 9EFC, colour 191 : the view's
	move.w	#191,disp_col		;  background, red after an impact)
	move.l	#$7a46,d0
	bra	call_display
.f:	rts
; Rendering, one frame in [B2] (0x6b06) -> d0 = 1 if the frame is rendered.
F_6b06:
	bsr	F_556c
	subq.w	#1,$b0(a5)
	tst.w	$b0(a5)
	bgt	.non
	move.w	$b2(a5),$b0(a5)
	addq.w	#1,$c752(a5)
	bsr	F_28d7b
	bsr	F_2a9a6
	lea	.disp_tab(pc),a0
.a:	move.l	(a0)+,d0
	beq	.b
	move.l	a0,-(sp)
	bsr	call_display
	move.l	(sp)+,a0
	bra	.a
.b:	tst.w	$6624(a5)
	bne	.aye
	move.l	#$23c9e,d0
	bsr	call_display
.aye:	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
.disp_tab:	dc.l	$2f8ea,$2fab7,$8818,$8939,0	; flames, sorting, drawing

; --- scenery following the camera (objects 0x22-0x30) ------------------------------------------------
B_POINT		equ	$be1a		; reference point of the image (B856 : the previous one)
RIGHT63	equ	O_RIGHT+12*$3f	; axes of work object 63
HAUT63		equ	O_TOP+12*$3f
AVANT63		equ	O_FRONT+12*$3f

; d0.w = s, a0 = point p, d1.w = d, d2.l = r2, d3.l = r1 : scenery object s (class 0x3B) at
; p + d x front + r2 x right + r1 x top of the camera, + AC9E ; random speed and angle
; (0x2a78b).
F_2a78b:
	ENTER_L 12
	move.w	d0,d4
	move.w	d1,d5
	move.l	d2,d6
	move.l	d3,d7
	lea	-12(a6),a1
	bsr	v_copy
	move.w	d4,d0
	moveq	#$3b,d1
	moveq	#-1,d2
	bsr	F_2cacc
	lea	-12(a6),a0
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a1
	move.w	d5,d0
	ext.l	d0
	asl.l	#8,d0
	bsr	v_add_times
	lea	-12(a6),a0
	lea	O_RIGHT+12*CAMERA_OBJECT(a5),a1
	move.l	d6,d0
	bsr	v_add_times
	lea	-12(a6),a0
	lea	O_TOP+12*CAMERA_OBJECT(a5),a1
	move.l	d7,d0
	bsr	v_add_times
	OV	O_POS,d4,a1,d0
	lea	-12(a6),a0
	bsr	v_copy
	lea	$ac9e(a5),a0
	bsr	v_plus
	OV	O_SPEED,d4,a0,d0
	moveq	#2,d0
	bsr	vector_random
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d6			; a
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	moveq	#1,d1
	sub.w	d0,d1			; 1 - b
	bpl	.p
	moveq	#0,d1
.p:	lsl.w	#4,d1
	add.w	d6,d1
	OWS	$beb2,d4,d1,d0
	LEAVE_L
; Distant object s (type 2) in a random direction : axes of the camera copied into object
; 63, turned by 914E (pitch) then 914C (yaw) when pitch is true (d0 = 1), else in
; the reverse order ; position = front x 0x3A9800, random image.
p_far:
	movem.l	d4-d5,-(sp)
	move.w	d1,d4			; s
	move.w	d0,d5
	beq	.l
	move.w	$914e(a5),d0
	lea	HAUT63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#0,d1
	bsr	m_rotate
	move.w	$914c(a5),d0
	lea	RIGHT63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#1,d1
	bsr	m_rotate
	bra	.p
.l:	move.w	$914c(a5),d0
	lea	RIGHT63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#1,d1
	bsr	m_rotate
	move.w	$914e(a5),d0
	lea	HAUT63(a5),a0
	lea	AVANT63(a5),a1
	moveq	#0,d1
	bsr	m_rotate
.p:	OV	O_POS,d4,a1,d0
	lea	AVANT63(a5),a0
	bsr	v_copy
	move.l	a1,a0
	move.l	#$3a9800,d0
	bsr	v_times
	moveq	#5,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	#$20,d0
	OWS	$bb02,d4,d0,d1
	movem.l	(sp)+,d4-d5
	rts
; Scenery at the start of a view (0x2a893) : objects 0x22-0x29 around point C9F (0x2a78b, random
; distance and offsets), 0x2A-0x30 (type 2) far away.
F_2a893:
	ENTER_L 12
	lea	$c9f(a5),a0
	lea	-12(a6),a1
	bsr	v_copy
	ifd	PERF_DUST
	moveq	#$26,d4			; (4 of the 8 places of the dust)
	else
	moveq	#$22,d4
	endc
.a:	move.w	#$578,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d5			; d
	bsr	F_44de3
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,d7			; r1
	move.w	d5,d0
	bsr	F_44de3
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,d2			; r2
	move.l	d7,d3
	move.w	d5,d1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_2a78b
	addq.w	#1,d4
	cmp.w	#$2a,d4
	blt	.a
.b:	OWS	O_TYPE,d4,#2,d0
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914e(a5)
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914c(a5)
	moveq	#CAMERA_OBJECT,d0
	moveq	#$3f,d1
	bsr	F_27bc4
	moveq	#0,d0			; (yaw then pitch)
	move.w	d4,d1
	bsr	p_far
	addq.w	#1,d4
	cmp.w	#$31,d4
	blt	.b
	LEAVE_L
; Scenery following the camera, at each rendered frame (0x2a9a6) : the first object 0x22-0x30 gone
; off the screen is put back, only one per call. Type 2 : far away on the side the player turns to (BF42,
; BD9A) ; type 4 (dust) : ahead of the camera, two chances in eight. An object of type 0, 9
; or 0x21 becomes scenery again (0x3B).
F_2a9a6:
	ENTER_L 24
	lea	B_POINT(a5),a0
	lea	$b856(a5),a1
	bsr	v_copy
	lea	O_FRONT+12*CAMERA_OBJECT(a5),a0
	lea	B_POINT(a5),a1
	bsr	v_copy
	move.l	a1,a0
	move.l	#$c800,d0
	bsr	v_times
	lea	B_POINT(a5),a0
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a1
	move.l	#$1400,d0
	bsr	v_add_times
	lea	B_POINT(a5),a0		; rel = point - previous
	lea	-12(a6),a1
	bsr	v_copy
	lea	$b856(a5),a0
	bsr	v_minus
	ifd	PERF_DUST
	moveq	#$26,d4			; (4 of the 8 places of the dust)
	else
	moveq	#$22,d4
	endc
.s:	OW	O_SCREEN_X,d4,d0
	cmp.w	#NO_SCREEN,d0
	bne	.n
	moveq	#7,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d5			; di
	tst.w	$c362(a5)		; (asteroid area : the dust fades out, 0x48f22)
	beq.s	.z
	cmp.w	#$2a,d4
	bge	.t
	move.w	d4,d0
	bsr	F_48f22
	bra	.t
.z:	OW	O_TYPE,d4,d0
	beq	.d
	cmp.w	#9,d0
	beq	.d
	cmp.w	#$21,d0
	bne	.t
.d:	move.w	d4,d0
	moveq	#$3b,d1
	moveq	#-1,d2
	bsr	F_2cacc
	moveq	#0,d5
.t:	OW	O_TYPE,d4,d0
	cmp.w	#2,d0
	bne	.t4
	tst.w	d5
	bne	.n
	move.w	$bf42(a5),d0
	or.w	$bd9a(a5),d0
	beq	.n
	moveq	#CAMERA_OBJECT,d0
	moveq	#$3f,d1
	bsr	F_27bc4
	move.w	$bf42(a5),d0
	beq	.l
	moveq	#45,d1
	tst.w	d0
	bpl	.l1
	moveq	#-45,d1
.l1:	move.w	d1,$914e(a5)
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914c(a5)
.l:	tst.w	$bd9a(a5)
	beq	.r
	tst.w	$bf42(a5)
	beq	.l2
	moveq	#1,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	beq	.r
.l2:	moveq	#45,d1
	tst.w	$bd9a(a5)
	bpl	.l3
	moveq	#-45,d1
.l3:	move.w	d1,$914c(a5)
	moveq	#45,d0
	bsr	F_44de3
	move.w	d0,$914e(a5)
.r:	moveq	#1,d0			; (pitch then yaw)
	move.w	d4,d1
	bsr	p_far
	bra	.f
.t4:	cmp.w	#4,d0
	bne	.n
	cmp.w	#2,d5
	bge	.n
	moveq	#CAMERA_OBJECT,d0	; v = speed of the camera on its axes x 0xA00
	lea	O_SPEED+12*CAMERA_OBJECT(a5),a0
	lea	-24(a6),a1
	bsr	v_frame
	lea	-24(a6),a0
	move.l	#$a00,d0
	bsr	v_times
	move.l	-16(a6),d6		; z
	bmi	.zn
	move.l	d6,d0
	asr.l	#8,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	d0,d0
	move.w	$c42a(a5),d5
	add.w	d5,d5
	add.w	d0,d5
	move.w	#$15e,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	d0,d5			; d
	bra	.dd
.zn:	moveq	#$28,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	$c42a(a5),d5
	add.w	d0,d5
.dd:	move.w	d5,d0
	lsr.w	#1,d0
	bsr	F_44de3
	move.w	d0,d7			; a
	move.w	d5,d0
	lsr.w	#1,d0
	bsr	F_44de3			; b
	moveq	#9,d1
	tst.l	d6
	ble	.k
	moveq	#8,d1
.k:	ext.l	d0
	asl.l	d1,d0
	add.l	-20(a6),d0
	move.l	d0,d3			; r1 = (b << k) + v[1]
	move.w	d7,d0
	ext.l	d0
	asl.l	d1,d0
	add.l	-24(a6),d0
	move.l	d0,d2			; r2 = (a << k) + v[0]
	move.w	d5,d1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_2a78b
	bra	.f
.n:	addq.w	#1,d4
	cmp.w	#$31,d4
	blt	.s
.f:	tst.w	$c362(a5)		; (asteroid area : the field follows, 0x490b7)
	beq.s	.f2
	bsr	F_490b7
.f2:	LEAVE_L

; TrainSim (0x6bfa) : time - 1 and one point per rendered frame, end at 0 ; pause between the waves :
; display only.
F_6bfa:
	tst.w	G_TRAINSIM(a5)
	beq	.f
	move.l	#$d820,d0
	bsr	call_display
	move.l	#$6bae,d0
	bsr	call_display
	tst.w	$c4(a5)
	ble	.t
	move.l	#$2746,d0
	bsr	call_display
	move.l	#$d83e,d0
	bsr	call_display
	move.l	#$109b2,d0
	bra	call_display
.t:	addq.l	#1,$9d98(a5)
	subq.w	#1,$9d96(a5)
	tst.w	$9d96(a5)
	bgt	.f
	move.w	#4,$ae(a5)
.f:	rts
; End of a loop turn (0x6ca0) : rendering ; TrainSim : time, pause between the waves (C4).
F_6ca0:
	bsr	F_6b06
	tst.w	d0
	beq	.f
	move.l	#$221e2,d0
	bsr	call_display
	bsr	F_6bfa
	move.l	#$23dcc,d0
	bsr	call_display
	move.l	#$53bb,d0
	bsr	call_display
	tst.w	$6624(a5)
	bne	.a
	move.l	#$23de7,d0
	bsr	call_display
.a:	tst.w	G_TRAINSIM(a5)
	beq	.b
	move.l	#$7a76,d0
	bsr	call_display
	tst.w	$c4(a5)
	beq	.b
	subq.w	#1,$c4(a5)
	bne	.b
	lea	O_POS(a5),a0		; end of the pause : player brought back to the centre if he is far
	bsr	m_long
	cmp.l	#$271000,d0
	ble	.c
	lea	O_POS(a5),a0
	bsr	v_zero
.c:	move.l	$9d9c(a5),d0
	add.l	d0,$9d98(a5)
	cmp.w	#-1,$660b(a5)
	bne	.d
	move.w	#1,$ae(a5)
	bra	.e
.d:	addq.w	#1,$307b(a5)
.e:	move.l	#$7a5e,d0
	bsr	call_display
.b:	tst.w	$b4(a5)
	beq	.g
	clr.w	$b4(a5)
	move.l	#$7a5e,d0
	bra.s	.h
.g:	move.l	#$8897,d0
.h:	bsr	call_display
	moveq	#1,d0			; (-> d0 = 1 : a frame rendered)
.f:	rts
; A turn of the flight loop (0x6ec3) -> d0.l = AE. The navigation map asked by the commands (key N :
; map_request) : at once, the caller plays the map then loop_turn_rest.
loop_turn:
	bsr	F_6347
	cmp.w	#-1,d0
	bne.s	.a
	move.w	#5,$ae(a5)
	bra.s	lt_f
.a:	tst.b	map_request
	bne.s	lt_f
loop_turn_rest:				; (the turn after the commands : step, rendering, cockpit)
	tst.w	$ae(a5)
	bne.s	lt_f
	bsr	F_5515
	bsr	F_6ca0
	move.l	#$24bba,d0
	bsr	call_display
lt_f:	move.w	$ae(a5),d0
	ext.l	d0
	rts

	section	bss
dsp_geom:	ds.b	1		; 1 : projection on the DSP (F_28d7b_dsp)
	even
	ifd	DSP_GEOM
pl_list:	ds.b	62*PL_T
	endc
map_request:	ds.b	1		; key N : the navigation map to play (navmap.i)
	even
hook_entry:	ds.l	1		; input module (outside the model)
bc_ev:		ds.w	8		; event returned by the input module
bc_keyboard:	ds.b	4		; Ctrl, Alt, Shift
	section	text
