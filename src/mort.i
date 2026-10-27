; mort.i - mort du joueur (0x3b300, apres la boucle du vol : AE = 4 ; modele : mission.F_3b300)
; AC = 1, cockpit rendu (0x3f459), musique ; vue 9 (plein ecran 320 x 200, camera a la place du joueur,
; vers l'arriere) : 7 pas avec le cockpit brise (fichier du cockpit, bloc 3) et le pilote qui se
; protege (PILOTANM.VGA, bloc 0, images 0 a 7 en (160, 199)), la 8e sur le fond (2E17) ; vue 4
; (poursuite) : 60 pas, le joueur explose au 3e ; fondu de l'ecran a la couleur 2E16 (0xee9b :
; crochet_fondu, pas par fondu_debut / fondu_pas), ecran rempli. Images montrees par crochet_image
; (autopilote.i). Avec AFFICHAGE.

	section	text

; images des types 13 rendues (0x30771).
F_30771:
	moveq	#0,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	#13,O_TYPE(a5,d1.w)
	bne.s	.n
	move.w	#-1,O_BFE0(a5,d1.w)
	add.w	d1,d1
	clr.l	O_C754(a5,d1.w)
.n:	addq.w	#1,d0
	cmp.w	#10,d0
	blt.s	.s
	rts

; images des escortes rendues : tampon de la vue rendu, puis rendu (0x30cea).
F_30cea:
	move.l	d4,-(sp)
	move.l	#$5363,d0
	bsr	appel_affichage
	bsr	F_30771
	moveq	#0,d4
.s:	move.w	d4,d0
	mulu	#$d,d0
	cmp.b	#-1,$c13a(a5,d0.l)
	beq.s	.n
	move.w	d4,d0
	bsr	f_30afb
.n:	addq.w	#1,d4
	cmp.w	#3,d4
	blt.s	.s
	move.l	#$5386,d0
	bsr	appel_affichage
	move.l	(sp)+,d4
	rts

; images des escortes rechargees (0x30d29).
F_30d29:
	move.l	d4,-(sp)
	move.l	#$5363,d0
	bsr	appel_affichage
	bsr	F_30771
	moveq	#0,d4
.s:	move.w	d4,d0
	mulu	#$d,d0
	move.b	$c13a(a5,d0.l),d0
	ext.w	d0
	cmp.w	#-1,d0
	beq.s	.n
	move.w	d4,d1
	bsr	f_307f9
.n:	addq.w	#1,d4
	cmp.w	#3,d4
	blt.s	.s
	move.l	(sp)+,d4
	rts

; a0 = liste (6 octets par entree, pointeur en premier ; fin 0) : pointeurs non nuls rendus (0x3e946).
F_3e946:
.l:	moveq	#0,d0
	move.w	(a0),d0
	beq.s	.f
	tst.l	(a5,d0.l)
	beq.s	.n
	clr.l	(a5,d0.l)
.n:	addq.l	#6,a0
	bra.s	.l
.f:	rts

; cockpit rendu (0x3f459) : tampon de la vue, table des vues, images des listes 2DD0 / 2DB2, du cockpit
; (75B, 769, 75F, 926), de la radio (0x25f61, 0x31063) ; tas proche, police : sans effet ici.
F_3f459:
	tst.w	$2e10(a5)
	beq	.f
	clr.w	$2e10(a5)
	move.l	#$5363,d0
	bsr	appel_affichage
	clr.w	$9eb2(a5)
	move.b	$bff4(a5),d0
	add.b	#$11,d0
	move.b	d0,$9d64(a5)
	lea	$2dd0(a5),a0
	bsr	F_3e946
	lea	$2db2(a5),a0
	bsr	F_3e946
	clr.l	$75b(a5)
	clr.l	$769(a5)
	clr.l	$75f(a5)
	clr.l	$926(a5)
	move.w	$b08(a5),d0		; (0x25f61 : visage de la radio et ses images)
	lsl.w	#2,d0
	add.w	#$8e90,d0
	and.l	#$ffff,d0
	clr.l	(a5,d0.l)
	clr.l	$808(a5)
	clr.l	$810(a5)
	clr.l	$80c(a5)
	moveq	#-1,d0
	move.w	d0,$b06(a5)
	move.w	d0,$b04(a5)
	move.w	d0,$b08(a5)
	lea	$8ed6(a5),a0		; (0x31063 : textes et visages de la radio, 14 parleurs)
	move.w	#14*11-1,d0
.r:	clr.l	(a0)+
	dbra	d0,.r
	lea	$8e90(a5),a0
	moveq	#14-1,d0
.v:	clr.l	(a0)+
	dbra	d0,.v
.f:	rts

; image d2.l / d3.w en (d0.w, d1.w) dans la vue (A812).
m_image_vue:
	move.w	#$a812,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; tampon d0.w rempli de la couleur (octet) d1.
m_remplir:
	move.w	d0,p_desc
	clr.w	p_dclip
	and.w	#$ff,d1
	move.w	d1,p_coul
	bra	tm_remplir

; image de la cinematique montree (crochet_image).
m_image_cine:
	move.l	crochet_image,d0
	beq.s	.f
	move.l	d0,a0
	jmp	(a0)
.f:	rts

; Mort du joueur (0x3b300).
F_3b300:
	ENTREE
	move.w	#1,$ac(a5)
	sf	aff_sauter		; (images de la cinematique toutes dessinees)
	bsr	F_30cea
	bsr	F_3f459
	move.l	#$7f11,d0		; (musique, sons : sans effet ici)
	bsr	appel_affichage
	move.l	#$7eeb,d0
	bsr	appel_affichage
	poignee	#2,#0,d6		; explosion
	move.b	$9d64(a5),d1
	ext.w	d1
	poignee	d1,#3,d7		; cockpit brise
	bsr	aff_son
	moveq	#9,d0
	moveq	#0,d1
	bsr	F_2a1bd
	move.w	#1,$b0(a5)
	moveq	#0,d4
.l1:	cmp.w	#7,d4
	bne.s	.i
	move.w	#$a812,d0
	move.b	$2e17(a5),d1
	bsr	m_remplir
	bra.s	.e
.i:	bsr	F_6d7d
	moveq	#0,d0
	moveq	#0,d1
	move.l	d7,d2
	moveq	#0,d3
	bsr	m_image_vue
.e:	move.w	#$a0,d0
	move.w	#$c7,d1
	move.l	d6,d2
	move.w	d4,d3
	bsr	m_image_vue
	move.l	#$53bb,d0
	bsr	appel_affichage
	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#8,d4
	blt.s	.l1
	move.l	#$5363,d0
	bsr	appel_affichage
	bsr	F_30d29
	moveq	#4,d0
	moveq	#0,d1
	bsr	F_2a1bd
	move.w	#1,$b0(a5)
	moveq	#0,d4
.l2:	bsr	F_6d7d
	tst.w	d0
	beq.s	.n
	move.l	#$53bb,d0
	bsr	appel_affichage
.n:	cmp.w	#2,d4
	bne.s	.m
	moveq	#0,d0
	bsr	F_2e449
.m:	bsr	m_image_cine
	addq.w	#1,d4
	cmp.w	#$3c,d4
	blt.s	.l2
	bsr	F_30cea
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	move.l	crochet_fondu,d1	; (0xee9b : fondu a la couleur 2E16 ; affichage seul ; palette
	beq.s	.fd			;  rendue a la fin : 0xcc00)
	move.l	d1,a0
	moveq	#0,d0
	move.b	$2e16(a5),d0
	jsr	(a0)
.fd:	move.w	#C_ECRAN,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	tst.l	crochet_fondu		; palette rendue (0xcc00)
	beq.s	.r
	bsr	fondu_rendre
.r:	moveq	#0,d0			; (logique : -1 serait une branche non modelisee)
	SORTIE

FD_SENS	equ	768*2			; (tableaux de fd_cur)
FD_D	equ	768*4
FD_ERR	equ	768*6

; Fondu 0xee9b (modele : mission.fondu). d0.b = couleur cible : couleurs presentes a l'ecran
; (0xefd6, par ordre croissant), composantes du DAC menees ensemble vers celles de la cible (0xf039 :
; Bresenham, ecarts |d|, plus grand M, erreurs M / 2) ; M pas a faire. Modifie d0-d7/a0-a4.
fondu_debut:
	move.l	d0,d6			; (cible)
	lea	aff_dac,a0		; (palette gardee : fondu_rendre)
	lea	fd_sauve,a1
	move.w	#768/4-1,d1
.s:	move.l	(a0)+,(a1)+
	dbra	d1,.s
	lea	fd_marques,a0
	moveq	#256/4-1,d1
.z:	clr.l	(a0)+
	dbra	d1,.z
	lea	fd_marques,a0
	move.l	aff_ecran,a1
	move.w	#64000/2-1,d1
	moveq	#0,d0
.m:	move.b	(a1)+,d0
	st	(a0,d0.w)
	move.b	(a1)+,d0
	st	(a0,d0.w)
	dbra	d1,.m
	lea	aff_dac,a2
	and.w	#$ff,d6
	move.w	d6,d0
	mulu	#3,d0
	lea	(a2,d0.w),a3		; (composantes de la cible)
	lea	fd_idx,a1
	lea	fd_cur,a4
	moveq	#0,d5			; M
	moveq	#0,d0			; couleur
	moveq	#0,d7			; composantes
.c:	tst.b	(a0,d0.w)
	beq.s	.nc
	move.b	d0,(a1)+
	move.w	d0,d1
	mulu	#3,d1
	moveq	#0,d2
.k:	moveq	#0,d3
	move.b	(a2,d1.w),d3		; d = composante - cible
	moveq	#0,d4
	move.b	(a3,d2.w),d4
	move.w	d3,(a4)+		; (fd_cur)
	sub.w	d4,d3
	move.w	#-1,FD_SENS-2(a4)
	tst.w	d3
	bge.s	.p
	neg.w	d3
	move.w	#1,FD_SENS-2(a4)
.p:	move.w	d3,FD_D-2(a4)
	cmp.w	d5,d3
	ble.s	.q
	move.w	d3,d5
.q:	addq.w	#1,d1
	addq.w	#1,d7
	addq.w	#1,d2
	cmp.w	#3,d2
	blt.s	.k
.nc:	addq.w	#1,d0
	cmp.w	#256,d0
	blt.s	.c
	move.w	d7,fd_n
	move.w	d5,fd_max
	move.w	d5,fd_cpt
	lsr.w	#1,d5			; (erreurs : M / 2)
	lea	fd_cur+FD_ERR,a0
	bra.s	.e2
.e:	move.w	d5,(a0)+
.e2:	dbra	d7,.e
	rts

; Un pas du fondu -> d0 = 0 (Z) quand il est fini ; sinon composantes avancees, aff_dac ecrit
; (couleurs presentes), aff_dac_change. Modifie d0-d4/a0-a4.
fondu_pas:
	tst.w	fd_cpt
	bne.s	.s
	moveq	#0,d0
	rts
.s:	subq.w	#1,fd_cpt
	lea	fd_cur,a0
	lea	FD_D(a0),a1
	lea	FD_SENS(a0),a2
	lea	FD_ERR(a0),a3
	move.w	fd_max,d2
	move.w	fd_n,d1
	bra.s	.c2
.c:	move.w	(a1)+,d0
	add.w	(a3),d0
	cmp.w	d2,d0
	ble.s	.n
	sub.w	d2,d0
	move.w	(a2),d3
	add.w	d3,(a0)
.n:	move.w	d0,(a3)+
	addq.l	#2,a0
	addq.l	#2,a2
.c2:	dbra	d1,.c
	lea	fd_idx,a0		; composantes -> aff_dac
	lea	fd_cur,a1
	lea	aff_dac,a2
	move.w	fd_n,d1
	bra.s	.w2
.w:	moveq	#0,d0
	move.b	(a0)+,d0
	mulu	#3,d0
	lea	(a2,d0.w),a3
	move.b	1(a1),(a3)+
	move.b	3(a1),(a3)+
	move.b	5(a1),(a3)+
	addq.l	#6,a1
	subq.w	#3,d1
.w2:	tst.w	d1
	bgt.s	.w
	move.w	#1,aff_dac_change
	moveq	#1,d0
	rts

; Palette d'avant le fondu rendue (0xcc00 : palette rendue de son ombre 7AA2).
fondu_rendre:
	lea	fd_sauve,a0
	lea	aff_dac,a1
	move.w	#768/4-1,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	move.w	#1,aff_dac_change
	rts

	section	bss
fd_sauve:	ds.b	768
crochet_fondu:	ds.l	1		; fondu de l'ecran (VOL.PRG : voljeu.s) : d0 = couleur cible
fd_n:		ds.w	1		; composantes (3 par couleur presente)
fd_max:		ds.w	1		; M
fd_cpt:		ds.w	1		; pas restants
fd_cur:		ds.w	768*4		; composantes en cours, puis (FD_SENS) +1 / -1, (FD_D) |d|,
					;  (FD_ERR) erreurs
fd_idx:		ds.b	256		; couleurs presentes
fd_marques:	ds.b	256
	section	text
