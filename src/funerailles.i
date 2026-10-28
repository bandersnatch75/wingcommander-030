; funerailles.i - funerailles (0x3a385 : du joueur apres sa mort, d'un ailier mort pendant la mission ;
; modele : tools-py/wc/funerailles.py). Ceremonie dans la baie de lancement (BRIEFING.VGA bloc 9 en
; [9AE0]) devant un champ d'etoiles (0x3af36 / 0x3b07b, images du decor [9F46]) ; eloges joues par le
; moteur des repliques (briefing.i : debrief_replique, brief_pas ; scene 17 : la ceremonie) ; listes
; des eloges : mission.bin, 8e partie (make_mission.py : BRIEFING.000 bloc 0). A inclure apres
; briefing.i, debriefing.i (db_image, F_54aa, db_542b), ejection.i (ej_texte) et fin_mission.i.

FU_SCENE	equ	$9ED6		; tampon de la scene (Falcon : l'ecran a partir de la ligne 24)
FU_FIXES	equ	$9D06		; etoiles fixes (x, y, image : 6 octets)
FU_MOBILES	equ	$9C86		; etoiles mobiles (x, y, dx, image : 8 octets)

	section	text

; d0.w = p (1 : le joueur, 0 : un ailier) : jusqu'au premier eloge (0x3a385) : 7732 = 1, 23B9 = 0
; ("THE END" cache), joueur : 9D60 = fichier 9 bloc 1 (lettres) ; scene (0x542b), cercueil (9AA8, 9AAA :
; 0xB4, 0x46, echelle 0x7000 / [9AB2] : 0x70), baie (9A8C, 9A8E) = (0, 0), images 7 et 6 en (0x1E,
; 0), salves (9B0C = 0x10, 7 traits effaces), garde d'honneur (9AB6 = 2, 9AB0 = 4) ; sous-titres
; (0x54aa), decor de la serie 0 (0x3eeda), BRIEFING.VGA bloc 9 en [9AE0] ; scene remplie (2E25),
; champ d'etoiles (16 mobiles vers la gauche) ; eloges : db_m = le premier, fu_m2 = le second ; [9770]
; = 3 (gros plans sur 2E25). (Musique : sans effet ici.)
fu_debut:
	ENTREE
	move.w	d0,fu_p
	tst.w	$9d90(a5)
	bne	.nm
	move.w	#1,$7732(a5)
	moveq	#0,d1			; eloges : listes 8 i (joueur : 1 + [239D + 2 [C256]], puis 0 ;
	moveq	#6,d4			;  ailier : 6, puis 5)
	moveq	#5,d5
	tst.w	d0
	beq.s	.l
	move.b	$c256(a5),d0
	ext.w	d0
	add.w	d0,d0
	move.w	$239d(a5,d0.w),d4
	addq.w	#1,d4
	moveq	#0,d5
.l:	moveq	#0,d0
	move.w	d4,d1
	move.l	donnees_mission+28,d2
	bsr	br_mission
	move.l	a0,db_m
	moveq	#0,d0
	move.w	d5,d1
	move.l	donnees_mission+28,d2
	bsr	br_mission
	move.l	a0,fu_m2
	clr.w	$23b9(a5)
	tst.w	fu_p
	beq.s	.s
	poignee	#9,#1,d1
	move.l	d1,$9d60(a5)
.s:	bsr	db_542b
	lea	.init(pc),a0
	moveq	#10-1,d0
.i:	moveq	#0,d1
	move.w	(a0)+,d1
	move.w	(a0)+,(a5,d1.l)
	dbra	d0,.i
	lea	$9af0(a5),a0
	moveq	#7-1,d0
.t:	clr.w	(a0)
	addq.l	#4,a0
	dbra	d0,.t
	bsr	F_54aa
	moveq	#0,d0
	bsr	f_3eeda
	poignee	#4,#9,d1
	move.l	d1,$9ae0(a5)
	move.w	#FU_SCENE,d0
	move.b	$2e25(a5),d1
	bsr	m_remplir
	move.w	#FU_SCENE,d0
	moveq	#-1,d1
	moveq	#$10,d2
	bsr	fu_etoiles_init
	move.w	#3,$9770(a5)
	moveq	#0,d0
	SORTIE
.nm:	NONMOD	202			; (fichier des eloges [1E6A + 2 [9D90]] : autre campagne)
.init:	dc.w	$9aa8,$b4,$9aaa,$46,$9a8e,0,$9a8c,0,$9b16,$1e,$9b18,0,$9ab2,$70,$9b0c,$10
	dc.w	$9ab6,2,$9ab0,4

; 0x34b2e apres les repliques : sous-titre efface (A98E rempli de 2E16), visage et yeux rendus
; (0x34af1 : 9890, 9888) ; contexte de texte des scenes (A82A).
fu_eloge_fin:
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	clr.l	$9890(a5)
	clr.l	$9888(a5)
	move.w	#$a82a,TX_CTX(a5)
	rts

; Apres le premier eloge (fu_eloge_fin d'abord) : scene (2E25) et sous-titre (2E16) effaces ; 10
; images ; "Company...", 15 images ; "Atten-SHUN!" (son a la premiere des 10 images) ; garde d'honneur
; au garde-a-vous (9AB6 = 3), 10 images ; "Prepare arms!", 10 images ; armes presentees (9AB0 = 5 ;
; son), 10 images. Puis le second eloge pret (db_m, [9770] = 3).
fu_ceremonie:
	ENTREE
	bsr	fu_eloge_fin
	move.w	#FU_SCENE,d0
	move.b	$2e25(a5),d1
	bsr	m_remplir
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	moveq	#$a,d0
	bsr	fu_images
	move.w	#$2475,d0		; "%X%Y%FCompany...%P" (couleur 2E18)
	moveq	#1,d1
	bsr	fu_texte
	moveq	#$f,d0
	bsr	fu_images
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	move.w	#$2488,d0		; "%X%YAtten-SHUN!%P"
	moveq	#0,d1
	bsr	fu_texte
	moveq	#$a,d0
	bsr	fu_images_son
	move.w	#3,$9ab6(a5)
	moveq	#$a,d0
	bsr	fu_images
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	move.w	#$249a,d0		; "%X%YPrepare arms!%P"
	moveq	#0,d1
	bsr	fu_texte
	moveq	#$a,d0
	bsr	fu_images
	move.w	#5,$9ab0(a5)
	moveq	#$a,d0
	bsr	fu_images_son
	move.l	fu_m2,db_m
	move.w	#3,$9770(a5)
	moveq	#0,d0
	SORTIE

; Apres le second eloge (fu_eloge_fin d'abord) : scene effacee (2E25) ; trois salves (q) : "Fire!"
; (couleur 2E18), 10 images, sous-titre efface ; 7 traits (table 2383 + baie, echelle 0x10 : 9B0C + 1
; a chaque image), 24 images ; le cercueil avance a partir de la deuxieme (fu_avance). Puis il
; s'eloigne jusqu'a la 160e image (772C = 0 sur le Falcon ; sinon la fin de la musique : non
; modelisee) ; joueur : "THE END" a partir de la 110e (23B9). Fin : lettres rendues (joueur), decor
; rendu (0x3ef82), scene rendue (0x5490), fondu a la couleur 2E16, ecran rempli, palette rendue.
fu_salves:
	ENTREE
	bsr	fu_eloge_fin
	move.w	#FU_SCENE,d0
	move.b	$2e25(a5),d1
	bsr	m_remplir
	moveq	#0,d4			; q
.q:	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	move.w	#$24ae,d0		; "%X%Y%FFire!%P"
	moveq	#1,d1
	bsr	fu_texte
	cmp.w	#1,d4
	bne.s	.q1
	bsr	aff_son			; (son 0x606)
.q1:	move.w	#1,$b0(a5)
	moveq	#$a-1,d5
.a:	bsr	fu_image_cine
	move.w	d4,d0
	bsr	fu_avance
	dbra	d5,.a
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	move.w	#$10,$9b0c(a5)
	lea	$9af0(a5),a0		; traits : table 2383 + baie
	moveq	#0,d0
.t:	move.w	$2383(a5,d0.w),d1
	add.w	$9a8c(a5),d1
	move.w	d1,(a0)+
	move.w	$2385(a5,d0.w),d1
	add.w	$9a8e(a5),d1
	move.w	d1,(a0)+
	addq.w	#4,d0
	cmp.w	#7*4,d0
	blt.s	.t
	bsr	aff_son			; (son 0x5fe)
	move.w	#1,$b0(a5)
	moveq	#$18-1,d5
.b:	bsr	fu_image_cine
	move.w	d4,d0
	bsr	fu_avance
	addq.w	#1,$9b0c(a5)
	dbra	d5,.b
	addq.w	#1,d4
	cmp.w	#3,d4
	blt	.q
	moveq	#0,d4			; si
	move.w	#1,$b0(a5)
.f:	bsr	fu_image_cine
	moveq	#1,d0			; (la baie et les images 7 et 6 suivent sans condition)
	bsr	fu_avance
	cmp.w	#$a0,$9aa8(a5)
	blt.s	.f1
	addq.w	#1,$9a8c(a5)
	addq.w	#2,$9b16(a5)
.f1:	addq.w	#1,$9b0c(a5)
	addq.w	#1,d4
	cmp.w	#$6e,d4
	bne.s	.f2
	tst.w	fu_p
	beq.s	.f2
	move.w	#1,$23b9(a5)
.f2:	move.w	$772c(a5),d0
	beq.s	.f3
	tst.w	$652(a5)
	beq.s	.f3
	cmp.w	#3,d0
	bne	.nm
.f3:	cmp.w	#$a0,d4
	ble.s	.f
	tst.w	fu_p
	beq.s	.r
	clr.l	$9d60(a5)		; (0x70c4)
.r:	clr.l	$9f46(a5)		; decor rendu (0x3ef82 : 0x70c4, objets 2E08)
	moveq	#0,d4
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	$2e08(a5,d0.w),d5
	cmp.w	#-1,d5
	beq.s	.d1
	move.w	#-1,$2e08(a5,d0.w)
	OLS	$c754,d5,#0,d0		; (0x3eeb7 : image rendue, fin de l'objet)
	move.w	d5,d0
	bsr	F_286e6
.d1:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.d
	clr.w	$9ed6(a5)		; scene rendue, decoupe de l'ecran entier (0x5490)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	bsr	ej_fondu
	clr.w	$7732(a5)
	moveq	#0,d0
	SORTIE
.nm:	NONMOD	203			; (fin a la fin de la musique, 0x7f2e)

; d0.w = q : le cercueil s'eloigne (q > 0) : 9AA8 - 1, 9AAA - 1 si 9AA8 est pair, echelle 9AB2 + 1 ;
; passe x 0xA0 : la baie (9A8C + 1) et les images 7 et 6 (9B16 + 2) suivent.
fu_avance:
	tst.w	d0
	ble.s	.f
	subq.w	#1,$9aa8(a5)
	btst	#0,$9aa8+1(a5)
	bne.s	.i
	subq.w	#1,$9aaa(a5)
.i:	addq.w	#1,$9ab2(a5)
	cmp.w	#$a0,$9aa8(a5)
	bge.s	.f
	addq.w	#1,$9a8c(a5)
	addq.w	#2,$9b16(a5)
.f:	rts

; d0.w = n : B0 = 1, n appels de F_3a15e (images faites montrees).
fu_images:
	movem.l	d4,-(sp)
	move.w	d0,d4
	move.w	#1,$b0(a5)
	bra.s	.t
.l:	bsr	fu_image_cine
.t:	dbra	d4,.l
	movem.l	(sp)+,d4
	rts

; d0.w = n : comme fu_images, avec un son apres la premiere.
fu_images_son:
	movem.l	d4,-(sp)
	move.w	d0,d4
	move.w	#1,$b0(a5)
	bsr	fu_image_cine
	bsr	aff_son
	subq.w	#1,d4
	bra.s	.t
.l:	bsr	fu_image_cine
.t:	dbra	d4,.l
	movem.l	(sp)+,d4
	rts

; F_3a15e, image faite montree (crochet_image).
fu_image_cine:
	bsr	F_3a15e
	tst.w	d0
	beq.s	.f
	bsr	m_image_cine
.f:	rts

; d0.w = format (DGROUP), d1.w = 1 : couleur 2E18 en argument : 0x109b2 (x 0, y 160) au contexte
; des sous-titres des scenes (A82A).
fu_texte:
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	tst.w	d1
	beq.s	.c
	moveq	#0,d1
	move.b	$2e18(a5),d1
	move.l	d1,(a1)+
.c:	bsr	ch_ds
	bra	txt_tampon

; --- image de la ceremonie (0x3a15e) -----------------------------------------------------------------
; Si le compteur B0 arrive a 0 (B2 pas sur B2) : etoiles, baie (image 0 en (9A8C, 9A8E)), cercueil
; (8, a l'echelle 0x7000 / [9AB2], en (9AA8, 9AAA)), garde d'honneur (1, [9AB6], [9AB0]), salves (7
; traits : image 9 a l'echelle 0x1000 / [9B0C] en 9AF0 + 4 i, - 6 par image, finis au-dessus de la
; scene), images 7 et 6 en (9B16, 9B18) et (9B16 + 0xB4, 9B18), "THE END" (23B9) -> d0 = 1 si une
; image est faite.
F_3a15e:
	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.r
	ENTREE
	move.w	$b2(a5),$b0(a5)
	bsr	fu_etoiles
	move.w	$9ab2(a5),d1
	move.l	#$7000,d0
	divs.w	d1,d0
	move.w	d0,$9ab4(a5)
	moveq	#0,d3
	bsr	.baie
	move.w	$9aa8(a5),d0
	move.w	$9aaa(a5),d1
	moveq	#8,d3
	move.w	$9ab4(a5),d4
	bsr	.su
	moveq	#1,d3
	bsr	.baie
	move.w	$9ab6(a5),d3
	bsr	.baie
	move.w	$9ab0(a5),d3
	bsr	.baie
	move.w	$9b0c(a5),d1
	move.l	#$1000,d0
	divs.w	d1,d0
	move.w	d0,$9b0e(a5)
	lea	$9af0(a5),a2
	moveq	#7-1,d5
.s:	tst.w	(a2)
	beq.s	.s1
	move.w	(a2),d0
	move.w	2(a2),d1
	moveq	#9,d3
	move.w	$9b0e(a5),d4
	bsr	.su
	subq.w	#6,(a2)
	subq.w	#6,2(a2)
	move.w	2(a2),d0
	cmp.w	$9edc(a5),d0
	bge.s	.s1
	clr.w	(a2)
.s1:	addq.l	#4,a2
	dbra	d5,.s
	move.w	$9b16(a5),d0
	move.w	$9b18(a5),d1
	move.l	$9ae0(a5),d2
	moveq	#7,d3
	bsr	db_image
	move.w	$9b16(a5),d0
	add.w	#$b4,d0
	move.w	$9b18(a5),d1
	move.l	$9ae0(a5),d2
	moveq	#6,d3
	bsr	db_image
	tst.w	$23b9(a5)
	beq.s	.e
	move.w	#$2462,d0		; "THE END" (0x3e665)
	bsr	ch_ds
	move.w	#FU_SCENE,d1
	bsr	ej_texte
.e:	moveq	#1,d0
	SORTIE
.r:	moveq	#0,d0
	rts
.baie:	move.w	$9a8c(a5),d0		; image d3 de [9AE0] en (9A8C, 9A8E)
	move.w	$9a8e(a5),d1
	move.l	$9ae0(a5),d2
	bra	db_image
.su:	move.w	#FU_SCENE,p_desc	; image d3 de [9AE0] en (d0, d1) a l'echelle d4 (0x7a8a)
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	$9ae0(a5),p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d4,p_ech
	clr.w	p_drap
	bra	su_dessiner

; --- champ d'etoiles (0x3af36, 0x3b07b) --------------------------------------------------------------
; d0.w = descripteur, d1.w = sens (-1 : vers la gauche), d2.w = n : 10 n / 16 etoiles fixes (images
; 0x20 a 0x25) et n mobiles (sorte 0 a 15 : vitesse [24D2] x sens, image [24F2] + 0 a 3), au hasard
; dans la decoupe (fixes : x et y depuis 0).
fu_etoiles_init:
	ENTREE
	move.w	d0,$9d56(a5)
	move.w	d1,$2512(a5)
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a2		; descripteur
	move.w	8(a2),d6		; w
	sub.w	4(a2),d6
	move.w	$a(a2),d7		; h
	sub.w	6(a2),d7
	move.w	d2,d0
	muls.w	#10,d0
	divs.w	#16,d0
	move.w	d0,$9d44(a5)
	move.w	d2,d0
	lsl.w	#4,d0
	ext.l	d0
	divs.w	#16,d0
	move.w	d0,$9d42(a5)
	lea	FU_FIXES(a5),a3
	move.w	$9d44(a5),d5
	bra.s	.ft
.f:	move.w	d6,d0
	bsr	.h
	move.w	d0,(a3)+
	move.w	d7,d0
	bsr	.h
	move.w	d0,(a3)+
	moveq	#5,d0
	bsr	.h
	add.w	#$20,d0
	move.w	d0,(a3)+
.ft:	dbra	d5,.f
	lea	FU_MOBILES(a5),a3
	move.w	$9d42(a5),d5
	bra.s	.mt
.m:	moveq	#$f,d0
	bsr	.h
	move.w	d0,d4			; k
	add.w	d4,d4
	move.w	d6,d0
	bsr	.h
	add.w	4(a2),d0
	move.w	d0,(a3)+
	move.w	d7,d0
	bsr	.h
	add.w	6(a2),d0
	move.w	d0,(a3)+
	move.w	$24d2(a5,d4.w),d0
	muls.w	$2512(a5),d0
	move.w	d0,(a3)+
	moveq	#3,d0
	bsr	.h
	add.w	$24f2(a5,d4.w),d0
	move.w	d0,(a3)+
.mt:	dbra	d5,.m
	SORTIE
.h:	moveq	#0,d1			; d0.w = a -> d0.w = hasard entre a et 0 (0xae23)
	bra	F_ae23

; 0x3b07b : decoupe remplie (2E25), etoiles fixes, puis les mobiles (deplacees ; image suivante parmi
; 4 ; sorties d'un cote : nouvelle sorte, de l'autre cote).
fu_etoiles:
	ENTREE
	moveq	#0,d0
	move.w	$9d56(a5),d0
	lea	(a5,d0.l),a2		; descripteur
	move.w	$a(a2),d7		; h
	sub.w	6(a2),d7
	move.b	$2e25(a5),d1
	bsr	m_remplir
	lea	FU_FIXES(a5),a3
	move.w	$9d44(a5),d5
	bra.s	.ft
.f:	move.w	(a3)+,d0
	move.w	(a3)+,d1
	move.w	(a3)+,d3
	bsr	.img
.ft:	dbra	d5,.f
	lea	FU_MOBILES(a5),a3
	move.w	$9d42(a5),d5
	bra	.mt
.m:	move.w	(a3),d0
	move.w	2(a3),d1
	move.w	6(a3),d3
	bsr	.img
	move.w	4(a3),d0
	add.w	d0,(a3)
	move.w	6(a3),d0		; image : (i & 0xFC) + (i + 1) % 4 (reste signe)
	move.w	d0,d1
	and.w	#$fc,d1
	addq.w	#1,d0
	ext.l	d0
	divs.w	#4,d0
	swap	d0
	add.w	d1,d0
	move.w	d0,6(a3)
	tst.w	$2512(a5)
	bpl.s	.d
	move.w	(a3),d0			; vers la gauche : sortie a gauche -> a droite
	cmp.w	4(a2),d0
	bge.s	.s
	bsr	.sorte
	move.w	d4,d0
	bsr	.h
	neg.w	d0
	add.w	8(a2),d0
	move.w	d0,(a3)
	bsr	.y
	move.w	d4,d0
	neg.w	d0
	move.w	d0,4(a3)
	bra.s	.i
.d:	move.w	(a3),d0			; vers la droite : sortie a droite -> a gauche
	cmp.w	8(a2),d0
	ble.s	.s
	bsr	.sorte
	move.w	d4,4(a3)
	move.w	d4,d0
	bsr	.h
	add.w	4(a2),d0
	move.w	d0,(a3)
	bsr	.y
.i:	moveq	#3,d0
	bsr	.h
	add.w	$24f2(a5,d6.w),d0
	move.w	d0,6(a3)
.s:	addq.l	#8,a3
.mt:	dbra	d5,.m
	SORTIE
.sorte:	moveq	#$f,d0			; k (d6 = 2 k), vitesse (d4)
	bsr	.h
	move.w	d0,d6
	add.w	d6,d6
	move.w	$24d2(a5,d6.w),d4
	rts
.y:	move.w	d7,d0
	bsr	.h
	add.w	6(a2),d0
	move.w	d0,2(a3)
	rts
.h:	moveq	#0,d1
	bra	F_ae23
.img:	move.w	$9d56(a5),p_desc	; image d3 de [9F46] en (d0, d1)
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	$9f46(a5),p_img
	move.w	d3,p_idx
	bra	tm_image

	section	bss
fu_p:		ds.w	1		; 1 : funerailles du joueur, 0 : d'un ailier
fu_m2:		ds.l	1		; eloge suivant (repliques, comme db_m)
	section	text
