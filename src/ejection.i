; ejection.i - ejection du joueur (Ctrl E : AE = 2 ; 0x40514 : 0x3b960, 0x249ea, puis 0x3be82 si
; AE = 3 ; modele : mission.F_3b960, F_249ea, F_3be82)
; Ejection : cockpit rendu ; vue 9 : 10 pas, le cockpit sans verriere (fichier du cockpit, bloc 3) et
; le pilote qui monte (PILOTANM.VGA bloc 1 : images 2530 / 253A, 5) ; table des vues de la capsule
; (COCKPIT.VGA bloc 8 : mission.bin, classe 0x108 ; tas proche -> 9EB2), capsule (classe 0x38, objet
; 6628, au joueur, vitesse = haut x -5 + celle du joueur) ; vue 10 (dans la capsule) : 10 pas, son
; cockpit (blocs 0 et 5) qui descend ; camera scriptee (DGROUP:2544, F_4a6e5 : vues 11, 10, 4) : la
; capsule tourne (tangage 4), le chasseur abandonne explose au 10e pas ; 201 pas (0x7f2e, fin de la
; musique : sans effet ici) ; fondu a la couleur 2E16, ecran rempli. Avec AFFICHAGE (mort.i).

	section	text

; Ejection (0x3b960).
F_3b960:
	ENTREE
	sf	aff_sauter		; (images de la cinematique toutes dessinees)
	bsr	F_30cea
	bsr	F_3f459
	move.l	#$3f764,d0		; (sons de la carte, musique : sans effet ici)
	bsr	appel_affichage
	move.l	#$7eeb,d0
	bsr	appel_affichage
	moveq	#9,d0
	moveq	#0,d1
	bsr	F_2a1bd
	move.b	$9d64(a5),d1
	ext.w	d1
	poignee	d1,#3,d6		; cockpit sans verriere
	poignee	#2,#1,d7		; pilote
	bsr	aff_son
	move.w	#$c7,d5			; y
	move.w	#4,ej_pas
	move.w	#1,$b0(a5)
	moveq	#0,d4
.a:	bsr	F_6d7d
	tst.w	d0
	beq	.a2
	moveq	#0,d0
	moveq	#0,d1
	move.l	d6,d2
	moveq	#0,d3
	bsr	m_image_vue
	moveq	#4,d0			; k = min(pas, 4)
	cmp.w	d0,d4
	bge.s	.k
	move.w	d4,d0
.k:	add.w	d0,d0
	move.w	d0,-(sp)
	move.w	$2530(a5,d0.w),d3
	move.w	#$a0,d0
	move.w	d5,d1
	move.l	d7,d2
	bsr	m_image_vue
	move.w	(sp)+,d0
	move.w	$253a(a5,d0.w),d3
	cmp.w	#-1,d3
	beq.s	.c5
	move.w	#$a0,d0
	move.w	d5,d1
	move.l	d7,d2
	bsr	m_image_vue
.c5:	move.w	#$a0,d0
	move.w	d5,d1
	addq.w	#1,d1
	move.l	d7,d2
	moveq	#5,d3
	bsr	m_image_vue
	move.l	#$53bb,d0
	bsr	appel_affichage
.a2:	cmp.w	#1,d4
	ble.s	.a3
	sub.w	ej_pas,d5		; monte de plus en plus vite (20 au plus)
	move.w	ej_pas,d0
	addq.w	#4,d0
	cmp.w	#$14,d0
	ble.s	.a4
	moveq	#$14,d0
.a4:	move.w	d0,ej_pas
.a3:	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#10,d4
	blt	.a
	move.l	#$10612,d0		; (blocs rendus : sans effet ici)
	bsr	appel_affichage
	move.l	#$10612,d0
	bsr	appel_affichage
	move.l	#$5363,d0
	bsr	appel_affichage
	move.w	#$108,d0		; table des vues de la capsule dans le tas proche
	bsr	vues_cockpit		;  (0x76e1, 0x113e1, 0x4adf, 0x71f0)
	move.l	a0,a2
	addq.l	#2,a2
	move.w	(a2)+,d5		; taille
	move.w	d5,d0
	bsr	alloc_proche
	move.w	d0,$9eb2(a5)
	and.l	#$ffff,d0
	lea	(a5,d0.l),a1
	bra.s	.cs
.cp:	move.b	(a2)+,(a1)+
.cs:	dbra	d5,.cp
	poignee	#2,#2,d0		; capsule vue de dehors
	move.l	d0,$628b(a5)
	bsr	F_286b8			; capsule
	move.w	d0,d4
	move.w	d4,$6628(a5)
	move.w	d4,d0
	moveq	#$38,d1
	moveq	#-1,d2
	bsr	F_2cacc
	OWS	$bb8e,d4,#$7d00,d0
	moveq	#0,d0
	move.w	d4,d1
	bsr	F_27bc4
	lea	O_POS(a5),a0
	OV	O_POS,d4,a1,d0
	bsr	v_copie
	OV	O_HAUT,d4,a0,d0		; vitesse = haut x -5 + vitesse du joueur
	OV	O_VIT,d4,a1,d0
	bsr	v_copie
	move.l	a1,a0
	move.l	#-$500,d0
	bsr	v_fois
	lea	O_VIT(a5),a0
	OV	O_VIT,d4,a1,d0
	bsr	v_plus
	moveq	#10,d0
	move.w	d4,d1
	bsr	F_2a1bd
	move.b	$9d64(a5),d1
	ext.w	d1
	poignee	d1,#0,d6		; cockpit de la capsule
	poignee	d1,#5,d7
	bsr	aff_son
	moveq	#$28,d5			; y
	move.w	#1,$b0(a5)
	moveq	#10-1,d4
.b:	bsr	F_6d7d
	tst.w	d0
	beq.s	.b2
	moveq	#0,d0
	move.w	d5,d1
	move.l	d6,d2
	moveq	#0,d3
	bsr	m_image_vue
	moveq	#0,d0
	move.w	d5,d1
	subq.w	#1,d1
	move.l	d7,d2
	moveq	#0,d3
	bsr	m_image_vue
	move.l	#$53bb,d0
	bsr	appel_affichage
.b2:	add.w	ej_pas,d5
	bsr	m_image_cine
	dbra	d4,.b
	move.l	#$10612,d0
	bsr	appel_affichage
	move.l	#$10612,d0
	bsr	appel_affichage
	bsr	F_30d29
	move.w	$6628(a5),d4
	lea	O_HAUT(a5),a0		; camera : avant = haut du joueur, droite = sa droite,
	lea	O_AVANT+12*CAMERA_OBJET(a5),a1	;  haut = -son avant ; 600 sous la capsule
	bsr	v_copie
	lea	O_DROITE(a5),a0
	lea	O_DROITE+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	lea	O_AVANT(a5),a0
	lea	O_HAUT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.l	a1,a0
	bsr	v_neg
	OV	O_HAUT,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.l	a1,a0
	move.l	#-$25800,d0
	bsr	v_fois
	OV	O_POS,d4,a0,d0
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_plus
	move.w	d4,$3bcc(a5)
	move.w	#$2544,d0
	bsr	F_4a6e5
	move.w	#1,$b0(a5)
	move.l	#$c942,d0
	bsr	appel_affichage
	moveq	#0,d4
.d:	move.w	$6628(a5),d0		; la capsule tourne
	moveq	#4,d1
	moveq	#0,d2
	bsr	p_tourner_objet
	bsr	F_6d7d
	tst.w	d0
	beq.s	.d2
	move.l	#$53bb,d0
	bsr	appel_affichage
.d2:	cmp.w	#10,d4
	bne.s	.d3
	moveq	#0,d0			; le chasseur abandonne explose
	bsr	F_2e449
	bsr	aff_son
.d3:	addq.w	#1,d4
	bsr	m_image_cine
	cmp.w	#$c8,d4
	bgt.s	.fin
	move.l	#$7f2e,d0		; (fin de la musique : jamais ici)
	bsr	appel_affichage
	tst.w	d0
	beq.s	.d
.fin:	clr.w	$3bce(a5)
	clr.w	$9eb2(a5)		; (table des vues de la capsule rendue, 0x4a10)
	bsr	ej_fondu
	bsr	F_30cea
	move.l	#$7f11,d0
	bsr	appel_affichage
	move.l	#$3f7b4,d0
	bsr	appel_affichage
	moveq	#0,d0			; (logique : -1 serait une branche non modelisee)
	SORTIE

; Ecran passe en fondu a la couleur 2E16 (0xee9b ; affichage seul), rempli, palette rendue (0xcc00).
ej_fondu:
	move.l	crochet_fondu,d1
	beq.s	.fd
	move.l	d1,a0
	moveq	#0,d0
	move.b	$2e16(a5),d0
	jsr	(a0)
.fd:	move.w	#C_ECRAN,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	tst.l	crochet_fondu
	beq.s	.r
	bsr	fondu_rendre
.r:	rts

; Apres l'ejection (campagne, 0x249ea) : vague du joueur dans l'etat 3 et pas d'ennemi a moins de
; 30 000 -> AE = 3 (pilote perdu).
F_249ea:
	tst.w	$3077(a5)
	bne.s	.f
	move.w	$8cf4(a5),d0
	mulu	#$2a,d0
	cmp.b	#3,$6ea6(a5,d0.l)
	bne.s	.f
	moveq	#0,d0
	move.w	#$7530,d1
	bsr	F_45afa
	tst.w	d0
	bne.s	.f
	move.w	#3,$ae(a5)
.f:	rts

; Pilote perdu (AE = 3 apres l'ejection, 0x3be82) : AC = 1, cockpit rendu, vue 13 imposee (la camera
; s'eloigne du joueur immobile) ; 400 pas, avec a partir du 160e le texte [255A], du 300e le texte
; 0x25B1 (0x3e665 : ej_texte) ; fondu a la couleur 2E16, ecran rempli.
F_3be82:
	ENTREE
	sf	aff_sauter
	move.w	#1,$ac(a5)
	bsr	F_3f459
	moveq	#$d,d0
	moveq	#0,d1
	bsr	F_2a1a4
	poignee	#9,#1,d0
	move.l	d0,$9d60(a5)
	moveq	#0,d4
.l:	bsr	F_6d7d
	tst.w	d0
	beq.s	.n
	cmp.w	#$12c,d4		; textes (0x3e665)
	blt.s	.t1
	lea	$25b1(a5),a0
	bra.s	.t2
.t1:	cmp.w	#$a0,d4
	blt.s	.e
	moveq	#0,d0
	move.w	$255a(a5),d0
	lea	(a5,d0.l),a0
.t2:	move.w	#$a812,d1
	bsr	ej_texte
.e:	move.l	#$53bb,d0
	bsr	appel_affichage
.n:	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#$190,d4
	blt.s	.l
	bsr	F_30cea
	clr.l	$9d60(a5)		; (0x70c4)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	bsr	ej_fondu
	moveq	#0,d0
	SORTIE

; a0 = chaine, d1.w = tampon (A812 : la vue ; 9ED6 : la scene des funerailles) : texte centre
; (0x3e665) : lignes de 16 centrees dans 320 x 128, lettres du bloc [9D60] sans echelle (image =
; lettre - 'A' ; '.' 0x3A, ',' 0x3B ; pas = etendue droite + 2 ; espace 6 ; autres caracteres sautes).
ej_texte:
	ENTREE
	move.w	d1,ej_desc
	move.l	a0,a2
	moveq	#1,d5			; lignes
.c:	move.b	(a0)+,d0
	beq.s	.c2
	cmp.b	#10,d0
	bne.s	.c
	addq.w	#1,d5
	bra.s	.c
.c2:	lsl.w	#4,d5			; y = (128 - 16 n) / 2
	neg.w	d5
	add.w	#$80,d5
	ext.l	d5
	divs	#2,d5
	move.l	a2,a0
	bsr	ej_largeur
	move.w	#$140,d4		; x = (320 - largeur) >> 1
	sub.w	d0,d4
	asr.w	#1,d4
.l:	moveq	#0,d0
	move.b	(a2)+,d0
	beq.s	.f
	move.w	d0,d7
	bsr	ej_lettre
	bmi.s	.o
	move.w	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	move.l	$9d60(a5),d2
	move.w	ej_desc,p_desc
	clr.w	p_dclip
	move.w	d4,p_x
	move.w	d5,p_y
	move.l	$9d60(a5),p_img
	move.w	d6,p_idx
	bsr	tm_image
	move.w	d6,d0
	bsr	ej_droite
	add.w	d0,d4
	addq.w	#2,d4
	bra.s	.l
.o:	cmp.b	#' ',d7
	bne.s	.n
	addq.w	#6,d4
	bra.s	.l
.n:	cmp.b	#10,d7
	bne.s	.l
	move.l	a2,a0
	bsr	ej_largeur
	move.w	#$140,d4
	sub.w	d0,d4
	asr.w	#1,d4
	add.w	#$10,d5
	bra.s	.l
.f:	SORTIE
; a0 = chaine -> d0.w = largeur de sa premiere ligne (0x3e5e6)
ej_largeur:
	movem.l	d6-d7/a2,-(sp)
	move.l	a0,a2
	moveq	#0,d6
.l:	moveq	#0,d0
	move.b	(a2)+,d0
	beq.s	.f
	cmp.b	#10,d0
	beq.s	.f
	move.w	d0,d7
	bsr	ej_lettre
	bmi.s	.e
	bsr	ej_droite
	add.w	d0,d6
	addq.w	#2,d6
	bra.s	.l
.e:	cmp.b	#' ',d7
	bne.s	.l
	addq.w	#6,d6
	bra.s	.l
.f:	move.w	d6,d0
	movem.l	(sp)+,d6-d7/a2
	rts
; d0.w = caractere -> d0.w = son image (A..z, '.', ','), ou -1 (N = 1)
ej_lettre:
	cmp.w	#$41,d0
	blo.s	.p
	cmp.w	#$7a,d0
	bhi.s	.p
	sub.w	#$41,d0
	rts
.p:	cmp.w	#'.',d0
	bne.s	.v
	moveq	#$3a,d0
	rts
.v:	cmp.w	#',',d0
	bne.s	.n
	moveq	#$3b,d0
	rts
.n:	moveq	#-1,d0
	rts
; d0.w = image du bloc [9D60] -> d0.w = son etendue droite (0xd565 : 0xd306, x1 en (0, 0))
ej_droite:
	movem.l	d2-d5,-(sp)
	move.l	$9d60(a5),p_img
	move.w	d0,p_idx
	bsr	etendues
	beq.s	.z
	move.w	d2,d0
	movem.l	(sp)+,d2-d5
	rts
.z:	moveq	#0,d0
	movem.l	(sp)+,d2-d5
	rts

	section	bss
ej_pas:	ds.w	1			; pas de la montee du pilote, puis de la descente du cockpit
ej_desc:	ds.w	1			; tampon du texte centre (ej_texte)
	section	text
