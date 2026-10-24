; texte.i - textes de Wing Commander en 68030 (polices, printf du jeu, paragraphes), au pixel pres
; comme le modele tools-py/wc/texte.py. A inclure apres pilotes.i.
;
; Contexte du texte courant : [0x80CC] = adresse dans le DGROUP de : +0 descripteur, +2 x, +4 y,
; +6 police (pointeur lointain), +$A / +$B couleurs 1 et 2, +$C tampon d'une chaine, +$E sa fin,
; +$10 alignement. Police (octets du PC) : +0 hauteur (mot petit-boutiste), +2 / +3 couleurs du
; dessin, +4 + c largeur du caractere c, +$104 + c / +$204 + c octets bas / haut de la position de
; son dessin. Table de recoloriage des caracteres de TM.DRV : aff_recol (256 octets, images.bin).
;
; printf (txt_printf) : a0 = format (octets, 0 a la fin), arguments dans txt_args (mots longs : un
; mot par argument du PC ; %s : decalage dans le DGROUP, ou adresse 68030 avec le bit 31) ; sortie :
; txt_sortie = 0 l'ecran (caracteres), 1 le tampon du contexte (0x109b2).

TX_CTX		equ	$80CC
TX_LARG		equ	$80DE		; mot ajoute a x pour le test du bord droit (0xd91e)

	section	text

; contexte -> a1 (adresse), police -> a2 (adresse). Modifie d0-d1/a0.
tx_ctx:
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.l	6(a1),d0
	cmp.l	tx_pol_cle,d0		; (meme police que la fois precedente : adresse gardee)
	bne.s	.c
	move.l	tx_pol_adr,a2
	rts
.c:	move.l	d0,tx_pol_cle
	bsr	loin_adr
	move.l	a0,a2
	move.l	a0,tx_pol_adr
	rts

; hauteur de la police a2 -> d0.w
tx_haut:
	moveq	#0,d0
	move.b	1(a2),d0
	lsl.w	#8,d0
	move.b	(a2),d0
	rts

; descripteur du contexte a1 -> a0 (garde d0)
tx_desc:
	move.l	d0,-(sp)
	moveq	#0,d0
	move.w	(a1),d0
	lea	(a5,d0.l),a0
	move.l	(sp)+,d0
	rts

; 0xd948 : x = x0 du descripteur
tx_retour:
	move.l	a1,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	bsr	tx_desc
	move.w	4(a0),2(a1)
	move.l	(sp)+,a1
	rts

; 0xd955 : x = x0 ; y += hauteur (bas de la zone atteint : defilement, non modelise)
tx_ligne:
	movem.l	d2/a1-a2,-(sp)
	bsr	tx_retour
	bsr	tx_ctx
	bsr	tx_haut
	add.w	4(a1),d0
	bsr	tx_desc
	cmp.w	$a(a0),d0
	bge.s	.nm
	move.w	d0,4(a1)
	movem.l	(sp)+,d2/a1-a2
	rts
.nm:	movem.l	(sp)+,d2/a1-a2
	NONMOD	63

; 0xd8f2 : caractere d0.b (13 : retour, 10 : ligne suivante). Garde d2-d7/a2-a6.
tx_car:
	and.w	#$ff,d0
	cmp.w	#13,d0
	beq	tx_retour
	cmp.w	#10,d0
	beq	tx_ligne
	movem.l	d2-d7/a2-a4,-(sp)
	move.w	d0,d7			; caractere
.r:	bsr	tx_ctx
	moveq	#0,d0			; (tx_desc)
	move.w	(a1),d0
	lea	(a5,d0.l),a0
	move.w	2(a1),d0
	add.w	TX_LARG(a5),d0
	subq.w	#1,d0
	cmp.w	8(a0),d0
	ble.s	.ok
	bsr	tx_ligne
	bra.s	.r
.ok:	bsr	tx_haut
	move.w	d0,d6			; hauteur
	move.w	4(a1),d5		; y
	add.w	d5,d0
	cmp.w	$a(a0),d0
	bgt	.f
	; glyphe (TM entree 0, 0x4925)
	move.w	(a1),p_desc
	clr.w	p_dclip
	movem.l	a1-a2,-(sp)
	bsr	surface
	movem.l	(sp)+,a1-a2
	moveq	#0,d4
	move.b	4(a2,d7.w),d4		; largeur
	moveq	#0,d0
	move.b	$204(a2,d7.w),d0
	lsl.w	#8,d0
	move.b	$104(a2,d7.w),d0
	lea	(a2,d0.l),a3		; dessin du caractere
	lea	tx_table,a4		; table de recoloriage du moment (refaite si la police ou les
	move.w	$a(a1),d0		; couleurs du contexte changent)
	cmp.l	tx_cle_p,a2
	bne.s	.tn
	cmp.w	tx_cle_c,d0
	beq.s	.tk
.tn:	move.l	a2,tx_cle_p
	move.w	d0,tx_cle_c
	lea	aff_recol,a0
	moveq	#64-1,d0
.t:	move.l	(a0)+,(a4)+
	dbra	d0,.t
	lea	tx_table,a4
	moveq	#0,d0
	move.b	2(a2),d0
	move.b	$a(a1),(a4,d0.w)
	moveq	#0,d1
	move.b	3(a2),d1
	move.b	$b(a1),(a4,d1.w)
.tk:	moveq	#0,d0
	move.b	2(a2),d0
	moveq	#0,d1
	move.b	3(a2),d1
	move.b	$a(a1),d2
	cmp.b	d0,d2
	bne.s	.rec
	move.b	$b(a1),d2
	cmp.b	d1,d2
	bne.s	.rec
	moveq	#1,d3			; copie directe
	bra.s	.lig
.rec:	moveq	#0,d3
.lig:	subq.w	#1,d6
	bmi.s	.x
	movem.l	d2-d3,-(sp)		; zone du caractere marquee : lignes y a y + h - 1, colonnes
	move.w	d5,d0			; x a x + largeur - 1 (afficher.i, recopie de la vue)
	move.w	d5,d1
	add.w	d6,d1
	move.w	2(a1),d2
	move.w	d2,d3
	add.w	d4,d3
	subq.w	#1,d3
	bsr	marquer_zone
	movem.l	(sp)+,d2-d3
	move.l	a6,-(sp)
	move.l	s_table,a6
	move.w	2(a1),d7		; x
.row:	moveq	#0,d0			; (comme pixel_adr : decalage 16 bits)
	move.w	(a6,d5.w*2),d0
	add.w	d7,d0
	move.l	s_base,a0
	add.l	d0,a0
	move.w	d4,d0
	subq.w	#1,d0
	bmi.s	.nx
	tst.w	d3
	beq.s	.pr
.pc:	move.b	(a3)+,(a0)+
	dbra	d0,.pc
	bra.s	.nx
.pr:	moveq	#0,d1
.pr2:	move.b	(a3)+,d1
	move.b	(a4,d1.w),d2
	cmp.b	#$ff,d2
	beq.s	.tr
	move.b	d2,(a0)
.tr:	addq.l	#1,a0
	dbra	d0,.pr2
.nx:	addq.w	#1,d5
	dbra	d6,.row
	move.l	(sp)+,a6
.x:	move.w	2(a1),d0		; x += largeur, borne a x1
	add.w	d4,d0
	bsr	tx_desc
	cmp.w	8(a0),d0
	ble.s	.b
	move.w	8(a0),d0
.b:	move.w	d0,2(a1)
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts

; caractere d0.b ajoute au tampon du contexte (0xd8bc). Garde les registres sauf d0.
tx_tampon:
	movem.l	d1/a0-a1,-(sp)
	moveq	#0,d1
	move.w	TX_CTX(a5),d1
	lea	(a5,d1.l),a1
	moveq	#0,d1
	move.w	$e(a1),d1
	addq.w	#1,$e(a1)
	lea	(a5,d1.l),a0
	move.b	d0,(a0)+
	clr.b	(a0)
	movem.l	(sp)+,d1/a0-a1
	rts

; sortie d'un caractere d0.b selon txt_sortie
tx_sortie:
	tst.w	txt_sortie
	bne	tx_tampon
	bra	tx_car

; chaine d'octets a0 (0 a la fin) vers la sortie
tx_chaine:
	move.l	a0,-(sp)
.c:	move.l	(sp),a0
	move.b	(a0),d0
	beq.s	.f
	addq.l	#1,(sp)
	bsr	tx_sortie
	bra.s	.c
.f:	addq.l	#4,sp
	rts

; argument suivant -> d0.l (txt_parg)
tx_arg:
	move.l	txt_parg,a0
	move.l	(a0)+,d0
	move.l	a0,txt_parg
	rts

; d0.l = valeur, d1.w = 1 : signee -> chaine decimale dans txt_nombre, a0 = son debut
tx_dec:
	lea	txt_nombre+16,a0
	clr.b	-(a0)
	moveq	#0,d2
	tst.w	d1
	beq.s	.u
	tst.l	d0
	bpl.s	.u
	neg.l	d0
	moveq	#1,d2
.u:	divul.l	#10,d1:d0
	add.b	#'0',d1
	move.b	d1,-(a0)
	tst.l	d0
	bne.s	.u
	tst.w	d2
	beq.s	.f
	move.b	#'-',-(a0)
.f:	rts

; d0.w -> chaine hexadecimale (majuscules) dans txt_nombre, a0
tx_hex:
	lea	txt_nombre+16,a0
	clr.b	-(a0)
	and.l	#$ffff,d0
.h:	move.w	d0,d1
	and.w	#15,d1
	move.b	.chiffres(pc,d1.w),-(a0)
	lsr.w	#4,d0
	bne.s	.h
	rts
.chiffres:	dc.b	"0123456789ABCDEF"

; 0x1074e : format a0, arguments txt_args. Garde d2-d7/a2-a6.
txt_printf:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	#txt_args,txt_parg
	move.l	a0,a3
.c:	move.b	(a3)+,d0
	beq	.f
	cmp.b	#'%',d0
	beq.s	.pc
	bsr	tx_sortie
	bra.s	.c
.pc:	move.b	(a3)+,d3		; code
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a4		; contexte
	cmp.b	#'X',d3
	bne.s	.y
	bsr	tx_arg
	move.w	d0,2(a4)
	bra.s	.c
.y:	cmp.b	#'Y',d3
	bne.s	.cc
	bsr	tx_arg
	move.w	d0,4(a4)
	bra.s	.c
.cc:	cmp.b	#'c',d3
	bne.s	.d
	bsr	tx_arg
	bsr	tx_sortie
	bra.s	.c
.d:	cmp.b	#'d',d3
	bne.s	.u
	bsr	tx_arg
	ext.l	d0
	moveq	#1,d1
	bra.s	.nb
.u:	cmp.b	#'u',d3
	bne.s	.x
	bsr	tx_arg
	and.l	#$ffff,d0
	moveq	#0,d1
.nb:	bsr	tx_dec
.ch:	bsr	tx_chaine
	bra.s	.c
.x:	cmp.b	#'x',d3
	bne.s	.s
	bsr	tx_arg
	bsr	tx_hex
	bra.s	.ch
.s:	cmp.b	#'s',d3
	bne.s	.b
	bsr	tx_arg
	bclr	#31,d0
	bne.s	.sa
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bra.s	.ch
.sa:	move.l	d0,a0
	bra.s	.ch
.b:	cmp.b	#'B',d3
	bne.s	.ff
	bsr	tx_arg
	move.b	d0,$b(a4)
	bra	.c
.ff:	cmp.b	#'F',d3
	bne.s	.j
	bsr	tx_arg
	move.b	d0,$a(a4)
	bra	.c
.j:	cmp.b	#'J',d3
	bne.s	.dd
	bsr	tx_arg
	move.b	d0,$10(a4)
	bra	.c
.dd:	cmp.b	#'D',d3
	bne.s	.uu
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	moveq	#1,d1
	bra	.nb
.uu:	cmp.b	#'U',d3
	bne.s	.ss
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	moveq	#0,d1
	bra	.nb
.ss:	cmp.b	#'S',d3
	bne.s	.p
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	bsr	loin_adr
	bra	.ch
.p:	cmp.b	#'P',d3
	bne.s	.autre
	move.w	#SEG_DS,d0
	swap	d0
	move.w	$c(a4),d0
	bsr	txt_paragraphe
	bra	.c
.autre:	move.b	d3,d0
	bsr	tx_sortie
	bra	.c
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts

; 0x109b2 : comme txt_printf, vers le tampon du contexte (+$C, fin en +$E)
txt_tampon:
	movem.l	d0/a1,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.w	$c(a1),$e(a1)
	movem.l	(sp)+,d0/a1
	move.w	#1,txt_sortie
	bsr	txt_printf
	clr.w	txt_sortie
	rts

; largeur du caractere d0.b de la police du contexte -> d0.w
tx_larg_car:
	movem.l	d1/a0-a2,-(sp)
	move.w	d0,-(sp)
	bsr	tx_ctx
	move.w	(sp)+,d0
	and.w	#$ff,d0
	move.b	4(a2,d0.w),d0
	and.w	#$ff,d0
	movem.l	(sp)+,d1/a0-a2
	rts

; 0xd596 / 0xd5a9 : paragraphe, chaine d0.l (pointeur lointain) ; alignement [ctx + $10] : 0
; gauche, 1 droite, 2 centre, autre : non modelise. Variables de l'original (DGROUP) : 80E2
; (chaine), 80E6 (position), 80E8 / 80EA (ligne), 80EC / 80EE (x0, x1), 80F0 (alignement), 80F3
; (place), 80F5 (largeur).
txt_paragraphe:
	movem.l	d2-d7/a2-a4,-(sp)
	move.w	d0,$80E2(a5)		; (deux mots du PC : decalage, segment)
	swap	d0
	move.w	d0,$80E4(a5)
	swap	d0
	bsr	loin_adr
	move.l	a0,a3			; chaine (octets)
	clr.w	$80E6(a5)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a4		; contexte
	move.b	$10(a4),$80F0(a5)
	moveq	#0,d0
	move.w	(a4),d0
	lea	(a5,d0.l),a0
	move.w	8(a0),$80EE(a5)
	move.w	4(a0),$80EC(a5)
.ligne:	moveq	#0,d6
	move.w	$80E6(a5),d6		; si
	move.w	d6,$80E8(a5)
	tst.b	(a3,d6.l)
	beq.s	.e
.m:	move.b	(a3,d6.l),d0
	addq.w	#1,d6
	tst.b	d0
	beq.s	.e
	cmp.b	#10,d0
	beq.s	.e
	cmp.b	#' ',d0
	bne.s	.m
	subq.w	#1,d6
.e:	move.w	d6,$80EA(a5)
	move.w	2(a4),d5		; cx = x
	moveq	#0,d6
	move.w	$80E6(a5),d6
.w:	move.b	(a3,d6.l),d0
	beq.s	.fin
	cmp.b	#10,d0
	beq.s	.fin
	cmp.b	#' ',d0
	bne.s	.w2
	move.w	d6,$80EA(a5)
.w2:	addq.w	#1,d6
	bsr	tx_larg_car
	add.w	d0,d5
	cmp.w	$80EE(a5),d5
	blo.s	.w
	bra.s	.pl
.fin:	addq.w	#1,d6
	move.w	d6,$80EA(a5)
.pl:	move.w	$80EE(a5),d0		; place = x1 - x + 1
	sub.w	2(a4),d0
	addq.w	#1,d0
	move.w	d0,$80F3(a5)
	moveq	#0,d5			; largeur de la ligne
	moveq	#0,d6
	move.w	$80E8(a5),d6
.lg:	cmp.w	$80EA(a5),d6
	bhs.s	.lg2
	move.b	(a3,d6.l),d0
	bsr	tx_larg_car
	add.w	d0,d5
	addq.w	#1,d6
	bra.s	.lg
.lg2:	move.w	d5,$80F5(a5)
	moveq	#0,d6
	move.w	$80E8(a5),d6		; debut
	move.b	$80F0(a5),d0
	cmp.b	#1,d0
	bne.s	.c2
	tst.b	(a3,d6.l)		; droite
	beq.s	.d0
	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhi.s	.d0
	move.w	$80EE(a5),d1
	sub.w	$80F5(a5),d1
	addq.w	#1,d1
	move.w	d1,2(a4)
	bra.s	.tr
.d0:	move.w	$80EC(a5),2(a4)
	bra.s	.tr
.c2:	cmp.b	#2,d0
	bne.s	.c0
	tst.b	(a3,d6.l)		; centre
	beq.s	.tr
	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhi.s	.tr
	move.w	$80F3(a5),d1
	sub.w	$80F5(a5),d1
	addq.w	#1,d1
	lsr.w	#1,d1
	add.w	d1,2(a4)
	bra.s	.tr
.c0:	tst.b	d0
	bne.s	.nm
.tr:	cmp.w	$80EA(a5),d6		; caracteres de la ligne
	bhs.s	.tf
	move.b	(a3,d6.l),d0
	beq.s	.tf
	bsr	tx_car
	addq.w	#1,d6
	bra.s	.tr
.tf:	moveq	#0,d6
	move.w	$80EA(a5),d6
	move.w	d6,$80E6(a5)
	move.b	-1(a3,d6.l),d0
	beq.s	.f
	cmp.b	#10,d0
	beq	.ligne
	bsr	tx_ligne
.sp:	moveq	#0,d6
	move.w	$80E6(a5),d6
	cmp.b	#' ',(a3,d6.l)
	bne	.ligne
	addq.w	#1,$80E6(a5)
	bra.s	.sp
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.nm:	movem.l	(sp)+,d2-d7/a2-a4
	NONMOD	64

; 0x7597 : paragraphe d'une chaine du DGROUP d0.w au contexte d1.w en (d2.w, d3.w), alignement
; d4.b ; +$C et +$10 du contexte rendus ensuite.
txt_7597:
	movem.l	d2-d7/a2-a4,-(sp)
	moveq	#0,d5
	move.w	d1,d5
	move.w	d5,TX_CTX(a5)		; (0xd820)
	lea	(a5,d5.l),a4
	move.w	d2,2(a4)		; (0xd83e)
	move.w	d3,4(a4)
	move.w	$c(a4),-(sp)
	move.b	$10(a4),-(sp)
	move.w	d0,$c(a4)
	move.b	d4,$10(a4)
	swap	d0
	move.w	#SEG_DS,d0
	swap	d0
	bsr	txt_paragraphe
	move.b	(sp)+,$10(a4)
	move.w	(sp)+,$c(a4)
	movem.l	(sp)+,d2-d7/a2-a4
	rts

; 0x32b1 : d0.w signe -> chaine decimale au DGROUP d1.w (0 a la fin) -> d0.w = d1
txt_itoa:
	movem.l	d1-d2/a0-a1,-(sp)
	ext.l	d0
	move.w	d1,-(sp)
	moveq	#1,d1
	bsr	tx_dec
	moveq	#0,d1
	move.w	(sp)+,d1
	lea	(a5,d1.l),a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	movem.l	(sp)+,d1-d2/a0-a1
	move.w	d1,d0
	rts

	section	bss
txt_args:	ds.l	16
txt_parg:	ds.l	1
txt_sortie:	ds.w	1
txt_nombre:	ds.b	16
tx_table:	ds.b	256
tx_cle_p:	ds.l	1		; police et couleurs de tx_table
tx_cle_c:	ds.w	1
tx_pol_cle:	ds.l	1		; police (pointeur lointain) et son adresse (tx_ctx)
tx_pol_adr:	ds.l	1
aff_recol:	ds.b	256		; recoloriage des caracteres (TM.DRV cs:0x4819)
	even
	section	text
