; ia.i - AI of the ships of Wing Commander in 68030, to the bit like the original (model :
; tools-py/wc/ia.py, same names F_xxxxx = offset of the function in WC.EXE ; docs/analysis.md,
; "AI of the ships") : perception, threats, choice of the target, situation, choice and execution of
; the manoeuvres, orders and formations. To include after flight.i ; combats : combat.i.
; Checked against the model by build/tests/IAT.PRG (scripts/ia68_test.sh).
;
; Conventions (ia.i, combat.i) : arguments in d0-d3 (objects : signed words), a0-a1 (vectors :
; addresses) ; result in d0 (word, extended to a long) ; d0-d3 and a0-a1 destroyed ; d4-d7,
; a2-a4 and a6 kept ; a5 = flight state (flight.i). Local variables on the stack (link a6) : the
; damage, explosions and collisions call each other in cascade.
; Outside the model (hooks provided by the program) : sound driver (hook_sound : d0 = sound, d1 =
; object, d2 = priority, d3 = volume -> d0 = handle), displays of the cockpit (hook_display :
; d0 = offset of the original's function -> d0), branches not modelled (flight_not_modelled :
; d0 = code ; return to nm_return, stack nm_sp).

; --- arrays and variables of the original (DGROUP) ---------------------------------------------------
O_RADIUS		equ	$C3B0		; words per object
O_SCREEN_X	equ	$ACC4
O_THREAT	equ	$9E2E
O_DELAY		equ	$9E18
O_TEAM	equ	$BE94
O_MANOEUVRE	equ	$C69E
O_SITUATION	equ	$31C4
O_C34E		equ	$C34E
O_BE26		equ	$BE26
O_MODE		equ	$CDE2		; tactical mode
O_ORDER		equ	$AE4C
O_GROUP	equ	$D3E6
O_RECORD		equ	$C974		; pilot record of the mission
O_LEADER		equ	$C960
O_C17A		equ	$C17A
O_SIZE	equ	$C6D2
O_IMAGE		equ	$BB02
O_C28E		equ	$C28E
O_B976		equ	$B976
O_B7CA		equ	$B7CA
O_BEB2		equ	$BEB2
O_MASS		equ	$C0BA
O_INERTIA	equ	$C9BA
O_B862		equ	$B862
O_BFE0		equ	$BFE0
O_BE3A		equ	$BE3A		; energy of the guns
O_C430		equ	$C430		; shields (2 words per object)
O_C988		equ	$C988		; maximum shields (2 words)
O_C85E		equ	$C85E		; armour (4 words)
O_C754		equ	$C754		; longs per object
O_ADC4		equ	$ADC4		; vectors per object
O_CA6A		equ	$CA6A
O_C1FA		equ	$C1FA		; 3 words per object
O_TARGET		equ	$C284		; bytes per object
O_ENL		equ	$BE4E		; aggressiveness
O_STAGE		equ	$BEA8
O_C854		equ	$C854		; current threat
O_C9B0		equ	$C9B0
O_C236		equ	$C236
O_CA4C		equ	$CA4C
O_C942		equ	$C942
O_SHOOTER	equ	$C30E
O_AE75		equ	$AE75
O_C078		equ	$C078
O_D236		equ	$D236		; radio message
O_D22C		equ	$D22C		; structure damage
O_C3A0		equ	$C3A0		; engine damage
O_C8B8		equ	$C8B8		; pilot (wounds)
O_BD0E		equ	$BD0E
O_BFD6		equ	$BFD6
O_CA3C		equ	$CA3C		; last attacker
O_B84A		equ	$B84A		; aiming mode
O_D1A0		equ	$D1A0
O_C8AE		equ	$C8AE
O_C16E		equ	$C16E
O_WEAPONS		equ	$C472		; weapons : 0x33 bytes per object (count, then 5 bytes per weapon)
G_VEC		equ	$BAF6		; vector towards the target
G_DIR		equ	$913E		; normalised direction
G_DIST		equ	$CE96
G_COS_I		equ	$B854
G_COS_J		equ	$ACC2
G_COLLISION	equ	$C6B2
G_CAMERA	equ	$CE9A
G_SAFETY	equ	$9E46
G_END_MAN	equ	$9E44		; byte
G_CA4A		equ	$CA4A
G_9E14		equ	$9E14
G_WINGMAN	equ	$662C
G_TRAINSIM	equ	$3077
G_RAND		equ	$87F2		; rand() of C : low word, high word (87F4)
G_RAND3	equ	$7728		; third generator : low word, high word (772A)
G_STEP		equ	$C0B8
NO_SCREEN	equ	-$7fff

; --- access macros : \1 array, \2 object (register, signed word) -----------------------------------
OW	macro				; word -> \3 (data register, used as index)
	move.w	\2,\3
	add.w	\3,\3
	move.w	\1(a5,\3.w),\3
	endm
OWS	macro				; \3 (register or immediate) -> word ; \4 : index register
	move.w	\2,\4
	add.w	\4,\4
	move.w	\3,\1(a5,\4.w)
	endm
OB	macro				; signed byte -> \3 (word)
	move.w	\2,\3
	move.b	\1(a5,\3.w),\3
	ext.w	\3
	endm
OBS	macro				; \3 -> byte ; \4 : index register
	move.w	\2,\4
	move.b	\3,\1(a5,\4.w)
	endm
OL	macro				; long -> \3
	move.w	\2,\3
	add.w	\3,\3
	add.w	\3,\3
	move.l	\1(a5,\3.w),\3
	endm
OLS	macro				; \3 -> long ; \4 : index register
	move.w	\2,\4
	add.w	\4,\4
	add.w	\4,\4
	move.l	\3,\1(a5,\4.w)
	endm
OV	macro				; address of the vector -> \3 (address register) ; \4 : index
	move.w	\2,\4
	muls.w	#12,\4
	lea	\1(a5,\4.l),\3
	endm
SND	macro				; the sound (call_snd) : \1 = the original's function, \2-\4 : its
	movem.l	d0-d3,-(sp)		;  arguments (d1-d3, longs) ; registers kept
	move.l	#\1,d0
	ifnb	\2
	move.l	\2,d1
	endc
	ifnb	\3
	move.l	\3,d2
	endc
	ifnb	\4
	move.l	\4,d3
	endc
	bsr	call_snd
	movem.l	(sp)+,d0-d3
	endm
SNDREL	macro				; 0x8494 : the sound of the handle at \1 (long, DGROUP) released, id \2
	movem.l	d0-d3,-(sp)
	move.l	#$8494,d0
	moveq	#0,d1
	move.w	\1+2(a5),d1		; (offset, segment)
	moveq	#0,d2
	move.w	\1(a5),d2
	move.l	\2,d3
	bsr	call_snd
	movem.l	(sp)+,d0-d3
	endm
SFX	macro				; a sound effect (0x8465, if 654) : \1 record (DGROUP offset), \2 flags,
	movem.l	d1-d5/a0,-(sp)		;  \3 volume, \4 pan, \5 id, \6 priority (operands) -> d0.l = its
	move.l	#$8465,d0		;  handle (0 : none) ; the other registers kept
	move.l	\1,d1
	move.l	\2,d2
	move.l	\3,d3
	move.l	\4,d4
	move.l	\5,d5
	move.w	\6,a0
	bsr	call_snd
	movem.l	(sp)+,d1-d5/a0
	endm
ENTER	macro
	movem.l	d4-d7/a2-a4,-(sp)
	endm
LEAVE	macro
	movem.l	(sp)+,d4-d7/a2-a4
	rts
	endm
ENTER_L macro				; with \1 bytes of local variables (-\1(a6))
	link	a6,#-\1
	movem.l	d4-d7/a2-a4,-(sp)
	endm
LEAVE_L macro
	movem.l	(sp)+,d4-d7/a2-a4
	unlk	a6
	rts
	endm
handle	macro				; image pointer : \1 = file, \2 = block -> \3 (data register,
					; other than \1)
	moveq	#0,\3
	move.w	\1,\3
	and.w	#$ff,\3
	or.w	#$100,\3		; (segment 0x1nn : never zero, even for file 0)
	swap	\3
	move.w	\2,\3
	addq.w	#1,\3
	endm
handle_l macro				; the same, where the original loads the block (its mission's tables) :
	handle	\1,\2,\3		;  read now in the cache, rather than in the middle of the flight
	ifd	DISPLAY
	tst.b	img_on
	beq.s	.hl\@
	move.l	\3,-(sp)
	bsr	img_load
.hl\@:
	endc
	endm
NONMOD	macro				; branch not modelled (code \1)
	move.w	#\1,d0
	bra	flight_not_modelled
	endm
DATAERR	macro				; the game's data not those expected (another campaign, a damaged
	move.w	#$4000+\1,d0		;  file) : "Data error n"
	bra	flight_not_modelled
	endm
INTERR	macro				; a guard of the port itself : "Internal error n"
	move.w	#$2000+\1,d0
	bra	flight_not_modelled
	endm

; --- hooks -------------------------------------------------------------------------------------------
flight_not_modelled:
	move.w	d0,nm_code
	move.l	nm_sp,sp
	move.l	nm_return,-(sp)
	rts
call_sound:
	move.l	hook_sound,a0
	jmp	(a0)
call_display:			; d0 = offset ; registers d1-d7/a2-a6 kept
	tst.l	hook_fast		; (hook that keeps d1-d3/a0-a1 itself : direct jump)
	beq.s	.l
	move.l	hook_fast,-(sp)
	rts
.l:	movem.l	d1-d3/a0-a1,-(sp)
	move.l	hook_display,a0
	jsr	(a0)
	movem.l	(sp)+,d1-d3/a0-a1
	rts

; --- primitives of flight.i with the conventions above -----------------------------------------------
m_fmul:	tst.b	flight_fast
	bne	fm_r
	movem.l	d4-d6,-(sp)
	bsr	flight_fmul
	movem.l	(sp)+,d4-d6
	rts
; flight_fmul_r without registers to keep (68030 / 68040 : 64-bit mulu.l) : d0 x d1 >> 8 -> d0 ;
; destroys d1-d3.
fm_r:	muls.l	d1,d3:d0		; (like FM_SUM)
	bpl.s	.p
	add.l	#255,d0
	bcc.s	.p
	addq.l	#1,d3
.p:	move.b	d3,d0
	ror.l	#8,d0
	rts
m_fdiv:	tst.b	flight_fast		; (68030 / 68040 : 64-bit divu.l, like flight_fdiv_r, without
	beq.s	.l			;  registers to keep ; b zero or quotient of more than 32 bits :
	tst.l	d1			;  the division of the original)
	beq.s	.l
	movem.l	d0-d1,-(sp)
	move.l	d0,d3			; (64-bit divs.l : like flight_fdiv_r)
	moveq	#24,d2
	asr.l	d2,d3
	lsl.l	#8,d0
	divs.l	d1,d3:d0
	bvs.s	.v
	addq.l	#8,sp
	rts
.v:	movem.l	(sp)+,d0-d1
.l:	move.l	d4,-(sp)
	bsr	flight_fdiv_l
	move.l	(sp)+,d4
	rts
m_long:	tst.b	fac_ready		; a0 -> d0 (length, unsigned) ; (table of the factors :
	bne	flight_length_r		;  without registers to keep)
	movem.l	d4-d6,-(sp)
	bsr	flight_length
	movem.l	(sp)+,d4-d6
	rts
; d4 += fm_r(\1(a0), \1(a1)) (68030 / 68040 : 64-bit muls.l). Destroys d0, d3.
; Signed 64-bit product (muls.l) : sign x (|a| x |b| >> 8) of the original = product >> 8
; truncated towards zero (+255 before the shift if negative) ; bits 8-39 : low byte of d3 put in
; place of the low byte of d0, then rotation.
FM_SUM	macro
	move.l	\1(a0),d0
	muls.l	\1(a1),d3:d0
	bpl.s	.p\@
	add.l	#255,d0
	bcc.s	.p\@
	addq.l	#1,d3
.p\@:	move.b	d3,d0
	ror.l	#8,d0
	add.l	d0,d4
	endm
m_scal:	tst.b	flight_fast		; a0, a1 -> d0
	bne.s	.r
	movem.l	d4-d7,-(sp)
	bsr	flight_dot
	movem.l	(sp)+,d4-d7
	rts
.r:	move.l	d4,-(sp)		; (68030 / 68040 : sum of the three fm_r, written in place :
	moveq	#0,d4			;  no call, each call costs 4 bus words)
	FM_SUM	0
	FM_SUM	4
	FM_SUM	8
	move.l	d4,d0
	move.l	(sp)+,d4
	rts
m_norm:	tst.b	fac_ready		; a0 normalised in place ; d0 = 0 if zero
	beq.s	.l
	tst.b	flight_fast
	bne.s	.r
.l:	movem.l	d4-d7/a0,-(sp)
	bsr	flight_normalise
	movem.l	(sp)+,d4-d7/a0
	rts
.r:	bsr	flight_length_r		; (68030 / 68040, table of the factors : like flight_normalise,
	tst.l	d0			;  without registers to keep ; d0-d3 destroyed)
	beq.s	.f
	move.l	d0,-(sp)		; (length)
	move.l	(a0),d0
	move.l	(sp),d1
	bsr	m_fdiv
	move.l	d0,(a0)
	move.l	4(a0),d0
	move.l	(sp),d1
	bsr	m_fdiv
	move.l	d0,4(a0)
	move.l	8(a0),d0
	move.l	(sp)+,d1
	bsr	m_fdiv
	move.l	d0,8(a0)
	moveq	#1,d0
.f:	rts
m_vect:	movem.l	d4-d7,-(sp)		; a0 x a1 -> a2
	bsr	flight_cross
	movem.l	(sp)+,d4-d7
	rts
m_random:				; d0.w = n -> d0 (0 a n)
	move.l	d4,-(sp)
	bsr	flight_random
	move.l	(sp)+,d4
	ext.l	d0
	rts
m_hypot:				; 0x8cd1 : d0, d1 -> d0
	movem.l	d4-d6,-(sp)
	bsr	flight_hypot
	movem.l	(sp)+,d4-d6
	rts
m_acos:	bsr	flight_acos		; 0x8bcb
	ext.l	d0
	rts
m_asin:	bsr	flight_asin		; 0x8ba1
	ext.l	d0
	rts

; Functions of an object of flight.i : d0.w = object.
o_setpoint:				; 0x2d09b : d1 = delta
	ENTER
	move.l	d1,-(sp)
	bsr	flight_object
	move.l	(sp)+,d0
	bsr	flight_setpoint
	LEAVE
o_to:					; 0x2d124 : d1 = wanted speed
	ENTER
	move.l	d1,-(sp)
	bsr	flight_object
	move.l	(sp)+,d0
	bsr	flight_setpoint_to
	LEAVE
o_afterburner:			; 0x2f80d : d1 = n
	ENTER
	bsr	flight_afterburner
	LEAVE
o_rotations:
	ENTER
	bsr	flight_rotations
	LEAVE
o_motion:
	ENTER
	bsr	flight_motion
	LEAVE
o_actuator:
	ENTER
	bsr	flight_actuator
	LEAVE
o_reorthonormalise:			; 0x27c33
	ENTER
	bsr	flight_object
	bsr	flight_reorthonormalise
	LEAVE
o_hold:				; 0x45fcd -> d0
	ENTER
	bsr	flight_object
	bsr	flight_hold
	ext.l	d0
	LEAVE

; --- vectors -----------------------------------------------------------------------------------------
v_copy:				; a0 -> a1
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	move.l	8(a0),8(a1)
	rts
v_zero:	clr.l	(a0)
	clr.l	4(a0)
	clr.l	8(a0)
	rts
v_minus:				; a1 = a1 - a0
	move.l	(a0),d0
	sub.l	d0,(a1)
	move.l	4(a0),d0
	sub.l	d0,4(a1)
	move.l	8(a0),d0
	sub.l	d0,8(a1)
	rts
v_plus:					; a1 = a1 + a0
	move.l	(a0),d0
	add.l	d0,(a1)
	move.l	4(a0),d0
	add.l	d0,4(a1)
	move.l	8(a0),d0
	add.l	d0,8(a1)
	rts
v_neg:	neg.l	(a0)
	neg.l	4(a0)
	neg.l	8(a0)
	rts
v_times:					; a0 = fmul(a0, d0) component by component
	movem.l	d4/a2,-(sp)
	move.l	d0,d4
	move.l	a0,a2
	move.l	(a2),d0
	move.l	d4,d1
	bsr	m_fmul
	move.l	d0,(a2)
	move.l	4(a2),d0
	move.l	d4,d1
	bsr	m_fmul
	move.l	d0,4(a2)
	move.l	8(a2),d0
	move.l	d4,d1
	bsr	m_fmul
	move.l	d0,8(a2)
	movem.l	(sp)+,d4/a2
	rts
v_add_times:				; a0 += fmul(a1, d0)
	movem.l	d4/a2-a3,-(sp)
	move.l	d0,d4
	move.l	a0,a2
	move.l	a1,a3
	move.l	(a3),d0
	move.l	d4,d1
	bsr	m_fmul
	add.l	d0,(a2)
	move.l	4(a3),d0
	move.l	d4,d1
	bsr	m_fmul
	add.l	d0,4(a2)
	move.l	8(a3),d0
	move.l	d4,d1
	bsr	m_fmul
	add.l	d0,8(a2)
	movem.l	(sp)+,d4/a2-a3
	rts
v_div:					; a0 = fdiv(a0, d0) component by component
	movem.l	d4/a2,-(sp)
	move.l	d0,d4
	move.l	a0,a2
	move.l	(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	move.l	d0,(a2)
	move.l	4(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	move.l	d0,4(a2)
	move.l	8(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	move.l	d0,8(a2)
	movem.l	(sp)+,d4/a2
	rts
; d0.w = object, a0 = vector (world) -> a1 = its components on the axes of the object (0x27cc0).
v_frame:
	tst.b	flight_fast
	bne	v_frame_r
	movem.l	d4/a2-a4,-(sp)
	move.l	a0,a2
	move.l	a1,a3
	OV	O_RIGHT,d0,a4,d4
	move.l	a2,a0
	move.l	a4,a1
	bsr	m_scal
	move.l	d0,(a3)
	move.l	a2,a0
	lea	O_TOP-O_RIGHT(a4),a1
	bsr	m_scal
	move.l	d0,4(a3)
	move.l	a2,a0
	lea	O_FRONT-O_RIGHT(a4),a1
	bsr	m_scal
	move.l	d0,8(a3)
	movem.l	(sp)+,d4/a2-a4
	rts
; v_frame on 68030 / 68040 : the three m_scal written in place (FM_SUM), two registers
; kept instead of four (memory). Like v_frame : a0 kept, a1 on the third axis.
v_frame_r:
	movem.l	d4/a2,-(sp)
	move.l	a1,a2			; output
	move.w	d0,d4
	muls.w	#12,d4
	lea	O_RIGHT(a5,d4.l),a1
	moveq	#0,d4
	FM_SUM	0
	FM_SUM	4
	FM_SUM	8
	move.l	d4,(a2)
	lea	O_TOP-O_RIGHT(a1),a1
	moveq	#0,d4
	FM_SUM	0
	FM_SUM	4
	FM_SUM	8
	move.l	d4,4(a2)
	lea	O_FRONT-O_TOP(a1),a1
	moveq	#0,d4
	FM_SUM	0
	FM_SUM	4
	FM_SUM	8
	move.l	d4,8(a2)
	movem.l	(sp)+,d4/a2
	rts
; 0x26cb5 : a0 = point (modified), a1 = vector (kept), d0.w = k : point += v normalised x k.
v_shift:
	tst.w	d0
	beq	.f
	movem.l	d4/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.l	a0,a2
	move.l	sp,a0			; normalised copy
	exg	a0,a1
	bsr	v_copy
	move.l	sp,a0
	bsr	m_norm
	move.w	d4,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	a2,a0
	move.l	sp,a1
	bsr	v_add_times
	lea	12(sp),sp
	movem.l	(sp)+,d4/a2
.f:	rts

; --- integers ----------------------------------------------------------------------------------------
; 0x26d7c : d0 (24.8) -> d0 = saturated 16-bit integer (extended).
en_word:	cmp.l	#-$7fff00,d0
	bge	.a
	move.l	#-$7fff,d0
	rts
.a:	cmp.l	#$7fff00,d0
	ble	.b
	move.l	#$7fff,d0
	rts
.b:	asr.l	#8,d0
	ext.l	d0
	rts
; 0x26ea1 : d0.w -> d0 in [-180, 180] (remainder of C : sign of the dividend).
angle180:
	ext.l	d0
	divs.w	#360,d0
	swap	d0
	ext.l	d0
	cmp.w	#-180,d0
	bge	.a
	add.w	#360,d0
.a:	cmp.w	#180,d0
	ble	.b
	sub.w	#360,d0
.b:	ext.l	d0
	rts
; Absolute value of a long (unsigned : -2^31 -> 2^31).
abs_l	macro
	tst.l	\1
	bpl	.\@
	neg.l	\1
.\@:
	endm

; rand() of Turbo C (0x2276) -> d0 (0 to 0x7FFF).
c_rand:	move.w	G_RAND+2(a5),d0
	swap	d0
	move.w	G_RAND(a5),d0
	mulu.l	#$015a4e35,d0
	addq.l	#1,d0
	move.w	d0,G_RAND(a5)
	swap	d0
	move.w	d0,G_RAND+2(a5)
	and.l	#$7fff,d0
	rts
percent:				; (rand() x 100) / 0x8000
	bsr	c_rand
	mulu.w	#100,d0
	moveq	#15,d1
	lsr.l	d1,d0
	rts
; d0.w = n -> d0 = random(2 n) - n (0x44de3).
F_44de3:
	move.l	d4,-(sp)
	move.w	d0,d4
	add.w	d0,d0
	bsr	m_random
	sub.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; Third generator (0xae06) -> d0 (high word).
F_ae06:	move.w	G_RAND3+2(a5),d0
	swap	d0
	move.w	G_RAND3(a5),d0
	move.l	d0,d1
	add.l	d1,d1
	add.l	d1,d0			; 3 e
	move.l	d0,d1
	swap	d1
	clr.w	d1			; (low e) << 16 : starting e
	move.w	G_RAND3(a5),d1
	swap	d1
	clr.w	d1
	add.l	d1,d0
	move.w	d0,G_RAND3(a5)
	swap	d0
	move.w	d0,G_RAND3+2(a5)
	and.l	#$ffff,d0
	rts
; d0.w = a, d1.w = b -> d0 = random integer between a and b (unsigned, bounds included)
; (0xae23).
F_ae23:	movem.l	d4-d5,-(sp)
	moveq	#0,d4
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5
	cmp.l	d5,d4			; d4 = max, d5 = min
	bcc	.o
	exg	d4,d5
.o:	bsr	F_ae06
	sub.l	d5,d4
	addq.l	#1,d4
	and.l	#$ffff,d4		; n
	beq	.z
	divu.w	d4,d0
	clr.w	d0
	swap	d0			; h % n
	bra	.s
.z:	moveq	#0,d0
.s:	add.w	d5,d0
	ext.l	d0
	movem.l	(sp)+,d4-d5
	rts
; 0x27135 : d0.w = a, d1.w = b -> random integer, random sign.
random_sign:
	move.l	d4,-(sp)
	bsr	F_ae23
	move.w	d0,d4
	moveq	#1,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	beq	.p
	neg.w	d4
.p:	move.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; 0x271cc : d0.w = n, a0 = output : random components within +-n (integers << 8).
vector_random:
	movem.l	d4-d5/a2,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	moveq	#3-1,d5
.c:	moveq	#0,d0
	move.w	d4,d1
	bsr	random_sign
	asl.l	#8,d0
	move.l	d0,(a2)+
	dbra	d5,.c
	movem.l	(sp)+,d4-d5/a2
	rts

; --- perception (110B) -------------------------------------------------------------------------------
; d0.w = i, a0 = point : G_VEC = point - position of i ; d0 = distance (integer) - radius of i.
F_27de1:
	ENTER
	move.w	d0,d4
	lea	G_VEC(a5),a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	lea	G_VEC(a5),a1
	bsr	v_minus
	lea	G_VEC(a5),a0
	bsr	m_long
	bsr	en_word
	OW	O_RADIUS,d4,d1
	sub.w	d1,d0
	ext.l	d0
	LEAVE
; d0.w = i, d1.w = j : distance between i and j, radii subtracted.
F_27e1d:
	ENTER
	move.w	d1,d5
	OV	O_POS,d5,a0,d2
	bsr	F_27de1
	OW	O_RADIUS,d5,d1
	sub.w	d1,d0
	ext.l	d0
	LEAVE
; d0.w = i, a0 = point : G_DIST = distance - 2 radii of i, G_DIR = normalised direction, G_COS_I.
F_27e41:
	ENTER
	move.w	d0,d4
	bsr	F_27de1
	OW	O_RADIUS,d4,d1
	sub.w	d1,d0
	move.w	d0,G_DIST(a5)
	lea	G_VEC(a5),a0
	lea	G_DIR(a5),a1
	bsr	v_copy
	lea	G_DIR(a5),a0
	bsr	m_norm
	lea	G_DIR(a5),a0
	OV	O_FRONT,d4,a1,d0
	bsr	m_scal
	bsr	cos100
	move.w	d0,G_COS_I(a5)
	LEAVE
cos100:					; d0 = m16(m16(d0) x 100) >> 8
	muls.w	#100,d0
	ext.l	d0
	asr.l	#8,d0
	rts
; d0.w = i, d1.w = j : perception of j by i (0x27e41 towards j, G_DIST - radius of j, G_COS_J).
F_27ead:
	ENTER
	move.w	d1,d5
	OV	O_POS,d5,a0,d1
	bsr	F_27e41
	OW	O_RADIUS,d5,d1
	sub.w	d1,G_DIST(a5)
	lea	G_DIR(a5),a0
	bsr	v_neg
	lea	G_DIR(a5),a0
	OV	O_FRONT,d5,a1,d0
	bsr	m_scal
	bsr	cos100
	move.w	d0,G_COS_J(a5)
	LEAVE

; --- flags, states (11E9) ----------------------------------------------------------------------------
F_44df8:				; d0.w = i, d1.w = mask -> d0 = 0 / 1
	OW	O_FLAGS,d0,d0
	and.w	d1,d0
	beq	.f
	moveq	#1,d0
.f:	ext.l	d0
	rts
F_44e25:				; d0.w = i, d1.w = mask
	add.w	d0,d0
	or.w	d1,O_FLAGS(a5,d0.w)
	rts
F_44e3f:				; d0.w = i
	move.w	d0,d1
	add.w	d1,d1
	clr.w	O_FLAGS(a5,d1.w)
	clr.w	O_BE26(a5,d1.w)
	move.b	#-1,O_C854(a5,d0.w)
	rts
F_4588f:				; d0.w = i, d1.w = state
	add.w	d0,d0
	move.w	O_STATE(a5,d0.w),d2
	cmp.w	#7,d2
	blt	.e
	cmp.w	d1,d2
	bge	.v
.e:	move.w	d1,O_STATE(a5,d0.w)
.v:	cmp.w	#8,O_STATE(a5,d0.w)
	bne	.f
	btst	#0,O_FLAGS+1(a5,d0.w)
	beq	.f
	move.w	#-1,O_STATE(a5,d0.w)
.f:	rts
F_2d1c9:				; d0.w = i : aimed angles at 0
	add.w	d0,d0
	clr.w	O_AIMED_L(a5,d0.w)
	clr.w	O_AIMED_T(a5,d0.w)
	clr.w	O_AIMED_R(a5,d0.w)
	rts
; d0.w = i, d1.w = j : reaction to threat j.
F_44e62:
	ENTER
	move.w	d0,d4
	OB	O_C854,d4,d2
	cmp.w	d1,d2
	beq	.m
	OBS	O_C854,d4,d1,d2
	move.w	d4,d0
	bsr	F_2d1c9
.m:	OWS	O_BE26,d4,#3,d0
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_44e25
	OWS	O_TIMER,d4,#0,d0
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_4588f
	LEAVE

; --- threats (11E9) ----------------------------------------------------------------------------------
; d0.w = i, d1.w = s -> d0 = delay (steps) before s comes within the radii + 30 of i.
F_44f12:
	ENTER_L 48
	move.w	d0,d4			; i
	move.w	d1,d5			; s
	OW	O_RADIUS,d4,d6
	OW	O_RADIUS,d5,d0
	add.w	d0,d6
	add.w	#30,d6			; R (word)
	OV	O_POS,d5,a0,d0		; d = pos(s) - pos(i)
	OV	O_POS,d4,a1,d0
	movem.l	(a0),d0-d2
	sub.l	(a1)+,d0
	sub.l	(a1)+,d1
	sub.l	(a1),d2
	movem.l	d0-d2,-12(a6)
	move.w	d6,d3			; the limit : R << 8 + 0x5dc00
	ext.l	d3
	asl.l	#8,d3
	add.l	#$5dc00,d3
	ifnd	NO_FAR_TEST		; (far : the largest component above the limit : the length too (its
	tst.l	d0			;  factors are >= 1 : DGROUP 40BC, 256 to 470 for the ratios <= 1), not
	bpl.s	.a0			;  computed ; components below 2^28 : no overflow in it)
	neg.l	d0
.a0:	tst.l	d1
	bpl.s	.a1
	neg.l	d1
.a1:	tst.l	d2
	bpl.s	.a2
	neg.l	d2
.a2:	cmp.l	d0,d1
	bls.s	.a3
	move.l	d1,d0
.a3:	cmp.l	d0,d2
	bls.s	.a4
	move.l	d2,d0
.a4:	cmp.l	#$10000000,d0
	bhs.s	.l
	cmp.l	d3,d0
	bhi.s	.fa
	endc
.l:	move.l	d3,-(sp)
	lea	-12(a6),a0
	bsr	m_long
	move.l	(sp)+,d3
	move.l	d0,d7			; L
	cmp.l	d7,d3
	bge	.close
.fa:	move.l	#$7fff,d0
	bra	.f
.close:	OV	O_SPEED,d5,a0,d0		; v = vel(s) - vel(i)
	OV	O_SPEED,d4,a1,d0
	movem.l	(a0),d0-d2
	sub.l	(a1)+,d0
	sub.l	(a1)+,d1
	sub.l	(a1),d2
	movem.l	d0-d2,-24(a6)
	lea	-24(a6),a0
	bsr	m_long
	tst.l	d0
	bne	.w
	move.l	#$7fbc,d0
	bra	.f
.w:	move.l	d0,d1			; T = en_word(fdiv(L, W))
	move.l	d7,d0
	bsr	m_fdiv
	bsr	en_word
	move.w	d0,d7			; T
	cmp.w	#30,d7
	bge	.f
	move.w	d7,d0
	bsr	.closest
	cmp.w	d6,d0			; dist > R ?
	ble	.bisect
	move.w	d6,d1
	add.w	d1,d1
	asr.w	#4,d1
	cmp.w	d0,d1
	ble	.far
	moveq	#25,d0
	bra	.f
.far:	move.l	#$7d00,d0
	bra	.f
.bisect:	moveq	#0,d4			; k (i no longer useful)
.k:	cmp.w	d7,d4
	bge	.kf
	move.w	d7,d0
	sub.w	d4,d0
	asr.w	#1,d0
	cmp.w	#1,d0
	bge	.k1
	moveq	#1,d0
.k1:	add.w	d0,d4
	move.w	d4,d0
	bsr	.closest
	cmp.w	d6,d0
	bgt	.k
.kf:	move.w	d4,d0
	ext.l	d0
.f:	LEAVE_L
.closest:				; d0.w = k -> en_word(length(d + v x (k << 8)))
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-(sp)
	lea	-12(a6),a0
	lea	-36(a6),a1
	bsr	v_copy
	move.l	(sp)+,d0
	lea	-36(a6),a0
	lea	-24(a6),a1
	bsr	v_add_times
	lea	-36(a6),a0
	bsr	m_long
	bra	en_word
; d0.w = i, d1.w = s -> d0 = delay (threat already known, objects off screen, else 0x44f12).
F_450f5:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	OW	O_THREAT,d4,d0
	cmp.w	d5,d0
	bne	.a
	OW	O_DELAY,d4,d0
	bra	.r
.a:	cmp.w	#10,d5
	bge	.b
	OW	O_THREAT,d5,d0
	cmp.w	d4,d0
	bne	.b
	OW	O_DELAY,d5,d0
	bra	.r
.b:	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	bne	.c
	OW	O_SCREEN_X,d5,d0
	cmp.w	#NO_SCREEN,d0
	beq	.far
	OW	O_SCREEN_X,d4,d0
	cmp.w	#NO_SCREEN,d0
	bne	.c
.far:	move.w	#$7fff,d0
	bra	.r
.c:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_44f12
.r:	ext.l	d0
	LEAVE
; d0.w = i -> d0 = closest threat (delay < 30 ; THREAT / DELAY) or -1.
F_45162:
	ENTER
	move.w	d0,d4
	moveq	#-1,d6			; best
	moveq	#30,d7			; delay
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	blt	.n
	cmp.w	#11,d0
	beq	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_450f5
	cmp.w	d7,d0
	bge	.n
	move.w	d0,d7
	move.w	d5,d6
.n:	addq.w	#1,d5
	cmp.w	#61,d5
	blt	.s
	cmp.w	#-1,d6
	beq	.f
	OWS	O_THREAT,d4,d6,d0
	OWS	O_DELAY,d4,d7,d0
.f:	move.w	d6,d0
	ext.l	d0
	LEAVE
; d0.w = j -> d0 = first ship in flight whose record (C974) is j, or -1 (also at 9E14).
F_45353:
	ENTER
	move.w	#-1,G_9E14(a5)
	move.w	d0,d4
	cmp.w	#-1,d4
	beq	.r
	moveq	#0,d5
.s:	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	blt	.t1
	OW	O_STATE,d5,d1
	cmp.w	#9,d1
	bne	.ok
.t1:	cmp.w	#1,d0
	bne	.n
.ok:	OW	O_RECORD,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d5,G_9E14(a5)
	bra	.r
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
.r:	move.w	G_9E14(a5),d0
	ext.l	d0
	LEAVE

; --- set point, wanted speed (1135, 11E9) -------------------------------------------------------------
F_2d09b	equ	o_setpoint
F_2d124	equ	o_to
F_2d1ed:				; d0.w = i -> |speed| as a saturated integer
	OV	O_SPEED,d0,a0,d1
	bsr	m_long
	bra	en_word
F_4596c:				; set point towards the maximum speed
	OW	O_VMAX,d0,d1
	ext.l	d1
	asl.l	#8,d1
	bra	o_to
F_458e1:				; set point towards 0
	moveq	#0,d1
	bra	o_to
F_44eb2:				; d0.w = i : countdown BE26
	move.w	d0,d1
	add.w	d1,d1
	subq.w	#1,O_BE26(a5,d1.w)
	tst.w	O_BE26(a5,d1.w)
	ble	F_44e3f
	or.w	#2,O_FLAGS(a5,d1.w)
	rts
F_44ee4:				; d0.w = i -> 1 if the state is not 1 and |speed| <= maximum
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_STATE,d4,d1
	cmp.w	#1,d1
	beq	.non
	bsr	F_2d1ed
	OW	O_VMAX,d4,d1
	cmp.w	d1,d0
	bgt	.non
	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts
F_45440:				; d0.w = i -> 1 if the three aimed angles are zero
	add.w	d0,d0
	move.w	O_AIMED_R(a5,d0.w),d1
	or.w	O_AIMED_L(a5,d0.w),d1
	or.w	O_AIMED_T(a5,d0.w),d1
	seq	d0
	and.l	#1,d0
	rts
; d0.w = i, d1.w = a : random turn (yaw a, -a, pitch a, -a).
F_43ed8:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	add.w	d4,d4
	move.w	d1,d5
	moveq	#3,d0
	bsr	m_random
	tst.w	d0
	bne	.r1
	move.w	d5,O_AIMED_L(a5,d4.w)
	bra	.f
.r1:	cmp.w	#1,d0
	bne	.r2
	neg.w	d5
	move.w	d5,O_AIMED_L(a5,d4.w)
	bra	.f
.r2:	cmp.w	#2,d0
	bne	.r3
	move.w	d5,O_AIMED_T(a5,d4.w)
	bra	.f
.r3:	neg.w	d5
	move.w	d5,O_AIMED_T(a5,d4.w)
.f:	movem.l	(sp)+,d4-d5
	rts
; d0.w = i, d1.w = j, d2.w = k, d3.w = a : turn relative to the position of j predicted k
; steps ahead, seen from i (0x43bc7) ; F_43af5 (d2.w = a) : one step ahead, axes swapped.
F_43bc7:
	sub.l	a0,a0
	bra	p_virage
F_43af5:
	move.w	d2,d3
	move.w	#1,a0
p_virage:
	ENTER_L 24
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.w	d3,d7
	move.l	a0,a4			; 0 : 0x43bc7, 1 : 0x43af5
	OWS	O_AIMED_R,d4,#0,d0
	OV	O_POS,d5,a0,d0		; p = pos(j) + vel(j) x (k << 8)
	lea	-12(a6),a1
	bsr	v_copy
	OV	O_SPEED,d5,a1,d0
	lea	-12(a6),a0
	tst.l	a4
	beq	.k
	exg	a0,a1
	bsr	v_plus			; (0x43af5 : p = pos + vel)
	bra	.rel
.k:	move.w	d6,d0
	ext.l	d0
	asl.l	#8,d0
	bsr	v_add_times
.rel:	OV	O_POS,d4,a0,d0		; frame of i
	lea	-12(a6),a1
	bsr	v_minus
	lea	-12(a6),a0
	lea	-24(a6),a1
	move.w	d4,d0
	bsr	v_frame
	move.l	-24(a6),d0		; x
	move.l	-20(a6),d1		; y
	move.l	d0,d2
	abs_l	d2
	move.l	d1,d3
	abs_l	d3
	tst.l	a4
	bne	.af5
	cmp.l	d2,d3			; |y| > |x| ?
	bls	.tg
	tst.l	d0			; yaw = a (-a if x < 0)
	bpl	.lc1
	neg.w	d7
.lc1:	OWS	O_AIMED_L,d4,d7,d0
	bra	.f
.af5:	cmp.l	d3,d2			; |x| < |y| ?
	bcc	.tg
	tst.l	d0			; yaw = a (-a if x > 0)
	ble	.lc1
	neg.w	d7
	bra	.lc1
.tg:	tst.l	d1			; pitch = a (-a if y > 0)
	ble	.tg1
	neg.w	d7
.tg1:	OWS	O_AIMED_T,d4,d7,d0
.f:	LEAVE_L
F_2f80d	equ	o_afterburner

; --- reaction, dodge, sequencer (11DF) ---------------------------------------------------------------
; d0.w = i : dodge of the threat (byte C854).
F_43cb3:
	ENTER
	move.w	d0,d4
	OB	O_C854,d4,d5		; j
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	bsr	F_44e3f
	bra	.f
.a:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_450f5
	move.w	d0,d6			; delay
	cmp.w	#30,d6
	blt	.b
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_44eb2
	bra	.f
.b:	OV	O_POS,d5,a0,d0
	move.w	d4,d0
	bsr	F_27e41
	cmp.w	#75,G_COS_I(a5)
	ble	.c
	cmp.w	#-70,G_COS_J(a5)
	bge	.max
	move.w	d4,d0
	bsr	F_458e1
	bra	.vir
.c:	cmp.w	#-70,G_COS_I(a5)
	bge	.max
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_2f80d
	bra	.vir
.max:	move.w	d4,d0
	bsr	F_4596c
.vir:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	cmp.w	#-60,G_COS_I(a5)
	bge	.bc7
	cmp.w	#60,G_COS_J(a5)
	ble	.bc7
	move.w	d4,d0
	moveq	#14,d1
	bsr	F_43ed8
	bra	.f
.bc7:	move.w	G_COS_I(a5),d3		; max(min(cos_i, 25), 0)
	cmp.w	#25,d3
	ble	.m1
	moveq	#25,d3
.m1:	tst.w	d3
	bge	.m2
	moveq	#0,d3
.m2:	move.w	d6,d2
	asr.w	#1,d2
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_43bc7
.f:	LEAVE
; d0.w = i -> d0 = 1 if a reaction is in progress (flag 1).
F_43db7:
	ENTER
	move.w	d0,d4
	bsr	F_45162
	cmp.w	#-1,d0
	beq	.a
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_44e62
.a:	move.w	d4,d0
	moveq	#1,d1
	bsr	F_44df8
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_43cb3
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_44df8
.f:	LEAVE
; d0.w = i -> d0 = 1 if busy, 0 when a new decision is due (sequencer).
F_43e01:
	ENTER
	move.w	d0,d4
	OW	O_STATE,d4,d0
	cmp.w	#9,d0
	beq	.oc
	OW	O_TYPE,d4,d0
	cmp.w	#13,d0
	beq	.d
	move.w	d4,d0
	bsr	F_43db7
	tst.w	d0
	bne	.oc
.d:	subq.b	#1,O_C9B0(a5,d4.w)
	tst.b	O_C9B0(a5,d4.w)
	bgt	.oc
	addq.b	#1,O_C236(a5,d4.w)
	move.b	O_CA4C(a5,d4.w),O_C9B0(a5,d4.w)
	moveq	#0,d0
	bra	.f
.oc:	moveq	#1,d0
.f:	LEAVE

; --- health, interpolation ---------------------------------------------------------------------------
; d0.w = i -> d0 = health (percentage : shields, armour, structure, weighted by the class).
F_4646e:
	ENTER
	move.w	d0,d4
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bge	.v
	moveq	#100,d0
	bra	.f
.v:	move.w	d4,d0
	bsr	fiche
	move.w	d4,d1
	lsl.w	#3,d1
	lea	O_C85E(a5,d1.w),a1
	lea	.weight(pc),a2
	moveq	#0,d5			; s
	moveq	#4-1,d6
.k:	move.w	(a1)+,d0
	muls.w	(a2)+,d0
	ext.l	d0
	move.w	(a2)+,d1
	divs.w	(a0,d1.w),d0
	add.w	d0,d5
	dbra	d6,.k
	OB	O_D22C,d4,d0
	muls.w	#26,d0
	ext.l	d0
	divs.w	$10(a0),d0
	add.w	#26,d5
	sub.w	d0,d5
	move.w	d5,d0
.f:	ext.l	d0
	LEAVE
.weight:	dc.w	23,$5f,27,$61,12,$63,12,$65
; d0.w = object -> a0 = record of its class.
fiche:	add.w	d0,d0
	move.w	O_CLASS(a5,d0.w),d0
record_class:				; d0.w = classe -> a0
	mulu.w	#$6f,d0
	lea	CLASSES(a5,d0.l),a0
	rts
; d2.w = x, a0 -> x0, x1, y0, y1 (words) : bounded linear interpolation (0x46435).
F_46435:
	cmp.w	(a0),d2
	bge	.a
	move.w	4(a0),d0
	bra	.f
.a:	cmp.w	2(a0),d2
	ble	.b
	move.w	6(a0),d0
	bra	.f
.b:	move.w	6(a0),d0
	sub.w	4(a0),d0
	sub.w	(a0),d2
	muls.w	d2,d0
	ext.l	d0
	move.w	2(a0),d1
	sub.w	(a0),d1
	divs.w	d1,d0
	add.w	4(a0),d0
.f:	ext.l	d0
	rts

; --- states of the manoeuvres, targets (11E9) -------------------------------------------------------
F_45841:				; d0.w = i, d1.w = manoeuvre
	move.w	d0,d2
	add.w	d2,d2
	move.w	d1,O_MANOEUVRE(a5,d2.w)
	clr.w	O_C34E(a5,d2.w)
	clr.b	O_STAGE(a5,d0.w)
	rts
F_457fa:				; d0.w = i, d1.w = v
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	moveq	#-1,d1
	bsr	F_45841
	OWS	O_C364,d4,d5,d0
	move.b	#-1,O_TARGET(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts
F_457a6:				; d0.w = i, d1.w = tactical mode
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_2d1c9
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457fa
	OWS	O_MODE,d4,d5,d0
	movem.l	(sp)+,d4-d5
	rts
F_45589:				; d0.w = j -> 1 if a ship of type 11 aims at it (in d1 : which one)
	moveq	#0,d1
.s:	move.w	d1,d2
	add.w	d2,d2
	cmp.w	#11,O_TYPE(a5,d2.w)
	bne	.n
	move.b	O_TARGET(a5,d1.w),d2
	ext.w	d2
	cmp.w	d0,d2
	bne	.n
	moveq	#1,d0
	rts
.n:	addq.w	#1,d1
	cmp.w	#10,d1
	blt	.s
	moveq	#0,d0
	rts
F_451dd:				; d0.w = j -> 1 if absent, not a fighter, or in manoeuvre 9
	cmp.w	#-1,d0
	beq	.v
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.v
	cmp.w	#9,O_MANOEUVRE(a5,d0.w)
	beq	.v
	moveq	#0,d0
	rts
.v:	moveq	#1,d0
	rts
F_45f97:				; d0.w = record k -> 1 if -1 or byte 6EA6 + 0x2A k = 2 or 3
	cmp.w	#-1,d0
	beq	.v
	muls.w	#$2a,d0
	move.b	$6ea6(a5,d0.l),d0
	cmp.b	#3,d0
	beq	.v
	cmp.b	#2,d0
	beq	.v
	moveq	#0,d0
	rts
.v:	moveq	#1,d0
	rts
; d0.w = i, d1.w = v -> d0 = first weapon of i of type v, or -1.
F_2f637:
	muls.w	#$33,d0
	lea	O_WEAPONS(a5,d0.l),a0
	move.b	(a0)+,d2
	ext.w	d2
	moveq	#0,d0
.s:	cmp.w	d2,d0
	bge	.non
	cmp.w	(a0),d1
	beq	.f
	addq.l	#5,a0
	addq.w	#1,d0
	bra	.s
.non:	moveq	#-1,d0
.f:	ext.l	d0
	rts
F_46513:				; missile (0x21) ?
	moveq	#$21,d1
	bra	F_2f637
; d0.w = s, d1.w = i -> Z = 0 (d0 = 1) if s is an enemy of i in flight (type >= 12, state != 9).
enemy_alive:
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.non
	cmp.w	#9,O_STATE(a5,d0.w)
	beq	.non
	add.w	d1,d1
	DRAL_HIDDEN .non
	move.w	O_TEAM(a5,d0.w),d0
	cmp.w	O_TEAM(a5,d1.w),d0
	beq	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
; d0.w = i, d1.w = dmax -> 1 if an enemy is closer than dmax (G_CA4A).
F_45afa:
	ENTER
	move.w	d0,d4
	move.w	d1,d6
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	enemy_alive
	beq	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
	cmp.w	d6,d0
	bge	.n
	move.w	d5,G_CA4A(a5)
	moveq	#1,d0
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	moveq	#0,d0
.f:	LEAVE
; d0.w = j, d1.w = dmax -> 1 if an enemy of j aims at it closer than dmax (unsigned).
F_45cb9:
	ENTER
	move.w	d0,d4
	move.w	d1,d6
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	enemy_alive
	beq	.n
	OB	O_TARGET,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
	cmp.w	d6,d0
	bcc	.n
	move.w	d5,G_CA4A(a5)
	moveq	#1,d0
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d0
.f:	LEAVE
; d0.w = i, d1.w = dmax -> d0 = closest enemy (unsigned distance < dmax) or -1.
F_45a56:
	ENTER
	move.w	d0,d4
	move.w	d1,d6
	clr.w	G_DIST(a5)
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	enemy_alive
	beq	.n
	OV	O_POS,d4,a0,d0
	move.w	d5,d0
	bsr	F_27de1
	cmp.w	d6,d0
	bcc	.n
	cmp.w	#-1,G_CA4A(a5)
	beq	.m
	cmp.w	G_DIST(a5),d0
	bge	.n
.m:	move.w	d5,G_CA4A(a5)
	move.w	d0,G_DIST(a5)
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	move.w	G_CA4A(a5),d5
	cmp.w	#-1,d5
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
.f:	move.w	G_CA4A(a5),d0
	ext.l	d0
	LEAVE
; d0.w = a, d1.w = b -> 1 if b is behind a, the nose on him, closer than 7 000.
F_4546b:
	bsr	F_27ead
	cmp.w	#-60,G_COS_I(a5)
	bge	.non
	cmp.w	#85,G_COS_J(a5)
	ble	.non
	cmp.w	#7000,G_DIST(a5)
	bge	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
; d0.w = j -> d0 = an enemy chasing j, or -1.
F_45500:
	ENTER
	move.w	d0,d4
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	enemy_alive
	beq	.n
	OB	O_TARGET,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_4546b
	tst.w	d0
	beq	.n
	move.w	d5,d0
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	moveq	#-1,d0
.f:	ext.l	d0
	LEAVE
; d0.w = i -> 1 if its target stays valid.
F_46388:
	move.l	d4,-(sp)
	move.w	d0,d4
	OB	O_TARGET,d4,d0
	move.w	d0,-(sp)
	bsr	F_451dd
	move.w	(sp)+,d1
	tst.w	d0
	bne	.non
	add.w	d1,d1
	move.w	d4,d2
	add.w	d2,d2
	move.w	O_TEAM(a5,d1.w),d0
	cmp.w	O_TEAM(a5,d2.w),d0
	beq	.non
	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts
; d0.w = i : new target (the player, or the closest enemy within 16 000).
F_43e60:
	ENTER
	move.w	d0,d4
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	bne	.p
	bsr	percent
	cmp.w	#50,d0
	bge	.p
	tst.b	dral_disguise		; (SM2 : the player not seen, dralthi.i)
	bne	.p
	moveq	#0,d0
	move.w	#16000,d1
	bsr	F_45cb9
	tst.w	d0
	bne	.p
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	#5000,d0
	bge	.p
	clr.b	O_TARGET(a5,d4.w)
	bra	.f
.p:	move.w	d4,d0
	move.w	#16000,d1
	bsr	F_45a56
	move.b	d0,O_TARGET(a5,d4.w)
.f:	LEAVE
; d0.w = i : order 0 (attack, 0x427bb), according to the tactical mode : -1 -> mode 5, C364 = 0xB ; 6 ->
; target (0x42069) then 0x421ac ; 5, 8, 9 and the others : not modelled.
F_427bb:
	ENTER
	move.w	d0,d4
	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne.s	.b
	OWS	O_MODE,d4,#5,d0
	OWS	O_C364,d4,#$B,d0
	bra.s	.f
.b:	cmp.w	#5,d0
	beq.s	.p
	cmp.w	#8,d0
	bne.s	.b6
.p:	move.w	d4,d0
	bsr	F_4264a
	bra.s	.f
.b6:	cmp.w	#6,d0
	bne.s	.b9
	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra.s	.f
.b9:	cmp.w	#9,d0
	bne.s	.ba
	move.w	d4,d0
	bsr	F_421cd
	bra.s	.f
.ba:	move.w	d4,d0			; (0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	LEAVE

; d0.w = i : mode 9, the group scatters (0x421cd) : maximum speed, heading for the escape point
; (CA6A + 0xC i) when the aimed angles are reached ; after 10 steps (C34E), back to combat (mode 4
; if order 2, else 6 : 0x46337).
F_421cd:
	ENTER
	move.w	d0,d4
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.b	d0
	beq.s	.c
	OV	$CA6A,d4,a0,d0
	move.w	d4,d0
	moveq	#0,d1
	bsr	p_aim_vec
.c:	move.w	d4,d0
	add.w	d0,d0
	addq.w	#1,O_C34E(a5,d0.w)
	cmp.w	#9,O_C34E(a5,d0.w)
	ble.s	.f
	moveq	#6,d2
	cmp.w	#2,O_ORDER(a5,d0.w)
	bne.s	.m
	moveq	#4,d2
.m:	OB	O_TARGET,d4,d1
	move.w	d4,d0
	bsr	F_46337
.f:	LEAVE

; d0.w = i, d1.w = dmax, d2.w = e : closest enemy within dmax -> target ; if there is one :
; stage e (C364) -> d0 = 1, else 0 (0x4260f).
F_4260f:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d2,d5
	bsr	F_45a56
	move.b	d0,O_TARGET(a5,d4.w)
	cmp.b	#-1,d0
	beq.s	.n
	OWS	O_C364,d4,d5,d0
	moveq	#1,d0
	bra.s	.f
.n:	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5
	rts

G_GROUP	equ	$AE3C		; group : leader and his wingmen (bytes, end -1)

; d0.w = i : group of i in G_GROUP : i, then the ships of which he is the leader (0x455ef).
F_455ef:
	lea	G_GROUP(a5),a0
	move.b	d0,(a0)+
	st	(a0)
	moveq	#0,d1
.s:	move.w	d1,d2
	add.w	d2,d2
	cmp.w	O_LEADER(a5,d2.w),d0
	bne.s	.n
	move.b	d1,(a0)+
	st	(a0)
.n:	addq.w	#1,d1
	cmp.w	#10,d1
	blt.s	.s
	rts

; d0.w = i : the group of i scatters (0x4567e) : for each one, escape point CA6A + 0xC s =
; position + 10 x (position - centre of the group) (0x45629 : centre, on the stack), tactical mode 9.
F_4567e:
	ENTER
	bsr	F_455ef
	lea	-12(sp),sp		; centre
	move.l	sp,a3
	clr.l	(a3)
	clr.l	4(a3)
	clr.l	8(a3)
	moveq	#0,d6			; n
.c:	move.b	G_GROUP(a5,d6.w),d0
	ext.w	d0
	cmp.w	#-1,d0
	beq.s	.c2
	OV	O_POS,d0,a0,d0
	move.l	a3,a1
	bsr	v_plus
	addq.w	#1,d6
	bra.s	.c
.c2:	tst.w	d6
	beq.s	.g
	moveq	#3-1,d5
	move.l	a3,a2
.d:	move.l	(a2),d0
	move.l	d6,d1
	and.l	#$ffff,d1
	lsl.l	#8,d1
	bsr	m_fdiv
	move.l	d0,(a2)+
	dbra	d5,.d
.g:	moveq	#0,d7			; k
.l:	move.b	G_GROUP(a5,d7.w),d4
	ext.w	d4			; s
	cmp.w	#-1,d4
	beq.s	.f
	OV	O_POS,d4,a2,d0
	OV	$CA6A,d4,a4,d0
	move.l	(a2),(a4)		; point = position - centre
	move.l	4(a2),4(a4)
	move.l	8(a2),8(a4)
	move.l	a3,a0
	move.l	a4,a1
	bsr	v_minus
	move.l	a4,a0
	move.l	#$a00,d0
	bsr	v_times
	move.l	a2,a0
	move.l	a4,a1
	bsr	v_plus
	move.w	d4,d0
	bsr	F_2d1c9
	move.w	d4,d0
	moveq	#9,d1
	bsr	F_457a6
	addq.w	#1,d7
	bra.s	.l
.f:	lea	12(sp),sp
	LEAVE

; d0.w = i : order 0, modes 5 and 8 (0x4264a), according to the stage (C364) : 10 cruise towards the point of
; the order (ADC4 + 0xC i), enemy within 14 000 -> 11, further than 8 000 from the point -> 8 ; 8 back to
; the point (within 3 000 -> 10) ; 11 attack of the target (lost : a new one, else 10 ; within
; 10 000 : 0x4567e, not modelled) ; -1 -> 11 ; others : mode -1 (0x41e94).
F_4264a:
	ENTER
	move.w	d0,d4
	OB	O_TARGET,d4,d5		; di
	move.w	d4,d0
	mulu.w	#$c,d0
	add.w	#$adc4,d0
	lea	(a5,d0.l),a2		; point of the order
	OW	O_C364,d4,d0
	cmp.w	#10,d0
	bne	.e8
	move.w	d4,d0
	bsr	F_4593e
	bsr	.seek
	bne	.f
	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27de1
	cmp.w	#$1f40,d0
	ble	.f
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_457fa
	bra	.f
.e8:	cmp.w	#8,d0
	bne.s	.e11
	move.w	d4,d0
	bsr	F_4593e
	bsr	.seek
	bne	.f
	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27e41
	cmp.w	#$bb8,G_DIST(a5)
	bge.s	.e8b
	move.w	d4,d0
	moveq	#$a,d1
	bsr	F_457fa
	bra	.f
.e8b:	move.w	d4,d0
	move.l	a2,a0
	bsr	p_aim_point
	move.w	d4,d0
	moveq	#7,d1
	bsr	F_4522e
	bra	.f
.e11:	cmp.w	#11,d0
	bne.s	.em
	move.w	d4,d0
	bsr	F_4596c
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq.s	.e11b
	bsr	.seek
	bne.s	.f
	move.w	d4,d0			; (0x45821 : manoeuvre finished, stage 10)
	moveq	#-1,d1
	bsr	F_45841
	OWS	O_C364,d4,#$a,d0
	bra.s	.f
.e11b:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	cmp.w	#$2710,G_DIST(a5)
	bge.s	.e11c
	move.w	d4,d0			; (target within 10 000 : the group scatters)
	bsr	F_4567e
	bra.s	.f
.e11c:	move.w	d4,d0
	bsr	F_45440
	tst.b	d0
	beq.s	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra.s	.f
.em:	cmp.w	#-1,d0
	bne.s	.ea
	move.w	d4,d0
	moveq	#$b,d1
	bsr	F_457fa
	bra.s	.f
.ea:	move.w	d4,d0			; (0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	LEAVE
.seek:				; enemy within 14 000 -> stage 11 (Z = 0 if found)
	move.w	d4,d0
	move.w	#$36b0,d1
	moveq	#$b,d2
	bsr	F_4260f
	tst.w	d0
	rts
; d0.w = i -> d0 = target (chasing, else valid target, else a new one).
F_42069:
	ENTER
	move.w	d0,d4
	bsr	F_45500
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.b
	OB	O_TARGET,d4,d0
	cmp.w	d5,d0
	beq	.b
	move.b	d5,O_TARGET(a5,d4.w)
	bra	.f
.b:	move.w	d4,d0
	bsr	F_46388
	tst.w	d0
	bne	.f
	move.w	d4,d0
	bsr	F_43e60
.f:	OB	O_TARGET,d4,d0
	ext.l	d0
	LEAVE
; d0.w = i -> d0 = target (order 2 : the leader's if the health allows it, else 0x42069).
F_420b3:
	ENTER
	move.w	d0,d4
	OW	O_GROUP,d4,d0
	bsr	F_45353
	move.w	d0,d5			; p
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	bsr	F_42069
	move.b	d0,O_TARGET(a5,d4.w)
	bra	.r
.a:	OW	O_TYPE,d5,d0
	cmp.w	#1,d0
	beq	.b
	OW	O_GROUP,d4,d0
	bsr	F_45f97
	tst.w	d0
	beq	.c
.b:	move.w	d4,d0
	bsr	F_42069
	bra	.r
.c:	move.w	d4,d0
	bsr	F_4646e
	move.w	d0,d6			; h
	OW	O_PILOT,d4,d1
	cmp.w	#4,d1
	ble	.c1
	moveq	#4,d1
.c1:	tst.w	d1
	bge	.c2
	moveq	#0,d1
.c2:	muls.w	#15,d1
	moveq	#70,d0
	sub.w	d1,d0
	cmp.w	d0,d6
	ble	.d
	move.b	d5,O_TARGET(a5,d4.w)
	OW	O_TEAM,d5,d0
	OW	O_TEAM,d4,d1
	cmp.w	d1,d0
	bne	.r
	move.b	#-1,O_TARGET(a5,d4.w)
	bra	.r
.d:	move.w	d4,d0
	bsr	F_46388
	tst.w	d0
	beq	.e
	bsr	percent
	cmp.w	#3,d0
	ble	.e
	move.w	d4,d0
	bsr	F_42069
	bra	.r
.e:	move.b	d5,O_TARGET(a5,d4.w)
.r:	OB	O_TARGET,d4,d0
	ext.l	d0
	LEAVE

; --- choice of the manoeuvre (11DF) -----------------------------------------------------------------
F_44541:				; d0.w = i -> aggressiveness in 3 levels
	move.b	O_ENL(a5,d0.w),d1
	moveq	#0,d0
	cmp.b	#15,d1
	blt	.f
	moveq	#1,d0
	cmp.b	#30,d1
	blt	.f
	moveq	#2,d0
.f:	rts
; d0.w = i -> d0 = random manoeuvre from the pilot's list (pointer DGROUP:3200).
F_44565:
	move.l	d4,-(sp)
	OW	O_PILOT,d0,d0
	add.w	d0,d0
	moveq	#0,d4
	move.w	$3200(a5,d0.w),d4	; p
	moveq	#0,d0			; n
	move.l	d4,d1
.n:	cmp.b	#$ff,(a5,d1.l)
	beq	.t
	addq.w	#1,d0
	addq.w	#1,d1
	and.l	#$ffff,d1
	bra	.n
.t:	bsr	m_random
	add.w	d0,d4
	move.b	(a5,d4.l),d0
	ext.w	d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; d0.w = i, d1.w = address of the row (threshold, manoeuvre A, B) -> d0 = manoeuvre (0x44740).
F_44740:
	ENTER
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5			; tab
	OW	O_MANOEUVRE,d4,d6	; cur
	moveq	#0,d7			; change
	cmp.w	#-1,d6
	bne	.a
	moveq	#1,d7
.a:	move.b	1(a5,d5.l),d0
	ext.w	d0
	cmp.w	d6,d0
	beq	.b
	move.b	2(a5,d5.l),d0
	ext.w	d0
	cmp.w	d6,d0
	beq	.b
	bsr	percent
	cmp.w	#10,d0
	bge	.b
	cmp.b	#45,1(a5,d5.l)
	bge	.b
	cmp.b	#45,2(a5,d5.l)
	bge	.b
	moveq	#1,d7
.b:	tst.w	d7
	bne	.c
	moveq	#100,d0
	bsr	m_random
	cmp.w	#5,d0
	bge	.r
	moveq	#1,d7
.c:	moveq	#100,d0
	bsr	m_random
	move.b	(a5,d5.l),d1
	ext.w	d1
	cmp.w	d1,d0
	bge	.c2
	move.b	1(a5,d5.l),d6
	bra	.c3
.c2:	move.b	2(a5,d5.l),d6
.c3:	ext.w	d6
.r:	move.w	d6,d0
	ext.l	d0
	LEAVE
; d0.w = i, d1.w = situation -> manoeuvre (pilots of team 1 : table 3627).
F_447f2:
	ENTER
	move.w	d0,d4
	OW	O_PILOT,d4,d5
	muls.w	#$51,d5
	mulu.w	#9,d1
	add.w	d1,d5
	move.w	d4,d0
	bsr	F_44541
	mulu.w	#3,d0
	add.w	d0,d5
	add.w	#$3627,d5
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_44740
	cmp.w	#$2d,d0
	bne	.a
	moveq	#$1d,d0
	bra	.f
.a:	cmp.w	#$2e,d0
	bne	.f
	move.w	d4,d0
	bsr	F_44565
.f:	LEAVE
; d0.w = i, d1.w = situation -> manoeuvre of a pilot without a table (0x44596).
F_44596:
	ENTER
	move.w	d0,d4
	move.w	d1,d5			; sit
	moveq	#1,d6			; new
	moveq	#100,d0
	bsr	m_random
	cmp.w	#3,d0
	blt	.a
	OW	O_MANOEUVRE,d4,d0
	cmp.w	#-1,d0
	beq	.a
	moveq	#0,d6
.a:	move.w	d4,d0
	bsr	F_44541
	cmp.w	#2,d0
	bne	.b
	moveq	#$15,d0
	bra	.f
.b:	OW	O_SITUATION,d4,d0
	cmp.w	d5,d0
	beq	.b1
	moveq	#100,d0
	bsr	m_random
	cmp.w	#20,d0
	bge	.c
.b1:	tst.w	d6
	bne	.c
	cmp.w	#0,d5
	beq	.b2
	cmp.w	#3,d5
	beq	.b2
	cmp.w	#4,d5
	beq	.b2
	cmp.w	#7,d5
	bne	.c
.b2:	OW	O_MANOEUVRE,d4,d0
	bra	.f
.c:	OW	O_PILOT,d4,d7		; lvl
	tst.w	d5
	bne	.s1
	OB	O_TARGET,d4,d0		; situation 0
	OW	O_TYPE,d0,d0
	cmp.w	#13,d0
	bne	.s0
	moveq	#$1d,d0
	bra	.f
.s0:	bsr	percent
	move.w	d7,d1
	mulu.w	#5,d1
	add.w	#60,d1
	cmp.w	d1,d0
	bge	.lst
	moveq	#$28,d0
	bra	.f
.s1:	cmp.w	#1,d5
	bne	.s2
	moveq	#$e,d0
	bra	.f
.s2:	cmp.w	#2,d5
	bne	.s3
	moveq	#$27,d0
	bra	.f
.s3:	cmp.w	#3,d5
	bne	.s4
	move.w	d4,d0
	bsr	F_46513
	cmp.w	#-1,d0
	beq	.lst
	bsr	percent
	cmp.w	#10,d0
	bge	.lst
	moveq	#$16,d0
	bra	.f
.s4:	cmp.w	#4,d5
	bne	.s5
	moveq	#100,d0
	bsr	m_random
	move.w	d7,d1
	mulu.w	#20,d1
	add.w	#30,d1
	cmp.w	d1,d0
	bge	.lst
	moveq	#$1d,d0
	bra	.f
.s5:	cmp.w	#5,d5
	bne	.s6
	moveq	#$1a,d0
	bra	.f
.s6:	cmp.w	#6,d5
	bne	.s7
	moveq	#$d,d0
	cmp.w	#2,d7
	blt	.f
	moveq	#$f,d0
	bra	.f
.s7:	cmp.w	#7,d5
	beq	.lst
	cmp.w	#8,d5
	bne	.s9
	moveq	#$2a,d0
	bra	.f
.s9:	moveq	#$e,d0
	bra	.f
.lst:	move.w	d4,d0
	bsr	F_44565
.f:	ext.l	d0
	LEAVE
; d0.w = i, d1.w = situation : new manoeuvre (tables of the named pilots 320A, 3627, or
; 0x44596).
F_44859:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	OW	O_MANOEUVRE,d4,d6	; cur
	OB	O_D1A2,d4,d7		; k
	cmp.w	#-1,d7
	bne	.t
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	bne	.s
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_447f2
	bra	.r
.s:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_44596
	bra	.r
.t:	muls.w	#$51,d7
	mulu.w	#9,d5
	add.w	d5,d7
	move.w	d4,d0
	bsr	F_44541
	mulu.w	#3,d0
	add.w	d0,d7
	add.w	#$320a,d7
	move.w	d4,d0
	move.w	d7,d1
	bsr	F_44740
.r:	cmp.w	d0,d6
	beq	.f
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_45841
.f:	LEAVE
; d0.w = i, d1.w = situation : aggressiveness (byte BE4E) according to the situation and the health.
F_448ed:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	OW	O_PILOT,d4,d6		; lvl
	move.b	$37bc(a5,d6.w),d7	; base (byte)
	OB	O_ENL,d4,d0		; a
	cmp.w	#-1,d5
	beq	.m2
	cmp.w	#2,d5
	bne	.a
.m2:	sub.b	$37ce(a5,d6.w),d0
	bra	.e
.a:	cmp.w	#3,d5
	beq	.p
	cmp.w	#4,d5
	beq	.p
	cmp.w	#7,d5
	bne	.b
.p:	add.b	d7,d0
	bra	.e
.b:	cmp.w	#5,d5
	bne	.c
	sub.b	d7,d0
	bra	.e
.c:	cmp.w	#6,d5
	bne	.d
	move.b	d7,d1
	add.b	d1,d1
	add.b	d1,d0
	bra	.e
.d:	cmp.w	#8,d5
	bne	.e
	ext.w	d0
	ext.l	d0
	divs.w	#2,d0
.e:	move.b	d0,O_ENL(a5,d4.w)
	move.w	d4,d0
	bsr	F_4646e			; h
	move.b	O_ENL(a5,d4.w),d1
	cmp.w	#40,d0
	bge	.h1
	move.b	d7,d2
	add.b	d2,d2
	add.b	d2,d1
	bra	.h
.h1:	cmp.w	#75,d0
	bge	.h2
	ext.w	d1
	move.b	d7,d2
	ext.w	d2
	add.w	d2,d1
	cmp.w	#28,d1
	ble	.h
	moveq	#28,d1
	bra	.h
.h2:	cmp.b	#7,d1
	ble	.h
	moveq	#7,d1
.h:	move.b	d1,O_ENL(a5,d4.w)
	cmp.w	#6,d5
	bne	.g
	cmp.b	#30,d1
	blt	.g
	move.b	#29,O_ENL(a5,d4.w)
.g:	tst.b	O_ENL(a5,d4.w)
	bpl	.f
	clr.b	O_ENL(a5,d4.w)
.f:	LEAVE
; d0.w = i : aggressiveness according to the health (objects 12 and more only : without effect on the
; ships 0-9, the only ones calling it ; the rest, as in the original, is never reached).
F_444c9:
	cmp.w	#12,d0
	blt	.r
	ENTER
	move.w	d0,d4
	OW	O_PILOT,d4,d0
	tst.b	$37bc(a5,d0.w)
	bne	.a
	moveq	#100,d2
	bra	.b
.a:	move.w	d4,d0
	bsr	F_4646e
	move.w	d0,d2
.b:	moveq	#30,d0
	cmp.w	#30,d2
	blt	.e
	lea	.t1(pc),a0
	cmp.w	#75,d2
	blt	.c
	lea	.t2(pc),a0
.c:	bsr	F_46435
.e:	move.b	d0,O_ENL(a5,d4.w)
	LEAVE
.r:	rts
.t1:	dc.w	30,74,29,15
.t2:	dc.w	75,100,14,0
; d0.w = i : tactical situation towards the target (31C4 + 2 i), aggressiveness, manoeuvre.
F_449d4:
	ENTER
	move.w	d0,d4
	OB	O_TARGET,d4,d5		; c
	OB	O_ENL,d4,d0
	move.w	d0,-(sp)		; agr0
	moveq	#-1,d6			; sit
	moveq	#0,d7			; without
	move.w	d4,d0
	bsr	F_45589
	tst.w	d0
	beq	.a
	moveq	#6,d6
	bra	.sit
.a:	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.b
	moveq	#1,d7
	bra	.sit
.b:	OW	O_STATE,d5,d0
	cmp.w	#9,d0
	bne	.c
	moveq	#8,d6
	bra	.sit
.c:	moveq	#0,d6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	cmp.w	#8000,G_DIST(a5)
	ble	.c1
	moveq	#2,d6
	bra	.sit
.c1:	tst.b	O_C942(a5,d4.w)
	ble	.c2
	moveq	#7,d6
	bra	.sit
.c2:	cmp.w	#55,G_COS_I(a5)
	ble	.c3
	cmp.w	#-55,G_COS_J(a5)
	bge	.c3
	moveq	#5,d6
	bra	.sit
.c3:	cmp.w	#75,G_COS_I(a5)
	ble	.c4
	cmp.w	#75,G_COS_J(a5)
	ble	.c4
	moveq	#4,d6
	bra	.sit
.c4:	cmp.w	#-60,G_COS_I(a5)
	bge	.c5
	cmp.w	#85,G_COS_J(a5)
	ble	.c5
	cmp.w	#7000,G_DIST(a5)
	bge	.c5
	moveq	#3,d6
	bra	.sit
.c5:	OL	O_SETPOINT,d5,d0
	cmp.l	#$14,d0
	bge	.sit
	moveq	#1,d6
.sit:	move.w	d4,d0
	move.w	d6,d1
	bsr	F_448ed
	cmp.w	#-1,d6
	beq	.d
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_44859
	bra	.radio
.d:	tst.w	d7
	beq	.radio
	move.w	d4,d0
	move.w	#16000,d1
	bsr	F_45afa
	tst.w	d0
	bne	.d1
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
	bra	.d2
.d1:	move.w	d4,d0
	bsr	F_43e60
.d2:	move.w	d4,d0
	bsr	F_444c9
.radio:	cmp.w	G_WINGMAN(a5),d4		; the designated wingman : radio messages
	bne	.over
	cmp.w	#12,O_TYPE(a5)
	bne	.over
	move.w	G_WINGMAN(a5),d0
	cmp.b	#-1,O_D236(a5,d0.w)
	bne	.over
	cmp.w	#15,(sp)
	bge	.r1
	cmp.b	#15,O_ENL(a5,d4.w)
	blt	.r1
	move.w	d4,d0			; became aggressive : message 4
	moveq	#4,d1
	bsr	F_24410
	bra	.over
.r1:	moveq	#0,d0
	bsr	F_4646e
	move.w	d0,d5			; h0
	bsr	c_rand
	mulu.w	#1000,d0
	moveq	#15,d1
	lsr.l	d1,d0
	cmp.w	#4,d0
	bge	.over
	cmp.w	#35,d5
	bge	.over
	move.w	d4,d0			; the player weakens : 8 if the wingman is better, else 4
	bsr	F_4646e
	moveq	#4,d1
	cmp.w	d5,d0
	ble	.r2
	moveq	#8,d1
.r2:	move.w	d4,d0
	bsr	F_24410
.over:	addq.l	#2,sp
	OWS	O_SITUATION,d4,d6,d0
	LEAVE

; --- aiming (110B) ---------------------------------------------------------------------------------
; a0 = vector -> d0 = length (0 : zero), d1 = azimuth, d2 = elevation (0x27262 ; a zero vector : the
; original writes neither, its callers read uninitialised variables : here 0).
p_spherical:
	movem.l	d4-d5/a2,-(sp)
	move.l	a0,a2
	bsr	m_long
	move.l	d0,d4			; L
	bne.s	.n
	moveq	#0,d1
	moveq	#0,d2
	bra	.f
.n:
	move.l	(a2),d0
	move.l	8(a2),d1
	bsr	m_hypot
	move.l	d0,d1
	move.l	8(a2),d0
	bsr	m_fdiv
	bsr	m_acos
	move.w	d0,d5			; azimuth
	tst.l	(a2)
	bpl	.a
	neg.w	d5
.a:	move.l	4(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	bsr	m_acos
	sub.w	#90,d0
	move.w	d0,d2
	ext.l	d2
	move.w	d5,d1
	ext.l	d1
	move.l	d4,d0
.f:	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = k, a0 = vector (world) : yaw and pitch angles aimed to bring the
; nose of i on the vector, within k degrees (0x28149 / 0x28026, mode : byte B84A + i) ; d0 = 1 if
; the vector is zero.
p_aim_vec:
	ENTER_L 12
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; c : vector in the frame of i
	bsr	v_frame
	cmp.b	#1,O_B84A(a5,d4.w)
	bne	.m0
	lea	-12(a6),a0		; mode 1 : azimuth, elevation
	bsr	p_spherical
	tst.l	d0
	beq	.nul
	move.w	d1,d6			; a
	move.w	d2,d7			; b
	tst.w	d6
	ble	.m1
	sub.w	d5,d6
	bra	.scr
.m1:	add.w	d5,d6
	bra	.scr
.m0:	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,a2			; L
	tst.l	d0
	beq	.nul
	move.l	-12(a6),d0
	move.l	-4(a6),d1
	bsr	m_hypot
	move.l	d0,d1
	move.l	-12(a6),d0
	bsr	m_fdiv
	bsr	m_asin
	move.w	d0,d6			; a
	move.l	-8(a6),d0
	move.l	a2,d1
	bsr	m_fdiv
	bsr	m_asin
	move.w	d0,d7
	neg.w	d7			; b
	tst.l	-4(a6)			; target behind
	bpl	.k
	neg.w	d6
	tst.w	d7
	ble	.b1
	add.w	#180,d7
	bra	.k
.b1:	sub.w	#180,d7
.k:	tst.w	d7
	ble	.k1
	sub.w	d5,d7
	bra	.scr
.k1:	add.w	d5,d7
.scr:	move.w	d6,d0
	neg.w	d0
	bsr	angle180
	OWS	O_AIMED_L,d4,d0,d1
	move.w	d7,d0
	neg.w	d0
	bsr	angle180
	OWS	O_AIMED_T,d4,d0,d1
	moveq	#0,d0
	bra	.f
.nul:	moveq	#1,d0
.f:	LEAVE_L
; d0.w = i, a0 = point : aim at the point (0x28177).
p_aim_point:
	movem.l	d4,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.l	sp,a1
	bsr	v_copy
	OV	O_POS,d4,a0,d0
	move.l	sp,a1
	bsr	v_minus
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_aim_vec
	lea	12(sp),sp
	movem.l	(sp)+,d4
	rts
F_281ac:				; d0.w = i, d1.w = j : aim at object j
	OV	O_POS,d1,a0,d1
	bra	p_aim_point
; d0.w = i, d1.w = j : aim behind j (0x28205, radius + 500) ; above (0x28268).
F_28205:
	moveq	#0,d2
	bra	p_aim_shifted
F_28268:
	moveq	#1,d2
p_aim_shifted:
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copy
	OW	O_RADIUS,d5,d0
	add.w	#500,d0
	OV	O_TOP,d5,a1,d1
	tst.w	d2
	bne	.d
	neg.w	d0
	OV	O_FRONT,d5,a1,d1
.d:	move.l	sp,a0
	bsr	v_shift
	move.w	d4,d0
	move.l	sp,a0
	bsr	p_aim_point
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i, d1.w = s : axes of s = axes of i (0x27bc4).
F_27bc4:
	movem.l	a2-a3,-(sp)
	OV	O_RIGHT,d0,a2,d0
	OV	O_RIGHT,d1,a3,d1
	moveq	#3-1,d0
.v:	move.l	a2,a0
	move.l	a3,a1
	bsr	v_copy
	lea	O_TOP-O_RIGHT(a2),a2
	lea	O_TOP-O_RIGHT(a3),a3
	dbra	d0,.v
	movem.l	(sp)+,a2-a3
	rts

; --- execution of the manoeuvres (1205, 11E9) -------------------------------------------------------
F_465fb:				; d0.w = i : end of the manoeuvre
	move.l	d0,-(sp)
	moveq	#-1,d1
	bsr	F_4588f
	move.l	(sp)+,d0
	moveq	#-1,d1
	bra	F_45841
F_45865:				; d0.w = i, d1.w = manoeuvre
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_MANOEUVRE,d4,d2
	cmp.w	d1,d2
	beq	.f
	bsr	F_45841
	move.w	d4,d0
	bsr	F_2d1c9
.f:	move.l	(sp)+,d4
	rts
F_46709:				; d0.w = i : next stage
	OW	O_MANOEUVRE,d0,d1
	cmp.w	#-1,d1
	beq	.f
	addq.b	#1,O_STAGE(a5,d0.w)
.f:	rts
F_4593e:				; d0.w = i : set point towards the cruise speed of the class
	move.l	d0,-(sp)
	bsr	fiche
	move.w	$16(a0),d1
	ext.l	d1
	asl.l	#8,d1
	move.l	(sp)+,d0
	bra	o_to
F_45a3b:				; d0.w = dmin -> 1 if G_DIST < dmin and G_COS_J < -50
	cmp.w	G_DIST(a5),d0
	ble	.non
	cmp.w	#-50,G_COS_J(a5)
	bge	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
F_44b9c:				; d0.w = i, d1.w = d : keep the distance d
	cmp.w	G_DIST(a5),d1
	bge	.a
	bra	F_4596c
.a:	beq	.b
	bra	F_458e1
.b:	OB	O_TARGET,d0,d1
	OL	O_SETPOINT,d1,d1
	bra	o_to
F_2f87d:				; d0.w = i : state 3 for 10 steps
	OWS	O_TIMER,d0,#10,d1
	moveq	#3,d1
	bra	F_4588f
; d0.w = i -> d0 = acceleration of the class (+0x1C, + a third if byte D1A2 > 8) (0x26bda).
F_26bda:
	move.w	d0,d2
	bsr	fiche
	move.l	$1c(a0),d0
	cmp.w	#10,d2
	bge	.f
	cmp.b	#8,O_D1A2(a5,d2.w)
	ble	.f
	move.l	d0,d1
	divs.l	#3,d1
	add.l	d1,d0
.f:	rts
; d0.w = i, d1.w = lim : yaw and pitch angles bounded to +-lim.
F_4522e:
	add.w	d0,d0
	move.w	d1,d2
	neg.w	d2
	lea	O_AIMED_L(a5,d0.w),a0
	bsr	.b
	lea	O_AIMED_T(a5,d0.w),a0
.b:	cmp.w	(a0),d1
	bge	.b1
	move.w	d1,(a0)
	rts
.b1:	cmp.w	(a0),d2
	ble	.b2
	move.w	d2,(a0)
.b2:	rts
; d0.w = i, d1.w = j -> d0 = roll to align the top of i with that of j (0x27f90).
F_27f90:
	movem.l	d4-d5/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OV	O_TOP,d4,a2,d0
	move.l	a2,a0
	OV	O_RIGHT,d5,a1,d0
	bsr	m_scal
	move.l	d0,(sp)
	move.l	a2,a0
	OV	O_TOP,d5,a1,d0
	bsr	m_scal
	move.l	d0,4(sp)
	clr.l	8(sp)
	move.l	sp,a0
	bsr	m_norm
	move.l	4(sp),d0
	bsr	m_acos
	tst.l	(sp)
	bmi	.a
	neg.w	d0
	add.w	#360,d0
.a:	bsr	angle180
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = d, d2 = c (long) : set point towards c, directly or by steps (0x44018).
F_44018:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.l	d2,d6
	OL	O_SETPOINT,d4,d0
	bsr	en_word
	cmp.w	#1,d0
	bge	.a
	moveq	#1,d0
.a:	moveq	#0,d7
	move.w	d5,d7
	divu.w	d0,d7			; q = d / max(...) (unsigned)
	and.l	#$ffff,d7
	move.w	d4,d0
	bsr	F_26bda
	muls.l	d7,d0			; e
	OL	O_SETPOINT,d4,d1
	move.l	d6,d2
	sub.l	d1,d2
	abs_l	d2
	sub.l	d2,d0			; h
	bgt	.b
	move.w	d4,d0
	move.l	d6,d1
	bsr	o_to
	bra	.f
.b:	cmp.l	#$3200,d0
	bge	.c
	move.w	d4,d0
	move.l	#$100,d1
	bsr	o_setpoint
	bra	.f
.c:	move.w	d4,d0
	bsr	F_26bda
	move.l	d0,d1
	move.w	d4,d0
	bsr	o_setpoint
.f:	movem.l	(sp)+,d4-d7
	rts
; d0.w = i, a0 = point, d1.w = j : keep the formation at the point (0x440ed).
p_formation:
	ENTER_L 40
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; p
	bsr	v_copy
	moveq	#0,d7			; flag
	OL	O_SETPOINT,d5,d0	; c = max(set point of j - 0x200, 0)
	sub.l	#$200,d0
	bpl	.c
	moveq	#0,d0
.c:	move.l	d0,-40(a6)
	OV	O_FRONT,d5,a0,d0	; t1 = front of j x (15 x set point of j)
	lea	-24(a6),a1
	bsr	v_copy
	OL	O_SETPOINT,d5,d0
	muls.l	#15,d0
	lea	-24(a6),a0
	bsr	v_times
	lea	-12(a6),a0		; t2 = p + t1
	lea	-36(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	lea	-36(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-36(a6),a0
	bsr	F_27e41
	move.w	G_COS_I(a5),d6		; cos1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_27e41
	tst.w	G_COS_I(a5)
	bge	.d
	move.w	d4,d0
	moveq	#0,d1
	bsr	o_to
	OL	O_SETPOINT,d5,d0
	bsr	en_word
	cmp.w	#1,d0
	bge	.d1
	moveq	#1,d0
.d1:	move.w	G_DIST(a5),d1
	ext.l	d1
	divs.w	d0,d1
	cmp.w	#$31,d1
	ble	.e
	moveq	#1,d7
	bra	.e
.d:	cmp.w	#175,G_DIST(a5)
	ble	.e
	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
.e:	move.w	d4,d0
	move.w	G_DIST(a5),d1
	move.l	-40(a6),d2
	bsr	F_44018
	cmp.w	#85,G_COS_I(a5)
	ble	.g
	cmp.w	#175,G_DIST(a5)
	ble	.g
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27f90
	OWS	O_AIMED_R,d4,d0,d1
.g:	tst.w	d7
	beq	.h
	lea	G_VEC(a5),a0
	lea	-36(a6),a1
	bsr	v_copy
	move.w	d4,d0
	moveq	#0,d1
	lea	-36(a6),a0
	bsr	p_aim_vec
.h:	cmp.w	#175,G_DIST(a5)
	bge	.k
	cmp.w	#90,d6
	ble	.i
	move.w	d5,d0			; in place : axes and speed of j
	move.w	d4,d1
	bsr	F_27bc4
	move.w	d4,d0
	bsr	F_2d1c9
	OL	O_SETPOINT,d5,d1
	move.w	d4,d0
	bsr	o_to
	bra	.f
.i:	move.w	d4,d0
	moveq	#0,d1
	lea	-24(a6),a0
	bsr	p_aim_vec
.k:	cmp.w	#600,G_DIST(a5)
	bge	.f
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_4522e
.f:	LEAVE_L

; --- the manoeuvres : d0.w = i, d1.w = j (target) ; d4 = i, d5 = j -----------------------------------
MAN	macro				; entry of a manoeuvre
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	endm
STAGE	macro				; \1 = stage (byte BEA8 + i, signed word)
	OB	O_STAGE,d4,\1
	endm

F_476b7:				; manoeuvre 2 : break away
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	moveq	#10,d2
	cmp.w	#80,G_COS_I(a5)
	ble	.a0
	moveq	#40,d2
.a0:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_43af5
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	OW	O_RADIUS,d5,d0
	mulu.w	#3,d0
	cmp.w	G_DIST(a5),d0
	bge	.b
	move.w	d4,d0			; far enough : random turn and end
	moveq	#8,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.b:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.c
	cmp.w	#80,G_COS_I(a5)
	ble	.b1
	move.w	d4,d0
	move.w	d5,d1
	moveq	#40,d2
	bsr	F_43af5
	bra	.c
.b1:	cmp.w	#-65,G_COS_I(a5)
	blt	.b2
	moveq	#100,d0
	bsr	m_random
	cmp.w	#4,d0
	bge	.c
.b2:	move.w	d4,d0
	moveq	#16,d1
	bsr	F_43ed8
.c:	move.w	G_DIST(a5),d0
	cmp.w	G_SAFETY(a5),d0
	ble	.c1
	moveq	#100,d0
	bsr	m_random
	cmp.w	#10,d0
	bge	.max
.c1:	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.f
.max:	move.w	d4,d0
	bsr	F_4596c
.f:	LEAVE
; d0.w = i, d1.w = j, d2.w = a : yaw -35 / +35 alternately, cycle of 6 stages (0x4754c).
F_4754c:
	MAN
	move.w	d2,d6			; a
	moveq	#1,d7			; di
	move.w	d4,d0
	bsr	F_4596c
	STAGE	d0
	ext.l	d0
	divs.w	#6,d0
	swap	d0			; remainder (sign of the dividend)
	tst.w	d0
	bne	.r3
	OWS	O_AIMED_L,d4,#-35,d1
	OWS	O_AIMED_T,d4,d6,d1
	bra	.over
.r3:	cmp.w	#3,d0
	bne	.r1
	OWS	O_AIMED_L,d4,#35,d1
	neg.w	d6
	OWS	O_AIMED_T,d4,d6,d1
	bra	.over
.r1:	cmp.w	#1,d0
	beq	.r14
	cmp.w	#4,d0
	bne	.r2
.r14:	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	OWS	O_C34E,d4,#0,d1
	bra	.over
.r2:	cmp.w	#2,d0
	beq	.r25
	cmp.w	#5,d0
	bne	.over
.r25:	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	moveq	#0,d7
	cmp.w	#4,O_C34E(a5,d1.w)
	blt	.over
	moveq	#1,d7
.over:	STAGE	d0
	cmp.w	#12,d0
	blt	.d
	move.w	d4,d0
	bsr	F_465fb
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	LEAVE
F_47602:				; manoeuvre 24
	moveq	#0,d2
	bra	F_4754c
F_47617:				; manoeuvre 34
	moveq	#35,d2
	bra	F_4754c
F_47304:				; manoeuvre 29 : chase
	MAN
	move.w	d4,d0
	bsr	F_4593e
	moveq	#0,d6			; di
	OW	O_AIMED_T,d4,d0
	OW	O_AIMED_L,d4,d1
	or.w	d1,d0
	bne	.t
	moveq	#1,d6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.t:	move.w	d4,d0
	bsr	F_45c3f
	LEAVE
F_46f4d:				; manoeuvre 39 : aim at j at maximum speed
	MAN
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.b:	moveq	#100,d0
	bsr	m_random
	cmp.w	#4,d0
	bge	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_43ed8
.f:	LEAVE
F_470dc:				; manoeuvre 26 : close in on j and fire
	MAN
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	OW	O_RADIUS,d4,d1
	mulu.w	#6,d1
	OW	O_RADIUS,d5,d0
	add.w	d0,d1
	asr.w	#1,d1
	move.w	d4,d0
	bsr	F_44b9c
	move.w	d4,d0
	bsr	F_45c3f
	LEAVE
F_4712d:				; manoeuvre 40
	MAN
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	OW	O_RADIUS,d5,d0
	add.w	#2000,d0
	bsr	F_45a3b
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_470dc
	bra	.f
.b:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	cmp.w	#80,G_COS_J(a5)
	ble	.c
	bsr	F_28268
	bra	.f
.c:	bsr	F_28205
.f:	LEAVE
F_46ca9:				; manoeuvre 12 : afterburner then half turn
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.next
.a:	cmp.w	#1,d0
	bne	.b
	OW	O_STATE,d4,d0
	cmp.w	#-1,d0
	bne	.f
	OWS	O_AIMED_L,d4,#180,d0
.next:	move.w	d4,d0
	bsr	F_46709
	bra	.f
.b:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
; d0.w = i, d1.w = angle : first stage, yaw = angle ; then, turn finished -> end.
p_quarter:
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	OWS	O_AIMED_L,d4,d5,d0
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_46fab:				; manoeuvre 17 : quarter turn
	moveq	#90,d1
	bra	p_quarter
F_46fe6:				; manoeuvre 23 : quarter turn on the other side
	moveq	#-90,d1
	bra	p_quarter
F_46902:				; manoeuvre 8 : two half turns in pitch
	MAN
	move.w	d4,d0
	bsr	F_4593e
	STAGE	d0
	tst.w	d0
	beq	.n02
	cmp.w	#2,d0
	bne	.n1
.n02:	OWS	O_AIMED_T,d4,#180,d0
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.n1:	cmp.w	#1,d0
	bne	.n3
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.n1b
	move.w	d4,d0
	bsr	F_46709
.n1b:	move.w	d4,d0
	bsr	F_4593e
	bra	.f
.n3:	cmp.w	#3,d0
	bne	.over
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
.over:	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_46d0a:				; manoeuvre 19 : afterburner until its end
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	OW	O_STATE,d4,d0
	cmp.w	#-1,d0
	bne	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_47372:				; manoeuvres 27, 30, 36, 45
	cmp.w	#80,G_COS_J(a5)
	blt	F_47304
	bra	F_4712d
F_47397:				; manoeuvre 18
	MAN
	OW	O_TYPE,d5,d0
	cmp.w	#13,d0
	bne	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_47372
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.b:	move.w	d4,d0
	cmp.w	#3000,G_DIST(a5)
	ble	.c
	bsr	F_4593e
	bra	.d
.c:	bsr	F_458e1
.d:	move.w	d4,d0
	bsr	F_45c3f
.f:	LEAVE
F_474d6:				; manoeuvre 37
	MAN
	cmp.w	#2000,G_DIST(a5)
	ble	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	cmp.w	#700,G_DIST(a5)
	bge	.max
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.b
.max:	move.w	d4,d0
	bsr	F_4596c
.b:	tst.w	G_COS_I(a5)
	ble	.f
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	moveq	#20,d2
	cmp.w	G_COS_I(a5),d2
	ble	.c
	move.w	G_COS_I(a5),d2
.c:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_43af5
.f:	LEAVE
; d0.w -> d0 = (random(2) x 2 - 1) x d0 (random side).
side_random:
	move.l	d4,-(sp)
	move.w	d0,d4
	moveq	#2,d0
	bsr	m_random
	add.w	d0,d0
	subq.w	#1,d0
	muls.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
F_46e03:				; manoeuvre 15 : half turn in yaw, on a random side
	MAN
	move.w	d4,d0
	bsr	F_4596c
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	#180,d0
	bsr	side_random
	OWS	O_AIMED_L,d4,d0,d1
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_473f4:				; manoeuvre 31 : barrel roll while waiting for the shot
	OW	O_BB8E,d0,d2
	tst.w	d2
	ble	F_47304
	OWS	O_AIMED_R,d0,#45,d2
	rts
F_47280:				; manoeuvre 41
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	cmp.w	#1,d0
	bne	.b
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a1
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a1:	move.w	d4,d0
	bsr	F_4596c
	bra	.f
.b:	OW	O_STATE,d4,d0
	cmp.w	#-1,d0
	bne	.c
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.c:	cmp.w	#95,G_COS_I(a5)
	ble	.f
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_43ed8
.f:	LEAVE
; d0.w = i -> d0 = firing of the first weapon of category 11 (decoy...), or -1 (0x2f67e).
F_2f67e:
	ENTER
	move.w	d0,d4
	moveq	#0,d5			; k
.k:	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_WEAPONS(a5,d0.l),a2
	move.b	(a2),d0
	ext.w	d0
	cmp.w	d0,d5
	bge	.non
	move.w	d5,d0
	mulu.w	#5,d0
	move.w	1(a2,d0.w),d0		; type of the weapon
	bsr	record_class
	cmp.w	#11,2(a0)
	bne	.n
.shot:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2f228
	bra	.f
.n:	addq.w	#1,d5
	bra	.k
.non:	moveq	#-1,d0
.f:	LEAVE
F_4680a:				; manoeuvre 4 : maximum speed, C34E steps
	MAN
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d1
	add.w	d1,d1
	move.w	O_C34E(a5,d1.w),d0
	subq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#1,d0
	bge	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_468c3:				; manoeuvre 5 : cruise speed for one step
	MAN
	move.w	d4,d0
	bsr	F_4593e
	move.w	d4,d1
	add.w	d1,d1
	tst.w	O_C34E(a5,d1.w)
	bne	.a
	move.w	#2,O_C34E(a5,d1.w)
.a:	subq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#1,O_C34E(a5,d1.w)
	bgt	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_47238:				; manoeuvre 6 : aim, decoy if j is ahead and close
	MAN
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	cmp.w	#75,G_COS_I(a5)
	ble	.f
	cmp.w	#6000,G_DIST(a5)
	bge	.f
	move.w	d4,d0
	bsr	F_2f67e
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_46d45:				; manoeuvres 7, 20 : wide turn then afterburner
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#90,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	cmp.w	#1,d0
	bne	.b
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a1
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a1:	move.w	d4,d0
	bsr	F_4596c
	bra	.f
.b:	cmp.w	#2,d0
	bne	.f
	OW	O_STATE,d4,d0
	cmp.w	#-1,d0
	bne	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_46988:				; manoeuvre 9 : states 5 then 3
	MAN
	moveq	#1,d7			; di
	STAGE	d6
	tst.w	d6
	bne	.a
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	bra	.d
.a:	cmp.w	#1,d6
	beq	.a13
	cmp.w	#3,d6
	bne	.b
.a13:	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	moveq	#0,d7
	cmp.w	#3,O_C34E(a5,d1.w)
	ble	.d
	moveq	#1,d7
	cmp.w	#1,d6
	bne	.a3
	clr.w	O_C34E(a5,d1.w)
	bra	.d
.a3:	move.w	d4,d0
	bsr	F_465fb
	bra	.d
.b:	cmp.w	#2,d6
	bne	.d
	move.w	d4,d0
	bsr	F_2f87d
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	LEAVE
F_46a25:				; manoeuvre 10 (11 stages)
	MAN
	moveq	#1,d7			; di
	STAGE	d6
	move.w	d4,d3
	add.w	d3,d3			; (word index of i)
	tst.w	d6
	bne	.n1
	addq.w	#1,O_C34E(a5,d3.w)
	cmp.w	#4,O_C34E(a5,d3.w)
	bge	.n0b
	OL	O_SETPOINT,d5,d1
	move.w	d4,d0
	bsr	o_to
	lea	-12(sp),sp		; point at 2 x distance on the axis of j
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copy
	move.w	G_DIST(a5),d0
	add.w	d0,d0
	ext.l	d0
	OV	O_FRONT,d5,a1,d1
	move.l	sp,a0
	bsr	v_add_times
	move.w	d4,d0
	move.l	sp,a0
	bsr	p_aim_point
	lea	12(sp),sp
	moveq	#0,d7
	bra	.d
.n0b:	clr.w	O_C34E(a5,d3.w)
	bra	.d
.n1:	cmp.w	#1,d6
	bne	.n3
	move.w	d4,d0
	bsr	F_2d1c9
	move.w	#1000,d0
	bsr	F_45a3b
	tst.w	d0
	bne	.d
	move.w	d4,d0
	moveq	#$2b,d1
	bsr	F_45841
	move.b	#10,O_STAGE(a5,d4.w)
	moveq	#0,d7
	bra	.d
.n3:	cmp.w	#3,d6
	bne	.n4
	OL	O_SETPOINT,d4,d0
	OL	O_SETPOINT,d5,d1
	sub.l	d1,d0
	abs_l	d0
	cmp.l	#$200,d0		; (signed : s32(|d|))
	bge	.d
	OL	O_SETPOINT,d5,d1
	move.w	d4,d0
	bsr	o_to
	moveq	#0,d7
	bra	.d
.n4:	cmp.w	#4,d6
	bne	.n5
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	bra	.d
.n5:	cmp.w	#5,d6
	bne	.n69
	move.w	d4,d0
	bsr	F_2d1c9
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.d
.n69:	cmp.w	#6,d6
	beq	.n6
	cmp.w	#9,d6
	bne	.n7
.n6:	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	bra	.d
.n7:	cmp.w	#7,d6
	bne	.n8
	cmp.w	#85,G_COS_I(a5)
	ble	.n7b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2ea1d
.n7b:	move.w	d4,d3
	add.w	d3,d3
	addq.w	#1,O_C34E(a5,d3.w)
	cmp.w	#5,O_C34E(a5,d3.w)
	bgt	.d
	moveq	#0,d7
	bra	.d
.n8:	cmp.w	#8,d6
	bne	.n10
	move.w	d4,d0
	moveq	#35,d1
	bsr	F_43ed8
	bra	.d
.n10:	cmp.w	#10,d6
	bne	.d
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_4588f
	move.w	d4,d0
	moveq	#$e,d1
	bsr	F_45841
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	LEAVE
F_46bfe:				; manoeuvre 11
	MAN
	moveq	#1,d7
	STAGE	d6
	tst.w	d6
	bne	.a
	move.w	d4,d0
	moveq	#90,d1
	bsr	F_43ed8
	bra	.d
.a:	cmp.w	#1,d6
	bne	.b
	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	moveq	#0,d7
	cmp.w	#2,O_C34E(a5,d1.w)
	ble	.d
	moveq	#1,d7
	bra	.d
.b:	cmp.w	#2,d6
	bne	.c
	moveq	#0,d7
	cmp.w	#80,G_COS_J(a5)
	bgt	.b1
	moveq	#1,d7
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.d
.b1:	move.w	d4,d0
	bsr	F_465fb
	bra	.d
.c:	cmp.w	#3,d6
	bne	.d
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.d
	move.w	d4,d0
	bsr	F_465fb
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	LEAVE
F_4666f:				; manoeuvre 13 : 20 steps of random swerves
	MAN
	move.w	d4,d6
	add.w	d6,d6
	addq.w	#1,O_C34E(a5,d6.w)
	cmp.w	#20,O_C34E(a5,d6.w)
	ble	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	moveq	#2,d0
	bsr	m_random
	move.w	d0,d7
	moveq	#6,d0
	cmp.w	#2,d7
	bne	.b
	moveq	#10,d0
.b:	bsr	F_44de3
	mulu.w	#5,d0
	tst.w	d7
	bne	.c
	move.w	d0,O_AIMED_L(a5,d6.w)
	bra	.f
.c:	cmp.w	#1,d7
	bne	.e
	move.w	d0,O_AIMED_T(a5,d6.w)
	bra	.f
.e:	move.w	d0,O_AIMED_R(a5,d6.w)
.f:	LEAVE
F_46db4:				; manoeuvre 14 : half barrel roll
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	bsr	F_46709
	move.w	#180,d0
	bsr	side_random
	OWS	O_AIMED_R,d4,d0,d1
	bra	.f
.a:	OW	O_AIMED_R,d4,d0
	tst.w	d0
	bne	.b
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.b:	move.w	d4,d0
	bsr	F_4596c
.f:	LEAVE
F_46e55:				; manoeuvre 16 : turns and afterburners (6 stages)
	MAN
	moveq	#1,d7
	STAGE	d6
	tst.w	d6
	bne	.n1
	moveq	#120,d0
	bsr	side_random
	OWS	O_AIMED_L,d4,d0,d1
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_2f80d
	bra	.d
.n1:	cmp.w	#1,d6
	bne	.n2
	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	move.w	d4,d0
	bsr	F_4596c
	bra	.d
.n2:	cmp.w	#2,d6
	bne	.n3
	move.w	d4,d0
	bsr	F_2f87d
	moveq	#45,d0
	bsr	side_random
	OWS	O_AIMED_L,d4,d0,d1
	bra	.d
.n3:	cmp.w	#3,d6
	bne	.n4
	move.w	d4,d0
	bsr	F_2d1ed
	move.w	d0,d2
	move.w	d4,d0
	bsr	fiche
	moveq	#0,d7
	cmp.w	$16(a0),d2
	bgt	.d
	moveq	#1,d7
	bra	.d
.n4:	cmp.w	#4,d6
	bne	.n5
	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	bra	.d
.n5:	cmp.w	#5,d6
	bne	.n6
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.d
.n6:	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.d
	move.w	d4,d0
	bsr	F_465fb
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	LEAVE
F_477c6:				; manoeuvre 21 : flight
	bsr	F_453a9
	rts
F_46884:				; manoeuvre 22 : missile beyond 1 500
	MAN
	moveq	#-1,d0
	cmp.w	#1500,G_DIST(a5)
	ble	.a
	move.w	d4,d0
	bsr	F_46513
.a:	cmp.w	#-1,d0
	beq	.b
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_2f228
.b:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_465fb
	LEAVE
F_47021:				; manoeuvre 25 : state 5, pitch 15 then -30
	MAN
	STAGE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	cmp.w	#1,d0
	bne	.b
	OWS	O_AIMED_T,d4,#15,d0
	bsr	percent
	cmp.w	#50,d0
	bge	.f
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.b:	OWS	O_AIMED_T,d4,#-30,d0
	bsr	percent
	cmp.w	#50,d0
	bge	.f
	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#10,O_C34E(a5,d1.w)
	bge	.c
	move.b	#1,O_STAGE(a5,d4.w)
	bra	.f
.c:	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_471a4:				; manoeuvre 28 : chase, random decoy
	MAN
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	move.w	d4,d0
	bsr	F_4593e
	moveq	#0,d6
.s:	OB	O_SHOOTER,d6,d0
	cmp.w	d4,d0
	bne	.n
	OW	O_TYPE,d6,d0
	cmp.w	#11,d0
	bne	.n
	move.w	d4,d0
	moveq	#$1d,d1
	bsr	F_45841
	bra	.f
.n:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.s
	cmp.w	#85,G_COS_I(a5)
	ble	.f
	cmp.w	#6000,G_DIST(a5)
	bge	.f
	move.w	G_COS_J(a5),d0
	cmp.w	#80,d0
	bgt	.b
	cmp.w	#-80,d0
	bge	.f
.b:	moveq	#5,d0
	bsr	m_random
	tst.w	d0
	bne	.f
	move.w	d4,d0
	bsr	F_2f67e
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_47420:				; manoeuvre 32 : retaliation against a type 11 aiming at me
	MAN
	move.w	d4,d0
	bsr	F_45589
	tst.w	d0
	bne	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	move.w	G_CA4A(a5),d6		; c
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_27ead
	tst.w	G_COS_I(a5)
	bge	.b
	move.w	d4,d0
	moveq	#16,d1
	bsr	F_45841
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_46e55
	bra	.f
.b:	cmp.w	#80,G_COS_I(a5)
	bge	.c
	move.w	d4,d0
	moveq	#12,d1
	bsr	F_45841
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_46ca9
	bra	.f
.c:	move.w	d4,d0
	move.w	d6,d1
	bsr	F_281ac
	cmp.w	#8000,G_DIST(a5)
	bge	.f
	OB	O_TARGET,d4,d1
	move.w	d4,d0
	bsr	F_2ea1d
.f:	LEAVE
F_474ac:				; manoeuvre 33 : aim at j at maximum speed
	MAN
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.f:	LEAVE
F_46722:				; manoeuvre 35 (4 stages)
	MAN
	move.w	d4,d6
	add.w	d6,d6
	STAGE	d0
	tst.w	d0
	bne	.n1
	cmp.w	#750,G_DIST(a5)
	blt	.n0b
	addq.w	#1,O_C34E(a5,d6.w)
	cmp.w	#10,O_C34E(a5,d6.w)
	ble	.f
.n0b:	move.w	d4,d0
	bsr	F_46709
	clr.w	O_C34E(a5,d6.w)
	bra	.f
.n1:	cmp.w	#1,d0
	bne	.n2
	move.w	d4,d0
	moveq	#45,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.n2:	cmp.w	#2,d0
	bne	.n3
	addq.w	#1,O_C34E(a5,d6.w)
	cmp.w	#5,O_C34E(a5,d6.w)
	ble	.n2b
	clr.b	O_STAGE(a5,d4.w)
	clr.w	O_C34E(a5,d6.w)
.n2b:	cmp.w	#75,G_COS_J(a5)
	bge	.f
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.n3:	cmp.w	#3,d0
	bne	.f
	lea	-12(sp),sp
	lea	G_VEC(a5),a0
	move.l	sp,a1
	bsr	v_copy
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_aim_vec
	lea	12(sp),sp
	move.w	d4,d0
	move.l	#$500,d1
	bsr	o_to
	cmp.w	#10,G_COS_I(a5)
	ble	.n3b
	move.w	d4,d0
	moveq	#$1a,d1
	bsr	F_45841
.n3b:	cmp.w	#1500,G_DIST(a5)
	bgt	.n3c
	cmp.w	#80,G_COS_J(a5)
	ble	.f
.n3c:	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_4762d:				; manoeuvre 38 : zigzags of 20 degrees, 8 stages
	MAN
	move.w	d4,d6
	add.w	d6,d6
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.b
	subq.w	#1,O_C34E(a5,d6.w)
	tst.w	O_C34E(a5,d6.w)
	bgt	.b
	STAGE	d0
	ext.l	d0
	divs.w	#4,d0
	swap	d0
	tst.w	d0
	bne	.r2
	move.w	#-20,O_AIMED_L(a5,d6.w)
	bra	.r
.r2:	cmp.w	#2,d0
	bne	.r13
	move.w	#20,O_AIMED_L(a5,d6.w)
	bra	.r
.r13:	cmp.w	#1,d0
	beq	.r1
	cmp.w	#3,d0
	bne	.r
.r1:	move.w	#20,O_AIMED_R(a5,d6.w)
.r:	move.w	#4,O_C34E(a5,d6.w)
	move.w	d4,d0
	bsr	F_46709
.b:	STAGE	d0
	cmp.w	#8,d0
	ble	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE
F_4661e:				; manoeuvre 42 : aim at j and full barrel roll
	MAN
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	OWS	O_AIMED_R,d4,#360,d0
.f:	LEAVE
F_46834:				; manoeuvre 43 : in formation 900 ahead of j
	MAN
	lea	-12(sp),sp
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copy
	OV	O_FRONT,d5,a1,d0
	move.l	sp,a0
	move.l	#900<<8,d0
	bsr	v_add_times
	move.w	d4,d0
	move.w	d5,d1
	move.l	sp,a0
	bsr	p_formation
	lea	12(sp),sp
	move.w	#1000,d0
	bsr	F_45a3b
	tst.w	d0
	beq	.f
	STAGE	d1			; (sic : the number of the stage)
	move.w	d4,d0
	bsr	F_45841
.f:	LEAVE
p_nothing:	rts				; manoeuvres 0, 1
p_finish	equ	F_465fb			; manoeuvres 3, 46
F_4779e:				; manoeuvre 44
	clr.b	O_ENL(a5,d0.w)
	bra	F_465fb

; manoeuvre -> function (table of pointers DGROUP:38BB, 47 entries)
MANOEUVRES:
	dc.l	p_nothing,p_nothing,F_476b7,p_finish,F_4680a,F_468c3,F_47238,F_46d45
	dc.l	F_46902,F_46988,F_46a25,F_46bfe,F_46ca9,F_4666f,F_46db4,F_46e03
	dc.l	F_46e55,F_46fab,F_47397,F_46d0a,F_46d45,F_477c6,F_46884,F_46fe6
	dc.l	F_47602,F_47021,F_470dc,F_47372,F_471a4,F_47304,F_47372,F_473f4
	dc.l	F_47420,F_474ac,F_47617,F_46722,F_47372,F_474d6,F_4762d,F_46f4d
	dc.l	F_4712d,F_47280,F_4661e,F_46834,F_4779e,F_47372,p_finish

; d0.w = i : execution of the current manoeuvre towards the target (0x477e8).
F_477e8:
	ENTER
	move.w	d0,d4
	OB	O_TARGET,d4,d5		; c
	OW	O_MANOEUVRE,d4,d6	; old
	move.b	$388c(a5,d6.w),G_END_MAN(a5)
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	G_DIST(a5),d7		; d
	OW	O_RADIUS,d4,d0
	tst.w	G_COS_J(a5)
	bge	.r6
	asl.w	#2,d0
	bra	.r
.r6:	mulu.w	#6,d0
.r:	OW	O_RADIUS,d5,d1
	add.w	d1,d0
	asr.w	#1,d0
	move.w	d0,G_SAFETY(a5)
	OW	O_MANOEUVRE,d4,d2	; man
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.target
	cmp.w	#2,d2
	beq	.go
	cmp.w	#$19,d2
	beq	.go
	cmp.w	#$2a,d2
	beq	.go
	bra	.over
.target:	cmp.w	#$2f,d2
	bcc	.over			; (outside 0..0x2e)
.go:	add.w	d2,d2
	add.w	d2,d2
	lea	MANOEUVRES(pc),a0
	move.l	(a0,d2.w),a0
	move.w	d4,d0
	move.w	d5,d1
	jsr	(a0)
	bra	.ap
.over:	move.w	d4,d0
	bsr	F_465fb
.ap:	cmp.w	G_SAFETY(a5),d7
	bge	.h
	move.w	d4,d0
	moveq	#2,d1
	bsr	F_45865
	bra	.f
.h:	OW	O_MANOEUVRE,d4,d0
	cmp.w	d6,d0
	bne	.f
	moveq	#100,d0
	bsr	m_random
	moveq	#0,d1
	move.b	G_END_MAN(a5),d1
	cmp.w	d1,d0
	bcc	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	LEAVE

; --- roots (11CA) ------------------------------------------------------------------------------------
F_421ac:				; d0.w = i, d1.w = c : new target, situation, manoeuvre
	move.l	d4,-(sp)
	move.w	d0,d4
	move.b	d1,O_TARGET(a5,d4.w)
	bsr	F_449d4
	move.w	d4,d0
	bsr	F_477e8
	move.l	(sp)+,d4
	rts
F_42c7c:				; d0.w = i : leader lost, order 5 or 0
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_GROUP,d4,d0
	bsr	F_45f97
	moveq	#0,d1
	tst.w	d0
	beq	.a
	moveq	#5,d1
.a:	move.w	d4,d0
	bsr	F_4573c
	move.l	(sp)+,d4
	rts
; d0.w = i : order 5, flight (0x41f68).
F_41f68:
	ENTER
	move.w	d0,d4
	OW	O_LEADER,d4,d5
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	bne	.a
	OW	O_ORDER,d5,d0
	cmp.w	#5,d0
	bne	.a
	move.w	d4,d0			; (its leader fleeing too : its place in the formation)
	bsr	F_44473
	bra	.f
.a:	OW	O_TEAM,d4,d0
	tst.w	d0
	bne	.b
	move.w	d4,d0			; (team 0 : the navigation)
	bsr	F_41ea8
	bra	.f
.b:	lea	-12(sp),sp
	move.l	sp,a0
	bsr	v_zero
	move.l	#256,4(sp)
	btst	#0,d4
	beq	.c
	neg.l	4(sp)
.c:	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_aim_vec
	lea	12(sp),sp
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	bsr	percent
	cmp.w	#50,d0
	blt	.pc
	move.w	d4,d0
	move.w	#16000,d1
	bsr	F_45afa
	tst.w	d0
	beq	.max
.pc:	move.w	d4,d0
	moveq	#40,d1
	bsr	F_2f80d
	bra	.d
.max:	move.w	d4,d0
	bsr	F_4596c
.d:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	#16000,d0
	ble	.f
	move.w	d4,d0
	bsr	F_286e6
.f:	LEAVE
; d0.w = i : order 2 (combat).
F_42df7:
	ENTER
	move.w	d0,d4
	OW	O_GROUP,d4,d0
	bsr	F_45353
	move.w	d0,d5			; di
	cmp.w	#-1,d5
	bne	.a
	cmp.w	#1,O_TYPE-2(a5)
	beq	.a
	move.w	d4,d0
	bsr	F_42c7c
.a:	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne	.b
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_457a6
	bra	.f
.b:	cmp.w	#4,d0
	beq	.c
	cmp.w	#6,d0
	bne	.d
.c:	move.w	d4,d0
	bsr	F_420b3
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.d:	cmp.w	#1,d0
	beq	.e
	cmp.w	#8,d0
	bne	.g
.e:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_42d29
	bra	.f
.g:	cmp.w	#9,d0
	bne	.h
	move.w	d4,d0
	bsr	F_421cd
	bra	.f
.h:	move.w	d4,d0			; (the other modes : mode -1, 0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	LEAVE
; d0.w = i : decision of a ship at each step (sequencer, then the order).
F_4310f:
	ENTER
	move.w	d0,d4
	bsr	F_43e01
	tst.w	d0
	bne	.f
	OW	O_ORDER,d4,d0
	tst.w	d0
	bne	.o2
	move.w	d4,d0
	bsr	F_427bb
	bra	.c
.o2:	cmp.w	#2,d0
	bne	.o3
	move.w	d4,d0
	bsr	F_42df7
	bra	.c
.o3:	cmp.w	#3,d0
	bne	.o4
	move.w	d4,d0
	bsr	F_42ee7
	bra	.c
.o4:	cmp.w	#4,d0
	bne	.o5
	move.w	d4,d0
	bsr	F_425d0
	bra	.c
.o5:	cmp.w	#5,d0
	bne	.o6
	move.w	d4,d0
	bsr	F_41f68
	bra	.c
.o6:	cmp.w	#6,d0
	bne	.o10
	move.w	d4,d0
	bsr	F_42a64
	bra	.c
.o10:	cmp.w	#10,d0
	bne	.om
	move.w	d4,d0
	bsr	F_41ea8
	bra	.c
.om:	cmp.w	#-1,d0
	bne	.o1
	move.w	d4,d0
	bsr	F_45eaa
	bra	.c
.o1:	cmp.w	#9,d0
	bne	.o7
	move.w	d4,d0
	bsr	F_43033
	bra	.c
.o7:	cmp.w	#1,d0			; (8, beyond 10 : tactical mode -1, 0x41e94)
	bne.s	.o7b
	move.w	d4,d0
	bsr	F_42b7e
	bra	.c
.o7b:	cmp.w	#7,d0
	bne.s	.o8
	move.w	d4,d0
	bsr	F_42ad1
	bra	.c
.o8:	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
.c:	tst.b	O_C942(a5,d4.w)
	ble	.f
	subq.b	#1,O_C942(a5,d4.w)
.f:	LEAVE

; d0.w = i, d1.w = j : order 1, mode 1 (0x42afd) : towards j at the cruise speed, aiming at it once the angles are
; reached ; closer than 1 000 : mode 5, aiming along it.
F_42afd:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_4593e
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$3e8,d0
	bge.s	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_457a6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_28318
.f:	movem.l	(sp)+,d4-d5
	rts

; d0.w = i, d1.w = j : order 1, mode 5 (0x42b50) : at the speed of j, aiming along it once the angles are reached.
F_42b50:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_4598f
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_28318
.f:	movem.l	(sp)+,d4-d5
	rts

; d0.w = i : order 1 (0x42b7e : escort of the ship of record D3E6 + 2 i, 0x45353) : without it (0x451dd), order
; 0 (0x45779) ; one step in 4 (C236 + i) an enemy aiming at it (0x45d23) closer than 3 000 : attacked (0x46337,
; mode 6) ; not in mode 1 and 4 steps out of 8, farther than 5 000 : mode 1 ; then by the mode : -1 : 5 ; 1 :
; 0x42afd ; 5 : 0x42b50 ; 6 : a target (0x42069, 0x421ac) ; others : mode -1 (0x41e94).
F_42b7e:
	ENTER
	move.w	d0,d4
	OW	$D3E6,d4,d0
	bsr	F_45353
	move.w	d0,d5			; j
	bsr	F_451dd
	tst.w	d0
	beq.s	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_45779
	LEAVE
.a:	move.b	$C236(a5,d4.w),d0
	and.b	#3,d0
	bne.s	.b
	move.w	d5,d0
	bsr	F_45d23
	tst.w	d0
	beq.s	.b
	cmp.w	#$bb8,$CE96(a5)
	bge.s	.b
	move.w	d4,d0
	move.w	$CA4A(a5),d1
	moveq	#6,d2
	bsr	F_46337
.b:	OW	$CDE2,d4,d0
	cmp.w	#1,d0
	beq.s	.c
	move.b	$C236(a5,d4.w),d0
	and.b	#7,d0
	cmp.b	#4,d0
	bne.s	.c
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$1388,d0
	ble.s	.c
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_457a6
.c:	OW	$CDE2,d4,d0
	move.w	d4,d1
	exg	d0,d1			; (d0 = i, d1 = mode)
	cmp.w	#-1,d1
	bne.s	.m1
	moveq	#5,d1
	bsr	F_457a6
	LEAVE
.m1:	cmp.w	#1,d1
	bne.s	.m5
	move.w	d5,d1
	bsr	F_42afd
	LEAVE
.m5:	cmp.w	#5,d1
	bne.s	.m6
	move.w	d5,d1
	bsr	F_42b50
	LEAVE
.m6:	cmp.w	#6,d1
	bne.s	.mo
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	LEAVE
.mo:	moveq	#-1,d1
	bsr	F_457a6
	LEAVE

; --- orders (11E9, 11CA) -----------------------------------------------------------------------------
; d0.w = case -> 1 if a friend (team 1) in flight : 0 any friend ; 1 not in order 5 within 16 000
; of the player (else next wave) ; 2 in mode 4 or 6.
F_45299:
	ENTER
	move.w	d0,d4
	moveq	#0,d5
.s:	move.w	d5,d6
	add.w	d6,d6
	cmp.w	#12,O_TYPE(a5,d6.w)
	blt	.n
	cmp.w	#9,O_STATE(a5,d6.w)
	beq	.n
	cmp.w	#1,O_TEAM(a5,d6.w)
	bne	.n
	tst.w	d4
	beq	.aye
	cmp.w	#1,d4
	bne	.c2
	cmp.w	#5,O_ORDER(a5,d6.w)
	beq	.n
	moveq	#0,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#16000,d0
	blt	.aye
	bra	.n
.c2:	cmp.w	#2,d4
	bne	.n
	move.w	O_MODE(a5,d6.w),d0
	cmp.w	#4,d0
	beq	.aye
	cmp.w	#6,d0
	beq	.aye
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	cmp.w	#1,d4
	bne	.non
	bsr	F_2e008
.non:	moveq	#0,d0
	bra	.f
.aye:	moveq	#1,d0
.f:	LEAVE
F_4573c:				; d0.w = i, d1.w = o : new order
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	cmp.w	#5,d5
	bne	.a
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	bne	.a
	moveq	#1,d0
	bsr	F_45299
.a:	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
	OWS	O_ORDER,d4,d5,d0
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i -> d0 = 1 if the flight (order 5) is ordered (0x453a9).
F_453a9:
	ENTER
	move.w	d0,d4
	tst.w	G_TRAINSIM(a5)
	bne	.rest
	OW	O_TEAM,d4,d6
	moveq	#0,d5
.s:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#13,O_TYPE(a5,d0.w)
	bne	.n
	cmp.w	#9,O_STATE(a5,d0.w)
	beq	.n
	cmp.w	O_TEAM(a5,d0.w),d6
	beq	.rest
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4573c
	cmp.w	G_WINGMAN(a5),d4
	bne	.o
	move.w	d4,d0
	moveq	#9,d1
	bsr	F_24410
.o:	moveq	#1,d0
	bra	.f
.rest:	clr.b	O_ENL(a5,d4.w)
	move.w	d4,d0
	bsr	F_465fb
	moveq	#0,d0
.f:	LEAVE
F_45779:				; d0.w = i, d1.w = o
	move.w	d0,d2
	add.w	d2,d2
	cmp.w	#6,O_MODE(a5,d2.w)
	bne	F_4573c
	move.w	d1,O_ORDER(a5,d2.w)
	rts
F_45eaa:				; d0.w = i : takes the order, the group and the point of the leader
	OW	O_LEADER,d0,d1
	cmp.w	#-1,d1
	beq	.f
	move.w	d0,d2
	add.w	d2,d2
	cmp.w	#12,O_TYPE(a5,d2.w)
	blt	.f
	move.w	d1,d3
	add.w	d3,d3
	move.w	O_ORDER(a5,d3.w),O_ORDER(a5,d2.w)
	move.w	O_GROUP(a5,d3.w),O_GROUP(a5,d2.w)
	move.w	#-1,O_LEADER(a5,d2.w)
	move.l	d0,-(sp)
	OV	O_ADC4,d1,a0,d1
	move.l	(sp)+,d0
	OV	O_ADC4,d0,a1,d0
	bsr	v_copy
.f:	rts
F_45f18:				; d0.w = i : the leader is lost, i replaces him
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_LEADER,d4,d5		; c
	cmp.w	#-1,d5
	beq	.f
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	blt	.f
	move.w	d4,d0
	bsr	F_45eaa
	OW	O_LEADER,d5,d0
	OWS	O_LEADER,d4,d0,d1
	moveq	#0,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	O_LEADER(a5,d1.w),d5
	bne	.n
	move.w	d4,O_LEADER(a5,d1.w)
.n:	addq.w	#1,d0
	cmp.w	#10,d0
	blt	.s
.f:	movem.l	(sp)+,d4-d5
	rts
F_44d82:				; d0.w = i : message of the named pilot
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_PILOT,d4,d5
	sub.w	#14,d5			; x
	move.w	d5,d0
	moveq	#4,d1
	bsr	F_44d10
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_24410
	move.w	d5,d0
	moveq	#8,d1
	bsr	F_44d44
	movem.l	(sp)+,d4-d5
	rts
F_46337:				; d0.w = i, d1.w = c, d2.w = mode
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OW	O_MODE,d4,d0
	cmp.w	d2,d0
	beq	.c
	move.w	d4,d0
	move.w	d2,d1
	bsr	F_457a6
	cmp.b	#8,O_D1A2(a5,d4.w)
	ble	.c
	OW	O_PILOT,d4,d0
	sub.w	#14,d0
	moveq	#8,d1
	bsr	F_44d10
	tst.w	d0
	bne	.c
	move.w	d4,d0
	bsr	F_44d82
.c:	move.b	d5,O_TARGET(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts

; --- formations (11DF) -------------------------------------------------------------------------------
; d0.w = c, a0 = offset (3 words), a1 = output : place of the leader + offset (front, top, right)
; + 3 x his speed (0x43fbe).
p_place_formation:
	movem.l	d4/a2-a3,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	move.l	a1,a3
	OV	O_POS,d4,a0,d0
	bsr	v_copy
	OV	O_FRONT,d4,a1,d0
	move.w	4(a2),d0
	move.l	a3,a0
	bsr	v_shift
	OV	O_TOP,d4,a1,d0
	move.w	2(a2),d0
	move.l	a3,a0
	bsr	v_shift
	OV	O_RIGHT,d4,a1,d0
	move.w	(a2),d0
	move.l	a3,a0
	bsr	v_shift
	OV	O_SPEED,d4,a0,d0
	moveq	#3-1,d1
.c:	move.l	(a0)+,d0
	move.l	d0,d2
	add.l	d0,d0
	add.l	d2,d0
	add.l	d0,(a3)+
	dbra	d1,.c
	movem.l	(sp)+,d4/a2-a3
	rts
; d0.w = i, a0 = place, d1.w = c (leader) : join its place in the formation (0x4432e).
p_join:
	ENTER_L 24
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; p
	bsr	v_copy
	OV	O_POS,d4,a0,d0		; pos(i) + front of the leader
	lea	-24(a6),a1
	bsr	v_copy
	OV	O_FRONT,d5,a0,d0
	lea	-24(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-24(a6),a0
	bsr	F_27e41
	move.w	G_COS_I(a5),d6		; cos1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_27e41
	cmp.w	#40,G_COS_I(a5)
	bge	.a
	move.w	d4,d0
	move.l	#$500,d1
	bsr	o_to
	bra	.b
.a:	cmp.w	#2000,G_DIST(a5)
	ble	.a2
	move.w	d4,d0
	bsr	F_4596c
	cmp.w	#3000,G_DIST(a5)
	ble	.b
	cmp.w	#70,G_COS_I(a5)
	ble	.b
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.b
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_2f80d
	bra	.b
.a2:	OL	O_SETPOINT,d5,d2
	cmp.w	#200,G_DIST(a5)
	ble	.a3
	move.w	d4,d0
	move.w	G_DIST(a5),d1
	bsr	F_44018
	bra	.b
.a3:	move.l	d2,d1
	move.w	d4,d0
	bsr	o_to
.b:	cmp.w	#200,G_DIST(a5)
	bge	.c
	move.w	d4,d0
	bsr	F_2d1c9
	cmp.w	#90,d6
	ble	.b1
	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27bc4
	bra	.f
.b1:	cmp.w	#-1,d5
	beq	.d
	OV	O_FRONT,d5,a0,d0
	lea	-24(a6),a1
	bsr	v_copy
	bra	.vis
.c:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.d
	lea	G_VEC(a5),a0
	lea	-24(a6),a1
	bsr	v_copy
.vis:	move.w	d4,d0
	moveq	#0,d1
	lea	-24(a6),a0
	bsr	p_aim_vec
.d:	cmp.w	#700,G_DIST(a5)
	bge	.f
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_4522e
	cmp.w	#90,d6
	ble	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27f90
	OWS	O_AIMED_R,d4,d0,d1
.f:	LEAVE_L
F_44473:				; d0.w = i : mode 8, keep its place in the formation
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	OW	O_LEADER,d4,d5
	move.w	d4,d0
	mulu.w	#6,d0
	lea	O_C1FA(a5,d0.l),a0
	move.l	sp,a1
	move.w	d5,d0
	bsr	p_place_formation
	OV	O_CA6A,d4,a1,d0
	move.l	sp,a0
	bsr	v_copy
	move.w	d4,d0
	move.w	d5,d1
	move.l	sp,a0
	bsr	p_join
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i : order 4, escort of the leader (C960).
F_424f2:
	ENTER
	move.w	d0,d4
	OW	O_LEADER,d4,d5		; c
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_45779
	bra	.f
.a:	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.b
	move.w	d4,d0
	bsr	F_45f18
	bra	.f
.b:	OW	O_MODE,d5,d2
	cmp.w	#6,d2
	beq	.b1
	cmp.w	#4,d2
	bne	.c
.b1:	OW	O_MODE,d4,d0
	cmp.w	d2,d0
	beq	.c
	OB	O_TARGET,d4,d1
	move.w	d4,d0
	bsr	F_46337
.c:	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne	.d
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_457a6
	bra	.f
.d:	cmp.w	#4,d0
	beq	.e
	cmp.w	#6,d0
	bne	.g
.e:	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.g:	cmp.w	#8,d0
	bne	.g9
	move.w	d4,d0
	bsr	F_44473
	bra	.f
.g9:	cmp.w	#9,d0
	bne	.ga
	move.w	d4,d0
	bsr	F_421cd
	bra	.f
.ga:	move.w	d4,d0			; (0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	LEAVE
F_425d0:
	OW	O_TEAM,d0,d1
	tst.w	d1
	bne	F_424f2
	; (team 0 : the player's wingman, 0x42466)
; d0.w = i : order 4 of a ship of team 0, according to its tactical mode : -1 -> 8, 4 / 6 combat,
; 8 formation (0x422ac), 9 turn (0x423f4), the others -> -1 (0x42466).
F_42466:
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_MODE,d4,d1
	cmp.w	#-1,d1
	bne	.a
	moveq	#8,d1
	bra	.mode
.a:	cmp.w	#4,d1
	bne	.b
	bsr	F_420b3
	bra	.c
.b:	cmp.w	#6,d1
	bne	.d
	bsr	F_42069
.c:	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.d:	cmp.w	#8,d1
	bne	.e
	bsr	F_422ac
	bra	.f
.e:	cmp.w	#9,d1
	bne	.g
	bsr	F_423f4
	bra	.f
.g:	moveq	#-1,d1
.mode:	move.w	d4,d0
	bsr	F_457a6
.f:	move.l	(sp)+,d4
	rts
F_42250:				; the wingman breaks the formation (6645) : no more count
	move.w	#1,$6645(a5)
	move.w	#-1,$6647(a5)
	rts
; d0.w = k : end of the wingman's count according to his pilot : he breaks, or waits again (-40) ;
; pilot 5 : one chance in two (0x42261).
F_42261:
	cmp.w	#4,d0
	ble	F_42250
	cmp.w	#8,d0
	beq	F_42250
	cmp.w	#$b,d0
	beq	F_42250
	cmp.w	#6,d0
	beq	F_42250
	cmp.w	#5,d0
	bne	.a
	moveq	#100,d0
	bsr	m_random
	cmp.w	#50,d0
	blt	F_42250
.a:	move.w	#-40,$6647(a5)
	rts
; d0.w = i, a0 = point -> d0 : cosine (x 100) between the front of i and the direction from i to the
; point (B854) (0x27f36).
F_27f36:
	movem.l	d4/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	OV	O_POS,d4,a1,d1
	move.l	sp,a2
	moveq	#3-1,d1
.d:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.d
	move.l	sp,a0
	bsr	m_norm
	move.l	sp,a0
	OV	O_FRONT,d4,a1,d0
	bsr	m_scal
	muls.w	#100,d0			; (16-bit product, then >> 8 on the word)
	asr.w	#8,d0
	ext.l	d0
	move.w	d0,G_COS_I(a5)
	lea	12(sp),sp
	movem.l	(sp)+,d4/a2
	rts
F_4598f:				; d0.w = i, d1.w = j : speed of j (0x4598f)
	OL	O_SETPOINT,d1,d1
	bra	F_2d124
; d0.w = i : wingman, mode 8 (0x422ac) : his place in the formation ; an enemy aiming at the leader
; within 12 000 : count (6647), then he breaks, or message 3 ; else an enemy within 16 000 :
; message 2 ; far from the leader : join him (afterburner if he turns his back to him and goes slowly).
F_422ac:
	ENTER
	move.w	d0,d4
	OW	O_LEADER,d4,d5
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d5
.a:	move.w	d4,d0
	bsr	F_44473
	move.w	d5,d0
	move.w	#$2ee0,d1
	bsr	F_45cb9
	tst.w	d0
	beq	.without
	move.w	G_WINGMAN(a5),d0
	cmp.w	d4,d0
	beq	.c
	cmp.w	#-1,d0
	bne	.r
.c:	move.w	$6647(a5),d0
	cmp.w	#-1,d0
	bge	.c1
	addq.w	#1,$6647(a5)
	bra	.r
.c1:	beq	.r
	subq.w	#1,$6647(a5)
	bne	.r
	OW	O_PILOT,d4,d0
	bsr	F_42261
.r:	tst.w	$6645(a5)
	beq	.r1
	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	moveq	#6,d2
	bsr	F_46337
	bra	.far
.r1:	cmp.w	G_WINGMAN(a5),d4
	bne	.far
	cmp.w	#-1,$6647(a5)
	bne	.far
	move.w	d4,d0
	moveq	#3,d1
	bsr	F_24410
	move.w	#$28,$6647(a5)
	bra	.far
.without:	cmp.w	G_WINGMAN(a5),d4
	bne	.far
	move.w	$31c2(a5),d0
	cmp.w	$660b(a5),d0
	beq	.far
	move.w	d4,d0
	move.w	#$3e80,d1
	bsr	F_45afa
	tst.w	d0
	beq	.far
	tst.w	$8d96(a5)		; (radio message in progress : 0x221c4)
	bgt	.far
	tst.w	$6624(a5)
	bne	.far
	move.w	d4,d0
	moveq	#2,d1
	bsr	F_24410
	move.w	$660b(a5),$31c2(a5)
.far:	OW	O_STATE,d4,d0
	cmp.w	#-1,d0
	bne	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$2328,d0
	ble	.f
	OV	O_POS,d5,a0,d0
	move.w	d4,d0
	bsr	F_27f36
	cmp.w	#$55,d0
	ble	.vis
	move.w	d4,d0
	bsr	F_2d1ed
	cmp.w	#$6e,d0
	bge	.vis
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.f
.vis:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_4598f
.f:	LEAVE
; d0.w = i : wingman, mode 9 (stage BEA8) : 0 -> imposed turn (aimed angles), 1 -> done, combat of
; his target ; then reset to 0 (0x423f4).
F_423f4:
	move.l	d4,-(sp)
	move.w	d0,d4
	move.b	O_STAGE(a5,d4.w),d1
	bne	.a
	bsr	F_2d1c9
	OWS	O_AIMED_L,d4,#-30,d0
	OWS	O_AIMED_R,d4,#-45,d0
	OWS	O_AIMED_T,d4,#-20,d0
	addq.b	#1,O_STAGE(a5,d4.w)
	bra	.f
.a:	cmp.b	#1,d1
	bne	.b
	bsr	F_45440
	tst.w	d0
	beq	.f
	OB	O_TARGET,d4,d1
	move.w	d4,d0
	moveq	#6,d2
	bsr	F_46337
	bra	.f
.b:	clr.b	O_STAGE(a5,d4.w)
.f:	move.l	(sp)+,d4
	rts
; d0.w = j -> d0 = 1 if there is a ship (types 12-13, not in state 9, of another team) that
; aims at j : the closest (CA4A, distance CE96 ; unsigned) (0x45d23).
F_45d23:
	ENTER
	move.w	d0,d4
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d5
.s:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.n
	cmp.w	#9,O_STATE(a5,d0.w)
	beq	.n
	move.w	d4,d1
	add.w	d1,d1
	move.w	O_TEAM(a5,d0.w),d2
	cmp.w	O_TEAM(a5,d1.w),d2
	beq	.n
	DRAL_HIDDEN .n
	OB	O_TARGET,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27e1d
	cmp.w	#-1,G_CA4A(a5)
	beq	.p
	cmp.w	G_DIST(a5),d0
	bcc	.n
.p:	move.w	d5,G_CA4A(a5)
	move.w	d0,G_DIST(a5)
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	moveq	#0,d0
	cmp.w	#-1,G_CA4A(a5)
	beq	.f
	moveq	#1,d0
.f:	LEAVE
F_4590e:				; d0.w = i : half speed of its class (0x4590e)
	OW	O_CLASS,d0,d1
	mulu.w	#$6f,d1
	add.w	#$49f2,d1
	and.l	#$ffff,d1
	move.w	(a5,d1.l),d1
	asr.w	#1,d1
	ext.l	d1
	asl.l	#8,d1
	bra	F_2d124
; d0.w = i, a0 = point : aim at it, then aimed yaw reversed (+-90) (0x282c9).
F_282c9:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	p_aim_point
	move.w	d4,d0
	add.w	d0,d0
	move.w	O_AIMED_L(a5,d0.w),d1
	bmi	.n
	sub.w	#$5a,d1
	bra	.s
.n:	add.w	#$5a,d1
.s:	move.w	d1,O_AIMED_L(a5,d0.w)
	move.l	(sp)+,d4
	rts
F_282fd:				; d0.w = i, d1.w = j (0x282fd)
	OV	O_POS,d1,a0,d1
	bra	F_282c9
; d0.w = i, d1.w = j : join j ; within 5 000 : mode 5, turn away (0x42ea2).
F_42ea2:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_27e1d
	move.w	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_42caa
	cmp.w	#$1388,d6
	bge	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_457a6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_282fd
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = i : order 3, attack of the designated ship (D3E6) : without it, order 0 ; every 10 steps, a
; ship aiming at it within 6 000 -> combat ; sometimes far from it -> mode 1 ; then according to the
; mode : -1 -> 5, 1 join, 5 close enemy or half speed and detour, 6 combat (0x42ee7).
F_42ee7:
	ENTER
	move.w	d0,d4
	OW	O_GROUP,d4,d0
	bsr	F_45353
	move.w	d0,d5			; j
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_45779
	bra	.f
.a:	move.b	O_C236(a5,d4.w),d0
	ext.w	d0
	ext.l	d0
	divs.w	#10,d0
	swap	d0
	tst.w	d0
	bne	.b
	move.w	d5,d0
	bsr	F_45d23
	tst.w	d0
	beq	.b
	cmp.w	#$1770,G_DIST(a5)
	bge	.b
	OW	O_MODE,d4,d0
	cmp.w	#6,d0
	beq	.b
	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	moveq	#6,d2
	bsr	F_46337
.b:	OW	O_MODE,d4,d0
	cmp.w	#1,d0
	beq	.c
	move.b	O_C236(a5,d4.w),d0
	and.w	#7,d0
	cmp.w	#4,d0
	bne	.c
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$2710,d0
	ble	.c
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_457a6
.c:	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne	.m1
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_457a6
	bra	.f
.m1:	cmp.w	#1,d0
	bne	.m5
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_42ea2
	bra	.f
.m5:	cmp.w	#5,d0
	bne	.m6
	move.w	d4,d0
	move.w	#$1b58,d1
	bsr	F_45a56
	move.b	d0,O_TARGET(a5,d4.w)
	cmp.b	#-1,d0
	beq	.m5b
	ext.w	d0
	move.w	d0,d1
	move.w	d4,d0
	moveq	#6,d2
	bsr	F_46337
	bra	.f
.m5b:	move.w	d4,d0
	bsr	F_4590e
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_282fd
	bra	.f
.m6:	cmp.w	#6,d0
	bne	.g
	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.g:	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
.f:	LEAVE
; d0.w = i : decision of a big ship (type 13) : sequencer, then the order ; without order (-1) :
; nothing, except class 0x15 (not modelled) ; 5 : 0x41f68 ; 6 : 0x42a64 ; 7 : 0x42ad1 ; 10 : 0x41ea8 ; the others
; by class : 0xF, 0x10 0x43259 ; 0xE, 0x11 to 0x15 0x432f1 ; else the guns at the target (0x4334e).
; d0.w = i : order 9 (escort of the designated ship D3E6 : 0x43033).
F_43033:
	ENTER
	move.w	d0,d4
	OW	O_GROUP,d4,d0
	bsr	F_45353
	move.w	d0,d5			; j
	bsr	F_451dd
	tst.w	d0
	beq	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_45779
	bra	.f
.a:	OW	O_MODE,d4,d0
	cmp.w	#3,d0
	bne	.m6
	move.w	d4,d0
	move.w	#$dac,d1
	bsr	F_45cb9
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	moveq	#6,d2
	bsr	F_46337
.b:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$9c4,d0
	bge	.c
	move.w	d4,d0
	moveq	#3,d1
	bsr	F_4573c
	bra	.f
.c:	move.w	d5,d0
	move.w	#$2328,d1
	bsr	F_45cb9
	tst.w	d0
	beq	.d
	move.w	d4,d0
	bsr	F_4596c
	bra	.e
.d:	move.w	d4,d0
	bsr	F_4593e
.e:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.f
.m6:	cmp.w	#6,d0
	bne	.o
	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.o:	move.w	d4,d0
	moveq	#3,d1
	bsr	F_457a6
.f:	LEAVE

F_4334e:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_43e01
	tst.w	d0
	bne	.f
	OW	O_ORDER,d4,d0
	cmp.w	#-1,d0
	bne	.o5
	OW	O_CLASS,d4,d0		; (0x43323 : class 0x15 only, yaw 4 and its guns)
	cmp.w	#$15,d0
	bne	.f
	OWS	O_YAW,d4,#4,d0
	move.w	d4,d0
	bsr	F_2f0ff
	bra	.f
.o5:	cmp.w	#5,d0
	bne	.o6
	move.w	d4,d0
	bsr	F_41f68
	bra	.f
.o6:	cmp.w	#6,d0
	bne	.o7
	move.w	d4,d0
	bsr	F_42a64
	bra	.f
.o7:	cmp.w	#7,d0
	bne	.o10
	move.w	d4,d0
	bsr	F_42ad1
	bra	.f
.o10:	cmp.w	#10,d0
	bne	.cl
	move.w	d4,d0
	bsr	F_41ea8
	bra	.f
.cl:	OW	O_CLASS,d4,d0		; the other orders by class : 0xF, 0x10 ; 0xE, 0x11 to 0x15 ; the others
	cmp.w	#$f,d0
	beq	.cf
	cmp.w	#$10,d0
	bne	.ce
.cf:	move.w	d4,d0
	bsr	F_43259
	bra	.f
.ce:	cmp.w	#$e,d0
	beq	.cg
	cmp.w	#$11,d0
	blt	.cx
	cmp.w	#$15,d0
	bgt	.cx
.cg:	move.w	d4,d0
	bsr	F_432f1
	bra	.f
.cx:	move.w	d4,d0
	bsr	big_guns
.f:	move.l	(sp)+,d4
	rts

; d0.w = i : the other big ships, the other orders (0x43409 in 0x4334e) : target C284 (CA4A), absent : the closest
; enemy within 15 000 (0x45a56 -> CA4A) ; stage 0x10 : maximum speed ; target still absent : a new one
; (0x43e60), else none : stage -1 ; present : the guns (0x2f0ff). Other stage : with CA4A, maximum speed,
; stage 0x10, CA4A as target, the guns ; else cruise speed.
big_guns:
	ENTER
	move.w	d0,d4
	OB	O_TARGET,d4,d0
	move.w	d0,G_CA4A(a5)
	bsr	F_451dd
	tst.w	d0
	beq.s	.a
	move.w	d4,d0
	move.w	#$3a98,d1
	bsr	F_45a56
.a:	OW	O_C364,d4,d0
	cmp.w	#$10,d0
	bne.s	.b
	move.w	d4,d0
	bsr	F_4596c
	OB	O_TARGET,d4,d0
	bsr	F_451dd
	tst.w	d0
	beq.s	.g
	move.w	d4,d0
	bsr	F_43e60
	OB	O_TARGET,d4,d0
	bsr	F_451dd
	tst.w	d0
	beq.s	.f
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457fa
	bra.s	.f
.b:	cmp.w	#-1,G_CA4A(a5)
	beq.s	.c
	move.w	d4,d0
	bsr	F_4596c
	OWS	O_C364,d4,#$10,d0
	move.w	G_CA4A(a5),d0
	OBS	O_TARGET,d4,d0,d1
.g:	move.w	d4,d0
	bsr	F_2f0ff
	bra.s	.f
.c:	move.w	d4,d0
	bsr	F_4593e
.f:	LEAVE

; d0.w = i : big ship around the point of the current wave (689B + 0x4D C178, radius 68A7 / 2) : its angles
; reached and beyond radius - 750 : towards the point (beyond the radius) or across it (0x282c9) ; turns
; bounded to 10 (0x431cb).
F_431cb:
	ENTER
	move.w	d0,d4
	move.w	$c178(a5),d0
	muls.w	#$4d,d0
	lea	$689b(a5,d0.l),a2
	move.w	$68a7(a5,d0.l),d5
	asr.w	#1,d5			; r
	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27de1
	move.w	d0,d6			; d
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.b
	move.w	d5,d0
	sub.w	#750,d0
	cmp.w	d6,d0
	bge.s	.b
	move.w	d4,d0
	move.l	a2,a0
	cmp.w	d5,d6
	ble.s	.c
	bsr	p_aim_point
	bra.s	.b
.c:	bsr	F_282c9
.b:	move.w	d4,d0
	moveq	#10,d1
	bsr	F_4522e
	LEAVE

; d0.w = i, d1.w = j : aim away from j (the vector j -> i) (0x281c7).
F_281c7:
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OV	O_POS,d4,a0,d0
	move.l	sp,a1
	bsr	v_copy
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_minus
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_aim_vec
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts

; d0.w = i : big ship of class 0xF / 0x10 (carriers) (0x43259) : an enemy aiming at it within 3 000 (0x45cb9 ->
; CA4A) : maximum speed, CA4A as target, its shots at it (0x2ea1d) ; its angles reached : one time in five a
; random turn (yaw and roll +-90), else away from it ; no such enemy : cruise speed, the wave's point (0x431cb).
F_43259:
	ENTER
	move.w	d0,d4
	move.w	#$bb8,d1
	bsr	F_45cb9
	tst.w	d0
	beq	.n
	move.w	d4,d0
	bsr	F_4596c
	move.w	G_CA4A(a5),d0
	OBS	O_TARGET,d4,d0,d1
	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	bsr	F_2ea1d
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.f
	moveq	#4,d0
	bsr	m_random
	tst.w	d0
	bne.s	.a
	moveq	#$5a,d0
	bsr	F_44de3
	OWS	O_AIMED_L,d4,d0,d1
	moveq	#$5a,d0
	bsr	F_44de3
	OWS	O_AIMED_R,d4,d0,d1
	bra.s	.f
.a:	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	bsr	F_281c7
	bra.s	.f
.n:	move.w	d4,d0
	bsr	F_4593e
	move.w	d4,d0
	bsr	F_431cb
.f:	LEAVE

; d0.w = i : big ship of class 0xE, 0x11 to 0x15 (cruisers, destroyers) (0x432f1) : its guns (0x2f0ff) : something
; fired at : no target, half speed ; else cruise speed ; then the wave's point (0x431cb).
F_432f1:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_2f0ff
	tst.w	d0
	beq.s	.n
	OBS	O_TARGET,d4,#-1,d0
	move.w	d4,d0
	bsr	F_4590e
	bra.s	.p
.n:	move.w	d4,d0
	bsr	F_4593e
.p:	move.w	d4,d0
	bsr	F_431cb
	move.l	(sp)+,d4
	rts

; --- guns of the big ships (0x2f0ff) ------------------------------------------------------------------
; d0.w = i, d1.w = dmax -> d0 = count of the enemies of i (ships of type >= 12, not destroyed, of another team)
; within dmax : their numbers at AE3C (bytes, -1 at the end), their distances at A9A2 (words) (0x45dcf).
F_45dcf:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	moveq	#0,d6			; n
	moveq	#0,d7			; s
.l:	OW	O_TYPE,d7,d0
	cmp.w	#$c,d0
	blt.s	.n
	OW	O_STATE,d7,d0
	cmp.w	#9,d0
	beq.s	.n
	OW	O_TEAM,d7,d0
	OW	O_TEAM,d4,d1
	cmp.w	d1,d0
	beq.s	.n
	move.w	d7,d0
	add.w	d0,d0
	move.w	d4,d1
	add.w	d1,d1
	DRAL_HIDDEN .n
	move.w	d4,d0
	move.w	d7,d1
	bsr	F_27e1d
	cmp.w	d5,d0
	bge.s	.n
	move.b	d7,G_GROUP(a5,d6.w)
	move.w	d6,d1
	add.w	d1,d1
	move.w	d0,$a9a2(a5,d1.w)
	addq.w	#1,d6
.n:	addq.w	#1,d7
	cmp.w	#10,d7
	blt.s	.l
	move.b	#-1,G_GROUP(a5,d6.w)
	move.w	d6,d0
	ext.l	d0
	LEAVE

; a0, a1 = vectors (normalised in place : copies) -> d0 = cos x 100 (0x27455 : 0x2754f twice, 0x273f4 ; the
; product kept on 16 bits, / 256 towards zero ; cos100 : the perception's, / 256 by a shift).
cos_vec100:
	move.l	a1,-(sp)
	bsr	m_norm
	move.l	a0,-(sp)
	move.l	4(sp),a0
	bsr	m_norm
	move.l	(sp)+,a0
	move.l	(sp)+,a1
	bsr	m_scal
	muls.w	#100,d0
	ext.l	d0
	divs.w	#256,d0
	ext.l	d0
	rts

; d0.w = a, d1.w = b, d2.w = c -> d0.l = +- min(c, random(a) + b) x 256 (0x2ef75, 0x2ef57).
F_2ef75:
	movem.l	d4-d5,-(sp)
	move.w	d1,d4
	move.w	d2,d5
	bsr	m_random
	add.w	d4,d0
	cmp.w	d5,d0
	ble.s	.m
	move.w	d5,d0
.m:	move.w	d0,d4
	moveq	#1,d0
	bsr	m_random
	tst.w	d0
	bne.s	.p
	neg.w	d4
.p:	move.w	d4,d0
	ext.l	d0
	asl.l	#8,d0
	movem.l	(sp)+,d4-d5
	rts

; d0.w = i, d1.w = s, d2.w = d, a0 = point p : laser bolt s of i (class 0x1B) towards p : its life 5 to 0x1B
; steps (d / [55A5] - 5 - random(8)), speed [55A5] towards p (0x2eeee, 0x2e8ec).
F_2eeee:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.l	a0,a2
	move.w	$55a5(a5),d7		; v
	move.w	d5,d0
	moveq	#$1b,d1
	move.w	d4,d2
	bsr	F_2cacc
	moveq	#8,d0
	bsr	m_random
	move.w	d0,d1
	move.w	d6,d0
	ext.l	d0
	divs.w	d7,d0
	subq.w	#5,d0
	sub.w	d1,d0
	cmp.w	#5,d0
	bge.s	.a
	moveq	#5,d0
.a:	cmp.w	#$1b,d0
	ble.s	.b
	moveq	#$1b,d0
.b:	OWS	O_BB8E,d5,d0,d1
	move.l	a2,a0			; speed = p - position, of length v
	OV	O_SPEED,d5,a1,d0
	bsr	v_copy
	OV	O_POS,d5,a0,d0
	OV	O_SPEED,d5,a1,d1
	bsr	v_minus
	OV	O_SPEED,d5,a0,d0
	move.w	d7,d6
	bsr	a_length
	LEAVE

; d0.w = i, d1.w = d, a0 = t -> d0 = s (-1 : no free place) : shot of a gun of i at its target (C284) at
; distance d, from t (0x2efa6) : object s (class 0x30) ; the point aimed : the target + on each axis
; +-min(1 500, random(max(400, d / 4)) + |speed| x 16) ; random(100) < 40 with the delay BB8E at -1, or < 8 :
; a laser bolt from t (0x2eeee), the delay 7 + rand() x 10 / 0x8000 ; else a flak burst at the point (0x2e67f,
; power [55A3]).
F_2efa6:
	ENTER_L	24
	move.w	d0,d4			; i
	move.w	d1,d5			; d
	move.l	a0,a2			; t
	OB	O_TARGET,d4,d6		; j
	moveq	#$30,d0
	move.w	d4,d1
	bsr	F_2c918
	move.w	d0,d7			; s
	cmp.w	#-1,d0
	beq	.f
	move.w	d5,d0
	asr.w	#2,d0
	cmp.w	#$190,d0
	bge.s	.a
	move.w	#$190,d0
.a:	move.w	d0,a3			; a
	move.w	d6,d0
	bsr	F_2d1ed
	lsl.w	#4,d0
	move.w	d0,a4			; b
	moveq	#0,d1			; (offsets on the three axes at -24(a6))
.o:	move.w	d1,-(sp)
	move.w	a3,d0
	move.w	a4,d1
	move.w	#$5dc,d2
	bsr	F_2ef75
	move.w	(sp)+,d1
	move.l	d0,-24(a6,d1.w)
	addq.w	#4,d1
	cmp.w	#12,d1
	blt.s	.o
	OV	O_POS,d6,a0,d0		; p = position of j + offsets (at -12(a6))
	lea	-12(a6),a1
	bsr	v_copy
	lea	-24(a6),a0
	lea	-12(a6),a1
	bsr	v_plus
	moveq	#100,d0
	bsr	m_random
	OW	O_BB8E,d4,d1
	cmp.w	#-1,d1
	bne.s	.r8
	cmp.w	#$28,d0
	blt.s	.bolt
.r8:	cmp.w	#8,d0
	bge.s	.flak
.bolt:	move.l	a2,a0
	OV	O_POS,d7,a1,d0
	bsr	v_copy
	move.w	d4,d0
	move.w	d7,d1
	move.w	d5,d2
	lea	-12(a6),a0
	bsr	F_2eeee
	bsr	c_rand
	mulu.w	#10,d0
	moveq	#15,d1
	lsr.l	d1,d0
	addq.w	#7,d0
	OWS	O_BB8E,d4,d0,d1
	bra.s	.f
.flak:	lea	-12(a6),a0
	OV	O_POS,d7,a1,d0
	bsr	v_copy
	move.w	d7,d0
	move.w	$55a3(a5),d1
	bsr	F_2e67f
.f:	move.w	d7,d0
	ext.l	d0
	LEAVE_L

; d0.w = i -> d0 = 0 (no enemy within 5 000) or 1 : guns of a big ship (0x2f0ff) : the enemies (0x45dcf) ; each
; weapon, one time in three : from its starting point t (0x284c7), an enemy j drawn among them : not a laser
; (0x1B) : fired (0x2f228) one time in 15 if the cos of the angle (t, j) x 100 (0x2ee9e) is above 50 ; laser : the
; first enemy from it with the cos at least 25 (0x2efa6, its distance) ; that enemy as target.
F_2f0ff:
	ENTER_L	36
	move.w	d0,d4			; i
	move.w	#$1388,d1
	bsr	F_45dcf
	subq.w	#1,d0
	move.w	d0,d7			; n
	bmi	.z
	moveq	#0,d6			; k
	bra	.kt
.k:	moveq	#2,d0
	bsr	m_random
	tst.w	d0
	bne	.kn
	move.w	d4,d0			; a2 = the weapon : type (word), starting point (word at +2)
	mulu.w	#$33,d0
	move.w	d6,d1
	mulu.w	#5,d1
	add.l	d1,d0
	lea	O_WEAPONS+1(a5,d0.l),a2
	move.w	d4,d0
	move.w	2(a2),d1
	lea	-12(a6),a0		; t
	bsr	F_284c7
	move.w	d7,d0
	bsr	m_random
	move.w	d0,d5			; r
	move.w	d0,a4			; di
.j:	move.w	a4,d0
	move.b	G_GROUP(a5,d0.w),d0
	ext.w	d0
	move.w	d0,a3			; j
	OV	O_POS,d4,a0,d0		; (0x2ee9e : cos(pi - pj, pi - t))
	lea	-24(a6),a1
	bsr	v_copy
	move.w	a3,d1
	OV	O_POS,d1,a0,d0
	lea	-24(a6),a1
	bsr	v_minus
	OV	O_POS,d4,a0,d0
	lea	-36(a6),a1
	bsr	v_copy
	lea	-12(a6),a0
	lea	-36(a6),a1
	bsr	v_minus
	lea	-24(a6),a0
	lea	-36(a6),a1
	bsr	cos_vec100
	cmp.w	#$1b,(a2)
	beq.s	.las
	cmp.w	#$32,d0
	ble	.kn
	moveq	#$e,d0
	bsr	m_random
	tst.w	d0
	bne	.kn
	move.w	a3,d0
	OBS	O_TARGET,d4,d0,d1
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_2f228
	bra	.kn
.las:	cmp.w	#$19,d0
	blt.s	.nx
	move.w	a3,d0
	OBS	O_TARGET,d4,d0,d1
	move.w	a4,d1
	add.w	d1,d1
	move.w	$a9a2(a5,d1.w),d1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_2efa6
	bra	.kn
.nx:	addq.w	#1,a4
	move.w	a4,d0
	cmp.w	d7,d0
	ble.s	.nr
	sub.l	a4,a4
	moveq	#0,d0
.nr:	cmp.w	d5,d0
	bne	.j
.kn:	addq.w	#1,d6
.kt:	move.w	d4,d0
	mulu.w	#$33,d0
	move.b	O_WEAPONS(a5,d0.l),d0
	ext.w	d0
	cmp.w	d0,d6
	blt	.k
	moveq	#1,d0
	LEAVE_L
.z:	moveq	#0,d0
	LEAVE_L

; --- order 7 : arrival by a jump (0x42ad1) ------------------------------------------------------------
; d0.w = i : jump in (0x30279) : the flash (the jump out's display : disp_flash), B4 = 1 ; a new object of type
; 0x39 (shooter i) at the place and speed of i, then i : manoeuvre -1, BB8E = 6 ; without a free object : C8AE +
; i = its class, i becomes the type 0x39.
F_30279:
	ENTER
	move.w	d0,d4
	move.l	#$30325,d0		; (the same flash as 0x30325)
	bsr	call_display
	move.w	#1,$b4(a5)
	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d5
	beq.s	.x
	move.w	d5,d0
	moveq	#$39,d1
	move.w	d4,d2
	bsr	F_2cacc
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	OV	O_SPEED,d4,a0,d0
	OV	O_SPEED,d5,a1,d0
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	OWS	O_MANOEUVRE,d4,#-1,d0
	OWS	O_BB8E,d4,#6,d0
	bra.s	.f
.x:	OW	O_CLASS,d4,d0
	OBS	O_C8AE,d4,d0,d1
	move.w	d4,d0
	moveq	#$39,d1
	move.w	d4,d2
	bsr	F_2cacc
.f:	LEAVE

; d0.w = i : arrival of i by a jump (0x301d6) : the navigation point of kind 0 of the current wave (0x30190(0,
; C178)) visited (bit 1, unless the point of the list at its index is of kind 1 : 0x227cf), the next objective
; if it is the chosen one (0x22ab4) ; i placed at random 2 000 to 5 000 from the player (0x312a4) ; the jump
; (0x30279) ; maximum speed ; order 10 (team 0) or 0 (0x4573c).
F_301d6:
	ENTER
	move.w	d0,d4
	moveq	#0,d0
	move.w	$c178(a5),d1
	bsr	F_30190
	move.w	d0,d5			; di
	cmp.w	#-1,d0
	beq.s	.p
	move.b	$c462(a5,d5.w),d0
	ext.w	d0
	muls.w	#$19,d0
	cmp.w	#1,$d25b(a5,d0.l)
	beq.s	.c
	move.w	d5,d0
	muls.w	#$19,d0
	or.b	#1,$d25e(a5,d0.l)
.c:	move.b	$660d(a5),d0
	ext.w	d0
	cmp.w	d5,d0
	bne.s	.p
	bsr	nav_22ab4
.p:	move.w	d4,d0
	move.w	#$7d0,d1
	move.w	#$1388,d2
	bsr	F_312a4
	move.w	d4,d0
	bsr	F_30279
	OW	$ae60,d4,d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_SETPOINT,d4,d0,d1
	move.w	d4,d0
	bsr	F_2d20f
	moveq	#10,d1
	OW	O_TEAM,d4,d0
	tst.w	d0
	beq.s	.o
	moveq	#0,d1
.o:	move.w	d4,d0
	bsr	F_4573c
	LEAVE

; d0.w = i : order 7 (0x42ad1) : stage 7, then the jump in (0x301d6).
F_42ad1:
	OW	O_C364,d0,d1
	cmp.w	#7,d1
	beq	F_301d6
	moveq	#7,d1
	bra	F_457fa

; --- order 10 : navigation along the points (0x41ea8) -------------------------------------------------
; d0.w = kind, d1.w = x (-1 : any) -> d0 = first navigation point of the kind (and of byte D25D x), or -1
; (0x30190).
F_30190:
	move.l	d4,-(sp)
	moveq	#0,d2			; si
	move.b	NAV_N(a5),d3
	ext.w	d3
	bra.s	.t
.l:	move.w	d2,d4
	muls.w	#$19,d4
	cmp.w	$d25b(a5,d4.l),d0
	bne.s	.n
	cmp.w	#-1,d1
	beq.s	.y
	move.b	$d25d(a5,d4.l),d4
	ext.w	d4
	cmp.w	d1,d4
	beq.s	.y
.n:	addq.w	#1,d2
.t:	cmp.w	d3,d2
	blt.s	.l
	moveq	#-1,d0
	bra.s	.f
.y:	move.w	d2,d0
	ext.l	d0
.f:	move.l	(sp)+,d4
	rts

; d0.w = i, d1.w = j : aim along the front of j (0x28318).
F_28318:
	cmp.w	#-1,d1
	beq.s	.f
	OV	O_FRONT,d1,a0,d2
	moveq	#0,d1
	bra	p_aim_vec
.f:	rts

; d0.w = i : order 10, stage 0 (0x41d40) : (0x462c6 ; own orders 5 only) ; the leader (662C) beyond 16 000 of
; the player disappears (0x286e6) ; big ship : cruise speed, else afterburner when below the maximum speed
; (0x2f80d) ; towards its point (CA6A + 0xC i) ; the order's point (ADC4) : within 5 000, stage 8, state 5,
; stopped ; another : within 1 500, that navigation point visited (bit 1, unless of kind 1 : 0x227cf), the next
; point (0x46164).
F_41d40:
	ENTER
	move.w	d0,d4
	moveq	#0,d1
	bsr	F_462c6
	tst.w	d0
	bne	.f
	OB	O_C236,d4,d0
	and.w	#7,d0
	cmp.w	#5,d0
	bne	.f
	cmp.w	G_WINGMAN(a5),d4
	bne.s	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	#$3e80,d0
	ble.s	.a
	move.w	d4,d0
	bsr	F_286e6
.a:	OW	O_TYPE,d4,d0
	cmp.w	#13,d0
	bne.s	.b
	move.w	d4,d0
	bsr	F_4593e
	bra.s	.c
.b:	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq.s	.c
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
.c:	OV	O_CA6A,d4,a2,d0
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.d
	move.w	d4,d0
	move.l	a2,a0
	bsr	p_aim_point
.d:	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27de1
	move.w	d0,d5
	move.l	a2,a0
	OV	O_ADC4,d4,a1,d0
	bsr	F_26ec9
	tst.w	d0
	beq.s	.e
	cmp.w	#$1388,d5
	bge	.f
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_457fa
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	OV	O_SPEED,d4,a0,d0
	bsr	v_zero
	bra.s	.f
.e:	cmp.w	#$5dc,d5
	bge.s	.f
	OB	O_C8AE,d4,d0
	move.b	$c462(a5,d0.w),d0
	ext.w	d0
	muls.w	#$19,d0
	cmp.w	#1,$d25b(a5,d0.l)
	beq.s	.g
	or.b	#1,$d25e(a5,d0.l)
.g:	move.w	d4,d0
	move.l	a2,a0
	bsr	F_46164
.f:	LEAVE

; d0.w = i : order 10 (and 5 of team 0 : 0x41f68) by the stage C364 (0x41ea8) : -1 : stage 0 ; team 0 with order
; 5 : its point = the first navigation point of kind 1 (0x30190) ; else the first of the list (0x4624e) ; 0 :
; 0x41d40 ; 8 : its angles reached, aims along the leader of the wave's ship (955E : 0x45353, 0x28318) ;
; others : tactical mode -1 (0x41e94).
F_41ea8:
	ENTER
	move.w	d0,d4
	OW	O_C364,d4,d0
	cmp.w	#-1,d0
	beq.s	.m1
	tst.w	d0
	beq.s	.s0
	cmp.w	#8,d0
	beq.s	.s8
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
	bra	.f
.s0:	move.w	d4,d0
	bsr	F_41d40
	bra	.f
.s8:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	$955e(a5),d0
	bsr	F_45353
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_28318
	bra	.f
.m1:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_457fa
	OW	O_TEAM,d4,d0
	tst.w	d0
	bne.s	.l
	OW	O_ORDER,d4,d0
	cmp.w	#5,d0
	bne.s	.l
	moveq	#1,d0
	moveq	#-1,d1
	bsr	F_30190
	move.w	d0,d2
	OV	O_CA6A,d4,a1,d0
	cmp.w	#-1,d2
	beq.s	.none
	muls.w	#$19,d2
	lea	$d263(a5,d2.l),a0
	bsr	v_copy
	bra.s	.f
; no navigation point of kind 1 : the original copies the 12 bytes before the table (D263 - 0x19 = D24A), three
; longs of the PC : the word D24A (68000 order here) and the bytes of FAILURES (D24C, in the PC's order) read
; little-endian.
.none:	lea	$d24a(a5),a0
	moveq	#0,d0
	move.b	3(a0),d0
	lsl.l	#8,d0
	move.b	2(a0),d0
	swap	d0
	move.w	(a0),d0
	move.l	d0,(a1)+
	addq.l	#4,a0
	moveq	#2-1,d2
.nl:	move.b	3(a0),d0
	lsl.l	#8,d0
	move.b	2(a0),d0
	lsl.l	#8,d0
	move.b	1(a0),d0
	lsl.l	#8,d0
	move.b	(a0),d0
	move.l	d0,(a1)+
	addq.l	#4,a0
	dbra	d2,.nl
	bra.s	.f
.l:	OV	O_CA6A,d4,a0,d0
	move.w	d4,d0
	bsr	F_4624e
.f:	LEAVE

; d0.w = s : dormant ship (type 1, an ambush) (0x434cf) : perception of s by the player (0x27f24 = 0x27ead(0,
; s)), counter BFC2 + 1 ; beyond 1 000 of him with the counter above 1 000, or the counter above 200 within
; 1 000 to 4 000 in front of him (cos > 80) : it takes its type (BB8E).
F_434cf:
	move.l	d4,-(sp)
	move.w	d0,d4
	move.w	d4,d1
	moveq	#0,d0
	bsr	F_27ead
	OW	$bfc2,d4,d0
	addq.w	#1,d0
	OWS	$bfc2,d4,d0,d1
	move.w	G_DIST(a5),d1
	cmp.w	#1000,d1
	ble.s	.b
	cmp.w	#1000,d0
	bgt.s	.y
.b:	cmp.w	#200,d0
	ble.s	.f
	cmp.w	#4000,d1
	bge.s	.f
	cmp.w	#1000,d1
	ble.s	.f
	cmp.w	#$50,G_COS_I(a5)
	ble.s	.f
.y:	OW	O_BB8E,d4,d0
	OWS	O_TYPE,d4,d0,d1
.f:	move.l	(sp)+,d4
	rts

; --- order 6 : travel along the navigation points, then jump out (transport of Enyo 2) ---------------
; a0, a1 = points (3 longs) -> d0 = 1 if they are equal (0x26ec9).
F_26ec9:
	moveq	#3-1,d1
.c:	cmpm.l	(a0)+,(a1)+
	bne.s	.n
	dbra	d1,.c
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; d0.w = i, d1.w = w -> d0 = 1 if wave w (687C + 0x4D w) has a ship (+0x39 + 2 k : record, -1 none) of
; another team than i (0x46277).
F_46277:
	OW	O_TEAM,d0,d2
	muls.w	#$4d,d1
	lea	$68b5(a5,d1.l),a0
	moveq	#10-1,d1
.s:	move.w	(a0)+,d0
	cmp.w	#-1,d0
	beq.s	.n
	muls.w	#$2a,d0
	cmp.w	$6e82(a5,d0.l),d2
	bne.s	.y
.n:	dbra	d1,.s
	moveq	#0,d0
	rts
.y:	moveq	#1,d0
	rts

; d0.w = i -> d0 = first of the 16 waves waiting (+0x1e = 1) whose point (+0x1f) is within +0x2b of i
; (0x6d95 : saturated integer), else the current wave C178 (0x6dd3 ; like F_6e09).
F_6dd3:
	movem.l	d4-d5/a2,-(sp)
	lea	-16(sp),sp
	move.w	d0,12(sp)		; (i)
	moveq	#0,d4			; v
	move.l	#$687c,d5		; f
.v:	cmp.b	#1,$1e(a5,d5.l)
	bne	.n
	lea	$1f(a5,d5.l),a0
	move.w	12(sp),d0
	OV	O_POS,d0,a1,d1
	move.l	sp,a2
	moveq	#3-1,d1
.d:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.d
	move.l	sp,a0
	bsr	m_long
	bsr	en_word
	cmp.w	$2b(a5,d5.l),d0
	blt	.t
.n:	add.l	#$4d,d5
	addq.w	#1,d4
	cmp.w	#16,d4
	blt	.v
	move.w	$c178(a5),d4
.t:	move.w	d4,d0
	ext.l	d0
	lea	16(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts

; d0.w = i, d1.w = j -> d0 = 1 if i disappears (0x462c6) : without its own orders (C236 & 7 = 0), team other
; than 1, one time in 8 (0x86b6(8) = 0) : a wave other than the current one (0x6dd3) waiting near it with an
; enemy, and i beyond 10 000 of j : 0x2e7c5(-1, i).
F_462c6:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	OB	O_C236,d4,d0
	and.w	#7,d0
	bne	.no
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	beq	.no
	moveq	#8,d0
	bsr	m_random
	tst.w	d0
	bne	.no
	move.w	d4,d0
	bsr	F_6dd3
	move.w	d0,d6
	cmp.w	$c178(a5),d6
	beq	.no
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_46277
	tst.w	d0
	beq	.no
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$2710,d0
	ble	.no
	moveq	#-1,d0
	move.w	d4,d1
	bsr	F_2e7c5
	moveq	#1,d0
	bra	.f
.no:	moveq	#0,d0
.f:	LEAVE

; d0.w = i, a0 = point : next point of i -> point (0x46164) : team 1 : the point of its wave (689B + 0x4D
; [D3E6 + 2 i]) ; else the next navigation point of the list (C462 + k, from C8AE + i + 1, 16 at most) :
; kind 0 (D25B + 0x19 n) its position (D263), kind 1 the ship of the wave D25D (0x45353), or the point of
; that wave ; C8AE + i = k.
F_46164:
	ENTER
	move.w	d0,d4
	move.l	a0,a2			; (the point)
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	bne.s	.l
	OW	O_GROUP,d4,d0
	muls.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	bra.s	.cp
.l:	OB	O_C8AE,d4,d5		; k
.k:	addq.w	#1,d5
	cmp.w	#16,d5
	bge.s	.f
	move.b	$c462(a5,d5.w),d0
	ext.w	d0
	muls.w	#$19,d0			; n
	move.w	$d25b(a5,d0.l),d1
	beq.s	.k0
	cmp.w	#1,d1
	bne.s	.k
	move.b	$d25d(a5,d0.l),d0
	ext.w	d0
	move.w	d0,d6			; wave
	bsr	F_45353
	cmp.w	#-1,d0
	bne.s	.s
	move.w	d6,d0
	muls.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	bra.s	.set
.s:	OV	O_POS,d0,a0,d1
	bra.s	.set
.k0:	lea	$d263(a5,d0.l),a0
.set:	OBS	O_C8AE,d4,d5,d0
.cp:	move.l	(a0)+,(a2)+
	move.l	(a0)+,(a2)+
	move.l	(a0),(a2)
.f:	LEAVE

; d0.w = i, a0 = point : team 0 : the list starts again from the chosen point (C684 - 1) ; next point
; (0x46164) (0x4624e).
F_4624e:
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_TEAM,d4,d1
	tst.w	d1
	bne.s	.n
	move.b	$c684(a5),d1
	subq.b	#1,d1
	OBS	O_C8AE,d4,d1,d2
.n:	move.w	d4,d0
	move.l	(sp)+,d4
	bra	F_46164

; d0.w = i : jump out (0x30325) : the view filled with 2E17 (flash : disp_flash), B4 = 1 ; new object
; (0x286b8) of type 0x39 (0x2cacc, shooter C30E + i) at the place and speed of i, then i : manoeuvre 1,
; BB8E = 6 ; without a free object, i itself becomes the type 0x39.
F_30325:
	ENTER
	move.w	d0,d4
	move.l	#$30325,d0
	bsr	call_display
	move.w	#1,$b4(a5)
	bsr	F_286b8
	move.w	d0,d5
	OB	O_SHOOTER,d4,d2
	cmp.w	#-1,d5
	beq.s	.x
	move.w	d5,d0
	moveq	#$39,d1
	bsr	F_2cacc
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	OV	O_SPEED,d4,a0,d0
	OV	O_SPEED,d5,a1,d0
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	OWS	O_MANOEUVRE,d4,#1,d0
	OWS	O_BB8E,d4,#6,d0
	bra.s	.f
.x:	move.w	d4,d0
	moveq	#$39,d1
	bsr	F_2cacc
.f:	LEAVE

; d0.w = i : order 6, stage 0 (0x4283b) : (0x462c6) ; own orders 6 : closest enemy within 15 000 as target ;
; no target : cruise speed, else perception, half speed if it faces it (cos > 65), maximum speed
; otherwise ; own orders 2 : towards its point (CA6A + 0xC i), within 1 500 : team 0 : arrival at the point
; of the list (0x22bb7) ; point = that of the order (ADC4) : stage 1, state 5 ; else the next point (0x46164).
F_4283b:
	ENTER
	move.w	d0,d4
	moveq	#0,d1
	bsr	F_462c6
	tst.w	d0
	bne	.f
	OB	O_C236,d4,d5
	and.w	#7,d5			; (own orders)
	cmp.w	#6,d5
	bne.s	.t
	move.w	d4,d0
	move.w	#$3a98,d1
	bsr	F_45a56
	OBS	O_TARGET,d4,d0,d1
.t:	OB	O_TARGET,d4,d1
	cmp.w	#-1,d1
	bne.s	.p
	move.w	d4,d0
	bsr	F_4593e
	bra.s	.o
.p:	move.w	d4,d0
	bsr	F_27ead
	cmp.w	#$41,G_COS_I(a5)
	ble.s	.m
	move.w	d4,d0
	bsr	F_4590e
	bra.s	.o
.m:	move.w	d4,d0
	bsr	F_4596c
.o:	cmp.w	#2,d5
	bne	.f
	OV	$ca6a,d4,a2,d0		; (its point)
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.d
	move.w	d4,d0
	move.l	a2,a0
	bsr	p_aim_point
.d:	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27de1
	cmp.w	#$5dc,d0
	bge	.f
	OW	O_TEAM,d4,d0
	tst.w	d0
	bne.s	.e
	OB	O_C8AE,d4,d0
	move.b	$c462(a5,d0.w),d0
	ext.w	d0
	moveq	#1,d1
	bsr	nav_22bb7
.e:	move.l	a2,a0
	OV	$adc4,d4,a1,d0
	bsr	F_26ec9
	tst.w	d0
	beq.s	.n
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_457fa
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	bra.s	.f
.n:	move.w	d4,d0
	move.l	a2,a0
	bsr	F_46164
.f:	LEAVE

; d0.w = i : order 6, stage 1, waiting at the point (0x4296b) : set point not zero -> state 6 ; counter C34E
; + 1, up to 0xFA (team 1) or 0x19 ; then perception of the player : facing him (cos > 90) with its angles
; reached : new yaw 0x44de3(30) ; past 20 more steps, or the player facing it (cos > 80) within 6 000 :
; stage 6, afterburner (0x2f80d(i, 10)).
F_4296b:
	ENTER
	move.w	d0,d4
	OL	O_SETPOINT,d4,d0
	tst.l	d0
	beq.s	.c
	move.w	d4,d0
	moveq	#6,d1
	bsr	F_4588f
	bra	.f
.c:	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	move.w	O_C34E(a5,d1.w),d5	; (counter)
	moveq	#$19,d6
	OW	O_TEAM,d4,d0
	cmp.w	#1,d0
	bne.s	.l
	move.w	#$fa,d6			; (limit)
.l:	cmp.w	d6,d5
	ble	.f
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27ead
	cmp.w	#$5a,G_COS_I(a5)
	ble.s	.g
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq.s	.g
	moveq	#$1e,d0
	bsr	F_44de3
	OWS	O_AIMED_L,d4,d0,d1
	bra.s	.f
.g:	add.w	#$14,d6
	cmp.w	d6,d5
	bgt.s	.go
	cmp.w	#$50,G_COS_J(a5)
	ble.s	.f
	cmp.w	#$1770,G_DIST(a5)
	bge.s	.f
.go:	move.w	d4,d0
	moveq	#6,d1
	bsr	F_457fa
	move.w	d4,d0
	moveq	#$a,d1
	bsr	F_2f80d
.f:	LEAVE

; d0.w = i : order 6, stage 6 (0x42a39) : maximum speed ; at the 5th step, the jump (0x30325).
F_42a39:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_4596c
	move.w	d4,d1
	add.w	d1,d1
	move.w	O_C34E(a5,d1.w),d0
	addq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#4,d0
	bne.s	.f
	move.w	d4,d0
	bsr	F_30325
.f:	move.l	(sp)+,d4
	rts

; d0.w = i : order 6 according to the stage (C364) : -1 stage 0 and first point (0x4624e) ; 0 (0x4283b) ;
; 1 (0x4296b) ; 6 (0x42a39) ; others : tactical mode -1 (0x41e94) (0x42a64).
F_42a64:
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_C364,d4,d1
	cmp.w	#-1,d1
	bne.s	.s0
	moveq	#0,d1
	bsr	F_457fa
	move.w	d4,d0
	OV	$ca6a,d4,a0,d1
	bsr	F_4624e
	bra.s	.f
.s0:	tst.w	d1
	bne.s	.s1
	bsr	F_4283b
	bra.s	.f
.s1:	cmp.w	#1,d1
	bne.s	.s6
	bsr	F_4296b
	bra.s	.f
.s6:	cmp.w	#6,d1
	bne.s	.m
	bsr	F_42a39
	bra.s	.f
.m:	moveq	#-1,d1
	bsr	F_457a6
.f:	move.l	(sp)+,d4
	rts
; d0.w = i, d1.w = j, d2.w = d (unsigned) : join j.
F_42caa:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	bsr	F_45440
	tst.w	d0
	beq	.a
	bsr	percent
	cmp.w	#95,d0
	bge	.v
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.a
.v:	move.w	d4,d0
	moveq	#20,d1
	bsr	F_43ed8
.a:	cmp.w	#2000,d6
	bls	.max
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.f
.max:	move.w	d4,d0
	bsr	F_4596c
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = i, d1.w = j : modes 1 and 8 of order 2, join the leader j.
F_42d29:
	ENTER
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_27e1d
	move.w	d0,d6			; d (unsigned)
	OW	O_TYPE,d5,d0
	cmp.w	#1,d0
	beq	.b
	OW	O_PILOT,d4,d1
	cmp.w	#4,d1
	ble	.a1
	moveq	#4,d1
.a1:	tst.w	d1
	bge	.a2
	moveq	#0,d1
.a2:	muls.w	#15,d1
	moveq	#70,d7
	sub.w	d1,d7			; threshold
	move.w	d4,d0
	bsr	F_4646e
	cmp.w	d7,d0
	ble	.b
	cmp.w	#5000,d6
	bls	.b
.rej:	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_42caa
	bra	.f
.b:	move.w	d4,d0
	move.w	#10000,d1
	bsr	F_45a56
	move.w	d0,d7			; (the enemy)
	cmp.w	#-1,d0
	beq	.c
	move.w	G_DIST(a5),d0
	mulu.w	#3,d0
	cmp.w	d6,d0
	bcs	.gc
	OW	O_TYPE,d5,d0
	cmp.w	#1,d0
	bne	.c
.gc:	move.w	d4,d0			; the group scatters (0x4567e), the enemy as target
	bsr	F_4567e
	OBS	O_TARGET,d4,d7,d0
	bra	.f
.c:	cmp.w	#5000,d6
	bcc	.rej
	move.w	d4,d0
	move.w	d5,d1
	moveq	#4,d2
	bsr	F_46337
.f:	LEAVE

; --- radio messages, named pilots (10C8, 11E9) -------------------------------------------------------
; d0.w = i, d1.w = msg : radio message of i (byte D236, said later by the cockpit).
F_24410:
	tst.w	G_TRAINSIM(a5)
	bne	.f
	move.w	d0,d2
	add.w	d2,d2
	tst.w	O_TYPE(a5,d2.w)
	beq	.f
	tst.w	$ac(a5)
	bne	.f
	move.w	G_WINGMAN(a5),d3
	cmp.w	#-1,d3
	beq	.a
	cmp.w	d3,d0
	bne	.a
	tst.b	$ade(a5)
	beq	.a
	move.b	#-1,O_D236(a5,d0.w)
	rts
.a:	cmp.w	#10,d0
	bcc	.f			; (0 <= i < 10)
	cmp.w	#12,O_TYPE(a5,d2.w)
	blt	.f
	cmp.b	#-1,O_D1A2(a5,d0.w)
	bne	.m
	cmp.w	#8,O_CLASS(a5,d2.w)
	beq	.m
	move.w	O_RECORD(a5,d2.w),d3
	cmp.w	O_GROUP(a5),d3
	beq	.m
	cmp.w	#1,O_TEAM(a5,d2.w)
	bne	.f
.m:	move.b	d1,O_D236(a5,d0.w)
.f:	rts
O_C270	equ	$C270			; flags of the named pilots (bytes)
F_44d10:				; d0.w = k, d1.w = bits -> 1 if all set
	move.b	O_C270(a5,d0.w),d0
	and.b	d1,d0
	cmp.b	d1,d0
	seq	d0
	and.l	#1,d0
	rts
F_44d2b:				; d0.w = k, d1.w = bits : cleared
	not.b	d1
	and.b	d1,O_C270(a5,d0.w)
	rts
F_44d44:				; set
	or.b	d1,O_C270(a5,d0.w)
	rts
F_44d53:				; d0.w = k : named pilot killed
	move.l	d0,-(sp)
	moveq	#1,d1
	bsr	F_44d10
	move.l	(sp)+,d2
	tst.w	d0
	beq	.f
	move.w	d2,d0
	moveq	#1,d1
	bsr	F_44d2b
	move.w	d2,d0
	moveq	#2,d1
	bsr	F_44d44
.f:	rts

	section	bss
hook_sound:		ds.l	1	; sound driver (outside the model)
hook_display:	ds.l	1	; displays of the cockpit (outside the model)
disp_arg:	ds.l	1	; arguments of a display ([7A46] : address of the components, the colour)
disp_col:	ds.w	1
hook_fast:	ds.l	1		; (0, or hook that keeps d1-d3/a0-a1 itself)
box_obj:	ds.w	1		; the object of the display 0x48610
box_ans:	ds.w	1		; its answer (disp_hook returns 0 : 0 without a display)
nm_sp:			ds.l	1	; branch not modelled : stack and return
nm_return:		ds.l	1
nm_code:		ds.w	1
	section	text
