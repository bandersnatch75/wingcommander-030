; depart.i - affichage du debut d'une etape en 68030 : ecran et contextes de texte poses au
; demarrage du jeu (init_ecran : 0x3fd1b, curseur 0xe3cb), chargement du cockpit (0x3f068 : images,
; table des vues, descripteurs, contextes, champs, tampons), cockpit a l'ecran (0x3ea73), couleurs
; (0x3e9f7) ; frontieres a la maniere du Falcon (monde.py : poignees, tas proche dans le DGROUP,
; tas lointain, tampon de la vue). pc_mot : mot du PC a une adresse quelconque du DGROUP (carte).
; Au pixel pres comme le modele (cockpit.py, instruments.py, monde.py). A inclure apres
; instruments.i.

TM_SEG		equ	$3DD4		; ([7A4C] : segment du pilote TM.DRV, comme monde.py)

	section	text

; --- frontieres -----------------------------------------------------------------------------------
; tas proche : d0.w = octets -> d0.w = adresse dans le DGROUP
alloc_proche:
	move.w	aff_proche,d1
	addq.w	#3,d0
	add.w	d1,d0
	and.w	#-2,d0
	move.w	d0,aff_proche
	move.w	d1,d0
	rts

; tas lointain : d0.w = octets -> d0.l = pointeur lointain (segment : 0)
alloc_loin:
	move.w	aff_loin,d1
	add.w	#15,d0
	lsr.w	#4,d0
	add.w	d1,d0
	move.w	d0,aff_loin
	move.w	d1,d0
	swap	d0
	clr.w	d0
	rts

; 0xdc35 : tampon de la vue (descripteur A812, decoupe deja posee) : segment VUE_SEG, table des
; lignes TABLE_VUE (PAS octets par ligne), rempli du fond
alloc_vue:
	lea	C_VUE(a5),a0
	move.w	#VUE_SEG,(a0)
	move.w	#TABLE_VUE,2(a0)
	clr.w	$c(a0)
	move.w	#VUE_SEG,$e(a0)
	move.w	$a(a0),d1		; y1
	moveq	#0,d0
	lea	TABLE_VUE(a5),a1
.t:	move.w	d0,(a1)+
	add.w	#PAS,d0
	dbra	d1,.t
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	bsr	coul_fond
	bra	tm_remplir

; taille de la sauvegarde de l'image d0.w du bloc d1.l (0xd2c2) -> d0.l
taille_image:
	move.l	d2,-(sp)
	exg	d0,d1
	bsr	image_adr		; (d1 = indice)
	beq.s	.nm
	move.w	(a0),d0			; largeur = droite + gauche + 1, + 3 sous 12
	add.w	2(a0),d0
	addq.w	#1,d0
	cmp.w	#$C,d0
	bhs.s	.a
	addq.w	#3,d0
.a:	move.w	4(a0),d1
	add.w	6(a0),d1
	addq.w	#1,d1
	mulu	d1,d0
	move.l	(sp)+,d2
	rts
.nm:	move.l	(sp)+,d2
	NONMOD	100

; --- contextes de texte --------------------------------------------------------------------------
; 0x74e5 : contexte d0.w, police d1.w (bloc du fichier 0, gardee en 9EB4 + 4 n), couleurs d2.b, d3.b
ctx_74e5:
	and.l	#$ffff,d0
	lea	(a5,d0.l),a1
	move.w	d1,d0
	lsl.w	#2,d0
	lea	$9EB4(a5,d0.w),a0
	tst.l	(a0)
	bne.s	.a
	poignee	#0,d1,d0
	move.l	d0,(a0)
.a:	move.l	(a0),6(a1)
	move.b	d2,$a(a1)
	move.b	d3,$b(a1)
	move.l	a1,d0
	sub.l	a5,d0
	move.w	d0,TX_CTX(a5)
	rts

; 0x3fd1b : contextes du demarrage (A890 : ecran entier ; 9EE6 : textes de la vue), ecran efface
init_3fd1b:
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	lea	C_ECRAN(a5),a0
	lea	$A83C(a5),a1
	moveq	#4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	move.w	#$A83C,$A890(a5)
	move.w	#$A8A6,$A89C(a5)
	move.w	#$A890,d0
	moveq	#1,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#C_VUE,$9EE6(a5)
	move.w	#$A8A6,$9EF2(a5)
	move.b	#2,$9EF6(a5)
	move.w	#$9EE6,d0
	moveq	#1,d1
	move.b	$2E1A(a5),d2
	moveq	#-1,d3
	bra	ctx_74e5

; 0xe3cb : curseur de la souris (image : bloc 0 d'ARROW.VGA, fichier 14), tampon a la taille de la
; plus grande de ses images, image 1 au repos
init_e3cb:
	movem.l	d4-d5,-(sp)
	poignee	#14,#0,d0
	move.l	d0,$84F7(a5)
	bsr	loin_adr
	move.l	(a0),d4			; nombre d'images
	moveq	#0,d5			; plus grande taille
.i:	subq.l	#1,d4
	bmi.s	.a
	move.w	d4,d0
	move.l	$84F7(a5),d1
	bsr	taille_image
	cmp.l	d5,d0
	bls.s	.i
	move.l	d0,d5
	bra.s	.i
.a:	move.w	d5,d0
	bsr	alloc_loin
	move.l	d0,$84FD(a5)
	move.w	#1,$84FB(a5)
	movem.l	(sp)+,d4-d5
	rts

; Ecran du jeu au demarrage (monde.init_ecran) : descripteur 9EA2 (ecran 320 x 200, table des
; lignes TABLE_VGA), [7A4C], contextes de texte, curseur ; tas proche et lointain.
init_ecran:
	move.w	#TAS_PROCHE,aff_proche
	move.w	#TAS_LOIN,aff_loin
	lea	TABLE_VGA(a5),a0
	moveq	#0,d0
	move.w	#200-1,d1
.t:	move.w	d0,(a0)+
	add.w	#PAS,d0
	dbra	d1,.t
	lea	C_ECRAN(a5),a0
	move.w	#$A000,(a0)+
	move.w	#TABLE_VGA,(a0)+
	clr.l	(a0)+
	move.w	#319,(a0)+
	move.w	#199,(a0)+
	clr.l	(a0)
	move.w	#TM_SEG,$7A4C(a5)
	bsr	init_3fd1b
	bra	init_e3cb

; --- chargement du cockpit (0x3f068) --------------------------------------------------------------
; 0x3efc2 : ecrans de gauche (9F36, contexte 9F02, mode 1) et de droite (9F4A, 9F24, mode 3 / 5)
ecrans_3efc2:
	lea	C_ECRAN(a5),a0
	lea	$9F4A(a5),a1
	moveq	#4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	lea	$9F4A(a5),a0
	lea	$9F36(a5),a1
	moveq	#4-1,d0
.d:	move.l	(a0)+,(a1)+
	dbra	d0,.d
	move.w	#$9F02,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#$9F36,$9F02(a5)
	move.w	#$A8A6,$9F0E(a5)
	moveq	#0,d0
	moveq	#1,d1
	bsr	f_22048
	clr.w	$CA46(a5)
	move.w	#$9F24,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#$9F4A,$9F24(a5)
	move.w	#$A8A6,$9F30(a5)
	moveq	#1,d0
	moveq	#5,d1
	tst.w	$3077(a5)
	beq.s	.m
	moveq	#3,d1
.m:	bsr	f_22048
	clr.w	$CA48(a5)
	rts

; plus grande taille de sauvegarde des images d0.w (premiere) a d1.w (derniere) du bloc d2.l ;
; a0 : table des indices (0 : suite d0..d1) -> d0.l
max_tailles:
	rts

; 0x3f068 : cockpit de la classe d0.w
aff_3f068:
	ENTREE
	move.w	d0,d4
	cmp.w	#1,$2E10(a5)
	bne.s	.a
	cmp.b	$BFF4(a5),d4
	beq	.f
	NONMOD	101			; (autre cockpit 0x3f459)
.a:	move.w	#1,$2E10(a5)
	move.b	d4,$BFF4(a5)
	move.b	d4,d0
	add.b	#$11,d0
	move.b	d0,$9D64(a5)
	clr.l	$8CB2(a5)		; (0x245ab)
	clr.l	$8CB6(a5)
	bsr	F_21aea
	moveq	#7-1,d0			; (0x21ccb)
.z:	clr.b	$8CA8(a5,d0.w)
	clr.b	I_DRAP(a5,d0.w)
	dbra	d0,.z
	tst.w	$8D96(a5)		; (0x5363)
	bgt	.nm1
	tst.w	C_VUE(a5)
	beq.s	.b
	clr.w	C_VUE(a5)		; (0xe101)
.b:	move.w	#$2DD0,d0		; images du cockpit
	move.b	$9D64(a5),d1
	ext.w	d1
	bsr	f_3e8f0
	move.w	d4,d0			; table des vues (bloc 6) dans le tas proche (0x724c)
	bsr	vues_cockpit
	move.l	a0,a2
	addq.l	#2,a2			; (destination prevue : E464)
	move.w	(a2)+,d5		; taille
	move.w	d5,d0
	bsr	alloc_proche
	move.w	d0,$9EB2(a5)
	and.l	#$ffff,d0
	lea	(a5,d0.l),a1
	bra.s	.cs
.cp:	move.b	(a2)+,(a1)+
.cs:	dbra	d5,.cp
	lea	C_ECRAN(a5),a0		; A854 = 9EA2
	lea	$A854(a5),a1
	moveq	#4-1,d0
.r:	move.l	(a0)+,(a1)+
	dbra	d0,.r
	bsr	ecrans_3efc2
	move.w	#$9EC4,d0
	moveq	#2,d1
	move.b	$2E1C(a5),d2
	move.b	$2E16(a5),d3
	bsr	ctx_74e5
	move.w	#C_ECRAN,$9EC4(a5)
	move.w	#$9EC4,TX_CTX(a5)
	move.b	$BFF4(a5),d5
	ext.w	d5
	lsl.w	#2,d5			; 4 k
	lea	.champs(pc),a2
.ch:	move.w	(a2)+,d0		; champ
	bmi.s	.ch2
	move.w	(a2)+,d1		; table des positions
	add.w	d5,d1
	lea	(a5,d1.w),a0
	lea	$9EC4(a5),a1
	move.w	(a0),2(a1)		; (0xd83e : x, y)
	move.w	2(a0),4(a1)
	move.w	#$9EC4,d1
	bsr	champ_21838
	bra.s	.ch
.ch2:	move.b	$BFF4(a5),d0		; points d'accroche
	ext.w	d0
	lsl.w	#3,d0
	lea	$470C(a5,d0.w),a0
	lea	$9F3A(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	lea	$4734(a5,d0.w),a0
	lea	$9F4E(a5),a1
	move.l	(a0)+,(a1)+
	move.l	(a0),(a1)
	tst.l	$A88C(a5)
	bne	.nm2
	move.w	#$2DB2,d0		; images (fichier par defaut 0)
	moveq	#0,d1
	bsr	f_3e8f0
	moveq	#2,d0			; tampon du point de navigation (tas proche)
	move.l	$A84C(a5),d1
	bsr	taille_image
	bsr	alloc_proche
	move.w	#SEG_DS,$8CBE(a5)
	move.w	d0,$8CC0(a5)
	clr.l	$769(a5)		; armes : tampon de l'image qui part (769, 76B : mots)
	moveq	#0,d6
	moveq	#0,d7
.w:	move.b	$C472(a5),d0
	ext.w	d0
	cmp.w	d0,d7
	bge.s	.w2
	move.w	d7,d0
	mulu	#5,d0
	move.w	$C473(a5,d0.l),d2
	move.w	d2,d0
	mulu	#$6F,d0
	cmp.w	#$B,$49DE(a5,d0.l)
	bne.s	.wn
	move.w	d2,d0
	sub.w	#$18,d0
	add.w	d0,d0
	addq.w	#1,d0
	move.l	$A864(a5),d1
	bsr	taille_image
	cmp.w	d6,d0
	ble.s	.wn
	move.w	d0,d6
.wn:	addq.w	#1,d7
	bra.s	.w
.w2:	tst.w	d6
	beq.s	.x
	move.w	d6,d0
	bsr	alloc_loin
	swap	d0
	move.l	d0,$769(a5)
.x:	clr.l	$75F(a5)		; curseur des messages
	tst.l	$763(a5)
	beq.s	.y
	moveq	#0,d6
	moveq	#0,d7
.y1:	move.w	d7,d0
	move.l	$763(a5),d1
	bsr	taille_image
	cmp.w	d6,d0
	ble.s	.y2
	move.w	d0,d6
.y2:	addq.w	#1,d7
	cmp.w	#8,d7
	blt.s	.y1
	tst.w	d6
	beq.s	.y
	move.w	d6,d0
	bsr	alloc_loin
	move.l	d0,$75F(a5)
.y:	clr.l	$926(a5)
	moveq	#0,d6
	moveq	#0,d7
.z1:	move.w	d7,d0
	move.l	$A864(a5),d1
	bsr	taille_image
	cmp.w	d6,d0
	ble.s	.z2
	move.w	d0,d6
.z2:	addq.w	#1,d7
	cmp.w	#9,d7
	blt.s	.z1
	tst.w	d6
	beq.s	.z3
	move.w	d6,d0
	bsr	alloc_loin
	move.l	d0,$926(a5)
.z3:	moveq	#20,d0			; (0x22ff2)
.p:	clr.w	I_PX(a5,d0.w)
	subq.w	#2,d0
	bgt.s	.p
	move.w	#-1,$77B(a5)
	bsr	textes_radio		; (0x3118d)
	clr.b	$ADE(a5)
	move.w	#8,$767(a5)
	clr.b	$AE0(a5)
	cmp.w	#2,$9D86(a5)
	beq.s	.ae
	cmp.l	#$59D8,$9D88(a5)
	ble.s	.f
.ae:	move.b	#1,$AE0(a5)
.f:	SORTIE
.nm1:	NONMOD	102			; (0x26004)
.nm2:	NONMOD	103
.champs:	dc.w	4,$46BC,5,$46D0,2,$46E4,3,$46F8,-1

; 0x3118d (preparation de la mission) : textes radio des pilotes nommes des 32 fiches (classe 6EA0 - 5 :
; 0-7, et au-dela de 8 : parleur - 1 et drapeaux du pilote 0x44dc4), puis des parleurs 13 et 12
; (Kilrathi, Confederation) ; visages non charges (comme l'original sans memoire paginee : AE0 = 0)
textes_radio:
	ENTREE
	moveq	#0,d4
.l:	move.w	d4,d0
	mulu	#$2A,d0
	move.w	$6EA0(a5,d0.l),d5
	subq.w	#5,d5
	bmi.s	.n
	cmp.w	#8,d5
	beq.s	.n
	bgt.s	.g
	move.w	d5,d0
	bsr.s	textes_parleur
	bra.s	.n
.g:	move.w	d5,d0
	subq.w	#1,d0
	bsr.s	textes_parleur
	move.w	d5,d0			; (0x44dc4)
	sub.w	#9,d0
	moveq	#$1A,d1
	bsr	F_44d2b
	move.w	d5,d0
	sub.w	#9,d0
	moveq	#$20,d1
	bsr	F_44d44
.n:	addq.w	#1,d4
	cmp.w	#32,d4
	blt.s	.l
	moveq	#$D,d0
	bsr.s	textes_parleur
	moveq	#$C,d0
	bsr.s	textes_parleur
	SORTIE

; 0x3107a : d0.w = p : les 11 textes radio du parleur p (COMMUNIC.DAT, dans mission.bin : 80 octets
; par texte, 11 par parleur), chacun dans le tas lointain (sa longueur + 1), pointeurs en 8ED6 + 0x2C p
; + 4 k ; un parleur deja charge : textes recopies a la meme place (l'original les rend et les
; realloue)
textes_parleur:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5			; k
.l:	move.l	donnees_mission+16,d0
	lea	donnees_mission,a2
	add.l	d0,a2
	move.w	d4,d0
	mulu	#$370,d0
	add.l	d0,a2
	move.w	d5,d0
	mulu	#$50,d0
	add.l	d0,a2			; texte
	moveq	#0,d6			; longueur (80 au plus)
.n:	cmp.w	#$50,d6
	beq.s	.m
	tst.b	(a2,d6.w)
	beq.s	.m
	addq.w	#1,d6
	bra.s	.n
.m:	move.w	d4,d0
	mulu	#$2C,d0
	lea	$8ED6(a5,d0.l),a3
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	d0,a3
	tst.l	(a3)
	bne.s	.h
	move.w	d6,d0
	addq.w	#1,d0
	bsr	alloc_loin
	move.l	d0,(a3)
.h:	move.l	(a3),d0
	bsr	loin_adr
	move.w	d6,d0
	bra.s	.c1
.c:	move.b	(a2)+,(a0)+
.c1:	dbra	d0,.c
	clr.b	(a0)
	addq.w	#1,d5
	cmp.w	#11,d5
	blt.s	.l
	SORTIE

; --- cockpit a l'ecran (0x3ea73) -------------------------------------------------------------------
; 0x3e9f7 : couleurs des voyants (B9 a BE) et du fond de la vue depuis 2E00 (DAC)
couleurs_3e9f7:
	lea	$2E00(a5),a0
	lea	$A868(a5),a1
	moveq	#6-1,d1
.c:	move.l	(a0),(a1)
	move.w	4(a0),4(a1)
	addq.l	#6,a1
	dbra	d1,.c
	lea	$9EFC(a5),a1
	move.l	(a0),(a1)
	move.w	4(a0),4(a1)
	move.w	#8,$9F00(a5)
	move.w	#$B9,d0
	lea	$A868(a5),a0
	moveq	#6-1,d1
.d:	bsr	dac_mot
	addq.l	#6,a0
	addq.w	#1,d0
	dbra	d1,.d
	moveq	#0,d0
	move.b	C_FOND(a5),d0
	lea	$9EFC(a5),a0
	bra	dac_mot

; registre d0.w du DAC <- octets bas des mots (a0), 2(a0), 4(a0)
dac_mot:
	move.l	a1,-(sp)
	move.w	d0,-(sp)
	mulu	#3,d0
	lea	aff_dac,a1
	add.l	d0,a1
	move.b	1(a0),d0
	and.b	#$3f,d0
	move.b	d0,(a1)+
	move.b	3(a0),d0
	and.b	#$3f,d0
	move.b	d0,(a1)+
	move.b	5(a0),d0
	and.b	#$3f,d0
	move.b	d0,(a1)
	move.w	#1,aff_dac_change
	move.w	(sp)+,d0
	move.l	(sp)+,a1
	rts

; 0x245c7 : quatre voyants fixes (bloc 4 du fichier du cockpit)
voyants_245c7:
	movem.l	d4-d5,-(sp)
	tst.l	$75B(a5)
	bne.s	.a
	move.b	$9D64(a5),d0
	ext.w	d0
	poignee	d0,#4,d1
	move.l	d1,$75B(a5)
.a:	move.b	$BFF4(a5),d5
	ext.w	d5
	lsl.w	#4,d5
	moveq	#0,d4
.i:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#1,$8CB2(a5,d0.w)
	bne.s	.n
	move.w	d4,d0
	lsl.w	#2,d0
	add.w	d5,d0
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.l	$75B(a5),p_img
	move.w	$7BA(a5,d0.w),d2
	move.w	$7B8(a5,d0.w),d1
	move.w	d4,d0
	bsr	image_en
.n:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.i
	clr.l	$75B(a5)		; (0x70c4)
	movem.l	(sp)+,d4-d5
	rts

; 0x5386 : tampon de la vue alloue (0xdc35), s'il n'existe pas
vue_5386:
	tst.w	$C2(a5)
	beq.s	.f
	tst.w	C_VUE(a5)
	bne.s	.f
	bra	alloc_vue
.f:	rts

; 0x3ea73 : vue d0.w du cockpit (0 au debut de l'etape)
aff_3ea73:
	ENTREE
	move.w	d0,d4
	tst.w	$8D96(a5)		; (message radio en cours : arrete, 0x26004)
	ble.s	.r0
	bsr	radio_26004
.r0:	cmp.b	$3BEE(a5),d4
	bne.s	.a
	tst.w	C_VUE(a5)
	beq	.v
	bsr	aff_remplir_vue
	bra	.f
.v:	bsr	vue_5386
	bra	.f
.a:	tst.w	C_VUE(a5)		; (0x5363)
	beq.s	.b
	clr.w	C_VUE(a5)
.b:	lea	C_ECRAN(a5),a0		; 9EA2 sauve, decoupe de l'ecran entier
	lea	ea_sauve,a1
	moveq	#4-1,d0
.s:	move.l	(a0)+,(a1)+
	dbra	d0,.s
	clr.l	$9EA6(a5)
	move.w	#$13F,$9EAA(a5)
	move.w	#$C7,$9EAC(a5)
	move.w	#$A83C,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	move.b	d4,$3BEE(a5)
	move.b	$BFF4(a5),d0
	add.b	#$11,d0
	move.b	d0,$9D64(a5)
	tst.w	d4
	bne	.v4
	move.w	#C_ECRAN,p_desc
	move.l	$9D66(a5),d0
	bne.s	.c
	move.b	$9D64(a5),d1
	ext.w	d1
	poignee	d1,#0,d0
.c:	move.l	d0,p_img
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	bsr	image_en
	bsr	couleurs_3e9f7
	bsr	voyants_245c7
	moveq	#7-1,d0			; (0x21ccb)
.z:	clr.b	$8CA8(a5,d0.w)
	clr.b	I_DRAP(a5,d0.w)
	dbra	d0,.z
	clr.w	$CA46(a5)
	clr.w	$CA48(a5)
	bsr	ecrans_24a1f
	bsr	radar_23013
	tst.l	$A88C(a5)
	bne	.nm3
	moveq	#0,d0
	bsr	F_87c1
	move.w	#1,$C2(a5)
	clr.l	$A816(a5)
	move.w	$3BE0(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81A(a5)
	move.w	$3BE2(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81C(a5)
	bsr	vue_5386
	lea	ea_sauve,a0
	lea	C_ECRAN(a5),a1
	moveq	#4-1,d0
.r:	move.l	(a0)+,(a1)+
	dbra	d0,.r
.f:	SORTIE
.v4:	moveq	#5,d5			; plein ecran : 6 (mort) 320 x 200, geometrie 5
	cmp.w	#6,d4
	beq.s	.v4g
	cmp.w	#7,d4			; 7 (capsule d'ejection) : COCKPIT.VGA bloc 7 (ou 9D7A),
	bne.s	.v4a			;  geometrie 0 de la table de la capsule (9EB2)
	moveq	#0,d5
	move.w	#C_ECRAN,p_desc
	move.l	$9D7A(a5),d0
	bne.s	.v4c
	poignee	#8,#7,d0
	bra.s	.v4c
.v4a:	cmp.w	#4,d4			; 4 (pilote automatique) 320 x 128 en y = 24 : cadre
	bne	.nm2			;  (COCKPIT.VGA bloc 6, si 2E06 = 1)
	moveq	#4,d5
	cmp.w	#1,$2E06(a5)
	bne.s	.v4g
	move.w	#C_ECRAN,p_desc
	move.l	$9D76(a5),d0
	bne.s	.v4c
	poignee	#8,#6,d0
.v4c:	move.l	d0,p_img
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	bsr	image_en
.v4g:	move.w	d5,d0
	bsr	F_87c1
	move.w	#1,$C2(a5)
	clr.l	$A816(a5)
	move.w	$3BE0(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81A(a5)
	move.w	$3BE2(a5),d0
	subq.w	#1,d0
	move.w	d0,$A81C(a5)
	bsr	vue_5386
	lea	ea_sauve,a0
	lea	C_ECRAN(a5),a1
	moveq	#4-1,d0
.r4:	move.l	(a0)+,(a1)+
	dbra	d0,.r4
	bra	.f
.nm2:	NONMOD	105			; (autre vue du cockpit)
.nm3:	NONMOD	106			; (0x243eb)

; --- mot du PC a une adresse quelconque (carte) -------------------------------------------------
; d0.w = adresse dans le DGROUP -> d0.w = mot petit-boutiste du PC qui y est (les champs de la
; carte sont en ordre 68000 : aff_carte donne, pour chaque octet du PC, sa place dans a5)
pc_mot:
	movem.l	d1/a0,-(sp)
	move.l	aff_carte,a0
	and.l	#$ffff,d0
	move.w	d0,d1
	addq.w	#1,d1
	move.w	(a0,d1.l*2),d1		; place de l'octet haut
	move.w	(a0,d0.l*2),d0		; place de l'octet bas
	and.l	#$ffff,d0
	and.l	#$ffff,d1
	move.b	(a5,d1.l),d1
	lsl.w	#8,d1
	move.b	(a5,d0.l),d1
	move.w	d1,d0
	movem.l	(sp)+,d1/a0
	rts

; aff_carte (64 K mots) depuis la carte d'images.bin (fichier $FFFF, bloc 2 : (adresse, nombre,
; taille) en mots, fin 0)
init_carte:
	move.l	aff_carte,a0
	moveq	#0,d0
.i:	move.w	d0,(a0)+
	addq.l	#1,d0
	cmp.l	#$10000,d0
	blo.s	.i
	move.l	#$FFFF0003,d0		; (poignee : fichier $FFFF, bloc 2)
	bsr	images_bloc
	move.l	aff_carte,a1
.e:	move.w	(a0)+,d0		; adresse
	beq.s	.f
	move.w	(a0)+,d1		; nombre
	move.w	(a0)+,d2		; taille (2 ou 4)
	subq.w	#1,d1
.k:	moveq	#0,d3
	move.w	d0,d3
	cmp.w	#2,d2
	bne.s	.l
	move.w	d3,d4
	addq.w	#1,d4
	move.w	d4,(a1,d3.l*2)		; octet bas du PC -> +1
	move.w	d3,2(a1,d3.l*2)		; octet haut -> +0
	bra.s	.n
.l:	move.w	d3,d4
	addq.w	#3,d4
	move.w	d4,(a1,d3.l*2)
	subq.w	#1,d4
	move.w	d4,2(a1,d3.l*2)
	subq.w	#1,d4
	move.w	d4,4(a1,d3.l*2)
	move.w	d3,6(a1,d3.l*2)
.n:	add.w	d2,d0
	dbra	d1,.k
	bra.s	.e
.f:	rts

; d0.l = ($FFFF << 16) + bloc + 1 : entree speciale d'images.bin -> a0 (sans le cache des poignees)
images_bloc:
	move.l	d0,d1
	subq.w	#1,d1
	move.l	aff_images,a0
	move.w	(a0)+,d2
	subq.w	#1,d2
.e:	cmp.w	#$FFFF,(a0)
	bne.s	.n
	cmp.w	2(a0),d1
	beq.s	.ok
.n:	lea	16(a0),a0
	dbra	d2,.e
	NONMOD	107
.ok:	move.l	8(a0),d0
	move.l	aff_images,a0
	add.l	d0,a0
	rts

; Affichage pret : images.bin en aff_images, tampons aff_ecran / aff_vue / aff_tas, aff_carte
; (128 Ko) ; table de recoloriage, palette de depart, trigonometrie de SUPERTM, carte.
init_affichage:
	movem.l	d2-d4/a2,-(sp)
	move.l	#$FFFF0001,d0		; recoloriage des caracteres
	bsr	images_bloc
	lea	aff_recol,a1
	move.w	#256-1,d0
.r:	move.b	(a0)+,(a1)+
	dbra	d0,.r
	move.l	#$FFFF0002,d0		; palette (768 octets)
	bsr	images_bloc
	lea	aff_dac,a1
	move.w	#768-1,d0
.p:	move.b	(a0)+,(a1)+
	dbra	d0,.p
	move.w	#1,aff_dac_change
	move.l	#$FFFF0004,d0		; |cos|, |sin| de SUPERTM (2 x 360 octets)
	bsr	images_bloc
	move.l	a0,ech_trig
	bsr	init_carte
	clr.l	aff_derp
	clr.w	ech_etat
	clr.l	tx_cle_p
	clr.l	tx_pol_cle
	bsr	txg_vider
	clr.w	sf_desc
	sf	txm_n
	bsr	jg_vider
	ifd	SCORE_ECRAN
	sf	sc_ok
	endc
	bsr	vz_effacer_tout
	bsr	ec_effacer
	bsr	aff_hache_init
	bsr	poignees_init
	movem.l	(sp)+,d2-d4/a2
	rts

	section	bss
aff_proche:	ds.w	1
aff_loin:	ds.w	1
ea_sauve:	ds.l	4
aff_carte:	ds.l	1		; table de 64 K mots
aff_dac:	ds.b	768		; registres du DAC (6 bits)
aff_dac_change:	ds.w	1
	even
	section	text
