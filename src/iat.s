; iat.s - test of the AI and the combats (src/ia.i, src/combat.i) on states of real games :
; build/data/iat.bin (tools-py/wc/test_ia68.py case) : number of states (word), states (64 KB each,
; 68000 order), number of cases (long), then per case : operation, state (words), 6 arguments
; (longs), number of corrections (word), corrections (address : word, byte, 0). Each case starts from a
; corrected copy of its state ; output to C:\IAT.BIN, per case : code of the branch not done
; (word, 0 : none), returned value (long), displays called (number : word, offsets :
; longs), sounds (number : word), longs of the state changed (number : long, then address : word,
; value : long) ; continuous steps (op 21) : one record per step, then the case's. Sounds : handles 1, 2, 3... ; displays : return 0, 1, 0, 1... (1, 0...
; in the odd cases).

	include	"falcon.i"
	include	"datasizes.i"		; (SM2_* : sm2_data)

BUFFER	equ	$100000			; output written by pieces
	ifd	CAS_PAR_CAS
THRESHOLD	equ	0			; (debugging : written after each case)
	else
THRESHOLD	equ	BUFFER-$20000
	endc

main:
	cmp.w	#60,cpu_type		; (64-bit multiplication and division except on 68060 : flight.i)
	slo	flight_fast
	move.l	a6,-(sp)
	clr.w	-(sp)			; Fcreate("IAT.BIN")
	pea	name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,fname
	bmi	.over
	lea	payload,a0
	move.w	(a0)+,d0
	move.l	a0,states
	moveq	#0,d1
	move.w	d0,d1
	swap	d1			; x 64 Ko
	add.l	d1,a0
	move.l	(a0)+,number
	move.l	a0,pcas
	move.l	#-1,num_case
	move.l	#out_buf,pos_output
	move.l	#c_sound,hook_sound
	move.l	#c_snd,hook_snd
	move.l	#c_display,hook_display
	move.l	#c_entry,hook_entry
.case:	tst.l	number
	beq	.whole
	subq.l	#1,number
	addq.l	#1,num_case
	move.l	pcas,a4
	move.w	(a4)+,op
	move.w	(a4)+,snap
	movem.l	(a4)+,d0-d5
	movem.l	d0-d5,args
	move.w	(a4)+,d6		; corrections
	move.w	d6,d0
	ext.l	d0
	lsl.l	#2,d0
	move.l	(a4,d0.l),d1		; (then the inputs' script : length, bytes)
	lea	4(a4,d0.l),a0
	move.l	a0,script
	add.l	d1,a0
	move.l	a0,script_end
	move.l	states,a0		; copy of the state -> origin
	moveq	#0,d1
	move.w	snap,d1
	swap	d1
	add.l	d1,a0
	lea	origin,a1
	move.w	#$10000/16-1,d1
.cp:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d1,.cp
	lea	origin,a1
	bra.s	.cs
.cor:	moveq	#0,d1
	move.w	(a4)+,d1
	move.b	(a4)+,(a1,d1.l)
	addq.l	#1,a4
.cs:	dbra	d6,.cor
	move.l	script_end,pcas
	lea	origin,a0		; origin -> work
	lea	state_mem,a1
	move.w	#$10000/16-1,d1
.cp2:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d1,.cp2
	clr.w	nsons
	clr.w	naff
	clr.w	nm_code
	clr.l	value
	lea	state_mem,a5
	tst.b	fac_ready		; (table of the factors, once : flight.i)
	bne.s	.fp
	bsr	flight_factors_ready
.fp:
	move.l	sp,nm_sp
	move.l	#.after,nm_return
	move.w	op,d0
	add.w	d0,d0
	move.w	.ops(pc,d0.w),d0
	lea	.ops(pc,d0.w),a0
	pea	.after(pc)		; (return from the operation)
	move.l	a0,-(sp)
	movem.l	args,d0-d3
	lea	args+12,a0		; (vector of the arguments 3-5)
	rts				; (jump to the operation)
.after:	bsr	enregistrer
	bra	.case
.whole:	bsr	write
	move.w	fname,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	ifd	HATARI_STOP
	pea	nf_name			; Hatari stopped (NatFeats NF_SHUTDOWN, --natfeats on)
	bsr	nf_id
	addq.l	#4,sp
	tst.l	d0
	beq.s	.over
	clr.l	-(sp)
	move.l	d0,-(sp)
	bsr	nf_call
	addq.l	#8,sp
	endc
.over:	move.l	(sp)+,a6
	rts

.ops:	dc.w	op_nothing-.ops, op_objects-.ops, op_duration-.ops, op_decision-.ops
	dc.w	op_collisions-.ops, op_animation-.ops, op_manoeuvre-.ops, op_shots-.ops
	dc.w	op_shot-.ops, op_damage-.ops, op_destruction-.ops, op_wave-.ops, op_pilot-.ops
	dc.w	op_situation-.ops, op_threat-.ops, op_missile-.ops, op_explosion-.ops
	dc.w	op_debris-.ops, op_step-.ops, op_record-.ops, op_radio-.ops, op_continuous-.ops
	dc.w	op_loop-.ops, op_stage-.ops, op_mission-.ops

	ifd	HATARI_STOP
nf_id:	dc.w	$7300
	rts
nf_call:
	dc.w	$7301
	rts
nf_name:	dc.b	"NF_SHUTDOWN",0
	even
	endc

; Record of the case (or the step) : code, value, displays, sounds, longs changed since
; the origin (which becomes the current state) ; output written when the buffer is almost full.
enregistrer:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	pos_output,a2
	move.w	nm_code,(a2)+
	move.l	value,(a2)+
	move.w	naff,d0
	move.w	d0,(a2)+
	lea	log,a0
	bra.s	.js
.j:	move.l	(a0)+,(a2)+
.js:	dbra	d0,.j
	move.w	nsons,(a2)+
	move.l	a2,a3			; (number of changes)
	addq.l	#4,a2
	moveq	#0,d5
	lea	origin,a0
	lea	state_mem,a1
	move.w	#$10000/4-1,d7
.cmp:	cmpm.l	(a0)+,(a1)+
	bne.s	.dif
.cmps:	dbra	d7,.cmp
	bra.s	.cmpf
.dif:	move.l	a1,d0
	sub.l	#state_mem+4,d0
	move.w	d0,(a2)+
	move.l	-4(a1),d0
	move.l	d0,(a2)+
	move.l	d0,-4(a0)
	addq.l	#1,d5
	bra.s	.cmps
.cmpf:	move.l	d5,(a3)
	move.l	a2,pos_output
	sub.l	#out_buf,a2
	cmp.l	#THRESHOLD,a2
	blt.s	.f
	bsr	write
.f:	clr.w	naff
	clr.w	nsons
	clr.l	value
	movem.l	(sp)+,d2-d7/a2-a4
	rts

; output -> file
write:
	pea	out_buf			; Fwrite
	move.l	pos_output,d0
	sub.l	#out_buf,d0
	move.l	d0,-(sp)
	move.w	fname,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	#out_buf,pos_output
	rts

; Hooks : sound (handle 1, 2, 3...), display (offset logged ; returns 0, 1, 0, 1...).
c_sound:	addq.w	#1,nsons
	moveq	#0,d0
	move.w	nsons,d0
	rts
c_snd:	cmp.l	#$8465,d0		; (call_snd : a sound effect if 654 -> handles 1, 2, 3... ; else 0)
	bne.s	.z
	tst.w	$654(a5)
	beq.s	.z
	bra.s	c_sound
.z:	moveq	#0,d0
	rts
c_display:				; (returns the call's parity + the case's number ; in box_ans too :
				;  0x48610's answer, as cockpit.i gives it)
	moveq	#0,d1
	move.w	naff,d1
	lea	log,a0
	move.l	d0,(a0,d1.l*4)
	addq.w	#1,naff
	add.w	num_case+2,d1
	moveq	#1,d0
	and.w	d1,d0
	move.w	d0,box_ans
	rts

; Input module (op 22) : read from the case's script ; d8d and cursor : logged.
c_entry:
	move.l	script,a1
	cmp.w	#ENT_KEYBOARD,d0
	bne	.p
	move.l	(a1)+,(a0)		; Ctrl, Alt, Shift
	moveq	#0,d0
	bra	.f
.p:	cmp.w	#ENT_PEEK,d0
	beq	.ev
	cmp.w	#ENT_POLL,d0
	bne	.e
.ev:	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.w	-16(a1),d0		; class
	bra	.f
.e:	cmp.w	#ENT_STATE,d0
	bne	.j
	move.w	(a1)+,d0
	bra	.f
.j:	move.l	#$ead0,d1		; (d8d, cursor)
	cmp.w	#ENT_D8D,d0
	beq	.j1
	move.l	#$ca76,d1
.j1:	moveq	#0,d0
	move.w	naff,d0
	lea	log,a0
	move.l	d1,(a0,d0.l*4)
	addq.w	#1,naff
	moveq	#0,d0
	rts
.f:	move.l	a1,script
	rts

; Operations : d0-d3 = arguments 0 to 3, a0 -> arguments 3 to 5 (vector) ; returned value : d0.
op_nothing:
	rts
op_objects:
	bra	F_2b06b
op_duration:
	bra	F_2acf9
op_decision:
	bra	F_2c0d0
op_collisions:
	bra	F_2b89d
op_animation:
	bra	F_2b67b
op_manoeuvre:
	bra	F_477e8
op_shots:
	bra	F_2ea1d
op_shot:	bsr	F_2f228
	bra	render
op_damage:
	bsr	p_damage
	bra	render
op_destruction:
	bsr	F_2e7c5
	bra	render
op_wave:
	bra	F_312dd
op_pilot:
	bra	F_4310f
op_situation:
	bra	F_449d4
op_threat:
	bsr	F_43e01
	bra	render
op_missile:
	bsr	F_2f782
	bra	render
op_explosion:
	bsr	F_2e449
	bra	render
op_debris:
	bra	F_2e03b
op_step:	bra	F_5515
op_record:
	bra	F_2cacc
op_radio:
	bra	F_2d2b8
op_loop:				; d0 = number of loop turns, each one recorded
	move.l	d0,step_n
.p:	subq.l	#1,step_n
	bmi.s	.f
	bsr	loop_turn
	move.l	d0,value
	bsr	enregistrer
	bra.s	.p
.f:	rts
op_stage:				; d0 = 1 + number of turns : a TrainSim stage, then
	subq.l	#1,d0			; loop turns, each one recorded
	move.l	d0,-(sp)
	bsr	ms_set_campaign
	bsr	F_stage_trainsim
	bsr	enregistrer
	move.l	(sp)+,d0
	bra	op_loop
op_mission:				; d0 = 1 + number of turns, d2, d3 = series, number :
	subq.l	#1,d0			; campaign mission, then loop turns
	move.l	d0,-(sp)
	bsr	ms_set_campaign
	move.w	d2,d0
	move.w	d3,d1
	bsr	F_mission
	bsr	enregistrer
	move.l	(sp)+,d0
	bra	op_loop
op_continuous:				; d0 = number of complete steps, each one recorded
	move.l	d0,step_n
.p:	subq.l	#1,step_n
	bmi.s	.f
	bsr	F_5515
	bsr	enregistrer
	bra.s	.p
.f:	rts
render:	move.l	d0,value
	rts

	include	"flight.i"
	include	"dralthi.i"
	include	"ia.i"
	include	"combat.i"
	include	"loop.i"
	include	"mission.i"
	include	"asteroids.i"
F_4549b:				; (radio.i, debriefing.i : not here ; the sound's director, which
F_6f38:					;  calls them, does nothing without a card : 772C = 0)
	moveq	#0,d0
	rts
nav_22bb7:				; (instruments.i : not here ; order 6 of a transport, campaign only :
nav_22ab4:				;  not in the TrainSim ; 0x22ab4 and 0x2d20f (autopilot.i) : the jump in
F_2d20f:				;  of a big ship, order 7)
	NONMOD	207

	section	data
name:	dc.b	"IAT.BIN",0
	even
payload:
	incbin	"iat.bin"
	even
data_mission:
	incbin	"mission.bin"
	even
sm2_data:				; (dralthi.i, as WCDATA\SM2.DAT)
	incbin	"sm2.bin"

	section	bss
speed_limiter:	ds.b	1		; (loop.i)
cheat_invul:	ds.b	1		; (loop.i, combat.i)
campaign_num:	ds.w	1		; (mission.i : 0 Vega for the tests)
op:		ds.w	1
snap:		ds.w	1
args:		ds.l	6
number:		ds.l	1
num_case:	ds.l	1
step_n:		ds.l	1
script:		ds.l	1		; scripted inputs of the case (op 22)
script_end:	ds.l	1
states:		ds.l	1
pcas:		ds.l	1
pos_output:	ds.l	1
fname:	ds.w	1
value:		ds.l	1
nsons:		ds.w	1
naff:		ds.w	1
log:	ds.l	256
origin:	ds.b	$10000
state_mem:	ds.b	$10000
out_buf:		ds.b	BUFFER
