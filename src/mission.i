; mission.i - debut d'une etape du TrainSim ou d'une mission de la campagne en 68030, au bit pres
; comme le modele (mission.py, frontieres.py ; memes noms F_xxxxx) : preparation de la mission
; (0x305c7 : fichier des missions, objets remis a zero, decor de la serie, vaisseaux, points de
; navigation et choix du premier), lancement (0x3b4ee, 40 pas ; campagne : 0x3c0bb, 25 pas), debut
; de la boucle (0x30e9f, vue 0x2a1bd, decor), et les frontieres a la maniere du Falcon : pointeurs
; d'images = poignees non nulles ((fichier | 0x100) << 16 | bloc + 1), budget d'images de la machine de
; reference, geometrie de la vue dans le fichier du cockpit. A inclure apres vol.i, ia.i,
; combat.i, boucle.i.
; Donnees (tools-py/wc/make_mission.py, depuis la copie du joueur), a l'etiquette donnees_mission :
;   +0 : 4 mots longs, decalages des parties : missions, cockpits, tailles des blocs, decor ;
;   missions : mot (nombre), par mission : serie, numero, 6 blocs : destination, taille (mots),
;   octets (pairs) ; cockpits : nombre, par cockpit : classe, destination, taille, octets ;
;   tailles : nombre, (fichier, bloc : mots, taille : mot long) ; decor : 13 series x 4 x (image,
;   lacet, tangage, roulis). Les blocs sont dans l'ordre du 68000 (carte de l'etat, etat68.py).

NAV_N	equ	$bd19			; nombre de points de navigation : octet BD18 de l'original,
					; dans le mot BD18 (type de l'objet -1) : octet bas, en BD19

; --- frontieres ---------------------------------------------------------------------------------
; (poignee : macro de ia.i)

; d0.w = liste (pointeur du champ, fichier (-1 : d1), bloc ; fin 0) : images chargees (0x3e8f0).
f_3e8f0:
	movem.l	d4/a2,-(sp)
	move.w	d1,d4
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
	bra	.s
.l:	moveq	#0,d0
	move.w	(a2),d0
	tst.l	(a5,d0.l)
	bne	.n
	move.w	2(a2),d1
	cmp.w	#-1,d1
	bne	.f
	move.w	d4,d1
.f:	poignee	d1,4(a2),d2
	move.l	d2,(a5,d0.l)
.n:	addq.l	#6,a2
.s:	tst.w	(a2)
	bne	.l
	movem.l	(sp)+,d4/a2
	rts

; d0.w = liste, d1.l = budget -> d0.l = budget restant : comme 0x3e8f0, dans la limite du
; budget (taille des blocs : table des donnees) (0x3e96f).
f_3e96f:
	movem.l	d4/a2-a3,-(sp)
	move.l	d1,d4
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a2
	bra	.s
.l:	moveq	#0,d0
	move.w	(a2),d0
	tst.l	(a5,d0.l)
	bne	.n
	move.l	donnees_mission+8,d1	; (tailles)
	lea	donnees_mission,a3
	add.l	d1,a3
	move.w	(a3)+,d1
	bra	.ts
.t:	move.l	(a3)+,d2
	move.l	(a3)+,d3
	swap	d2
	cmp.w	2(a2),d2		; fichier
	bne	.ts
	swap	d2
	cmp.w	4(a2),d2		; bloc
	beq	.tt
.ts:	dbra	d1,.t
	NONMOD	120			; taille d'un bloc inconnue
.tt:	cmp.l	d4,d3
	bge	.n
	poignee	2(a2),4(a2),d1
	move.l	d1,(a5,d0.l)
	sub.l	d3,d4
.n:	addq.l	#6,a2
.s:	tst.w	(a2)
	bne	.l
	move.l	d4,d0
	movem.l	(sp)+,d4/a2-a3
	rts

; d0.w = a : images des planetes (fichier 0xC) ; campagne (serie a > 0) : jusqu'a 4 objets de
; decor de la serie (table de CAMP.000, bloc 0 : donnees, partie decor ; objets dans 2E08)
; (0x3eeda).
f_3eeda:
	movem.l	d4-d6,-(sp)
	tst.l	$9f46(a5)
	bne	.f
	poignee	#$c,#0,d1
	move.l	d1,$9f46(a5)
	tst.w	$3077(a5)
	bne	.f
	subq.w	#1,d0
	bmi	.f
	and.l	#$ffff,d0
	lsl.l	#5,d0			; (4 entrees de 8 octets par serie)
	move.l	donnees_mission+12,d4
	add.l	#donnees_mission,d4
	add.l	d0,d4			; entree
	moveq	#0,d5			; si
.e:	moveq	#-1,d6			; objet
	move.l	d4,a0
	cmp.w	#-1,(a0)
	beq	.k
	bsr	F_286b8
	move.w	d0,d6
	cmp.w	#-1,d6
	beq	.k
	move.l	d4,a0
	bsr	f_3ede9
.k:	move.w	d5,d0
	add.w	d0,d0
	move.w	d6,$2e08(a5,d0.w)
	addq.l	#8,d4
	addq.w	#1,d5
	cmp.w	#4,d5
	blt	.e
.f:	movem.l	(sp)+,d4-d6
	rts

; d0.w = k, a0 = entree (image de PLANETS.VGA, lacet, tangage, roulis) : objet de decor k (type 3),
; a 0x753000 devant dans la direction des trois angles (axes de l'objet 63) (0x3ede9).
f_3ede9:
	movem.l	d4/a2-a3,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	OWS	O_TYPE,d4,#3,d0
	moveq	#$3f,d0
	bsr	F_27ae2
	moveq	#$3f,d0
	move.w	2(a2),d1
	neg.w	d1
	moveq	#1,d2			; lacet (0x27d50)
	bsr	p_tourner_objet
	moveq	#$3f,d0
	move.w	4(a2),d1
	neg.w	d1
	moveq	#0,d2			; tangage (0x27d1f)
	bsr	p_tourner_objet
	moveq	#$3f,d0
	move.w	6(a2),d1
	moveq	#2,d2			; roulis (0x27d81)
	bsr	p_tourner_objet
	move.w	(a2),d0			; image
	addq.w	#1,d0
	poignee	#$c,d0,d1
	OLS	O_C754,d4,d1,d0
	lea	O_AVANT+12*$3f(a5),a2
	OV	O_POS,d4,a3,d0
	moveq	#3-1,d0
.p:	move.w	d0,-(sp)
	move.l	(a2)+,d0
	move.l	#$753000,d1
	bsr	m_fmul
	move.l	d0,(a3)+
	move.w	(sp)+,d0
	dbra	d0,.p
	OWS	O_BEB2,d4,#0,d0
	OWS	O_IMAGE,d4,#0,d0
	OWS	O_CLASSE,d4,#0,d0
	OWS	$b8f6,d4,#$ff,d0
	movem.l	(sp)+,d4/a2-a3
	rts

; Images des objets communs (0x3f587) : liste 2CDA, recopies entre classes, places (0x307f9).
f_3f587:
	move.w	#$2cda,d0
	moveq	#-1,d1
	bsr	f_3e8f0
	move.l	$5ea4(a5),d0
	move.l	d0,$5e35(a5)
	move.l	d0,$5dc6(a5)
	move.l	d0,$5c79(a5)
	move.l	d0,$5c0a(a5)
	move.l	$54ab(a5),$55f8(a5)
	move.l	$545c(a5),$55a9(a5)
	moveq	#$1d,d0
	moveq	#3,d1
	bsr	f_307f9
	move.l	$56d6(a5),d0
	move.l	d0,$5667(a5)
	move.l	d0,$57b4(a5)
	move.l	d0,$5745(a5)
	move.l	$5687(a5),d0
	move.l	d0,$5618(a5)
	move.l	d0,$5765(a5)
	move.l	d0,$56f6(a5)
	rts

; d0.w = c, d1.w = place : images de la classe c dans la place (C13A + 0xD place : classe, trois
; pointeurs) (0x307f9).
f_307f9:
	movem.l	d4-d6/a2-a3,-(sp)
	move.w	d0,d4
	cmp.w	#-1,d4
	beq	.f
	cmp.w	#$39,d4
	bgt.s	.hors
	cmp.w	#-1,d4
	bge.s	.dans
.hors:	NONMOD	143			; classe hors de la table
.dans:	mulu.w	#$d,d1
	lea	$c13a(a5,d1.l),a2
	tst.l	1(a2)
	bne	.f
	move.b	d4,(a2)
	move.w	d4,d5
	add.w	#$16,d5			; fichier
	move.b	d5,$955a(a5)
	cmp.w	#$16,d4
	bne	.a
	poignee	#3,#$d,d0		; asteroides : fichier 3 (classes 0x22 a 0x28)
	move.l	d0,$5b9b(a5)
	poignee	#3,#$10,d0
	move.l	d0,$5abd(a5)
	move.l	d0,$59df(a5)
	move.l	d0,$5901(a5)
	move.l	d0,1(a2)
	cmp.w	#2,$9d86(a5)
	bne.s	.a16
	poignee	#3,#$11,d0
	move.l	d0,$5b2c(a5)
	move.l	d0,$5a4e(a5)
	move.l	d0,$5970(a5)
.a16:	moveq	#10,d6
.a17:	OW	O_TYPE,d6,d0
	cmp.w	#9,d0
	bne.s	.a18
	OW	O_CLASSE,d6,d0
	bsr	fiche_classe
	OLS	$c754,d6,$67(a0),d0
.a18:	addq.w	#1,d6
	cmp.w	#$3d,d6
	blt.s	.a17
	bra	.f
.a:	cmp.w	#$17,d4
	beq	.f
	move.w	d4,d0
	bsr	fiche_classe
	move.l	a0,a3
	move.w	2(a3),d0
	cmp.w	#$b,d0
	beq	.cap
	cmp.w	#$c,d0
	beq	.cap
	tst.w	$7680(a5)
	beq	.b
	NONMOD	123			; images en memoire paginee
.b:	poignee	d5,#$25,d0
	move.l	d0,9(a2)
	move.l	d0,$6b(a3)
	moveq	#1,d6
.o:	OW	O_CLASSE,d6,d0
	cmp.w	d4,d0
	bne	.on
	OLS	$c754,d6,#0,d0
	OWS	$bfe0,d6,#-1,d0
.on:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.o
	bra	.f
.cap:	poignee	d5,#0,d0		; capitaux : +0x67, +0x18, +0x6B
	move.l	d0,1(a2)
	move.l	d0,$67(a3)
	poignee	d5,#2,d0
	move.l	d0,5(a2)
	swap	d0			; (+0x18, +0x1A : deux mots)
	move.l	d0,$18(a3)
	poignee	d5,#1,d0
	move.l	d0,9(a2)
	move.l	d0,$6b(a3)
	moveq	#0,d6
.c:	OW	O_TYPE,d6,d0
	cmp.w	#$b,d0
	blt	.cn
	OW	O_CLASSE,d6,d0
	cmp.w	d4,d0
	bne	.cn
	OLS	$c754,d6,1(a2),d0
.cn:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.c
.f:	movem.l	(sp)+,d4-d6/a2-a3
	rts

f_70c4:					; d0.w = adresse : memoire rendue, pointeur nul
	and.l	#$ffff,d0
	clr.l	(a5,d0.l)
	rts

; d0.w = place : images de la classe de la place (C13A + 0xD place) rendues (0x30afb) : classe de
; type 0xD (0x307ab : images des vaisseaux de la classe ; r + 9) ; puis, si chargees (r + 1), les
; trois pointeurs, ceux de la fiche de la classe (+0x67, +0x18, +0x6B) et ceux des vaisseaux de type
; >= 0xB de la classe ; 0x16 : non modelisee, 0x17 : rien de plus.
f_30afb:
	movem.l	d4-d6/a2-a3,-(sp)
	mulu.w	#$d,d0
	lea	$c13a(a5,d0.l),a2
	move.b	(a2),d4
	ext.w	d4			; classe
	cmp.w	#$39,d4
	bhi	.hors			; (non signe : negatif aussi)
	move.w	d4,d0
	bsr	fiche_classe
	move.l	a0,a3
	cmp.w	#$d,2(a3)
	bne.s	.c
	moveq	#1,d6			; (0x307ab)
.v:	OW	O_CLASSE,d6,d0
	cmp.w	d4,d0
	bne.s	.vn
	OLS	$c754,d6,#0,d0
	OWS	$bfe0,d6,#-1,d0
.vn:	addq.w	#1,d6
	cmp.w	#10,d6
	blt.s	.v
	tst.w	$7680(a5)
	beq.s	.v2
	NONMOD	140			; images en memoire paginee
.v2:	clr.l	9(a2)
	clr.l	$6b(a3)
.c:	tst.l	1(a2)
	beq	.f
	clr.l	1(a2)
	cmp.w	#$16,d4
	bne.s	.c2
	lea	.ast(pc),a0		; asteroides : images des classes 0x22 a 0x28 rendues
	moveq	#7-1,d0
.c16:	move.w	(a0)+,d1
	clr.l	(a5,d1.l)
	dbra	d0,.c16
	moveq	#10,d6
.c17:	OW	O_CLASSE,d6,d0
	cmp.w	#$28,d0
	bne.s	.c18
	move.w	d6,d0
	bsr	F_286e6
	bra.s	.c19
.c18:	OW	O_TYPE,d6,d0
	cmp.w	#9,d0
	bne.s	.c19
	OLS	$c754,d6,#0,d0
.c19:	addq.w	#1,d6
	cmp.w	#$3d,d6
	blt.s	.c17
	bra	.f
.c2:	cmp.w	#$17,d4
	beq.s	.f
	clr.l	$67(a3)
	clr.l	5(a2)
	clr.l	$18(a3)
	clr.l	9(a2)
	clr.l	$6b(a3)
	moveq	#0,d6
.o:	OW	O_TYPE,d6,d0
	cmp.w	#$b,d0
	blt.s	.on
	OW	O_CLASSE,d6,d0
	cmp.w	d4,d0
	bne.s	.on
	OLS	$c754,d6,#0,d0
.on:	addq.w	#1,d6
	cmp.w	#10,d6
	blt.s	.o
.f:	movem.l	(sp)+,d4-d6/a2-a3
	rts
.hors:	NONMOD	143			; classe hors de la table
.ast:	dc.w	$5b9b,$5970,$5b2c,$5abd,$5a4e,$59df,$5901

; d0.w = ecran, d1.w = mode : mode d'un ecran du cockpit (pile remise a 0) (0x22048).
f_22048:
	clr.b	$d1a0(a5,d0.w)
	lsl.w	#3,d0
	move.w	d1,$bf32(a5,d0.w)
	rts

; d0.w = classe : cockpit (0x3f068) : fichier, table des vues (E464), modes des ecrans,
; points d'accroche (470C, 4734), images (liste 2DD0).
f_3f068:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	cmp.w	#1,$2e10(a5)
	bne	.a
	cmp.b	$bff4(a5),d4
	beq	.f
	NONMOD	125			; autre cockpit (0x3f459)
.a:	move.w	#1,$2e10(a5)
	move.b	d4,$bff4(a5)
	move.b	d4,d0
	add.b	#$11,d0
	move.b	d0,$9d64(a5)
	bsr	F_21aea
	moveq	#7-1,d0			; (0x21ccb)
.z:	clr.b	$8ca8(a5,d0.w)
	clr.b	$8d8e(a5,d0.w)
	dbra	d0,.z
	move.w	#$2dd0,d0
	move.b	$9d64(a5),d1
	ext.w	d1
	bsr	f_3e8f0
	move.w	d4,d0			; table des vues du cockpit de la classe
	bsr	vues_cockpit
	moveq	#0,d0
	move.w	(a0)+,d0		; destination
	move.w	d0,$9eb2(a5)
	lea	(a5,d0.l),a1
	move.w	(a0)+,d0
	bra	.cs
.cp:	move.b	(a0)+,(a1)+
.cs:	dbra	d0,.cp
	lea	$9ea2(a5),a0		; (A854 : rectangle de 9EA2)
	lea	$a854(a5),a1
	moveq	#16-1,d0
.r:	move.b	(a0)+,(a1)+
	dbra	d0,.r
	moveq	#0,d0			; modes des ecrans (0x3efc2)
	moveq	#1,d1
	bsr	f_22048
	clr.w	$ca46(a5)
	moveq	#1,d0
	moveq	#5,d1
	tst.w	$3077(a5)
	beq	.m
	moveq	#3,d1
.m:	bsr	f_22048
	clr.w	$ca48(a5)
	move.w	d4,d0			; points d'accroche
	lsl.w	#3,d0
	lea	$470c(a5,d0.w),a0
	lea	$9f3a(a5),a1
	moveq	#8-1,d1
.p1:	move.b	(a0)+,(a1)+
	dbra	d1,.p1
	lea	$4734(a5,d0.w),a0
	lea	$9f4e(a5),a1
	moveq	#8-1,d1
.p2:	move.b	(a0)+,(a1)+
	dbra	d1,.p2
	move.b	$9d64(a5),d0
	ext.w	d0
	poignee	d0,#5,d1
	swap	d1			; (769 et 76B : lus en mots par 0x2244c)
	move.l	d1,$769(a5)
.f:	movem.l	(sp)+,d4/a2
	rts

; d0.w = classe -> a0 = table des vues de son cockpit dans les donnees (destination, taille,
; octets) ; non modelise si elle n'y est pas.
vues_cockpit:
	move.l	donnees_mission+4,d1
	lea	donnees_mission,a0
	add.l	d1,a0
	move.w	(a0)+,d1
	bra	.ts
.t:	cmp.w	(a0)+,d0
	beq	.f
	addq.l	#2,a0
	moveq	#0,d2
	move.w	(a0)+,d2
	add.l	d2,a0
.ts:	dbra	d1,.t
	NONMOD	133			; cockpit absent des donnees
.f:	rts

; d0.w = v : geometrie de la vue v (0x87c1) : table des vues du cockpit ([9EB2] : decalage de
; l'entree v en +2 + 2 v) ou 3BEF / 3BFF (vues 4, 5).
F_87c1:
	move.b	d0,$3bee(a5)
	move.w	#$3bff,d1
	cmp.w	#5,d0
	beq	.e
	move.w	#$3bef,d1
	cmp.w	#4,d0
	beq	.e
	moveq	#0,d1
	move.w	$9eb2(a5),d1
	add.w	d0,d0
	move.l	d1,d2
	add.w	d0,d2
	add.w	2(a5,d2.l),d1
.e:	and.l	#$ffff,d1
	lea	(a5,d1.l),a0
	move.w	(a0),d0
	move.w	d0,$3be0(a5)
	lsr.w	#1,d0
	move.w	d0,$3be4(a5)
	move.w	2(a0),d0
	move.w	d0,$3be2(a5)
	lsr.w	#1,d0
	move.w	d0,$3be6(a5)
	move.w	4(a0),$3be8(a5)
	move.w	6(a0),$3bea(a5)
	move.w	d1,$3bec(a5)
	rts

; d0.w = v : vue v du cockpit (0x3ea73) : geometrie, rectangle de la vue (A816..A81C), vue 0 :
; depart des armes (8DE6 / 8DE8).
f_3ea73:
	move.l	d4,-(sp)
	move.w	d0,d4
	cmp.b	$3bee(a5),d4
	beq	.f
	move.b	d4,$3bee(a5)
	move.b	$bff4(a5),d0
	add.b	#$11,d0
	move.b	d0,$9d64(a5)
	tst.w	d4
	bne	.v
	move.b	$bff4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$9f3a(a5),d1
	add.w	$64ce(a5,d0.w),d1
	move.w	d1,$8de6(a5)
	move.w	$9f3c(a5),d1
	add.w	$64d0(a5,d0.w),d1
	move.w	d1,$8de8(a5)
.v:	cmp.w	#4,d4			; (4 : plein ecran ; cadre 2E06 : affichage seul ; 6 : plein
	bls	.g			;  ecran 320 x 200, geometrie 5)
	cmp.w	#6,d4
	bne.s	.nm
	moveq	#5,d4
	bra.s	.g
.nm:	NONMOD	126			; autre vue (0x3ea73)
.g:	move.w	d4,d0
	bsr	F_87c1
	move.w	#1,$c2(a5)
	clr.l	$a816(a5)
	move.w	$3be0(a5),d0
	subq.w	#1,d0
	move.w	d0,$a81a(a5)
	move.w	$3be2(a5),d0
	subq.w	#1,d0
	move.w	d0,$a81c(a5)
.f:	move.l	(sp)+,d4
	rts

; --- preparation de la mission (0x305c7) ----------------------------------------------------------
; d0.w = a, d1.w = b : donnees de la mission b de la serie a (0x3601a) : six blocs du fichier des
; missions, pris dans les donnees (deja dans l'ordre du 68000 ; missions reperees par a, b).
F_3601a:
	move.l	d4,-(sp)
	move.l	donnees_mission,d2
	lea	donnees_mission,a0
	add.l	d2,a0
	move.w	(a0)+,d2		; nombre de missions
	bra	.ms
.m:	move.l	(a0)+,d3		; serie, numero
	cmp.w	d3,d1
	bne	.s
	swap	d3
	cmp.w	d3,d0
	beq	.t
.s:	moveq	#6-1,d3			; six blocs a sauter
.mb:	addq.l	#2,a0
	moveq	#0,d4
	move.w	(a0)+,d4
	addq.l	#1,d4
	and.w	#$fffe,d4
	add.l	d4,a0
	dbra	d3,.mb
.ms:	dbra	d2,.m
	NONMOD	128			; mission absente des donnees
.t:	move.l	(sp)+,d4
	moveq	#6-1,d3
.c:	moveq	#0,d0
	move.w	(a0)+,d0
	lea	(a5,d0.l),a1
	move.w	(a0)+,d0
	move.w	d0,d2
	bra	.cs
.cp:	move.b	(a0)+,(a1)+
.cs:	dbra	d0,.cp
	btst	#0,d2
	beq	.cn
	addq.l	#1,a0
.cn:	dbra	d3,.c
	rts

; d0.w = a : objets remis a zero (0x286e6, 0 a 63) et variables du vol ; images (0x3f51e).
F_3f51e:
	move.l	d4,-(sp)
	move.w	d0,d4
	cmp.w	#1,$2e12(a5)
	beq	.f
	move.w	#1,$2e12(a5)
	st	$3bee(a5)
	moveq	#0,d0
.o:	move.w	d0,-(sp)
	bsr	F_286e6
	move.w	(sp)+,d0
	addq.w	#1,d0
	cmp.w	#$40,d0
	blt	.o
	clr.w	$c752(a5)
	clr.w	$c0b8(a5)
	clr.w	$3bce(a5)
	clr.w	$6643(a5)
	move.w	#-1,$6626(a5)
	move.w	#-1,$662a(a5)
	move.w	#-1,$662e(a5)
	st	$c13a(a5)
	st	$c13a+$d(a5)
	st	$c13a+$1a(a5)
	st	$c13a+$27(a5)
	move.w	d4,d0
	bsr	f_3eeda
	bsr	f_3f587
.f:	move.l	(sp)+,d4
	rts

; d0.w = p -> d0 = vague qui contient la fiche p : la premiere active (+0x1E = 1), sinon la vague
; active qui precede la premiere qui la contient ; -1 (0x46068).
F_46068:
	movem.l	d4-d6,-(sp)
	moveq	#-1,d6			; premiere
	moveq	#0,d4			; v
.v:	move.w	d4,d1
	mulu.w	#$4d,d1
	add.w	#$687c,d1
	and.l	#$ffff,d1
	moveq	#0,d5
.k:	moveq	#0,d2
	move.w	d5,d2
	add.w	d2,d2
	add.w	#$39,d2
	add.l	d1,d2
	cmp.w	(a5,d2.l),d0
	bne	.kn
	cmp.b	#1,$1e(a5,d1.l)
	bne	.k1
	move.w	d4,d0
	bra	.f
.k1:	cmp.w	#-1,d6
	bne	.kn
	move.w	d4,d6
.kn:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.k
	addq.w	#1,d4
	cmp.w	#16,d4
	blt	.v
	move.w	d6,d0
	cmp.w	#-1,d0
	beq	.f
.r:	move.w	d0,d1
	mulu.w	#$4d,d1
	add.w	#$687c+$1e,d1
	and.l	#$ffff,d1
	cmp.b	#1,(a5,d1.l)
	ble	.f
	subq.w	#1,d0
	bra	.r
.f:	ext.l	d0
	movem.l	(sp)+,d4-d6
	rts

; d0.w = n (0x19 n en D256) : x, y de la carte (position / 100 / 256) (0x319f2).
p_carte:
	move.w	d0,d1
	mulu.w	#$19,d1
	lea	$d256(a5,d1.l),a0
	move.l	$d263-$d256(a0),d0
	divs.l	#100,d0
	asr.l	#8,d0
	move.w	d0,(a0)
	move.l	$d263+8-$d256(a0),d0
	divs.l	#100,d0
	asr.l	#8,d0
	move.w	d0,2(a0)
	tst.w	$1114(a5)
	beq	.f
	NONMOD	129			; carte agrandie (0x319c3)
.f:	rts

; Points de navigation de la mission (fiches de 0x40 octets en 9156, fin -1) -> table de 0x19
; octets en D256 ; points selectionnables en C462 (0x31c3e).
F_31c3e:
	ENTREE_L 12
	clr.w	$1114(a5)
	clr.b	NAV_N(a5)
	moveq	#0,d6			; si
	move.l	#$9156,d4		; di
	clr.l	-12(a6)
	clr.l	-8(a6)
	clr.l	-4(a6)
	moveq	#0,d7			; (bp-6)
.l:	cmp.w	#-1,(a5,d4.l)
	beq	.fin
	move.w	(a5,d4.l),d5		; t
	move.b	NAV_N(a5),d0
	ext.w	d0
	mulu.w	#$19,d0
	lea	(a5,d0.l),a2		; enregistrement - D256
	clr.b	$d25e(a2)
	cmp.w	#4,d5
	bhi	.e
	tst.w	d5
	bne	.v
	move.w	2(a5,d4.l),d0		; point de navigation p
	mulu.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	-12(a6),a1
	bsr	v_copie
	move.w	2(a5,d4.l),d7
	mulu.w	#$4d,d7
	add.w	#$687c,d7
	bra	.s
.v:	move.w	2(a5,d4.l),d0		; vaisseau de la fiche p
	mulu.w	#$2a,d0
	lea	$6e80(a5,d0.l),a3
	move.w	(a3),d0
	bsr	fiche_classe
	move.w	(a0),d7
	move.b	8(a3),d0
	ext.w	d0
	mulu.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	lea	-12(a6),a1
	bsr	v_copie
	lea	9(a3),a0
	bsr	v_plus
.s:	move.b	NAV_N(a5),$c462(a5,d6.w)
	addq.w	#1,d6
.e:	move.w	d5,$d25b(a2)
	move.b	3(a5,d4.l),$d25d(a2)	; (octet bas du mot +2)
	move.w	d4,d0
	addq.w	#4,d0
	move.w	d0,$d261(a2)
	lea	-12(a6),a0
	lea	$d263(a2),a1
	bsr	v_copie
	move.b	NAV_N(a5),d0
	ext.w	d0
	bsr	p_carte
	move.w	d7,$d25f(a2)
	addq.b	#1,NAV_N(a5)
	add.l	#$40,d4
	bra	.l
.fin:	st	$c462(a5,d6.w)
	move.b	NAV_N(a5),d0
	ext.w	d0
	mulu.w	#$19,d0
	move.w	#-1,$d25b(a5,d0.l)
	clr.b	$c684(a5)
	clr.b	$660d(a5)
	tst.b	NAV_N(a5)
	beq	.f
.ch:	move.b	$c684(a5),d0		; premier point selectionnable (0x229d5)
	ext.w	d0
	bsr	F_229d5
	tst.w	d0
	bne	.f
	addq.b	#1,$c684(a5)
	bra	.ch
.f:	SORTIE_L

; d0.w = n -> d0 = 1 si le point de navigation n est a sauter : nom ([D25F], [D261]) commencant
; par '.', vaisseau de pilote nomme, ou vaisseau de type 7 present quand le dernier point de la
; table est du type 0 (0x228ee).
F_228ee:
	movem.l	d4-d5,-(sp)
	mulu.w	#$19,d0
	lea	(a5,d0.l),a0
	moveq	#0,d1
	move.w	$d25f(a0),d1
	cmp.b	#$2e,(a5,d1.l)
	beq	.oui
	move.w	$d261(a0),d1
	cmp.b	#$2e,(a5,d1.l)
	beq	.oui
	move.b	$d25d(a0),d5
	ext.w	d5			; p
	move.w	$d25b(a0),d1		; vaisseau (types 1 a 4 : 0x22fc2) ?
	beq	.non
	cmp.w	#4,d1
	bhi	.non
	move.w	d5,d0
	mulu.w	#$2a,d0
	tst.b	$6ea6(a5,d0.l)
	bne	.oui
	move.b	NAV_N(a5),d0
	ext.w	d0
	mulu.w	#$19,d0
	tst.w	$d25b(a5,d0.l)
	bne	.non
	move.w	d5,d0
	bsr	F_45353
	move.w	d0,d4
	move.w	d5,d0
	mulu.w	#$2a,d0
	cmp.w	#7,$6e86(a5,d0.l)
	bne	.non
	cmp.w	#-1,d4
	beq	.non
.oui:	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5
	rts

; d0.w = n -> d0 : choix du point de navigation n (C684 ; ramene dans la liste C462, -1 : le
; dernier) ; 0 si le point est a sauter, sinon 660D, type du point dans CDE2, distance (0x229d5).
F_229d5:
	move.l	d4,-(sp)
	move.w	d0,d4
	bpl	.a
	moveq	#0,d4
.b:	cmp.b	#-1,$c462(a5,d4.w)
	beq	.c
	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	ble	.c
	addq.w	#1,d4
	bra	.b
.c:	subq.w	#1,d4
.a:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	bge	.d
	moveq	#0,d4
.d:	cmp.b	#-1,$c462(a5,d4.w)
	bne	.e
	moveq	#0,d4
.e:	move.b	d4,$c684(a5)
	move.b	$c462(a5,d4.w),d0
	ext.w	d0
	bsr	F_228ee
	tst.w	d0
	bne	.z
	move.b	$c684(a5),d0
	ext.w	d0
	move.b	$c462(a5,d0.w),d0
	move.b	d0,$660d(a5)
	ext.w	d0
	mulu.w	#$19,d0
	move.w	$d25b(a5,d0.l),O_MODE(a5)
	moveq	#0,d0
	bsr	F_230d2
	moveq	#1,d0
	bra	.f
.z:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; d0.w = f : distance au point de navigation choisi (660D) : C686 = longueur du vecteur du joueur
; vers le point, dans son repere, >> 8 ; rend d0 = longueur, d1 = azimut, d2 = elevation (0x230d2 ;
; f : point du radar 0x22ed7, fait par l'appelant : instruments.i).
F_230d2:
	ENTREE_L 24
	move.b	$660d(a5),d4
	ext.w	d4
	move.w	d4,d0
	bsr	F_22b25
	move.w	d4,d0
	mulu.w	#$19,d0
	lea	$d263(a5,d0.l),a0
	lea	O_POS(a5),a1
	lea	-24(a6),a2
	moveq	#3-1,d1
.v:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.v
	moveq	#0,d0
	lea	-24(a6),a0
	lea	-12(a6),a1
	bsr	v_repere
	lea	-12(a6),a0
	bsr	p_spherique
	move.l	d0,d3
	asr.l	#8,d3
	move.l	d3,$c686(a5)
	SORTIE_L

; Vaisseaux de la mission (0x30627) : le joueur (fiche 9560), les fiches 9562.. disponibles et
; hors des vagues ; points de navigation ; 8CF4.
F_30627:
	ENTREE
	clr.w	$c27e(a5)
	clr.w	$9d94(a5)
	clr.w	$9e16(a5)
	clr.w	$9e12(a5)
	clr.w	$9e42(a5)
	clr.w	$9e2c(a5)
	move.w	$9560(a5),d4		; di
	move.w	d4,d0
	mulu.w	#$2a,d0
	lea	$6e80(a5,d0.l),a2	; fiche
	move.w	(a2),$c242(a5)
	move.w	$c242(a5),d0
	moveq	#0,d1
	bsr	f_307f9
	moveq	#0,d0
	move.w	$c242(a5),d1
	moveq	#-1,d2
	bsr	F_2cacc
	move.b	$955d(a5),8(a2)		; (octet bas du mot 955C)
	tst.w	$3077(a5)
	bne	.a
	cmp.w	#-1,$c0(a5)
	beq	.a
	move.b	$c1(a5),8(a2)
.a:	moveq	#0,d0
	move.w	d4,d1
	moveq	#-1,d2
	bsr	F_314aa
	moveq	#9-1,d0
.p:	clr.b	$d24c(a5,d0.w)
	dbra	d0,.p
	move.w	#1,$d92(a5)
	move.w	#-1,$662c(a5)
	moveq	#0,d5			; k
.k:	move.w	d5,d0
	add.w	d0,d0
	move.w	$9562(a5,d0.w),d6	; p
	cmp.w	#-1,d6
	beq	.kn
	move.w	d6,d0
	mulu.w	#$2a,d0
	move.w	$6e80+$20(a5,d0.l),d7	; v
	move.w	d7,d0
	bsr	F_30538
	tst.w	d0
	beq	.kn
	move.w	d6,d0
	bsr	F_46068
	cmp.w	#-1,d0
	bne	.kn
	move.w	d6,d0
	move.w	$955c(a5),d1
	bsr	F_3166d
	cmp.w	#-1,$662c(a5)
	bne	.kn
	cmp.w	#4,d7
	ble	.kn
	cmp.w	#14,d7
	bge	.kn
	move.w	$6607(a5),$662c(a5)
.kn:	addq.w	#1,d5
	cmp.w	#8,d5
	blt	.k
	clr.w	$d92(a5)
	bsr	F_31c3e
	moveq	#0,d0			; 8CF4 : premiere fiche de type 8 parmi les 32 de
.h:	move.w	d0,d1			; la mission (l'original va au-dela : sans usage
	mulu.w	#$2a,d1			; dans le TrainSim), -1 si aucune
	cmp.w	#8,$6e80(a5,d1.l)
	beq	.h1
	addq.w	#1,d0
	cmp.w	#32,d0
	blt	.h
	moveq	#-1,d0
.h1:	move.w	d0,$8cf4(a5)
	clr.b	$c9c(a5)
	clr.w	$6641(a5)
	SORTIE

; d0.w = a, d1.w = b : preparation de la mission b de la serie a (0x305c7).
F_305c7:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_3601a
	move.w	d4,d0
	bsr	F_3f51e
	move.w	#$2d22,d0
	move.l	$9d7e(a5),d1
	bsr	f_3e96f
	move.l	d0,$9d88(a5)
	move.l	$5ce8(a5),$5d57(a5)
	bsr	F_30627
	moveq	#4,d0
	tst.w	d4
	beq	.c
	move.w	$c242(a5),d0
.c:	ifd	AFFICHAGE
	bsr	aff_3f068		; (cockpit dessine : depart.i)
	else
	bsr	f_3f068
	endc
	SORTIE

; --- debut de la boucle du vol (0x6e29) ----------------------------------------------------------
F_3f6f7:
	move.w	#1,$65a(a5)
	move.w	#1,$656(a5)
	clr.w	$658(a5)
	rts

; d0.w = p -> d0 = 1 si la fiche p est absente ou detruite (+0x26 = 3) (0x45f74).
F_45f74:
	cmp.w	#-1,d0
	beq	.o
	mulu.w	#$2a,d0
	cmp.b	#3,$6e80+$26(a5,d0.l)
	beq	.o
	moveq	#0,d0
	rts
.o:	moveq	#1,d0
	rts

; d0.w = p, a0 = sortie -> d0 = 1 si la position du vaisseau de la fiche p est connue (0x460dc).
F_460dc:
	movem.l	d4/a2,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	bsr	F_45353
	cmp.w	#-1,d0
	beq	.a
	OV	O_POS,d0,a0,d1
	move.l	a2,a1
	bsr	v_copie
	moveq	#1,d0
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45f74
	tst.w	d0
	bne	.z0
	move.w	d4,d0
	bsr	F_46068
	cmp.w	#-1,d0
	beq	.z
	mulu.w	#$4d,d0
	lea	$689b(a5,d0.l),a0
	move.l	a2,a1
	bsr	v_copie
	move.w	d4,d0
	mulu.w	#$2a,d0
	lea	$6e89(a5,d0.l),a0
	bsr	v_plus
	moveq	#1,d0
	bra	.f
.z:	move.l	a2,a0
	bsr	v_zero
.z0:	moveq	#0,d0
.f:	movem.l	(sp)+,d4/a2
	rts

F_22b25:				; d0.w = n : position du point de navigation n (vaisseaux)
	mulu.w	#$19,d0
	lea	(a5,d0.l),a0
	move.w	$d25b(a0),d1
	beq	.n
	cmp.w	#4,d1
	bhi	.n
	move.b	$d25d(a0),d0
	ext.w	d0
	lea	$d263(a0),a0
	bra	F_460dc
.n:	moveq	#-1,d0
	rts

F_21aea:
	clr.l	$8d2b(a5)
	clr.b	$8d2a(a5)
	clr.l	$8d3a(a5)
	clr.b	$8d39(a5)
	rts

F_304a9:				; ailier : ordre 8 (vole avec le joueur)
	clr.w	$6641(a5)
	st	$c284(a5)
	move.w	$662c(a5),d0
	cmp.w	#-1,d0
	beq	.f
	st	$c284(a5,d0.w)
	move.w	#-1,$6647(a5)
	moveq	#8,d1
	bsr	F_457a6
.f:	bra	F_21aea

; d0.w = v : debut de la vague v (0x30e9f).
F_30e9f:
	ENTREE
	move.w	d0,d4
	move.w	d4,$c178(a5)
	move.w	d4,d0
	mulu.w	#$4d,d0
	add.w	#$687c,d0
	and.l	#$ffff,d0
	move.l	d0,d6			; f
	move.w	#-1,$660b(a5)
	cmp.b	#2,$6b(a5,d6.l)
	bne	.a
	move.w	#2,$660b(a5)
.a:	move.w	#$7fff,$31c2(a5)
	moveq	#1,d5
.i:	OW	O_TYPE,d5,d7
	beq	.in
	cmp.b	#-1,$c16e(a5,d5.w)
	beq	.in
	cmp.w	#12,d7
	blt	.b
	OW	$ae4c,d5,d0
	cmp.w	#5,d0
	bne	.b
	OW	$c974,d5,d0
	mulu.w	#$2a,d0
	move.b	#3,$6ea6(a5,d0.l)
.b:	cmp.w	#13,d7
	bne	.c
	move.w	d5,d0
	lsl.w	#2,d0
	add.w	#$c754,d0
	bsr	f_70c4
.c:	OW	O_ECRAN_X,d5,d0
	cmp.w	#SANS_ECRAN,d0
	beq	.d
	moveq	#-1,d0
	move.w	d5,d1
	bsr	F_2e7c5
	bra	.in
.d:	move.w	d5,d0
	bsr	F_286e6
.in:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.i
	bsr	F_487be
	clr.w	$bff6(a5)
	move.l	d6,d0
	bsr	F_30dfc
	moveq	#0,d5
.k:	moveq	#0,d0
	move.w	d5,d0
	add.w	d0,d0
	add.w	#$39,d0
	add.l	d6,d0
	move.w	(a5,d0.l),d0
	cmp.w	#-1,d0
	beq	.kn
	move.w	d4,d1
	bsr	F_3166d
.kn:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.k
	moveq	#0,d5
.e:	move.b	$2d(a5,d6.l),d0
	cmp.b	#-1,d0
	beq	.en
	move.b	$2e(a5,d6.l),d1
	ext.w	d1
	mulu.w	#$4d,d1
	move.b	d0,$687c+$1e(a5,d1.l)
.en:	addq.l	#2,d6
	addq.w	#2,d5
	cmp.w	#8,d5
	blt	.e
	moveq	#0,d5
	bra	.ns
.n:	move.w	d5,d0
	bsr	F_22b25
	addq.w	#1,d5
.ns:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d5
	blt	.n
	bsr	F_304a9
	clr.b	$c9c(a5)
	SORTIE

; d0.w = v, d1.w = objet : vue v sur l'objet (0x2a1bd).
F_2a1bd:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	cmp.w	$6624(a5),d4
	bne	.a
	cmp.w	#4,d4
	bne	.f
	moveq	#1,d0
	sub.w	$c9d(a5),d0
	move.w	d0,$c9d(a5)
	bra	.f
.a:	cmp.w	#6,d4
	bne	.b
	cmp.w	#-1,$6626(a5)
	beq	.f
.b:	move.b	d5,$6600(a5)
	cmp.w	#4,d4
	bne	.c
	move.b	d5,d0
	ext.w	d0
	add.w	d0,d0
	cmp.w	#13,O_TYPE(a5,d0.w)
	bne	.c
	moveq	#8,d4
.c:	move.w	d4,$6624(a5)
	moveq	#10,d0
	cmp.w	#-1,d5
	beq	.r
	OW	O_RAYON,d5,d1
	cmp.w	d0,d1
	ble	.r
	move.w	d1,d0
.r:	move.w	d0,$c42a(a5)
	cmp.w	#3,d4
	bls	.v
	ifd	AFFICHAGE
	cmp.w	#12,d4
	beq	.v12
	cmp.w	#9,d4
	beq	.v9
	cmp.w	#4,d4
	beq	.v4
	cmp.w	#10,d4
	beq	.v10
	cmp.w	#11,d4
	beq	.v11
	cmp.w	#15,d4			; (appontage : comme 11)
	beq	.v11
	cmp.w	#13,d4
	beq	.v13
	endc
	NONMOD	131			; autre vue (0x2a1bd)
	ifd	AFFICHAGE
.v4:	moveq	#4,d0			; poursuite (mort du joueur) : plein ecran ; camera a 1 200
	bsr	aff_3ea73		;  derriere l'objet 6600, ses axes, immobile
	tst.w	$3bce(a5)
	bne	.c2
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_AVANT,d0,a0,d1
	lea	O_AVANT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.l	a1,a0
	move.l	#-$4b000,d0
	bsr	v_fois
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_POS,d0,a0,d1
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	lea	O_AVANT+12*CAMERA_OBJET(a5),a0
	bsr	v_plus
	move.b	$6600(a5),d0
	ext.w	d0
	OV	O_HAUT,d0,a0,d1
	lea	O_HAUT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	moveq	#CAMERA_OBJET,d0
	bsr	o_reorthonormer
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	bsr	v_zero
	bra	.c2
.v9:	moveq	#6,d0			; (mort du joueur) plein ecran 320 x 200
	bsr	aff_3ea73
	bra	.c2
.v10:	moveq	#7,d0			; (ejection) dans la capsule
	bsr	aff_3ea73
	bra	.c2
.v11:	moveq	#4,d0			; (ejection) vers la capsule ; rotations de la camera nulles
	bsr	aff_3ea73
	clr.w	$ce98(a5)
	clr.w	$ca3a(a5)
	clr.w	$d24a(a5)
	moveq	#1,d0
	move.w	d0,$6605(a5)
	move.w	d0,$6603(a5)
	move.w	d0,$6601(a5)
	bra	.c2
.v13:	moveq	#4,d0			; (pilote perdu) joueur et 662C immobiles ; camera aux axes
	bsr	aff_3ea73		;  de 6600, vers le chef de la vague du joueur (0x45353),
	lea	O_VIT(a5),a0		;  10 dessous et 400 derriere elle, reculant de 35 par pas
	bsr	v_zero
	move.w	$662c(a5),d0
	cmp.w	#-1,d0
	beq.s	.v13a
	OV	O_VIT,d0,a0,d1
	bsr	v_zero
.v13a:	move.b	$6600(a5),d0
	ext.w	d0
	moveq	#CAMERA_OBJET,d1
	bsr	F_27bc4
	move.w	$8cf4(a5),d0
	bsr	F_45353
	OV	O_POS,d0,a0,d1		; (0x26c90)
	moveq	#CAMERA_OBJET,d0
	bsr	p_orienter
	moveq	#CAMERA_OBJET,d0
	moveq	#0,d1
	moveq	#-10,d2
	move.w	#-400,d3
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	F_26cfa
	lea	O_AVANT+12*CAMERA_OBJET(a5),a0
	lea	O_VIT+12*CAMERA_OBJET(a5),a1
	bsr	v_copie
	move.l	a1,a0
	move.l	#-$2300,d0
	bsr	v_fois
	bra	.c2
.v12:	moveq	#4,d0			; (pilote automatique) plein ecran, camera devant le joueur
	bsr	aff_3ea73		;  (500 a droite, 2000 devant), immobile, sur lui
	moveq	#0,d0
	moveq	#CAMERA_OBJET,d1
	bsr	F_27bc4
	moveq	#0,d0
	move.w	#$1f4,d1
	moveq	#0,d2
	move.w	#$7d0,d3
	lea	O_POS+12*CAMERA_OBJET(a5),a1
	bsr	F_26cfa
	lea	O_VIT+12*CAMERA_OBJET(a5),a0
	bsr	v_zero
	moveq	#CAMERA_OBJET,d0	; (0x26c90)
	lea	O_POS(a5),a0
	bsr	p_orienter
	bra.s	.c2
	endc
.v:	move.w	d4,d0
	ifd	AFFICHAGE
	bsr	aff_3ea73		; (cockpit a l'ecran : depart.i)
	else
	bsr	f_3ea73
	endc
.c2:	cmp.w	#1,$3bce(a5)
	bne	.k
	clr.w	$3bce(a5)
	bsr	F_2988d
	move.w	#1,$3bce(a5)
	bra	.d
.k:	bsr	F_2988d
.d:	bsr	F_2a893
.f:	movem.l	(sp)+,d4-d5
	rts

F_2a1a4:				; vue imposee (meme la courante)
	move.w	#-1,$6624(a5)
	bra	F_2a1bd

F_6d7d:					; pas, ecran recopie (B0 <= 1), rendu -> d0
	bsr	F_5515
	cmp.w	#1,$b0(a5)
	bgt	.r
	move.l	#$5415,d0
	bsr	appel_affichage
.r:	bra	F_6b06

; Lancement (0x3b4ee) : 40 pas (0x6d7d), le nom de la mission grossissant (0x3e516, 0x53bb :
; affichage) ; en trois temps pour qu'un programme puisse montrer chaque pas : F_3b4ee_debut,
; F_3b4ee_pas (40 fois), F_3b4ee_fin.
LANCEMENT_PAS	equ	$28
F_3b4ee:
	move.l	d4,-(sp)
	bsr	F_3b4ee_debut
	moveq	#LANCEMENT_PAS-1,d4
.l:	bsr	F_3b4ee_pas
	dbra	d4,.l
	move.l	(sp)+,d4
	bra	F_3b4ee_fin
F_3b4ee_debut:
	poignee	#9,#1,d0
	move.l	d0,$9d60(a5)
	move.w	#1,$ac(a5)
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1a4
	move.w	#$190,lancement_taille
	move.w	#1,$b0(a5)
	rts
F_3b4ee_pas:
	bsr	F_6d7d
	tst.w	d0
	beq	.s
	move.l	#$3e516,d0
	bsr	appel_affichage
	move.l	#$53bb,d0
	bsr	appel_affichage
.s:	cmp.w	#$64,lancement_taille
	ble	.f
	sub.w	#10,lancement_taille
.f:	rts
F_3b4ee_fin:
	move.l	#$5415,d0
	bsr	appel_affichage
	clr.w	$ac(a5)
	move.l	#$83f6,d0
	bra	appel_affichage

; d0.w = di : debut de la boucle du vol (0x6e29, avant le premier tour).
F_debut_boucle:
	move.l	d4,-(sp)
	move.w	d0,d4
	move.w	#1,$b0(a5)
	move.w	#$a812,$8501(a5)
	bsr	F_3f6f7
	cmp.w	#-1,d4
	bne	.a
	move.w	$9560(a5),d0
	mulu.w	#$2a,d0
	move.b	$6e88(a5,d0.l),d4
	ext.w	d4
.a:	move.w	d4,d0
	bsr	F_30e9f
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1bd
	moveq	#0,d0
	moveq	#$3e,d1
	bsr	F_27bc4
	bsr	curseur_centre
	clr.w	$c6(a5)
	clr.w	$ae(a5)
	move.l	(sp)+,d4
	rts

; Lancement d'une mission de la campagne (0x3c0bb) : musique, vue du cockpit imposee, son, 25 pas
; (0x6d7d) avec le tube de lancement (0x3c000, 0x53bb, 0x24bba : affichage) ; AC = 1 pendant le
; lancement (une touche l'arrete : non modelise).
LANCEMENT_C	equ	$19
F_3c0bb:
	move.l	d4,-(sp)
	bsr	F_3c0bb_debut
	moveq	#LANCEMENT_C-1,d4
.l:	bsr	F_3c0bb_pas
	dbra	d4,.l
	move.l	(sp)+,d4
	bra	F_3c0bb_fin
; (en trois temps, pour qu'un programme puisse montrer chaque pas : F_3c0bb_debut, F_3c0bb_pas
; 25 fois, F_3c0bb_fin)
F_3c0bb_debut:
	move.l	#$7eeb,d0
	bsr	appel_affichage
	poignee	#1,#7,d0
	move.l	d0,$9d58(a5)
	move.w	#1,$ac(a5)
	moveq	#0,d0
	moveq	#0,d1
	bsr	F_2a1a4
	tst.w	$654(a5)
	beq	.s
	moveq	#0,d0
	moveq	#0,d1
	moveq	#$7f,d2
	moveq	#$40,d3
	bsr	appel_son
.s:	move.w	#1,$b0(a5)
	move.l	$25ba(a5),tube_v	; (copie locale des 4 mots de 25BA ; pas qui croit)
	move.l	$25be(a5),tube_v+4
	move.w	#1,tube_pas
	clr.w	tube_k
	rts
F_3c0bb_pas:
	move.l	a2,-(sp)
	bsr	F_6d7d
	tst.w	d0
	beq	.n
	lea	tube_v,a2
	moveq	#4-1,d0
.t:	move.w	d0,-(sp)
	move.w	(a2),tube_n		; (tube a la distance tube_n : aff_3c000, cockpit.i)
	move.l	#$3c000,d0
	bsr	appel_affichage
	move.w	tube_pas,d0
	sub.w	d0,(a2)+
	move.w	(sp)+,d0
	dbra	d0,.t
	move.l	#$53bb,d0
	bsr	appel_affichage
	move.l	#$24bba,d0
	bsr	appel_affichage
.n:	move.w	tube_k,d0
	ext.l	d0
	divs	#5,d0
	swap	d0
	tst.w	d0
	bne.s	.p
	addq.w	#1,tube_pas
.p:	addq.w	#1,tube_k
	move.l	(sp)+,a2
	rts
F_3c0bb_fin:
	move.l	#$5415,d0
	bsr	appel_affichage
	clr.w	$ac(a5)
	move.l	#$83f6,d0
	bra	appel_affichage

; d0.w = a, d1.w = b : mission b de la serie a de la campagne (0x40514 : a = C256, b = C255) :
; preparation, lancement, debut de la boucle (0x6e29(-1)) ; en trois temps aussi : F_mission_debut
; (d0, d1 : preparation, debut du lancement), F_3c0bb_pas (25 fois), F_mission_fin.
; d0.w = serie, d1.w = mission : etat de la campagne avant la mission (l'original : chargement de la
; partie) : table des series (mission.bin, cle $200 : CAMP.000 bloc 1) en DFCE (9A88), C256, C255.
; Garde d0-d1.
campagne_etat:
	movem.l	d0-d2/a0-a1,-(sp)
	move.b	d0,$c256(a5)
	move.b	d1,$c255(a5)
	move.w	#$200,d0
	bsr	vues_cockpit
	moveq	#0,d0
	move.w	(a0)+,d0		; destination
	move.w	d0,$9a88(a5)
	lea	(a5,d0.l),a1
	move.w	(a0)+,d0
	bra.s	.s
.c:	move.b	(a0)+,(a1)+
.s:	dbra	d0,.c
	movem.l	(sp)+,d0-d2/a0-a1
	rts

F_mission:
	bsr	campagne_etat
	bsr	F_305c7
	bsr	F_3c0bb
	moveq	#-1,d0
	bra	F_debut_boucle
F_mission_debut:
	bsr	campagne_etat
	bsr	F_305c7
	bra	F_3c0bb_debut
F_mission_fin:
	bsr	F_3c0bb_fin
	moveq	#-1,d0
	bra	F_debut_boucle

; Une etape du TrainSim (0x41adb), jusqu'au premier tour de la boucle ; en trois temps aussi :
; F_etape_debut (preparation, debut du lancement), F_3b4ee_pas (40 fois), F_etape_fin.
F_etape_trainsim:
	move.l	d4,-(sp)
	bsr	F_etape_debut
	moveq	#LANCEMENT_PAS-1,d4
.l:	bsr	F_3b4ee_pas
	dbra	d4,.l
	move.l	(sp)+,d4
	bra	F_etape_fin
F_etape_debut:
	move.w	#1,$3077(a5)
	bsr	F_6b9b
	moveq	#0,d0
	move.w	$3079(a5),d1
	bsr	F_305c7
	bra	F_3b4ee_debut
; New campaign ([3004], after the launch of the stage) : time 100, D22C = byte [49EC + 0x6F [BFF8]] + 1,
; D24E = 4, C430 = C988 = C432 = C98A = 0, next wave forced (660B = 2, 0x312dd), time 25.
ts_forced_wave:
	move.w	#$64,$9d96(a5)
	moveq	#0,d0
	move.w	$bff8(a5),d0
	mulu	#$6f,d0
	move.b	$49ec+1(a5,d0.l),d1	; (low byte of the word +0x10 of the class record)
	addq.b	#1,d1
	move.b	d1,$d22c(a5)
	move.b	#4,$d24e(a5)
	clr.w	$c430(a5)
	clr.w	$c988(a5)
	clr.w	$c432(a5)
	clr.w	$c98a(a5)
	move.w	#2,$660b(a5)
	bsr	F_312dd
	move.w	#$19,$9d96(a5)
	rts

F_etape_fin:
	bsr	F_3b4ee_fin
	tst.w	$3004(a5)
	beq	.a
	bsr	ts_forced_wave		; (nouvelle campagne : vague imposee, trainsim.i)
.a:	move.l	#$221a9,d0
	bsr	appel_affichage
	move.l	#$221a9,d0
	bsr	appel_affichage
	move.w	$307b(a5),d0
	bra	F_debut_boucle

	section	bss
lancement_taille: ds.w	1		; taille du nom de la mission (400 a 100)
tube_v:		ds.w	4		; lancement de la campagne : distances du tube (0x3c0bb)
tube_pas:	ds.w	1
tube_k:		ds.w	1		; (numero du pas du lancement)
tube_n:		ds.w	1		; (distance passee a l'affichage du tube : aff_3c000)
	section	text
