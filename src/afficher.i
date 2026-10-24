; afficher.i - ecran du jeu en index (aff_ecran : 320 x 200, un octet par pixel, comme le VGA du
; PC) montre par le Falcon, dans les lignes ecrites depuis la conversion precedente (aff_lignes,
; marquees par pilotes.i), seulement ce qui a change (copie d'ombre aff_ombre).
; - ECRAN8 (defaut de VOL) : ecran 8 bits en plans entrelaces ; blocs de 32 pixels changes
;   convertis par c2p8.i (kit : tools-py/c2p_gen.py) au meme decalage ; palette du DAC ecrite
;   dans les registres du Videl a chaque changement (et redite apres chaque VBL par le programme :
;   aff_palette_ecrire), sans reconversion. Le Videl lit deux fois moins qu'en true color.
; - sinon (ECRAN16) : true color, mots longs (4 pixels) changes convertis en RGB565 ; palette
;   changee : tout l'ecran.
; A inclure apres depart.i.

	section	text

	ifd	ECRAN8
; a0 = ecran (plans entrelaces, 320 octets par ligne : un bloc de 32 pixels en index et ses deux
; groupes de 16 pixels ont le meme decalage)
aff_convertir:
	movem.l	d2-d7/a2-a6,-(sp)
	move.l	a0,-(sp)		; (ecran)
	tst.w	aff_dac_change
	beq	.p
	clr.w	aff_dac_change
	bsr	aff_palette_tos
.p:	move.l	(sp)+,a2		; ecran
	sf	c8_tout
	tst.b	c8_fait			; premiere fois : tout l'ecran
	bne	.d
	st	c8_fait
	st	c8_tout
.d:	move.l	aff_ecran,a3
	lea	aff_ombre,a4
	lea	aff_lignes,a5
	move.w	#200-1,c8_y
.y:	tst.b	(a5)+
	bne	.ly
	tst.b	c8_tout
	bne	.ly
	lea	320(a2),a2		; ligne non ecrite
	lea	320(a3),a3
	lea	320(a4),a4
	subq.w	#1,c8_y
	bpl	.y
	bra	.fin
.ly:	clr.b	-1(a5)
	move.w	#320/32-1,c8_x
.x:	tst.b	c8_tout
	bne	.cv
	move.l	a3,a0			; bloc de 32 pixels change ?
	move.l	a4,a1
	moveq	#8-1,d0
.c:	cmpm.l	(a0)+,(a1)+
	dbne	d0,.c
	beq	.n
.cv:	movem.l	(a3),d0-d7		; ombre mise a jour
	movem.l	d0-d7,(a4)
	move.l	a3,a0
	move.l	a2,a1
	include	"c2p8.i"		; (32 pixels de a0 -> 0-31(a1) ; d0-d7/a6)
.n:	lea	32(a2),a2
	lea	32(a3),a3
	lea	32(a4),a4
	subq.w	#1,c8_x
	bpl	.x
	subq.w	#1,c8_y
	bpl	.y
.fin:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; aff_dac (256 x 3 octets de 6 bits) -> aff_pal_v (format du Videl : RRRRRRxx GGGGGGxx 00000000
; BBBBBBxx), puis ecrite dans les registres (comme Beast : jamais VsetRGB, le retour au bureau
; plantait sur le vrai Falcon avec). Modifie d0-d3/a0-a1.
aff_palette_tos:
	lea	aff_dac,a0
	lea	aff_pal_v,a1
	move.w	#256-1,d2
.l:	moveq	#0,d0
	move.b	(a0)+,d0		; rouge
	lsl.w	#8,d0
	move.b	(a0)+,d0		; vert
	swap	d0
	moveq	#0,d1
	move.b	(a0)+,d1		; bleu
	or.w	d1,d0
	lsl.l	#2,d0
	move.l	d0,(a1)+
	dbra	d2,.l
; aff_pal_v -> registres de couleur (adr_palette). Garde les registres.
aff_palette_ecrire:
	movem.l	d0/a0-a1,-(sp)
	lea	aff_pal_v,a0
	move.l	adr_palette,a1
	move.w	#256-1,d0
.e:	move.l	(a0)+,(a1)+
	dbra	d0,.e
	movem.l	(sp)+,d0/a0-a1
	rts

	section	bss
aff_pal_v:	ds.l	256		; palette du jeu au format du Videl
aff_ombre:	ds.b	64000		; index deja convertis
c8_y:		ds.w	1
c8_x:		ds.w	1
c8_tout:	ds.b	1
c8_fait:	ds.b	1
	even
	section	text

	else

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

	ifd	VERIF_TC
; (verification) ecran true color a0 recalcule depuis l'ecran en index : pixels differents
; ajoutes a verif_tc (une ombre a jour n'est pas exigee : seule l'image compte)
aff_verifier:
	movem.l	d0-d3/a0-a3,-(sp)
	tst.w	aff_dac_change		; (palette changee, pas encore convertie : rien)
	bne.s	.f
	move.l	aff_ecran,a1
	lea	aff_pal565,a2
	move.l	#64000-1,d2
	moveq	#0,d1
.p:	move.b	(a1)+,d1
	move.w	(a2,d1.w*2),d3
	cmp.w	(a0)+,d3
	beq.s	.n
	addq.l	#1,verif_tc
.n:	subq.l	#1,d2
	bpl.s	.p
.f:	movem.l	(sp)+,d0-d3/a0-a3
	rts
	section	bss
verif_tc:	ds.l	1
	section	text
	endc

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
	endc
