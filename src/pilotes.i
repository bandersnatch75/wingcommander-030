; pilotes.i - entrees des pilotes graphiques de Wing Commander (TM.DRV, SUPERTM.DRV, bloc 0 : VGA)
; utilisees par l'affichage du vol, en 68030, au pixel pres comme le modele (tools-py/wc/pilotes.py,
; lui-meme verifie contre le code original). A inclure apres echelle.i (ECH_BPP = 1, ECH_LIGNE =
; 320).
;
; Memoire du PC : a5 = DGROUP (ordre 68000). Tampons en index (un octet par pixel), lignes de PAS
; octets : l'ecran (segment $A000, 320 x 200) et la vue (segment VUE_SEG, 232 x 81 ; Hornet : 105 lignes) ; un
; descripteur (adresse dans le DGROUP) donne le segment, la table des lignes (mots du DGROUP :
; decalage de chaque ligne) et la decoupe x0, y0, x1, y1. Pointeurs lointains (seg:off, mots
; longs) -> adresses : loin_adr (poignees d'images : segment $100 + fichier, offset bloc + 1 ->
; images.bin ; $A000, VUE_SEG ; tas lointain $8000-$8FFF ; DGROUP).
; Parametres : variables p_xxx (p_desc, p_x, p_y, p_img, p_idx, p_angle, p_ech, p_drap, p_coul ;
; p_dclip <> 0 : decoupe p_clip au lieu de celle du descripteur, copie faite par l'appelant). Les
; routines gardent d4-d7/a2-a6.

VUE_SEG		equ	$9000
SEG_DS		equ	$1231
PAS		equ	320
S_ECRAN		equ	1		; s_genre
S_VUE		equ	2
ECR_ECRIT	equ	200		; (aff_lignes + ECR_ECRIT : lignes ecrites hors recopie de la vue)

	section	text

; --- adresses ------------------------------------------------------------------------------------
; d0.l = pointeur lointain -> a0 = adresse (branche non modelisee si inconnu). Modifie d0-d1.
loin_adr:
	move.l	d0,d1
	swap	d1			; segment
	cmp.w	#$100,d1
	blo.s	.s
	cmp.w	#$200,d1
	blo	poignee_adr
.s:	and.l	#$ffff,d0		; offset
	cmp.w	#$A000,d1
	bne.s	.v
	move.l	aff_ecran,a0
	add.l	d0,a0
	rts
.v:	cmp.w	#VUE_SEG,d1
	bne.s	.d
	move.l	aff_vue,a0
	add.l	d0,a0
	rts
.d:	cmp.w	#SEG_DS,d1
	bne.s	.t
	lea	(a5,d0.l),a0
	rts
.t:	cmp.w	#$8000,d1
	blo.s	.nm
	cmp.w	#VUE_SEG,d1
	bhs.s	.nm
	sub.w	#$8000,d1
	and.l	#$ffff,d1
	lsl.l	#4,d1
	add.l	d1,d0
	move.l	aff_tas,a0
	add.l	d0,a0
	rts
.nm:	NONMOD	60

; d0.l = poignee ($100 + fichier : offset bloc + 1) -> a0 = debut du bloc (images.bin). Modifie
; d0-d1.
poignee_adr:
	move.l	d0,d1			; table directe (poignees_init) : fichier < 64, bloc < 64
	swap	d1
	and.w	#$ff,d1
	cmp.w	#64,d1
	bhs.s	.l
	subq.w	#1,d0
	cmp.w	#64,d0
	bhs.s	.l0
	lsl.w	#6,d1
	add.w	d0,d1
	addq.w	#1,d0
	lea	poig_table,a0
	move.l	(a0,d1.w*4),d1
	beq.s	.l
	move.l	d1,a0
	rts
.l0:	addq.w	#1,d0
.l:	cmp.l	aff_derp,d0		; (hors de la table : recherche dans images.bin)
	bne.s	.c
	move.l	aff_dera,a0
	rts
.c:	move.l	d0,aff_derp
	move.l	d2,-(sp)
	move.l	d0,d1
	swap	d1
	and.w	#$ff,d1			; fichier
	subq.w	#1,d0			; bloc
	move.l	aff_images,a0
	move.w	(a0)+,d2
	subq.w	#1,d2
.e:	cmp.w	(a0),d1
	bne.s	.n
	cmp.w	2(a0),d0
	beq.s	.ok
.n:	lea	16(a0),a0
	dbra	d2,.e
	move.l	(sp)+,d2
	clr.l	aff_derp
	NONMOD	61
.ok:	move.l	8(a0),d0
	move.l	aff_images,a0
	add.l	d0,a0
	move.l	a0,aff_dera
	move.l	(sp)+,d2
	rts

; table directe des poignees (fichier < 64, bloc < 64 -> adresse dans images.bin, 0 : absent)
; depuis l'en-tete d'images.bin. Garde les registres.
poignees_init:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	poig_table,a0
	move.w	#64*64-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	move.l	aff_images,a1
	move.w	(a1)+,d2
	subq.w	#1,d2
	lea	poig_table,a2
.e:	move.w	(a1),d0			; fichier
	cmp.w	#64,d0
	bhs.s	.n
	move.w	2(a1),d1		; bloc
	cmp.w	#64,d1
	bhs.s	.n
	lsl.w	#6,d0
	add.w	d1,d0
	move.l	8(a1),d1
	add.l	aff_images,d1
	move.l	d1,(a2,d0.w*4)
.n:	lea	16(a1),a1
	dbra	d2,.e
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; d0.l = pointeur d'un bloc d'images, d1.w = indice -> a0 = image preparee, Z = 1 si absente
; (pointeur de segment nul, indice hors du bloc). Modifie d0-d1.
image_adr:
	swap	d0			; poignee d'images.bin dans poig_table (fichier < 64, bloc
	cmp.w	#$100,d0		;  < 64) : lue sur place ; sinon par loin_adr
	blo.s	.l0
	cmp.w	#$140,d0
	bhs.s	.l0
	sub.w	#$100,d0		; fichier
	lsl.w	#6,d0
	swap	d0
	subq.w	#1,d0			; bloc - 1
	cmp.w	#64,d0
	bhs.s	.l1
	move.l	d0,a0
	swap	d0
	add.w	a0,d0			; fichier x 64 + bloc - 1
	lea	poig_table,a0
	move.l	(a0,d0.w*4),a0
	cmp.w	#0,a0
	bne.s	.t
	move.w	d0,a0			; (absente de la table : poignee refaite, loin_adr)
	lsr.w	#6,d0
	add.w	#$100,d0
	swap	d0
	move.w	a0,d0
	and.w	#63,d0
	addq.w	#1,d0
	bra.s	.m
.l1:	addq.w	#1,d0			; (poignee rendue : bloc, puis segment)
	swap	d0
	lsr.w	#6,d0
	add.w	#$100,d0
.l0:	swap	d0
.m:	move.l	d0,-(sp)
	swap	d0
	tst.w	d0
	beq.s	.non
	move.l	(sp),d0
	move.w	d1,-(sp)
	bsr	loin_adr
	move.w	(sp)+,d1
	addq.l	#4,sp
.t:	and.l	#$ffff,d1
	cmp.l	(a0),d1
	bhs.s	.non0
	move.l	4(a0,d1.l*4),d0
	add.l	d0,a0
	moveq	#1,d0			; Z = 0
	rts
.non0:	moveq	#0,d0
	rts
.non:	addq.l	#4,sp
	moveq	#0,d0			; Z = 1
	rts

; p_desc -> s_base (adresse du segment), s_table (adresse de la table des lignes dans a5),
; s_clip (decoupe du descripteur, ou p_clip si p_dclip). Modifie d0-d1/a0-a1.
surface:
	moveq	#0,d0
	move.w	p_desc,d0
	tst.w	p_dclip			; meme descripteur, contenu inchange : resultat precedent
	bne.s	.c			; (s_* gardes ; sf_desc remis a 0 par init_affichage)
	cmp.w	sf_desc,d0
	bne.s	.c
	lea	(a5,d0.l),a1
	lea	sf_copie,a0
	cmpm.l	(a0)+,(a1)+
	bne.s	.c
	cmpm.l	(a0)+,(a1)+
	bne.s	.c
	cmpm.l	(a0)+,(a1)+
	beq	.r
.c:	lea	(a5,d0.l),a1
	move.w	d0,sf_desc
	move.l	(a1),sf_copie
	move.l	4(a1),sf_copie+4
	move.l	8(a1),sf_copie+8
	tst.w	p_dclip
	beq.s	.k
	clr.w	sf_desc			; (decoupe imposee : pas gardee)
.k:	bsr	txm_vider		; (marque de texte en attente : pour l'ancienne surface)
	moveq	#0,d1
	move.w	2(a1),d1
	lea	(a5,d1.l),a0
	move.l	a0,s_table
	move.w	(a1),d0
	swap	d0
	clr.w	d0
	bsr	loin_adr
	move.l	a0,s_base
	moveq	#S_ECRAN,d1		; genre de la surface (marquer_zone, pixel_adr)
	cmp.l	aff_ecran,a0
	beq.s	.g
	moveq	#S_VUE,d1
	cmp.l	aff_vue,a0
	beq.s	.g
	moveq	#0,d1
.g:	move.b	d1,s_genre
	clr.w	s_dy			; (ecran : premiere ligne de la table, en lignes de l'ecran ;
	cmp.b	#S_ECRAN,d1		;  tampon de la scene du briefing : 24)
	bne.s	.g2
	move.l	s_table,a0
	moveq	#0,d0
	move.w	(a0),d0
	divu	#320,d0
	move.w	d0,s_dy
.g2:	moveq	#0,d0
	move.w	p_desc,d0
	lea	4(a5,d0.l),a1
	tst.w	p_dclip
	beq.s	.d
	lea	p_clip,a1
.d:	move.l	(a1)+,s_clip
	move.l	(a1),s_clip+4
.r:	rts

; d1.w = x, d2.w = y, d0.w = x de fin (compris) -> a0 = adresse du pixel (surface) ; colonnes d1 a
; d0 de la ligne marquees (ecran ou vue, comme marquer_zone). Modifie d0.
pixel_adr:
	cmp.b	#S_ECRAN,s_genre
	bne.s	.v
	add.w	s_dy,d2			; (ligne de l'ecran)
	movem.l	d0-d3,-(sp)		; (cases des jauges : x d1 a d0, ligne d2)
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	jg_salir
	ifd	SCORE_ECRAN
	bsr	sc_salir		; (bande du score sur l'ecran, cockpit.i)
	endc
	movem.l	(sp)+,d0-d3
	lea	aff_lignes,a0
	st	ECR_ECRIT(a0,d2.w)
	lea	ec_x0,a0
	cmp.w	(a0,d2.w*2),d1
	bge.s	.xe
	move.w	d1,(a0,d2.w*2)
.xe:	cmp.w	400(a0,d2.w*2),d0
	ble.s	.rs
	move.w	d0,400(a0,d2.w*2)
.rs:	sub.w	s_dy,d2
	bra.s	pixel_adr_brut
.v:	tst.b	s_genre
	beq.s	pixel_adr_brut
	cmp.w	vz_ymin,d2
	bge.s	.y0
	move.w	d2,vz_ymin
.y0:	cmp.w	vz_ymax,d2
	ble.s	.y1
	move.w	d2,vz_ymax
.y1:	lea	vz_x0,a0
	cmp.w	(a0,d2.w*2),d1
	bge.s	.x
	move.w	d1,(a0,d2.w*2)
.x:	cmp.w	512(a0,d2.w*2),d0
	ble.s	pixel_adr_brut
	move.w	d0,512(a0,d2.w*2)
; meme chose, sans marque
pixel_adr_brut:
	move.l	s_table,a0
	moveq	#0,d0
	move.w	(a0,d2.w*2),d0
	add.w	d1,d0			; (decalage 16 bits dans le segment, comme l'original)
	move.l	s_base,a0
	add.l	d0,a0
	rts

; --- SUPERTM.DRV ---------------------------------------------------------------------------------
; parametres d'echelle.i depuis p_x, p_y, p_ech, p_angle, p_drap, la surface ; a0 = image
ech_params:
	move.w	p_x,ech_x
	move.w	p_y,ech_y
	move.w	p_ech,ech_s
	move.w	p_angle,d0
	bpl.s	.a
	add.w	#360,d0
.a:	cmp.w	#360,d0			; (360 : tables de l'original lues au-dela, cos 255, sin 0,
	blt.s	.b			;  quadrant 0 : comme 0 ; une planete de la campagne)
	sub.w	#360,d0
.b:	move.w	d0,ech_angle
	move.w	p_drap,d0
	and.w	#$30,d0
	move.w	d0,ech_drap
	move.l	s_clip,ech_clip
	move.l	s_clip+4,ech_clip+4
	move.l	s_table,a1
	moveq	#0,d0
	move.w	(a1),d0
	move.l	s_base,a1
	add.l	d0,a1
	move.l	a1,ech_cible
	rts

; Entree 0 (0x15e9) : image p_img / p_idx mise a l'echelle et tournee (etat de la rotation garde
; dans ech_etat). Lignes de sa boite (0x708, celle de l'effacement) marquees.
su_dessiner:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_adr
	beq.s	.f
	move.w	ech_etat,-(sp)
	bsr	su_boite_brute
	move.w	(sp)+,ech_etat
	tst.w	ech_nboite
	beq.s	.d
	movem.w	ech_brute,d2-d3/d6-d7	; (x0, y0, x1, y1)
	move.w	d3,d0
	move.w	d7,d1
	move.w	d6,d3
	bsr	marquer_zone
.d:	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_adr
	move.l	a0,-(sp)
	bsr	ech_params
	move.l	(sp)+,a0
	bsr	ech_dessiner
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; lignes d0.w a d1.w (comprises) de la surface marquees, sur toute leur largeur (marquer_zone).
; Garde les registres.
marquer_lignes:
	movem.l	d2-d3,-(sp)
	moveq	#0,d2
	move.w	#$7000,d3
	bsr.s	marquer_zone
	movem.l	(sp)+,d2-d3
	rts

; lignes d0.w a d1.w, colonnes d2.w a d3.w (comprises) de la surface marquees : ecran (etendue de
; chaque ligne, ec_x0 / ec_x1 : a convertir ; ECR_ECRIT : ecrites autrement que par la recopie de la
; vue) ou vue (vz_x0 / vz_x1 : a recopier). Garde les registres.
marquer_zone:
	tst.b	s_genre
	beq	.r			; (ni l'ecran ni la vue)
	movem.l	d0-d1/a1,-(sp)
	cmp.b	#S_ECRAN,s_genre
	bne.s	.e
	add.w	s_dy,d0			; (lignes de l'ecran)
	add.w	s_dy,d1
.e:
	tst.w	d0
	bpl.s	.a
	moveq	#0,d0
.a:	cmp.b	#S_VUE,s_genre
	beq.s	.v
	cmp.w	#199,d1
	ble.s	.b
	move.w	#199,d1
.b:	bsr	jg_salir		; (cases des jauges, instruments.i)
	ifd	SCORE_ECRAN
	bsr	sc_salir		; (bande du score sur l'ecran, cockpit.i)
	endc
	sub.w	d0,d1
	bmi.s	.f
	move.l	a0,-(sp)
	lea	aff_lignes+ECR_ECRIT,a1
	add.w	d0,a1
	lea	ec_x0,a0
	add.w	d0,a0
	add.w	d0,a0
.l:	st	(a1)+
	cmp.w	(a0),d2
	bge.s	.l1
	move.w	d2,(a0)
.l1:	cmp.w	400(a0),d3
	ble.s	.l2
	move.w	d3,400(a0)
.l2:	addq.l	#2,a0
	dbra	d1,.l
	move.l	(sp)+,a0
	bra.s	.f
.v:	cmp.w	#255,d1
	ble.s	.c
	move.w	#255,d1
.c:	sub.w	d0,d1
	bmi.s	.f
	cmp.w	vz_ymin,d0		; (lignes marquees : vz_ymin a vz_ymax, pour vz_effacer)
	bge.s	.c1
	move.w	d0,vz_ymin
.c1:	add.w	d0,d1
	cmp.w	vz_ymax,d1
	ble.s	.c2
	move.w	d1,vz_ymax
.c2:	sub.w	d0,d1
	lea	vz_x0,a1
	add.w	d0,a1
	add.w	d0,a1
.m:	cmp.w	(a1),d2
	bge.s	.m1
	move.w	d2,(a1)
.m1:	cmp.w	512(a1),d3
	ble.s	.m2
	move.w	d3,512(a1)
.m2:	addq.l	#2,a1
	dbra	d1,.m
.f:	movem.l	(sp)+,d0-d1/a1
.r:	rts

; marque de texte en attente (tx_car) : caracteres consecutifs (memes lignes, colonnes contigues)
; reunis en une zone, marquee avant tout changement de surface (surface) et avant les lectures des
; marques (su_recopier, aff_convertir). Garde les registres.
txm_vider:
	tst.b	txm_n
	beq.s	.f
	sf	txm_n
	movem.l	d0-d3,-(sp)
	movem.w	txm_y0,d0-d3		; y0, y1, x0, x1
	bsr	marquer_zone
	movem.l	(sp)+,d0-d3
.f:	rts

; etendues ecrites de l'ecran (ec_x0 / ec_x1 : a convertir, afficher.i) toutes vides. Garde
; les registres.
ec_effacer:
	movem.l	d0-d1/a0,-(sp)
	lea	ec_x0,a0
	move.l	#$7FFF7FFF,d1
	moveq	#200/2-1,d0
.e:	move.l	d1,(a0)+
	dbra	d0,.e
	move.l	#$80008000,d1
	moveq	#200/2-1,d0
.e2:	move.l	d1,(a0)+
	dbra	d0,.e2
	movem.l	(sp)+,d0-d1/a0
	rts

; etendues de la vue toutes vides (vz_x0 = $7FFF, vz_x1 = -$8000). Garde les registres.
; Seulement les lignes marquees depuis (vz_ymin a vz_ymax) ; vz_effacer_tout : toutes.
vz_effacer_tout:
	clr.w	vz_ymin
	move.w	#255,vz_ymax
vz_effacer:
	movem.l	d0-d2/a0,-(sp)
	move.w	vz_ymin,d0
	move.w	vz_ymax,d2
	sub.w	d0,d2			; lignes - 1
	bmi.s	.f
	lea	vz_x0,a0
	add.w	d0,a0
	add.w	d0,a0
	move.w	#$7FFF,d0
	move.w	#-$8000,d1
.e:	move.w	d0,(a0)
	move.w	d1,512(a0)
	addq.l	#2,a0
	dbra	d2,.e
.f:	move.w	#256,vz_ymin
	move.w	#-1,vz_ymax
	movem.l	(sp)+,d0-d2/a0
	rts

; Boite englobante du dessin (0x708) non decoupee -> ech_brute, ech_nboite = 1 (0 : hors de la
; decoupe, ou image absente). Surface faite.
su_boite_brute:
	movem.l	d2-d7/a2-a6,-(sp)
	clr.w	ech_nboite
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_adr
	beq	.f
	move.l	a0,-(sp)
	bsr	ech_params
	move.l	(sp)+,a0
	move.w	ech_angle,d0		; angle 0-179 (demi-tour = deux miroirs)
	move.w	ech_drap,d1
	cmp.w	#180,d0
	blo.s	.a
	sub.w	#180,d0
	eor.w	#$30,d1
.a:	tst.w	d0
	beq.s	.droit
	cmp.w	#90,d0
	beq.s	.droit
	move.w	#1,ech_seule
	cmp.w	#$100,ech_s
	bhs.s	.ag
	bsr	rot_reduite
	bra.s	.r
.ag:	bsr	rot_agrandie
.r:	clr.w	ech_seule
	bra	.f
.droit:	bsr	boite_droite
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Boite des angles 0 et 90 (0x7f8, 0x8be en reduction, produits 8 bits ; 0xdea, 0x11b5 en
; agrandissement) : a0 = image, d0 = angle (0 / 90), d1 = drapeaux (apres le demi-tour).
; Comme echelle.boite.
boite_droite:
	move.w	(a0),d2			; dr
	move.w	2(a0),d3		; ga
	move.w	4(a0),d4		; ha
	move.w	6(a0),d5		; ba
	move.w	d3,bd_W
	add.w	d2,bd_W
	addq.w	#1,bd_W
	move.w	d4,bd_H
	add.w	d5,bd_H
	addq.w	#1,bd_H
	tst.w	d0
	bne.s	.q90
	move.w	d3,d6			; ex = ga (dr si miroir $10)
	btst	#4,d1
	beq.s	.e1
	move.w	d2,d6
.e1:	move.w	d4,d7			; ey = ha (ba si $20)
	btst	#5,d1
	beq.s	.e2
	move.w	d5,d7
.e2:	move.w	bd_W,bd_lx
	move.w	bd_H,bd_ly
	clr.w	bd_q90
	bra.s	.ech
.q90:	move.w	d5,d6			; ex = ba (f 0, $20) / ha ($10, $30)
	btst	#4,d1
	beq.s	.e3
	move.w	d4,d6
.e3:	move.w	d3,d7			; ey = ga (0, $10) / dr ($20, $30)
	btst	#5,d1
	beq.s	.e4
	move.w	d2,d7
.e4:	move.w	bd_H,bd_lx
	move.w	bd_W,bd_ly
	move.w	#1,bd_q90
.ech:	lea	ech_clip,a1
	moveq	#0,d5
	move.w	ech_s,d5
	cmp.w	#$100,d5
	bhs	.agr
	; reduction : produits 8 bits
	move.w	ech_x,d0
	move.w	d6,d2
	bsr	.bord8			; d0 = x0, d3 = fx
	cmp.w	4(a1),d0
	bgt	.non
	move.w	d0,bd_x0
	move.w	d3,bd_fx
	move.w	ech_y,d0
	move.w	d7,d2
	bsr	.bord8
	cmp.w	6(a1),d0
	bgt	.non
	move.w	d0,bd_y0
	move.w	d3,bd_fy
	tst.w	bd_q90
	bne.s	.r90
	move.w	bd_lx,d2
	move.w	bd_fx,d3
	bsr	.long8
	add.w	bd_x0,d0
	cmp.w	(a1),d0
	blt	.non
	move.w	d0,bd_x1
	move.w	bd_ly,d2
	move.w	bd_fy,d3
	bsr	.long8
	add.w	bd_y0,d0
	cmp.w	2(a1),d0
	blt	.non
	move.w	d0,bd_y1
	bra	.oui
.r90:	move.w	bd_ly,d2		; (0x8be : y d'abord)
	move.w	bd_fy,d3
	bsr	.long8
	add.w	bd_y0,d0
	cmp.w	2(a1),d0
	blt	.non
	move.w	d0,bd_y1
	move.w	bd_lx,d2
	move.w	bd_fx,d3
	bsr	.long8
	add.w	bd_x0,d0
	cmp.w	(a1),d0
	blt	.non
	move.w	d0,bd_x1
	bra	.oui
	; agrandissement : produits 16 bits ; 90 degres : etendue x + 1, fraction non inversee
.agr:	tst.w	bd_q90
	beq.s	.g0
	addq.w	#1,d6
.g0:	move.w	ech_x,d0
	move.w	d6,d2
	bsr	.bord16
	cmp.w	4(a1),d0
	bgt	.non
	move.w	d0,bd_x0
	move.w	d3,bd_fx
	move.w	ech_y,d0
	move.w	d7,d2
	bsr	.bord16
	cmp.w	6(a1),d0
	bgt	.non
	move.w	d0,bd_y0
	move.w	d3,bd_fy
	move.w	bd_lx,d2
	move.w	bd_fx,d3
	bsr	.long16
	tst.w	d0
	bmi	.non
	add.w	bd_x0,d0
	cmp.w	(a1),d0
	blt	.non
	move.w	d0,bd_x1
	move.w	bd_ly,d2
	move.w	bd_fy,d3
	bsr	.long16
	tst.w	d0
	bmi	.non
	add.w	bd_y0,d0
	cmp.w	2(a1),d0
	blt	.non
	move.w	d0,bd_y1
.oui:	lea	ech_brute,a1
	move.w	bd_x0,(a1)+
	move.w	bd_y0,(a1)+
	move.w	bd_x1,(a1)+
	move.w	bd_y1,(a1)
	move.w	#1,ech_nboite
	rts
.non:	clr.w	ech_nboite
	rts
; d0 = p, d2 = e -> d0 = p - ((e & $ff) x s >> 8), d3 = (-produit) & $ff
.bord8:	moveq	#0,d3
	move.b	d2,d3
	mulu	d5,d3
	move.w	d3,d2
	lsr.w	#8,d2
	sub.w	d2,d0
	neg.w	d3
	and.w	#$ff,d3
	rts
; d2 = n, d3 = fraction -> d0 = ((n & $ff) x s >> 8 + retenue de l'octet bas + fraction) & $ff + 1
.long8:	moveq	#0,d0
	move.b	d2,d0
	mulu	d5,d0
	moveq	#0,d2
	move.b	d0,d2
	add.w	d3,d2
	lsr.w	#8,d2			; retenue
	lsr.w	#8,d0
	add.w	d2,d0
	and.w	#$ff,d0
	addq.w	#1,d0
	rts
; d0 = p, d2 = e -> d0 = p - (e x s >> 8 sur 16 bits), d3 = fraction (0 deg : -produit, 90 : produit)
.bord16:
	moveq	#0,d3
	move.w	d2,d3
	mulu.l	d5,d3			; (s < $10000)
	move.l	d3,d2
	lsr.l	#8,d2
	sub.w	d2,d0
	tst.w	bd_q90
	bne.s	.b9
	neg.l	d3
.b9:	and.l	#$ff,d3
	rts
; d2 = n, d3 = fraction -> d0 = ((n x s + fraction) >> 8 sur 16 bits) - 1
.long16:
	moveq	#0,d0
	move.w	d2,d0
	mulu.l	d5,d0
	add.l	d3,d0
	lsr.l	#8,d0
	subq.w	#1,d0
	rts

; Entree 1 (0x1532) : boite englobante du dessin, decoupee, remplie de p_coul.
su_effacer:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	su_boite_brute
	tst.w	ech_nboite
	beq.s	.f
	movem.w	ech_brute,d0-d3
	bsr	remplir_rect
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 2 (0x14ec) : boite non decoupee -> d0 = 1 (boite dans ech_brute : 4 mots), ou 0 (rien).
; (l'original la range dans un rectangle de sa pile)
su_boite:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	su_boite_brute
	moveq	#0,d0
	tst.w	ech_nboite
	beq.s	.f
	moveq	#1,d0
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 10 ([7A5A]) : la decoupe de p_desc recopiee dans p_desc2 a partir de l'origine de sa
; decoupe (+4, +6 : vue plein ecran en y = 24), decoupee a p_desc2 ; lignes marquees (pixel_adr).
tm_copie:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	s_base,a2
	move.l	s_table,a3
	movem.w	s_clip,d4-d7		; sx0, sy0, sx1, sy1
	move.w	p_desc2,p_desc
	bsr	surface
	movem.w	s_clip,d0-d3		; dx0, dy0, dx1, dy1
	move.w	d0,tc_x0
	move.w	d3,tc_dy1
	move.w	d1,d3			; y de destination (dy0, puis + 1)
	sub.w	d4,d6			; n - 1 = min(sx1 - sx0, dx1 - dx0)
	sub.w	d0,d2
	cmp.w	d2,d6
	ble.s	.n
	move.w	d2,d6
.n:
	sub.w	d5,d7			; lignes - 1
.l:	cmp.w	tc_dy1,d3
	bgt.s	.f
	move.w	tc_x0,d1
	move.w	d1,d0
	add.w	d6,d0
	move.w	d3,d2
	bsr	pixel_adr		; (a0 : destination)
	moveq	#0,d0
	move.w	(a3,d5.w*2),d0
	add.w	d4,d0
	lea	(a2,d0.l),a1
	move.w	d6,d0
.c:	move.b	(a1)+,(a0)+
	dbra	d0,.c
	addq.w	#1,d3
	addq.w	#1,d5
	dbra	d7,.l
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 3 (0x7454) : vue (p_desc) recopiee a l'ecran (p_desc2) par les segments de l'entree p_rect
; de la table des vues (+4 : origine x, +6 : origine y de la vue a l'ecran, puis (x, y, n), fin -1).
; Vue vers l'ecran, meme entree que la fois precedente : seuls les segments dont la ligne de la vue
; (vue_lignes) ou celle de l'ecran (ECR_ECRIT) a ete ecrite depuis sont recopies (les autres sont
; deja a l'ecran) ; marques effaces ensuite.
su_recopier:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	txm_vider		; (marque de texte en attente)
	bsr	surface
	move.l	s_base,a2
	move.l	s_table,a3
	move.w	p_desc2,p_desc
	bsr	surface
	move.l	s_base,a4
	move.l	s_table,a6
	moveq	#0,d0
	move.w	p_rect,d0
	lea	(a5,d0.l),a1
	sf	rc_tout
	cmp.l	aff_vue,a2
	bne.s	.t
	cmp.l	aff_ecran,a4
	bne.s	.t
	cmp.w	rc_rect,d0
	beq.s	.t0
.t:	st	rc_tout
.t0:	move.w	d0,rc_rect
	move.w	4(a1),d4		; ox
	move.w	6(a1),d5		; oy
	addq.l	#8,a1
	clr.w	rc_reste
.s:	move.w	rc_reste,d3		; (suite d'un segment de plusieurs lignes)
	bgt.s	.sl
	move.w	(a1)+,d1		; x
	cmp.w	#-1,d1
	beq	.f
	move.w	(a1)+,d2		; y
	move.w	(a1)+,d3		; n
	bra.s	.sd
.sl:	moveq	#0,d1			; ligne suivante, depuis x = 0
	move.w	rc_y,d2
	addq.w	#1,d2
.sd:	move.w	d1,d0			; segment de plusieurs lignes (Hornet : (0, 19, 11840) ; la vue
	add.w	d3,d0			;  et l'ecran ont 320 octets par ligne, l'original le recopie d'un
	sub.w	#320,d0			;  bloc) : traite ligne par ligne (marques de chaque ligne)
	bgt.s	.sm
	moveq	#0,d0
	bra.s	.sn
.sm:	sub.w	d0,d3
.sn:	move.w	d0,rc_reste
	move.w	d2,rc_y
	move.w	d2,d6
	sub.w	d5,d6
	tst.b	rc_tout
	bne.s	.o
	lea	aff_lignes+ECR_ECRIT,a0
	tst.b	(a0,d2.w)
	bne.s	.o			; (ligne de l'ecran ecrite par autre chose : tout le segment)
	lea	vz_x0,a0		; etendue ecrite de la ligne de la vue, en x de l'ecran
	move.w	(a0,d6.w*2),d7
	move.w	512(a0,d6.w*2),d0
	cmp.w	d7,d0
	blt	.s			; (rien d'ecrit : deja a l'ecran)
	add.w	d4,d7
	add.w	d4,d0
	cmp.w	d1,d7			; debut : max(x, x0)
	ble.s	.i1
	sub.w	d7,d3
	add.w	d1,d3
	move.w	d7,d1
.i1:	move.w	d1,d7			; fin : min(x + n - 1, x1)
	add.w	d3,d7
	subq.w	#1,d7
	cmp.w	d7,d0
	bge.s	.i2
	move.w	d0,d3
	sub.w	d1,d3
	addq.w	#1,d3
.i2:	tst.w	d3
	ble	.s
.o:	cmp.w	jg_by0,d2		; (cases des jauges sur la ligne : jg_salir)
	blt.s	.o1
	cmp.w	jg_by1,d2
	bgt.s	.o1
	movem.l	d0-d3,-(sp)
	move.w	d1,d0			; (x d1 a d1 + n - 1, ligne d2)
	add.w	d3,d0
	subq.w	#1,d0
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	jg_salir
	movem.l	(sp)+,d0-d3
.o1:
	ifd	SCORE_ECRAN
	cmp.w	#SC_Y1,d2		; (bande du score sur l'ecran)
	bgt.s	.o2
	movem.l	d0-d3,-(sp)
	move.w	d1,d0
	add.w	d3,d0
	subq.w	#1,d0
	move.w	d0,d3
	exg	d1,d2
	move.w	d1,d0
	bsr	sc_salir
	movem.l	(sp)+,d0-d3
.o2:
	endc
	moveq	#0,d0
	move.w	(a3,d6.w*2),d0
	move.w	d1,d7
	sub.w	d4,d7
	add.w	d7,d0
	lea	(a2,d0.l),a0		; source
	moveq	#0,d0
	move.w	(a6,d2.w*2),d0
	add.w	d1,d0
	lea	(a4,d0.l),a5		; destination (a5 rendu a la sortie)
	cmp.l	aff_ecran,a4
	bne.s	.e
	tst.l	aff_tc
	bne	.dir
	move.l	a3,-(sp)		; (ligne entiere a convertir)
	lea	ec_x0,a3
	clr.w	(a3,d2.w*2)
	move.w	#$7000,400(a3,d2.w*2)
	move.l	(sp)+,a3
.e:	move.w	d3,d0			; par mots longs, puis le reste
	lsr.w	#2,d0
	bra.s	.cl2
.cl:	move.l	(a0)+,(a5)+
.cl2:	dbra	d0,.cl
	and.w	#3,d3
	bra.s	.c2
.c:	move.b	(a0)+,(a5)+
.c2:	dbra	d3,.c
	bra	.s
; vers l'ecran avec un ecran true color (aff_tc) : chaque groupe de 4 pixels compare a l'ecran
; en index, ecrit (index et true color, palette aff_tc_pal) seulement s'il a change ; ligne non
; marquee pour la conversion (deja faite : un octet lu de moins par pixel inchange)
.dir:	movem.l	a3/a6,-(sp)
	move.l	a4,d7			; a3 = aff_tc - 2 x ecran en index : le pixel true color de
	add.l	d7,d7			;  l'octet d'adresse A est en a3 + 2 A (calcule seulement
	move.l	aff_tc,a3		;  quand un groupe a change)
	sub.l	d7,a3
	move.l	aff_tc_pal,a6
	move.w	d3,d0
	lsr.w	#2,d0
	subq.w	#1,d0
	bmi.s	.dr
.dl:	cmpm.l	(a0)+,(a5)+
	dbne	d0,.dl			; (groupes egaux : deux instructions par groupe)
	beq.s	.dr			; (tous egaux : Z du dernier cmpm)
	move.l	-4(a0),d6
	move.l	d6,-4(a5)
	move.l	a5,d1
	add.l	d1,d1			; pixels true color du groupe : -8(a3,d1.l)
	moveq	#0,d7
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-8(a3,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-6(a3,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-4(a3,d1.l)
	rol.l	#8,d6
	move.b	d6,d7
	move.w	(a6,d7.w*2),-2(a3,d1.l)
	dbra	d0,.dl
.dr:	and.w	#3,d3
	moveq	#0,d7
	bra.s	.db2
.db:	move.b	(a0)+,d6
	cmp.b	(a5)+,d6
	beq.s	.db2
	move.b	d6,-1(a5)
	move.b	d6,d7
	move.l	a5,d1
	add.l	d1,d1
	move.w	(a6,d7.w*2),-2(a3,d1.l)
.db2:	dbra	d3,.db
	movem.l	(sp)+,a3/a6
	bra	.s
.f:	bsr	vz_effacer		; marques effacees
	lea	aff_lignes+ECR_ECRIT,a0
	moveq	#200/4-1,d0
.z2:	clr.l	(a0)+
	dbra	d0,.z2
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; a0 = destination, d0.w + 1 octets (rien si d0 < 0) de la couleur d1.b, par mots longs (bus de
; la ST-RAM : 4 octets par acces au lieu d'un). a0 avance ; d0-d1 detruits.
remplir_octets:
	addq.w	#1,d0
	ble.s	.f
	move.l	d2,-(sp)
	and.l	#$ff,d1			; couleur dans les 4 octets
	move.w	d1,d2
	lsl.w	#8,d2
	or.w	d2,d1
	move.w	d1,d2
	swap	d1
	move.w	d2,d1
	move.l	a0,d2			; (adresse paire d'abord)
	btst	#0,d2
	beq.s	.p
	move.b	d1,(a0)+
	subq.w	#1,d0
.p:	move.w	d0,d2
	lsr.w	#2,d2
	bra.s	.l2
.l:	move.l	d1,(a0)+
.l2:	dbra	d2,.l
	and.w	#3,d0
	bra.s	.b2
.b:	move.b	d1,(a0)+
.b2:	dbra	d0,.b
	move.l	(sp)+,d2
.f:	rts

; d1.w + 1 octets (rien si d1 < 0) de a1 vers a0, par mots longs (le 68030 accepte les adresses
; impaires) puis le reste. a0, a1 avancent ; d1 detruit.
copier_octets:
	addq.w	#1,d1
	ble.s	.f
	move.w	d1,-(sp)
	lsr.w	#2,d1
	bra.s	.l2
.l:	move.l	(a1)+,(a0)+
.l2:	dbra	d1,.l
	move.w	(sp)+,d1
	and.w	#3,d1
	bra.s	.b2
.b:	move.b	(a1)+,(a0)+
.b2:	dbra	d1,.b
.f:	rts

; (d0, d1) - (d2, d3) limite a s_clip, rempli de p_coul (rien si vide). Modifie d0-d3/a0-a1.
remplir_rect:
	lea	s_clip,a1
	cmp.w	(a1),d0
	bge.s	.a
	move.w	(a1),d0
.a:	cmp.w	2(a1),d1
	bge.s	.b
	move.w	2(a1),d1
.b:	cmp.w	4(a1),d2
	ble.s	.c
	move.w	4(a1),d2
.c:	cmp.w	6(a1),d3
	ble.s	.d
	move.w	6(a1),d3
.d:	sub.w	d0,d2			; largeur - 1
	bmi.s	.f
	cmp.w	d1,d3
	blt.s	.f
	movem.l	d4-d5,-(sp)
	movem.l	d0-d3,-(sp)		; zone : lignes d1 a d3, colonnes d0 a d0 + d2
	exg	d0,d1			; (d0 = y0, d1 = x0)
	exg	d1,d3			; (d1 = y1, d3 = x0)
	add.w	d3,d2			; (d2 = x1)
	exg	d2,d3			; (d2 = x0, d3 = x1)
	bsr	marquer_zone
	movem.l	(sp)+,d0-d3
	move.b	p_coul+1,d5
	move.w	d1,d4
.l:	movem.w	d0/d2,-(sp)
	move.w	d0,d1
	move.w	d4,d2
	bsr	pixel_adr_brut
	movem.w	(sp)+,d0/d2
	move.w	d0,-(sp)
	move.w	d2,d0
	move.b	d5,d1
	bsr	remplir_octets
	move.w	(sp)+,d0
	addq.w	#1,d4
	cmp.w	d3,d4
	ble.s	.l
	movem.l	(sp)+,d4-d5
.f:	rts

; --- TM.DRV --------------------------------------------------------------------------------------
; Entree 6 (0xe86) : image p_img / p_idx sans echelle en (p_x, p_y) : segments de l'image (pixels
; opaques), decoupes ; segment de pointeur nul ou indice hors du bloc : rien.
tm_image:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_adr
	beq	.f
	movem.w	(a0),d4-d7		; zone de l'image marquee une fois (etendues : droite,
	move.w	p_y,d0			; gauche, haut, bas autour de (p_x, p_y))
	move.w	d0,d1
	sub.w	d6,d0
	add.w	d7,d1
	move.w	p_x,d2
	move.w	d2,d3
	sub.w	d5,d2
	add.w	d4,d3
	bsr	marquer_zone
	lea	8(a0),a2		; segments
	movem.w	s_clip,d4-d7		; x0, y0, x1, y1
	move.l	s_table,a3
	move.l	s_base,a4
	cmp.w	d4,d2			; image entiere dans la decoupe (etendues : les segments y
	blt.s	.dec			;  sont tous, verifie par make_images.py) : rien a decouper
	cmp.w	d6,d3
	bgt.s	.dec
	cmp.w	d5,d0
	blt.s	.dec
	cmp.w	d7,d1
	bgt.s	.dec
	move.w	p_y,d0
	add.w	d0,d0
	add.w	d0,a3			; (table des lignes decalee de p_y)
	move.w	p_x,d4
.n:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	moveq	#0,d1
	move.w	(a3,d2.w*2),d1
	add.w	d0,d1
	add.w	d4,d1			; (decalage 16 bits, comme plus bas)
	cmp.w	#1,d3			; (un seul point : la plupart des segments du decor)
	bne.s	.n2
	move.b	(a2),(a4,d1.l)
	addq.l	#2,a2
	bra.s	.n
.n2:	lea	(a4,d1.l),a0
	move.w	d3,d1
	lsr.w	#2,d1
	bra.s	.nl2
.nl:	move.l	(a2)+,(a0)+
.nl2:	dbra	d1,.nl
	moveq	#3,d1
	and.w	d3,d1
	bra.s	.nb2
.nb:	move.b	(a2)+,(a0)+
.nb2:	dbra	d1,.nb
	btst	#0,d3			; (pixels arrondis a pair)
	beq.s	.n
	addq.l	#1,a2
	bra.s	.n
.dec:	move.w	p_y,d0			; p_y hors de +-$3F00 : y + p_y pourrait deborder (16 bits)
	add.w	#$3F00,d0
	cmp.w	#$7E00,d0
	bhi	.s
	move.w	p_y,d0			; sinon : y de l'image compares a y0 - p_y, y1 - p_y, table
	sub.w	d0,d5			; des lignes decalee de p_y, p_x dans a6 (deux lectures de
	sub.w	d0,d7			; moins par segment)
	add.w	d0,d0
	add.w	d0,a3
	move.w	p_x,a6
.r:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	move.l	a2,a1			; pixels
	move.w	d3,d1
	addq.w	#1,d1
	and.w	#-2,d1
	add.w	d1,a2
	cmp.w	d5,d2
	blt	.r
	cmp.w	d7,d2
	bgt	.f			; (segments par lignes croissantes, make_images.py : la suite
				;  est aussi sous la decoupe)
	add.w	a6,d0			; X0
	cmp.w	#1,d3			; (un seul point)
	bne.s	.r1
	cmp.w	d4,d0
	blt	.r
	cmp.w	d6,d0
	bgt	.r
	moveq	#0,d1
	move.w	(a3,d2.w*2),d1
	add.w	d0,d1
	move.b	(a1),(a4,d1.l)
	bra	.r
.r1:
	move.w	d0,d1
	add.w	d3,d1
	subq.w	#1,d1			; X1
	cmp.w	d4,d0
	bge.s	.rg
	sub.w	d0,a1			; (X0 < x0 : pixels sautes)
	add.w	d4,a1
	move.w	d4,d0
.rg:	cmp.w	d6,d1
	ble.s	.rd
	move.w	d6,d1
.rd:	sub.w	d0,d1
	bmi	.r
	moveq	#0,d3
	move.w	(a3,d2.w*2),d3
	add.w	d0,d3
	lea	(a4,d3.l),a0
	addq.w	#1,d1
	move.w	d1,d3
	lsr.w	#2,d3
	bra.s	.rl2
.rl:	move.l	(a1)+,(a0)+
.rl2:	dbra	d3,.rl
	and.w	#3,d1
	bra.s	.rb2
.rb:	move.b	(a1)+,(a0)+
.rb2:	dbra	d1,.rb
	bra	.r
.s:	move.w	(a2)+,d3		; n
	beq	.f
	move.w	(a2)+,d0		; x
	move.w	(a2)+,d2		; y
	move.l	a2,a1			; pixels
	move.w	d3,d1
	addq.w	#1,d1
	and.w	#-2,d1
	add.w	d1,a2
	add.w	p_y,d2
	cmp.w	d5,d2
	blt	.s
	cmp.w	d7,d2
	bgt	.s
	add.w	p_x,d0			; X0
	move.w	d0,d1
	add.w	d3,d1
	subq.w	#1,d1			; X1
	cmp.w	d4,d0
	bge.s	.g
	sub.w	d0,a1			; (X0 < x0 : pixels sautes)
	add.w	d4,a1
	move.w	d4,d0
.g:	cmp.w	d6,d1
	ble.s	.dr
	move.w	d6,d1
.dr:	sub.w	d0,d1
	bmi	.s
	moveq	#0,d3
	move.w	(a3,d2.w*2),d3
	add.w	d0,d3
	lea	(a4,d3.l),a0
	addq.w	#1,d1			; (copie sur place : segments courts, pas d'appel)
	move.w	d1,d3
	lsr.w	#2,d3
	bra.s	.cl2
.cl:	move.l	(a1)+,(a0)+
.cl2:	dbra	d3,.cl
	and.w	#3,d1
	bra.s	.cb2
.cb:	move.b	(a1)+,(a0)+
.cb2:	dbra	d1,.cb
	bra	.s
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; etendues de l'image p_img / p_idx -> d2 = dr, d3 = ga, d4 = ha, d5 = ba ; Z = 1 : image absente
etendues:
	move.l	p_img,d0
	move.w	p_idx,d1
	bsr	image_adr
	beq.s	.f
	movem.w	(a0),d2-d5
	moveq	#1,d0
.f:	rts

; Entree 9 (0x17cc) : rectangle des etendues de l'image en (p_x, p_y), decoupe, rempli de p_coul.
tm_effacer_image:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	etendues
	beq.s	.f
	move.w	p_x,d0
	sub.w	d3,d0			; x - ga
	move.w	p_y,d1
	sub.w	d4,d1			; y - ha
	move.w	p_x,d6
	add.w	d2,d6			; x + dr
	move.w	p_y,d3
	add.w	d5,d3			; y + ba
	move.w	d6,d2
	bsr	remplir_rect
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 11 (0x192f) : toute la decoupe remplie de p_coul.
tm_remplir:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	s_clip,d0-d3
	bsr	remplir_rect
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 12 (0x3762) : point (p_x, p_y) de couleur p_coul s'il est dans la decoupe.
tm_point:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	p_x,d1-d2		; (p_x, p_y consecutifs)
	lea	s_clip,a1
	cmp.w	2(a1),d2
	blt.s	.f
	cmp.w	6(a1),d2
	bgt.s	.f
	cmp.w	(a1),d1
	blt.s	.f
	cmp.w	4(a1),d1
	bgt.s	.f
	move.w	d2,d0			; (zone d'un pixel)
	move.w	d1,d3
	exg	d1,d2
	move.w	d0,d1
	bsr	marquer_zone
	exg	d1,d2			; (d1 = x, d2 = y)
	bsr	pixel_adr_brut
	move.b	p_coul+1,(a0)
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 13 (0x37b4) : -> d0 = $FF00 + couleur du point (p_x, p_y), $FFFF hors de la decoupe.
tm_lire_point:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	p_x,d1-d2
	move.l	#$ffff,d3
	lea	s_clip,a1
	cmp.w	2(a1),d2
	blt.s	.f
	cmp.w	6(a1),d2
	bgt.s	.f
	cmp.w	(a1),d1
	blt.s	.f
	cmp.w	4(a1),d1
	bgt.s	.f
	bsr	pixel_adr_brut		; (lecture : rien a marquer)
	move.b	(a0),d3
.f:	move.l	d3,d0
	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 17 (0x37f2) : rectangle plein (p_x, p_y) - (p_x2, p_y2) : x decoupe (rien si xa > x1 ou
; xb < x0) ; lignes ya a yb (une seule si yb < ya), sautees au-dessus de y0, arret sous y1.
tm_rectangle:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	movem.w	s_clip,d4-d7
	move.w	p_x,d0
	move.w	p_x2,d2
	cmp.w	d6,d0
	bgt.s	.f
	cmp.w	d4,d2
	blt.s	.f
	cmp.w	d4,d0
	bge.s	.a
	move.w	d4,d0
.a:	cmp.w	d6,d2
	ble.s	.b
	move.w	d6,d2
.b:	sub.w	d0,d2			; largeur - 1
	move.w	p_y,d3			; y
	move.w	p_y2,d6
	sub.w	d3,d6			; k = yb - ya
	move.b	p_coul+1,d1
.l:	cmp.w	d7,d3
	bgt.s	.f
	cmp.w	d5,d3
	blt.s	.n
	movem.w	d0-d2,-(sp)
	move.w	d0,d1
	add.w	d2,d0			; x de fin
	move.w	d3,d2
	bsr	pixel_adr
	movem.w	(sp)+,d0-d2
	movem.w	d0-d1,-(sp)
	move.w	d2,d0
	bsr	remplir_octets
	movem.w	(sp)+,d0-d1
.n:	addq.w	#1,d3
	subq.w	#1,d6
	bpl.s	.l
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; ligne horizontale d0..d2 (bornes comprises, dans la decoupe) en y d3, couleur d5.b
ligne_h:
	movem.w	d0-d2,-(sp)
	move.w	d0,d1
	move.w	d2,d0
	move.w	d3,d2
	bsr	pixel_adr
	movem.w	(sp)+,d0-d2
	sub.w	d0,d2
	bmi.s	.f
	movem.w	d0-d1,-(sp)
	move.w	d2,d0
	move.b	d5,d1
	bsr	remplir_octets
	movem.w	(sp)+,d0-d1
.f:	rts

; point (d1, d2) dans la decoupe, couleur d5.b
point_c:
	move.w	d1,d0
	bsr	pixel_adr
	move.b	d5,(a0)
	rts

; Entree 18 (0x3896) : contour (p_x, p_y) - (p_x2, p_y2), y compares doubles (16 bits).
tm_cadre:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.b	p_coul+1,d5
	lea	s_clip,a1
	move.w	p_x,d0
	cmp.w	4(a1),d0
	bgt	.f
	move.w	p_x2,d2
	cmp.w	(a1),d2
	blt	.f
	cmp.w	(a1),d0			; xs, xe
	bge.s	.a
	move.w	(a1),d0
.a:	cmp.w	4(a1),d2
	ble.s	.b
	move.w	4(a1),d2
.b:	move.w	d0,cd_xs
	move.w	d2,cd_xe
	move.w	p_y,d6
	add.w	d6,d6
	move.w	6(a1),d7
	add.w	d7,d7
	cmp.w	d7,d6
	bgt	.f			; 2 ya > 2 y1
	move.w	p_y2,d6
	add.w	d6,d6
	move.w	2(a1),d7
	add.w	d7,d7
	cmp.w	d7,d6
	blt	.f			; 2 yb < 2 y0
	move.w	p_y,d6			; haut
	move.w	d6,d4
	add.w	d4,d4
	move.w	2(a1),d7
	add.w	d7,d7
	cmp.w	d7,d4
	blt.s	.h
	move.w	cd_xs,d0
	move.w	cd_xe,d2
	move.w	d6,d3
	bsr	ligne_h
	lea	s_clip,a1
	addq.w	#1,d6
	bra.s	.h2
.h:	move.w	2(a1),d6
.h2:	move.w	p_y2,d7			; bas
	move.w	d7,d4
	add.w	d4,d4
	move.w	6(a1),d3
	add.w	d3,d3
	cmp.w	d3,d4
	bgt.s	.bs
	move.w	cd_xs,d0
	move.w	cd_xe,d2
	move.w	d7,d3
	bsr	ligne_h
	lea	s_clip,a1
	subq.w	#1,d7
	bra.s	.bs2
.bs:	move.w	6(a1),d7
.bs2:	move.w	p_x,d1			; cote gauche
	cmp.w	(a1),d1
	blt.s	.dr
	cmp.w	d7,d6
	bgt.s	.f
	move.w	d6,d4
.cg:	move.w	d4,d2
	bsr	point_c
	addq.w	#1,d4
	cmp.w	d7,d4
	ble.s	.cg
	lea	s_clip,a1
.dr:	move.w	p_x2,d1			; cote droit
	cmp.w	4(a1),d1
	bgt.s	.f
	move.w	d6,d4
	cmp.w	d7,d4
	bgt.s	.f
.cd:	move.w	d4,d2
	bsr	point_c
	addq.w	#1,d4
	cmp.w	d7,d4
	ble.s	.cd
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

; Entree 19 (0x401d) : contour d'une ellipse de centre (p_x, p_y), rayons p_x2, p_y2, couleur p_coul
; (point milieu, deux regions, calculs sur 32 bits : comme pilotes.py) ; a chaque pas, les 4 points
; symetriques, chacun s'il est dans la decoupe ; rayon nul : segment (x - rx, y - ry) - (x + rx, y + ry)
tm_ellipse:
	tst.w	p_x2
	beq.s	.seg
	tst.w	p_y2
	bne.s	.e
.seg:	move.w	p_x,d0			; (entree 14)
	move.w	p_x2,d1
	sub.w	d1,p_x
	add.w	d0,d1
	move.w	d1,p_x2
	move.w	p_y,d0
	move.w	p_y2,d1
	sub.w	d1,p_y
	add.w	d0,d1
	move.w	d1,p_y2
	bra	tm_ligne
.e:	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.b	p_coul+1,d5
	move.w	p_x2,d0
	muls	d0,d0
	move.l	d0,el_a2
	move.w	p_y2,d0
	muls	d0,d0
	move.l	d0,el_b2
	move.l	el_a2,d0
	add.l	d0,d0
	move.l	d0,el_a2x2
	move.l	el_b2,d0
	add.l	d0,d0
	move.l	d0,el_b2x2
	clr.w	el_dx
	move.w	p_y2,el_dy
	move.w	p_y2,el_bx
	clr.l	el_px
	move.w	p_y2,d1
	ext.l	d1
	move.l	el_a2x2,d0
	muls.l	d1,d0
	move.l	d0,el_py
	move.l	el_a2,d0		; p = a2 / 4 + b2 - a2 ry
	asr.l	#2,d0
	add.l	el_b2,d0
	move.l	el_a2,d2
	muls.l	d1,d2
	sub.l	d2,d0
	move.l	d0,el_p
.r1:	move.l	el_px,d0		; region 1 : tant que px < py
	sub.l	el_py,d0
	bpl.s	.r2
	bsr	.quatre
	tst.l	el_p
	bmi.s	.s1
	subq.w	#1,el_dy
	subq.w	#1,el_bx
	move.l	el_a2x2,d0
	sub.l	d0,el_py
	move.l	el_py,d0
	sub.l	d0,el_p
.s1:	addq.w	#1,el_dx
	move.l	el_b2x2,d0
	add.l	d0,el_px
	move.l	el_px,d0
	add.l	el_b2,d0
	add.l	d0,el_p
	bra.s	.r1
.r2:	move.l	el_a2,d0		; region 2
	sub.l	el_b2,d0
	move.l	d0,d1
	asr.l	#1,d1
	add.l	d1,d0
	sub.l	el_px,d0
	sub.l	el_py,d0
	asr.l	#1,d0
	add.l	d0,el_p
.l2:	bsr.s	.quatre
	tst.l	el_p
	bpl.s	.s2
	addq.w	#1,el_dx
	move.l	el_b2x2,d0
	add.l	d0,el_px
	move.l	el_px,d0
	add.l	d0,el_p
.s2:	subq.w	#1,el_dy
	move.l	el_a2x2,d0
	sub.l	d0,el_py
	move.l	el_py,d0
	sub.l	el_a2,d0
	sub.l	d0,el_p
	subq.w	#1,el_bx
	bpl.s	.l2
	movem.l	(sp)+,d2-d7/a2-a6
	rts
.quatre:				; 4 points (x +- dx, y +- dy) dans la decoupe
	lea	s_clip,a1
	move.w	p_x,d6
	add.w	el_dx,d6
	bsr.s	.col
	move.w	p_x,d6
	sub.w	el_dx,d6
.col:	cmp.w	(a1),d6
	blt.s	.cf
	cmp.w	4(a1),d6
	bgt.s	.cf
	move.w	p_y,d7
	add.w	el_dy,d7
	bsr.s	.pt
	move.w	p_y,d7
	sub.w	el_dy,d7
.pt:	cmp.w	2(a1),d7
	blt.s	.cf
	cmp.w	6(a1),d7
	bgt.s	.cf
	move.w	d6,d1
	move.w	d7,d2
	move.w	d6,d0
	bsr	pixel_adr
	move.b	d5,(a0)
	lea	s_clip,a1
.cf:	rts

; Entree 14 (0x3a12) : segment (p_x, p_y) - (p_x2, p_y2) ; horizontal et vertical decoupes ;
; oblique dans la decoupe : pas de l'original (0x3c32) ; oblique a decouper : non modelise.
tm_ligne:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	move.b	p_coul+1,d5
	lea	s_clip,a1
	movem.w	p_x,d0-d1		; xa, ya
	movem.w	p_x2,d2-d3		; xb, yb
	cmp.w	d3,d1			; ya >= yb : echange
	blt.s	.o
	exg	d0,d2
	exg	d1,d3
.o:	move.w	d1,d4
	add.w	d4,d4
	move.w	6(a1),d6
	add.w	d6,d6
	cmp.w	d6,d4
	bgt	.f
	move.w	d3,d4
	add.w	d4,d4
	move.w	2(a1),d6
	add.w	d6,d6
	cmp.w	d6,d4
	blt	.f
	move.w	d0,d6			; mi, ma
	move.w	d2,d7
	cmp.w	d7,d6
	ble.s	.m
	exg	d6,d7
.m:	cmp.w	4(a1),d6
	bgt	.f
	cmp.w	(a1),d7
	blt	.f
	cmp.w	d3,d1
	bne.s	.v
	cmp.w	(a1),d6			; horizontale
	bge.s	.h1
	move.w	(a1),d6
.h1:	cmp.w	4(a1),d7
	ble.s	.h2
	move.w	4(a1),d7
.h2:	move.w	d6,d0
	move.w	d7,d2
	move.w	d1,d3
	bsr	ligne_h
	bra	.f
.v:	cmp.w	d2,d0
	bne.s	.ob
	cmp.w	(a1),d0			; verticale
	blt	.f
	cmp.w	4(a1),d0
	bgt	.f
	move.w	d1,d4
	cmp.w	2(a1),d4
	bge.s	.v1
	move.w	2(a1),d4
.v1:	move.w	d3,d7
	cmp.w	6(a1),d7
	ble.s	.v2
	move.w	6(a1),d7
.v2:	move.w	d0,d1
.vl:	cmp.w	d7,d4
	bgt	.f
	move.w	d4,d2
	bsr	point_c
	addq.w	#1,d4
	bra.s	.vl
.ob:	cmp.w	(a1),d0			; oblique : entierement dans la decoupe ?
	blt	.nm
	cmp.w	4(a1),d0
	bgt	.nm
	cmp.w	(a1),d2
	blt	.nm
	cmp.w	4(a1),d2
	bgt	.nm
	cmp.w	6(a1),d3
	bgt	.nm
	cmp.w	2(a1),d1
	blt	.nm
	move.w	d0,d6
	sub.w	d2,d6			; e6a = xa - xb
	moveq	#1,d7			; pas en x
	tst.w	d6
	ble.s	.ps
	moveq	#-1,d7
	bra.s	.ab
.ps:	neg.w	d6
.ab:	move.w	d3,d4
	sub.w	d1,d4			; dy
	move.w	d0,cd_xs		; x
	move.w	d1,cd_xe		; y
	cmp.w	d4,d6
	bhs.s	.xm
	move.w	d4,d3			; dy > dx : n = dy, acc = dy >> 1
	move.w	d4,d0
	lsr.w	#1,d0
.yl:	movem.w	d0/d3,-(sp)
	movem.w	cd_xs,d1-d2
	bsr	point_c
	movem.w	(sp)+,d0/d3
	subq.w	#1,d3
	bmi.s	.f
	addq.w	#1,cd_xe
	add.w	d6,d0
	cmp.w	d4,d0
	blt.s	.yl
	sub.w	d4,d0
	add.w	d7,cd_xs
	bra.s	.yl
.xm:	move.w	d6,d3			; n = dx, acc = dx >> 1
	move.w	d6,d0
	lsr.w	#1,d0
.xl:	movem.w	d0/d3,-(sp)
	movem.w	cd_xs,d1-d2
	bsr	point_c
	movem.w	(sp)+,d0/d3
	subq.w	#1,d3
	bmi.s	.f
	add.w	d7,cd_xs
	add.w	d4,d0
	cmp.w	d6,d0
	blt.s	.xl
	sub.w	d6,d0
	addq.w	#1,cd_xe
	bra.s	.xl
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts
.nm:	movem.l	(sp)+,d2-d7/a2-a6
	NONMOD	62

; Entree 7 (0x14a0) / 8 (0x1636, p_rest <> 0) : rectangle de l'image p_img / p_idx en (p_x, p_y),
; decoupe, copie de l'ecran dans le tampon lointain p_buf (lignes de la largeur de l'image), ou
; l'inverse.
tm_sauver:
	movem.l	d2-d7/a2-a6,-(sp)
	bsr	surface
	bsr	etendues
	beq	.f
	lea	s_clip,a1
	move.w	d3,d6
	add.w	d2,d6
	addq.w	#1,d6			; W
	move.w	d4,d7
	add.w	d5,d7
	addq.w	#1,d7			; H
	movem.w	d6-d7,sv_W
	move.w	d6,d0			; w = W
	move.w	d7,d1			; h = H
	move.w	p_x,d6
	sub.w	d3,d6			; x0 = x - ga
	cmp.w	4(a1),d6
	bgt	.f
	move.w	d6,sv_x0
	move.w	d6,sv_xs
	move.w	(a1),d7
	sub.w	d6,d7
	blt.s	.a
	sub.w	d7,d0
	move.w	(a1),sv_xs
.a:	move.w	p_y,d6
	sub.w	d4,d6			; y0 = y - ha
	cmp.w	6(a1),d6
	bgt	.f
	move.w	d6,sv_y0
	move.w	d6,sv_ys
	move.w	2(a1),d7
	sub.w	d6,d7
	blt.s	.b
	sub.w	d7,d1
	move.w	2(a1),sv_ys
.b:	move.w	p_x,d6
	add.w	d2,d6			; x + dr
	cmp.w	(a1),d6
	blt	.f
	sub.w	4(a1),d6
	ble.s	.c
	sub.w	d6,d0
.c:	move.w	p_y,d6
	add.w	d5,d6			; y + ba
	cmp.w	2(a1),d6
	blt	.f
	sub.w	6(a1),d6
	ble.s	.d
	sub.w	d6,d1
.d:	movem.w	d0-d1,sv_w
	move.l	p_buf,d0
	bsr	loin_adr
	move.w	sv_ys,d0
	sub.w	sv_y0,d0
	mulu	sv_W,d0
	move.w	sv_xs,d1
	sub.w	sv_x0,d1
	add.w	d1,d0			; (decalage 16 bits)
	and.l	#$ffff,d0
	add.l	d0,a0
	move.l	a0,a2			; tampon
	move.w	sv_h,d7
	subq.w	#1,d7
	move.w	sv_ys,d4
.l:	move.w	sv_xs,d1
	move.w	d4,d2
	tst.w	p_rest
	bne.s	.m
	bsr	pixel_adr_brut		; ecran (lu : rien a marquer)
	bra.s	.m2
.m:	move.w	d1,d0
	add.w	sv_w,d0
	subq.w	#1,d0
	bsr	pixel_adr		; ecran (ecrit)
.m2:	move.l	a2,a1
	move.w	sv_w,d3
	subq.w	#1,d3
	bmi.s	.n
	move.w	d3,d1
	tst.w	p_rest
	bne.s	.r
	exg	a0,a1			; (ecran -> tampon)
	bsr	copier_octets
	bra.s	.n
.r:	bsr	copier_octets		; (tampon -> ecran)
.n:	add.w	sv_W,a2
	addq.w	#1,d4
	dbra	d7,.l
.f:	movem.l	(sp)+,d2-d7/a2-a6
	rts

	section	bss
p_desc:		ds.w	1
p_desc2:	ds.w	1
tc_x0:		ds.w	1		; (tm_copie)
tc_dy1:		ds.w	1
p_x:		ds.w	1		; (p_x, p_y consecutifs)
p_y:		ds.w	1
p_x2:		ds.w	1
p_y2:		ds.w	1
p_img:		ds.l	1
p_buf:		ds.l	1
p_idx:		ds.w	1
p_angle:	ds.w	1
p_ech:		ds.w	1
p_drap:		ds.w	1
p_coul:		ds.w	1
p_rect:		ds.w	1
p_rest:		ds.w	1
p_dclip:	ds.w	1
p_clip:		ds.w	4
s_base:		ds.l	1
el_a2:		ds.l	1		; tm_ellipse : rx^2, ry^2, leurs doubles, px, py, p ; dx, dy, compte
el_b2:		ds.l	1
el_a2x2:	ds.l	1
el_b2x2:	ds.l	1
el_px:		ds.l	1
el_py:		ds.l	1
el_p:		ds.l	1
el_dx:		ds.w	1
el_dy:		ds.w	1
el_bx:		ds.w	1
s_dy:		ds.w	1		; ecran : ligne de l'ecran de la ligne 0 de la surface (marques)
s_genre:	ds.b	1		; S_ECRAN, S_VUE ou 0 (surface)
vz_ymin:	ds.w	1		; lignes de la vue marquees (vz_effacer)
vz_ymax:	ds.w	1
txm_n:		ds.b	1		; marque de texte en attente (txm_vider) : 0 = aucune
txm_y0:		ds.w	1		; (y0, y1, x0, x1 consecutifs)
txm_y1:		ds.w	1
txm_x0:		ds.w	1
txm_x1:		ds.w	1
s_table:	ds.l	1
s_clip:		ds.w	4
bd_W:		ds.w	1
bd_H:		ds.w	1
bd_lx:		ds.w	1
bd_ly:		ds.w	1
bd_q90:		ds.w	1
bd_x0:		ds.w	1
bd_y0:		ds.w	1
bd_x1:		ds.w	1
bd_y1:		ds.w	1
bd_fx:		ds.w	1
bd_fy:		ds.w	1
cd_xs:		ds.w	1
cd_xe:		ds.w	1
sv_W:		ds.w	1		; (sv_W, sv_H consecutifs)
sv_H:		ds.w	1
sv_w:		ds.w	1		; (sv_w, sv_h consecutifs)
sv_h:		ds.w	1
sv_x0:		ds.w	1
sv_y0:		ds.w	1
sv_xs:		ds.w	1
sv_ys:		ds.w	1
rc_rect:	ds.w	1		; entree de la derniere recopie (su_recopier)
sf_desc:	ds.w	1		; surface : dernier descripteur (0 : aucun) et ses 12 octets
sf_copie:	ds.l	3
rc_tout:	ds.b	1
	even
rc_reste:	ds.w	1		; su_recopier : reste d'un segment de plusieurs lignes, sa ligne
rc_y:		ds.w	1
	even
aff_tc:		ds.l	1		; ecran true color (0 : aucun ; recopie de la vue directe)
aff_tc_pal:	ds.l	1		; sa palette (256 mots RGB565, afficher.i)
aff_ecran:	ds.l	1		; tampons en index
aff_vue:	ds.l	1
aff_tas:	ds.l	1		; tas lointain (segments $8000-$8FFF)
aff_images:	ds.l	1		; images.bin
poig_table:	ds.l	64*64		; (poignees_init)
aff_derp:	ds.l	1		; derniere poignee resolue
aff_dera:	ds.l	1
; (tableaux apres les variables : celles-ci tiennent dans quelques lignes du cache de donnees)
aff_lignes:	ds.b	200		; (inutilise ; ECR_ECRIT : en +200)
		ds.b	200		; (ECR_ECRIT) lignes de l'ecran ecrites autrement que par la recopie
ec_x0:		ds.w	200		; etendue ecrite de chaque ligne de l'ecran depuis la derniere
ec_x1:		ds.w	200		;  conversion (x0 > x1 : rien ; ec_x1 = ec_x0 + 400)
vz_x0:		ds.w	256		; etendue ecrite de chaque ligne de la vue depuis la derniere
vz_x1:		ds.w	256		;  recopie (x0 > x1 : rien ; vz_x1 = vz_x0 + 512)
	section	text
