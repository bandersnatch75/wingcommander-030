; dspt.s - etude du DSP en coprocesseur (docs/dsp_geometrie.md) : les cas de build/data/dspt.bin
; (tools-py/wc/test_geom.py cas) sont calcules par src/geom.a56 (un aller-retour par le port hote
; par cas), puis par vol.i (68030), temps de chacun en tics de 200 Hz ; tout est ecrit dans
; C:\DSPT.BIN (test_geom.py comparer ; scripts/geom_test.sh).

	include	"falcon.i"

HOTE_ISR	equ	$ffffa202	; port hote du DSP : bit 0 mot recu, bit 1 emetteur libre
HOTE_DATA	equ	$ffffa204	; (mot long : octets 1-3 = le mot de 24 bits)

main:
	cmp.w	#60,type_cpu		; (vol.i : 64 bits sauf sur 68060)
	slo	vol_rapide
	lea	etat,a5
	bsr	vol_facteurs_prets
	clr.w	-(sp)			; Dsp_ExecBoot(chargeur) : DSP remis a zero, puis le binaire de
	move.l	#DSP_CHARGEUR_BOOT_MOTS,-(sp) ;  geom.a56 par le port hote, et le type 3 (fin)
	pea	chargeur
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	lea	geom,a0
	move.w	#DSP_GEOM_MOTS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	dsp_ecrire
	dbra	d1,.c
	moveq	#3,d0
	bsr	dsp_ecrire
	moveq	#5,d0			; echo : le programme tourne ?
	bsr	dsp_ecrire
	move.l	#$123456,d0
	bsr	dsp_ecrire
	bsr	dsp_lire
	moveq	#4,d0			; tables des facteurs
	bsr	dsp_ecrire
	lea	tables,a0
	move.w	(a0)+,d1
	subq.w	#1,d1
.t:	move.l	(a0)+,d0
	bsr	dsp_ecrire
	dbra	d1,.t
	; DSP : chaque lot
	lea	cas,a4
	lea	sortie,a3
	lea	tics,a2
	moveq	#1,d6			; operation
.lot:	move.l	(a4)+,d7		; nombre
	beq	.m68
	bsr	tic
	move.l	d0,(a2)
	bra.s	.s2
.s:	move.l	d6,d0
	bsr	dsp_ecrire
	move.l	(a4)+,d0
	bsr	ecrire32
	move.l	(a4)+,d0
	bsr	ecrire32
	cmp.w	#3,d6
	bne.s	.s1
	move.l	(a4),d0
	bsr	ecrire32
.s1:	addq.l	#4,a4
	bsr	dsp_lire		; bits 24-31, puis 0-23
	move.l	d0,d2
	lsl.l	#8,d2
	lsl.l	#8,d2
	lsl.l	#8,d2
	bsr	dsp_lire
	or.l	d2,d0
	move.l	d0,(a3)+
.s2:	subq.l	#1,d7
	bpl.s	.s
	bsr	tic
	sub.l	(a2),d0
	move.l	d0,(a2)
	addq.l	#8,a2
	addq.w	#1,d6
	bra.s	.lot
	; 68030 : les memes cas (vol.i)
.m68:	lea	cas,a4
	lea	tics+4,a2
	moveq	#1,d6
.lot2:	move.l	(a4)+,d7
	beq	.ecr
	bsr	tic
	move.l	d0,(a2)
	bra.s	.u2
.u:	movem.l	d6-d7/a2-a4,-(sp)
	cmp.w	#1,d6
	bne.s	.u0
	movem.l	(a4),d0-d1
	bsr	vol_fmul
	bra.s	.u1
.u0:	cmp.w	#2,d6
	bne.s	.u00
	movem.l	(a4),d0-d1
	bsr	vol_fdiv
	bra.s	.u1
.u00:	move.l	a4,a0
	bsr	vol_longueur
.u1:	movem.l	(sp)+,d6-d7/a2-a4
	move.l	d0,(a3)+
	lea	12(a4),a4
.u2:	subq.l	#1,d7
	bpl.s	.u
	bsr	tic
	sub.l	(a2),d0
	move.l	d0,(a2)
	addq.l	#8,a2
	addq.w	#1,d6
	bra.s	.lot2
	; bancs : calcul seul sur le DSP (commande 6 : 1 000 fois le premier cas du lot, 20 fois), puis
	; echo (20 000 allers-retours d'un mot)
.ecr:	move.l	a3,-(sp)
	lea	bancs,a3
	lea	cas,a4
	moveq	#1,d6
.b0:	move.l	(a4)+,d7
	beq	.b9
	bsr	tic
	move.l	d0,-(sp)
	moveq	#20-1,d5
.b1:	moveq	#6,d0
	bsr	dsp_ecrire
	move.l	#1000,d0
	bsr	dsp_ecrire
	move.l	d6,d0
	bsr	dsp_ecrire
	move.l	(a4),d0
	bsr	ecrire32
	move.l	4(a4),d0
	bsr	ecrire32
	cmp.w	#3,d6
	bne.s	.b2
	move.l	8(a4),d0
	bsr	ecrire32
.b2:	bsr	dsp_lire
	bsr	dsp_lire
	dbra	d5,.b1
	bsr	tic
	sub.l	(sp)+,d0
	move.l	d0,(a3)+
	mulu.l	#12,d7
	add.l	d7,a4
	addq.w	#1,d6
	bra	.b0
.b9:	bsr	tic
	move.l	d0,-(sp)
	move.w	#20000-1,d5
.b3:	moveq	#5,d0
	bsr	dsp_ecrire
	moveq	#0,d0
	bsr	dsp_ecrire
	bsr	dsp_lire
	dbra	d5,.b3
	bsr	tic
	sub.l	(sp)+,d0
	move.l	d0,(a3)+
	move.l	(sp)+,a3
	move.l	tics,(a3)+
	move.l	tics+4,(a3)+
	move.l	tics+8,(a3)+
	move.l	tics+12,(a3)+
	move.l	tics+16,(a3)+
	move.l	tics+20,(a3)+
	move.l	bancs,(a3)+
	move.l	bancs+4,(a3)+
	move.l	bancs+8,(a3)+
	move.l	bancs+12,(a3)+
	clr.w	-(sp)			; Fcreate("DSPT.BIN")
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

; d0 = tics de 200 Hz
tic:	move.l	$4ba.w,d0
	rts

; valeur de 32 bits d0 : bits 24-31 (signe etendu), puis 0-23
ecrire32:
	move.l	d0,-(sp)
	asr.l	#8,d0
	asr.l	#8,d0
	asr.l	#8,d0
	bsr.s	dsp_ecrire
	move.l	(sp)+,d0
	and.l	#$ffffff,d0
dsp_ecrire:
	btst	#1,HOTE_ISR.w
	beq.s	dsp_ecrire
	move.l	d0,HOTE_DATA.w
	rts
dsp_lire:
	btst	#0,HOTE_ISR.w
	beq.s	dsp_lire
	move.l	HOTE_DATA.w,d0
	and.l	#$ffffff,d0
	rts

	include	"vol.i"
	include	"chargeur_dsp.i"
	include	"geom_dsp.i"

	section	data
nom:	dc.b	"DSPT.BIN",0
	even
chargeur:	incbin	"chargeur.boot"
	even
geom:	incbin	"geom.dsp"
	even
tables:	incbin	"geom_tab.bin"
	even
etat:	incbin	"volt.bin"		; (etat du vol et tables : vol_longueur)
cas:	incbin	"dspt.bin"	; (nom d'etiquette : avertissement de vasm sans effet)

	section	bss
tics:		ds.l	6
bancs:		ds.l	4
sortie:		ds.l	3*40000+8
