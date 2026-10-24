; diag_code.i - routines du diagnostic (-DDIAG, voir diag.i), reprises de tempest-falcon :
; lignes de VOLDIAG.TXT, pieges des vecteurs 2 a 8 (erreur de bus, d'adresse, instruction
; illegale, division par zero, CHK, TRAPV, privilege) : ligne EXCEPTION (numero, PC relatif a
; `start` = position dans un listing -L, adresse fautive des erreurs de bus, SR), puis sortie
; propre (clavier ; falcon.i rend la video).

	ifd	DIAG
; a1 = texte (0 a la fin), d0.l = valeur -> une ligne de VOLDIAG.TXT. Preserve les registres.
diag_note:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	diag_ligne,a0
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	move.b	#' ',-1(a0)
	moveq	#8-1,d2
.h:	rol.l	#4,d0
	moveq	#15,d1
	and.w	d0,d1
	move.b	.chiffres(pc,d1.w),(a0)+
	dbra	d2,.h
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	move.l	a0,d6
	sub.l	#diag_ligne,d6
	move.w	#1,-(sp)		; Fopen(nom, ecriture)
	pea	diag_nom
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bpl.s	.o
	clr.w	-(sp)			; absent : Fcreate
	pea	diag_nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
.o:	move.w	d0,d7
	move.w	#2,-(sp)		; Fseek(0, handle, depuis la fin)
	move.w	d7,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	pea	diag_ligne		; Fwrite
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts
.chiffres:	dc.b	"0123456789ABCDEF"

; VOLDIAG.TXT vide. Preserve les registres.
diag_vider:
	movem.l	d0-d2/a0-a2,-(sp)
	clr.w	-(sp)			; Fcreate (tronque)
	pea	diag_nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; d0.l = adresse affichee par le Videl ($ff8201, $ff8203, $ff820d)
diag_videl:
	moveq	#0,d0
	move.b	$ffff8201.w,d0
	swap	d0
	move.b	$ffff8203.w,d0
	lsl.w	#8,d0
	move.b	$ffff820d.w,d0
	rts

; a0 = debut, d1.l = octets (multiple de 4) -> d0.l = somme des mots longs. Garde les registres.
diag_somme:
	movem.l	d1/a0,-(sp)
	moveq	#0,d0
	lsr.l	#2,d1
	beq.s	.f
.s:	add.l	(a0)+,d0
	subq.l	#1,d1
	bne.s	.s
.f:	movem.l	(sp)+,d1/a0
	rts

; Pieges des vecteurs 2-8 (superviseur). diag_pile : pile a l'entree de main.
pieges_poser:
	movem.l	d0/a0-a2,-(sp)
	lea	8.w,a0
	lea	pieges_anciens,a1
	lea	pieges,a2
	moveq	#7-1,d0
.p:	move.l	(a0),(a1)+
	move.l	a2,(a0)+
	addq.l	#4,a2			; (chaque entree : bsr.s + nop = 4 octets)
	dbra	d0,.p
	move.w	#1,pieges_actifs
	movem.l	(sp)+,d0/a0-a2
	rts
pieges_rendre:
	movem.l	d0/a0-a1,-(sp)
	tst.w	pieges_actifs
	beq.s	.f
	lea	8.w,a0
	lea	pieges_anciens,a1
	moveq	#7-1,d0
.r:	move.l	(a1)+,(a0)+
	dbra	d0,.r
	clr.w	pieges_actifs
.f:	movem.l	(sp)+,d0/a0-a1
	rts
pieges:
	rept	7
	bsr.s	piege
	nop
	endr
piege:					; (sp) = retour du bsr (-> numero), puis la trame d'exception
	move.w	#$2700,sr
	move.l	(sp)+,d1
	sub.l	#pieges+2,d1
	lsr.l	#2,d1
	addq.l	#2,d1			; numero du vecteur
	moveq	#0,d2
	move.w	(sp),d2			; SR
	move.l	2(sp),d3		; PC
	moveq	#0,d4
	move.w	6(sp),d0		; format $a / $b (erreur de bus) : adresse fautive en +$10
	lsr.w	#8,d0
	lsr.w	#4,d0
	cmp.w	#$a,d0
	blo.s	.a
	move.l	$10(sp),d4
.a:	move.l	diag_pile,sp
	bsr	pieges_rendre
	move.w	#$2300,sr
	NOTE	"EXCEPTION",d1
	sub.l	#start,d3
	NOTE	"  PC-start",d3
	NOTE	"  adresse",d4
	NOTE	"  SR",d2
	move.l	#msg_exception,exit_msg
	move.w	#1,sortie_attente
	bsr	retirer_ikbd
	rts				; (retour de main : falcon.i rend la video)

	section	data
diag_nom:	dc.b	"VOLDIAG.TXT",0
msg_exception:	dc.b	"Exception : voir VOLDIAG.TXT",13,10,0
	even
	section	bss
diag_ligne:	ds.b	128
diag_pile:	ds.l	1
pieges_anciens:	ds.l	7
pieges_actifs:	ds.w	1
	section	text
	endc
