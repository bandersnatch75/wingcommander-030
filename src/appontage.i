; appontage.i - appontage sur le porte-avions (AE = 1 ; 0x40514 : 0x3f459, 0x3c22e(662E) ; modele :
; mission.F_3c22e), lutins des scenes (overlay 0x38ea0 : 0x39424, 0x392a5 ; table DGROUP:2042)
; Vaisseaux 0-9 retires (0x30d62), musique ; camera scriptee (DGROUP:264A : vue 15) ; 100 pas : le
; pont vu de dessus (SCRAMBLE.VGA bloc 8, a la place de l'image du porte-avions) et le chasseur (image
; de la classe C242), objets 0 et s dessines a des places imposees a l'ecran (ACC4 / AD44, echelle
; B8F6), pas faits ici ; puis la camera sur le porte-avions, 35 pas dans le hangar (lutins 0, 1, 3, 4 :
; SCRAMBLE.VGA bloc 4 ; chasseur a l'echelle 0x6000 / n), 50 pas d'arrivee (tables 260A, 261C).
; Avec AFFICHAGE (mort.i).

	section	text

LUTINS	equ	$2042			; lutins : 0x16 octets chacun (voir F_392a5)

; d0.w = i : lutin i dessine (0x392a5) : animation (script [+B], un octet par mot : 0x00-0x3F image
; suivante, 0x40 recul, 0x80 | n saut a n ; +9 : image courante, FF : fixe), image + base (+8),
; position (+0, +2) += deplacement (+4, +6), a (9AE6, 9AE8) pres ; SUPERTM ([9AAE] ; image +D,
; angle +11, echelle +13, drapeaux +15).
F_392a5:
	ENTREE
	mulu	#$16,d0
	lea	LUTINS(a5,d0.l),a2
	moveq	#0,d5			; f
	cmp.b	#$ff,9(a2)
	beq.s	.d
	move.b	9(a2),d4
	addq.b	#1,d4			; n
.l:	moveq	#0,d0
	move.w	$b(a2),d0
	move.b	d4,d1
	ext.w	d1
	add.w	d1,d1
	add.w	d1,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d5
	move.b	d5,d1
	and.b	#$c0,d1
	bne.s	.g4
	addq.b	#1,9(a2)
	bra.s	.d
.g4:	cmp.b	#$40,d1
	bne.s	.g8
	clr.b	$a(a2)
	subq.b	#1,d4
	bra.s	.l
.g8:	cmp.b	#$80,d1
	bne.s	.l			; (0xC0 : sans fin, comme l'original)
	move.b	d5,d4
	and.b	#$3f,d4
	move.b	d4,9(a2)
	bra.s	.l
.d:	add.b	8(a2),d5
	ext.w	d5
	move.w	4(a2),d0
	add.w	d0,(a2)
	move.w	6(a2),d0
	add.w	d0,2(a2)
	move.w	$9aae(a5),p_desc
	clr.w	p_dclip
	move.w	$9ae6(a5),d0
	add.w	(a2),d0
	move.w	d0,p_x
	move.w	$9ae8(a5),d0
	add.w	2(a2),d0
	move.w	d0,p_y
	move.l	$d(a2),p_img
	move.w	d5,p_idx
	move.w	$11(a2),p_angle
	move.w	$13(a2),p_ech
	move.b	$15(a2),d0
	ext.w	d0
	move.w	d0,p_drap
	bsr	su_dessiner
	SORTIE

; a0 -> i, x, y, dx, dy, echelle, angle, drapeaux (mots), d0.l = image : lutin i (0x39424) ;
; animation remise au debut (+9 = 0) sauf s'il est fixe.
F_39424:
	move.w	(a0)+,d1
	mulu	#$16,d1
	lea	LUTINS(a5,d1.l),a1
	move.w	(a0)+,(a1)
	move.w	(a0)+,2(a1)
	move.w	(a0)+,4(a1)
	move.w	(a0)+,6(a1)
	move.l	d0,$d(a1)
	cmp.b	#$ff,9(a1)
	beq.s	.f
	clr.b	9(a1)
.f:	move.w	(a0)+,$13(a1)
	move.w	(a0)+,$11(a1)
	move.w	(a0)+,d0
	move.b	d0,$15(a1)
	rts

; image d2.l / d3.w a l'echelle d4.w en (d0.w, d1.w) dans la vue (A812), sans angle ni drapeau.
ap_su_vue:
	move.w	#$a812,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d4,p_ech
	clr.w	p_drap
	bra	su_dessiner

; Appontage (0x3c22e) : d0.w = s (le porte-avions).
F_3c22e:
	ENTREE
	sf	aff_sauter		; (images de la cinematique toutes dessinees)
	move.w	d0,d5			; s
	move.w	#$b4,ap_e
	clr.w	$2e06(a5)
	moveq	#1,d4
.e:	move.w	d4,d0
	bsr	f_30afb
	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.e
	moveq	#0,d4			; vaisseaux 0-9 retires (0x30d62)
.r:	move.w	d4,d0
	bsr	F_286e6
	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.r
	move.l	#$83f6,d0
	bsr	appel_affichage
	move.l	#$3f764,d0		; (sons de la carte, musique : sans effet ici)
	bsr	appel_affichage
	move.l	#$7eeb,d0
	bsr	appel_affichage
	poignee	#1,#8,d0		; pont
	move.l	d0,ap_pont
	poignee	#1,#4,d0		; hangar
	move.l	d0,ap_hangar
	move.w	$c242(a5),d0		; chasseur : image de la classe C242
	mulu	#$6f,d0
	move.l	$4a43(a5,d0.l),ap_img
	move.w	#$a812,$9aae(a5)
	move.w	d5,$3bcc(a5)
	move.w	#$264a,d0
	bsr	F_4a6e5
	move.w	#$208,$9ae6(a5)
	move.w	#$40,$9ae8(a5)
	moveq	#$14,d6			; x
	moveq	#$40,d7			; y
	move.l	ap_img,$c754(a5)
	clr.w	$b7ca(a5)
	move.w	#$24,$bb02(a5)
	move.w	#$b4,$beb2(a5)
	move.w	#$12c,$b862(a5)
	OLS	$c754,d5,ap_pont,d0
	OWS	$b7ca,d5,#0,d0
	OWS	$bb02,d5,#3,d0
	OWS	$beb2,d5,#0,d0
	OWS	$b8f6,d5,#$100,d0
	OWS	$b862,d5,#$7d0,d0
	move.w	#$14,ap_n
	move.w	#1,$b0(a5)
	moveq	#0,d4			; pas
.a:	clr.w	O_TYPE(a5)
	OWS	O_TYPE,d5,#0,d0
	bsr	F_2988d
	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.a3
	move.w	$b2(a5),$b0(a5)
	addq.w	#1,$c752(a5)
	bsr	F_556c
	move.l	#$5415,d0
	bsr	appel_affichage
	bsr	F_2acf9
	bsr	F_2b06b
	bsr	F_28d7b
	bsr	F_2a9a6
	cmp.w	#$18,d4			; y et image du chasseur (25C2, 25F2)
	bge.s	.a1
	move.w	d4,d0
	add.w	d0,d0
	add.w	$25c2(a5,d0.w),d7
	move.b	$25f2(a5,d4.w),d0
	bra.s	.a2
.a1:	cmp.w	#$30,d4
	bge.s	.a4
	moveq	#$2f,d1
	sub.w	d4,d1
	move.w	d1,d0
	add.w	d0,d0
	sub.w	$25c2(a5,d0.w),d7
	move.b	$25f2(a5,d1.w),d0
.a2:	ext.w	d0
	move.w	d0,$bb02(a5)
.a4:	moveq	#0,d0			; echelle = (C6D2 << 4) / n (non signes, 16 bits)
	move.w	$c6d2(a5),d0
	lsl.w	#4,d0
	divu	ap_n,d0
	move.w	d0,$b8f6(a5)
	move.w	d6,d0
	sub.w	$3be4(a5),d0
	move.w	d0,O_ECRAN_X(a5)
	move.w	d7,d0
	sub.w	$3be6(a5),d0
	move.w	d0,$ad44(a5)
	move.w	$9ae6(a5),d0
	sub.w	$3be4(a5),d0
	OWS	O_ECRAN_X,d5,d0,d1
	move.w	$9ae8(a5),d0
	sub.w	$3be6(a5),d0
	OWS	$ad44,d5,d0,d1
	move.w	#$c,O_TYPE(a5)
	OWS	O_TYPE,d5,#$c,d0
	move.l	#$8818,d0
	bsr	appel_affichage
	move.l	#$8939,d0
	bsr	appel_affichage
	move.l	#$53bb,d0
	bsr	appel_affichage
.a3:	addq.w	#1,$c0b8(a5)
	subq.w	#2,$9ae6(a5)
	addq.w	#2,d6
	addq.w	#2,ap_n
	add.w	#$a,$b862(a5)
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_plus
	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#$64,d4
	blt	.a
	clr.w	O_TYPE(a5)
	OWS	O_TYPE,d5,#0,d0
	move.w	d5,d0			; camera sur le porte-avions
	moveq	#CAMERA_OBJET,d1
	bsr	F_27bc4
	OV	O_POS,d5,a0,d0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	OW	O_RAYON,d5,d0
	move.w	d0,$c42a(a5)
	clr.w	$9ae6(a5)
	clr.w	$9ae8(a5)
	move.w	#$c8,d6
	moveq	#$20,d7
	move.w	#$64,ap_n
	lea	.l0(pc),a0		; lutins du hangar
	move.l	ap_hangar,d0
	bsr	F_39424
	lea	.l1(pc),a0
	move.l	ap_hangar,d0
	bsr	F_39424
	lea	.l3(pc),a0
	move.l	ap_hangar,d0
	bsr	F_39424
	lea	.l4(pc),a0
	move.l	ap_hangar,d0
	bsr	F_39424
	bsr	aff_son			; (son 0x5a6 ; poignee : 0 ici, sans suite)
	move.w	#$3c,ap_bx
	move.w	#$a,ap_by
	clr.w	ap_q
	move.w	#1,$b0(a5)
	moveq	#0,d4
.b:	moveq	#CAMERA_OBJET,d0	; la camera tourne (lacet -1)
	moveq	#-1,d1
	moveq	#1,d2
	bsr	p_tourner_objet
	bsr	F_6d7d
	tst.w	d0
	beq.s	.b2
	move.l	#$6000,d0		; echelle du chasseur = 0x6000 / n
	divs	ap_n,d0
	move.w	d0,ap_q
	bsr	ap_scene
.b2:	addq.w	#2,$9ae6(a5)
	addq.w	#4,ap_e
	subq.w	#1,ap_n
	subq.w	#2,d6
	addq.w	#1,d7
	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#$23,d4
	blt.s	.b
	move.w	#1,$b0(a5)
	moveq	#0,d4
.c:	bsr	F_6d7d
	tst.w	d0
	beq.s	.c1
	bsr	ap_scene
.c1:	addq.w	#1,d4			; k
	cmp.w	#9,d4
	bge.s	.c2
	move.w	d4,d0
	lsl.w	#2,d0
	add.w	$260a(a5,d0.w),d6
	add.w	$260c(a5,d0.w),d7
	bra.s	.c3
.c2:	cmp.w	#$17,d4
	bge.s	.c3
	cmp.w	#9,d4
	bne.s	.c4
	bsr	aff_son			; (son 0x56e)
.c4:	move.w	d4,d0
	add.w	d0,d0
	add.w	$261c(a5,d0.w),d7
.c3:	cmp.w	#$17,d4
	bne.s	.c5
	bsr	aff_son			; (son 0x5ae ; 0x8494 : sans effet ici)
.c5:	addq.w	#1,ap_bx
	moveq	#0,d0
	move.w	d4,d0
	divu	#7,d0
	swap	d0
	tst.w	d0
	bne.s	.c6
	subq.w	#1,ap_by
.c6:	bsr	m_image_cine
	cmp.w	#$32,d4
	blt	.c
	move.l	#$83f6,d0
	bsr	appel_affichage
	move.l	#$7f11,d0
	bsr	appel_affichage
	move.l	#$3f7b4,d0
	bsr	appel_affichage
	moveq	#0,d0
	bsr	f_30afb
	clr.w	$3bce(a5)
	move.w	#1,$2e06(a5)
	moveq	#0,d0
	SORTIE
.l0:	dc.w	0,$64,$50,1,0,$100,0,0
.l1:	dc.w	1,$74,$82,0,0,$100,0,0
.l3:	dc.w	3,$12c,$6e,-4,0,$c0,0,$10
.l4:	dc.w	4,$12d,$6e,-4,0,$c0,0,$10

; une image du hangar (0x3c22e : boucles 2 et 3) : pont (images 0, 1), lutin 0, chasseur a
; l'echelle ap_q en (d6, d7), lutins 3, 4, 1, hangar (images 0x10, 8), pont (image 2 en ap_e) ; vue
; recopiee (0x53bb).
ap_scene:
	move.w	$9ae6(a5),d0
	add.w	#$ef,d0
	move.w	$9ae8(a5),d1
	move.l	ap_pont,d2
	moveq	#0,d3
	bsr	m_image_vue
	move.w	$9ae6(a5),d0
	add.w	#$f0,d0
	move.w	$9ae8(a5),d1
	move.l	ap_pont,d2
	moveq	#1,d3
	bsr	m_image_vue
	moveq	#0,d0
	bsr	F_392a5
	move.w	d6,d0
	move.w	d7,d1
	move.l	ap_img,d2
	moveq	#$10,d3
	move.w	d4,-(sp)
	move.w	ap_q,d4
	bsr	ap_su_vue
	move.w	(sp)+,d4
	moveq	#3,d0
	bsr	F_392a5
	moveq	#4,d0
	bsr	F_392a5
	moveq	#1,d0
	bsr	F_392a5
	move.w	$9ae6(a5),d0
	add.w	ap_bx,d0
	move.w	$9ae8(a5),d1
	add.w	ap_by,d1
	move.l	ap_hangar,d2
	moveq	#$10,d3
	bsr	m_image_vue
	move.w	$9ae6(a5),d0
	add.w	#$50,d0
	move.w	$9ae8(a5),d1
	add.w	#$86,d1
	move.l	ap_hangar,d2
	moveq	#8,d3
	bsr	m_image_vue
	move.w	ap_e,d0
	move.w	$9ae8(a5),d1
	move.l	ap_pont,d2
	moveq	#2,d3
	bsr	m_image_vue
	move.l	#$53bb,d0
	bra	appel_affichage

; Fin du vol avec AE = 1 (0x40514) : cockpit rendu (0x3f459), appontage sur 662E, AE = 0, 662E = -1,
; fin de la mission (0x3f63c : fin_mission.i), debriefing (0x39c55(0x6f38()) : debriefing.i), fiches
; et bilan (0x40143, 0x40301). (Les scenes qui suivent : a faire.)
F_appontage:
	bsr	F_3f459
	move.w	$662e(a5),d0
	bsr	F_3c22e
	clr.w	$ae(a5)
	move.w	#-1,$662e(a5)
	bsr	F_3f63c
	bsr	F_6f38
	bsr	F_39c55
	move.b	$c256(a5),fm_a		; (serie et mission jouees : le debriefing du commandant)
	move.b	$c255(a5),fm_b
	bsr	F_40143
	bsr	F_40301
	moveq	#0,d0
	rts

	ifd	APPONTAGE
; (VOLAN, autotest) joueur devant le porte-avions (classe 8 parmi 0-9) a son rayon + 400, face a
; lui, immobile ; B8 / C9C = 1 : l'appontage suit (0x2acf9 : AE = 1). Garde les registres.
ap_placer:
	movem.l	d0-d4/a0-a1,-(sp)
	moveq	#0,d4
.s:	OW	O_CLASSE,d4,d0
	cmp.w	#8,d0
	beq.s	.c
	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.s
	bra	.f
.c:	OW	O_RAYON,d4,d2
	add.w	#400,d2
	ext.l	d2
	OV	O_AVANT,d4,a0,d0
	OV	O_POS,d4,a1,d0
	moveq	#0,d3
.p:	move.l	(a0,d3.w),d0		; position = la sienne + avant x (rayon + 400) ; avant = -le sien
	muls.l	d2,d0
	add.l	(a1,d3.w),d0
	move.l	d0,O_POS(a5,d3.w)
	move.l	(a0,d3.w),d0
	neg.l	d0
	move.l	d0,O_AVANT(a5,d3.w)
	addq.w	#4,d3
	cmp.w	#12,d3
	blt.s	.p
	OV	O_DROITE,d4,a0,d0	; droite = -la sienne, haut = le sien
	lea	O_DROITE(a5),a1
	moveq	#3-1,d3
.d:	move.l	(a0)+,d0
	neg.l	d0
	move.l	d0,(a1)+
	dbra	d3,.d
	OV	O_HAUT,d4,a0,d0
	lea	O_HAUT(a5),a1
	bsr	v_copie
	lea	O_VIT(a5),a0
	bsr	v_zero
	move.w	#1,$b8(a5)
	move.b	#1,$c9c(a5)
.f:	movem.l	(sp)+,d0-d4/a0-a1
	rts
	endc

	section	bss
ap_pont:	ds.l	1		; images : pont (SCRAMBLE.VGA bloc 8), hangar (bloc 4), chasseur
ap_hangar:	ds.l	1
ap_img:		ds.l	1
ap_e:		ds.w	1		; x de l'image 2 du pont
ap_n:		ds.w	1		; diviseur de l'echelle du chasseur
ap_q:		ds.w	1		; echelle du chasseur (hangar)
ap_bx:		ds.w	1		; place de l'image 0x10 du hangar
ap_by:		ds.w	1
	section	text
