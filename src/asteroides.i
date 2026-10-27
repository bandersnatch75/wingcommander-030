; asteroides.i - champs d'asteroides et de mines (overlay 0x48610 ; modele : tools-py/wc/asteroides.py)
; Zones enregistrees par une vague (0x49150 : table CDF6, 0x14 octets : type 0x16 asteroides / 0x17
; mines, centre, rayon (+0xE, +0x10), nombre (+0x12) ; BFF6 zones), zone ou se trouve le joueur (C362,
; 0x49196, tous les 16 pas), objets crees autour de lui et remplaces au fil du vol (0x490b7, depuis le
; decor 0x2a9a6 : 20 places 6610, objets 10-60), rendus quand il s'eloigne (0x48fcb). Mines (classe
; 0x21) : elles foncent sur le joueur (0x48f3e). Asteroide touche : eclats (classe 0x28, 0x2b816).

A_ZONES		equ	$CDF6
A_NZONES	equ	$BFF6
A_ZONE		equ	$C362
A_PLACES	equ	$6610		; 20 octets : objets du champ (-1 : libre)
A_VITESSE	equ	$39A2		; vitesse du joueur (0x2d1ed)
A_NOMBRE	equ	$39A4		; objets du champ
A_O3F		equ	$3F		; objet de calcul (place d'un nouvel objet)

	section	text

; d0.w = type, a0 = centre, d1.w = rayon, d2.w = nombre : zone de la vague (0x49150 ; 7 au plus).
F_49150:
	move.w	A_NZONES(a5),d3
	cmp.w	#7,d3
	bge.s	.f
	mulu	#$14,d3
	lea	A_ZONES(a5,d3.l),a1
	move.w	d0,(a1)
	move.l	(a0)+,2(a1)
	move.l	(a0)+,6(a1)
	move.l	(a0),10(a1)
	move.w	d1,$10(a1)
	move.w	d1,$e(a1)
	move.w	d2,$12(a1)
	addq.w	#1,A_NZONES(a5)
.f:	rts

; d0.w = s : objet du champ rendu (0x4879a).
F_4879a:
	bsr	F_286e6
	move.w	A_NOMBRE(a5),d0
	subq.w	#1,d0
	bpl.s	.p
	moveq	#0,d0
.p:	move.w	d0,A_NOMBRE(a5)
	rts

; zone quittee : objets du champ rendus (0x487be).
F_487be:
	move.l	d4,-(sp)
	moveq	#0,d4
.l:	move.b	A_PLACES(a5,d4.w),d0
	ext.w	d0
	bsr	F_4879a
	st	A_PLACES(a5,d4.w)
	addq.w	#1,d4
	cmp.w	#20,d4
	blt.s	.l
	clr.w	A_ZONE(a5)
	move.l	(sp)+,d4
	rts

; -> d0 = |0x19 - vitesse| x 2 (0x487e5).
F_487e5:
	moveq	#$19,d0
	sub.w	A_VITESSE(a5),d0
	bpl.s	.p
	neg.w	d0
.p:	add.w	d0,d0
	rts

; -> d0 = min(0x14, hasard(7) + 10) (0x487f8).
F_487f8:
	moveq	#7,d0
	bsr	m_hasard
	add.w	#$a,d0
	cmp.w	#$14,d0
	ble.s	.f
	moveq	#$14,d0
.f:	rts

; d0.w = s, d1.w = retourner : axes de s permutes au hasard (une chance sur deux dans chaque sens),
; avant retourne une fois sur deux si demande (0x48818).
F_48818:
	ENTREE_L 12
	move.w	d0,d4
	move.w	d1,d5
	OV	O_DROITE,d4,a2,d0
	OV	O_HAUT,d4,a3,d0
	OV	O_AVANT,d4,a4,d0
	bsr	pourcent
	cmp.w	#$32,d0
	bge.s	.b
	move.l	a2,a0			; d' = a, a' = h, h' = d
	lea	-12(a6),a1
	bsr	v_copie
	move.l	a4,a0
	move.l	a2,a1
	bsr	v_copie
	move.l	a3,a0
	move.l	a4,a1
	bsr	v_copie
	lea	-12(a6),a0
	move.l	a3,a1
	bsr	v_copie
	bra.s	.r
.b:	move.l	a3,a0			; h' = a, a' = d, d' = h
	lea	-12(a6),a1
	bsr	v_copie
	move.l	a4,a0
	move.l	a3,a1
	bsr	v_copie
	move.l	a2,a0
	move.l	a4,a1
	bsr	v_copie
	lea	-12(a6),a0
	move.l	a2,a1
	bsr	v_copie
.r:	tst.w	d5
	beq.s	.f
	bsr	pourcent
	cmp.w	#$32,d0
	bge.s	.f
	move.l	a4,a0
	bsr	v_neg
.f:	SORTIE_L

; a0 = mot : ramene a un multiple de d0.w (reste signe) (0x48964).
F_48964:
	move.w	(a0),d1
	ext.l	d1
	divs	d0,d1
	swap	d1
	sub.w	d1,(a0)
	rts

; a0 = centre, a1 = point, d0.w = r -> d0 = 1 si le point est a moins de r du centre (0x2840a).
a_dans:
	move.w	d0,-(sp)
	move.l	a1,d1
	lea	a_tmp,a1
	exg	d1,a0
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	move.l	8(a0),8(a1)
	move.l	d1,a0
	bsr	v_moins
	lea	a_tmp,a0
	move.w	(sp)+,d0
	bra	F_8ee0

; a0 = zone, a1 = point -> d0 = 1 si le point est dans la zone + 0x10CC (0x48c7b).
F_48c7b:
	move.w	$e(a0),d0
	add.w	#$10cc,d0
	addq.l	#2,a0
	bra.s	a_dans

; d0.w = s, a0 = point, d1.w = devant : nouvel objet s du champ en a0 (0x4897a) : asteroide (classe
; 0x22-0x26 au hasard) ou mine (0x21). devant : cap vers la position future du joueur, vitesse pour
; l'y rencontrer ; sinon cap vers le centre de la zone, axes au hasard, recule d'au plus 1000 x avant.
F_4897a:
	ENTREE_L 12
	move.w	d0,d4
	move.w	d1,d6			; devant
	move.l	a0,a3
	moveq	#$21,d5			; classe
	move.w	A_ZONE(a5),d0
	cmp.w	#$16,(a5,d0.l)
	bne.s	.c
	moveq	#5,d0
	bsr	m_hasard
	add.w	#$22,d0
	move.w	d0,d5
.c:	move.w	d4,d0
	move.w	d5,d1
	moveq	#-1,d2
	bsr	F_2cacc
	OV	O_POS,d4,a1,d0
	move.l	a3,a0
	bsr	v_copie
	cmp.w	#$21,d5
	bne.s	.a
	moveq	#0,d6			; mine : cap sur le joueur, axes au hasard
	move.w	d4,d0
	lea	O_POS(a5),a0
	bsr	p_orienter
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_48818
	moveq	#2,d7			; (vitesse)
	bra	.v
.a:	tst.w	d6
	beq	.z
	moveq	#$f,d0			; devant le joueur
	bsr	m_hasard
	move.w	d0,d3
	move.b	$bff4(a5),d1
	ext.w	d1
	moveq	#$41,d0
	cmp.w	#4,d1
	bge.s	.a1
	move.b	$39a6(a5,d1.w),d0
	ext.w	d0
.a1:	add.w	d3,d0
	move.w	d0,d7			; n
	bsr	F_487e5
	bsr	m_hasard
	sub.w	d0,d7
	moveq	#7,d0
	tst.w	$660e(a5)
	beq.s	.a2
	moveq	#$2d,d0
.a2:	cmp.w	d0,d7
	bge.s	.a3
	move.w	d0,d7
.a3:	lea	O_VIT(a5),a0		; p = position future du joueur
	lea	-12(a6),a1
	bsr	v_copie
	move.l	a1,a0
	move.w	d7,d0
	ext.l	d0
	lsl.l	#8,d0
	bsr	v_fois
	lea	O_POS(a5),a0
	lea	-12(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	p_orienter
	OV	O_POS,d4,a0,d0		; distance de p a s (0x27db2)
	lea	a_tmp,a1
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	move.l	8(a0),8(a1)
	lea	-12(a6),a0
	bsr	v_moins
	lea	a_tmp,a0
	bsr	m_long
	bsr	en_mot
	move.w	d0,a4			; d
	bsr	c_rand			; q = max(3, n - rand x 5 / 0x8000)
	mulu	#5,d0
	moveq	#15,d1
	lsr.l	d1,d0
	move.w	d7,d1
	sub.w	d0,d1
	cmp.w	#3,d1
	bge.s	.a4
	moveq	#3,d1
.a4:	move.w	a4,d0
	ext.l	d0
	divs	d1,d0
	move.w	d0,d7
	bra.s	.v
.z:	move.w	A_ZONE(a5),d0		; vers le centre de la zone
	lea	2(a5,d0.l),a0
	move.w	d4,d0
	bsr	p_orienter
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_48818
	moveq	#0,d7
	bsr	pourcent
	cmp.w	#$14,d0
	blt.s	.v
	bsr	F_487f8
	move.w	d0,d7
.v:	bsr	a_ennemi_16000		; (ennemi a moins de 16 000 : immobile)
	beq.s	.v1
	moveq	#0,d7
.v1:	OV	O_AVANT,d4,a0,d0	; vitesse = avant x di
	OV	O_VIT,d4,a1,d0
	bsr	v_copie
	move.l	a1,a0
	move.w	d7,d0
	ext.l	d0
	lsl.l	#8,d0
	bsr	v_fois
	tst.w	d6
	bne.s	.m
	move.w	#$3e8,d0		; recule : position - avant x (hasard(1000) << 8, 16 bits)
	bsr	m_hasard
	lsl.w	#8,d0
	ext.l	d0
	move.l	d0,d7
	OV	O_AVANT,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_copie
	move.l	a1,a0
	move.l	d7,d0
	bsr	v_fois
	lea	-12(a6),a0
	OV	O_POS,d4,a1,d0
	bsr	v_moins
.m:	cmp.w	#$21,d5
	bne.s	.f
	OV	O_POS,d4,a2,d0		; mine : mots bas des coordonnees multiples de 200
	moveq	#3-1,d7
.m1:	lea	2(a2),a0
	move.w	#200,d0
	bsr	F_48964
	addq.l	#4,a2
	dbra	d7,.m1
.f:	clr.b	$ae75(a5,d4.w)
	OWS	O_BB8E,d4,#0,d0
	addq.w	#1,A_NOMBRE(a5)
	SORTIE_L

; -> Z = 0 (d0 = 1) si un ennemi (vaisseau de l'equipe 1) est a moins de 16 000 du joueur
; (0x21bfa (0, 16 000)).
a_ennemi_16000:
	move.l	d4,-(sp)
	moveq	#0,d4
.s:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$c,O_TYPE(a5,d0.w)
	blt.s	.n
	cmp.w	#1,O_EQUIPE(a5,d0.w)
	bne.s	.n
	lea	O_POS(a5),a0
	OV	O_POS,d4,a1,d0
	move.w	#$3e80,d0
	bsr	a_dans
	tst.w	d0
	bne.s	.f
.n:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.s
	moveq	#0,d0
.f:	move.l	(sp)+,d4
	tst.w	d0
	rts

; -> d0 = 1 si une place est trouvee (a_point), d1 = devant (0x48cb9) : devant le joueur (objet 0x3F :
; ses axes, tournes au hasard et selon ses vitesses de rotation), a 0xBEA ; hors de 3000 de lui et dans
; la zone ; devant : cone de la classe du joueur (39AA) ou cadre 5-20, au hasard -> rencontre.
F_48cb9:
	ENTREE
	moveq	#0,d0
	moveq	#A_O3F,d1
	bsr	F_27bc4
	lea	O_POS(a5),a0
	lea	O_POS+12*A_O3F(a5),a1
	bsr	v_copie
	moveq	#$14,d0
	bsr	F_44de3
	move.w	d0,d4			; si
	moveq	#$23,d0
	bsr	F_44de3
	move.w	d0,d5			; di
	moveq	#0,d6			; devant
	move.w	d5,d7			; |di|
	bpl.s	.ad
	neg.w	d7
.ad:	tst.w	$6624(a5)
	bne.s	.b
	move.b	$bff4(a5),d0
	ext.w	d0
	cmp.w	#3,d0
	bgt.s	.b
	add.w	d0,d0
	move.b	$39aa(a5,d0.w),d1
	ext.w	d1
	cmp.w	d4,d1
	bge.s	.r
	move.b	$39ab(a5,d0.w),d1
	ext.w	d1
	cmp.w	d4,d1
	ble.s	.r
	cmp.w	#$13,d7
	bge.s	.r
	bsr	pourcent
	cmp.w	#$3c,d0
	bge.s	.r
	moveq	#1,d6
	bra.s	.r
.b:	move.w	d4,d0
	bpl.s	.b1
	neg.w	d0
.b1:	cmp.w	#5,d0
	ble.s	.r
	cmp.w	#$14,d0
	bge.s	.r
	cmp.w	#5,d7
	ble.s	.r
	cmp.w	#$14,d7
	bge.s	.r
	bsr	pourcent
	cmp.w	#$1e,d0
	bge.s	.r
	moveq	#1,d6
.r:	move.w	$bf42(a5),d2		; tournes selon les vitesses de rotation (0x46435)
	lea	.borne(pc),a0
	bsr	F_46435
	add.w	d0,d4
	move.w	$bd9a(a5),d2
	lea	.borne(pc),a0
	bsr	F_46435
	add.w	d0,d5
	move.w	d5,d0			; lacet (0x277cc), puis tangage (0x27641)
	lea	O_DROITE+12*A_O3F(a5),a0
	lea	O_AVANT+12*A_O3F(a5),a1
	moveq	#1,d1
	bsr	m_tourner
	move.w	d4,d0
	lea	O_HAUT+12*A_O3F(a5),a0
	lea	O_AVANT+12*A_O3F(a5),a1
	moveq	#0,d1
	bsr	m_tourner
	lea	O_POS+12*A_O3F(a5),a0	; point a 0xBEA devant
	lea	a_point,a1
	bsr	v_copie
	move.l	a1,a0
	lea	O_AVANT+12*A_O3F(a5),a1
	move.w	#$bea,d0
	bsr	v_decaler
	lea	O_POS(a5),a0		; hors de 3000 du joueur
	lea	a_point,a1
	move.w	#$bb8,d0
	bsr	a_dans
	tst.w	d0
	bne.s	.non
	move.w	A_ZONE(a5),d0		; dans la zone
	lea	(a5,d0.l),a0
	move.w	$e(a0),d0
	addq.l	#2,a0
	lea	a_point,a1
	bsr	a_dans
	tst.w	d0
	beq.s	.non
	moveq	#1,d0
	bra.s	.f
.non:	moveq	#0,d0
.f:	move.w	d6,d1
	SORTIE
.borne:	dc.w	-15,15,-150,150

; -> d0 = nouvel objet du champ, -1 sinon (0x48ed8).
F_48ed8:
	move.l	d4,-(sp)
	bsr	F_286b8
	move.w	d0,d4
	cmp.w	#-1,d0
	beq.s	.f
	bsr	F_48cb9
	tst.w	d0
	beq.s	.n
	move.w	d4,d0
	lea	a_point,a0
	bsr	F_4897a
	move.w	d4,d0
	bra.s	.f
.n:	moveq	#-1,d0
.f:	move.l	(sp)+,d4
	rts

; d0.w = s -> d0 = 1 si s est encore assez pres du joueur (0x48ea0 ; rayon 0x48e80 hors ecran).
F_48ea0:
	OV	O_POS,d0,a1,d1
	add.w	d0,d0
	move.w	#$10cc,d1
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d0.w)
	bne.s	.r
	move.l	a1,-(sp)
	move.w	A_VITESSE(a5),d2	; (0x48e80)
	lea	.borne(pc),a0
	bsr	F_46435
	move.w	d0,d1
	move.l	(sp)+,a1
.r:	move.w	d1,d0
	lea	O_POS(a5),a0
	bra	a_dans
.borne:	dc.w	0,$14,$10cc,$c1c

; d0.w = s : mine, cap sur la position future du joueur, accelere (0x48f3e).
F_48f3e:
	ENTREE_L 12
	move.w	d0,d4
	lea	O_VIT(a5),a0
	lea	-12(a6),a1
	bsr	v_copie
	move.l	a1,a0
	move.l	#$1400,d0
	bsr	v_fois
	lea	O_POS(a5),a0
	lea	-12(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	p_orienter
	OV	O_VIT,d4,a0,d0
	OV	O_AVANT,d4,a1,d0
	move.l	#$1400,d0
	bsr	v_ajout_fois
	SORTIE_L

; d0.w = s, d1.w = place k (0x48fcb) : une fois toutes les 20 images (C752), rendu s'il est trop
; loin ; mine a l'ecran assez grosse (B862 > 1500) et lente : cap sur le joueur.
F_48fcb:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	$c752(a5),d0
	ext.l	d0
	divs	#$14,d0
	swap	d0
	cmp.w	d1,d0
	bne.s	.f
	move.w	d4,d0
	bsr	F_48ea0
	tst.w	d0
	bne.s	.m
	move.w	d4,d0
	bsr	F_4879a
	bra.s	.f
.m:	move.w	d4,d5
	add.w	d5,d5
	cmp.w	#$21,O_CLASSE(a5,d5.w)
	bne.s	.f
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d5.w)
	beq.s	.f
	cmp.w	#$5dc,O_B862(a5,d5.w)
	bls.s	.f
	move.w	d4,d0
	bsr	F_2d1ed
	cmp.w	#$14,d0
	bge.s	.f
	move.w	d4,d0
	bsr	F_48f3e
.f:	movem.l	(sp)+,d4-d5
	rts

; chaque image du decor dans une zone (0x490b7) : places du champ suivies (0x48fcb) ; une place
; libre : nouvel objet, d'autant plus souvent que le joueur va vite.
F_490b7:
	movem.l	d4-d5,-(sp)
	moveq	#-1,d5
	tst.w	$660e(a5)
	beq.s	.v
	NONMOD	144			; champ d'asteroides, 660E (0x49033)
.v:	moveq	#0,d0
	bsr	F_2d1ed
	move.w	d0,A_VITESSE(a5)
	moveq	#0,d4
.p:	move.b	A_PLACES(a5,d4.w),d0
	ext.w	d0
	cmp.w	#-1,d0
	bne.s	.o
	move.w	d4,d5
	bra.s	.n
.o:	move.w	d4,d1
	bsr	F_48fcb
.n:	addq.w	#1,d4
	cmp.w	#20,d4
	blt.s	.p
	cmp.w	#-1,d5
	beq.s	.f
	move.w	#$d7,d0
	bsr	m_hasard
	move.w	A_VITESSE(a5),d1
	add.w	#$1e,d1
	cmp.w	d1,d0
	bge.s	.f
	bsr	F_48ed8
	move.b	d0,A_PLACES(a5,d5.w)
.f:	movem.l	(sp)+,d4-d5
	rts

; d0.w = k : entree dans la zone k (0x49123) : trois premiers objets (places 1 a 3).
F_49123:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_487be
	mulu	#$14,d4
	add.w	#A_ZONES,d4
	move.w	d4,A_ZONE(a5)
	moveq	#1,d4
.l:	bsr	F_48ed8
	move.b	d0,A_PLACES(a5,d4.w)
	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.l
	move.l	(sp)+,d4
	rts

; tous les 16 pas (0x49196) : entree dans une zone (0x49123), ou sortie de la zone (0x487be).
F_49196:
	move.l	d4,-(sp)
	tst.w	$660e(a5)
	bne.s	.f
	move.w	A_ZONE(a5),d0
	bne.s	.s
	moveq	#0,d4
.z:	cmp.w	A_NZONES(a5),d4
	bge.s	.f
	move.w	d4,d0
	mulu	#$14,d0
	lea	A_ZONES(a5,d0.l),a0
	lea	O_POS(a5),a1
	bsr	F_48c7b
	tst.w	d0
	beq.s	.zn
	move.w	d4,d0
	bsr	F_49123
	bra.s	.f
.zn:	addq.w	#1,d4
	bra.s	.z
.s:	lea	(a5,d0.l),a0
	lea	O_POS(a5),a1
	bsr	F_48c7b
	tst.w	d0
	bne.s	.f
	bsr	F_487be
.f:	move.l	(sp)+,d4
	rts

; d0.w = s : dans une zone, la poussiere (type 4) s'efface (0x48f22).
F_48f22:
	add.w	d0,d0
	cmp.w	#4,O_TYPE(a5,d0.w)
	bne.s	.f
	clr.w	O_TYPE(a5,d0.w)
.f:	rts

; d0.w = j, a0 = direction : eclat (classe 0x28) de l'asteroide j, tire par j (0x4868f) : au bord de
; j dans la direction (demi rayon), cap tourne au hasard (lacet puis tangage, +-20), vitesse de j +
; 0 a 5.
F_4868f:
	ENTREE_L 12
	move.w	d0,d4
	lea	-12(a6),a1
	bsr	v_copie
	bsr	F_286b8
	move.w	d0,d5
	cmp.w	#-1,d0
	beq	.f
	move.w	d5,d0
	moveq	#$28,d1
	move.w	d4,d2
	bsr	F_2cacc
	OWS	O_BB8E,d5,#$28,d0
	move.b	d4,O_TIREUR(a5,d5.w)
	lea	-12(a6),a0		; v = direction de longueur rayon(j) / 2 (0x283ee)
	move.w	d4,d0
	add.w	d0,d0
	move.w	O_RAYON(a5,d0.w),d6
	asr.w	#1,d6
	bsr	a_longueur
	OV	O_POS,d4,a0,d0
	OV	O_POS,d5,a1,d0
	bsr	v_copie
	lea	-12(a6),a0
	bsr	v_plus
	lea	-12(a6),a0
	OV	O_AVANT,d5,a1,d0
	bsr	v_copie
	move.w	d5,d0
	bsr	o_reorthonormer
	moveq	#$14,d0
	bsr	F_44de3
	move.w	d0,d1
	move.w	d5,d0
	moveq	#1,d2			; lacet
	bsr	p_tourner_objet
	moveq	#$14,d0
	bsr	F_44de3
	move.w	d0,d1
	move.w	d5,d0
	moveq	#0,d2			; tangage
	bsr	p_tourner_objet
	OV	O_AVANT,d5,a0,d0
	OV	O_VIT,d5,a1,d0
	bsr	v_copie
	move.w	d4,d0
	bsr	F_2d1ed
	move.w	d0,d6
	moveq	#5,d0
	moveq	#0,d1
	bsr	F_ae23
	add.w	d0,d6
	OV	O_VIT,d5,a0,d0
	bsr	a_longueur
.f:	SORTIE_L

; a0 = vecteur, d6.w = n : ramene a la longueur n (0x283ee : normalise, puis x n). Garde a0.
a_longueur:
	movem.l	d1-d7/a0,-(sp)
	bsr	vol_normaliser
	movem.l	(sp)+,d1-d7/a0
	move.w	d6,d0
	ext.l	d0
	lsl.l	#8,d0
	bra	v_fois

; d0.w = j, d1.w = n : asteroide j touche (0x2b816) : une chance sur n, il eclate en 2 ou 3 eclats
; (vitesse de j) et explose ; sinon une chance sur 8, un eclat (le long du choc C6B2).
F_2b816:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d0
	subq.w	#1,d0
	bsr	m_hasard
	tst.w	d0
	bne.s	.u
	moveq	#1,d0
	bsr	m_hasard
	addq.w	#2,d0
	move.w	d0,d5
	bra.s	.t
.e:	move.w	d4,d0
	OV	O_VIT,d4,a0,d1
	bsr	F_4868f
.t:	dbra	d5,.e
	moveq	#-1,d0
	move.w	d4,d1
	bsr	F_2e7c5
	bra.s	.f
.u:	moveq	#7,d0
	bsr	m_hasard
	tst.w	d0
	bne.s	.f
	move.w	d4,d0
	lea	$c6b2(a5),a0
	bsr	F_4868f
.f:	movem.l	(sp)+,d4-d5
	rts

	section	bss
a_tmp:		ds.l	3
a_point:	ds.l	3		; place d'un nouvel objet (0x48cb9)
	section	text
