; flight_o.s - test des fonctions d'un objet de src/flight.i (rotations, mouvement, actionneur, consigne,
; postcombustion) sur des etats tires de parties reelles : build/data/volo.bin (tools-py/wc/
; test_objet68.py cas) : nombre d'etats (mot), etats (64 Ko chacun, ordre 68000), nombre de cas,
; puis par cas : operation, etat, objet, etat force, minuteur force (mots ; 0x7FFF : sans), argument
; (mot long). Chaque cas part d'une copie de son etat ; les champs de l'objet et l'etat global
; touches (table zones) sont ecrits dans C:\VOLO.BIN (128 octets par cas).

	include	"falcon.i"

NO	equ	$7fff

main:
	cmp.w	#60,cpu_type		; (multiplication et division 64 bits sauf sur 68060 : flight.i)
	slo	flight_fast
	lea	payload,a0
	move.w	(a0)+,d0
	move.l	a0,states
	moveq	#0,d1
	move.w	d0,d1
	swap	d1			; x 64 Ko
	add.l	d1,a0
	move.w	(a0)+,number
	move.l	a0,pcas
	lea	output,a3
	move.l	a3,pos_output
	move.w	number,d7
	bra	.rest
.case:	move.w	d7,compte
	move.l	pcas,a4
	movem.w	(a4)+,d0-d4		; op, etat, objet, etat force, minuteur force
	move.l	(a4)+,arg
	move.l	a4,pcas
	movem.w	d0-d4,op
	move.l	states,a0		; copie de l'etat
	moveq	#0,d1
	move.w	snap,d1
	swap	d1
	add.l	d1,a0
	lea	travail,a1
	move.w	#$10000/16-1,d1
.cp:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d1,.cp
	lea	travail,a5
	tst.b	fac_ready		; (table des facteurs, une fois : flight.i)
	bne.s	.fp
	bsr	flight_factors_ready
.fp:
	move.w	objet,d1
	add.w	d1,d1
	cmp.w	#NO,force_e
	beq.s	.m
	move.w	force_e,$CA56(a5,d1.w)
.m:	cmp.w	#NO,force_m
	beq.s	.go
	move.w	force_m,$C68A(a5,d1.w)
.go:	move.w	op,d0
	add.w	d0,d0
	move.w	.ops(pc,d0.w),d0
	jsr	.ops(pc,d0.w)
	lea	travail,a5		; zones -> sortie
	move.l	pos_output,a1
	move.l	a1,a2
	lea	zones(pc),a3
.z:	move.l	(a3)+,d0		; adresse
	beq.s	.zf
	move.w	(a3)+,d1		; pas par objet
	move.w	(a3)+,d2		; octets
	mulu.w	objet,d1
	add.l	d1,d0
	lea	(a5,d0.l),a0
	subq.w	#1,d2
.zc:	move.b	(a0)+,(a1)+
	dbra	d2,.zc
	bra.s	.z
.zf:	lea	128(a2),a2
	move.l	a2,pos_output
	move.w	compte,d7
.rest:	dbra	d7,.case
	clr.w	-(sp)			; Fcreate("VOLO.BIN")
	pea	name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.over
	move.w	d0,d7
	pea	output			; Fwrite
	move.l	pos_output,d0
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

.ops:	dc.w	op_nothing-.ops, op_rot-.ops, op_mvt-.ops, op_act-.ops, op_cons-.ops, op_versc-.ops
	dc.w	op_pc-.ops, op_rotr-.ops, op_mvt364-.ops

op_nothing:
	rts
op_rot:	move.w	objet,d0
	bra	flight_rotations
op_mvt:	move.w	objet,d0
	bra	flight_motion
op_act:	move.w	objet,d0
	bra	flight_actuator
op_cons:
	move.w	objet,d0
	bsr	flight_object
	move.l	arg,d0
	bra	flight_setpoint
op_versc:
	move.w	objet,d0
	bsr	flight_object
	move.l	arg,d0
	bra	flight_setpoint_to
op_pc:	move.w	objet,d0
	move.w	arg+2,d1
	bra	flight_afterburner
op_rotr:				; roulis force a arg, puis rotations
	move.w	objet,d0
	add.w	d0,d0
	move.w	arg+2,$D1AC(a5,d0.w)
	move.w	objet,d0
	bra	flight_rotations
op_mvt364:				; C364 force a arg, puis mouvement
	move.w	objet,d0
	add.w	d0,d0
	move.w	arg+2,$C364(a5,d0.w)
	move.w	objet,d0
	bra	flight_motion

; zones ecrites : adresse (mot long), pas par objet, octets (memes zones : test_objet68.py)
zones:	dc.l	$A9C2
	dc.w	12,12
	dc.l	$CAE2
	dc.w	12,12
	dc.l	$AEB6
	dc.w	12,12
	dc.l	$B1B6
	dc.w	12,12
	dc.l	$B4B6
	dc.w	12,12
	dc.l	$CA56
	dc.w	2,2
	dc.l	$C68A
	dc.w	2,2
	dc.l	$BF42
	dc.w	2,2
	dc.l	$BD9A
	dc.w	2,2
	dc.l	$D1AC
	dc.w	2,2
	dc.l	$C6BE
	dc.w	2,2
	dc.l	$C378
	dc.w	2,2
	dc.l	$B8E2
	dc.w	2,2
	dc.l	$BE6C
	dc.w	4,4
	dc.l	$B9F6
	dc.w	4,4
	dc.l	$C458
	dc.w	1,1
	dc.l	$3BD0
	dc.w	0,4
	dc.l	$9152
	dc.w	0,4
	dc.l	$BB82
	dc.w	0,12
	dc.l	$3F4A
	dc.w	0,10
	dc.l	0

	include	"flight.i"

	section	data
name:	dc.b	"VOLO.BIN",0
	even
payload:
	incbin	"volo.bin"

	section	bss
op:		ds.w	1
snap:		ds.w	1
objet:		ds.w	1
force_e:	ds.w	1
force_m:	ds.w	1
arg:		ds.l	1
compte:		ds.w	1
number:		ds.w	1
states:		ds.l	1
pcas:		ds.l	1
pos_output:	ds.l	1
travail:	ds.b	$10000
output:		ds.b	128*12000
