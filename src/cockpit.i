; cockpit.i - affichage du vol en 68030 (TrainSim) : objets de la vue (tri 0x8818, dessin 0x8939,
; effacement 0x8897), viseur et marques de la cible (0x23c9e, 0x23753, 0x23de7) avec le
; verrouillage des missiles (0x234a7), textes du TrainSim (0x6bfa), vue recopiee a l'ecran
; (0x53bb), "Get Ready" (0x3e516), aiguillage des affichages appeles par la logique
; (aff_crochet : offset dans d0, comme appel_affichage). Au pixel pres comme le modele (vue.py,
; cockpit.py, monde.py). A inclure apres pilotes.i, texte.i ; instruments : instruments.i.
; Conventions de ia.i (d0-d3/a0-a1 detruits, d4-d7/a2-a4 gardes, a5 = DGROUP).

C_VUE		equ	$A812		; descripteurs : vue, ecran
C_ECRAN		equ	$9EA2
C_FOND		equ	$2E25		; couleur du fond de la vue (octet)
V_PRIS		equ	$3C0F		; marques du tri (mots)
V_LISTE		equ	$42E8		; objets a dessiner (bx), fin -1
V_PROF		equ	$B862
V_X		equ	$ACC4		; position a l'ecran (relative au centre ; $7D00 : absent)
V_Y		equ	$AD44
V_TYPE		equ	$BD1A
V_ECH		equ	$B8F6
V_DRAP		equ	$B7CA
V_VUE		equ	$BB02
V_ANGLE		equ	$BEB2
V_EX		equ	$BC0E		; place du dernier dessin
V_EY		equ	$BC8E
V_IMG		equ	$C754		; mots longs (4 i)
V_DECOR		equ	$9F46		; images des types 2 et 4
V_COURANT	equ	$3C8F
V_CX		equ	$3BE4
V_CY		equ	$3BE6
C_EQUIPE	equ	$BE94

	section	text

; p_coul = couleur du fond de la vue
coul_fond:
	moveq	#0,d0
	move.b	C_FOND(a5),d0
	move.w	d0,p_coul
	rts

; --- objets de la vue ----------------------------------------------------------------------------
; 0x8818 : tri par selection du plus profond (le premier en cas d'egalite), arret a la profondeur
; 0 ; retenus : X <> $7D00, type <> 0, et type <= 4 (non signe) ou echelle > 4 (signee).
aff_8818:
	ENTREE
	lea	-64*4(sp),sp		; (cles triees : profondeur << 16 | 255 - bx, decroissantes)
	move.l	sp,a3
	moveq	#0,d7			; nombre de cles
	moveq	#0,d4			; bx
.c:	moveq	#0,d0
	move.w	V_PROF(a5,d4.w),d0
	beq.s	.z
	move.w	#-1,V_PRIS(a5,d4.w)	; (pris : toute profondeur non nulle, comme l'original)
	swap	d0
	move.w	#255,d1
	sub.w	d4,d1
	move.w	d1,d0
	move.w	d7,d2
	lea	(a3,d7.w*4),a0
.i:	subq.w	#1,d2			; insertion (cles toutes differentes)
	bmi.s	.p
	cmp.l	-4(a0),d0
	bls.s	.p
	move.l	-4(a0),(a0)
	subq.l	#4,a0
	bra.s	.i
.p:	move.l	d0,(a0)
	addq.w	#1,d7
	bra.s	.s
.z:	clr.w	V_PRIS(a5,d4.w)
.s:	addq.w	#2,d4
	cmp.w	#128,d4
	blo.s	.c
	lea	V_LISTE(a5),a2		; objets a dessiner, du plus profond au moins profond
	move.l	a3,a0
.o:	subq.w	#1,d7
	bmi.s	.fin
	move.l	(a0)+,d0
	move.w	#255,d5
	sub.w	d0,d5			; bx
	cmp.w	#$7D00,V_X(a5,d5.w)
	beq.s	.o
	move.w	V_TYPE(a5,d5.w),d0
	beq.s	.o
	cmp.w	#4,d0
	bls.s	.ret
	cmp.w	#4,V_ECH(a5,d5.w)
	ble.s	.o
.ret:	move.w	d5,(a2)+
	bra.s	.o
.fin:	move.w	#-1,(a2)
	lea	64*4(sp),sp
	SORTIE

; (0x8818 de l'original : tant qu'il en reste, la plus grande profondeur parmi les 64 objets non
; pris, a egalite le plus petit indice ; fin a profondeur nulle : 4 096 lectures au pire. Ici un
; seul passage et un tri par insertion des profondeurs non nulles : meme liste, memes marques
; V_PRIS ; vrai 030 : 2,15 ms par tour, 5,7 fois Hatari, 2026-10-24.)

; parametres de l'objet bx = d4 (vue, angle, echelle, drapeaux, image)
param_objet:
	move.w	V_VUE(a5,d4.w),p_idx
	move.w	V_ANGLE(a5,d4.w),p_angle
	move.w	V_ECH(a5,d4.w),p_ech
	move.w	V_DRAP(a5,d4.w),p_drap
	move.w	d4,d0
	add.w	d0,d0
	move.l	V_IMG(a5,d0.w),p_img
	rts

; 0x8939 : dessin des objets de la liste au centre de la vue + (X, Y), place gardee en EX, EY.
aff_8939:
	ENTREE
	lea	V_LISTE(a5),a2
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
.o:	move.w	(a2)+,d4
	cmp.w	#-1,d4
	beq.s	.f
	move.w	V_TYPE(a5,d4.w),d5
	beq.s	.o
	move.w	d4,V_COURANT(a5)
	move.w	V_Y(a5,d4.w),d0
	add.w	V_CY(a5),d0
	move.w	d0,V_EY(a5,d4.w)
	move.w	d0,p_y
	move.w	V_X(a5,d4.w),d0
	add.w	V_CX(a5),d0
	move.w	d0,V_EX(a5,d4.w)
	move.w	d0,p_x
	cmp.w	#2,d5
	beq.s	.d
	cmp.w	#4,d5
	beq.s	.d
	bsr	param_objet
	bsr	su_dessiner
	bra.s	.o
.d:	move.l	V_DECOR(a5),p_img
	move.w	V_VUE(a5,d4.w),p_idx
	bsr	tm_image
	bra.s	.o
.f:	SORTIE

; 0x8897 : effacement de chaque objet de la liste a la place de son dernier dessin (fond).
aff_8897:
	ENTREE
	lea	V_LISTE(a5),a2
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	bsr	coul_fond
.o:	move.w	(a2)+,d4
	cmp.w	#-1,d4
	beq.s	.f
	cmp.w	#$7D00,V_X(a5,d4.w)
	beq.s	.o
	move.w	V_TYPE(a5,d4.w),d5
	beq.s	.o
	move.w	V_EX(a5,d4.w),p_x
	move.w	V_EY(a5,d4.w),p_y
	cmp.w	#2,d5
	beq.s	.d
	cmp.w	#4,d5
	beq.s	.d
	bsr	param_objet
	bsr	su_effacer
	bra.s	.o
.d:	move.l	V_DECOR(a5),p_img
	move.w	V_VUE(a5,d4.w),p_idx
	bsr	tm_effacer_image
	bra.s	.o
.f:	SORTIE

; toute la vue a la couleur du fond (0x5415, [0x7A5E] : TM entree 11)
aff_remplir_vue:
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	bsr	coul_fond
	bra	tm_remplir

; --- vue a l'ecran, textes du TrainSim ---------------------------------------------------------------
; 0x53bb : vue recopiee a l'ecran (segments de l'entree [3BEC] de la table des vues).
aff_53bb:
	move.b	$3BEE(a5),d0
	cmp.b	#4,d0
	beq.s	.v4
	cmp.b	#5,d0
	beq.s	.v5
	move.w	#C_VUE,p_desc
	move.w	#C_ECRAN,p_desc2
	clr.w	p_dclip
	move.w	$3BEC(a5),p_rect
	bsr	su_recopier
	tst.w	$be(a5)
	bne.s	.nm2
	rts
.v4:	move.w	#$18,C_ECRAN+6(a5)	; plein ecran : vue recopiee (TM [7A5A]), en y = 24 pour la 4
.v5:	move.w	#C_VUE,p_desc
	move.w	#C_ECRAN,p_desc2
	clr.w	p_dclip
	bsr	tm_copie
	clr.w	C_ECRAN+6(a5)
	tst.w	$be(a5)
	bne.s	.nm2
	rts
.nm2:	NONMOD	71

; 0x6cd6 : bande du haut de la vue remplie du fond (TM 17), sous les textes du TrainSim.
aff_bande:
	ifd	SCORE_ECRAN
	rts				; (variante : score hors de la vue, aff_6bae)
	endc
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	move.w	#10,p_x
	move.w	#10,p_y
	move.w	$A81A(a5),p_x2
	move.w	#$11,p_y2
	bsr	coul_fond
	bra	tm_rectangle

; chaine du DGROUP d0.w -> a0
ch_ds:	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	rts

; sprintf "%0ld" / "%ld" du mot long d0 -> aff_nb (chaine), a0 = aff_nb
aff_ld:
	movem.l	d1-d2/a1,-(sp)
	moveq	#1,d1
	bsr	tx_dec
	lea	aff_nb,a1
	move.l	a1,-(sp)
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	move.l	(sp)+,a0
	movem.l	(sp)+,d1-d2/a1
	rts

; 0x6bae : "Score: %s0 %XTime: %u %X1 UP" (format 0x2c7) en (10, 10) : score [9D98].
	ifd	SCORE_ECRAN
; Variante Performance (comme Beast) : la ligne est ecrite sur l'ecran, centree sur le mur au-dessus
; du cadre de la vue (meme police, bande a elle remplie une fois), et seule la fin changee du
; score et du temps est refaite a chaque image (positions par la table des largeurs de la police).
; Une autre ecriture dans la bande (sc_salir : marquer_zone, pixel_adr, su_recopier) la fait
; refaire entiere. Plus de bande ni de texte dans la vue ; le contexte du texte est laisse comme
; l'original le laisse (la vue, apres "1 UP", y = 10).
SC_DX		equ	44		; decalage de la ligne (10 - fin de "1 UP" ~222 : centree sur 160)
SC_TY		equ	5		; y du texte
SC_X0		equ	50		; bande : centree, dans le mur (le cadre blanc commence en y 16)
SC_X1		equ	270
SC_Y0		equ	3
SC_Y1		equ	14
aff_6bae:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	$9D98(a5),d0		; score : "%s0"
	bsr	aff_ld
	lea	sc_ns,a1
.c1:	move.b	(a0)+,(a1)+
	bne.s	.c1
	move.b	#'0',-1(a1)
	clr.b	(a1)
	moveq	#0,d0			; temps : "%u"
	move.w	$9D96(a5),d0
	moveq	#0,d1
	bsr	tx_dec
	lea	sc_nt,a1
.c2:	move.b	(a0)+,(a1)+
	bne.s	.c2
	bsr	tx_ctx			; a1 = contexte, a2 = police
	move.l	a1,a3
	move.w	(a3),-(sp)		; (descripteur de la vue, rendu a la fin)
	move.w	#C_ECRAN,(a3)
	st	sc_proprio
	tst.b	sc_ok
	bne.s	.inc
	move.w	#SC_X0,p_x		; tout : bande, libelles, nombres
	move.w	#SC_Y0,p_y
	move.w	#SC_X1,p_x2
	move.w	#SC_Y1,p_y2
	bsr	sc_rect
	lea	sc_l1(pc),a0
	moveq	#10+SC_DX,d0
	bsr	sc_texte
	move.w	d0,sc_xs
	lea	sc_ns,a0
	bsr	sc_texte
	lea	sc_l2(pc),a0
	move.w	#10+$82+SC_DX,d0
	bsr	sc_texte
	move.w	d0,sc_xt
	lea	sc_nt,a0
	bsr	sc_texte
	lea	sc_l3(pc),a0
	move.w	#10+$BE+SC_DX,d0
	bsr	sc_texte
	move.w	d0,sc_xf
	st	sc_ok
	bra.s	.cp
.inc:	lea	sc_vs,a0		; fins changees
	lea	sc_ns,a4
	move.w	sc_xs,d0
	bsr	sc_champ
	lea	sc_vt,a0
	lea	sc_nt,a4
	move.w	sc_xt,d0
	bsr	sc_champ
.cp:	lea	sc_ns,a0
	lea	sc_vs,a1
	moveq	#32-1,d0
.c3:	move.b	(a0)+,(a1)+
	dbra	d0,.c3
	bsr	txm_vider		; (ses marques : siennes)
	sf	sc_proprio
	move.w	(sp)+,(a3)		; contexte comme apres l'original
	move.w	sc_xf,d0
	sub.w	#SC_DX,d0
	moveq	#0,d1
	move.w	(a3),d1
	cmp.w	8(a5,d1.l),d0
	ble.s	.x
	move.w	8(a5,d1.l),d0
.x:	move.w	d0,2(a3)
	move.w	#10,4(a3)
	movem.l	(sp)+,d2-d7/a2-a4
	rts

sc_l1:	dc.b	"Score: ",0
sc_l2:	dc.b	"Time: ",0
sc_l3:	dc.b	"1 UP",0
	even

; rectangle p_x - p_x2, p_y - p_y2 de l'ecran (dans l'ecran) remis au fond de la vue : lignes
; remplies sur place, une seule marque
sc_rect:
	movem.l	d2-d4/a2,-(sp)
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	bsr	surface
	move.w	p_y,d4
	move.w	p_y2,d3
	sub.w	d4,d3			; lignes - 1
	move.l	s_table,a2
.l:	moveq	#0,d0
	move.w	(a2,d4.w*2),d0
	add.w	p_x,d0
	move.l	s_base,a0
	add.l	d0,a0
	move.w	p_x2,d0
	sub.w	p_x,d0
	move.b	C_FOND(a5),d1
	bsr	remplir_octets
	addq.w	#1,d4
	dbra	d3,.l
	movem.w	p_x,d2-d3		; (p_x, p_y consecutifs)
	move.w	d3,d0			; y0
	move.w	p_y2,d1
	move.w	p_x2,d3
	bsr	marquer_zone
	movem.l	(sp)+,d2-d4/a2
	rts

; chaine a0 ecrite en (d0.w, SC_TY) par le contexte a3 -> d0.w = x de fin. Garde d2-d7/a2-a6.
sc_texte:
	move.l	a4,-(sp)
	move.l	a0,a4
	move.w	d0,2(a3)
	move.w	#SC_TY,4(a3)
.c:	moveq	#0,d0
	move.b	(a4)+,d0
	beq.s	.f
	bsr	tx_car
	bra.s	.c
.f:	move.w	2(a3),d0
	move.l	(sp)+,a4
	rts

; largeur de la chaine a0 (police a2) -> d1.w. Garde les autres registres.
sc_larg:
	move.l	a0,-(sp)
	move.l	d0,-(sp)
	moveq	#0,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	beq.s	.f
	moveq	#0,d2
	move.b	4(a2,d0.w),d2
	add.w	d2,d1
	bra.s	.c
.f:	move.l	(sp)+,d0
	move.l	(sp)+,a0
	rts

; champ : ancienne chaine a0, nouvelle a4, en x d0.w : depuis le premier caractere different,
; fond remis jusqu'a la plus longue des deux fins, puis la nouvelle fin ecrite.
sc_champ:
.k:	move.b	(a0),d1
	cmp.b	(a4),d1
	bne.s	.d
	tst.b	d1
	beq.s	.f			; (identiques)
	moveq	#0,d2
	move.b	d1,d2
	moveq	#0,d1
	move.b	4(a2,d2.w),d1
	add.w	d1,d0
	addq.l	#1,a0
	addq.l	#1,a4
	bra.s	.k
.d:	move.w	d0,d6			; x du premier different
	bsr	sc_larg			; fins : ancienne, nouvelle
	move.w	d1,d7
	move.l	a4,a0
	bsr	sc_larg
	cmp.w	d1,d7
	bge.s	.m
	move.w	d1,d7
.m:	tst.w	d7
	beq.s	.f
	move.w	d6,p_x
	move.w	#SC_TY,p_y
	move.w	d6,d0
	add.w	d7,d0
	subq.w	#1,d0
	move.w	d0,p_x2
	move.w	#SC_TY+7,p_y2
	bsr	sc_rect
	move.l	a4,a0
	move.w	d6,d0
	bra	sc_texte
.f:	rts

; zone ecrite de l'ecran (x d2 a d3, y d0 a d1) par autre chose : la bande du score est-elle
; touchee ? (refaite entiere a la prochaine image). Garde les registres.
sc_salir:
	tst.b	sc_proprio
	bne.s	.f
	cmp.w	#SC_Y1,d0
	bgt.s	.f
	cmp.w	#SC_Y0,d1
	blt.s	.f
	cmp.w	#SC_X1,d2
	bgt.s	.f
	cmp.w	#SC_X0,d3
	blt.s	.f
	sf	sc_ok
.f:	rts
	else
aff_6bae:
	move.l	$9D98(a5),d0
	bsr	aff_ld
	lea	txt_args,a1
	move.l	#10,(a1)+
	move.l	#10,(a1)+
	move.l	a0,d0
	bset	#31,d0			; (adresse 68030)
	move.l	d0,(a1)+
	move.l	#10+$82,(a1)+
	moveq	#0,d0
	move.w	$9D96(a5),d0
	move.l	d0,(a1)+
	move.l	#10+$BE,(a1)+
	move.w	#$2C7,d0
	bsr	ch_ds
	bra	txt_printf
	endc

; 0xd820 (TrainSim) : contexte des textes de la vue
aff_d820:
	move.w	#$9EE6,TX_CTX(a5)
	rts

; 0x109b2 de la pause (0x6c3e) : "Wave n complete. Bonus Points: %s0" (ou "Mission n"), centre.
aff_pause:
	move.l	$9D9C(a5),d0
	bsr	aff_ld
	move.l	a0,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.w	$A816(a5),2(a1)		; (0xd83e : x, y)
	move.w	$A81C(a5),d0
	add.w	$A818(a5),d0
	ext.l	d0
	divs	#2,d0
	subq.w	#5,d0
	move.w	d0,4(a1)
	lea	txt_args,a1
	moveq	#0,d0
	cmp.w	#-1,$660B(a5)
	beq.s	.m
	move.w	$307B(a5),d0
	addq.w	#1,d0
	move.l	d0,(a1)+
	move.l	(sp)+,d0
	bset	#31,d0
	move.l	d0,(a1)+
	move.w	#$2ED,d0
	bra.s	.p
.m:	move.w	$3079(a5),d0
	addq.w	#1,d0
	move.l	d0,(a1)+
	move.l	(sp)+,d0
	bset	#31,d0
	move.l	d0,(a1)+
	move.w	#$314,d0
.p:	bsr	ch_ds
	bra	txt_tampon

; 0x83f6 : sons coupes (poignees remises a 0)
aff_83f6:
	clr.l	$9152(a5)
	clr.l	$8D98(a5)
	rts

; --- lancement d'une mission de la campagne : tube (0x3c000) -----------------------------------------
; tube a la distance tube_n (plus de 10 : mission.i) : trois morceaux de l'image [9D58] (gauche,
; centre, droite) dans la vue, a l'echelle 0x1a00 / n, autour du centre de la vue
aff_3c000:
	ENTREE
	move.w	tube_n,d7
	cmp.w	#$A,d7
	ble	.f
	move.l	#$1A00,d6
	divs	d7,d6			; echelle
	move.w	$3BE0(a5),d4
	asr.w	#1,d4			; x
	move.w	$3BE2(a5),d5
	asr.w	#1,d5			; y
	move.w	d4,d0
	moveq	#1,d1
	bsr	.p
	bsr	su_boite
	tst.w	d0
	beq.s	.nm
	move.w	ech_brute,d2		; x0
	move.w	ech_brute+4,d3		; x1
	move.w	d3,-(sp)
	move.w	d2,d0
	subq.w	#1,d0
	moveq	#0,d1
	bsr	.p
	bsr	su_dessiner
	move.w	d4,d0
	moveq	#1,d1
	bsr	.p
	bsr	su_dessiner
	move.w	(sp)+,d0
	moveq	#2,d1
	bsr	.p
	bsr	su_dessiner
.f:	SORTIE
.p:	move.w	#C_VUE,p_desc		; d0 = x, d1 = morceau
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d5,p_y
	move.l	$9D58(a5),p_img
	move.w	d1,p_idx
	clr.w	p_angle
	move.w	d6,p_ech
	clr.w	p_drap
	rts
.nm:	NONMOD	135			; (tube hors de la vue)

aff_5363:				; 0x5363 : tampon de la vue rendu (0xe101)
	clr.w	C_VUE(a5)
	rts

; --- "Get Ready" (0x3e516) -------------------------------------------------------------------------
; boite de la lettre d0.w a l'echelle d1.w (en (0, 0) dans la vue) -> d0.w = x1
lettre_x1:
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	clr.w	p_x
	clr.w	p_y
	move.l	$9D60(a5),p_img
	move.w	d0,p_idx
	clr.w	p_angle
	move.w	d1,p_ech
	clr.w	p_drap
	bsr	su_boite
	tst.w	d0
	beq.s	.nm
	move.w	ech_brute+4,d0
	rts
.nm:	NONMOD	72

; avance apres une lettre : d0.w = x1 de sa boite, d1.w = e -> d0.w = x1 + 1 + (2 e >> 8)
lettre_pas:
	addq.w	#1,d0
	move.w	d1,d2
	add.w	d2,d2
	asr.w	#8,d2
	add.w	d2,d0
	rts

; 0x3e516 : "Get Ready" (chaine 0x2514) centre en ([3BE4], [3BE6]) a l'echelle 0xc800 / taille
aff_get_ready:
	move.w	#$2514,d0
	move.w	lancement_taille,d1
; 0x3e516 : d0.w = text (DGROUP), d1.w = size : the text centred at ([3BE4], [3BE6]), at the scale
; 0xc800 / size (letters [9D60])
aff_scaled_text:
	ENTREE
	moveq	#0,d2
	move.w	d0,d2
	lea	(a5,d2.l),a2		; chaine
	move.l	#$c800,d0
	ext.l	d1
	divs.l	d1,d0
	move.w	d0,d7			; e
	moveq	#0,d6			; largeur (0x3e490)
	move.l	a2,a3
.l1:	move.b	(a3)+,d0
	beq.s	.l2
	cmp.b	#10,d0
	beq.s	.l2
	cmp.b	#$41,d0
	blo.s	.e1
	cmp.b	#$7A,d0
	bhi.s	.e1
	and.w	#$ff,d0
	sub.w	#$41,d0
	move.w	d7,d1
	bsr	lettre_x1
	move.w	d7,d1
	bsr	lettre_pas
	add.w	d0,d6
	bra.s	.l1
.e1:	cmp.b	#' ',d0
	bne.s	.l1
	move.w	d7,d0
	muls	#6,d0
	asr.w	#8,d0
	add.w	d0,d6
	bra.s	.l1
.l2:	move.w	V_CX(a5),d4		; si = x - largeur / 2
	ext.l	d6
	divs	#2,d6
	sub.w	d6,d4
	move.w	V_CY(a5),d5		; yy = y - (e << 4 >> 9)
	move.w	d7,d0
	lsl.w	#4,d0
	asr.w	#8,d0
	asr.w	#1,d0
	sub.w	d0,d5
.d:	move.b	(a2)+,d0
	beq	.f
	cmp.b	#10,d0
	beq.s	.f
	cmp.b	#$41,d0
	blo.s	.e2
	cmp.b	#$7A,d0
	bhi.s	.e2
	and.w	#$ff,d0
	sub.w	#$41,d0
	move.w	d0,d6
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	move.w	d4,p_x
	move.w	d5,p_y
	move.l	$9D60(a5),p_img
	move.w	d6,p_idx
	clr.w	p_angle
	move.w	d7,p_ech
	clr.w	p_drap
	bsr	su_dessiner
	move.w	d6,d0
	move.w	d7,d1
	bsr	lettre_x1
	move.w	d7,d1
	bsr	lettre_pas
	add.w	d0,d4
	bra.s	.d
.e2:	cmp.b	#' ',d0
	bne.s	.d
	move.w	d7,d0
	muls	#6,d0
	asr.w	#8,d0
	add.w	d0,d4
	bra	.d
.f:	SORTIE

; --- viseur, marques de la cible, verrouillage ------------------------------------------------------
; 0x8465 : un son si [654] (crochet du son : d0 = 0 ; rendu ignore)
aff_son:
	tst.w	$654(a5)
	beq.s	.f
	movem.l	d1-d3/a0-a1,-(sp)
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	bsr	appel_son
	movem.l	(sp)+,d1-d3/a0-a1
.f:	rts

; --- messages des ecrans du cockpit (fiches 8D20 : gauche, 8D2F : droite) ---------------------------
; Fiche : +0 contexte de texte, +2 x, +4 y, +6 couleur, +8 couleur affichee (mots), +A clignotements
; restants (octet, FF : sans fin), +B texte (decalage, segment : 0 aucun).

; 0x219d1 : a0 = fiche : message redessine ; clignote (couleur du fond 2E16 un tiers du temps :
; horloge 84B4 en ticks de 60 Hz, periodes de 40) ; a chaque retour a la couleur, un clignotement de
; moins (a 0 : couleur du fond). -> d0 = 1 si dessine dans la couleur du fond (rien hors de la vue du
; cockpit : 1)
msg_219d1:
	ENTREE
	move.l	a0,a2
	moveq	#1,d7
	tst.w	$6624(a5)
	bne	.f
	move.w	8(a2),d5		; couleur d'avant
	moveq	#0,d6
	move.b	$2E16(a5),d6		; fond
	move.l	$84B4(a5),d0
	divu.l	#40,d0
	divul.l	#3,d2:d0		; (d2 : reste)
	move.w	d6,d0
	tst.l	d2
	beq.s	.a
	move.w	6(a2),d0
.a:	move.w	d0,8(a2)
	cmp.b	#$FF,$a(a2)
	beq.s	.d
	cmp.w	8(a2),d6
	bne.s	.e
	cmp.w	6(a2),d5
	bne.s	.e
	move.b	$a(a2),d0
	ext.w	d0
	subq.w	#1,d0
	bpl.s	.p
	moveq	#0,d0
.p:	move.b	d0,$a(a2)
.e:	tst.b	$a(a2)
	bne.s	.d
	move.w	d6,8(a2)
.d:	cmp.w	8(a2),d6
	seq	d7
	and.w	#1,d7
	moveq	#0,d1
	move.w	(a2),d1
	lea	(a5,d1.l),a3		; contexte : couleur 1 prise le temps du dessin
	move.b	$a(a3),d5
	move.b	9(a2),$a(a3)
	move.w	$b(a2),d0
	move.w	2(a2),d2
	move.w	4(a2),d3
	moveq	#2,d4
	bsr	txt_7597
	move.b	d5,$a(a3)
.f:	move.l	d7,d0
	SORTIE

; 0x21aa4 : a0 = fiche : message retire (dessine dans la couleur du fond)
aff_21aa4:
	clr.b	$a(a0)
	tst.l	$b(a0)
	beq.s	.z
	move.l	a0,-(sp)
	bsr	msg_219d1
	move.l	(sp)+,a0
.z:	clr.l	$b(a0)
	rts

; 0x21b55 : a0 = fiche : message redessine a chaque image ; retire quand il a fini de clignoter
msg_21b55:
	tst.l	$b(a0)
	beq.s	.f
	move.l	a0,-(sp)
	bsr	msg_219d1
	move.l	(sp)+,a0
	tst.b	$a(a0)
	bne.s	.f
	tst.w	d0
	beq.s	.f
	bsr	aff_21aa4
.f:	rts

; 0x21bac : message de l'ecran de droite (8D2F) d0.w:d1.w (decalage, segment), couleur d2.w, d3.w
; clignotements, s'il n'y est pas deja ; 0x21b81 / 0x21b11 : en bas de l'ecran (y = [9F54] - 6),
; l'ancien retire
msg_21bac:
	cmp.w	$8D3C(a5),d1
	bne.s	msg_21b81
	cmp.w	$8D3A(a5),d0
	bne.s	msg_21b81
	rts
msg_21b81:
	movem.l	d0-d3,-(sp)
	lea	$8D2F(a5),a0
	tst.l	$b(a0)
	beq.s	.a
	bsr	aff_21aa4
.a:	movem.l	(sp)+,d0-d3
	lea	$8D2F(a5),a0
	move.w	#$9F24,(a0)
	move.w	$9F4E(a5),2(a0)
	move.w	$9F54(a5),4(a0)
	subq.w	#6,4(a0)
	move.w	d2,6(a0)
	move.w	d2,8(a0)
	move.w	d0,$b(a0)
	move.w	d1,$d(a0)
	move.b	d3,$a(a0)
	rts

; 0x23385 : fin du verrouillage
aff_23385:
	cmp.w	#-1,$6638(a5)
	ble.s	.a
	move.w	#1,$6636(a5)
.a:	lea	$8D2F(a5),a0		; (0x21be4 -> 0x21aca)
	cmp.w	#SEG_DS,$d(a0)
	bne.s	.b
	move.w	$b(a0),d0
	cmp.w	$77D(a5),d0
	bne.s	.b
	bsr	aff_21aa4
.b:	move.w	#-1,$6638(a5)
	rts

; 0x2334c / 0x2336a : d0.w = n -> d0 = 1 si le verrouillage commence
aff_2336a:
	cmp.w	#-1,$6638(a5)
	bne.s	.n
	move.w	d0,$6638(a5)
	clr.w	$6636(a5)
	move.w	#$167,d0
	bsr	m_hasard
	move.w	d0,$663A(a5)
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; 0x233a8 -> d0
aff_233a8:
	moveq	#5,d0
	bsr	F_222c0
	tst.w	d0
	beq.s	.f
	bsr	aff_23385
	moveq	#$1E,d0
	bsr	m_hasard
	add.w	#10,d0
	neg.w	d0
	move.w	d0,$6638(a5)
	bsr	aff_son
	moveq	#1,d0
.f:	rts

; 0x233f9 : d0.w = distance (x de la cible) -> d0
aff_233f9:
	move.l	d4,-(sp)
	move.w	d0,d4
	tst.w	$6638(a5)
	ble.s	.z
	moveq	#5,d0
	bsr	F_222c0
	tst.w	d0
	bne.s	.u
	subq.w	#1,$6638(a5)
	seq	d0
	and.w	#1,d0
	move.w	d0,$663F(a5)
	beq.s	.so
	bsr	aff_233a8
	tst.w	d0
	bne.s	.u
	bsr	aff_son
	move.w	$77D(a5),d0		; (0x21bac : message 77D)
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E1A(a5),d2
	moveq	#2,d3
	bsr	msg_21bac
	bra.s	.u
.so:	bsr	aff_son
.u:	moveq	#1,d0
	bra.s	.f
.z:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; 0x234a7 : verrouillage d'un missile sur la cible d0.b (-1 : aucune)
aff_234a7:
	ENTREE
	cmp.b	#-1,d0
	beq	.fin
	ext.w	d0
	move.w	d0,d4			; o
	add.w	d4,d4			; 2 o
	move.w	C_EQUIPE(a5,d4.w),d0
	cmp.w	C_EQUIPE(a5),d0
	beq	.fin
	cmp.b	#4,$D251(a5)
	bhs	.fin
	move.w	V_X(a5,d4.w),d5		; si
	cmp.w	#-$7fff,d5
	beq	.r
	move.w	V_Y(a5,d4.w),d6		; di
	cmp.w	#-1,$6638(a5)
	bge.s	.a
	addq.w	#1,$6638(a5)
	bra	.r
.a:	move.w	d5,d0
	muls	d5,d0
	move.w	d6,d1
	muls	d6,d1
	add.w	d1,d0
	cmp.w	#$E10,d0
	bgt.s	.fin
	move.w	$6632(a5),d0
	muls	#5,d0
	move.w	$C473(a5,d0.l),d0
	cmp.w	#$1D,d0
	bne.s	.b
	moveq	#0,d0
	move.w	d4,d1
	asr.w	#1,d1
	bsr	F_27ead
	cmp.w	#-$41,G_COS_J(a5)
	bgt.s	.fin
	moveq	#$12,d0
	bra.s	.c
.b:	cmp.w	#$1F,d0
	bne.s	.fin
	moveq	#$20,d0
.c:	bsr	aff_2336a
	tst.w	d0
	bne.s	.r
	move.w	d5,d0
	bsr	aff_233f9
	bra.s	.r
.fin:	bsr	aff_23385
.r:	SORTIE

; cos / sin de l'original (0x8b45 / 0x8ae9) : d0.w = angle -> d0.w ; hors de 0..359 (apres + 360
; une fois) : mot du PC lu hors de la table, comme l'original (pc_mot).
aff_cos:
	tst.w	d0
	bpl.s	.a
	add.w	#$168,d0
.a:	cmp.w	#$5A,d0
	blo.s	.t
	cmp.w	#$B4,d0
	bhs.s	.b
	sub.w	#$5A,d0
	neg.w	d0
	add.w	#$5A,d0
	bsr.s	.t
	neg.w	d0
	rts
.b:	cmp.w	#$10E,d0
	bhs.s	.c
	sub.w	#$B4,d0
	bsr.s	.t
	neg.w	d0
	rts
.c:	sub.w	#$10E,d0
	neg.w	d0
	add.w	#$5A,d0
.t:	add.w	d0,d0
	add.w	#$3C92,d0
	bra	pc_mot
aff_sin:
	tst.w	d0
	bpl.s	.a
	add.w	#$168,d0
.a:	cmp.w	#$5A,d0
	bhs.s	.b
	neg.w	d0
	add.w	#$5A,d0
	bra.s	.t
.b:	cmp.w	#$B4,d0
	bhs.s	.c
	sub.w	#$5A,d0
	bra.s	.t
.c:	cmp.w	#$10E,d0
	bhs.s	.d
	sub.w	#$B4,d0
	neg.w	d0
	add.w	#$5A,d0
	bsr.s	.t
	neg.w	d0
	rts
.d:	sub.w	#$10E,d0
	bsr.s	.t
	neg.w	d0
	rts
.t:	add.w	d0,d0
	add.w	#$3C92,d0
	bra	pc_mot

; 0x23753 : marques autour de l'objet o. Arguments : am_coul, am_obj (octet), am_cadre,
; am_verrou, am_marge, am_rect (DGROUP : 4 mots, x0 = $8001 : aucune marque).
aff_23753:
	ENTREE
	move.b	am_obj+1,d0
	ext.w	d0
	move.w	d0,d4
	add.w	d4,d4			; 2 o (signe)
	moveq	#0,d0
	move.w	am_rect,d0
	lea	(a5,d0.l),a2		; rect
	moveq	#0,d1
	move.b	C_FOND(a5),d1
	cmp.w	am_coul,d1
	bne.s	.vis
	cmp.w	#-$7fff,(a2)		; effacement : marques precedentes
	beq	.non
	movem.w	(a2),d0-d3
	movem.w	d0-d3,am_loc
	bra	.ok
.vis:	cmp.b	#-1,am_obj+1
	beq	.non
	move.w	V_X(a5,d4.w),d0
	cmp.w	#-$7fff,d0
	beq	.non
	add.w	V_CX(a5),d0
	move.w	d0,am_px
	move.w	d0,p_x
	move.w	V_Y(a5,d4.w),d0
	add.w	V_CY(a5),d0
	move.w	d0,am_py
	move.w	d0,p_y
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	move.w	d4,d0
	add.w	d0,d0
	move.l	V_IMG(a5,d0.w),p_img
	move.w	V_VUE(a5,d4.w),p_idx
	move.w	V_ANGLE(a5,d4.w),p_angle
	move.w	V_ECH(a5,d4.w),p_ech
	move.w	V_DRAP(a5,d4.w),p_drap
	bsr	su_boite
	tst.w	d0
	beq	.non
	movem.w	ech_brute,d0-d3
	move.w	am_marge,d5
	sub.w	d5,d0
	sub.w	d5,d1
	add.w	d5,d2
	add.w	d5,d3
	movem.w	d0-d3,am_loc
.ok:	moveq	#0,d0			; ennemi de la couleur 2E1A dans l'equipe du joueur : 2E18
	move.b	$2E1A(a5),d0
	cmp.w	am_coul,d0
	bne.s	.c
	move.w	C_EQUIPE(a5,d4.w),d0
	cmp.w	C_EQUIPE(a5),d0
	bne.s	.c
	moveq	#0,d0
	move.b	$2E18(a5),d0
	move.w	d0,am_coul
.c:	move.w	am_coul,p_coul
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	tst.w	am_cadre
	beq.s	.coins
	movem.w	am_loc,d0-d3
	movem.w	d0-d1,p_x
	movem.w	d2-d3,p_x2
	bsr	tm_cadre
	bra	.verrou
.coins:	movem.w	am_loc,d4-d7		; x0, y0, x1, y1
	move.w	d6,d0			; d = (x1 - x0) / 6 + 1
	sub.w	d4,d0
	ext.l	d0
	divs	#6,d0
	addq.w	#1,d0
	move.w	d0,d3
	move.w	d4,d0			; (x0, y0)-(x0 + d, y0)
	move.w	d5,d1
	move.w	d4,d2
	add.w	d3,d2
	move.w	d5,a3
	bsr	am_ligne
	move.w	d4,d0			; (x0, y1)-(x0 + d, y1)
	move.w	d7,d1
	move.w	d4,d2
	add.w	d3,d2
	move.w	d7,a3
	bsr	am_ligne
	move.w	d6,d0			; (x1, y0)-(x1 - d, y0)
	move.w	d5,d1
	move.w	d6,d2
	sub.w	d3,d2
	move.w	d5,a3
	bsr	am_ligne
	move.w	d6,d0			; (x1, y1)-(x1 - d, y1)
	move.w	d7,d1
	move.w	d6,d2
	sub.w	d3,d2
	move.w	d7,a3
	bsr	am_ligne
	move.w	d7,d0			; d = (y1 - y0) / 6 + 1
	sub.w	d5,d0
	ext.l	d0
	divs	#6,d0
	addq.w	#1,d0
	move.w	d0,d3
	move.w	d4,d0			; (x0, y0)-(x0, y0 + d)
	move.w	d5,d1
	move.w	d4,d2
	move.w	d5,a3
	add.w	d3,a3
	bsr	am_ligne
	move.w	d4,d0			; (x0, y1)-(x0, y1 - d)
	move.w	d7,d1
	move.w	d4,d2
	move.w	d7,a3
	sub.w	d3,a3
	bsr	am_ligne
	move.w	d6,d0			; (x1, y0)-(x1, y0 + d)
	move.w	d5,d1
	move.w	d6,d2
	move.w	d5,a3
	add.w	d3,a3
	bsr	am_ligne
	move.w	d6,d0			; (x1, y1)-(x1, y1 - d)
	move.w	d7,d1
	move.w	d6,d2
	move.w	d7,a3
	sub.w	d3,a3
	bsr	am_ligne
.verrou:
	tst.w	am_verrou
	beq	.r
	moveq	#0,d0
	move.b	C_FOND(a5),d0
	cmp.w	am_coul,d0
	bne.s	.vv
	cmp.w	#-$7fff,$794(a5)
	beq	.r
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	move.w	$794(a5),p_x
	move.w	$8D9C(a5),p_y
	move.l	$A84C(a5),p_img
	move.w	#1,p_idx
	move.w	d0,p_coul
	bsr	tm_effacer_image
	move.w	#-$7fff,$794(a5)
	bra	.r
.vv:	cmp.w	#-1,$6638(a5)
	ble	.r
	move.w	$BF42(a5),d0
	add.w	$D1AC(a5),d0
	add.w	d0,$663A(a5)
	move.w	$6638(a5),d5
	add.w	d5,d5			; r = 2 [6638]
	move.w	$663A(a5),d0
	bsr	aff_cos
	muls	d5,d0
	asr.l	#8,d0
	add.w	am_px,d0
	move.w	d0,p_x
	move.w	$663A(a5),d0
	bsr	aff_sin
	muls	d5,d0
	asr.l	#8,d0
	add.w	am_py,d0
	move.w	d0,p_y
	move.w	#C_VUE,p_desc
	clr.w	p_dclip
	move.l	$A84C(a5),p_img
	move.w	#1,p_idx
	bsr	tm_image
	move.w	p_x,$794(a5)
	move.w	p_y,$8D9C(a5)
.r:	moveq	#0,d0
	move.b	C_FOND(a5),d0
	cmp.w	am_coul,d0
	beq.s	.efface
	movem.w	am_loc,d0-d3
	movem.w	d0-d3,(a2)
	SORTIE
.non:
.efface:
	move.w	#-$7fff,(a2)
	SORTIE

; segment (d0, d1) - (d2, a3.w) de la vue a la couleur p_coul
am_ligne:
	move.w	d0,p_x
	move.w	d1,p_y
	move.w	d2,p_x2
	move.w	a3,p_y2
	bra	tm_ligne

; d0.w = couleur, d1.b = objet, d2 = cadre, d3 = verrou, a0.w = marge, a1.w = rect : 0x23753
am_appel:
	move.w	d0,am_coul
	move.b	d1,am_obj+1
	move.w	d2,am_cadre
	move.w	d3,am_verrou
	move.w	a0,am_marge
	move.w	a1,am_rect
	bra	aff_23753

; 0x23c9e : dans la vue, apres les objets
aff_23c9e:
	move.b	$C284(a5),d0
	bsr	aff_234a7
	tst.w	$8D96(a5)
	ble.s	.a
	cmp.w	#-1,$B04(a5)
	beq.s	.a
	move.b	$B05(a5),$8CF6(a5)	; (octet bas du mot B04)
	moveq	#0,d0
	move.b	$2E19(a5),d0
	move.b	$8CF6(a5),d1
	moveq	#0,d2
	moveq	#0,d3
	move.w	#2,a0
	move.w	#$79E,a1
	bsr	am_appel
.a:	tst.w	$6638(a5)
	bne.s	.m
	move.w	$C752(a5),d0
	btst	#0,d0
	bne.s	.b
	eor.b	#1,$77F(a5)
.b:	cmp.b	#1,$77F(a5)
	bne.s	.v
.m:	moveq	#0,d0
	move.b	$2E1A(a5),d0
	move.b	$C284(a5),d1
	move.w	$6641(a5),d2
	moveq	#1,d3
	move.w	#1,a0
	move.w	#$796,a1
	bsr	am_appel
.v:	move.w	#C_VUE,p_desc		; viseur
	clr.w	p_dclip
	move.w	V_CX(a5),p_x
	move.w	V_CY(a5),p_y
	move.l	$A84C(a5),p_img
	clr.w	p_idx
	bsr	tm_image
	clr.w	$6634(a5)
	move.l	$70A(a5),d0
	beq.s	.c
	move.w	$8CB0(a5),d1
	bsr	radio_235b0
.c:	cmp.w	#1,$C6(a5)
	bne.s	.f
	bsr	curseur_params
	clr.w	p_rest
	bsr	tm_sauver
	bsr	tm_image
.f:	rts

; curseur de la souris : descripteur [8501], position 84EE, image [84F7] / [84FB], tampon [84FD]
curseur_params:
	move.w	$8501(a5),p_desc
	clr.w	p_dclip
	move.w	$84EE(a5),p_x
	move.w	$84F0(a5),p_y
	move.l	$84F7(a5),p_img
	move.w	$84FB(a5),p_idx
	move.l	$84FD(a5),p_buf
	rts

; curseur des messages (ecrans du cockpit) : ecran, position 8D3E, image [763] / [767], tampon [75F]
curseur_msg_params:
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.w	$8D3E(a5),p_x
	move.w	$8D40(a5),p_y
	move.l	$763(a5),p_img
	move.w	$767(a5),p_idx
	move.l	$75F(a5),p_buf
	rts

; 0x23de7 : apres la recopie de la vue
aff_23de7:
	cmp.w	#1,$C6(a5)
	bne.s	.a
	bsr	curseur_params
	move.w	#1,p_rest
	bsr	tm_sauver
	clr.w	p_rest
.a:	cmp.b	#-1,$8CF6(a5)
	beq.s	.b
	moveq	#0,d0
	move.b	C_FOND(a5),d0
	move.b	$8CF6(a5),d1
	moveq	#0,d2
	moveq	#0,d3
	move.w	#2,a0
	move.w	#$79E,a1
	bsr	am_appel
	st	$8CF6(a5)
.b:	moveq	#0,d0
	move.b	C_FOND(a5),d0
	move.b	$C284(a5),d1
	move.w	$6641(a5),d2
	moveq	#1,d3
	move.w	#1,a0
	move.w	#$796,a1
	bsr	am_appel
	move.l	$70E(a5),d0
	cmp.l	$70A(a5),d0
	beq.s	.c
	tst.l	d0
	beq.s	.c
	moveq	#0,d0
	bsr	radio_2372e
.c:	cmp.w	#8,$767(a5)
	bge.s	.f
	tst.l	$75F(a5)
	beq.s	.f
	bsr	curseur_msg_params
	clr.w	p_rest
	bsr	tm_sauver
	bsr	tm_image
	st	$712(a5)
.f:	rts

; 0x23dcc / 0x246e6 : fond sous le curseur des messages rendu
aff_23dcc:
	cmp.w	#8,$767(a5)
	bge.s	.f
	tst.l	$75F(a5)
	beq.s	.f
	tst.l	$763(a5)
	beq.s	.f
	bsr	curseur_msg_params
	move.w	#1,p_rest
	bsr	tm_sauver
	clr.w	p_rest
.f:	rts

; 0x221e2 : duree de la cible des communications
aff_221e2:
	tst.w	$8D96(a5)
	ble.s	.f
	subq.w	#1,$8D96(a5)
	bgt.s	.f
	bra	radio_26004
.f:	rts

; --- messages radio (0x26230) : texte en haut de la vue, cible des communications (B04) -------------
; Variables locales de l'original (sur sa pile) dans le haut du DGROUP, comme le modele (cockpit.py) :
LOCAUX		equ	$FC00		; 0x235b0 : contexte ($11), cadre ($10), texte coupe ($52), copie
LOCAUX_RADIO	equ	LOCAUX+$D0	; 0x26230 : "nom: texte" ($5A)
CHIFFRES	equ	$9772		; texte du message apres les $

; 0x235b0 : d0.l = message (pointeur lointain), d1.w = couleur (2E25 : efface) : en haut de la vue
; (cadre [780 + 4 k], k = cockpit BFF4 ; 0x13F - 2 x de large, 0x3C de haut), coupe en lignes de
; (largeur / 6) caracteres (retour a la ligne apres le dernier espace : place calculee comme
; l'original, en avant du texte copie) ; 70E = 70A
radio_235b0:
	ENTREE
	move.w	d1,d7
	bsr	loin_adr
	lea	LOCAUX+$74(a5),a1
.c0:	move.b	(a0)+,(a1)+
	bne.s	.c0
	clr.b	LOCAUX+$22(a5)
	moveq	#0,d0
	move.w	$9EE6(a5),d0		; cadre du contexte 9EE6 (16 octets), puis le contexte (17)
	lea	(a5,d0.l),a0
	lea	LOCAUX+$12(a5),a1
	moveq	#16-1,d0
.c1:	move.b	(a0)+,(a1)+
	dbra	d0,.c1
	lea	$9EE6(a5),a0
	lea	LOCAUX(a5),a1
	moveq	#17-1,d0
.c2:	move.b	(a0)+,(a1)+
	dbra	d0,.c2
	move.w	#LOCAUX+$12,LOCAUX(a5)
	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$780(a5,d0.w),d2	; x
	move.w	$782(a5,d0.w),d3	; y
	lea	LOCAUX+$12(a5),a0	; (0x2357e)
	move.w	d2,4(a0)
	move.w	d3,6(a0)
	move.w	#$13F,d0
	sub.w	d2,d0
	move.w	d0,8(a0)
	move.w	d3,d0
	add.w	#$3C,d0
	move.w	d0,$a(a0)
	move.b	d7,LOCAUX+$a(a5)
	st	LOCAUX+$b(a5)
	move.w	8(a0),d6
	sub.w	4(a0),d6
	ext.l	d6
	divs	#6,d6			; caracteres par ligne
	lea	LOCAUX+$74(a5),a0
	lea	LOCAUX+$22(a5),a1
	moveq	#0,d4			; i
	moveq	#-1,d5			; dernier espace
.l:	move.b	(a0),d0
	beq.s	.e
	move.b	d0,(a1)
	cmp.b	#$20,d0
	bne.s	.x
	move.w	d4,d5
.x:	move.w	d4,d0
	addq.w	#1,d0
	ext.l	d0
	divs	d6,d0
	swap	d0
	tst.w	d0
	bne.s	.y
	cmp.w	#-1,d5
	bne.s	.z
	addq.l	#1,a1
	move.b	#$a,(a1)
	bra.s	.y
.z:	move.w	d4,d0
	sub.w	d5,d0
	move.b	#$a,(a1,d0.w)
.y:	addq.l	#1,a0
	addq.l	#1,a1
	addq.w	#1,d4
	bra.s	.l
.e:	clr.b	(a1)
	move.w	#LOCAUX+$22,d0
	move.w	#LOCAUX,d1
	moveq	#2,d4
	bsr	txt_7597
	move.l	$70A(a5),$70E(a5)
	SORTIE

; 0x26004 : fin du message radio : duree 8D96 a 0 (0x221b9), ecran du visage (mode 6 : non modelise),
; 70A = 0
radio_26004:
	clr.w	$8D96(a5)
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#6,d0
	beq.s	.nm
	clr.l	$70A(a5)
	rts
.nm:	NONMOD	136			; (ecran du visage rendu 0x25fb7)

; 0x2372e : d0.w = fin : message 70E efface (couleur du fond de la vue) ; fin : celui en cours
; arrete d'abord
radio_2372e:
	tst.w	d0
	beq.s	.a
	bsr	radio_26004
.a:	move.l	$70E(a5),d0
	moveq	#0,d1
	move.b	C_FOND(a5),d1
	bra	radio_235b0

; 0x23ee1 : nouveau message dans la vue d0.l (pointeur lointain), couleur d1.w, duree d2.w (l'ancien
; arrete et efface)
radio_23ee1:
	tst.w	$8D96(a5)
	ble.s	.a
	movem.l	d0-d2,-(sp)
	moveq	#1,d0
	bsr	radio_2372e
	movem.l	(sp)+,d0-d2
.a:	move.l	d0,$70A(a5)
	move.w	d1,$8CB0(a5)
	move.w	d2,$8D96(a5)
	rts

; a0 = chaine (adresse) ajoutee a CHIFFRES. Modifie a0-a1.
radio_strcat:
	lea	CHIFFRES(a5),a1
.f:	tst.b	(a1)+
	bne.s	.f
	subq.l	#1,a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	rts

; 0x26108 : d0.w = texte (DGROUP) -> CHIFFRES : codes remplaces : $C indicatif du joueur (fiche
; [C240] + 0xE), $N et $P son nom, $R son grade (table 17BE ; '.' double evite) ; autre : rien
radio_26108:
	ENTREE
	clr.b	CHIFFRES(a5)
	moveq	#0,d7
	move.w	$C240(a5),d7		; fiche du joueur
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2		; texte
.l:	move.l	a2,a3			; prochain '$'
.s:	move.b	(a3),d0
	beq	.fin
	cmp.b	#'$',d0
	beq.s	.t
	addq.l	#1,a3
	bra.s	.s
.t:	lea	CHIFFRES(a5),a1		; texte d'avant le '$' ajoute
.e:	tst.b	(a1)+
	bne.s	.e
	subq.l	#1,a1
.c:	cmp.l	a2,a3
	beq.s	.c2
	move.b	(a2)+,(a1)+
	bra.s	.c
.c2:	clr.b	(a1)
	move.b	1(a3),d6		; code
	lea	2(a3),a2
	move.l	d7,d0
	cmp.b	#'C',d6
	bne.s	.n
	add.w	#$E,d0
	bra	.aj
.n:	cmp.b	#'N',d6
	beq	.aj
	cmp.b	#'P',d6
	beq	.aj
	cmp.b	#'R',d6
	bne	.l
	move.w	$1E(a5,d7.l),d0		; grade
	add.w	d0,d0
	move.w	$17BE(a5,d0.w),d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bsr	radio_strcat
	subq.l	#2,a1			; (dernier caractere)
	cmp.b	#'.',(a1)
	bne	.l
	cmp.b	#'.',(a2)
	bne	.l
	clr.b	(a1)
	bra	.l
.aj:	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bsr	radio_strcat
	bra	.l
.fin:	move.l	a2,a0
	bsr	radio_strcat
	SORTIE

; 0x26230 : d0.w = k, d1.w = msg : message radio msg du vaisseau k : cible des communications
; B04 = k, parleur (B06 : pilote nomme D1A2 + k ; B08 : 0x258c0 -> textes 8ED6 + 0x2C B08, lus dans
; COMMUNIC.DAT) ; "nom: texte" (nom : indicatif du pilote nomme, nom 9-12 de la table ACF, ou de la
; classe), codes remplaces, dans la vue pendant (min(5, longueur / 2) + 5) x (ADC + 1) tours ;
; visage (AE0, ADF = 0) : non modelise
radio_26230:
	ENTREE
	move.w	d0,d4			; k
	move.w	d1,d5			; msg
	move.w	d4,$B04(a5)
	move.b	$D1A2(a5,d4.w),d6
	ext.w	d6			; p
	move.w	d6,$B06(a5)
	move.w	d4,d0
	add.w	d0,d0
	move.w	C_EQUIPE(a5,d0.w),d1	; (0x258c0)
	move.w	d6,d0
	cmp.w	#-1,d0
	bne.s	.p
	moveq	#$C,d0
	tst.w	d1
	beq.s	.q
	moveq	#$D,d0
	bra.s	.q
.p:	cmp.w	#1,d1
	bne.s	.q
	subq.w	#1,d0
.q:	move.w	d0,$B08(a5)
	cmp.w	#-1,d0
	beq	.f
	tst.b	$AE0(a5)
	beq.s	.sv
	tst.b	$ADF(a5)
	beq	.nm
.sv:	mulu	#$2C,d0
	add.w	d5,d0
	add.w	d5,d0
	add.w	d5,d0
	add.w	d5,d0
	move.l	$8ED6(a5,d0.l),d7	; texte (pointeur lointain)
	cmp.w	#7,d6			; nom
	bhi.s	.n1
	move.w	d6,d0
	add.w	d0,d0
	move.w	$98CA(a5,d0.w),d0
	add.w	#$E,d0
	bra.s	.n3
.n1:	cmp.w	#9,d6
	blt.s	.n2
	cmp.w	#12,d6
	bgt.s	.n2
	move.w	d6,d0
	add.w	d0,d0
	move.w	$ACF(a5,d0.w),d0
	bra.s	.n3
.n2:	move.w	d4,d0
	add.w	d0,d0
	move.w	I_CLASSE(a5,d0.w),d0
	mulu	#$6F,d0
	move.w	$49DC(a5,d0.l),d0
.n3:	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	lea	LOCAUX_RADIO(a5),a2
.c1:	move.b	(a0)+,(a2)+
	bne.s	.c1
	move.b	#':',-1(a2)
	move.b	#' ',(a2)+
	move.l	d7,d0
	bsr	loin_adr
.c2:	move.b	(a0)+,(a2)+
	bne.s	.c2
	move.w	#LOCAUX_RADIO,d0
	bsr	radio_26108
	lea	LOCAUX_RADIO(a5),a0	; (0x610a : longueur)
	moveq	#-1,d0
.c3:	addq.w	#1,d0
	tst.b	(a0)+
	bne.s	.c3
	lsr.w	#1,d0
	cmp.w	#5,d0
	ble.s	.d
	moveq	#5,d0
.d:	addq.w	#5,d0
	move.b	$ADC(a5),d1
	ext.w	d1
	addq.w	#1,d1
	muls	d1,d0
	move.w	d0,d2			; duree
	lea	CHIFFRES(a5),a0		; (0x2602d)
	lea	$8DF8(a5),a1
.c4:	move.b	(a0)+,(a1)+
	bne.s	.c4
	move.l	#(SEG_DS<<16)|$8DF8,d0
	moveq	#0,d1
	move.b	$2E19(a5),d1
	bsr	radio_23ee1
.f:	SORTIE
.nm:	NONMOD	137			; (visage du message radio 0x26058)

; 0x221a9 (0) puis (1) : ecrans du cockpit a redessiner
aff_221a9:
	clr.w	$CA46(a5)
	clr.w	$CA48(a5)
	rts

; --- aiguillage des affichages (crochet_affichage) -----------------------------------------------
; d0 = offset de la fonction de l'original -> d0 (0)
aff_crochet:
	tst.b	aff_sauter
	bne	.saut
.t:	move.l	d0,d1			; entree de la table de hachage (aff_hache_init) : une lecture
	lsr.l	#5,d1			; au lieu de parcourir aff_table (memoire : le vrai 030 paie
	eor.l	d0,d1			; chaque acces)
	and.w	#63,d1
	lsl.w	#4,d1
	lea	aff_hache,a0
	add.w	d1,a0
	cmp.l	(a0),d0
	bne.s	.z			; (affichage sans effet)
	move.l	4(a0),a1
	movem.l	d4-d7/a2-a4,-(sp)
	ifd	BENCH
	move.w	8(a0),-(sp)		; (mesure : Timer C cumule par affichage, aff_prof)
	move.l	$4ba.w,-(sp)
	jsr	(a1)
	move.l	$4ba.w,d0
	sub.l	(sp)+,d0
	move.w	(sp)+,d1
	lea	aff_prof,a0
	add.l	d0,(a0,d1.w)
	else
	jsr	(a1)
	endc
	movem.l	(sp)+,d4-d7/a2-a4
.z:	moveq	#0,d0
	rts

; tour sans image (aff_sauter, voljeu.s : rattrapage) : les affichages qui ne font que dessiner
; sont sautes ; les instruments sont reduits a ce qui change l'etat du jeu (aff_24bba_logique :
; cible, pannes ; campagne : navigation, alarme, AUTO, communications, fin de mission),
; 0x23c9e au verrouillage (0x234a7, minuterie 6638) : ce qu'ils changent de l'etat du jeu (monde.py,
; 1 000 tours, 4 adversaires, une image sur 2, 3 ou 4 : logique identique). Le reste passe.
.saut:	cmp.l	#$24BBA,d0
	beq.s	.si
	cmp.l	#$23C9E,d0
	beq.s	.sv
	lea	aff_sautes,a0
.s:	move.l	(a0)+,d1
	beq.s	.t
	cmp.l	d1,d0
	bne.s	.s
	moveq	#0,d0
	rts
.si:	movem.l	d4-d7/a2-a4,-(sp)
	bsr	aff_24bba_logique
	movem.l	(sp)+,d4-d7/a2-a4
	moveq	#0,d0
	rts
.sv:	movem.l	d4-d7/a2-a4,-(sp)
	move.b	$C284(a5),d0
	bsr	aff_234a7
	movem.l	(sp)+,d4-d7/a2-a4
	moveq	#0,d0
	rts

; (crochet_rapide, ia.i) comme aff_crochet, mais garde lui-meme d1-d3/a0-a1 (appel_affichage n'a
; plus rien a sauver) : rien pour un affichage saute ou sans effet, tout pour un vrai affichage.
aff_crochet_r:
	movem.l	d1/a0,-(sp)		; entree de la table de hachage (aff_hache_init)
	move.l	d0,d1
	lsr.l	#5,d1
	eor.l	d0,d1
	and.w	#63,d1
	lsl.w	#4,d1
	lea	aff_hache,a0
	add.w	d1,a0
	cmp.l	(a0),d0
	bne.s	.vide			; (affichage sans effet)
	tst.b	aff_sauter
	beq.s	.p0
	tst.w	10(a0)			; (tour sans image : 1 = saute)
	beq.s	.p0
.vide:	movem.l	(sp)+,d1/a0
	moveq	#0,d0
	rts
.p0:	movem.l	(sp)+,d1/a0
	movem.l	d1-d3/a0-a1,-(sp)
	bsr	aff_crochet
	movem.l	(sp)+,d1-d3/a0-a1
	rts

aff_rien:
	rts

; table de hachage des affichages (64 entrees de 16 octets : offset, routine, rang * 8 dans
; aff_table ; vide : 0), cle (offset ^ offset >> 5) & 63, sans collision pour aff_table (verifie ici :
; collision -> NONMOD 200).
aff_hache_init:
	lea	aff_hache,a0
	move.w	#64*4-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lea	aff_table,a1
	moveq	#0,d2			; rang * 8
.e:	move.l	(a1),d0
	beq.s	.f
	move.l	d0,d1
	lsr.l	#5,d1
	eor.l	d0,d1
	and.w	#63,d1
	lsl.w	#4,d1
	lea	aff_hache,a0
	add.w	d1,a0
	tst.l	(a0)
	bne.s	.nm
	move.l	d0,(a0)
	move.l	4(a1),4(a0)
	move.w	d2,8(a0)
	movem.l	a1,-(sp)		; (sautee dans un tour sans image : dans aff_sautes)
	lea	aff_sautes,a1
.sa:	move.l	(a1)+,d1
	beq.s	.sa2
	cmp.l	d1,d0
	bne.s	.sa
	move.w	#1,10(a0)
.sa2:	movem.l	(sp)+,a1
	addq.l	#8,a1
	addq.w	#8,d2
	bra.s	.e
.f:	rts
.nm:	NONMOD	200

	section	data
aff_sautes:				; (tours sans image : rien)
	dc.l	$8818,$8939,$6BAE,$23DCC,$53BB,$23DE7,$7A76,$8897,0
aff_table:
	dc.l	$5415,aff_remplir_vue
	dc.l	$7A5E,aff_remplir_vue
	dc.l	$8818,aff_8818
	dc.l	$8939,aff_8939
	dc.l	$8897,aff_8897
	dc.l	$23C9E,aff_23c9e
	dc.l	$221E2,aff_221e2
	dc.l	$D820,aff_d820
	dc.l	$6BAE,aff_6bae
	dc.l	$109B2,aff_pause
	dc.l	$23DCC,aff_23dcc
	dc.l	$53BB,aff_53bb
	dc.l	$23DE7,aff_23de7
	dc.l	$7A76,aff_bande
	dc.l	$24BBA,aff_24bba
	dc.l	$3E516,aff_get_ready
	dc.l	$83F6,aff_83f6
	dc.l	$221A9,aff_221a9
	dc.l	$3C000,aff_3c000
	dc.l	$5363,aff_5363
	dc.l	$5386,vue_5386
	dc.l	0

	section	bss
	ifd	SCORE_ECRAN
sc_ns:		ds.b	32		; score et temps, nouveaux puis affiches (sc_vs, sc_vt)
sc_nt:		ds.b	32
sc_vs:		ds.b	32
sc_vt:		ds.b	32
sc_xs:		ds.w	1		; x des nombres, de la fin de la ligne
sc_xt:		ds.w	1
sc_xf:		ds.w	1
sc_ok:		ds.b	1		; bande a l'ecran, a jour
sc_proprio:	ds.b	1
	even
	endc
am_coul:	ds.w	1
am_obj:		ds.w	1
am_cadre:	ds.w	1
am_verrou:	ds.w	1
am_marge:	ds.w	1
am_rect:	ds.w	1
am_px:		ds.w	1
am_py:		ds.w	1
am_loc:		ds.w	4
aff_nb:		ds.b	16
aff_sauter:	ds.b	1		; 1 : tour sans image (voljeu.s)
	even
aff_hache:	ds.l	64*4		; (aff_hache_init)
	ifd	BENCH
aff_prof:	ds.l	2*32		; (mesure : ticks du Timer C par entree d'aff_table, 1 sur 2)
	endc
	section	text
