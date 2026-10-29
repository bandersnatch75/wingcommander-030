; iat.s - test de l'IA et des combats (src/ia.i, src/combat.i) sur des etats de parties reelles :
; build/data/iat.bin (tools-py/wc/test_ia68.py cas) : nombre d'etats (mot), etats (64 Ko chacun,
; ordre 68000), nombre de cas (mot long), puis par cas : operation, etat (mots), 6 arguments (mots
; longs), nombre de correctifs (mot), correctifs (adresse : mot, octet, 0). Chaque cas part d'une
; copie corrigee de son etat ; sortie dans C:\IAT.BIN, par cas : code de branche non modelisee
; (mot, 0 : aucune), valeur rendue (mot long), affichages appeles (nombre : mot, offsets : mots
; longs), sons (nombre : mot), mots longs changes de l'etat (nombre : mot long, puis adresse : mot,
; valeur : mot long) ; pas en continu (op 21) : un enregistrement par pas, puis celui du cas. Sons : poignees 1, 2, 3... ; affichages : rendent 0, 1, 0, 1... (1, 0...
; dans les cas impairs).

	include	"falcon.i"

BUFFER	equ	$100000			; sortie ecrite par morceaux
	ifd	CAS_PAR_CAS
THRESHOLD	equ	0			; (mise au point : ecrite apres chaque cas)
	else
THRESHOLD	equ	BUFFER-$20000
	endc

main:
	cmp.w	#60,cpu_type		; (multiplication et division 64 bits sauf sur 68060 : vol.i)
	slo	flight_fast
	move.l	a6,-(sp)
	clr.w	-(sp)			; Fcreate("IAT.BIN")
	pea	nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,fichier
	bmi	.fin
	lea	donnees,a0
	move.w	(a0)+,d0
	move.l	a0,etats
	moveq	#0,d1
	move.w	d0,d1
	swap	d1			; x 64 Ko
	add.l	d1,a0
	move.l	(a0)+,nombre
	move.l	a0,pcas
	move.l	#-1,num_case
	move.l	#sortie,pos_output
	move.l	#c_sound,hook_sound
	move.l	#c_display,hook_display
	move.l	#c_entry,hook_entry
.cas:	tst.l	nombre
	beq	.tout
	subq.l	#1,nombre
	addq.l	#1,num_case
	move.l	pcas,a4
	move.w	(a4)+,op
	move.w	(a4)+,snap
	movem.l	(a4)+,d0-d5
	movem.l	d0-d5,args
	move.w	(a4)+,d6		; correctifs
	move.w	d6,d0
	ext.l	d0
	lsl.l	#2,d0
	move.l	(a4,d0.l),d1		; (puis le script des entrees : longueur, octets)
	lea	4(a4,d0.l),a0
	move.l	a0,script
	add.l	d1,a0
	move.l	a0,script_end
	move.l	etats,a0		; copie de l'etat -> origine
	moveq	#0,d1
	move.w	snap,d1
	swap	d1
	add.l	d1,a0
	lea	origine,a1
	move.w	#$10000/16-1,d1
.cp:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d1,.cp
	lea	origine,a1
	bra.s	.cs
.cor:	moveq	#0,d1
	move.w	(a4)+,d1
	move.b	(a4)+,(a1,d1.l)
	addq.l	#1,a4
.cs:	dbra	d6,.cor
	move.l	script_end,pcas
	lea	origine,a0		; origine -> travail
	lea	travail,a1
	move.w	#$10000/16-1,d1
.cp2:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d1,.cp2
	clr.w	nsons
	clr.w	naff
	clr.w	nm_code
	clr.l	valeur
	lea	travail,a5
	tst.b	fac_ready		; (table des facteurs, une fois : vol.i)
	bne.s	.fp
	bsr	flight_factors_ready
.fp:
	move.l	sp,nm_sp
	move.l	#.apres,nm_return
	move.w	op,d0
	add.w	d0,d0
	move.w	.ops(pc,d0.w),d0
	lea	.ops(pc,d0.w),a0
	pea	.apres(pc)		; (retour de l'operation)
	move.l	a0,-(sp)
	movem.l	args,d0-d3
	lea	args+12,a0		; (vecteur des arguments 3-5)
	rts				; (saut a l'operation)
.apres:	bsr	enregistrer
	bra	.cas
.tout:	bsr	ecrire
	move.w	fichier,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	ifd	ARRET_HATARI
	pea	nf_name			; Hatari arrete (NatFeats NF_SHUTDOWN, --natfeats on)
	bsr	nf_id
	addq.l	#4,sp
	tst.l	d0
	beq.s	.fin
	clr.l	-(sp)
	move.l	d0,-(sp)
	bsr	nf_call
	addq.l	#8,sp
	endc
.fin:	move.l	(sp)+,a6
	rts

.ops:	dc.w	op_nothing-.ops, op_objects-.ops, op_duration-.ops, op_decision-.ops
	dc.w	op_collisions-.ops, op_animation-.ops, op_manoeuvre-.ops, op_shots-.ops
	dc.w	op_shot-.ops, op_damage-.ops, op_destruction-.ops, op_wave-.ops, op_pilot-.ops
	dc.w	op_situation-.ops, op_threat-.ops, op_missile-.ops, op_explosion-.ops
	dc.w	op_debris-.ops, op_step-.ops, op_record-.ops, op_radio-.ops, op_continuous-.ops
	dc.w	op_loop-.ops, op_stage-.ops, op_mission-.ops

	ifd	ARRET_HATARI
nf_id:	dc.w	$7300
	rts
nf_call:
	dc.w	$7301
	rts
nf_name:	dc.b	"NF_SHUTDOWN",0
	even
	endc

; Enregistrement du cas (ou du pas) : code, valeur, affichages, sons, mots longs changes depuis
; l'origine (qui devient l'etat courant) ; sortie ecrite si le tampon est presque plein.
enregistrer:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	pos_output,a2
	move.w	nm_code,(a2)+
	move.l	valeur,(a2)+
	move.w	naff,d0
	move.w	d0,(a2)+
	lea	journal,a0
	bra.s	.js
.j:	move.l	(a0)+,(a2)+
.js:	dbra	d0,.j
	move.w	nsons,(a2)+
	move.l	a2,a3			; (nombre de changements)
	addq.l	#4,a2
	moveq	#0,d5
	lea	origine,a0
	lea	travail,a1
	move.w	#$10000/4-1,d7
.cmp:	cmpm.l	(a0)+,(a1)+
	bne.s	.dif
.cmps:	dbra	d7,.cmp
	bra.s	.cmpf
.dif:	move.l	a1,d0
	sub.l	#travail+4,d0
	move.w	d0,(a2)+
	move.l	-4(a1),d0
	move.l	d0,(a2)+
	move.l	d0,-4(a0)
	addq.l	#1,d5
	bra.s	.cmps
.cmpf:	move.l	d5,(a3)
	move.l	a2,pos_output
	sub.l	#sortie,a2
	cmp.l	#THRESHOLD,a2
	blt.s	.f
	bsr	ecrire
.f:	clr.w	naff
	clr.w	nsons
	clr.l	valeur
	movem.l	(sp)+,d2-d7/a2-a4
	rts

; sortie -> fichier
ecrire:
	pea	sortie			; Fwrite
	move.l	pos_output,d0
	sub.l	#sortie,d0
	move.l	d0,-(sp)
	move.w	fichier,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	#sortie,pos_output
	rts

; Crochets : son (poignee 1, 2, 3...), affichage (offset journalise ; rend 0, 1, 0, 1...).
c_sound:	addq.w	#1,nsons
	moveq	#0,d0
	move.w	nsons,d0
	rts
c_display:				; (rend la parite de l'appel + numero du cas)
	moveq	#0,d1
	move.w	naff,d1
	lea	journal,a0
	move.l	d0,(a0,d1.l*4)
	addq.w	#1,naff
	add.w	num_case+2,d1
	moveq	#1,d0
	and.w	d1,d0
	rts

; Module d'entrees (op 22) : lu dans le script du cas ; d8d et curseur : journalises.
c_entry:
	move.l	script,a1
	cmp.w	#ENT_KEYBOARD,d0
	bne	.p
	move.l	(a1)+,(a0)		; Ctrl, Alt, Maj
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
	move.w	-16(a1),d0		; classe
	bra	.f
.e:	cmp.w	#ENT_STATE,d0
	bne	.j
	move.w	(a1)+,d0
	bra	.f
.j:	move.l	#$ead0,d1		; (d8d, curseur)
	cmp.w	#ENT_D8D,d0
	beq	.j1
	move.l	#$ca76,d1
.j1:	moveq	#0,d0
	move.w	naff,d0
	lea	journal,a0
	move.l	d1,(a0,d0.l*4)
	addq.w	#1,naff
	moveq	#0,d0
	rts
.f:	move.l	a1,script
	rts

; Operations : d0-d3 = arguments 0 a 3, a0 -> arguments 3 a 5 (vecteur) ; valeur rendue : d0.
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
	bra	rendu
op_damage:
	bsr	p_damage
	bra	rendu
op_destruction:
	bsr	F_2e7c5
	bra	rendu
op_wave:
	bra	F_312dd
op_pilot:
	bra	F_4310f
op_situation:
	bra	F_449d4
op_threat:
	bsr	F_43e01
	bra	rendu
op_missile:
	bsr	F_2f782
	bra	rendu
op_explosion:
	bsr	F_2e449
	bra	rendu
op_debris:
	bra	F_2e03b
op_step:	bra	F_5515
op_record:
	bra	F_2cacc
op_radio:
	bra	F_2d2b8
op_loop:				; d0 = nombre de tours de boucle, chacun enregistre
	move.l	d0,step_n
.p:	subq.l	#1,step_n
	bmi.s	.f
	bsr	loop_turn
	move.l	d0,valeur
	bsr	enregistrer
	bra.s	.p
.f:	rts
op_stage:				; d0 = 1 + nombre de tours : etape du TrainSim, puis
	subq.l	#1,d0			; tours de boucle, chacun enregistre
	move.l	d0,-(sp)
	bsr	F_stage_trainsim
	bsr	enregistrer
	move.l	(sp)+,d0
	bra	op_loop
op_mission:				; d0 = 1 + nombre de tours, d2, d3 = serie, numero :
	subq.l	#1,d0			; mission de la campagne, puis tours de boucle
	move.l	d0,-(sp)
	move.w	d2,d0
	move.w	d3,d1
	bsr	F_mission
	bsr	enregistrer
	move.l	(sp)+,d0
	bra	op_loop
op_continuous:				; d0 = nombre de pas complets, chacun enregistre
	move.l	d0,step_n
.p:	subq.l	#1,step_n
	bmi.s	.f
	bsr	F_5515
	bsr	enregistrer
	bra.s	.p
.f:	rts
rendu:	move.l	d0,valeur
	rts

	include	"vol.i"
	include	"ia.i"
	include	"combat.i"
	include	"boucle.i"
	include	"mission.i"
	include	"asteroides.i"

	section	data
nom:	dc.b	"IAT.BIN",0
	even
donnees:
	incbin	"iat.bin"
	even
data_mission:
	incbin	"mission.bin"

	section	bss
op:		ds.w	1
snap:		ds.w	1
args:		ds.l	6
nombre:		ds.l	1
num_case:	ds.l	1
step_n:		ds.l	1
script:		ds.l	1		; entrees scriptees du cas (op 22)
script_end:	ds.l	1
etats:		ds.l	1
pcas:		ds.l	1
pos_output:	ds.l	1
fichier:	ds.w	1
valeur:		ds.l	1
nsons:		ds.w	1
naff:		ds.w	1
journal:	ds.l	256
origine:	ds.b	$10000
travail:	ds.b	$10000
sortie:		ds.b	BUFFER
