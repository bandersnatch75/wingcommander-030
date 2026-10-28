; combat.i - combats de Wing Commander en 68030, au bit pres comme l'original (modele :
; tools-py/wc/ia.py, memes noms F_xxxxx) : tirs, missiles et leurres, collisions, degats (boucliers,
; blindage, systemes), destruction, duree de vie des objets, nouvelle vague, pas complet du vol
; (0x5515). A inclure apres vol.i et ia.i (memes conventions, voir ia.i).

; Adresse 16 bits (mot \1, repliee comme dans le segment) -> \2 (registre, mot long).
ADR16	macro
	moveq	#0,\2
	move.w	\1,\2
	endm

; --- tir (1135, 110B) ----------------------------------------------------------------------------
; d0.w = i, d1.w = f : tir sur la cible ; l'ailier designe (662C, pilote != 11) ne tire pas
; quand le joueur est dans son axe (0x45c3f).
F_45c3f:
	move.l	d4,-(sp)
	move.w	d0,d4
	cmp.w	G_AILIER(a5),d4
	bne	.t
	OW	O_PILOTE,d4,d0
	cmp.w	#11,d0
	beq	.t
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27ead
	cmp.w	#80,G_COS_I(a5)
	bgt	.f
.t:	OB	O_CIBLE,d4,d1
	move.w	d4,d0
	bsr	F_2ea1d
.f:	move.l	(sp)+,d4
	rts
; d0.w = a, d1.w = t, d2.w = c -> d0 = premier objet 0-9 tire par a, de type t, de cible c
; (-1 : toute), ou -1 (0x2e960).
F_2e960:
	moveq	#0,d3
.s:	cmp.b	O_TIREUR(a5,d3.w),d0
	bne	.n
	move.w	d3,a0
	add.w	a0,a0
	cmp.w	O_TYPE(a5,a0.w),d1
	bne	.n
	cmp.w	#-1,d2
	beq	.o
	cmp.b	O_CIBLE(a5,d3.w),d2
	bne	.n
.o:	move.w	d3,d0
	ext.l	d0
	rts
.n:	addq.w	#1,d3
	cmp.w	#10,d3
	blt	.s
	moveq	#-1,d0
	rts
; a0 = a, a1 = b, a2 = sortie : b x (|a| . cos(a, b)) (0x27613 ; la sortie peut etre a ou b).
p_projeter:
	movem.l	d4/a3-a4,-(sp)
	lea	-12(sp),sp
	move.l	a0,a3
	move.l	a1,a4
	bsr	m_long
	move.l	d0,d4			; |a|
	move.l	a3,a0
	move.l	sp,a1
	bsr	v_copie
	move.l	sp,a0
	bsr	m_norm
	move.l	a4,a0
	move.l	sp,a1
	bsr	m_scal
	move.l	d0,d1
	move.l	d4,d0
	bsr	m_fmul			; r
	move.l	a4,a0
	move.l	a2,a1
	bsr	v_copie
	move.l	a2,a0
	bsr	v_fois
	lea	12(sp),sp
	movem.l	(sp)+,d4/a3-a4
	rts
; d0.w = s, a0 = point : nez de s vers le point (0x26c3a : moities jusqu'a |c| <= 0xF00).
p_orienter:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	OV	O_AVANT,d4,a2,d0	; avant de s = point - position de s
	move.l	a2,a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	move.l	a2,a1
	bsr	v_moins
.m:	move.l	(a2),d0
	asr.l	#1,d0
	move.l	d0,(a2)
	move.l	4(a2),d1
	asr.l	#1,d1
	move.l	d1,4(a2)
	move.l	8(a2),d2
	asr.l	#1,d2
	move.l	d2,8(a2)
	moveq	#2,d3
	lea	(a2),a0
.t:	move.l	(a0)+,d0
	cmp.l	#-$f00,d0
	blt	.m
	cmp.l	#$f00,d0
	bgt	.m
	dbra	d3,.t
	move.w	d4,d0
	bsr	o_reorthonormer
	movem.l	(sp)+,d4/a2
	rts
F_27ae2:				; d0.w = i : axes du monde, rotations nulles
	move.w	d0,d1
	add.w	d1,d1
	clr.w	O_ROULIS(a5,d1.w)
	clr.w	O_LACET(a5,d1.w)
	clr.w	O_TANGAGE(a5,d1.w)
	OV	O_DROITE,d0,a0,d1
	bsr	v_zero
	move.l	#256,(a0)
	lea	O_HAUT-O_DROITE(a0),a0
	bsr	v_zero
	move.l	#256,4(a0)
	lea	O_AVANT-O_HAUT(a0),a0
	bsr	v_zero
	move.l	#256,8(a0)
	rts
; d0.w = i, d1.w = n, a0 = sortie : point de depart n (DGROUP:6302, 3 mots) dans le repere de i.
F_284c7:
	movem.l	d4-d7/a2-a3,-(sp)
	move.l	a0,a3
	move.w	d0,d4
	mulu.w	#6,d1
	lea	$6302(a5,d1.l),a2	; o
	OV	O_POS,d4,a1,d0
	moveq	#0,d7			; x
.x:	move.l	(a1,d7.w),d6
	lea	O_DROITE-O_POS(a1),a0	; ax[k][x] : droite, haut, avant
	moveq	#0,d5
.k:	move.w	(a2,d5.w),d0
	ext.l	d0
	move.w	d5,d1
	mulu.w	#(O_HAUT-O_DROITE)/2,d1
	add.w	d7,d1
	muls.l	(a0,d1.l),d0
	add.l	d0,d6
	addq.w	#2,d5
	cmp.w	#6,d5
	blt	.k
	move.l	d6,(a3,d7.w)
	addq.w	#4,d7
	cmp.w	#12,d7
	blt	.x
	movem.l	(sp)+,d4-d7/a2-a3
	rts
F_28668:				; d0.w = n, d1.w = s, d2.w = i : s au point de depart n de i
	movem.l	d4-d5,-(sp)
	move.w	d1,d4
	move.w	d2,d5
	move.w	d0,d1
	OV	O_POS,d4,a0,d0
	move.w	d5,d0
	bsr	F_284c7
	move.b	d5,O_TIREUR(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts
; d0.w = s -> d0 = vitesse de la classe (+0x14, + un tiers si octet D1A2 > 8) (0x26ad0).
F_26ad0:
	move.w	d0,d2
	bsr	fiche
	move.w	$14(a0),d0
	cmp.w	#10,d2
	bge	.f
	cmp.b	#8,O_D1A2(a5,d2.w)
	ble	.f
	move.w	d0,d1
	ext.l	d1
	divs.w	#3,d1
	add.w	d1,d0
.f:	ext.l	d0
	rts
; d0.w = s, d1.w = classe, d2.w = tireur : fiche de l'objet s d'apres sa classe (0x2cacc).
F_2cacc:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.w	d4,d7
	add.w	d7,d7			; (index mot de s)
	cmp.w	#$3b,d5
	bne	.a
	move.w	#$3b,O_CLASSE(a5,d7.w)
	move.w	#4,O_TYPE(a5,d7.w)
	bra	.f
.a:	move.w	d5,d0
	bsr	fiche_classe
	tst.l	$67(a0)			; mot long +0x67 nul : classe voisine
	bne	.b
	lea	.rempl(pc),a1
.r:	move.w	(a1)+,d0
	beq	.b
	move.w	(a1)+,d1
	cmp.w	d0,d5
	bne	.r
	move.w	d1,d5
.b:	move.w	d5,d0
	bsr	fiche_classe
	move.l	a0,a2			; rec
	move.w	d5,O_CLASSE(a5,d7.w)
	move.w	2(a2),O_TYPE(a5,d7.w)
	move.l	$67(a2),d0
	cmp.w	#$28,d5
	bne	.c
	move.l	$5901(a5),d0
.c:	OLS	O_C754,d4,d0,d1
	move.w	d4,d0
	bsr	F_27ae2
	move.w	4(a2),O_RAYON(a5,d7.w)
	move.w	6(a2),O_MASSE(a5,d7.w)
	move.w	8(a2),O_TAILLE(a5,d7.w)
	move.w	$26(a2),O_INERTIE(a5,d7.w)
	clr.w	O_C17A(a5,d7.w)
	clr.w	O_B7CA(a5,d7.w)
	clr.w	O_BEB2(a5,d7.w)
	move.b	d6,O_TIREUR(a5,d4.w)
	move.b	#-1,O_C078(a5,d4.w)
	cmp.w	#11,O_TYPE(a5,d7.w)
	blt	.p
	clr.w	O_IMAGE(a5,d7.w)
	move.b	#-1,O_CIBLE(a5,d4.w)
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.f
	move.w	d4,d0
	move.l	a2,a0
	bsr	p_fiche_vaisseau
	bra	.f
.p:	tst.w	$18(a2)
	bne	.anim
	move.w	$22(a2),O_IMAGE(a5,d7.w)
	bra	.f
.anim:	move.w	#1,O_C28E(a5,d7.w)
	clr.w	O_B976(a5,d7.w)
	move.w	d4,d0
	bsr	F_2b534
.f:	SORTIE
.rempl:	dc.w	$23,$22,$25,$24,$27,$26,$2b,$29,$2c,$2f,$31,$30,$32,$30,0
; d0.w = s : fin de l'objet s (retire de l'ecran et des listes ; vaisseau remis a zero) (0x286e6).
F_286e6:
	cmp.w	#-1,d0
	beq	.r
	ENTREE
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	move.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	clr.w	O_B862(a5,d7.w)
	cmp.w	$7a6(a5),d4
	bne	.a
	move.w	#-1,$7a6(a5)
.a:	cmp.w	G_AILIER(a5),d4
	bne	.b
	move.w	#-1,G_AILIER(a5)
.b:	lea	$6610(a5),a0
	moveq	#20-1,d0
.l:	cmp.b	(a0)+,d4
	dbeq	d0,.l
	bne	.c
	move.b	#-1,-1(a0)
.c:	cmp.w	#10,d4
	bge	.t
	cmp.w	#13,O_TYPE(a5,d7.w)	; (images du type 13 rendues : 0x70c4)
	bne	.d
	OLS	O_C754,d4,#0,d0
.d:	move.w	#2,O_EQUIPE(a5,d7.w)
	move.b	#-1,O_D1A2(a5,d4.w)
	move.b	#-1,O_D236(a5,d4.w)
	move.w	#-1,O_MANOEUVRE(a5,d7.w)
	move.w	d4,d0
	bsr	F_44e3f
	move.w	#-1,O_BFE0(a5,d7.w)
.t:	clr.w	O_TYPE(a5,d7.w)
	OLS	O_C754,d4,#0,d0
	SORTIE
.r:	rts
; d0.w = s : pas du script d'animation de s (mot +0x18 de la classe) (0x2b534).
F_2b534:
	ENTREE
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	bsr	fiche
	move.l	a0,a2
	ADR16	$18(a2),d5		; script
	tst.w	d5
	beq	.f
	subq.w	#1,O_C28E(a5,d7.w)
	tst.w	O_C28E(a5,d7.w)
	bgt	.f
	move.w	$22(a2),O_C28E(a5,d7.w)
	bsr	.mot
	move.w	d0,d6
	and.w	#$f000,d0
	cmp.w	#$9000,d0
	bne	.a
	move.w	d6,d0			; saut
	and.w	#$fff,d0
	move.w	d0,O_B976(a5,d7.w)
	bsr	.mot
	move.w	d0,d6
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	beq	.t
	move.w	O_CLASSE(a5,d7.w),d0
	cmp.w	#$2c,d0
	beq	.son
	cmp.w	#$2b,d0
	bne	.t
.son:	moveq	#$d,d0
	move.w	d4,d1
	moveq	#-1,d2
	bsr	F_84b2
	bra	.t
.a:	cmp.w	#$a000,d0
	bne	.t
	move.w	d4,d0			; fin de l'objet
	bsr	F_286e6
	bra	.f
.t:	move.w	d6,d0
	and.w	#$c00,d0
	cmp.w	#$400,d0
	beq	.plus
	cmp.w	#$800,d0
	beq	.moins
	and.w	#$3f,d6
	move.w	d6,O_IMAGE(a5,d7.w)
	bra	.e
.plus:	bsr	.taille
	add.w	d0,O_TAILLE(a5,d7.w)
	bra	.e
.moins:	bsr	.taille
	sub.w	d0,O_TAILLE(a5,d7.w)
.e:	move.w	d6,d0
	and.w	#$c0,d0
	lsr.w	#2,d0
	move.w	d0,O_B7CA(a5,d7.w)
	addq.w	#1,O_B976(a5,d7.w)
.f:	SORTIE
.mot:	move.w	O_B976(a5,d7.w),d0	; d0 = mot du script a l'indice B976
	add.w	d0,d0
	add.w	d5,d0
	ADR16	d0,d1
	move.w	(a5,d1.l),d0
	rts
.taille:				; (taille >> 6) x (mot & 0x3F)
	move.w	O_TAILLE(a5,d7.w),d0
	lsr.w	#6,d0
	move.w	d6,d1
	and.w	#$3f,d1
	mulu.w	d1,d0
	rts
; d0.w = s, d1.w = classe, d2.w = tireur -> d0 = s (fiche, position et vitesse nulles).
F_2c8b0:
	cmp.w	#-1,d0
	beq	.f
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_2cacc
	OV	O_POS,d4,a0,d0
	bsr	v_zero
	OV	O_VIT,d4,a0,d0
	bsr	v_zero
	move.w	d4,d0
	move.l	(sp)+,d4
.f:	ext.l	d0
	rts
; d0.w = classe, d1.w = tireur -> d0 = objet de type 11 cree (place libre parmi 1-9, equipe 2)
; ou -1 (0x2c945).
F_2c945:
	move.l	d4,-(sp)
	moveq	#1,d4
.s:	move.w	d4,d2
	add.w	d2,d2
	tst.w	O_TYPE(a5,d2.w)
	beq	.t
	addq.w	#1,d4
	cmp.w	#10,d4
	blt	.s
	moveq	#-1,d4
.t:	move.w	d4,$6607(a5)
	cmp.w	#-1,d4
	beq	.f
	move.w	d1,d2
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_2c8b0
	OWS	O_EQUIPE,d4,#2,d0
.f:	move.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; d0.w = classe, d1.w = tireur -> d0 = projectile cree (place libre parmi 10-60) ou -1 (0x2c918).
F_2c918:
	move.l	d4,-(sp)
	moveq	#10,d4
.s:	move.w	d4,d2
	add.w	d2,d2
	tst.w	O_TYPE(a5,d2.w)
	bne	.n
	move.w	#SANS_ECRAN,O_ECRAN_X(a5,d2.w)
	bra	.t
.n:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.s
	moveq	#-1,d4
	tst.w	d1
	bne	.t
	moveq	#$22,d4			; joueur : remplace un eclat (type 4) parmi 0x22-0x29
.e:	move.w	d4,d2
	add.w	d2,d2
	cmp.w	#4,O_TYPE(a5,d2.w)
	beq	.t
	addq.w	#1,d4
	cmp.w	#$2a,d4
	blt	.e
	moveq	#-1,d4
.t:	move.w	d1,d2
	move.w	d0,d1
	move.w	d4,d0
	move.l	(sp)+,d4
	bra	F_2c8b0
; a0 = liste d'armes, d0.w = categorie -> d0 = 1 si une arme prete de cette categorie (0x2c972).
F_2c972:
	movem.l	d4-d5/a2,-(sp)
	move.l	a0,a2
	move.w	d0,d5
	move.b	(a2),d4
	ext.w	d4
	bgt	.n
	moveq	#0,d4			; (nombre <= 0 : aucune)
	bra	.n
.k:	move.w	1(a2),d0
	bsr	fiche_classe
	cmp.w	2(a0),d5
	bne	.s
	tst.b	5(a2)
	bne	.s
	moveq	#1,d0
	bra	.f
.s:	addq.l	#5,a2
.n:	dbra	d4,.k			; (rien si le nombre est <= 0)
	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = k : l'arme k est retiree de la liste de i ; joueur : nouvelle selection au
; cockpit si plus aucune arme de sa categorie n'est prete (0x2c9c0).
F_2c9c0:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	muls.w	#$33,d0
	lea	O_ARMES(a5,d0.l),a2	; b
	move.w	d5,d0
	muls.w	#5,d0
	move.w	1(a2,d0.l),d0
	move.w	d0,a3			; type
	bsr	fiche_classe
	move.w	2(a0),d6		; cat
	move.b	(a2),d7
	ext.w	d7			; n
	move.w	d7,d0
	subq.w	#1,d0
	cmp.w	d5,d0
	ble	.b
	move.w	d5,d1			; d
.d:	move.w	d1,d2
	muls.w	#5,d2
	lea	(a2,d2.l),a0
	move.w	6(a0),1(a0)
	move.w	8(a0),3(a0)
	move.b	10(a0),5(a0)
	addq.w	#1,d1
	cmp.w	d0,d1
	blt	.d
	move.w	d7,d2
	muls.w	#5,d2
	lea	5(a2,d2.l),a0		; (octet b + 5 n + 5)
	cmp.w	#10,d7
	bne	.b0
	cmp.w	#9,d4
	beq	.b0
	subq.l	#1,a0			; (liste pleine : octet haut du mot de depart de la
.b0:	move.b	#1,(a0)			; premiere arme du vaisseau suivant, ordre 68000)
.b:	subq.b	#1,(a2)
	tst.w	d4
	bne	.f
	move.l	a2,a0
	move.w	d6,d0
	bsr	F_2c972
	tst.w	d0
	bne	.c
	cmp.w	#8,d6
	bne	.m
	move.l	#$24f77,d0
	bsr	appel_affichage
	bra	.c
.m:	move.w	#-1,$6632(a5)
	move.w	a3,d0
	bsr	F_24fad
.c:	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne	.f
	move.l	#$221a9,d0
	bsr	appel_affichage
.f:	SORTIE
; d0.w = t : arme choisie du joueur (6632, 0x24fad) : sans choix, la premiere de type t (t = -1 :
; aucun), sinon la premiere qui n'est pas un canon ; avec un choix, la suivante (en boucle) qui
; n'est ni un canon ni du meme type (octet +5 : 1 l'ancienne, 0 la nouvelle) ; affichage 0x221a9
; si l'ecran est en mode 1.
F_24fad:
	ENTREE
	move.w	d0,d4			; t
	lea	O_ARMES(a5),a2
	move.b	(a2),d7
	ext.w	d7			; n
	move.b	$6633(a5),d6		; (octet bas du mot 6632)
	addq.b	#1,d6
	ext.w	d6			; j
	cmp.w	d7,d6
	blt	.j
	moveq	#0,d6
.j:	cmp.w	#-1,$6632(a5)
	bne	.suiv
	cmp.w	#-1,d4
	beq	.p2
	moveq	#0,d6
.l1:	cmp.w	d7,d6
	bge	.p2
	move.w	d6,d0
	mulu.w	#5,d0
	cmp.w	1(a2,d0.l),d4
	bne	.n1
	clr.b	5(a2,d0.l)
	move.w	d6,$6632(a5)
	bra	.p2
.n1:	addq.w	#1,d6
	bra	.l1
.p2:	cmp.w	#-1,$6632(a5)
	bne	.fin
	moveq	#0,d6
.l2:	cmp.w	d7,d6
	bge	.fin
	move.w	d6,d5
	mulu.w	#5,d5
	move.w	1(a2,d5.l),d0
	bsr	fiche_classe
	cmp.w	#8,2(a0)
	beq	.n2
	clr.b	5(a2,d5.l)
	move.w	d6,$6632(a5)
	bra	.fin
.n2:	addq.w	#1,d6
	bra	.l2
.suiv:	move.w	d6,d4			; debut
.l3:	cmp.w	$6632(a5),d6
	beq	.fin
	move.w	d6,d5
	mulu.w	#5,d5
	move.w	1(a2,d5.l),d0
	move.w	d0,a3			; type de j
	bsr	fiche_classe
	cmp.w	#8,2(a0)
	beq	.n3
	move.w	$6632(a5),d0
	mulu.w	#5,d0
	cmp.w	1(a2,d0.l),a3
	beq	.n3
	move.b	#1,5(a2,d0.l)
	clr.b	5(a2,d5.l)
	move.w	d6,$6632(a5)
	bra	.fin
.n3:	addq.w	#1,d6
	cmp.w	d7,d6
	blt	.w
	moveq	#0,d6
.w:	cmp.w	d4,d6
	bne	.l3
.fin:	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne	.f
	move.l	#$221a9,d0
	bsr	appel_affichage
.f:	SORTIE
; d0.w = k : arme k du joueur lancee (0x2244c) : depart de l'arme au cockpit (8D9E type, 76D image,
; -1 sans cockpit : 769 | 76B = 0 ; 8CC2 / 8CC4 position : point d'accroche 6452 + 4 x accroche,
; + 8DE6 / 8DE8 ; 76E = 3, 76F = 0), arme retiree (0x2c9c0), nouveau choix (0x24fad).
F_2244c:
	ENTREE
	move.w	d0,d5
	mulu.w	#5,d0
	lea	O_ARMES(a5,d0.l),a2
	move.w	1(a2),d4		; type
	move.w	d4,$8d9e(a5)
	move.b	d4,d0
	add.b	#$e8,d0
	add.b	d0,d0
	addq.b	#1,d0
	move.b	d0,$76d(a5)
	move.w	3(a2),d0		; accroche
	lsl.w	#2,d0
	and.l	#$ffff,d0
	move.w	$8de6(a5),d1
	add.w	$6452(a5,d0.l),d1
	move.w	d1,$8cc2(a5)
	move.w	$8de8(a5),d1
	add.w	$6454(a5,d0.l),d1
	move.w	d1,$8cc4(a5)
	move.b	#3,$76e(a5)
	clr.b	$76f(a5)
	move.w	$769(a5),d0
	or.w	$76b(a5),d0
	bne	.a
	st	$76d(a5)
.a:	moveq	#0,d0
	move.w	d5,d1
	bsr	F_2c9c0
	move.w	#-1,$6632(a5)
	move.w	d4,d0
	bsr	F_24fad
	SORTIE
F_22029:				; d0.w = i -> mode de l'ecran (BF32 + 8 i + 2 x octet D1A0)
	move.b	O_D1A0(a5,d0.w),d1
	ext.w	d1
	add.w	d1,d1
	lsl.w	#3,d0
	add.w	d1,d0
	move.w	$bf32(a5,d0.w),d0
	ext.l	d0
	rts
; d0.w = son, d1.w = s, d2.w = priorite : bruitage pour l'objet s, volume selon la distance a la
; camera (rien sous 10) ; poignee du pilote du son rangee en 8A8C + 4 s (0x84b2).
F_84b2:
	tst.w	$772c(a5)
	beq	.r
	tst.w	$654(a5)
	beq	.r
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	lea	-12(sp),sp
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copie
	lea	$ac9e(a5),a0
	move.l	sp,a1
	bsr	v_moins
	move.l	sp,a0
	bsr	m_long
	lea	12(sp),sp
	divs.l	#500,d0
	asr.l	#8,d0
	moveq	#$7f,d7
	sub.w	d0,d7
	bpl	.v
	moveq	#0,d7			; volume
.v:	cmp.w	#10,d7
	blt	.f
	cmp.w	#8,d4
	bne	.s
	addq.w	#1,$8a82(a5)		; canons : deux voies
.s:	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	move.w	d7,d3
	bsr	appel_son
	OLS	$8a8c,d5,d0,d1
.f:	SORTIE
.r:	rts
; d0.w = i, d1.w = k, d2.w = classe, d3.w = delai -> d0 = missile lance (objet libre 10-60, axes
; du tireur, point de depart de l'arme ; l'arme est retiree), ou -1 (0x2f782).
F_2f782:
	ENTREE
	move.w	d0,d4
	ext.w	d1
	move.w	d1,d5			; k (octet)
	move.w	d3,d6			; delai
	move.w	d2,d0
	move.w	d4,d1
	bsr	F_2c918
	move.w	d0,d7			; s
	cmp.w	#-1,d7
	beq	.f
	move.w	d4,d0
	move.w	d7,d1
	bsr	F_27bc4
	move.w	d4,d0
	muls.w	#$33,d0
	move.w	d5,d1
	muls.w	#5,d1
	add.l	d1,d0
	move.w	O_ARMES+3(a5,d0.l),d0
	move.w	d7,d1
	move.w	d4,d2
	bsr	F_28668
	cmp.w	#-1,d6
	bne	.d
	moveq	#$14,d6
.d:	move.b	d6,O_AE75(a5,d7.w)
	ext.w	d6
	OWS	O_BB8E,d7,d6,d0
	tst.w	d4
	bne	.r
	NONMOD	21
.r:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2c9c0
	move.w	d7,d0
.f:	ext.l	d0
	SORTIE
; d0.w = i, d1.w = k -> d0 = projectile tire par l'arme k de i (0x2f228).
F_2f228:
	ENTREE_L 16
	move.w	d0,d4
	move.w	d1,d5
	move.w	d4,d0
	muls.w	#$33,d0
	move.w	d5,d1
	muls.w	#5,d1
	add.l	d1,d0
	lea	O_ARMES(a5,d0.l),a3	; a
	move.w	1(a3),d6		; typ
	move.w	d6,d0
	bsr	fiche_classe
	move.w	2(a0),d7		; cat
	move.w	#10,-14(a6)		; vit
	cmp.w	#$1b,d6
	bne	.a
	moveq	#$18,d6
	moveq	#8,d7
.a:	cmp.w	#10,d7
	bne	.b
	move.w	d4,d0			; missile
	move.w	d5,d1
	move.w	d6,d2
	moveq	#-1,d3
	bsr	F_2f782
	bra	.f
.b:	move.w	d6,d0
	move.w	d4,d1
	cmp.w	#11,d7
	bne	.b1
	bsr	F_2c945
	bra	.b2
.b1:	bsr	F_2c918
.b2:	move.w	d0,-16(a6)		; s
	cmp.w	#-1,d0
	beq	.f
	move.w	d6,d0
	bsr	fiche_classe
	move.l	a0,a4			; rec
	move.w	d4,d0
	move.w	-16(a6),d1
	bsr	F_27bc4
	cmp.w	#8,d7
	bne	.c
	OWS	O_C17A,-16(a6),$10(a4),d0
	move.w	-16(a6),d0
	bsr	fiche
	move.w	$14(a0),-14(a6)		; vit
	move.w	d4,d0
	add.w	d0,d0
	move.w	$a(a4),d1
	sub.w	d1,O_BE3A(a5,d0.w)	; energie
.c:	move.w	3(a3),d0
	move.w	-16(a6),d1
	move.w	d4,d2
	bsr	F_28668
	OWS	O_BB8E,-16(a6),$e(a4),d0	; (mot bas du mot long +0xC)
	OV	O_VIT,d4,a0,d0		; vitesse du tireur projetee sur l'axe du projectile
	OV	O_AVANT,-16(a6),a1,d0
	OV	O_VIT,-16(a6),a2,d0
	bsr	p_projeter
	cmp.w	#8,d7
	bne	.e
	move.l	$c(a4),d0		; canon : nez vers le point a portee devant le tireur
	addq.l	#5,d0
	move.w	$14(a4),d1
	ext.l	d1
	muls.l	d1,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-(sp)
	lea	-12(a6),a1
	OV	O_POS,d4,a0,d1
	bsr	v_copie
	move.l	(sp)+,d0
	lea	-12(a6),a0
	OV	O_AVANT,d4,a1,d1
	bsr	v_ajout_fois
	move.w	-16(a6),d0
	lea	-12(a6),a0
	bsr	p_orienter
.e:	move.w	-14(a6),d0		; vitesse += avant x (vit << 8)
	ext.l	d0
	asl.l	#8,d0
	OV	O_VIT,-16(a6),a0,d1
	OV	O_AVANT,-16(a6),a1,d1
	bsr	v_ajout_fois
	cmp.w	#11,d7
	bne	.tir
	OV	O_VIT,-16(a6),a0,d1	; type 11 : + haut du tireur x 0xA00
	OV	O_HAUT,d4,a1,d1
	move.l	#$a00,d0
	bsr	v_ajout_fois
	move.w	d5,d0
	tst.w	d4
	bne	.ret
	bsr	F_2244c			; (joueur : depart de l'arme au cockpit)
	bra	.ret0
.ret:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2c9c0
.ret0:	move.w	-16(a6),d5		; s (k n'est plus utile)
	move.w	d5,d0
	add.w	d0,d0
	move.w	#-1,O_ETAT(a5,d0.w)
	move.w	#-1,O_MANOEUVRE(a5,d0.w)
	move.w	#1,O_C364(a5,d0.w)
	move.w	#5,O_BB8E(a5,d0.w)
	move.b	#$14,O_AE75(a5,d5.w)
	cmp.w	#$1c,d6
	bne	.g
	move.w	d5,d0			; guide : vise la position predite de la cible
	bsr	F_2d1c9
	move.b	O_CIBLE(a5,d4.w),O_CIBLE(a5,d5.w)
	OWS	O_BB8E,d5,#1,d0
	move.w	d5,d0
	bsr	F_26ad0
	asl.l	#8,d0
	OLS	O_CONSIGNE,d5,d0,d1
	OB	O_CIBLE,d5,d3		; c
	cmp.w	#-1,d3
	beq	.tir
	move.w	d3,-14(a6)
	OV	O_POS,d3,a0,d0
	lea	-12(a6),a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_moins
	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,-(sp)
	move.w	d5,d0
	bsr	F_26ad0
	move.l	d0,d1
	move.l	(sp)+,d0
	divs.l	d1,d0			; q
	move.l	d0,-(sp)
	OV	O_POS,-14(a6),a0,d0
	lea	-12(a6),a1
	bsr	v_copie
	move.l	(sp)+,d0
	lea	-12(a6),a0
	OV	O_VIT,-14(a6),a1,d1
	bsr	v_ajout_fois
	move.w	d5,d0
	lea	-12(a6),a0
	bsr	p_orienter
	bra	.tir
.g:	cmp.w	#$1d,d6
	beq	.g1
	cmp.w	#$1f,d6
	bne	.g2
.g1:	move.b	O_CIBLE(a5,d4.w),O_CIBLE(a5,d5.w)
	bra	.tir
.g2:	cmp.w	#$1e,d6
	bne	.tir
	OWS	O_BB8E,d5,#$f,d0
	move.b	#-1,O_CIBLE(a5,d5.w)
.tir:	tst.w	d4			; delai avant le tir suivant
	beq	.j
	OWS	O_BB8E,d4,#$c,d0
	bra	.son
.j:	cmp.w	#8,d7
	bne	.son
	move.b	$d42(a5,d6.w),d0
	ext.w	d0
	move.w	d0,O_BB8E(a5)
.son:	cmp.w	#$18,d6
	blt	.rend
	cmp.w	#$1f,d6
	bgt	.rend
	moveq	#8,d0
	cmp.w	#$1a,d6
	blt	.s1
	moveq	#5,d0
	cmp.w	#$1c,d6
	blt	.s1
	moveq	#1,d0
.s1:	move.w	-16(a6),d1
	moveq	#9,d2
	bsr	F_84b2
.rend:	move.w	-16(a6),d0
.f:	ext.l	d0
	SORTIE_L
; d0.w = i, d1.w = s, a0 = vecteur, d2.w = k : vitesse de s le long du vecteur normalise (+ k),
; plus celle de i projetee (0x2e9a6).
p_pousser:
	movem.l	d4-d5/a2,-(sp)
	lea	-24(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,-(sp)
	lea	2(sp),a1		; v normalise
	bsr	v_copie
	lea	2(sp),a0
	bsr	m_norm
	OV	O_VIT,d4,a0,d0		; w = projection de la vitesse de i
	lea	2(sp),a1
	lea	14(sp),a2
	bsr	p_projeter
	move.w	(sp)+,d0
	ext.l	d0
	asl.l	#8,d0
	lea	12(sp),a0		; w + v x (k << 8)
	move.l	sp,a1
	bsr	v_ajout_fois
	lea	12(sp),a0
	OV	O_VIT,d5,a1,d0
	bsr	v_copie
	lea	24(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = t : tirs de i sur t (chaque arme a portee) (0x2ea1d).
F_2ea1d:
	ENTREE_L 16
	move.w	d0,d4
	move.w	d1,d5
	OW	O_BB8E,d4,d0
	clr.w	-2(a6)			; pret
	tst.w	d0
	bgt	.p
	move.w	#1,-2(a6)
.p:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	G_DIST(a5),-4(a6)	; dist
	move.w	G_COS_J(a5),d0		; rel = m16(ldiv(cos_j x consigne(t), 100) >> 8)
	ext.l	d0
	OL	O_CONSIGNE,d5,d1
	muls.l	d1,d0
	divs.l	#100,d0
	asr.l	#8,d0
	move.w	d0,-6(a6)
	clr.w	-8(a6)			; autre
	moveq	#19,d0
	bsr	m_hasard
	tst.w	d0
	bne	.a
	move.w	#7000,d0
	bsr	m_hasard
	cmp.w	-4(a6),d0
	ble	.a
	move.w	d4,d0
	moveq	#11,d1
	move.w	d5,d2
	bsr	F_2e960
	cmp.w	#-1,d0
	bne	.a
	move.w	#1,-8(a6)
.a:	moveq	#0,d6			; k
.k:	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_ARMES(a5,d0.l),a2
	move.b	(a2),d0
	ext.w	d0
	cmp.w	d0,d6
	bge	.f
	move.w	d6,d0
	muls.w	#5,d0
	lea	(a2,d0.l),a3		; a
	move.w	1(a3),d7		; typ
	move.w	d7,d0
	bsr	fiche_classe
	move.l	a0,a4			; rec
	move.w	$14(a4),d0		; portee
	move.w	-6(a6),d1
	bpl	.b
	ext.l	d1
	divs.w	#100,d1
	add.w	d1,d0
.b:	ext.l	d0
	muls.l	$c(a4),d0
	moveq	#0,d3			; a portee
	cmp.w	-4(a6),d0
	ble	.c
	moveq	#1,d3
.c:	move.w	2(a4),d0		; categorie
	cmp.w	#8,d0
	bne	.cat11
	moveq	#0,d2			; feu
	tst.w	-2(a6)
	beq	.c1
	tst.w	d3
	beq	.c1
	lea	.seuils(pc),a0
.c0:	move.w	(a0)+,d1
	beq	.c1
	move.w	(a0)+,d0
	cmp.w	d1,d7
	bne	.c0
	cmp.w	G_COS_I(a5),d0
	bge	.c1
	moveq	#1,d2
.c1:	moveq	#1,d0			; arme prete : 0 si elle tire, 1 sinon
	tst.w	d2
	beq	.c2
	moveq	#0,d0
.c2:	move.b	d0,5(a3)
	tst.w	d2
	beq	.n
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_2f228
	cmp.w	#$1b,d7
	bne	.n
	move.w	d0,-10(a6)		; s
	lea	-24(sp),sp		; v = pos(t) - pos(s)
	OV	O_POS,d5,a0,d1
	move.l	sp,a1
	bsr	v_copie
	OV	O_POS,-10(a6),a0,d1
	move.l	sp,a1
	bsr	v_moins
	move.w	-10(a6),d0
	bsr	F_2d1ed
	move.w	d0,d2
	move.w	d4,d0
	move.w	-10(a6),d1
	move.l	sp,a0
	bsr	p_pousser
	lea	24(sp),sp
	bra	.n
.cat11:	cmp.w	#11,d0
	bne	.n
	tst.w	-8(a6)
	beq	.n
	tst.w	d3
	beq	.n
	move.w	G_COS_I(a5),d0
	move.w	G_COS_J(a5),d1
	cmp.w	#$1c,d7
	bne	.d
	cmp.w	#97,d0
	ble	.n
	bra	.feu
.d:	cmp.w	#$1d,d7
	bne	.e
	cmp.w	#40,d0
	ble	.n
	cmp.w	#-60,d1
	bge	.n
	bra	.feu
.e:	cmp.w	#$1e,d7
	beq	.feu
	cmp.w	#$1f,d7
	bne	.n
	cmp.w	#40,d0
	ble	.n
.feu:	move.w	d4,d0
	move.w	d6,d1
	bsr	F_2f228
	clr.w	-8(a6)
.n:	addq.w	#1,d6
	bra	.k
.f:	SORTIE_L
.seuils:
	dc.w	$18,70,$19,80,$1a,85,$1b,10,0

; --- collisions (110B, 112A) --------------------------------------------------------------------
; a0 = vecteur, d0.w = r -> d0 = 1 si le vecteur est plus court que r (0x8ee0 : rayon x 256 range
; en 4170 ; |x| et |y| testes, puis longueur approchee <= r x 256).
F_8ee0:
	moveq	#0,d1
	move.w	d0,d1
	lsl.l	#8,d1			; R
	move.w	d1,$4170(a5)
	swap	d1
	move.w	d1,$4172(a5)
	swap	d1
	move.l	(a0),d0
	abs_l	d0
	cmp.l	d1,d0
	bhi	.non
	move.l	4(a0),d0
	abs_l	d0
	cmp.l	d1,d0
	bhi	.non
	move.l	d1,-(sp)
	bsr	m_long
	move.l	(sp)+,d1
	cmp.l	d1,d0
	bhi	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
; d0.w = i -> d0 = premier objet (0-60, type >= 8) a moins de la somme des rayons (moitie entre
; deux types 12) ; vecteur en C6B2 ; -1 sinon (0x28434).
F_28434:
	ENTREE
	move.w	d0,d4
	lea	O_TYPE(a5),a3		; (types lus a la suite : objet suivant de type >= 8 en deux
	moveq	#61-1,d7		;  instructions par objet ; d7 : objets restants - 1)
	OV	O_POS,d4,a2,d0		; position de i
	sub.l	a1,a1			; (aucune paire calculee)
.s:	cmp.w	#8,(a3)+
	dbge	d7,.s
	blt	.fin			; (tous vus)
	move.l	a3,d5			; j
	lea	O_TYPE+2(a5),a0
	sub.l	a0,d5
	lsr.l	#1,d5
	move.w	-2(a3),d6		; type de j
	cmp.w	d4,d5
	beq	.n
	OV	O_POS,d5,a1,d0		; position de j (difference dans les registres ; G_COLLISION et
	OW	O_RAYON,d5,d0		;  le rayon de F_8ee0 ecrits avant m_long et a la sortie, pour la
	OW	O_RAYON,d4,d1		;  derniere paire : memes valeurs finales que l'original)
	add.w	d1,d0
	cmp.w	#12,d6
	bne.s	.r
	OW	O_TYPE,d4,d1
	cmp.w	#12,d1
	bne.s	.r
	asr.w	#1,d0
.r:	moveq	#0,d3			; R = rayons << 8 (F_8ee0)
	move.w	d0,d3
	lsl.l	#8,d3
	move.l	d3,a4
	move.l	(a1),d0
	sub.l	(a2),d0
	abs_l	d0
	cmp.l	d3,d0
	bhi	.n
	move.l	4(a1),d0
	sub.l	4(a2),d0
	abs_l	d0
	cmp.l	d3,d0
	bhi	.n
	bsr	.ecrire
	move.l	a1,-(sp)
	lea	G_COLLISION(a5),a0
	bsr	m_long
	move.l	(sp)+,a1
	cmp.l	a4,d0
	bhi	.n
	move.w	d5,d0
	bra	.f
.n:	dbra	d7,.s
.fin:	moveq	#-1,d0
.f:	move.l	a1,d1
	beq.s	.g
	move.w	d0,-(sp)
	bsr	.ecrire
	move.w	(sp)+,d0
.g:	ext.l	d0
	SORTIE
; G_COLLISION = position a1 - position a2, rayon a4 en $4170 (mots dans l'ordre du 68000, F_8ee0)
.ecrire:
	lea	G_COLLISION(a5),a0
	move.l	(a1),d1
	sub.l	(a2),d1
	move.l	d1,(a0)+
	move.l	4(a1),d1
	sub.l	4(a2),d1
	move.l	d1,(a0)+
	move.l	8(a1),d1
	sub.l	8(a2),d1
	move.l	d1,(a0)
	move.l	a4,d1
	move.w	d1,$4170(a5)
	swap	d1
	move.w	d1,$4172(a5)
	rts
; d0.w = i : cote du joueur touche par i (voyants A868-A886).
p_voyants:
	movem.l	d4-d5,-(sp)
	OV	G_CAMERA,d0,a0,d1
	bsr	p_spherique
	tst.l	d0			; vecteur nul : azimut et elevation non ecrits par
	bne	.l			; l'original (variables non initialisees)
	NONMOD	32
.l:	move.w	d1,d4			; azimut
	move.w	d2,d5			; elevation
	move.w	d5,d0
	bpl	.a
	neg.w	d0
.a:	cmp.w	#45,d0
	bge	.e
	move.w	d4,d0
	bpl	.b
	neg.w	d0
.b:	move.w	#$a86e,d1
	cmp.w	#45,d0
	blt	.v
	move.w	#$a868,d1
	cmp.w	#135,d0
	bgt	.v
	move.w	#$a87a,d1
	tst.w	d4
	bmi	.v
	move.w	#$a886,d1
	bra	.v
.e:	move.w	#$a874,d1
	tst.w	d5
	bmi	.v
	move.w	#$a880,d1
.v:	and.l	#$ffff,d1
	move.w	#$38,(a5,d1.l)
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i : collisions de i (type >= 8) (0x2b89d).
F_2b89d:
	ENTREE_L 40
	move.w	d0,d4
	bsr	F_28434
	move.w	d0,d5			; j
	cmp.w	#-1,d5
	bne	.a
	move.b	#-1,O_C078(a5,d4.w)
	bra	.f
.a:	tst.w	$bc(a5)
	bne	.b
	tst.w	d5
	beq	.f
	tst.w	d4
	beq	.f
.b:	lea	G_COLLISION(a5),a0
	bsr	m_norm
	OV	O_VIT,d4,a0,d0		; rel = vitesse de i - vitesse de j, normalisee (-12)
	lea	-12(a6),a1
	bsr	v_copie
	OV	O_VIT,d5,a0,d0
	lea	-12(a6),a1
	bsr	v_moins
	lea	-12(a6),a0
	bsr	m_norm
	OW	O_TYPE,d4,d6		; t
	cmp.w	#8,d6
	blt	.f
	cmp.w	#13,d6
	bgt	.f
	cmp.w	#9,d6		; asteroide contre asteroide (0x2bbb6)
	bne	.t10
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	bne	.f
	OW	O_ECRAN_X,d4,d0
	cmp.w	#SANS_ECRAN,d0
	bne.s	.t9
	move.w	d4,d0
	bsr	F_286e6
	bra	.f
.t9:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_2b816
	bra	.f
.t10:	cmp.w	#10,d6
	bne	.t11
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_collision_missile
	bra	.f
.t11:	cmp.w	#11,d6
	bne	.t12
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_collision_leurre
	bra	.f
.t12:	cmp.w	#12,d6
	blt	.tir
	move.w	d4,d0
	move.w	d5,d1
	lea	-12(a6),a0
	bsr	p_collision_vaisseau
	bra	.f
.tir:	OB	O_TIREUR,d4,d0		; type 8 : tir
	cmp.w	d5,d0
	beq	.f
	OW	O_TYPE,d5,d0
	cmp.w	#11,d0
	blt	.imp
	tst.w	d5
	bne	.c
	move.w	d4,d0
	bsr	p_voyants
.c:	move.b	O_TIREUR(a5,d4.w),O_CA3C(a5,d5.w)
	addq.b	#4,O_C942(a5,d5.w)
	OW	O_BB8E,d4,d0		; deg = C17A - minuteur / 2
	ext.l	d0
	divs.w	#2,d0
	OW	O_C17A,d4,d7
	sub.w	d0,d7
	OV	O_VIT,d4,a0,d0		; f = vitesse normalisee x (deg << 8) (-24)
	lea	-24(a6),a1
	bsr	v_copie
	lea	-24(a6),a0
	bsr	m_norm
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	lea	-24(a6),a0
	bsr	v_fois
	lea	G_COLLISION(a5),a0
	bsr	v_neg
	lea	G_COLLISION(a5),a0
	lea	-24(a6),a1
	move.w	d5,d0
	bsr	p_pousser_tourner
	move.w	d4,d0
	move.w	d5,d1
	move.w	d7,d2
	lea	-12(a6),a0
	bsr	p_degats
.imp:	OW	O_TAILLE,d4,d7		; le tir devient un impact
	OB	O_TIREUR,d4,d2
	move.w	d4,d0
	moveq	#$33,d1
	bsr	F_2cacc
	add.w	d7,d7
	OWS	O_TAILLE,d4,d7,d0
	OV	O_VIT,d5,a0,d0
	OV	O_VIT,d4,a1,d0
	bsr	v_copie
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	bne	.f
	move.w	d5,d0			; (asteroide touche)
	moveq	#3,d1
	bsr	F_2b816
.f:	SORTIE_L
; d0.w = i, d1.w = j : missile i contre j (0x2bade).
p_collision_missile:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OB	O_TIREUR,d4,d0
	cmp.w	d5,d0
	beq	.f
	tst.b	O_AE75(a5,d4.w)
	bgt	.f
	move.l	#$48610,d0		; (test sur l'image du pilote graphique : hors modele)
	bsr	appel_affichage
	tst.w	d0
	bne	.e
	tst.w	$6624(a5)
	beq	.fin
	tst.w	d5
	beq	.e
.fin:	move.w	d4,d0
	bsr	F_286e6
	bra	.f
.e:	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
.f:	movem.l	(sp)+,d4-d5
	rts
; d0.w = i, d1.w = j : leurre i contre j : poussee (vitesse x masse), puis explosion (0x2bb31).
p_collision_leurre:
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OB	O_TIREUR,d4,d0
	cmp.w	d5,d0
	bne	.a
	tst.b	O_AE75(a5,d4.w)
	bgt	.f
.a:	OV	O_VIT,d4,a0,d0
	move.l	sp,a1
	bsr	v_copie
	OW	O_MASSE,d4,d0
	and.l	#$ffff,d0
	lsl.l	#8,d0
	move.l	sp,a0
	bsr	v_fois
	lea	G_COLLISION(a5),a0
	bsr	v_neg
	lea	G_COLLISION(a5),a0
	move.l	sp,a1
	move.w	d5,d0
	bsr	p_pousser_tourner
	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	OV	O_VIT,d4,a0,d0
	bsr	v_zero
.f:	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts
; d0 = num, d1 = den -> d0 = (num << 8) / den, borne a [0x40, 0x400].
borne_rapport:
	asl.l	#8,d0
	divs.l	d1,d0
	cmp.l	#$40,d0
	bge	.a
	moveq	#$40,d0
.a:	cmp.l	#$400,d0
	ble	.b
	move.l	#$400,d0
.b:	rts
; d0.w = i, d1.w = j, a0 = vitesse relative normalisee : vaisseau i contre j (0x2bbef).
p_collision_vaisseau:
	ENTREE_L 108
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; rel
	bsr	v_copie
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	beq	.a1
	cmp.w	#10,d0
	bne	.b
	cmp.b	#-1,O_TIREUR(a5,d5.w)
	bne	.b
.a1:	move.l	#$48610,d0
	bsr	appel_affichage
	tst.w	d0
	bne	.b
	tst.w	$6624(a5)
	beq	.a2
	tst.w	d4
	beq	.b
.a2:	move.w	d5,d0
	bsr	F_286e6
.b:	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	beq	.c
	cmp.w	#12,d0
	beq	.c
	cmp.w	#13,d0
	bne	.f
.c:	OB	O_C078,d4,d0
	cmp.w	d5,d0
	beq	.f
	moveq	#$1c,d0
	move.w	d4,d1
	moveq	#10,d2
	bsr	F_84b2
	move.b	d4,O_C078(a5,d5.w)
	move.b	d5,O_C078(a5,d4.w)
	lea	G_COLLISION(a5),a0	; c (-24)
	lea	-24(a6),a1
	bsr	v_copie
	lea	-24(a6),a0
	bsr	m_long
	move.l	d0,d6			; L
	OW	O_RAYON,d4,d0
	OW	O_RAYON,d5,d1
	add.w	d1,d0
	ext.l	d0
	asl.l	#8,d0			; R
	move.l	d6,d1
	bsr	m_fdiv
	cmp.l	#$7d000,d0
	ble	.q
	move.l	#$7d000,d0
.q:	move.l	d0,d6			; q
	OV	O_POS,d4,a0,d0		; position de j = position de i + c x q
	OV	O_POS,d5,a1,d0
	bsr	v_copie
	OV	O_POS,d5,a0,d0
	lea	-24(a6),a1
	move.l	d6,d0
	bsr	v_ajout_fois
	OV	O_VIT,d4,a0,d0		; A = projection de vi sur c (-36)
	lea	-24(a6),a1
	lea	-36(a6),a2
	bsr	p_projeter
	OV	O_VIT,d4,a0,d0		; B = vi - A (-48)
	lea	-48(a6),a1
	bsr	v_copie
	lea	-36(a6),a0
	lea	-48(a6),a1
	bsr	v_moins
	OV	O_VIT,d5,a0,d0		; Cj = projection de vj sur c (-60)
	lea	-24(a6),a1
	lea	-60(a6),a2
	bsr	p_projeter
	lea	-36(a6),a0		; D = A - Cj (-72)
	lea	-72(a6),a1
	bsr	v_copie
	lea	-60(a6),a0
	lea	-72(a6),a1
	bsr	v_moins
	lea	-72(a6),a0		; deg = m16(m16(|D| >> 8)^2) >> 1
	bsr	m_long
	asr.l	#8,d0
	muls.w	d0,d0
	asr.w	#1,d0
	move.w	d0,-74(a6)
	OW	O_MASSE,d4,d0		; mi
	and.l	#$ffff,d0
	move.l	d0,-78(a6)
	OW	O_MASSE,d5,d1		; mj
	and.l	#$ffff,d1
	move.l	d1,-82(a6)
	add.l	d0,d1
	move.l	d1,d7			; M
	sub.l	-82(a6),d0
	move.l	d7,d1
	bsr	borne_rapport
	move.l	d0,d6			; q1
	lea	-108(a6),a2		; t = D x q1 + Cj (-108)
	bsr	.t
	lea	-108(a6),a0		; e = fmul(|t|, mi x 0x600) + 0xA00
	bsr	m_long
	move.l	-78(a6),d1
	mulu.l	#$600,d1
	bsr	m_fmul
	add.l	#$a00,d0
	move.l	d0,-86(a6)
	lea	-108(a6),a0		; vi += t
	OV	O_VIT,d4,a1,d0
	bsr	v_plus
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bne	.j
	lea	-48(a6),a0		; f = -normaliser(B) x e (dans B)
	bsr	m_norm
	lea	-48(a6),a0
	bsr	v_neg
	move.l	-86(a6),d0
	lea	-48(a6),a0
	bsr	v_fois
	lea	-24(a6),a0
	lea	-48(a6),a1
	move.w	d4,d0
	bsr	p_couple_choc
	lea	-12(a6),a0		; degats de j sur i, direction -rel
	lea	-48(a6),a1
	bsr	v_copie
	lea	-48(a6),a0
	bsr	v_neg
	move.w	d5,d0
	move.w	d4,d1
	move.w	-74(a6),d2
	lea	-48(a6),a0
	bsr	p_degats
.j:	OV	O_VIT,d5,a0,d0		; B2 = vj - Cj (-48)
	lea	-48(a6),a1
	bsr	v_copie
	lea	-60(a6),a0
	lea	-48(a6),a1
	bsr	v_moins
	move.l	-78(a6),d0		; q2 = rapport(mi + mi, M)
	add.l	d0,d0
	move.l	d7,d1
	bsr	borne_rapport
	move.l	d0,d6
	lea	-108(a6),a2
	bsr	.t
	lea	-108(a6),a0		; vj += t
	OV	O_VIT,d5,a1,d0
	bsr	v_plus
	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	bne	.k
	lea	-48(a6),a0
	bsr	m_norm
	lea	-48(a6),a0
	bsr	v_neg
	move.l	-86(a6),d0
	lea	-48(a6),a0
	bsr	v_fois
	lea	G_COLLISION(a5),a0
	bsr	v_neg
	lea	G_COLLISION(a5),a0	; (copie : p_couple_choc lit le point puis la force)
	lea	-24(a6),a1
	bsr	v_copie
	lea	-24(a6),a0
	lea	-48(a6),a1
	move.w	d5,d0
	bsr	p_couple_choc
	move.w	d4,d0
	move.w	d5,d1
	move.w	-74(a6),d2
	lea	-12(a6),a0
	bsr	p_degats
.k:	OW	O_TYPE,d5,d0
	cmp.w	#13,d0
	bne	.f
	OV	O_VIT,d4,a0,d0		; type 13 : i recule et prend sa vitesse
	OV	O_POS,d4,a1,d0
	bsr	v_moins
	OLS	O_CONSIGNE,d4,#0,d0
	OV	O_VIT,d5,a0,d0
	OV	O_VIT,d4,a1,d0
	bsr	v_copie
.f:	SORTIE_L
.t:	lea	-72(a6),a0		; a2 = D x q (d6) + Cj
	move.l	a2,a1
	bsr	v_copie
	move.l	d6,d0
	move.l	a2,a0
	bsr	v_fois
	lea	-60(a6),a0
	move.l	a2,a1
	bra	v_plus
; d0.w = j, a0 = force, a1 = point (dans le repere de j), d1 = k : vitesses de rotation de j +=
; (point x force) / k, bornees a +-30.
p_tourner:
	ENTREE
	move.w	d0,d4
	move.l	d1,d5			; k
	move.l	a0,a2			; a
	move.l	a1,a3			; b
	lea	.axes(pc),a4
.ax:	move.w	(a4)+,d6		; tableau
	beq	.b
	move.w	(a4)+,d0		; u
	move.w	(a4)+,d1		; v
	move.l	(a3,d0.w),d0
	move.l	(a2,d1.w),d1
	bsr	m_fmul
	move.l	d0,d7
	move.w	(a4)+,d0		; w
	move.w	(a4)+,d1		; x
	move.l	(a3,d0.w),d0
	move.l	(a2,d1.w),d1
	bsr	m_fmul
	sub.l	d0,d7
	move.l	d7,d0
	move.l	d5,d1
	bsr	m_fdiv
	asr.l	#8,d0
	moveq	#0,d1
	move.w	d6,d1
	move.w	d4,d2
	add.w	d2,d2
	add.w	d2,d1
	add.w	d0,(a5,d1.l)
	bra	.ax
.b:	move.w	d4,d1
	add.w	d1,d1
	lea	O_TANGAGE(a5,d1.w),a0	; bornees (0x28cc1)
	bsr	.borne
	lea	O_LACET(a5,d1.w),a0
	bsr	.borne
	lea	O_ROULIS(a5,d1.w),a0
	bsr	.borne
	SORTIE
.borne:	cmp.w	#30,(a0)
	ble	.b1
	move.w	#30,(a0)
.b1:	cmp.w	#-30,(a0)
	bge	.b2
	move.w	#-30,(a0)
.b2:	rts
.axes:	dc.w	O_ROULIS,0,4,4,0	; roulis : b.x a.y - b.y a.x
	dc.w	O_LACET,0,8,8,0		; lacet : b.x a.z - b.z a.x
	dc.w	O_TANGAGE,8,4,4,8	; tangage : b.z a.y - b.y a.z
	dc.w	0
; d0.w = j, a0 = point, a1 = force (monde) : couple du choc (0x28ae9) ; type 12 : 0x2cfd7.
p_couple_choc:
	ENTREE_L 24
	move.w	d0,d4
	move.l	a0,a2
	move.l	a1,a0			; force dans le repere de j
	lea	-12(a6),a1
	move.w	d4,d0
	bsr	v_repere
	move.l	a2,a0			; point
	lea	-24(a6),a1
	move.w	d4,d0
	bsr	v_repere
	OW	O_INERTIE,d4,d0		; C9BA / (rayon x 0x123c)
	and.l	#$ffff,d0
	lsl.l	#8,d0
	move.l	d0,d5
	OW	O_RAYON,d4,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	#$123c,d1
	bsr	m_fmul
	move.l	d0,d1
	move.l	d5,d0
	bsr	m_fdiv
	move.l	d0,d1
	move.w	d4,d0
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	p_tourner
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bne	.f
	move.w	d4,d0
	bsr	F_2cfd7
.f:	SORTIE_L
; d0.w = j, a0 = point, a1 = force (monde) : impact (0x28802) : rotations += (point x force) /
; inertie ; vitesse += force x (0x16a - |point| hors axe) / (masse x 0x16a).
p_pousser_tourner:
	ENTREE_L 24
	move.w	d0,d4
	move.l	a0,a2
	move.l	a1,a0			; a : force dans le repere de j
	lea	-12(a6),a1
	move.w	d4,d0
	bsr	v_repere
	move.l	a2,a0			; b : point
	lea	-24(a6),a1
	move.w	d4,d0
	bsr	v_repere
	OW	O_INERTIE,d4,d0
	and.l	#$ffff,d0
	lsl.l	#8,d0
	OW	O_RAYON,d4,d1
	ext.l	d1
	asl.l	#8,d1
	bsr	m_fdiv
	move.l	d0,d1
	move.w	d4,d0
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	p_tourner
	OW	O_MASSE,d4,d1		; r1 = fmul(0x16a, masse << 8)
	and.l	#$ffff,d1
	lsl.l	#8,d1
	move.l	#$16a,d0
	bsr	m_fmul
	move.l	d0,d7
	OV	O_VIT,d4,a3,d0
	lea	.ax(pc),a4
	moveq	#3-1,d6
.c:	move.w	(a4)+,d0
	move.w	(a4)+,d1
	move.l	-24(a6,d0.w),d0
	move.l	-24(a6,d1.w),d1
	bsr	m_hypot
	move.l	#$16a,d1
	sub.l	d0,d1
	move.w	(a4)+,d0
	move.l	-12(a6,d0.w),d0
	bsr	m_fmul
	move.l	d7,d1
	bsr	m_fdiv
	add.l	d0,(a3)+
	dbra	d6,.c
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bne	.f
	move.w	d4,d0
	bsr	F_2cfd7
.f:	SORTIE_L
.ax:	dc.w	4,8,0,0,8,4,0,4,8
; d0.w = i : choc ; si le pilote ne tient pas, etat 8 (ebranle) pour 5 a 11 pas (0x2cfd7).
F_2cfd7:
	tst.w	d0
	beq	.r
	ENTREE
	move.w	d0,d4
	OW	O_ETAT,d4,d0
	cmp.w	#9,d0
	beq	.f
	move.w	d4,d0
	bsr	fiche
	move.w	$20(a0),d5
	add.w	$22(a0),d5
	add.w	$24(a0),d5		; d
	move.w	d4,d1
	add.w	d1,d1
	moveq	#0,d6
	lea	O_TANGAGE(a5,d1.w),a0
	bsr	.abs
	lea	O_LACET(a5,d1.w),a0
	bsr	.abs
	lea	O_ROULIS(a5,d1.w),a0
	bsr	.abs
	move.w	d6,d1
	ext.l	d1
	divs.w	d5,d1
	move.w	d4,d0
	bsr	F_46036
	tst.w	d0
	bne	.f
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_4588f
	moveq	#6,d0
	bsr	m_hasard
	addq.w	#5,d0
	OWS	O_BB8E,d4,d0,d1
.f:	SORTIE
.r:	rts
.abs:	move.w	(a0),d0
	bpl	.a1
	neg.w	d0
.a1:	add.w	d0,d6
	rts
; d0.w = i, d1.w = x -> d0 = 1 si la tenue du pilote depasse hasard(min(8, x)) (0x46036).
F_46036:
	movem.l	d4-d5,-(sp)
	move.w	d1,d5
	bsr	o_tenue
	move.w	d0,d4
	moveq	#8,d0
	cmp.w	d5,d0
	ble	.a
	move.w	d5,d0
.a:	bsr	m_hasard
	cmp.w	d0,d4
	sgt	d0
	and.l	#1,d0
	movem.l	(sp)+,d4-d5
	rts

; --- duree de vie, explosions (112A, 1135) -------------------------------------------------------
F_2acd2:				; d0.w = s -> minuteur BB8E decompte jusqu'a -1
	add.w	d0,d0
	cmp.w	#-1,O_BB8E(a5,d0.w)
	beq	.a
	subq.w	#1,O_BB8E(a5,d0.w)
.a:	move.w	O_BB8E(a5,d0.w),d0
	ext.l	d0
	rts
F_286b8:				; -> d0 = premier objet libre parmi 10-60 (hors ecran), ou -1
	moveq	#10,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	tst.w	O_TYPE(a5,d1.w)
	bne	.n
	move.w	#SANS_ECRAN,O_ECRAN_X(a5,d1.w)
	rts
.n:	addq.w	#1,d0
	cmp.w	#61,d0
	blt	.s
	moveq	#-1,d0
	rts
F_2e647:				; d0.w = s -> tireur d'origine (en remontant C30E)
.s:	cmp.w	#-1,d0
	beq	.f
	move.b	O_TIREUR(a5,d0.w),d1
	ext.w	d1
	cmp.w	d0,d1
	beq	.f
	cmp.w	#-1,d1
	beq	.f
	move.w	d1,d0
	bra	.s
.f:	ext.l	d0
	rts
F_2e008:				; plus d'ami en vol : vague suivante
	cmp.w	#-1,$660b(a5)
	beq	.f
	moveq	#0,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#12,O_TYPE(a5,d1.w)
	bne	.n
	cmp.w	#1,O_EQUIPE(a5,d1.w)
	beq	.f
.n:	addq.w	#1,d0
	cmp.w	#10,d0
	blt	.s
	bra	F_312dd
.f:	rts
; d0.w = s, d1.w = puissance : souffle de l'explosion s sur les vaisseaux 0-9 (0x2e67f).
F_2e67f:
	ENTREE_L 12
	move.w	d0,d4
	move.w	d1,d5
	moveq	#0,d6			; v
.v:	cmp.w	d4,d6
	beq	.n
	OW	O_TYPE,d6,d0
	cmp.w	#12,d0
	blt	.n
	OV	O_POS,d6,a0,d0		; d = pos(v) - pos(s)
	lea	-12(a6),a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_moins
	lea	-12(a6),a0
	bsr	m_long
	bsr	en_mot
	OW	O_RAYON,d6,d1
	sub.w	d1,d0
	bpl	.d
	moveq	#0,d0			; di
.d:	cmp.w	#1000,d0
	bgt	.n
	moveq	#40,d1
	cmp.w	#750,d0
	bgt	.k
	moveq	#30,d1
	cmp.w	#500,d0
	bgt	.k
	move.w	d0,d2
	lea	.interp(pc),a0
	bsr	F_46435
	move.w	d0,d1
.k:	move.w	d5,d0			; deg = (puissance / k) / k
	ext.l	d0
	divs.w	d1,d0
	ext.l	d0
	divs.w	d1,d0
	tst.w	d6
	bne	.d1
	mulu.w	#3,d0
	asr.w	#2,d0
	cmp.w	#1,d0
	bge	.d1
	moveq	#1,d0
.d1:	cmp.w	#1,d0
	ble	.n
	move.w	d0,d7			; deg
	lea	-12(a6),a0		; poussee : d normalise x (deg << 8) / masse
	bsr	m_norm
	lea	-12(sp),sp
	lea	-12(a6),a0
	move.l	sp,a1
	bsr	v_copie
	move.w	d7,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	sp,a0
	bsr	v_fois
	OW	O_MASSE,d6,d0
	and.l	#$ffff,d0
	lsl.l	#8,d0
	move.l	sp,a0
	bsr	v_div
	move.l	sp,a0
	OV	O_VIT,d6,a1,d0
	bsr	v_plus
	lea	12(sp),sp
	move.w	d4,d0
	bsr	F_2e647
	move.w	d7,d2
	cmp.w	#100,d2
	ble	.m
	moveq	#100,d2
.m:	move.w	d6,d1
	lea	-12(a6),a0
	bsr	p_degats
.n:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.v
	SORTIE_L
.interp:
	dc.w	0,500,8,25
; d0.w = s -> d0 = s : debut de l'explosion d'un projectile (classe 0x30 ou 0x32, souffle,
; bruitage) ; vaisseaux : explosion 0x2e449 (0x2e449).
F_2e449:
	ENTREE
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.a
	move.w	d4,d0
	bsr	p_explosion_vaisseau
	bra	.f
.a:	moveq	#$32,d1
	cmp.w	#$1b,O_CLASSE(a5,d7.w)
	beq	.a1
	cmp.w	#9,O_TYPE(a5,d7.w)
	bne	.a2
.a1:	moveq	#$30,d1
.a2:	OB	O_TIREUR,d4,d2
	move.w	d4,d0
	bsr	F_2cacc
	cmp.w	#9,O_TYPE(a5,d7.w)
	bne	.b
	move.w	#$380,O_TAILLE(a5,d7.w)
.b:	move.w	d4,d0
	bsr	fiche
	move.w	$12(a0),d1
	move.w	d4,d0
	bsr	F_2e67f
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	beq	.c
	moveq	#4,d0
	move.w	d4,d1
	moveq	#10,d2
	bsr	F_84b2
.c:	move.w	d4,d0
.f:	ext.l	d0
	SORTIE
; d0.w = src, d1.w = s -> d0 = 1 si s est detruit par src (0x2e7c5).
F_2e7c5:
	ENTREE
	move.w	d0,d4			; src
	move.w	d1,d5			; s
	move.w	d5,d7
	add.w	d7,d7
	cmp.w	#10,d5
	bge	.b
	OB	O_D1A2,d5,d6		; p
	cmp.w	#-1,d6
	beq	.b
	cmp.w	#8,d6
	beq	.b
	cmp.w	#8,d6
	ble	.h
	move.w	d6,d0
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d10
	tst.w	d0
	beq	.h
	move.w	d6,d0			; pilote nomme : il s'echappe (une fois)
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d2b
	move.b	#-25,O_AGR(a5,d5.w)
	move.w	d5,d0
	moveq	#$15,d1
	bsr	F_45841
	move.b	O_D22C(a5,d5.w),d0
	ext.w	d0
	ext.l	d0
	divs.w	#2,d0
	move.b	d0,O_D22C(a5,d5.w)
	move.w	d5,d0
	moveq	#6,d1
	bsr	F_24410
	bra	.non
.h:	moveq	#1,d0
	bsr	m_hasard
	tst.w	d0
	beq	.non
.b:	cmp.w	#9,O_ETAT(a5,d7.w)
	bne	.c
	cmp.w	#12,O_TYPE(a5,d7.w)
	bge	.non
.c:	tst.w	d5
	bne	.d
	tst.w	$ba(a5)
	beq	.non
	move.w	#1,$9e2c(a5)
	move.w	#4,$ae(a5)
	bra	.oui
.d:	cmp.w	$6626(a5),d5
	bne	.e
	move.w	#-1,$6626(a5)
.e:	move.w	d4,d0
	bsr	F_2e647
	cmp.w	#-1,d0
	beq	.g
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.g
	move.w	d5,d1
	bsr	F_2e30a
.g:	move.w	d5,d0
	bsr	F_2e449
.oui:	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	SORTIE
; d0.w = s : mort du vaisseau s : 7 debris animes et 8 eclats autour de lui (0x2e03b).
F_2e03b:
	ENTREE
	move.w	d0,d4
	bsr	F_286e6
	bsr	F_2e008
	moveq	#3,d0
	bsr	m_hasard
	mulu.w	#$e,d0
	move.w	d0,d6			; serie
	moveq	#0,d7
.dbr:	bsr	F_286b8
	move.w	d0,d5			; k
	cmp.w	#-1,d5
	beq	.ecl
	move.w	d7,d1
	add.w	d1,d1
	add.w	d6,d1
	move.w	$d1c(a5,d1.w),d1
	moveq	#-1,d2
	move.w	d5,d0
	bsr	F_2cacc
	OWS	O_BB8E,d5,#$28,d0
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_projeter_debris
	addq.w	#1,d7
	cmp.w	#7,d7
	blt	.dbr
.ecl:	moveq	#0,d7
.e:	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	p_projeter_debris
	moveq	#3,d0
	bsr	m_hasard
	add.w	#16,d0
	move.w	d5,d1
	add.w	d1,d1
	move.w	d0,O_BEB2(a5,d1.w)
	move.w	#4,O_TYPE(a5,d1.w)
	move.w	#$3c,O_CLASSE(a5,d1.w)
	move.w	#$28,O_BB8E(a5,d1.w)
	addq.w	#1,d7
	cmp.w	#8,d7
	blt	.e
.f:	SORTIE
; d0.w = s, d1.w = k : k autour de s, vitesse au hasard + celle de s / 2.
p_projeter_debris:
	movem.l	d4-d5/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	moveq	#50,d0
	move.l	sp,a0
	bsr	vecteur_hasard
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	bsr	v_copie
	move.l	sp,a0
	OV	O_POS,d5,a1,d0
	bsr	v_plus
	OV	O_VIT,d5,a2,d0
	moveq	#25,d0
	move.l	a2,a0
	bsr	vecteur_hasard
	OV	O_VIT,d4,a0,d0
	move.l	sp,a1
	bsr	v_copie
	move.l	sp,a0
	move.l	#$200,d0
	bsr	v_div
	move.l	sp,a0
	move.l	a2,a1
	bsr	v_plus
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; Duree de vie, a chaque pas, des objets 0-60 selon leur type (minuteur BB8E) (0x2acf9).
F_2acf9:
	ENTREE
	moveq	#0,d4			; s
.s:	move.w	d4,d7
	add.w	d7,d7
	move.w	O_TYPE(a5,d7.w),d0
	cmp.w	#13,d0			; (types 4, 6, 7, 8, 10 a 13 seulement : les autres, cases
	bhi	.n			;  vides comprises, ne font rien)
	move.w	#%0011110111010000,d1
	btst	d0,d1
	beq	.n
	cmp.w	#4,d0
	bne	.t6
	cmp.w	#$3c,O_CLASSE(a5,d7.w)
	bne	.n
	move.w	d4,d0
	bsr	F_2acd2
	bra	.t6b
.t6:	cmp.w	#6,d0
	bne	.t7
	move.w	d4,d0
	bsr	F_2acd2
.t6b:	cmp.w	#-1,d0
	bne	.n
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	bne	.n
	bra	.fin
.t7:	cmp.w	#7,d0
	bne	.t8
	move.w	O_CLASSE(a5,d7.w),d0
	cmp.w	#$1b,d0
	beq	.fin
	cmp.w	#$37,d0
	bne	.n
.fin:	move.w	d4,d0
	bsr	F_286e6
	bra	.n
.t8:	cmp.w	#8,d0
	bne	.t10
	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	bne	.n
	cmp.w	#$1b,O_CLASSE(a5,d7.w)
	bne	.fin
	OB	O_TIREUR,d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra	.n
.t10:	cmp.w	#10,d0
	bne	.t11
	tst.b	O_AE75(a5,d4.w)
	ble	.t10b
	subq.b	#1,O_AE75(a5,d4.w)
.t10b:	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	bne	.n
.expl:	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra	.n
.t11:	cmp.w	#11,d0
	bne	.t12
	clr.b	O_C458(a5,d4.w)
	tst.b	O_AE75(a5,d4.w)
	ble	.t11b
	subq.b	#1,O_AE75(a5,d4.w)
.t11b:	cmp.w	#1,O_C364(a5,d7.w)
	bne	.t11c
	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	bgt	.n
	move.w	#4,O_C364(a5,d7.w)
	move.w	d4,d0
	bsr	fiche
	move.w	$e(a0),O_BB8E(a5,d7.w)	; (mot bas du mot long +0xC)
	cmp.w	#$1c,O_CLASSE(a5,d7.w)
	bne	.n
	OV	O_VIT,d4,a0,d0
	OV	O_AVANT,d4,a1,d0
	move.l	a0,a2
	bsr	p_projeter
	bra	.n
.t11c:	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	ble	.expl
	bra	.n
.t12:	cmp.w	#12,d0
	beq	.v
	cmp.w	#13,d0
	bne	.n
.v:	clr.b	O_C458(a5,d4.w)		; vaisseaux
	move.w	d4,d0
	bsr	F_2acd2
	tst.w	d0
	ble	.v0
	cmp.w	#1,O_MANOEUVRE(a5,d7.w)
	bne	.v1
	lsr.w	O_TAILLE(a5,d7.w)
.v1:	cmp.w	#9,O_ETAT(a5,d7.w)
	bne	.v8
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.v8
	NONMOD	40
.v0:	tst.w	O_BB8E(a5,d7.w)
	bne	.v8
	cmp.w	#9,O_ETAT(a5,d7.w)
	bne	.vm
	cmp.w	#-1,G_AILIER(a5)
	beq	.vd
	tst.b	O_CA3C(a5,d4.w)
	bne	.vd
	cmp.w	#1,O_EQUIPE(a5,d7.w)
	bne	.vd
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#10,d0
	bge	.vd
	move.w	G_AILIER(a5),d0
	moveq	#6,d1
	bsr	F_24410
.vd:	move.w	d4,d0
	bsr	F_2e03b
	bra	.n
.vm:	move.w	O_MANOEUVRE(a5,d7.w),d0
	bne	.vm1
	cmp.w	#7,O_C364(a5,d7.w)
	beq	.v8
	OB	O_TIREUR,d4,d0
	cmp.w	d4,d0
	beq	.vm0
	move.w	d4,d0
	bsr	F_286e6
	bra	.v8
.vm0:	OB	O_C8AE,d4,d1
	moveq	#-1,d2
	move.w	d4,d0
	bsr	F_2cacc
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_45841
	bra	.v8
.vm1:	cmp.w	#1,d0
	bne	.v8
	cmp.w	#2,O_EQUIPE(a5,d7.w)
	beq	.v8
	move.w	O_FICHE(a5,d7.w),d0
	muls.w	#$2a,d0
	move.b	#2,$6ea6(a5,d0.l)
	move.w	d4,d0
	bsr	F_286e6
.v8:	cmp.w	#8,O_CLASSE(a5,d7.w)
	bne	.n
	tst.w	$b8(a5)
	beq	.n
	tst.b	$c9c(a5)
	beq	.n
	moveq	#0,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.n
	moveq	#0,d0
	move.w	d4,d1
	bsr	F_27ead
	cmp.w	#700,G_DIST(a5)
	bge	.n
	cmp.w	#75,G_COS_I(a5)
	ble	.n
	cmp.w	#70,G_COS_J(a5)
	ble	.n
	move.w	d4,$662e(a5)
	move.w	#1,$ae(a5)
.n:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.s
	SORTIE

; --- degats (1135) ---------------------------------------------------------------------------------
; d0.w = src, d1.w = tgt, d2.w = deg, a0 = direction (de tgt vers src, normalisee) -> d0 (0x2d349) :
; type 11 : compteur C17A ; vaisseaux : bouclier avant / arriere, blindage, puis systemes.
p_degats:
	ENTREE
	move.w	d0,d4			; src
	move.w	d1,d5			; tgt
	move.w	d2,d6			; deg
	move.l	a0,a2			; d
	move.w	d5,d7
	add.w	d7,d7
	tst.w	$ba(a5)
	bne	.a
	tst.w	d5
	beq	.zero
.a:	tst.w	d6
	beq	.zero
	cmp.w	#9,O_ETAT(a5,d7.w)
	beq	.zero
	cmp.w	#11,O_TYPE(a5,d7.w)
	blt	.zero
	bgt	.v			; (type 11 :)
	add.w	d6,O_C17A(a5,d7.w)
	move.w	d5,d0
	bsr	fiche
	move.w	$10(a0),d0		; limite
	cmp.w	#-1,d0
	beq	.zero
	cmp.w	O_C17A(a5,d7.w),d0
	bgt	.c17
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.f
.c17:	move.w	O_C17A(a5,d7.w),d0
	bra	.f
.v:	tst.w	d5
	bne	.b
	bsr	F_5537
.b:	cmp.w	#-1,d4
	beq	.c
	cmp.w	G_AILIER(a5),d5
	bne	.c
	tst.b	O_TIREUR(a5,d4.w)
	bne	.c
	move.w	d5,d0			; l'ailier touche par le joueur
	moveq	#10,d1
	bsr	F_24410
.c:	moveq	#0,d3			; tir
	cmp.w	#-1,d4
	beq	.c1
	OW	O_TYPE,d4,d0
	cmp.w	#8,d0
	bne	.c1
	moveq	#1,d3
.c1:	move.w	d3,-(sp)
	move.l	a2,a0			; bouclier avant / arriere
	OV	O_AVANT,d5,a1,d0
	bsr	m_scal
	move.w	d5,d1
	add.w	d1,d1
	add.w	d1,d1
	tst.l	d0
	ble	.c2
	addq.w	#2,d1
.c2:	lea	O_C430(a5,d1.w),a3
	sub.w	(a3),d6
	tst.w	d6
	bgt	.d
	neg.w	d6
	move.w	d6,(a3)
	tst.w	(sp)+
	beq	.zero
	moveq	#$a,d0
	moveq	#10,d2
	tst.w	d5
	beq	.c3
	moveq	#1,d2
.c3:	move.w	d5,d1
	bsr	F_84b2
	bra	.zero
.d:	clr.w	(a3)
	tst.w	(sp)+
	beq	.d1
	moveq	#9,d0
	moveq	#10,d2
	tst.w	d5
	beq	.d0
	moveq	#2,d2
.d0:	move.w	d5,d1
	bsr	F_84b2
.d1:	move.l	a2,a0			; blindage : avant / arriere, ou gauche / droite
	OV	O_DROITE,d5,a1,d0
	bsr	m_scal
	move.l	a2,a0
	OV	O_AVANT,d5,a1,d1
	movem.l	d0,-(sp)
	bsr	m_scal
	moveq	#0,d3			; (apres m_scal, qui detruit d3)
	tst.l	d0
	ble	.d2
	moveq	#1,d3
.d2:	movem.l	(sp)+,d0
	cmp.l	#$b5,d0
	ble	.d3
	moveq	#3,d3
	bra	.d4
.d3:	cmp.l	#-$b5,d0
	bge	.d4
	moveq	#2,d3
.d4:	move.w	d3,-(sp)		; k
	move.w	d5,d1
	lsl.w	#3,d1
	add.w	d3,d1
	add.w	d3,d1
	lea	O_C85E(a5,d1.w),a3
	sub.w	(a3),d6
	tst.w	d6
	bgt	.e
	neg.w	d6
	move.w	d6,(a3)
	addq.l	#2,sp
	bra	.zero
.e:	clr.w	(a3)
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	beq	.g
	cmp.w	#13,O_TYPE(a5,d7.w)
	beq	.g
	moveq	#1,d0
	bsr	m_hasard
	tst.w	d0
	bne	.g
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_2df6d
.g:	moveq	#$63,d0			; une fois sur 100 : destruction directe
	bsr	m_hasard
	tst.w	d0
	bne	.sys
	addq.l	#2,sp
	tst.w	d4
	beq	.g1
	cmp.w	G_AILIER(a5),d4
	beq	.g1
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	beq	.g3
.g1:	cmp.w	#-1,d4			; (valeur non initialisee : sans effet sans ailier)
	beq	.zero
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	blt	.zero
	cmp.w	#-1,G_AILIER(a5)
	beq	.zero
	NONMOD	50
.g3:	OW	O_EQUIPE,d4,d0
	cmp.w	#1,d0
	bne	.g4
	move.w	d4,d0
	moveq	#6,d1
	bsr	F_24410
.g4:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.r
.sys:	move.w	(sp)+,d3
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_2d78b
.r:	cmp.w	#1,d0
	bne	.f
	move.w	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2d2b8
	move.w	d6,d0
	bra	.f
.zero:	moveq	#0,d0
.f:	ext.l	d0
	SORTIE
F_5537:					; secousse de l'ecran du joueur
	cmp.w	#3,$6624(a5)
	bgt	.f
	move.w	#$30,$9efc(a5)
.f:	rts
; d0.w = src, d1.w = n : n debris autour de src (classes DGROUP:D54).
F_2df6d:
	ENTREE
	move.w	d0,d4
	move.w	d1,d6
	bra	.s
.k:	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.f
	moveq	#2,d0
	bsr	m_hasard
	add.w	d0,d0
	move.w	$d54(a5,d0.w),d1
	moveq	#-1,d2
	move.w	d5,d0
	bsr	F_2cacc
	OWS	O_BB8E,d5,#$28,d0
	OV	O_POS,d5,a2,d0
	moveq	#10,d0
	move.l	a2,a0
	bsr	vecteur_hasard
	OV	O_POS,d4,a0,d0
	move.l	a2,a1
	bsr	v_plus
	OV	O_VIT,d5,a0,d0
	moveq	#6,d0
	bsr	vecteur_hasard
.s:	dbra	d6,.k
.f:	SORTIE
; d0.w = src, d1.w = tgt : messages radio d'une victoire (ailier).
F_2d2b8:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	blt	.f
	move.w	G_AILIER(a5),d6		; a
	OB	O_TIREUR,d4,d2		; tireur de src
	cmp.w	#-1,d6
	beq	.b
	cmp.w	d6,d2
	bne	.b
	cmp.w	d6,d4
	beq	.b
	OW	O_EQUIPE,d5,d0
	cmp.w	#1,d0
	bne	.b
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#50,d0
	bge	.f
	OW	O_ETAT,d4,d0
	cmp.w	#9,d0
	beq	.f
	move.w	d6,d0
	moveq	#5,d1
	bsr	F_24410
	bra	.f
.b:	OW	O_EQUIPE,d2,d0
	cmp.w	#-1,d2			; (equipe de l'objet -1 : mot haut de l'energie du
	bne	.b1			; vaisseau 9, mot long en ordre 68000)
	move.w	O_ENERGIE+4*9(a5),d0
.b1:	cmp.w	#1,d0
	bne	.f
	cmp.w	d6,d5
	bne	.f
	move.w	d2,d0
	moveq	#5,d1
	bsr	F_24410
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = i : vitesse maximale selon l'energie et les degats moteur (0x26b0d).
F_26b0d:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_VMAX,d4,d5		; v0
	OL	O_ENERGIE,d4,d0
	tst.l	d0
	bgt	.a
	moveq	#5,d0
	bra	.b
.a:	move.w	d4,d0
	bsr	F_26ad0
	move.b	O_C3A0(a5,d4.w),d2
	ext.w	d2
	moveq	#4,d1
	sub.w	d2,d1
	muls.w	d1,d0
	asr.w	#2,d0
.b:	OWS	O_VMAX,d4,d0,d1
	cmp.w	d5,d0
	beq	.f
	move.w	d4,d0
	moveq	#0,d1
	bsr	o_consigne
.f:	movem.l	(sp)+,d4-d5
	rts
F_26b7d:				; d0.w = i, d1.w = v : energie - v
	ext.l	d1
	add.w	d0,d0
	add.w	d0,d0
	sub.l	d1,O_ENERGIE(a5,d0.w)
	rts
F_26ba5:				; d0.w = i, d1.w = a, d2.w = b : degats moteur + a, bornes [0, b]
	move.b	O_C3A0(a5,d0.w),d3
	ext.w	d3
	add.w	d1,d3
	cmp.w	d2,d3
	ble	.a
	move.w	d2,d3
.a:	tst.w	d3
	bge	.b
	moveq	#0,d3
.b:	move.b	d3,O_C3A0(a5,d0.w)
	bra	F_26b0d
; d0.w = i -> d0 = pilote blesse (octet C8B8 - 1 ; 0 : joueur hors de combat, -1) (0x2d5f5).
F_2d5f5:
	move.l	d4,-(sp)
	move.w	d0,d4
	tst.b	O_C8B8(a5,d4.w)
	ble	.r
	subq.b	#1,O_C8B8(a5,d4.w)
	bne	.e
	tst.w	d4
	bne	.r
	tst.w	$ba(a5)
	beq	.m
	move.w	#4,$ae(a5)
.m:	moveq	#-1,d0
	bra	.f
.e:	move.w	d4,d0
	moveq	#9,d1
	bsr	F_46036
	tst.w	d0
	bne	.r
	tst.w	d4
	beq	.r
	moveq	#20,d0
	bsr	m_hasard
	add.w	#30,d0
	OWS	O_BB8E,d4,d0,d1
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_4588f
.r:	move.b	O_C8B8(a5,d4.w),d0
	ext.w	d0
.f:	ext.l	d0
	move.l	(sp)+,d4
	rts
; d0.w = src, d1.w = tgt, d2.w = deg, d3.w = k (cote) -> d0 : degats aux systemes d'un vaisseau
; (0x2d78b).
F_2d78b:
	tst.w	d1
	bne	.e
	move.w	d2,d1
	move.w	d3,d2
	bra	F_2db23
.e:	ENTREE
	move.w	d0,d4			; src
	move.w	d1,d5			; tgt
	move.w	d3,a4			; k
	move.w	d5,d7
	add.w	d7,d7
	move.w	d2,d6
	move.w	d5,d0
	bsr	fiche
	move.w	$10(a0),a3		; lim
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.a
	NONMOD	51
.a:	cmp.b	#-1,O_D1A2(a5,d5.w)
	beq	.b
	ext.l	d6			; pilote nomme : 3 ou 4 coups au plus
	divs.w	#40,d6
	cmp.w	#1,d6
	bge	.a1
	moveq	#1,d6
.a1:	moveq	#4,d0
	moveq	#3,d1
	bsr	F_ae23
	cmp.w	d6,d0
	bge	.c
	move.w	d0,d6
	bra	.c
.b:	ext.l	d6
	divs.w	#6,d6
	cmp.w	#1,d6
	bge	.c
	moveq	#1,d6
.c:	add.w	d6,O_C17A(a5,d7.w)	; d6 = di
.l:	tst.w	d6
	ble	.zero
	cmp.w	#1,d6
	bne	.h
	cmp.b	#-1,O_D1A2(a5,d5.w)
	beq	.h
	moveq	#4,d0
	bra	.r
.h:	moveq	#9,d0
	bsr	m_hasard
.r:	tst.w	d0
	bne	.r1
	move.w	d5,d0			; 0 : pilote blesse
	bsr	F_2d5f5
	subq.w	#1,d6
	bra	.l
.r1:	cmp.w	#1,d0
	bne	.r2
	cmp.w	#1,a4			; 1 : moteur
	bne	.l
	subq.w	#1,d6
	move.w	d5,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_26ba5
	bra	.l
.r2:	cmp.w	#2,d0
	bne	.r3
	cmp.w	#1,a4			; 2 : destruction (arriere)
	bne	.l
	bra	.det
.r3:	cmp.w	#3,d0
	bne	.r4
	move.w	d5,d0			; 3 : boucliers vides
	add.w	d0,d0
	add.w	d0,d0
	clr.l	$c988(a5,d0.w)
	clr.l	O_C430(a5,d0.w)
	bra	.l
.r4:	cmp.w	#4,d0
	bne	.r5
	subq.w	#1,d6			; 4 : structure
	addq.b	#1,O_D22C(a5,d5.w)
	move.b	O_D22C(a5,d5.w),d0
	ext.w	d0
	cmp.w	a3,d0
	bgt	.det
	bra	.l
.r5:	cmp.w	#5,d0
	bne	.r6
	cmp.w	#0,a4			; 5 : arme perdue
	bne	.l
	move.w	d5,d0
	muls.w	#$33,d0
	move.b	O_ARMES(a5,d0.l),d0
	ext.w	d0
	ble	.l
	subq.w	#1,d0
	bsr	m_hasard
	ext.w	d0			; (octet)
	ext.w	d0
	move.b	d0,d1
	ext.w	d1
	move.w	d5,d0
	bsr	F_2c9c0
	subq.w	#1,d6
	bra	.l
.r6:	cmp.w	#6,d0
	bne	.r7
	cmp.w	#0,a4			; 6 : BD0E
	bne	.l
	cmp.b	#5,O_BD0E(a5,d5.w)
	bge	.l
	subq.w	#1,d6
	addq.b	#1,O_BD0E(a5,d5.w)
	bra	.l
.r7:	cmp.w	#7,d0
	bne	.r8
	cmp.w	#1,a4			; 7 : energie
	bne	.l
	subq.w	#1,d6
	move.w	d5,d0
	bsr	fiche
	move.l	$c(a0),d1
	divs.l	#4,d1
	move.w	d5,d0
	bsr	F_26b7d
	moveq	#1,d0
	bsr	m_hasard
	tst.w	d0
	bne	.det
	OL	O_ENERGIE,d5,d0
	tst.l	d0
	bmi	.det
	bra	.l
.r8:	cmp.w	#8,d0
	bne	.l
	cmp.w	#0,a4			; 8 : BFD6
	bne	.l
	cmp.b	#-1,O_BFD6(a5,d5.w)
	beq	.l
	subq.w	#1,d6
	move.b	#-1,O_BFD6(a5,d5.w)
	bra	.l
.det:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.f
.zero:	moveq	#0,d0
.f:	ext.l	d0
	SORTIE
PANNES	equ	$D24C			; octets : niveau de panne des systemes du joueur
F_222c0:				; d0.w = systeme -> 1 si la panne est visible (hasard < niveau^2)
	move.l	d4,-(sp)
	move.w	d0,d4
	moveq	#0,d0
	moveq	#15,d1
	bsr	F_ae23
	move.b	PANNES(a5,d4.w),d1
	ext.w	d1
	muls.w	d1,d1
	cmp.w	d1,d0
	scs	d0
	and.l	#1,d0
	move.l	(sp)+,d4
	rts
; d0.w = systeme, d1.w = plus, d2.w = maximum (octets) -> d0 = niveau de panne (0x2238c).
F_2238c:
	move.l	d4,-(sp)
	ext.w	d0
	move.w	d0,d4
	ext.w	d1
	ext.w	d2
	move.b	PANNES(a5,d4.w),d3
	ext.w	d3
	add.w	d1,d3
	cmp.w	d2,d3
	ble	.a
	move.w	d2,d3
.a:	move.b	d3,PANNES(a5,d4.w)
	move.w	d4,d0
	bsr	F_222c0
	tst.w	d0
	beq	.b
	cmp.w	#3,d4
	bne	.b
	move.l	#$222fa,d0
	bsr	appel_affichage
	move.l	#$222fa,d0
	bsr	appel_affichage
.b:	moveq	#0,d0
	bsr	F_22029
	cmp.w	#2,d0
	beq	.c
	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne	.d
.c:	move.l	#$2232d,d0
	bsr	appel_affichage
.d:	move.b	PANNES(a5,d4.w),d0
	ext.w	d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
F_2daa3:				; d0.w = i : boucliers maximaux diminues
	move.w	d0,d2
	bsr	fiche
	add.w	d2,d2
	add.w	d2,d2
	lea	$c988(a5,d2.w),a1
	move.w	$5b(a0),d0
	asr.w	#2,d0
	move.w	(a1),d1
	sub.w	d0,d1
	bpl	.a
	moveq	#0,d1
.a:	move.w	d1,(a1)
	move.w	$5d(a0),d0
	asr.w	#2,d0
	sub.w	d0,d1
	bpl	.b
	moveq	#0,d1
.b:	move.w	d1,2(a1)
	rts
; d0.w = src, d1.w = deg, d2.w = k -> d0 : degats aux systemes du joueur (0x2db23).
F_2db23:
	ENTREE
	move.w	d0,d4			; src
	move.w	d1,d6
	move.w	d2,a4			; k
	OW	O_TYPE,d4,d0		; zone, coups
	cmp.w	#8,d0
	bne	.z1
	moveq	#0,d5
	cmp.w	#1,a4
	bne	.z0
	moveq	#2,d5
.z0:	asr.w	#4,d6
	bra	.z
.z1:	cmp.w	#9,d0
	beq	.z2
	cmp.w	#12,d0
	blt	.z3
.z2:	moveq	#4,d5
	asr.w	#7,d6
	bra	.z
.z3:	moveq	#1,d5
	cmp.w	#1,a4
	bne	.z4
	moveq	#3,d5
.z4:	asr.w	#5,d6
.z:	cmp.w	#1,d6
	bge	.z5
	moveq	#1,d6			; si
.z5:	moveq	#10,d0
	bsr	m_hasard
	move.b	d0,d7
	ext.w	d7			; tirage
	add.w	d6,O_C17A(a5)
	cmp.w	#1,d6
	ble	.l
	moveq	#3,d0			; (choix de la voix)
	bsr	m_hasard
	move.l	#$247fe,d0
	bsr	appel_affichage
.l:	tst.w	d6
	ble	.zero
	subq.w	#1,d6
	moveq	#9,d0
	bsr	m_hasard
	add.w	d0,d0
	move.w	d5,d1
	mulu.w	#$14,d1
	add.w	d1,d0
	move.b	$cb8(a5,d0.w),d0
	ext.w	d0
	bne	.r1
	cmp.w	#4,d7			; 0 : pilote, ou pannes 7, 6
	bge	.r0a
	moveq	#0,d0
	bsr	F_2d5f5
	bra	.l
.r0a:	cmp.w	#7,d7
	bge	.r0b
	moveq	#7,d0
	moveq	#2,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.r0b:	moveq	#6,d0
	moveq	#4,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.r1:	cmp.w	#1,d0
	bne	.r2
	cmp.w	#1,a4			; 1 : moteur
	beq	.r1a
	addq.w	#1,d6
	bra	.l
.r1a:	moveq	#0,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_2238c
	moveq	#0,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_26ba5
	bra	.l
.r2:	cmp.w	#2,d0
	bne	.r3
	cmp.w	#1,a4			; 2 : destruction (arriere)
	beq	.r2a
	addq.w	#1,d6
	bra	.l
.r2a:	moveq	#3,d0
	bsr	m_hasard
	tst.w	d0
	beq	.det
	moveq	#1,d0
	moveq	#1,d1
	moveq	#4,d2
	bsr	F_2238c
	cmp.w	#4,d0
	beq	.det
	bra	.l
.r3:	cmp.w	#3,d0
	bne	.r4
	cmp.w	#9,d7			; 3 : boucliers
	bge	.r3a
	moveq	#2,d0
	moveq	#1,d1
	moveq	#4,d2
	bsr	F_2238c
	moveq	#0,d0
	bsr	F_2daa3
	bra	.l
.r3a:	moveq	#8,d0
	moveq	#2,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.r4:	cmp.w	#4,d0
	bne	.r5
	addq.b	#1,O_D22C(a5)		; 4 : structure
	cmp.b	#1,O_D22C(a5)
	bne	.r4a
	moveq	#0,d0
	bsr	F_2d5f5
	subq.w	#1,d6
	bra	.l
.r4a:	move.w	O_CLASSE(a5),d0
	bsr	fiche_classe
	move.b	O_D22C(a5),d0
	ext.w	d0
	cmp.w	$10(a0),d0
	bgt	.det
	bra	.l
.r5:	cmp.w	#5,d0
	bne	.r6
	cmp.w	#0,a4			; 5 : arme perdue
	beq	.r5a
	addq.w	#1,d6
	bra	.l
.r5a:	move.b	O_ARMES(a5),d0
	ext.w	d0
	ble	.l
	subq.w	#1,d0
	bsr	m_hasard
	move.b	d0,d1
	ext.w	d1
	moveq	#0,d0
	bsr	F_2c9c0
	move.l	#$2232d,d0
	bsr	appel_affichage
	bra	.l
.r6:	cmp.w	#6,d0
	bne	.r7
	cmp.w	#0,a4			; 6 : BD0E
	beq	.r6a
	addq.w	#1,d6
	bra	.l
.r6a:	cmp.b	#5,O_BD0E(a5)
	bge	.l
	addq.b	#1,O_BD0E(a5)
	moveq	#3,d0
	moveq	#1,d1
	moveq	#3,d2
	bsr	F_2238c
	bra	.l
.r7:	cmp.w	#7,d0
	bne	.r8
	move.w	O_CLASSE(a5),d0		; 7 : energie
	bsr	fiche_classe
	move.l	$c(a0),d1
	divs.l	#4,d1
	moveq	#0,d0
	bsr	F_26b7d
	moveq	#1,d0
	bsr	m_hasard
	tst.w	d0
	bne	.det
	tst.l	O_ENERGIE(a5)
	bmi	.det
	move.l	#$2232d,d0
	bsr	appel_affichage
	bra	.l
.r8:	cmp.w	#8,d0
	bne	.l
	cmp.w	#0,a4			; 8 : pannes 4, 5
	beq	.r8a
	addq.w	#1,d6
	bra	.l
.r8a:	cmp.w	#7,d7
	bge	.r8b
	moveq	#4,d0
	moveq	#2,d1
	moveq	#3,d2
	bsr	F_2238c
	cmp.b	#4,$d250(a5)
	blt	.l
	move.b	#-1,O_BFD6(a5)
	bra	.l
.r8b:	moveq	#5,d0
	moveq	#4,d1
	moveq	#4,d2
	bsr	F_2238c
	bra	.l
.det:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_2e7c5
	bra	.f
.zero:	moveq	#0,d0
.f:	ext.l	d0
	SORTIE

; --- destruction d'un vaisseau, victoire (1135, 10C8, 114B) --------------------------------------
F_30447:				; d0.w = p : pilote p tue
	cmp.w	#8,d0
	bge	.n
	add.w	d0,d0
	move.b	$c256(a5),d1
	ext.w	d1
	add.w	d1,d1
	add.w	d1,d1
	move.b	$c255(a5),d2
	ext.w	d2
	add.w	d2,d1
	move.w	d1,$c260(a5,d0.w)
	move.w	$c27c(a5),d1
	subq.w	#1,d1
	bpl	.a
	moveq	#0,d1
.a:	move.w	d1,$c27c(a5)
	rts
.n:	sub.w	#9,d0
	bsr	F_44d53
	addq.w	#1,$c27c(a5)
	add.w	#25,$c27e(a5)
	rts
; d0.w = t, d1.w = k, d2.w = v : points de la victoire (C27E ; joueur : 9D94, 9D98).
F_2e213:
	cmp.w	#12,d1
	bne	.a
	add.w	d2,d2
	bra	.p
.a:	cmp.w	#1,d1
	blt	.p
	cmp.w	#11,d1
	bgt	.p
	move.w	d1,d2
	add.w	d2,d2
	move.w	.pts-2(pc,d2.w),d2
.p:	add.w	d2,$c27e(a5)
	tst.w	d0
	bne	.f
	add.w	d2,$9d94(a5)
	muls.w	#10,d2
	ext.l	d2
	add.l	d2,$9d98(a5)
.f:	rts
.pts:	dc.w	7,10,15,15,25,25,50,75,25,25,25
F_2e295:				; d0.w = t, d1.w = s
	add.w	d1,d1
	cmp.w	#1,O_EQUIPE(a5,d1.w)
	bne	.f
	move.w	O_CLASSE(a5,d1.w),d2
	sub.w	#9,d2
	move.w	d0,d1			; (autres classes : registre si = t)
	cmp.w	#12,d2
	bhi	.k
	move.b	.rang(pc,d2.w),d1
	ext.w	d1
.k:	moveq	#-1,d2
	bra	F_2e213
.f:	rts
.rang:	dc.b	1,2,2,3,3,6,4,4,6,7,7,8,8
	even
; d0.w = t, d1.w = s : musique de la victoire (0x7fff ; 0x7eeb : hors modele).
F_7fff:
	tst.w	$65a(a5)
	beq	.r
	tst.w	G_TRAINSIM(a5)
	bne	.r
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	add.w	d1,d1
	move.w	O_EQUIPE(a5,d1.w),d0
	cmp.w	#1,d0
	bne	.b
	moveq	#1,d0
	bsr	F_45299
	tst.w	d0
	beq	.m
	tst.w	d4
	bne	.f
	cmp.b	#-1,O_D1A2(a5,d5.w)
	bne	.m
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	bra	.m
.b:	cmp.w	G_AILIER(a5),d5
	beq	.m
	tst.w	d0
	bne	.f
.m:	move.l	#$7eeb,d0
	bsr	appel_affichage
.f:	movem.l	(sp)+,d4-d5
.r:	rts
; d0.w = t, d1.w = s : victoire de t sur s (musique ; adversaires : radio, points, compteurs).
F_2e30a:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	equipe
	move.w	d0,d6
	OW	O_EQUIPE,d5,d0
	sub.w	d0,d6			; (0 : meme equipe)
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_7fff
	tst.w	d6
	beq	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_24410
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2e295
	tst.w	d4
	bne	.a
	addq.w	#1,$9e12(a5)
	bra	.f
.a:	cmp.w	G_AILIER(a5),d4
	bne	.f
	addq.w	#1,$9e16(a5)
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = objet -> d0.w = son equipe (mot BE94 + 2 x objet) ; au-dela de 10 (tireur d'origine
; qui est l'objet lui-meme), comme l'original : objets 10-14, les octets des etapes des manoeuvres
; (BEA8, lus en mot petit-boutiste) ; ensuite, le tableau BEB2.
equipe:	cmp.w	#10,d0
	blt	.m
	cmp.w	#15,d0
	bge	.m
	add.w	d0,d0
	move.b	O_EQUIPE+1(a5,d0.w),-(sp)
	move.w	(sp)+,d1
	move.b	O_EQUIPE(a5,d0.w),d1
	move.w	d1,d0
	ext.l	d0
	rts
.m:	OW	O_EQUIPE,d0,d0
	ext.l	d0
	rts
; d0.w = s -> d0 = boule de feu (classe 0x31) a la place de s (0x2e36e).
F_2e36e:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	OW	O_TAILLE,d4,d6		; t
	bsr	F_286b8
	move.w	d0,d5			; k
	cmp.w	#-1,d5
	bne	.a
	OW	O_TYPE,d4,d0
	cmp.w	#13,d0
	bne	.a0
	NONMOD	60
.a0:	OWS	O_BFE0,d4,#-1,d0
	move.w	d4,d5
	bra	.b
.a:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27bc4
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	bsr	v_copie
	OV	O_VIT,d4,a0,d0
	OV	O_VIT,d5,a1,d0
	bsr	v_copie
	move.b	d4,O_TIREUR(a5,d5.w)
.b:	OB	O_TIREUR,d5,d2
	move.w	d5,d0
	moveq	#$31,d1
	bsr	F_2cacc
	OW	O_TAILLE,d5,d0
	mulu.w	d6,d0
	asr.l	#8,d0
	OWS	O_TAILLE,d5,d0,d1
	move.w	d5,d0
	ext.l	d0
	movem.l	(sp)+,d4-d6
	rts
; d0.w = s -> d0 : explosion d'un vaisseau (types 12 et 13) (0x2e449).
p_explosion_vaisseau:
	ENTREE
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	moveq	#-1,d5			; groupe
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.a
	move.w	d4,d0
	bsr	F_45353
	move.w	d0,d5
.a:	cmp.w	#10,d4
	bge	.b
	cmp.b	#-1,O_D1A2(a5,d4.w)
	bne	.radio
	cmp.w	#-1,d5
	beq	.a1
	cmp.w	O_GROUPE(a5,d7.w),d5
	beq	.radio
.a1:	bsr	pourcent
	cmp.w	#3,d0
	bge	.b
.radio:	move.w	d4,d0
	moveq	#7,d1
	bsr	F_24410
.b:	OB	O_D1A2,d4,d0
	cmp.w	#-1,d0
	beq	.c
	cmp.w	#8,d0
	beq	.c
	bsr	F_30447
.c:	cmp.w	G_AILIER(a5),d4
	bne	.d
	move.w	#1,$9e42(a5)
	moveq	#0,d6
.c1:	cmp.b	#8,O_D1A2(a5,d6.w)
	ble	.c2
	move.w	d6,d0
	moveq	#5,d1
	bsr	F_24410
	bra	.c3
.c2:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.c1
.c3:	move.w	#-1,G_AILIER(a5)
.d:	move.w	d4,d0
	moveq	#9,d1
	bsr	F_4588f
	move.w	#8,O_BB8E(a5,d7.w)
	move.w	O_FICHE(a5,d7.w),d0
	muls.w	#$2a,d0
	move.b	#3,$6ea6(a5,d0.l)
	cmp.w	#13,O_TYPE(a5,d7.w)
	bne	.e
	NONMOD	61
.e:	move.w	d4,d0
	bsr	F_2e36e
	move.w	d0,d6			; r
	move.w	d4,d0
	bsr	fiche
	move.w	$12(a0),d1
	move.w	d4,d0
	bsr	F_2e67f
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	beq	.f
	moveq	#4,d0
	move.w	d4,d1
	moveq	#10,d2
	bsr	F_84b2
.f:	move.w	d6,d0
	ext.l	d0
	SORTIE
; d0.w = s, a0 = fiche de sa classe : fin de 0x2cacc pour un vaisseau (boucliers, blindage,
; energie, degats a 0, vitesse maximale, pilote, armes ; joueur : armes selectionnees).
p_fiche_vaisseau:
	ENTREE
	move.w	d0,d4
	move.l	a0,a2
	move.w	d4,d0
	add.w	d0,d0
	add.w	d0,d0
	move.w	$5b(a2),O_C430(a5,d0.w)
	move.w	$5d(a2),O_C430+2(a5,d0.w)
	move.w	$5b(a2),$c988(a5,d0.w)
	move.w	$5d(a2),$c988+2(a5,d0.w)
	move.l	$c(a2),O_ENERGIE(a5,d0.w)
	add.w	d0,d0
	move.w	$5f(a2),O_C85E(a5,d0.w)
	move.w	$61(a2),O_C85E+2(a5,d0.w)
	move.w	$63(a2),O_C85E+4(a5,d0.w)
	move.w	$65(a2),O_C85E+6(a5,d0.w)
	clr.b	O_C3A0(a5,d4.w)
	clr.b	O_D22C(a5,d4.w)
	move.w	d4,d0
	bsr	F_26b0d
	move.b	#4,O_C8B8(a5,d4.w)
	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_ARMES(a5,d0.l),a3	; b
	lea	$28(a2),a0
	move.l	a3,a1
	moveq	#$33-1,d0
.cp:	move.b	(a0)+,(a1)+
	dbra	d0,.cp
	tst.w	d4
	bne	.e
	move.w	#-1,$6632(a5)
	move.w	#-1,$6630(a5)
	move.b	(a3),d5
	ext.w	d5
	subq.w	#1,d5			; k
	bra	.ks
.k:	move.w	d5,d0
	mulu.w	#5,d0
	lea	(a3,d0.l),a4
	tst.b	5(a4)
	bne	.kn
	move.w	1(a4),d0
	bsr	fiche_classe
	cmp.w	#8,2(a0)
	bne	.km
	move.w	1(a4),$6630(a5)
	bra	.kn
.km:	move.w	d5,$6632(a5)
.kn:	subq.w	#1,d5
.ks:	tst.w	d5
	bpl	.k
.e:	OWS	O_BE3A,d4,#100,d0
	move.b	#-1,O_CA3C(a5,d4.w)
	SORTIE

; --- creation d'un vaisseau, nouvelle vague (1135, 1150) ----------------------------------------
; d0.w = k, d1.w = angle, d2.w = axe (0 tangage, 1 lacet, 2 roulis) : objet tourne, axes
; reorthonormes (0x27d1f / 0x27d50 / 0x27d81, puis 0x27c33).
p_tourner_objet:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	OV	O_DROITE,d4,a2,d0
	lea	O_HAUT-O_DROITE(a2),a0
	lea	O_AVANT-O_DROITE(a2),a1
	moveq	#0,d1
	tst.w	d2
	beq	.t
	move.l	a2,a0
	cmp.w	#1,d2
	bne	.r
	moveq	#1,d1			; lacet : droite, avant
	bra	.t
.r:	lea	O_HAUT-O_DROITE(a2),a1	; roulis : droite, haut
.t:	move.w	d5,d0
	move.w	d4,-(sp)
	bsr	vol_tourner		; (detruit d0-d7)
	move.w	(sp)+,d0
	bsr	o_reorthonormer
	SORTIE
; d0.w = n -> d0 = adresse du point de navigation n de la mission (DGROUP:689B, 0x4D octets).
point_nav:
	mulu.w	#$4d,d0
	add.w	#$689b,d0
	and.l	#$ffff,d0
	rts
; d0.w = fiche p -> a0 = fiche de pilote (DGROUP:6E80, 0x2A octets) ; d0 = son adresse.
fiche_pilote:
	mulu.w	#$2a,d0
	add.w	#$6e80,d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	rts
; d0.w = k : ordre de depart du vaisseau k (point de navigation, pilote nomme) (0x31763).
F_31763:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	clr.b	O_C236(a5,d4.w)
	bsr	F_44e3f
	OWS	O_ETAT,d4,#-1,d0
	OW	O_GROUPE,d4,d5		; di
	move.w	$c178(a5),d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_ADC4,d4,a1,d0
	bsr	v_copie
	OW	O_ORDRE,d4,d0
	cmp.w	#1,d0
	blt	.a
	cmp.w	#4,d0
	bgt	.a
	OWS	O_GROUPE,d4,d5,d0
	bra	.p
.a:	cmp.w	#6,d0
	bne	.b
	move.w	d5,d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_ADC4,d4,a1,d0
	bsr	v_copie
	bra	.p
.b:	cmp.w	#7,d0		; etape 7, manoeuvre 0 ; hors equipe 1 : comme 10
	bne.s	.b10
	OWS	O_C364,d4,#7,d0
	OWS	O_MANOEUVRE,d4,#0,d0
	OW	O_EQUIPE,d4,d0
	cmp.w	#1,d0
	beq	.p
	bra.s	.b11
.b10:	cmp.w	#10,d0		; point de l'ordre : celui du vaisseau [955E] (0x460dc)
	bne.s	.b8
.b11:	move.w	$955e(a5),d0
	OV	O_ADC4,d4,a0,d1
	bsr	F_460dc
	bra	.p
.b8:	cmp.w	#8,d0		; vaisseau scripte : script a l'adresse du "pilote" (0x3e769)
	bne	.p
	OW	O_PILOTE,d4,d0
	OWS	$c670,d4,d0,d1
	OWS	O_PILOTE,d4,#2,d0
	move.w	d4,d0
	bsr	F_3e769
.p:	OW	O_PILOTE,d4,d0
	moveq	#-1,d1
	cmp.w	#4,d0
	ble	.p1
	move.w	d0,d1
	subq.w	#5,d1
.p1:	move.b	d1,O_D1A2(a5,d4.w)
	clr.b	O_AGR(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts

; d0.w = k : commande suivante du script du vaisseau k (adresse C670 + 2 k, avancee) -> B7B6 (0x3e769) :
; 0 mot BFC2 ; 1 angles vises (lacet, tangage, roulis) et consigne (mot << 8) ; 2 destruction ; 3 tir
; (0x2f726) ; 4 etat 1 ; autre : rien.
F_3e769:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	OW	$c670,d4,d0
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a2
	move.w	(a2)+,d0
	OWS	$b7b6,d4,d0,d1
	tst.w	d0
	bne.s	.c1
	move.w	(a2)+,d0
	OWS	$bfc2,d4,d0,d1
	bra.s	.f
.c1:	cmp.w	#1,d0
	bne.s	.c2
	move.w	(a2)+,d0
	OWS	O_VISE_L,d4,d0,d1
	move.w	(a2)+,d0
	OWS	O_VISE_T,d4,d0,d1
	move.w	(a2)+,d0
	OWS	O_VISE_R,d4,d0,d1
	move.w	(a2)+,d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_CONSIGNE,d4,d0,d1
	bra.s	.f
.c2:	cmp.w	#2,d0
	bne.s	.c3
	moveq	#-1,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra.s	.f
.c3:	cmp.w	#3,d0
	bne.s	.c4
	move.w	d4,d0
	bsr	F_2f726
	bra.s	.f
.c4:	cmp.w	#4,d0
	bne.s	.f
	OWS	O_ETAT,d4,#1,d0
.f:	move.l	a2,d0
	sub.l	a5,d0
	OWS	$c670,d4,d0,d1
	movem.l	(sp)+,d4/a2
	rts
; d0.w = k, d1.w = p, d2.w = n : vaisseau k d'apres la fiche de pilote p, au point n (0x314aa).
F_314aa:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	move.w	d4,d7
	add.w	d7,d7
	move.b	#-1,O_D236(a5,d4.w)
	move.b	#-1,O_CA3C(a5,d4.w)
	move.w	#-1,O_BFE0(a5,d7.w)
	clr.b	O_C458(a5,d4.w)
	clr.w	$bfc2(a5,d7.w)
	clr.b	O_D22C(a5,d4.w)
	clr.b	O_C3A0(a5,d4.w)
	clr.b	O_BD0E(a5,d4.w)
	clr.b	O_BFD6(a5,d4.w)
	clr.w	O_C17A(a5,d7.w)
	clr.w	$c670(a5,d7.w)
	clr.w	$b7b6(a5,d7.w)
	move.b	#1,O_B84A(a5,d4.w)
	move.w	d5,O_FICHE(a5,d7.w)
	move.b	d2,O_C16E(a5,d4.w)
	move.w	d5,d0
	bsr	fiche_pilote
	move.l	a0,a3			; f
	move.b	8(a3),d0		; position = point + decalage
	ext.w	d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copie
	lea	9(a3),a0
	OV	O_POS,d4,a1,d0
	bsr	v_plus
	move.w	$15(a3),d1
	neg.w	d1
	move.w	d4,d0
	moveq	#1,d2
	bsr	p_tourner_objet
	move.w	$17(a3),d1
	neg.w	d1
	move.w	d4,d0
	moveq	#0,d2
	bsr	p_tourner_objet
	move.w	$19(a3),d1
	move.w	d4,d0
	moveq	#2,d2
	bsr	p_tourner_objet
	move.w	2(a3),O_EQUIPE(a5,d7.w)
	move.w	$1c(a3),d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_CONSIGNE,d4,d0,d1
	move.w	$20(a3),O_PILOTE(a5,d7.w)
	move.w	6(a3),d1
	move.w	d4,d0
	bsr	F_4573c
	move.b	$29(a3),d0
	ext.w	d0
	move.w	d0,O_GROUPE(a5,d7.w)
	move.b	$27(a3),d0
	ext.w	d0
	bsr	F_45353
	move.w	d0,O_CHEF(a5,d7.w)
	move.w	d4,d0
	move.l	a3,a0
	bsr	F_313b8
	OV	O_VIT,d4,a0,d0
	bsr	v_zero
	move.w	d4,d0
	bsr	F_31763
	SORTIE
; d0.w = k : duree des decisions (CA4C) et decalage (C9B0) du vaisseau k (0x3160b).
F_3160b:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_PILOTE,d4,d0
	add.w	d0,d0
	move.b	$10d4(a5,d0.w),O_CA4C(a5,d4.w)
	move.b	#1,O_C9B0(a5,d4.w)
	moveq	#1,d5			; di
.s:	cmp.w	#9,d5
	bgt	.f
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	bne	.n
	cmp.w	d4,d5
	beq	.n
	move.b	O_C9B0(a5,d5.w),d0
	cmp.b	O_C9B0(a5,d4.w),d0
	bne	.n
	move.b	O_CA4C(a5,d5.w),d0
	cmp.b	O_CA4C(a5,d4.w),d0
	bne	.n
	addq.b	#1,O_C9B0(a5,d4.w)
	moveq	#1,d5
	move.b	O_C9B0(a5,d4.w),d0
	cmp.b	O_CA4C(a5,d4.w),d0
	bgt	.f
.n:	addq.w	#1,d5
	bra	.s
.f:	movem.l	(sp)+,d4-d5
	rts
F_30598:				; d0.w = k : ordre 7, vaisseau en attente (type 1)
	add.w	d0,d0
	cmp.w	#7,O_ORDRE(a5,d0.w)
	bne	.f
	move.w	O_TYPE(a5,d0.w),O_BB8E(a5,d0.w)
	move.w	#1,O_TYPE(a5,d0.w)
.f:	rts
F_315db:				; d0.w = p -> 1 si p est en 9560 ou dans 9562-9571
	cmp.w	$9560(a5),d0
	beq	.v
	lea	$9562(a5),a0
	moveq	#8-1,d1
.s:	cmp.w	(a0)+,d0
	beq	.v
	dbra	d1,.s
	moveq	#0,d0
	rts
.v:	moveq	#1,d0
	rts
F_30538:				; d0.w = x -> 1 si le pilote x est disponible
	cmp.w	#4,d0
	ble	.v
	cmp.w	#13,d0
	bne	.a
	cmp.w	#4,$ae(a5)
	beq	.n
.v:	moveq	#1,d0
	rts
.a:	cmp.w	#12,d0
	bgt	.b
	add.w	d0,d0
	tst.w	$c256(a5,d0.w)
	beq	.v
.n:	moveq	#0,d0
	rts
.b:	cmp.w	#17,d0
	bgt	.n
	sub.w	#14,d0
	moveq	#1,d1
	bra	F_44d10
; d0.w = p, d1.w = n, d2.w = di (registre de l'appelant) -> d0 = vaisseau de la fiche p (place
; parmi 1-9) au point n, ou -1 (0x3166d) ; fiche de type 0x16 (asteroides) ou 0x17 (mines) : zone
; (0x49150) au point n + decalage de la fiche, rayon +0x1C + 3000, nombre +0x20 -> d0 = di (0x312dd :
; le numero de la fiche dans la vague, comme l'original).
F_3166d:
	ENTREE_L 12
	move.w	d0,d5			; p
	move.w	d1,d6			; n
	move.w	d2,d4			; di
	cmp.w	#-1,d5
	beq	.non
	bsr	fiche_pilote
	move.l	a0,a3			; f
	move.w	(a3),d7			; typ
	cmp.w	#$16,d7
	beq	.z
	cmp.w	#$17,d7
	bne	.a
.z:	move.w	d6,d0			; centre = point n de la vague + decalage
	mulu	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	-12(a6),a1
	bsr	v_copie
	lea	9(a3),a0
	bsr	v_plus
	move.w	d7,d0
	lea	-12(a6),a0
	move.w	$1c(a3),d1
	add.w	#$bb8,d1
	move.w	$20(a3),d2
	bsr	F_49150
	move.w	d4,d0
	ext.l	d0
	SORTIE_L
.a:	move.w	d5,d0
	bsr	F_45353
	cmp.w	#-1,d0
	bne	.non
	tst.b	$26(a3)
	bne	.non
	cmp.w	#8,6(a3)
	beq	.b
	move.w	$20(a3),d0
	bsr	F_30538
	tst.w	d0
	bne	.b
	cmp.w	#8,$20(a3)
	ble	.non
	move.w	#3,$20(a3)
.b:	move.b	d6,8(a3)
	move.w	d5,d0
	bsr	F_315db
	tst.w	d0
	beq	.c
	moveq	#-1,d6
.c:	move.w	d7,d0
	moveq	#-1,d1
	bsr	F_2c945
	move.w	d0,d4			; k
	cmp.w	#-1,d4
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_314aa
	move.w	d4,d0
	bsr	F_3160b
	move.w	d4,d0
	bsr	F_30598
	move.w	d4,d0
	bra	.f
.non:	moveq	#-1,d0
.f:	ext.l	d0
	SORTIE_L
; d0.w = k, d1.w = dmin -> 1 si la place de k est libre (assez loin du joueur, rien a 2 rayons).
F_3121b:
	ENTREE
	move.w	d0,d4
	move.w	d1,d6
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	d6,d0
	blt	.non
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#8,d0
	blt	.n
	OV	O_POS,d5,a0,d0
	lea	G_COLLISION(a5),a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	lea	G_COLLISION(a5),a1
	bsr	v_moins
	OW	O_RAYON,d5,d0
	OW	O_RAYON,d4,d1
	add.w	d1,d0
	add.w	d0,d0
	lea	G_COLLISION(a5),a0
	bsr	F_8ee0
	tst.w	d0
	bne	.non
.n:	addq.w	#1,d5
	cmp.w	#$40,d5
	blt	.s
	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	SORTIE
; d0.w = k, d1.w = dmin, d2.w = dmax : placement au hasard autour du joueur (0x312a4).
F_312a4:
	cmp.w	#-1,d0
	beq	.r
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	bra	.t
.p:	move.w	d6,d0
	bsr	m_hasard
	OV	O_POS,d4,a2,d1
	move.l	a2,a0
	bsr	vecteur_hasard
	lea	O_POS(a5),a0
	move.l	a2,a1
	bsr	v_plus
.t:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_3121b
	tst.w	d0
	beq	.p
	SORTIE
.r:	rts
; d0 = adresse de la fiche de vague : debut d'une vague (affichage, escortes) (0x30dfc).
F_30dfc:
	movem.l	d4-d6,-(sp)
	move.l	d0,d4			; f
	move.l	#$5363,d0
	bsr	appel_affichage
	moveq	#0,d5			; types 13 : memoire des images rendue (0x30771)
.t13:	move.w	d5,d1
	add.w	d1,d1
	cmp.w	#13,O_TYPE(a5,d1.w)
	bne	.t13n
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	#$c754,d0
	bsr	f_70c4
	OWS	$bfe0,d5,#-1,d0
.t13n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.t13
	moveq	#1,d5			; si
.e1:	move.w	d5,d0
	mulu.w	#$d,d0
	move.b	$c13a(a5,d0.w),d0
	ext.w	d0			; b
	cmp.w	#-1,d0
	beq	.e1n
	moveq	#2-1,d6
	move.l	d4,d1
.e1k:	add.w	#$35,d1
	and.l	#$ffff,d1
	cmp.w	(a5,d1.l),d0
	beq	.e1n
	sub.w	#$33,d1			; (+ 2)
	and.l	#$ffff,d1
	dbra	d6,.e1k
	move.w	d5,d0			; escorte que la vague n'emploie plus
	bsr	f_30afb
	move.w	d5,d0
	mulu.w	#$d,d0
	st	$c13a(a5,d0.w)
.e1n:	addq.w	#1,d5
	cmp.w	#2,d5
	ble	.e1
	moveq	#0,d5			; d
.e2:	move.l	d4,d1
	add.w	#$35,d1
	add.w	d5,d1
	add.w	d5,d1
	and.l	#$ffff,d1
	move.w	(a5,d1.l),d0		; w
	cmp.w	#-1,d0
	beq	.e2n
	moveq	#0,d6
.e2k:	move.w	d6,d1
	mulu.w	#$d,d1
	move.b	$c13a(a5,d1.w),d1
	ext.w	d1
	cmp.w	d0,d1
	beq	.e2n
	addq.w	#1,d6
	cmp.w	#4,d6
	blt	.e2k
	moveq	#0,d6			; images chargees a la premiere place libre
.e2l:	move.w	d6,d1
	mulu.w	#$d,d1
	cmp.b	#-1,$c13a(a5,d1.w)
	beq	.e2c
	addq.w	#1,d6
	cmp.w	#4,d6
	blt	.e2l
	bra	.e2n
.e2c:	move.w	d6,d1
	bsr	f_307f9
.e2n:	addq.w	#1,d5
	cmp.w	#2,d5
	blt	.e2
	move.l	#$5386,d0
	bsr	appel_affichage
	movem.l	(sp)+,d4-d6
	rts
F_6b50:					; bonus de temps (mot long 9D9C)
	move.w	$307b(a5),d0
	ext.l	d0
	addq.l	#1,d0
	muls.l	#1000,d0
	move.w	$3079(a5),d1
	ext.l	d1
	muls.l	#100,d1
	add.l	d1,d0
	move.w	$3079(a5),d1
	addq.w	#1,d1
	move.w	$9d96(a5),d2
	muls.w	d2,d1
	ext.l	d1
	add.l	d1,d1
	add.l	d1,d0
	move.l	d0,$9d9c(a5)
	rts
F_6b9b:					; temps de la vague (9D96)
	move.w	$307b(a5),d0
	muls.w	#400,d0
	add.w	#$960,d0
	move.w	d0,$9d96(a5)
	rts
; Vague suivante : TrainSim (musique, temps) ; vaisseaux de la fiche de vague crees et places
; entre 5 000 et 10 000 du joueur (0x312dd).
F_312dd:
	ENTREE
	tst.w	G_TRAINSIM(a5)
	beq	.a
	move.l	#$7eeb,d0
	bsr	appel_affichage
	move.w	#$1e,d0
	cmp.w	#-1,$660b(a5)
	bne	.a0
	moveq	#$3c,d0
.a0:	move.w	d0,$c4(a5)
	bsr	F_6b50
	bsr	F_6b9b
.a:	move.w	$660b(a5),d5		; v
	cmp.w	#-1,d5
	beq	.f
	tst.w	$ac(a5)
	bne	.f
	move.w	d5,d0			; f = 682F + 0x4D x (660B + C178)
	add.w	$c178(a5),d0
	mulu.w	#$4d,d0
	add.w	#$682f,d0
	moveq	#0,d4
	move.w	d0,d4			; f
	move.l	d4,d0
	add.w	#$1e,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d6
	ext.w	d6			; b
	move.w	d5,d0
	addq.w	#1,d0
	move.w	d0,$660b(a5)
	cmp.w	d5,d6
	bne	.fin
	move.l	d4,d0
	bsr	F_30dfc
	move.l	d4,d0
	add.w	#$1e,d0
	and.l	#$ffff,d0
	move.b	#-1,(a5,d0.l)
	moveq	#0,d7
.d:	move.l	d4,d0
	add.w	#$39,d0
	add.w	d7,d0
	add.w	d7,d0
	and.l	#$ffff,d0
	move.w	(a5,d0.l),d0
	move.w	$c178(a5),d1
	move.w	d7,d2			; (di : la fiche dans la vague)
	bsr	F_3166d
	move.w	#5000,d1
	move.w	#10000,d2
	bsr	F_312a4
	addq.w	#1,d7
	cmp.w	#10,d7
	blt	.d
	bra	.f
.fin:	move.w	#-1,$660b(a5)
.f:	SORTIE
; d0.w = k, a0 = fiche de pilote f : formation predefinie (0x313b8).
F_313b8:
	ENTREE
	move.w	d0,d4
	move.l	a0,a2			; f
	cmp.b	#-1,$28(a2)
	beq	.f
	move.l	a2,a3			; si
	move.w	d4,d5			; chef
.c:	move.b	$27(a3),d0
	ext.w	d0
	cmp.w	#-1,d0
	beq	.d
	move.w	d0,d6
	bsr	F_45353
	move.w	d0,d5
	move.w	d6,d0
	bsr	fiche_pilote
	move.l	a0,a3
	bra	.c
.d:	move.l	a2,a0			; places dans la table FE4
	bsr	.place
	move.w	d0,d6
	move.l	a3,a0
	bsr	.place
	move.w	d0,d7
	move.w	d4,d0
	mulu.w	#6,d0
	lea	O_C1FA(a5,d0.l),a4
	moveq	#3-1,d1
.p:	ADR16	d6,d0
	move.w	(a5,d0.l),d2
	ADR16	d7,d0
	sub.w	(a5,d0.l),d2
	move.w	d2,(a4)+
	addq.w	#2,d6
	addq.w	#2,d7
	dbra	d1,.p
	lea	-6(a4),a4
	tst.w	d5
	bne	.e
	tst.w	$d92(a5)
	beq	.f
.e:	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27bc4
	move.b	8(a3),d0
	ext.w	d0
	bsr	point_nav
	lea	(a5,d0.l),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copie
	lea	9(a3),a0
	OV	O_POS,d4,a1,d0
	bsr	v_plus
	OV	O_AVANT,d4,a1,d0
	move.w	4(a4),d0
	OV	O_POS,d4,a0,d1
	bsr	v_decaler
	OV	O_HAUT,d4,a1,d0
	move.w	2(a4),d0
	OV	O_POS,d4,a0,d1
	bsr	v_decaler
	OV	O_DROITE,d4,a1,d0
	move.w	(a4),d0
	OV	O_POS,d4,a0,d1
	bsr	v_decaler
	move.w	$1c(a3),d0
	ext.l	d0
	asl.l	#8,d0
	OLS	O_CONSIGNE,d4,d0,d1
.f:	SORTIE
.place:					; a0 = fiche -> d0.w = FE4 + octet +0x28 x 0x30 + octet +0x1B x 6
	move.b	$28(a0),d0
	ext.w	d0
	mulu.w	#$30,d0
	move.b	$1b(a0),d1
	ext.w	d1
	mulu.w	#6,d1
	add.w	d1,d0
	add.w	#$fe4,d0
	rts

; --- un pas complet du vol (0x5515) ----------------------------------------------------------------
F_5549:					; d0.w = adresse d'un voyant du cockpit (A868 + 6 k)
	ADR16	d0,d1
	tst.w	(a5,d1.l)
	beq	.a
	subq.w	#4,(a5,d1.l)
	clr.w	4(a5,d1.l)
.a:	clr.w	2(a5,d1.l)
	rts
; Entretien hors TrainSim, tous les 32 pas (0x6e09) : premiere des 16 vagues en attente (+0x1e = 1)
; dont le point (+0x1f) est a moins de +0x2b du joueur (0x6dd3, 0x6d95 : entier sature) -> debut
; de la vague (0x30e9f).
F_6e09:
	movem.l	d4-d5/a2,-(sp)
	lea	-12(sp),sp
	moveq	#0,d4			; v
	move.l	#$687c,d5		; f
.v:	cmp.b	#1,$1e(a5,d5.l)
	bne	.n
	lea	$1f(a5,d5.l),a0
	lea	O_POS(a5),a1
	move.l	sp,a2
	moveq	#3-1,d1
.d:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.d
	move.l	sp,a0
	bsr	m_long
	bsr	en_mot
	cmp.w	$2b(a5,d5.l),d0
	blt	.t
.n:	add.l	#$4d,d5
	addq.w	#1,d4
	cmp.w	#16,d4
	blt	.v
	move.w	$c178(a5),d4
.t:	cmp.w	$c178(a5),d4
	beq	.f
	move.w	d4,d0
	bsr	F_30e9f
.f:	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; Entretien : vue cockpit, voyants qui s'eteignent, couleurs envoyees au pilote graphique.
F_55be:
	move.l	d4,-(sp)
	tst.w	$ac(a5)
	bne	.a
	tst.w	G_TRAINSIM(a5)
	bne	.a
	move.w	G_PAS(a5),d0
	and.w	#$1f,d0
	bne	.a0
	bsr	F_6e09
.a0:	tst.w	$bff6(a5)
	beq	.a
	move.w	G_PAS(a5),d0
	and.w	#$f,d0
	bne	.a
	bsr	F_49196
.a:	tst.w	$6624(a5)
	bne	.b
	moveq	#0,d4
.v:	move.w	d4,d0
	mulu.w	#6,d0
	add.w	#$a868,d0
	bsr	F_5549
	move.l	#$7a46,d0
	bsr	appel_affichage
	addq.w	#1,d4
	cmp.w	#6,d4
	blt	.v
	bra	.f
.b:	tst.l	$8d98(a5)
	beq	.f
	NONMOD	82
.f:	move.l	(sp)+,d4
	rts
F_450da:
	lea	O_MENACE(a5),a0
	moveq	#10-1,d0
.c:	move.w	#-1,(a0)+
	dbra	d0,.c
	rts
; d0.w = s : fumee d'un vaisseau endommage (0x2b67b, type 12).
p_fumee:
	ENTREE
	move.w	d0,d4
	move.w	d4,d7
	add.w	d7,d7
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d7.w)
	beq	.f
	move.w	$c752(a5),d0
	and.w	#3,d0
	bne	.f
	move.w	d4,d0
	bsr	fiche
	move.w	$10(a0),d0
	asr.w	#1,d0
	subq.w	#1,d0
	cmp.w	O_C17A(a5,d7.w),d0
	bgt	.f
	bsr	F_286b8
	move.w	d0,d5			; k
	cmp.w	#-1,d5
	beq	.f
	OV	O_POS,d5,a2,d0		; position de k = position de s - avant x rayon
	OV	O_AVANT,d4,a0,d0
	move.l	a2,a1
	bsr	v_copie
	OW	O_RAYON,d4,d0
	ext.l	d0
	asl.l	#8,d0
	neg.l	d0
	move.l	a2,a0
	bsr	v_fois
	OV	O_POS,d4,a0,d0
	move.l	a2,a1
	bsr	v_plus
	lea	-12(sp),sp
	moveq	#20,d0
	move.l	sp,a0
	bsr	vecteur_hasard
	move.l	sp,a0
	move.l	a2,a1
	bsr	v_plus
	lea	12(sp),sp
	OV	O_VIT,d5,a0,d0
	bsr	v_zero
	moveq	#2,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	#$34,d0
	move.w	d0,d1
	move.w	d5,d0
	move.w	d4,d2
	bsr	F_2cacc
	OW	O_TAILLE,d4,d0
	OWS	O_TAILLE,d5,d0,d1
	moveq	#3,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	bne	.f
	moveq	#7,d0
	move.w	d4,d1
	moveq	#-2,d2
	bsr	F_84b2
.f:	SORTIE
F_2b67b:				; d0.w = s : animation ou fumee
	OW	O_TYPE,d0,d1
	cmp.w	#12,d1
	beq	p_fumee
	cmp.w	#5,d1
	beq	F_2b534
	cmp.w	#6,d1
	beq	F_2b534
	cmp.w	#7,d1
	beq	F_2b534
	cmp.w	#9,d1
	beq	F_2b534
	cmp.w	#10,d1
	beq	F_2b534
	rts
; d0.w = i : missile, explosion pres d'un vaisseau (0x43536).
F_43536:
	ENTREE
	move.w	d0,d4
	OW	O_BB8E,d4,d0
	cmp.w	#-1,d0
	bne	.f
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	blt	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,d6
	move.w	d4,d0
	bsr	fiche
	cmp.w	4(a0),d6
	blt	.x
	cmp.w	#$32,d6
	bge	.n
	moveq	#7,d0
	bsr	m_hasard
	tst.w	d0
	bne	.n
.x:	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
.f:	SORTIE
F_2d245:				; tri des candidats (D240) par distance (BE58)
	moveq	#0,d2
	move.b	$6649(a5),d2
	ext.w	d2			; n
	moveq	#0,d0			; di
.i:	move.w	d2,d3
	subq.w	#1,d3
	cmp.w	d3,d0
	bge	.f
	move.w	d0,d1			; si
.j:	addq.w	#1,d1
	cmp.w	d2,d1
	bge	.in
	move.w	d1,a0
	add.w	a0,a0
	move.w	d0,a1
	add.w	a1,a1
	move.w	$be58(a5,a0.w),d3
	cmp.w	$be58(a5,a1.w),d3
	bge	.j
	move.w	$be58(a5,a1.w),$be58(a5,a0.w)
	move.w	d3,$be58(a5,a1.w)
	move.b	$d240(a5,d0.w),d3
	move.b	$d240(a5,d1.w),$d240(a5,d0.w)
	move.b	d3,$d240(a5,d1.w)
	bra	.j
.in:	addq.w	#1,d0
	bra	.i
.f:	rts
p_candidat:				; d0.w = s : candidat (distance G_DIST)
	move.b	$6649(a5),d1
	ext.w	d1
	move.b	d0,$d240(a5,d1.w)
	add.w	d1,d1
	move.w	G_DIST(a5),$be58(a5,d1.w)
	addq.b	#1,$6649(a5)
	rts
p_viser_et_foncer:			; d0.w = i : viser G_VEC, vitesse de la classe + 10
	move.l	d4,-(sp)
	move.w	d0,d4
	lea	-12(sp),sp
	lea	G_VEC(a5),a0
	move.l	sp,a1
	bsr	v_copie
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_viser_vec
	lea	12(sp),sp
	move.w	d4,d0
	move.l	(sp)+,d4
p_foncer:
	move.l	d0,-(sp)
	bsr	F_26ad0
	add.l	#10,d0
	asl.l	#8,d0
	move.l	(sp)+,d1
	OLS	O_CONSIGNE,d1,d0,d2
	rts
; d0.w = i : leurre 0x1D, suit sa cible ou en cherche une (0x435b0).
F_435b0:
	ENTREE
	move.w	d0,d4
	tst.w	G_COS_I(a5)
	blt	.a
	cmp.b	#-1,O_CIBLE(a5,d4.w)
	beq	.a
	move.w	d4,d0
	bsr	p_viser_et_foncer
	bra	.f
.a:	move.b	#-1,O_CIBLE(a5,d4.w)
	clr.b	$6649(a5)
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	blt	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	cmp.w	#9000,G_DIST(a5)
	bge	.n
	tst.w	G_COS_I(a5)
	ble	.n
	tst.w	G_COS_J(a5)
	bge	.n
	move.w	d5,d0
	bsr	p_candidat
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	bsr	F_2d245
	move.b	$6649(a5),d5
	ext.w	d5			; n
	ble	.e
	moveq	#3,d6			; pref
.p:	tst.w	d6
	ble	.e
	moveq	#0,d7
.k:	cmp.w	d5,d7
	bge	.pn
	move.b	$d240(a5,d7.w),d0
	ext.w	d0			; c
	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#13,O_TYPE(a5,d1.w)
	beq	.pc
	move.b	O_C458(a5,d0.w),d1
	ext.w	d1
	cmp.w	d6,d1
	beq	.pc
	addq.w	#1,d7
	bra	.k
.pc:	move.b	d0,O_CIBLE(a5,d4.w)
	moveq	#0,d6
.pn:	subq.w	#1,d6
	bra	.p
.e:	cmp.b	#-1,O_CIBLE(a5,d4.w)
	bne	.f
	move.w	d4,d0
	move.w	d4,d1
	bsr	F_2e7c5
.f:	SORTIE
; d0.w = i : leurre 0x1E, actif (C364 = 4) : choisit le vaisseau le plus proche puis le vise.
F_436e0:
	ENTREE
	move.w	d0,d4
	OW	O_C364,d4,d0
	cmp.w	#4,d0
	bne	.f
	cmp.b	#-1,O_CIBLE(a5,d4.w)
	beq	.a
	move.w	d4,d0
	bsr	p_viser_et_foncer
	bra	.f
.a:	clr.b	$6649(a5)
	OB	O_TIREUR,d4,d6
	OW	O_EQUIPE,d6,d6		; equipe du tireur
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.n
	cmp.w	O_EQUIPE(a5,d0.w),d6
	bne	.d
	cmp.b	#-1,O_BFD6(a5,d5.w)
	bne	.n
.d:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
	cmp.w	#9000,d0
	bge	.n
	move.w	d5,d0
	bsr	p_candidat
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	bsr	F_2d245
	tst.b	$6649(a5)
	ble	.f
	move.b	$d240(a5),O_CIBLE(a5,d4.w)
.f:	SORTIE
; d0.w = i : decision de l'objet i selon son type (0x2c0d0).
F_2c0d0:
	cmp.w	#4,$ac(a5)
	beq	.r
	move.w	d0,d1
	add.w	d1,d1
	move.w	O_TYPE(a5,d1.w),d1
	cmp.w	#2,$ac(a5)
	bne	.a
	cmp.w	#12,d1
	blt	.a
	NONMOD	90
.a:	cmp.w	#12,d1
	beq	F_4310f
	cmp.w	#1,d1
	beq	.nm
	cmp.w	#13,d1
	beq	F_4334e
	cmp.w	#10,d1
	beq	F_43536
	cmp.w	#11,d1
	bne	.r
	move.l	d4,-(sp)		; leurres, tous les 4 pas (ou celui de 6626)
	move.w	d0,d4
	move.w	G_PAS(a5),d0
	ext.l	d0
	divs.w	#4,d0
	swap	d0
	tst.w	d0
	beq	.b
	cmp.w	$6626(a5),d4
	bne	.f
.b:	OB	O_CIBLE,d4,d1
	cmp.w	#-1,d1
	beq	.c
	move.w	d4,d0
	bsr	F_27ead
.c:	OW	O_CLASSE,d4,d1
	move.w	d4,d0
	cmp.w	#$1c,d1
	bne	.c1
	bsr	p_foncer
	bra	.f
.c1:	cmp.w	#$1d,d1
	bne	.c2
	bsr	F_435b0
	bra	.f
.c2:	cmp.w	#$1e,d1
	bne	.c3
	bsr	F_436e0
	bra	.f
.c3:	cmp.w	#$1f,d1
	bne	.f
	bsr	p_viser_et_foncer
.f:	move.l	(sp)+,d4
.r:	rts
.nm:	NONMOD	91
; d0.w = i : energie des canons (BE3A) qui remonte vers 100 (0x2fd92).
F_2fd92:
	move.l	d4,-(sp)
	move.w	d0,d4
	bne	.a
	move.b	$d24d(a5),d0
	beq	.a
	moveq	#4,d0
	moveq	#0,d1
	bsr	F_ae23
	move.b	$d24d(a5),d1
	ext.w	d1
	cmp.w	d1,d0
	bcs	.f
.a:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#100,O_BE3A(a5,d0.w)
	bge	.f
	add.w	d0,d0
	move.w	O_C430+2(a5,d0.w),d1
	add.w	O_C430(a5,d0.w),d1
	move.w	$c98a(a5,d0.w),d2
	add.w	$c988(a5,d0.w),d2
	moveq	#2,d3
	cmp.w	d2,d1
	bge	.b
	moveq	#1,d3
.b:	move.w	d4,d0
	add.w	d0,d0
	add.w	O_BE3A(a5,d0.w),d3
	cmp.w	#100,d3
	ble	.c
	moveq	#100,d3
.c:	move.w	d3,O_BE3A(a5,d0.w)
.f:	move.l	(sp)+,d4
	rts
; d0.w = i : boucliers qui se rechargent (un point tous les +0xA pas de la classe) (0x2fcbe).
F_2fcbe:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	bne	.a
	move.b	$d24d(a5),d0
	ext.w	d0
	ble	.a
	addq.w	#1,d0			; n
	move.w	G_PAS(a5),d1
	ext.l	d1
	divs.w	d0,d1
	swap	d1
	tst.w	d1
	bne	.f
.a:	moveq	#0,d5			; c
.c:	move.w	d4,d6
	add.w	d6,d6
	add.w	d6,d6
	add.w	d5,d6
	add.w	d5,d6
	lea	O_C430(a5,d6.w),a0	; a
	lea	$c988(a5,d6.w),a1	; mx
	move.w	(a1),d0
	cmp.w	(a0),d0
	bge	.b
	move.w	d0,(a0)
.b:	cmp.w	(a0),d0
	ble	.n
	move.l	a0,-(sp)
	move.w	d4,d0
	bsr	fiche
	move.w	$a(a0),d0		; p
	move.l	(sp)+,a0
	move.w	G_PAS(a5),d1
	ext.l	d1
	divs.w	d0,d1
	swap	d1
	tst.w	d1
	bne	.n
	addq.w	#1,(a0)
.n:	addq.w	#1,d5
	cmp.w	#2,d5
	blt	.c
.f:	movem.l	(sp)+,d4-d6
	rts
F_2fc93:				; d0.w = i : energie - 5 par pas si la consigne est positive
	OL	O_CONSIGNE,d0,d1
	tst.l	d1
	ble	.f
	moveq	#5,d1
	bra	F_26b7d
.f:	rts
; Les objets : premiere passe (animation, collisions, rotations, decision, actionneur, energie),
; seconde passe (vitesse et position, boucliers) (0x2b06b).
F_2b06b:
	ENTREE
	bsr	F_450da
	moveq	#0,d4
.p1:	move.w	d4,d7
	add.w	d7,d7
	move.w	O_TYPE(a5,d7.w),d0
	cmp.w	#1,d0
	bne	.a
	NONMOD	92
.a:	cmp.w	#3,d0
	ble	.n1
	move.w	d4,d0
	bsr	F_2b67b
	move.w	O_TYPE(a5,d7.w),d0
	cmp.w	#8,d0
	blt	.n1
	move.w	d4,d0
	bsr	F_2b89d
	move.w	d4,d0
	bsr	o_rotations
	cmp.w	#10,d4
	bge	.b
	cmp.w	#9,O_ETAT(a5,d7.w)
	beq	.n1
.b:	tst.w	d4
	beq	.c
	move.w	d4,d0
	bsr	F_2c0d0
.c:	cmp.w	#10,d4
	bge	.n1
	cmp.w	#11,O_TYPE(a5,d7.w)
	blt	.n1
	tst.w	d4
	beq	.d
	move.w	d4,d0
	bsr	o_actionneur
.d:	cmp.w	#12,O_TYPE(a5,d7.w)
	bne	.n1
	move.w	d4,d0
	bsr	F_2fd92
.n1:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.p1
	moveq	#0,d4
.p2:	move.w	d4,d7
	add.w	d7,d7
	cmp.w	#3,O_TYPE(a5,d7.w)
	ble	.n2
	move.w	d4,d0
	bsr	o_mouvement
	cmp.w	#12,O_TYPE(a5,d7.w)
	blt	.n2
	move.w	d4,d0
	bsr	F_2fcbe
	move.w	d4,d0
	bsr	F_2fc93
.n2:	addq.w	#1,d4
	cmp.w	#61,d4
	blt	.p2
	SORTIE
CAMERA_OBJET	equ	$3d
; Camera (objet 61) selon le mode de vue (6624) (0x2988d).
F_2988d:
	cmp.w	#1,$3bce(a5)
	bne	.a
	bsr	F_4a68d			; (camera scriptee : ejection.i)
.a:	move.w	$6624(a5),d0
	bne	.b
	moveq	#0,d0			; cockpit : la camera est le joueur
	moveq	#CAMERA_OBJET,d1
	bsr	F_27bc4
	lea	O_VIT(a5),a0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	lea	O_POS(a5),a0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bra	v_copie
.b:	cmp.w	#4,d0
	beq	p_vue_poursuite
	cmp.w	#9,d0
	bne.s	.b12
	moveq	#0,d0			; mort du joueur : camera a sa place, vers l'arriere
	moveq	#CAMERA_OBJET,d1
	bsr	F_27bc4
	lea	O_DROITE+12*CAMERA_OBJET(a5),a0
	bsr	v_neg
	lea	O_AVANT+12*CAMERA_OBJET(a5),a0
	bsr	v_neg
	lea	O_VIT(a5),a0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	lea	O_POS(a5),a0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bra	v_copie
.b12:	cmp.w	#10,d0
	beq	p_vue_capsule
	cmp.w	#11,d0
	beq	p_vue_vers_capsule
	cmp.w	#15,d0
	bne.s	.c13
	lea	O_VIT+12*CAMERA_OBJET(a5),a0	; (appontage) la camera avance de sa vitesse,
	lea	O_POS+12*CAMERA_OBJET(a5),a1	;  tourne (0x2b155), vers ses consignes (0x29800)
	bsr	v_plus
	moveq	#CAMERA_OBJET,d0
	bsr	o_rotations
	bra	p_actionneur_camera
.c13:	cmp.w	#13,d0
	bne.s	.c12
	lea	O_VIT+12*CAMERA_OBJET(a5),a0	; (pilote perdu) la camera recule, nez sur le
	lea	O_POS+12*CAMERA_OBJET(a5),a1	;  joueur
	bsr	v_plus
	moveq	#CAMERA_OBJET,d0	; (0x26c90(0))
	lea	O_POS(a5),a0
	bra	p_orienter
.c12:	cmp.w	#12,d0
	bne.s	.nm
	lea	O_DROITE+12*CAMERA_OBJET(a5),a1	; pilote automatique : la camera glisse vers sa
	lea	O_POS+12*CAMERA_OBJET(a5),a0	;  gauche (10 par pas) et suit le joueur
	move.l	#-$a00,d0
	bsr	v_ajout_fois
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_plus
	moveq	#CAMERA_OBJET,d0	; (0x26c90)
	lea	O_POS(a5),a0
	bra	p_orienter
.nm:	NONMOD	94
; Vue 10 (ejection) : dans la capsule, la camera est l'objet 6600.
p_vue_capsule:
	move.l	d4,-(sp)
	move.b	$6600(a5),d4
	ext.w	d4
	move.w	d4,d0
	moveq	#CAMERA_OBJET,d1
	bsr	F_27bc4
	OV	O_VIT,d4,a0,d0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.l	(sp)+,d4
	rts
; Vue 11 (ejection) : vers l'objet 6600, ramenee a 600 de lui si elle est plus pres ; puis sa
; vitesse.
p_vue_vers_capsule:
	ENTREE_L 24
	move.b	$6600(a5),d4
	ext.w	d4
	OV	O_POS,d4,a0,d0		; d = pos(t) - camera (-12)
	lea	-12(a6),a1
	bsr	v_copie
	lea	O_POS+12*CAMERA_OBJET(a5),a0
	bsr	v_moins
	lea	-12(a6),a0
	bsr	m_long
	cmp.l	#$25800,d0
	bge	.l
	lea	-12(a6),a0		; u = d normalise (0x2754f) x -600, + d
	lea	-24(a6),a1
	bsr	v_copie
	lea	-24(a6),a0
	movem.l	d1-d7,-(sp)
	bsr	vol_normaliser
	movem.l	(sp)+,d1-d7
	lea	-24(a6),a0
	move.l	#-$25800,d0
	bsr	v_fois
	lea	-12(a6),a0
	lea	-24(a6),a1
	bsr	v_plus
	lea	-24(a6),a0		; camera += u
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_plus
.l:	lea	-12(a6),a0		; avant = d
	lea	O_AVANT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	moveq	#CAMERA_OBJET,d0
	bsr	o_reorthonormer
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_plus
	SORTIE_L

; --- camera scriptee (overlay 0x4a3b0 ; ejection : script DGROUP:2544) ----------------------------
; d0.w = script : debut (0x4a6e5) : 3BCE = 1, camera immobile aux axes du monde, premieres
; commandes ; distance de coupure C42A = 100.
F_4a6e5:
	move.w	#1,$3bce(a5)
	move.w	d0,-(sp)
	lea	O_VIT+12*CAMERA_OBJET(a5),a0	; (0x26f4a)
	bsr	v_zero
	moveq	#CAMERA_OBJET,d0
	bsr	F_27ae2
	move.w	(sp)+,$9e9e(a5)
	bsr	F_4a3b0
	move.w	#$64,$c42a(a5)
	rts
; Commandes du script (9E9E) jusqu'a une attente (0x4a3b0) : -1 fin (3BCC = -1, 3BCE = 0), 0xE n :
; attendre n pas (BC08), 3 v : vue v sur l'objet 3BCC ; 0xD : fin du lot.
F_4a3b0:
	move.l	d4,-(sp)
.l:	moveq	#0,d4
	move.w	$9e9e(a5),d4
	move.w	(a5,d4.l),d0
	cmp.w	#-1,d0
	bne.s	.e
	move.w	#-1,$3bcc(a5)
	clr.w	$3bce(a5)
	bra.s	.f
.e:	cmp.w	#$e,d0
	bne.s	.c
	move.w	2(a5,d4.l),$bc08(a5)
	bra.s	.f
.c:	addq.w	#2,d4
	move.w	d4,$9e9e(a5)
	cmp.w	#3,d0
	bne.s	.a
	move.w	(a5,d4.l),d0
	addq.w	#2,d4
	move.w	d4,$9e9e(a5)
	move.w	$3bcc(a5),d1
	bsr	F_2a1a4
	bra.s	.d
.a:	cmp.w	#$10,d0			; (au-dela de 0x10 : rien)
	bhi.s	.d
	cmp.w	#$d,d0
	beq.s	.d
	bsr	cs_commande
.d:	moveq	#0,d4
	move.w	$9e9e(a5),d4
	cmp.w	#$d,(a5,d4.l)
	bne	.l
.f:	move.l	(sp)+,d4
	rts
; Commande d0.w du script (ses arguments : cs_arg) : 0 position de la camera (entiers), 1 ses
; rotations (lacet, tangage, roulis), 2 vitesse = avant x n, 9 objet 63 aux axes de la camera,
; tourne, vitesse de la camera + son avant x n, 0xA / 0xB / 0xC vitesse / axes / position de 3BCC.
cs_commande:
	tst.w	d0
	bne.s	.c1
	lea	O_POS+12*CAMERA_OBJET(a5),a0
	moveq	#3-1,d1
.p:	move.w	d1,-(sp)
	bsr	cs_arg
	lsl.l	#8,d0
	move.l	d0,(a0)+
	move.w	(sp)+,d1
	dbra	d1,.p
	rts
.c1:	cmp.w	#1,d0
	bne.s	.c2
	moveq	#CAMERA_OBJET,d0
	bra	cs_tourner
.c2:	cmp.w	#2,d0
	bne.s	.c9
	bsr	cs_arg
	lsl.l	#8,d0
	lea	O_AVANT+12*CAMERA_OBJET(a5),a0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.l	a1,a0
	bra	v_fois
.c9:	cmp.w	#9,d0
	bne.s	.ca
	moveq	#CAMERA_OBJET,d0
	moveq	#$3f,d1
	bsr	F_27bc4
	moveq	#$3f,d0
	bsr	cs_tourner
	bsr	cs_arg
	lsl.l	#8,d0
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	lea	O_AVANT+12*$3f(a5),a1
	bra	v_ajout_fois
.ca:	cmp.w	#$a,d0
	bne.s	.cb
	move.w	$3bcc(a5),d0
	OV	O_VIT,d0,a0,d1
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bra	v_copie
.cb:	cmp.w	#$b,d0
	bne.s	.cc
	move.w	$3bcc(a5),d0
	moveq	#CAMERA_OBJET,d1
	bra	F_27bc4
.cc:	cmp.w	#$c,d0
	bne.s	.nm
	move.w	$3bcc(a5),d0
	OV	O_POS,d0,a0,d1
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bra	v_copie
.nm:	NONMOD	201			; autre commande de la camera scriptee
; argument suivant du script -> d0.l (mot signe) ; garde a0-a1
cs_arg:	moveq	#0,d1
	move.w	$9e9e(a5),d1
	move.w	(a5,d1.l),d0
	ext.l	d0
	addq.w	#2,d1
	move.w	d1,$9e9e(a5)
	rts
; d0.w = objet : tourne de lacet, tangage, roulis (arguments du script ; 0x27d50, 0x27d1f, 0x27d81)
cs_tourner:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	cs_arg
	move.w	d0,d1
	move.w	d4,d0
	moveq	#1,d2
	bsr	p_tourner_objet
	bsr	cs_arg
	move.w	d0,d1
	move.w	d4,d0
	moveq	#0,d2
	bsr	p_tourner_objet
	bsr	cs_arg
	move.w	d0,d1
	move.w	d4,d0
	moveq	#2,d2
	bsr	p_tourner_objet
	move.l	(sp)+,d4
	rts
; A chaque pas (0x2988d, 3BCE = 1 ; 0x4a68d) : 0xD, rotations de la camera finies -> suite ; 0xE :
; une attente de moins (a 0 : suite).
F_4a68d:
	moveq	#0,d1
	move.w	$9e9e(a5),d1
	move.w	(a5,d1.l),d0
	cmp.w	#$d,d0
	bne.s	.e
	moveq	#0,d0
	move.w	$d24a(a5),d2
	cmp.w	$ca3a(a5),d2
	bne.s	.x
	moveq	#1,d0
.x:	cmp.w	$ce98(a5),d0
	beq.s	.f
	addq.w	#2,d1
	move.w	d1,$9e9e(a5)
	bra	F_4a3b0
.e:	cmp.w	#$e,d0
	bne.s	.f
	move.w	$bc08(a5),d0
	subq.w	#1,$bc08(a5)
	cmp.w	#1,d0
	bge.s	.f
	addq.w	#4,d1
	move.w	d1,$9e9e(a5)
	bra	F_4a3b0
.f:	rts
p_actionneur_camera:			; (0x29800 : vol_asservir sur les rotations de la camera)
	movem.l	d4-d7/a2,-(sp)
	lea	.axes(pc),a2
	moveq	#0,d7			; effort
	moveq	#3-1,d4
.e:	moveq	#0,d0
	move.w	(a2)+,d0
	moveq	#0,d1
	move.w	(a2)+,d1
	addq.l	#2,a2
	move.w	(a5,d0.l),d0
	sub.w	(a5,d1.l),d0
	bpl	.e1
	neg.w	d0
.e1:	add.w	d0,d7
	dbra	d4,.e
	lea	.axes(pc),a2
	moveq	#3-1,d4
.a:	moveq	#0,d5
	move.w	(a2)+,d5		; vitesse
	moveq	#0,d6
	move.w	(a2)+,d6		; vise
	moveq	#0,d3
	move.w	(a2)+,d3
	move.w	(a5,d3.l),d3		; maximum
	move.w	(a5,d5.l),d0
	move.w	(a5,d6.l),d1
	move.w	d7,d2
	movem.l	d4-d7/a2,-(sp)
	bsr	vol_asservir
	movem.l	(sp)+,d4-d7/a2
	move.w	d0,(a5,d5.l)
	move.w	d1,(a5,d6.l)
	dbra	d4,.a
	movem.l	(sp)+,d4-d7/a2
	rts
.axes:	dc.w	$bfbc,$d24a,$6601,$be14,$ca3a,$6603,$d226,$ce98,$6605
; Vue 4 (apres la mort du joueur) : la camera vise l'objet 6600 et glisse vers un point en
; arriere de lui, roulis aligne sur le sien.
p_vue_poursuite:
	ENTREE_L 24
	moveq	#CAMERA_OBJET,d4
	move.b	$6600(a5),d5
	ext.w	d5			; t
	OW	O_TYPE,d5,d0
	tst.w	d0
	beq	.pos
	lea	O_POS+12*CAMERA_OBJET(a5),a2	; cam
	OV	O_POS,d5,a3,d0
	move.l	a3,a0			; vers = pos(t) - cam (-12)
	lea	-12(a6),a1
	bsr	v_copie
	move.l	a2,a0
	lea	-12(a6),a1
	bsr	v_moins
	lea	O_AVANT(a5),a0		; p = avant du joueur normalise x (recul << 8) + pos(t)
	lea	-24(a6),a1
	bsr	v_copie
	lea	-24(a6),a0
	bsr	m_norm
	move.l	#-700<<8,d0
	tst.w	$c9d(a5)
	beq	.r
	move.l	#-500<<8,d0
.r:	lea	-24(a6),a0
	bsr	v_fois
	move.l	a3,a0
	lea	-24(a6),a1
	bsr	v_plus
	move.l	a2,a0			; d = p - cam
	lea	-24(a6),a1
	bsr	v_moins
	move.l	#25<<8,d0
	tst.w	$c9d(a5)
	beq	.l
	move.l	#7<<8,d0
.l:	lea	-24(a6),a0
	bsr	v_div
	lea	-24(a6),a0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
.m:	lea	-12(a6),a0		; moities jusqu'a |c| <= 0xF00
	moveq	#3-1,d0
.m1:	move.l	(a0),d1
	asr.l	#1,d1
	move.l	d1,(a0)+
	dbra	d0,.m1
	lea	-12(a6),a0
	moveq	#3-1,d0
.m2:	move.l	(a0)+,d1
	cmp.l	#-$f00,d1
	blt	.m
	cmp.l	#$f00,d1
	bgt	.m
	dbra	d0,.m2
	lea	-12(a6),a0
	lea	O_AVANT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.w	d4,d0
	bsr	o_reorthonormer
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27f90
	move.w	d0,$ce98(a5)
	beq	.pos
	bpl	.a
	neg.w	d0
.a:	cmp.w	#4,d0
	ble	.b
	move.w	#4,$6605(a5)
	bsr	p_actionneur_camera
	move.w	d4,d0
	bsr	o_rotations
	bra	.pos
.b:	clr.w	$ce98(a5)
	lea	O_HAUT(a5),a0
	lea	O_HAUT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
.pos:	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_plus
	SORTIE_L
; Un pas du vol : entretien, duree de vie, objets, camera, son (hors modele), compteur (0x5515).
F_5515:
	bsr	F_55be
	bsr	F_2acf9
	bsr	F_2b06b
	bsr	F_2988d
	move.l	#$8247,d0
	bsr	appel_affichage
	addq.w	#1,G_PAS(a5)
	rts
