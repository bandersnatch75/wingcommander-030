; inputs.i - input module of the flight on the Falcon : hook_entry of loop.i, in the way of the
; original's module 0xcfc (disassembled : docs/analysis.md, "Input module"), with the keyboard
; and the mouse of ikbd.i. To include after ikbd.i and loop.i.
;
; Event queue (8 words : class, code, y gap, time (low word, high word), buttons, x, y),
; rebuilt at each step by ENT_PEEK (0xcfc:0x7d0, flags 0xff) :
; - a class 3 per key held (PC code, from the greatest to the smallest), except Ctrl and Alt ;
; - mouse buttons changed (0xe5a1) : class 2 (press) or 1 (release), code 1 left,
;   2 right ; position noted, then no move this step ;
; - mouse moved : class 13, code = x gap, y gap ;
; then the first event is removed (ENT_POLL), and put back at the end of the queue by ENT_D8D.
; Buttons (word 5) : bit 0 a button, bits 1-3 left, right, middle ; bit 4 double click (two
; presses within [84C0] ticks). Time : ticks at 60 Hz (clock50 x 6 / 5). Joystick (class 6,
; callbacks of 0xcfc) : not used ; port A's joypad as keys held (ent_pad) : directions = arrows, A =
; Space (fire), B = Return (missile), C = Tab (afterburner), Option = N (map), keypad 0-9 = 0-9 (radio),
; * = keypad - (slower), # = keypad + (faster), Pause = P (the pause). The joystick of port 1 (IKBD : joy1)
; likewise : directions = arrows, fire = Space (a digital stick : the keyboard's stick, held arrows, not the
; original's analog one).

ENT_FILE	equ	32		; events of the queue (16 bytes)

ent_hook:
	cmp.w	#ENT_KEYBOARD,d0
	bne.s	.p
	moveq	#0,d0			; Ctrl, Alt, Shift (0 / 1)
	tst.b	keys+$1d
	sne	d0
	and.b	#1,d0
	move.b	d0,(a0)
	tst.b	keys+$38
	sne	d0
	and.b	#1,d0
	move.b	d0,1(a0)
	tst.b	keys+$2a
	sne	d0
	tst.b	keys+$36
	sne	d1
	or.b	d1,d0
	and.b	#1,d0
	move.b	d0,2(a0)
	moveq	#0,d0
	rts
.p:	cmp.w	#ENT_PEEK,d0
	bne.s	.q
	bsr	ent_redo
	bra	ent_remove
.q:	cmp.w	#ENT_POLL,d0
	beq	ent_remove
	cmp.w	#ENT_STATE,d0
	beq	ent_state
	cmp.w	#ENT_D8D,d0
	bne.s	.c
	move.w	(a0),d0			; event of the peek, put back at the end of the queue
	move.w	2(a0),d1
	move.w	4(a0),d2
	bra	ent_post
.c:	cmp.w	#ENT_CURSOR,d0
	bne.s	.f
	move.w	d1,ent_x		; (cursor moved : the mouse is there, with no event)
	move.w	d2,ent_y
.f:	moveq	#0,d0
	rts

; Queue rebuilt (0xcfc:0x7d0) : keys, buttons, move.
ent_redo:
	movem.l	d3-d4/a0/a2,-(sp)
	bsr	clock50		; time (ticks at 60 Hz)
	mulu.l	#6,d0
	divu.l	#5,d0
	move.l	d0,ent_time
	clr.w	ent_n
	clr.w	ent_head
	clr.w	ent_queue
	move.w	ent_btn,ent_hist
	bsr	ent_pad
	moveq	#$7f,d3			; keys : PC codes from $7f to 1
	lea	pc_atari,a2
.t:	cmp.w	#$1d,d3			; (Ctrl, Alt : no event)
	beq.s	.ts
	cmp.w	#$38,d3
	beq.s	.ts
	moveq	#0,d4
	cmp.w	#$54,d3			; Atari key of the same code (up to $53)
	bcc.s	.t2
	lea	keys,a0
	move.b	(a0,d3.w),d4
.t2:	moveq	#0,d0
	move.b	(a2,d3.w),d0		; other Atari key (numeric pad...)
	beq.s	.t3
	lea	keys,a0
	or.b	(a0,d0.w),d4
.t3:	lea	ent_vk,a0		; (the joypad's keys)
	or.b	(a0,d3.w),d4
	tst.b	d4
	beq.s	.ts
	moveq	#3,d0
	move.w	d3,d1
	moveq	#0,d2
	bsr	ent_post
.ts:	subq.w	#1,d3
	bne.s	.t
	move.w	sr,-(sp)		; mouse : move accumulated by ikbd.i
	or.w	#$0700,sr
	move.w	mouse_dx,d0
	move.w	mouse_dy,d1
	clr.l	mouse_dx
	move.b	mouse_buttons,d4	; (bit 0 left, bit 1 right)
	move.w	(sp)+,sr
	add.w	ent_x,d0
	bpl.s	.x0
	moveq	#0,d0
.x0:	cmp.w	#319,d0
	ble.s	.x1
	move.w	#319,d0
.x1:	move.w	d0,ent_x
	add.w	ent_y,d1
	bpl.s	.y0
	moveq	#0,d1
.y0:	cmp.w	#199,d1
	ble.s	.y1
	move.w	#199,d1
.y1:	move.w	d1,ent_y
	moveq	#0,d0			; buttons (0xe5a1) : bits 1-3, bit 0 if one of them
	move.b	d4,d0
	add.b	d0,d0
	beq.s	.b0
	or.b	#1,d0
.b0:	and.w	#$fff0,ent_btn
	or.w	d0,ent_btn
	move.b	ent_btn_av,d3		; buttons changed -> class 2 / 1 per button
	move.b	d4,ent_btn_av
	eor.b	d4,d3
	beq.s	.dep
	move.w	ent_x,ent_px		; (position noted : no move)
	move.w	ent_y,ent_py
	moveq	#1,d1			; code : button 1, 2
.b:	lsr.b	#1,d3
	bcc.s	.bs
	moveq	#1,d0			; release
	btst	#0,d4
	beq.s	.b1
	moveq	#2,d0			; press
.b1:	moveq	#0,d2
	move.l	d1,-(sp)
	bsr	ent_post
	move.l	(sp)+,d1
.bs:	lsr.b	#1,d4
	addq.w	#1,d1
	cmp.w	#3,d1
	bne.s	.b
.dep:	move.w	ent_x,d1		; move : class 13 (code = x gap, y gap)
	sub.w	ent_px,d1
	move.w	ent_y,d2
	sub.w	ent_py,d2
	move.w	d1,d0
	or.w	d2,d0
	beq.s	.f
	move.w	ent_x,ent_px
	move.w	ent_y,ent_py
	moveq	#13,d0
	bsr	ent_post
.f:	movem.l	(sp)+,d3-d4/a0/a2
	rts

; Port A's joypad (read_pad) -> ent_vk : the keys it holds (Atari codes).
ent_pad:
	movem.l	d0-d2/a0-a1,-(sp)
	bsr	ikbd_check		; (joy1 asked again after an overrun : ikbd.i ; ent_joy reads it)
	ifd	JOY_SIM			; (test VOLJS : port 1's packets simulated, by clock50 ticks : 1500-1999 left,
	bsr	clock50			;  2000-2149 fire, 2150-2399 up + right)
	move.l	d0,d1
	moveq	#0,d0
	cmp.l	#1500,d1
	blo.s	.js
	moveq	#$04,d0
	cmp.l	#2000,d1
	blo.s	.js
	move.b	#$80,d0
	cmp.l	#2150,d1
	blo.s	.js
	moveq	#$09,d0
	cmp.l	#2400,d1
	blo.s	.js
	moveq	#0,d0
.js:	move.b	d0,joy1
	move.b	d0,$3e0.w		; (memtrace : the simulated state, ent_pad's calls)
	addq.w	#1,$3e2.w
	endc
	bsr	read_pad
	bsr	ent_joy
	ifd	JOY_SIM
	move.b	pad,$3e4.w
	move.b	pad_buttons,$3e5.w
	move.l	$C3AA(a5),$3e6.w	; (the stick : pitch, yaw ; 6609 : the key of the step)
	move.b	$6609(a5),$3ea.w
	endc
	ifd	PAD_LOG
	bsr	pl_step
	endc
	move.w	sr,-(sp)		; (what the VBLs saw since the previous step added : ep_vbl)
	or.w	#$0700,sr
	move.b	ep_pad,d0
	or.b	d0,pad
	move.b	ep_buttons,d0
	or.b	d0,pad_buttons
	move.w	ep_keys,d0
	or.w	d0,pad_keys
	clr.b	ep_pad
	clr.b	ep_buttons
	clr.w	ep_keys
	move.w	#CMD_LIFE,cmd_life	; (the VBLs go on sampling while the game reads)
	move.w	(sp)+,sr
	lea	ent_vk,a0
	moveq	#128/4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	ent_vk,a0
	lea	.dir(pc),a1		; directions (pad : JOY_UP...) and buttons (pad_buttons : A...)
	moveq	#0,d2			; (index .w : its high byte must be 0, the caller's d2 is not)
	move.b	pad,d0
	moveq	#4-1,d1
.d:	move.b	(a1)+,d2
	lsr.b	#1,d0
	bcc.s	.d1
	st	(a0,d2.w)
.d1:	dbra	d1,.d
	move.b	pad_buttons,d0
	moveq	#5-1,d1
.b:	move.b	(a1)+,d2
	lsr.b	#1,d0
	bcc.s	.b1
	st	(a0,d2.w)
.b1:	dbra	d1,.b
	move.w	pad_keys,d0		; keypad : 0-9, *, #
	moveq	#12-1,d1
.k:	move.b	(a1)+,d2
	lsr.w	#1,d0
	bcc.s	.k1
	st	(a0,d2.w)
.k1:	dbra	d1,.k
	movem.l	(sp)+,d0-d2/a0-a1
	rts
.dir:	dc.b	$48,$50,$4b,$4d		; up, down, left, right
	dc.b	$39,$1c,$0f,$31,$19	; A Space, B Return, C Tab, Option N, Pause P
	dc.b	$0b,$02,$03,$04,$05,$06,$07,$08,$09,$0a,$4a,$4e	; 0-9, * keypad -, # keypad +
	even

; The joypad sampled at each VBL (cmd_poll of ikbd.i : cmd_vbl, while the game reads it) and accumulated until
; the next step (ent_pad) : the keyboard's state only changes on the IKBD's packets, the joypad was read once per
; step, at its very moment : a direction missed at that read let the stick fall back (Falcon 2026-10-31 : "slow and
; jerky, the keyboard fine"). -> d0.b = 0 (nothing for cmd_accum).
ent_pad_vbl:
	bsr	read_pad
	bsr	ent_joy
	ifd	PAD_LOG			; (the VBL's samples : count, with a direction, their or / and)
	addq.b	#1,pl_n
	move.b	pad,d0
	and.b	#$0f,d0
	beq.s	.l0
	addq.b	#1,pl_seen
.l0:	or.b	d0,pl_or
	and.b	d0,pl_and
	endc
	move.b	pad,d0
	or.b	d0,ep_pad
	move.b	pad_buttons,d0
	or.b	d0,ep_buttons
	move.w	pad_keys,d0
	or.w	d0,ep_keys
	moveq	#0,d0
	rts

; the joystick of port 1 (joy1 : IKBD packets) added to the joypad's state : directions to pad, fire to
; pad_buttons' A. Modifies d0.
ent_joy:
	move.b	joy1,d0
	bpl.s	.d
	bset	#PAD_A,pad_buttons
.d:	and.b	#$0f,d0
	or.b	d0,pad
	rts

	ifd	PAD_LOG
; -DPAD_LOG (test of the joypad on the machine) : at each step (ent_pad, after its read) a record of 6 bytes in
; pl_ring : the VBL's samples since the previous step, those with a direction, their directions or'ed, and'ed,
; the step's own read (pad : directions, bit 7 A), the keyboard's arrows (bits 0-3 up, down, left, right) ;
; written to PADLOG.BIN at the exit (flight_game.s : count (long), then the records).
PL_MAX	equ	8192
pl_step:
	movem.l	d0-d1/a0,-(sp)
	move.l	pl_count,d1
	cmp.l	#PL_MAX,d1
	bhs	.f
	addq.l	#1,pl_count
	mulu.l	#6,d1
	lea	pl_ring,a0
	add.l	d1,a0
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.b	pl_n,(a0)+
	move.b	pl_seen,(a0)+
	move.b	pl_or,(a0)+
	move.b	pl_and,(a0)+
	clr.b	pl_n
	clr.b	pl_seen
	clr.b	pl_or
	move.b	#$0f,pl_and
	move.w	(sp)+,sr
	move.b	pad,(a0)+
	moveq	#0,d0
	tst.b	keys+$48
	beq.s	.k1
	bset	#0,d0
.k1:	tst.b	keys+$50
	beq.s	.k2
	bset	#1,d0
.k2:	tst.b	keys+$4b
	beq.s	.k3
	bset	#2,d0
.k3:	tst.b	keys+$4d
	beq.s	.k4
	bset	#3,d0
.k4:	move.b	d0,(a0)
.f:	movem.l	(sp)+,d0-d1/a0
	rts
	section	bss
pl_count:	ds.l	1
pl_ring:	ds.b	6*PL_MAX
pl_n:		ds.b	1
pl_seen:	ds.b	1
pl_or:		ds.b	1
pl_and:		ds.b	1
	section	text
	endc

; Event posted (0xe456) : d0 = class, d1 = code, d2 = y gap.
ent_post:
	movem.l	d3/a1,-(sp)
	cmp.w	#3,d0
	bge.s	.c3
	and.w	#$ffe0,ent_hist		; buttons : press (2) or release (1) of button d1
	and.w	#$f,ent_btn
	move.w	d1,d3
	add.w	d3,d3
	cmp.w	#2,d0
	bne.s	.rel
	or.w	d3,ent_btn
	bra.s	.ev
.rel:	not.w	d3
	and.w	d3,ent_btn
	bra.s	.ev
.c3:	cmp.w	#9,d0
	bge.s	.c9
	and.w	#$ffe0,ent_btn
	and.w	#$f,ent_hist
	bra.s	.ev
.c9:	cmp.w	#13,d0
	bne.s	.ev
	and.w	#$ffe0,ent_hist
	and.w	#$f,ent_btn
.ev:	lea	ent_file,a1
	moveq	#0,d3
	move.w	ent_queue,d3
	lsl.w	#4,d3
	add.l	d3,a1
	move.w	d0,(a1)
	move.w	ent_time+2,6(a1)	; time : low word, high word
	move.w	ent_time,8(a1)
	move.w	ent_btn,d3
	or.w	ent_hist,d3
	move.w	d3,ent_hist
	move.w	d3,10(a1)
	move.w	d1,2(a1)
	move.w	d2,4(a1)
	move.w	ent_px,12(a1)
	move.w	ent_py,14(a1)
	cmp.w	#2,d0			; press : double click ?
	bne.s	.file
	cmp.w	#3,d2
	beq.s	.dbl
	move.l	ent_time,d3
	sub.l	ent_click,d3
	cmp.l	$84c0(a5),d3
	bcc.s	.ndbl
	move.w	ent_code,4(a1)
.dbl:	or.w	#$10,10(a1)
.ndbl:	move.l	ent_time,ent_click
	move.w	d1,ent_code
.file:	move.w	ent_queue,d3		; queue full : the oldest is lost
	tst.w	ent_n
	beq.s	.aj
	cmp.w	ent_head,d3
	bne.s	.aj
	addq.w	#1,d3
	and.w	#ENT_FILE-1,d3
	move.w	d3,ent_head
	move.w	d3,ent_queue
	subq.w	#1,ent_n
	bra.s	.n
.aj:	addq.w	#1,d3
	and.w	#ENT_FILE-1,d3
	move.w	d3,ent_queue
.n:	addq.w	#1,ent_n
	movem.l	(sp)+,d3/a1
	rts

; Next event (0xd8e:0xa) -> (a0), d0 = class ; queue empty : class 0 and position only
; (the other words stay those of the previous event, as in the original).
ent_remove:
	tst.w	ent_n
	bne.s	.e
	clr.w	(a0)
	move.w	ent_x,12(a0)
	move.w	ent_y,14(a0)
	moveq	#0,d0
	rts
.e:	lea	ent_file,a1
	moveq	#0,d0
	move.w	ent_head,d0
	lsl.w	#4,d0
	add.l	d0,a1
	move.l	(a1)+,(a0)
	move.l	(a1)+,4(a0)
	move.l	(a1)+,8(a0)
	move.l	(a1)+,12(a0)
	move.w	ent_head,d0
	addq.w	#1,d0
	and.w	#ENT_FILE-1,d0
	move.w	d0,ent_head
	subq.w	#1,ent_n
	move.w	(a0),d0
	cmp.w	#-1,d0
	beq.s	ent_remove
	rts

; State of the command d1 (0xcfc:0x795) : d1 if an event of the queue is of this class (low
; byte), else 0.
ent_state:
	move.w	ent_n,d2
	move.w	ent_head,d0
	lea	ent_file,a1
	bra.s	.s
.l:	move.w	d0,d3
	lsl.w	#4,d3
	cmp.b	1(a1,d3.w),d1
	beq.s	.aye
	addq.w	#1,d0
	and.w	#ENT_FILE-1,d0
.s:	dbra	d2,.l
	moveq	#0,d0
	rts
.aye:	move.w	d1,d0
	rts

	section	data
; PC codes -> other Atari key (0 : none ; up to $53, the Atari key of the same code counts
; too) : numeric pad 7 8 9 4 5 6 1 2 3 0 . * Enter ; F12 (no such key on the Atari) : Help
pc_atari:
	dcb.b	$1c,0
	dc.b	$72			; $1c Enter : also the pad's Enter
	dcb.b	$37-$1d,0
	dc.b	$66			; $37 pad's *
	dcb.b	$47-$38,0
	dc.b	$67,$68,$69,0,$6a,$6b,$6c,0,$6d,$6e,$6f,$70,$71	; $47-$53
	dcb.b	$58-$54,0
	dc.b	$62			; $58 F12 : Help
	dcb.b	$80-$59,0
	even

	section	bss
ent_vk:		ds.b	128		; keys held by the joypad (ent_pad)
ep_pad:		ds.b	1		; joypad seen by the VBLs since the last step (ent_pad_vbl)
ep_buttons:	ds.b	1
ep_keys:	ds.w	1
ent_file:	ds.b	16*ENT_FILE
ent_time:	ds.l	1		; time of the step (ticks at 60 Hz)
ent_click:	ds.l	1		; time of the last press (double click)
ent_n:		ds.w	1		; events in the queue
ent_head:	ds.w	1
ent_queue:	ds.w	1
ent_btn:	ds.w	1		; buttons (word 5 of the events : the original's 84DA)
ent_hist:	ds.w	1		; (84DE)
ent_code:	ds.w	1		; code of the last press
ent_x:		ds.w	1		; mouse position (0-319, 0-199)
ent_y:		ds.w	1
ent_px:		ds.w	1		; position noted at the last event (84A4, 84A6)
ent_py:		ds.w	1
ent_btn_av:	ds.b	1		; buttons at the previous step
	even
	section	text
