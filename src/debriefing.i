; debriefing.i - debriefing dans le hangar apres l'appontage (0x39c55(0x6f38()) ; modele :
; mission.F_39c55, F_394d3, F_6f38, F_54aa, F_74e5)
; Scene du hangar : tampon de la scene (9ED6) = l'ecran a partir de la ligne 24 (comme le briefing ;
; l'original : tampon hors ecran recopie par 0x54f8), sous-titres dans A98E (lignes 152 a 199,
; contexte A82A) ; degats tires au hasard (9A90) ; lutins 3, 4, 0, 2 ; 30 images (le chasseur
; avance), 30 avec le mecanicien qui parle ; sous-titre selon l'etat du chasseur ; attente (0x7adb :
; crochet_attente, VOL.PRG). Avec AFFICHAGE (appontage.i : lutins).

	section	text

; -> d0.w = etat du chasseur, 0 a 3 (0x6f38) : pannes (C17A x 5), carburant perdu (D22C x 30 /
; classe +$10), blindages perdus (2 x somme de 4 (max - reste) / max, classe +$5F a +$65) ; seuils
; 5, 40, 70.
F_6f38:
	movem.l	d4-d6/a2,-(sp)
	move.w	O_CLASSE(a5),d0
	mulu	#$6f,d0
	lea	$49dc(a5,d0.l),a2
	move.w	$c17a(a5),d4
	muls	#5,d4			; di
	move.b	$d22c(a5),d0
	ext.w	d0
	muls	#$1e,d0
	divs	$10(a2),d0
	add.w	d0,d4
	moveq	#0,d5			; somme
	lea	$c85e(a5),a0
	lea	$5f(a2),a1
	moveq	#4-1,d6
.b:	move.w	(a1),d0
	sub.w	(a0)+,d0
	add.w	d0,d0
	add.w	d0,d0
	ext.l	d0
	divs	(a1)+,d0
	add.w	d0,d5
	dbra	d6,.b
	add.w	d5,d5
	add.w	d5,d4
	moveq	#0,d0
	cmp.w	#5,d4
	blt.s	.f
	moveq	#1,d0
	cmp.w	#$28,d4
	blt.s	.f
	moveq	#2,d0
	cmp.w	#$46,d4
	blt.s	.f
	moveq	#3,d0
.f:	movem.l	(sp)+,d4-d6/a2
	rts

; a0 = contexte, d0.w = police f, d1.b = couleur, d2.b = fond (0x74e5) : police (FONTS.FNT bloc f,
; gardee en 9EB4 + 4 f), couleurs ; contexte courant.
F_74e5:
	move.w	d0,-(sp)
	add.w	d0,d0
	add.w	d0,d0
	lea	$9eb4(a5,d0.w),a1
	move.w	(sp)+,d0
	tst.l	(a1)
	bne.s	.c
	move.l	d1,-(sp)
	poignee	#0,d0,d1
	move.l	d1,(a1)
	move.l	(sp)+,d1
.c:	move.l	(a1),6(a0)
	move.b	d1,$a(a0)
	move.b	d2,$b(a0)
	move.l	a0,d0
	sub.l	a5,d0
	move.w	d0,TX_CTX(a5)
	rts

; contexte des sous-titres des scenes (0x54aa) : A98E = l'ecran entier (A83C) a partir de la ligne
; 152, contexte A82A (tampon A8A6, police 0, couleurs 2E17 / 2E16).
F_54aa:
	lea	$a83c(a5),a0
	lea	$a98e(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	move.w	#$98,$a994(a5)
	move.w	#$a98e,$a82a(a5)
	move.w	#$a8a6,$a836(a5)
	move.b	#2,$a83a(a5)
	lea	$a82a(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e16(a5),d2
	bra	F_74e5

; 0x542b : ecran efface (2E16), decoupe de l'ecran lignes 24 a 151 ; scene (9ED6) : l'ecran a
; partir de la ligne 24, 320 x 128.
db_542b:
	move.w	#$a83c,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	move.w	#$18,$9ea8(a5)
	move.w	#$97,$9eac(a5)
	lea	$9ed6(a5),a0
	lea	.desc(pc),a1
	moveq	#8-1,d0
.d:	move.w	(a1)+,(a0)+
	dbra	d0,.d
	rts
.desc:	dc.w	$A000,TABLE_VGA+48,0,0,319,127,0,$A000

; image d2.l / d3.w en (d0.w, d1.w) dans la scene (9ED6).
db_image:
	move.w	#$9ed6,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; Une image de la scene (0x394d3 : si le compteur B0 arrive a 0, B2 pas sur B2) : hangar, lutins 0,
; 3, 4, 2, chasseur selon sa classe (C242) et sa verriere, degats, mecanicien et sa bouche ; montree.
F_394d3:
	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.r
	ENTREE
	move.w	$b2(a5),$b0(a5)
	move.w	$9ab8(a5),d4		; x0
	move.w	$9aba(a5),d5		; y0
	move.w	$9ae6(a5),d0
	subq.w	#1,d0
	move.w	$9ae8(a5),d1
	move.l	$9abc(a5),d2
	moveq	#0,d3
	bsr	db_image
	move.w	$9ae6(a5),d0
	move.w	$9ae8(a5),d1
	move.l	$9abc(a5),d2
	moveq	#1,d3
	bsr	db_image
	moveq	#0,d0
	bsr	F_392a5
	moveq	#3,d0
	bsr	F_392a5
	moveq	#4,d0
	bsr	F_392a5
	moveq	#2,d0
	bsr	F_392a5
	tst.b	$9adc(a5)
	bne.s	.m0
	move.w	d4,d0
	add.w	#$28,d0
	move.w	d5,d1
	sub.w	#$28,d1
	move.l	$9ad4(a5),d2
	move.w	$9ae4(a5),d3
	bsr	db_image
.m0:	move.w	$c242(a5),d6		; classe
	cmp.w	#3,d6
	bhi	.dg
	move.w	d4,d0			; support du chasseur (bloc 3)
	add.w	#$a,d0
	move.w	d5,d1
	sub.w	.dy3(pc,d6.w*2),d1
	move.l	$9ac4(a5),d2
	move.w	$9b10(a5),d3
	bsr	db_image
	move.w	d4,d0			; chasseur
	move.w	d5,d1
	move.l	$9ad8(a5),d2
	moveq	#0,d3
	bsr	db_image
	tst.w	d6
	bne.s	.c1
	move.w	#$9ed6,p_desc		; (classe 0 : verriere tournee, 0x7a8a)
	clr.w	p_dclip
	move.w	$9acc(a5),p_x
	move.w	$9ace(a5),p_y
	move.l	$9ad8(a5),p_img
	move.w	#1,p_idx
	move.w	$9aea(a5),p_angle
	move.w	#$ff,p_ech
	clr.w	p_drap
	bsr	su_dessiner
	bra.s	.dg
.c1:	move.w	d6,d7
	subq.w	#1,d7
	add.w	d7,d7
	move.w	d4,d0
	add.w	.dx2(pc,d7.w),d0
	move.w	d5,d1
	add.w	.dy2(pc,d7.w),d1
	move.l	$9ad8(a5),d2
	moveq	#2,d3
	bsr	db_image
	move.w	$9acc(a5),d0
	move.w	$9ace(a5),d1
	move.l	$9ad8(a5),d2
	moveq	#1,d3
	bsr	db_image
.dg:	moveq	#0,d7			; degats (bloc 9 ; table 20B0 + 0xA0 c, 5 octets par degat)
.dl:	cmp.w	$9ade(a5),d7
	bge.s	.mc
	move.b	$9a90(a5,d7.w),d0
	ext.w	d0
	muls	#5,d0
	move.w	$c242(a5),d1
	muls	#$a0,d1
	add.w	d1,d0
	add.w	#$20b0,d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
	move.b	(a2),d3
	ext.w	d3
	move.w	d4,d0
	add.w	1(a2),d0
	move.w	d5,d1
	add.w	3(a2),d1
	move.l	$9b12(a5),d2
	bsr	db_image
	addq.w	#1,d7
	bra.s	.dl
.mc:	cmp.b	#1,$9adc(a5)
	bne.s	.mo
	cmp.w	#-1000,$9aec(a5)	; mecanicien (bloc 5), puis sa bouche (bloc 6)
	beq.s	.mb
	move.w	$9aec(a5),d0
	move.w	$9aee(a5),d1
	move.l	$9ac0(a5),d2
	moveq	#0,d3
	bsr	db_image
.mb:	moveq	#$64,d0
	moveq	#$7f,d1
	move.l	$9ad4(a5),d2
	move.w	$9ae4(a5),d3
	bsr	db_image
.mo:	move.l	#$54f8,d0		; (0x54f8 : recopie de la scene ; ici la scene est l'ecran)
	bsr	appel_affichage
	bsr	m_image_cine
	SORTIE
.r:	rts
.dy3:	dc.w	$19,$10,$f,$b
.dx2:	dc.w	$99,$94,$9e
.dy2:	dc.w	5,0,6

; Debriefing (0x39c55) : d0.w = etat du chasseur (0x6f38).
F_39c55:
	ENTREE
	sf	aff_sauter		; (images de la cinematique toutes dessinees)
	move.w	d0,d4
	ext.w	d4
	move.l	#$3f764,d0		; (sons de la carte, musique, entrees : sans effet ici)
	bsr	appel_affichage
	move.l	#$7eeb,d0
	bsr	appel_affichage
	bsr	db_542b
	add.w	d4,d4			; (2 g)
	move.w	$2330(a5,d4.w),$9ade(a5)
	moveq	#0,d6			; degats tires au hasard parmi 32, sans doublon (9A90)
.t:	cmp.w	$9ade(a5),d6
	bge.s	.t3
.t1:	moveq	#$1f,d0
	moveq	#0,d1
	bsr	F_ae23
	moveq	#0,d1
.t2:	cmp.w	d6,d1
	bge.s	.t4
	cmp.b	$9a90(a5,d1.w),d0
	beq.s	.t1
	addq.w	#1,d1
	bra.s	.t2
.t4:	move.b	d0,$9a90(a5,d6.w)
	addq.w	#1,d6
	bra.s	.t
.t3:	move.b	$c242+1(a5),d0
	add.b	#$11,d0
	move.b	d0,$9d64(a5)
	ext.w	d0
	poignee	d0,#8,d1		; chasseur (fichier du cockpit, bloc 8)
	move.l	d1,$9ad8(a5)
	poignee	#1,#1,d1		; SCRAMBLE.VGA : hangar (1), support (3), lutins (4), degats (9),
	move.l	d1,$9abc(a5)		;  mecanicien (5), bouche (6)
	poignee	#1,#3,d1
	move.l	d1,$9ac4(a5)
	poignee	#1,#4,d5
	poignee	#1,#9,d1
	move.l	d1,$9b12(a5)
	poignee	#1,#5,d1
	move.l	d1,$9ac0(a5)
	move.b	#1,$9adc(a5)
	poignee	#1,#6,d1
	move.l	d1,$9ad4(a5)
	bsr	F_54aa
	move.w	#$9ed6,$9aae(a5)
	move.w	#$20,$9ae6(a5)
	clr.w	$9ae8(a5)
	lea	.l3(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l4(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l0(pc),a0
	move.l	d5,d0
	bsr	F_39424
	lea	.l2(pc),a0
	move.l	d5,d0
	bsr	F_39424
	clr.w	$9ae4(a5)
	move.w	#$22,$9b10(a5)
	move.w	#-1000,$9aec(a5)
	move.w	$c242(a5),d6		; place du chasseur, de sa verriere
	cmp.w	#3,d6
	bhi.s	.p
	lsl.w	#3,d6			; (8 octets par classe : y, dy, dx de la verriere)
	move.w	#$7c,$9ab8(a5)
	move.w	.py(pc,d6.w),d0
	move.w	d0,$9aba(a5)
	add.w	.pdy(pc,d6.w),d0
	move.w	d0,$9ace(a5)
	move.w	#$7c,d0
	add.w	.pdx(pc,d6.w),d0
	move.w	d0,$9acc(a5)
	tst.w	d6
	bne.s	.p
	move.w	#$168,$9aea(a5)
.p:	bsr	aff_son			; (son 0x59e)
	move.w	#1,$b0(a5)
	moveq	#$1e-1,d7		; le chasseur avance
.a:	bsr	F_394d3
	subq.w	#2,$9aba(a5)
	subq.w	#2,$9ace(a5)
	dbra	d7,.a
	move.w	$9ab8(a5),d0		; mecanicien
	add.w	#$b4,d0
	move.w	d0,$9aec(a5)
	move.w	$9aba(a5),d0
	add.w	#$32,d0
	move.w	d0,$9aee(a5)
	moveq	#0,d6
	move.w	$237b(a5,d4.w),d6	; bouche : octets, 0x40 a la fin
	bsr	aff_son			; (son 0x58e)
	move.w	#1,$b0(a5)
	moveq	#0,d7
.b:	cmp.w	#$1d,$c752(a5)
	bne.s	.b1
	move.w	#1,$b0(a5)
.b1:	bsr	F_394d3
	subq.w	#4,$9aec(a5)
	subq.w	#1,$9aee(a5)
	move.w	$c242(a5),d0
	bne.s	.b2
	subq.w	#2,$9aea(a5)		; (classe 0 : la verriere tourne)
	bra.s	.b4
.b2:	cmp.w	#2,d0
	bne.s	.b3
	tst.w	d7
	bne.s	.b3
	subq.w	#1,$9ace(a5)
	bra.s	.b4
.b3:	cmp.w	#3,d0
	bhi.s	.b4
	addq.w	#2,$9acc(a5)
.b4:	cmp.w	#6,d7
	ble.s	.b5
	cmp.b	#$40,(a5,d6.l)
	beq.s	.b5
	move.b	(a5,d6.l),d0
	ext.w	d0
	move.w	d0,$9ae4(a5)
	addq.w	#1,d6
.b5:	addq.w	#1,d7
	cmp.w	#$1e,d7
	blt	.b
	move.w	#$a98e,p_desc		; sous-titre (0x109b2 : "%X%Y%F%s%P")
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$2e18(a5),d0
	move.l	d0,(a1)+
	moveq	#0,d0
	move.w	$2338(a5,d4.w),d0
	move.l	d0,(a1)+
	move.w	#$2457,d0
	bsr	ch_ds
	bsr	txt_tampon
	move.l	#$7550,d0		; (police 0 rendue, attente : 0x7adb, musique : sans effet ici)
	bsr	appel_affichage
	move.l	crochet_attente,d0
	beq.s	.w
	move.l	d0,a0
	move.w	#$12c,d0		; (300 ticks de 60 Hz ou une touche)
	jsr	(a0)
.w:	clr.w	$9ed6(a5)		; scene rendue, decoupe de l'ecran entier (0x5490)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.w	#$a98e,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	moveq	#0,d0
	SORTIE
.l3:	dc.w	3,$8c,$58,2,0,$80,0,0
.l4:	dc.w	4,$8b,$58,2,0,$80,0,0
.l0:	dc.w	0,$f0,$5e,-1,0,$100,0,$10
.l2:	dc.w	2,$a0,$78,0,0,$100,0,0
.py:	dc.w	$8c
.pdy:	dc.w	-$19
.pdx:	dc.w	-$37,0
	dc.w	$82,-5,-$1e,0
	dc.w	$86,-2,0,0
	dc.w	$7e,-$d,-$1c,0

	section	bss
crochet_attente: ds.l	1		; attente du debriefing (0x7adb ; VOL.PRG : voljeu.s) : d0.w = ticks
	section	text
