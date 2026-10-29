; flight_t.s - test de src/flight.i (logique du vol, 68030) contre le modele Python : les cas de
; build/data/volt.bin (tools-py/wc/test_flight68.py cas) sont calcules un par un, les resultats
; ecrits dans C:\VOLT.BIN ; puis test_flight68.py comparer (scripts/flight68_test.sh).
; volt.bin : etat du vol (64 Ko, tables comprises, ordre 68000), nombre de cas (mot), puis par
; cas : operation (mot), 0 (mot), 6 mots longs d'entree. Sortie : 4 mots longs par cas.

	include	"falcon.i"

main:
	cmp.w	#60,cpu_type		; (multiplication et division 64 bits sauf sur 68060 : flight.i)
	slo	flight_fast
	lea	state,a5
	bsr	flight_factors_ready	; (table des facteurs : flight.i)
	lea	case,a4
	lea	output,a3
	move.w	number,d7
	bra	.rest
.case:	move.w	(a4)+,d0
	addq.l	#2,a4
	movem.l	(a4)+,d1-d6
	movem.l	d1-d6,entree
	clr.l	resultat
	clr.l	resultat+4
	clr.l	resultat+8
	clr.l	resultat+12
	movem.l	d7/a3-a4,-(sp)
	add.w	d0,d0
	move.w	.ops(pc,d0.w),d0
	jsr	.ops(pc,d0.w)
	movem.l	(sp)+,d7/a3-a4
	movem.l	resultat,d0-d3
	movem.l	d0-d3,(a3)
	lea	16(a3),a3
.rest:	dbra	d7,.case
	clr.w	-(sp)			; Fcreate("VOLT.BIN")
	pea	name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.over
	move.w	d0,d7
	pea	output			; Fwrite
	move.l	a3,d0
	sub.l	#output,d0
	move.l	d0,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.over:	rts

.ops:	dc.w	op_nothing-.ops, op_fmul-.ops, op_fdiv-.ops, op_factor-.ops, op_length-.ops
	dc.w	op_random-.ops, op_hypot-.ops, op_cos-.ops, op_acos-.ops, op_cross-.ops
	dc.w	op_normalise-.ops, op_dot-.ops

op_nothing:
	rts
op_fmul:
	movem.l	entree,d0-d1
	bsr	flight_fmul
	move.l	d0,resultat
	rts
op_fdiv:
	movem.l	entree,d0-d1
	bsr	flight_fdiv
	move.l	d0,resultat
	rts
op_factor:
	movem.l	entree,d0-d1
	bsr	flight_factor
	move.l	d0,resultat
	rts
op_length:
	lea	entree,a0
	bsr	flight_length
	move.l	d0,resultat
	rts
op_random:				; entree : etat, n
	move.l	entree,E_RANDOM(a5)
	move.l	entree+4,d0
	bsr	flight_random
	move.l	d0,resultat
	move.l	E_RANDOM(a5),resultat+4
	rts
op_hypot:				; resultat : racine, compteur, somme laissee
	clr.w	T_ROOT_N(a5)
	move.l	#-1,T_ROOT(a5)
	move.l	#-1,T_ROOT+4(a5)
	movem.l	entree,d0-d1
	bsr	flight_hypot
	move.l	d0,resultat
	moveq	#0,d0
	move.w	T_ROOT_N(a5),d0
	move.l	d0,resultat+4
	move.l	T_ROOT(a5),d0
	or.l	T_ROOT+4(a5),d0
	move.l	d0,resultat+8
	rts
op_cos:
	move.l	entree,d0
	bsr	flight_cos
	move.l	d0,resultat
	move.l	entree,d0
	bsr	flight_sin
	move.l	d0,resultat+4
	rts
op_acos:
	move.l	entree,d0
	bsr	flight_acos
	move.l	d0,resultat
	move.l	entree,d0
	bsr	flight_asin
	move.l	d0,resultat+4
	rts
op_cross:
	lea	entree,a0
	lea	entree+12,a1
	lea	resultat,a2
	bra	flight_cross
op_normalise:
	lea	entree,a0
	bsr	flight_normalise
	move.l	d0,resultat+12
	movem.l	entree,d0-d2
	movem.l	d0-d2,resultat
	rts
op_dot:
	lea	entree,a0
	lea	entree+12,a1
	bsr	flight_dot
	move.l	d0,resultat
	rts

	include	"flight.i"

	section	data
name:	dc.b	"VOLT.BIN",0
	even
state:	incbin	"volt.bin"
number	equ	state+$10000
case	equ	state+$10002

	section	bss
entree:		ds.l	6
resultat:	ds.l	4
output:		ds.b	16*40000		; (40 000 cas au plus)
