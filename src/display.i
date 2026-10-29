; display.i - ecran du jeu en index (aff_ecran : 320 x 200, un octet par pixel, comme le VGA du
; PC) montre par le Falcon, dans les etendues ecrites depuis la conversion precedente (ec_x0 / ec_x1,
; marquees par pilots.i), seulement ce qui a change (copie d'ombre aff_ombre).
; - ECRAN8 (defaut de VOL) : ecran 8 bits en plans entrelaces ; blocs de 32 pixels changes
;   convertis par c2p8.i (kit : tools-py/c2p_gen.py) au meme decalage ; palette du DAC ecrite
;   dans les registres du Videl a chaque changement (et redite apres chaque VBL par le programme :
;   aff_palette_ecrire), sans reconversion. Le Videl lit deux fois moins qu'en true color.
; - sinon (ECRAN16) : true color, mots longs (4 pixels) changes convertis en RGB565 ; palette
;   changee : tout l'ecran.
; A inclure apres departure.i.

	section	text

	ifd	ECRAN8
; a0 = ecran (plans entrelaces, 320 octets par ligne : un bloc de 32 pixels en index et ses deux
; groupes de 16 pixels ont le meme decalage)
disp_convert:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	txm_clear		; (marque de texte en attente)
	move.l	a0,-(sp)		; (ecran)
	tst.w	disp_dac_change
	beq	.p
	clr.w	disp_dac_change
	bsr	disp_palette_tos
.p:	move.l	(sp)+,a2		; ecran
	sf	c8_all
	tst.b	c8_done			; premiere fois : tout l'ecran
	bne	.d
	st	c8_done
	st	c8_all
.d:	move.l	disp_screen,a3		; lignes : seulement l'etendue ecrite (ec_x0 / ec_x1, par blocs
	lea	disp_shadow,a4		; de 32 pixels)
	lea	ec_x0,a5
	move.w	#200-1,c8_y
.y:	move.w	(a5),d0
	move.w	400(a5),d1
	move.w	#$7FFF,(a5)
	move.w	#-$8000,400(a5)
	addq.l	#2,a5
	tst.b	c8_all
	beq.s	.y1
	moveq	#0,d0
	move.w	#319,d1
.y1:	cmp.w	d0,d1
	blt	.ny			; (rien d'ecrit)
	tst.w	d0
	bpl.s	.k0
	moveq	#0,d0
.k0:	cmp.w	#319,d1
	ble.s	.k1
	move.w	#319,d1
.k1:	lsr.w	#5,d0
	lsr.w	#5,d1
	sub.w	d0,d1
	bmi	.ny
	move.w	d1,c8_x
	movem.l	a2-a4,c8_line		; (debut de la ligne)
	lsl.w	#5,d0
	add.w	d0,a2
	add.w	d0,a3
	add.w	d0,a4
.x:	tst.b	c8_all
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
	movem.l	c8_line,a2-a4
.ny:	lea	320(a2),a2
	lea	320(a3),a3
	lea	320(a4),a4
	subq.w	#1,c8_y
	bpl	.y
.over:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; aff_dac (256 x 3 octets de 6 bits) -> aff_pal_v (format du Videl : RRRRRRxx GGGGGGxx 00000000
; BBBBBBxx), puis ecrite dans les registres (comme Beast : jamais VsetRGB, le retour au bureau
; plantait sur le vrai Falcon avec). Modifie d0-d3/a0-a1.
disp_palette_tos:
	lea	disp_dac,a0
	lea	disp_pal_v,a1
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
disp_palette_write:
	movem.l	d0/a0-a1,-(sp)
	lea	disp_pal_v,a0
	move.l	palette_addr,a1
	move.w	#256-1,d0
.e:	move.l	(a0)+,(a1)+
	dbra	d0,.e
	movem.l	(sp)+,d0/a0-a1
	rts

	section	bss
disp_pal_v:	ds.l	256		; palette du jeu au format du Videl
disp_shadow:	ds.b	64000		; index deja convertis
c8_y:		ds.w	1
c8_line:		ds.l	3		; (debut de la ligne : ecran, index, ombre)
c8_x:		ds.w	1
c8_all:	ds.b	1
c8_done:	ds.b	1
	even
	section	text

	else

; a0 = ecran true color (320 x 200 x 2)
disp_convert:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	txm_clear		; (marque de texte en attente)
	move.l	a0,a2
	lea	disp_pal565,a3
	tst.w	disp_dac_change
	beq.s	.d
	clr.w	disp_dac_change
	bsr	disp_palette565
	bra	.whole
.d:	move.l	disp_screen,a0		; lignes : seulement l'etendue ecrite (ec_x0 / ec_x1, par 4 pixels)
	lea	disp_shadow,a1
	moveq	#0,d4			; (2 y)
	move.w	#200-1,d5
.y:	lea	ec_x0,a4
	move.w	(a4,d4.l),d2
	move.w	400(a4,d4.l),d3
	cmp.w	d2,d3
	blt.s	.n			; (rien d'ecrit)
	move.w	#$7FFF,(a4,d4.l)
	move.w	#-$8000,400(a4,d4.l)
	tst.w	d2
	bpl.s	.k0
	moveq	#0,d2
.k0:	cmp.w	#319,d3
	ble.s	.k1
	move.w	#319,d3
.k1:	lsr.w	#2,d2
	lsr.w	#2,d3
	sub.w	d2,d3			; (mots longs - 1)
	bmi.s	.n
	moveq	#0,d0
	move.w	d2,d0
	lsl.l	#2,d0
	lea	(a0,d0.l),a5
	lea	(a1,d0.l),a6
	add.l	d0,d0
	lea	(a2,d0.l),a4
.l:	cmpm.l	(a5)+,(a6)+
	bne.s	.cv
	addq.l	#8,a4
	dbra	d3,.l
	bra.s	.n
.cv:	move.l	-4(a5),d0		; 4 pixels changes : ombre et true color
	move.l	d0,-4(a6)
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
	move.w	(a3,d1.w*2),(a4)+
	dbra	d3,.l
.n:	lea	320(a0),a0
	lea	320(a1),a1
	lea	640(a2),a2
	addq.l	#2,d4
	dbra	d5,.y
.over:	movem.l	(sp)+,d2-d7/a2-a6
	rts
.whole:	bsr	ec_erase		; tout l'ecran (palette changee)
	move.l	disp_screen,a0
	lea	disp_shadow,a1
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
	movem.l	(sp)+,d2-d7/a2-a6
	rts

	ifd	VERIF_TC
; (verification) ecran true color a0 recalcule depuis l'ecran en index : pixels differents
; ajoutes a verif_tc (une ombre a jour n'est pas exigee : seule l'image compte)
disp_check:
	movem.l	d0-d3/a0-a3,-(sp)
	tst.w	disp_dac_change		; (palette changee, pas encore convertie : rien)
	bne.s	.f
	move.l	disp_screen,a1
	lea	disp_pal565,a2
	move.l	#64000-1,d2
	moveq	#0,d1
.p:	move.b	(a1)+,d1
	move.w	(a2,d1.w*2),d3
	cmp.w	(a0)+,d3
	beq.s	.n
	addq.l	#1,check_tc
.n:	subq.l	#1,d2
	bpl.s	.p
.f:	movem.l	(sp)+,d0-d3/a0-a3
	rts
	section	bss
check_tc:	ds.l	1
	section	text
	endc

; aff_dac (256 x 3 octets de 6 bits) -> aff_pal565
disp_palette565:
	lea	disp_dac,a0
	lea	disp_pal565,a1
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
disp_pal565:	ds.w	256
disp_shadow:	ds.b	64000		; index deja convertis
	even
	section	text
	endc
