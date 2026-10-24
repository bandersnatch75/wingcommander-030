; afficher.i - ecran du jeu en index (aff_ecran : 320 x 200, un octet par pixel, comme le VGA du
; PC) montre en true color : dans les lignes ecrites depuis la conversion precedente (aff_lignes,
; marquees par pilotes.i), seuls les mots longs (4 pixels) changes sont convertis (copie d'ombre
; aff_ombre) ; palette du DAC (aff_dac, 6 bits) en RGB565 a chaque changement (aff_dac_change),
; puis tout l'ecran. Un seul ecran true color (comme le VGA
; du PC : le jeu y dessine directement).
; A inclure apres depart.i.

	section	text

; a0 = ecran true color (320 x 200 x 2)
aff_convertir:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	a0,a2
	lea	aff_pal565,a3
	tst.w	aff_dac_change
	beq.s	.d
	clr.w	aff_dac_change
	bsr	aff_palette565
	bra	.tout
.d:	move.l	aff_ecran,a0
	lea	aff_ombre,a1
	lea	aff_lignes,a4
	move.w	#200-1,d5
.y:	tst.b	(a4)+
	bne.s	.ly
	lea	320(a0),a0		; ligne non ecrite
	lea	320(a1),a1
	lea	640(a2),a2
	dbra	d5,.y
	bra.s	.fin
.ly:	clr.b	-1(a4)
	move.l	a4,-(sp)
	moveq	#320/16-1,d7		; 4 mots longs par tour
.l:	cmpm.l	(a0)+,(a1)+
	bne.s	.c0
.r0:	cmpm.l	(a0)+,(a1)+
	bne.s	.c1
.r1:	cmpm.l	(a0)+,(a1)+
	bne.s	.c2
.r2:	cmpm.l	(a0)+,(a1)+
	bne.s	.c3
.r3:	lea	32(a2),a2
	dbra	d7,.l
	move.l	(sp)+,a4
	dbra	d5,.y
.fin:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.c0:	moveq	#0,d6
	bsr.s	.conv
	bra.s	.r0
.c1:	moveq	#8,d6
	bsr.s	.conv
	bra.s	.r1
.c2:	moveq	#16,d6
	bsr.s	.conv
	bra.s	.r2
.c3:	moveq	#24,d6
	bsr.s	.conv
	bra.s	.r3
; mot long -4(a0) (4 pixels) -> 4 mots en d6(a2) ; ombre -4(a1) mise a jour
.conv:	move.l	-4(a0),d0
	move.l	d0,-4(a1)
	lea	(a2,d6.w),a4
	moveq	#0,d1
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a4)
	rts
.tout:	lea	aff_lignes,a0		; tout l'ecran (palette changee)
	moveq	#200/4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	move.l	aff_ecran,a0
	lea	aff_ombre,a1
	move.w	#64000/4-1,d7
	moveq	#0,d1
.t:	move.l	(a0)+,d0
	move.l	d0,(a1)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	rol.l	#8,d0
	move.b	d0,d1
	move.w	(a3,d1.w*2),(a2)+
	dbra	d7,.t
	movem.l	(sp)+,d2-d7/a2-a4
	rts

; aff_dac (256 x 3 octets de 6 bits) -> aff_pal565
aff_palette565:
	lea	aff_dac,a0
	lea	aff_pal565,a1
	move.w	#256-1,d2
.c:	moveq	#0,d0
	move.b	(a0)+,d0		; rouge 6 -> 5 bits
	lsr.w	#1,d0
	lsl.w	#6,d0
	or.b	(a0)+,d0		; vert 6 bits
	lsl.w	#5,d0
	moveq	#0,d1
	move.b	(a0)+,d1		; bleu 6 -> 5 bits
	lsr.w	#1,d1
	or.w	d1,d0
	move.w	d0,(a1)+
	dbra	d2,.c
	rts

	section	bss
aff_pal565:	ds.w	256
aff_ombre:	ds.b	64000		; index deja convertis
	even
	section	text
