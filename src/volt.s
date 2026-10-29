; volt.s - test de src/vol.i (logique du vol, 68030) contre le modele Python : les cas de
; build/data/volt.bin (tools-py/wc/test_vol68.py cas) sont calcules un par un, les resultats
; ecrits dans C:\VOLT.BIN ; puis test_vol68.py comparer (scripts/vol68_test.sh).
; volt.bin : etat du vol (64 Ko, tables comprises, ordre 68000), nombre de cas (mot), puis par
; cas : operation (mot), 0 (mot), 6 mots longs d'entree. Sortie : 4 mots longs par cas.

	include	"falcon.i"

main:
	cmp.w	#60,cpu_type		; (multiplication et division 64 bits sauf sur 68060 : vol.i)
	slo	vol_rapide
	lea	etat,a5
	bsr	vol_facteurs_prets	; (table des facteurs : vol.i)
	lea	cas,a4
	lea	sortie,a3
	move.w	nombre,d7
	bra	.suite
.cas:	move.w	(a4)+,d0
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
.suite:	dbra	d7,.cas
	clr.w	-(sp)			; Fcreate("VOLT.BIN")
	pea	nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.fin
	move.w	d0,d7
	pea	sortie			; Fwrite
	move.l	a3,d0
	sub.l	#sortie,d0
	move.l	d0,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.fin:	rts

.ops:	dc.w	op_rien-.ops, op_fmul-.ops, op_fdiv-.ops, op_facteur-.ops, op_longueur-.ops
	dc.w	op_hasard-.ops, op_hypot-.ops, op_cos-.ops, op_acos-.ops, op_vectoriel-.ops
	dc.w	op_normaliser-.ops, op_scalaire-.ops

op_rien:
	rts
op_fmul:
	movem.l	entree,d0-d1
	bsr	vol_fmul
	move.l	d0,resultat
	rts
op_fdiv:
	movem.l	entree,d0-d1
	bsr	vol_fdiv
	move.l	d0,resultat
	rts
op_facteur:
	movem.l	entree,d0-d1
	bsr	vol_facteur
	move.l	d0,resultat
	rts
op_longueur:
	lea	entree,a0
	bsr	vol_longueur
	move.l	d0,resultat
	rts
op_hasard:				; entree : etat, n
	move.l	entree,E_HASARD(a5)
	move.l	entree+4,d0
	bsr	vol_hasard
	move.l	d0,resultat
	move.l	E_HASARD(a5),resultat+4
	rts
op_hypot:				; resultat : racine, compteur, somme laissee
	clr.w	T_RACINE_N(a5)
	move.l	#-1,T_RACINE(a5)
	move.l	#-1,T_RACINE+4(a5)
	movem.l	entree,d0-d1
	bsr	vol_hypot
	move.l	d0,resultat
	moveq	#0,d0
	move.w	T_RACINE_N(a5),d0
	move.l	d0,resultat+4
	move.l	T_RACINE(a5),d0
	or.l	T_RACINE+4(a5),d0
	move.l	d0,resultat+8
	rts
op_cos:
	move.l	entree,d0
	bsr	vol_cos
	move.l	d0,resultat
	move.l	entree,d0
	bsr	vol_sin
	move.l	d0,resultat+4
	rts
op_acos:
	move.l	entree,d0
	bsr	vol_acos
	move.l	d0,resultat
	move.l	entree,d0
	bsr	vol_asin
	move.l	d0,resultat+4
	rts
op_vectoriel:
	lea	entree,a0
	lea	entree+12,a1
	lea	resultat,a2
	bra	vol_vectoriel
op_normaliser:
	lea	entree,a0
	bsr	vol_normaliser
	move.l	d0,resultat+12
	movem.l	entree,d0-d2
	movem.l	d0-d2,resultat
	rts
op_scalaire:
	lea	entree,a0
	lea	entree+12,a1
	bsr	vol_scalaire
	move.l	d0,resultat
	rts

	include	"vol.i"

	section	data
nom:	dc.b	"VOLT.BIN",0
	even
etat:	incbin	"volt.bin"
nombre	equ	etat+$10000
cas	equ	etat+$10002

	section	bss
entree:		ds.l	6
resultat:	ds.l	4
sortie:		ds.b	16*40000		; (40 000 cas au plus)
