; instruments.i - instruments du cockpit en 68030 (0x24bba, a chaque tour de la boucle du vol) et
; cockpit au debut d'une etape (0x3ea73), chargement du cockpit (0x3f068), contextes de texte du
; demarrage (0x3fd1b), curseur de la souris (0xe3cb) ; frontieres a la maniere du Falcon (monde.py :
; poignees d'images, tas fixes, tampon de la vue). Au pixel pres comme le modele
; (tools-py/wc/instruments.py, cockpit.py). A inclure apres cockpit.i.

I_TYPE		equ	$BD1A
I_PROF		equ	$B862
I_CLASSE	equ	$BFF8
I_ETAT		equ	$CA56
I_DRAP		equ	$8D8E		; clignotants / voyants (octets) ; 8CA8 : dernier etat dessine
I_TAMPON	equ	$9772		; chaine de travail (nombres)
I_PX		equ	$8CC8		; points du radar (x, y ; couleur dessous)
I_PY		equ	$8CDE
I_SOUS		equ	$8D78
TAS_PROCHE	equ	$E464		; allocations dans le DGROUP (comme monde.py)
TAS_LOIN	equ	$8000		; segments des tampons lointains
TABLE_VUE	equ	$FE70		; table des lignes de la vue (DGROUP, hors du tas proche ; 200 lignes au plus)
TABLE_VGA	equ	$830C		; table des lignes de l'ecran (DGROUP)

	section	text

; division C (quotient tronque vers 0) : d0.l / d1.w -> d0.w (divs) ; reste : d0 haut
; (utilises en ligne : divs, swap)

; fiche de la classe du joueur -> a0 (0x49DC + 0x6F [BFF8])
cls_joueur:
	move.w	I_CLASSE(a5),d0
	mulu	#$6F,d0
	lea	$49DC(a5,d0.l),a0
	rts

; d0.w = (C pas : periode) clignotant d1.w : 0x21ce6 (C0B8 pas courant)
; d0.w = periode, d1.w = indice
cligno:
	cmp.w	#$14,d0
	blt.s	.a
	clr.b	I_DRAP(a5,d1.w)
	rts
.a:	tst.w	d0
	beq.s	.b
	move.w	$C0B8(a5),d2
	ext.l	d2
	divs	d0,d2
	swap	d2
	tst.w	d2
	bne.s	.f
.b:	eor.b	#1,I_DRAP(a5,d1.w)
.f:	rts

; --- choix de la cible (0x240b1) ------------------------------------------------------------------
; 0x23f78 -> d0 = 1 si un candidat est ennemi
cand_23f78:
	movem.l	d4-d6,-(sp)
	moveq	#0,d6
	clr.b	$6649(a5)
	moveq	#1,d4
.i:	move.w	d4,d5
	add.w	d5,d5
	cmp.w	#$C,I_TYPE(a5,d5.w)
	blt.s	.n
	cmp.w	#9,I_ETAT(a5,d5.w)
	beq.s	.n
	cmp.w	#-$7fff,V_X(a5,d5.w)
	beq.s	.n
	move.w	I_PROF(a5,d5.w),d1
	cmp.w	#$2EE0,d1
	bhs.s	.n
	move.b	$6649(a5),d0
	ext.w	d0
	move.b	d4,$D240(a5,d0.w)
	add.w	d0,d0
	move.w	d1,$BE58(a5,d0.w)
	addq.b	#1,$6649(a5)
	move.w	C_EQUIPE(a5,d5.w),d0
	cmp.w	C_EQUIPE(a5),d0
	beq.s	.n
	moveq	#1,d6
.n:	addq.w	#1,d4
	cmp.w	#9,d4
	ble.s	.i
	cmp.b	#1,$6649(a5)
	ble.s	.f
	bsr	F_2d245
.f:	move.w	d6,d0
	movem.l	(sp)+,d4-d6
	rts

; 0x240b1 : cible du joueur (C284)
cible_240b1:
	ENTREE
	move.b	$C284(a5),d4
	ext.w	d4			; si
	moveq	#1,d7			; choisir
	cmp.w	#-1,d4
	beq.s	.a
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#9,I_ETAT(a5,d0.w)
	bne.s	.a
	st	$C284(a5)
	moveq	#-1,d4
.a:	move.w	d4,d5			; avant
	tst.w	$6641(a5)
	beq.s	.b
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#8,d0
	swap	d0
	tst.w	d0
	bne.s	.b
	moveq	#5,d0
	bsr	F_222c0
	tst.w	d0
	beq.s	.b
	clr.w	$6641(a5)
	bsr	aff_son			; (0x2229e)
.b:	cmp.w	#-1,d4
	beq.s	.c
	move.w	d4,d0
	add.w	d0,d0
	tst.w	$6641(a5)
	bne.s	.r0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	beq.s	.c
	move.w	C_EQUIPE(a5,d0.w),d1
	cmp.w	C_EQUIPE(a5),d1
	bne.s	.r0
	bra.s	.c
.r0:	SORTIE
.c:	cmp.w	#-1,d4
	bne.s	.c2
	clr.w	$6641(a5)
.c2:	bsr	cand_23f78
	move.w	d0,d6			; ennemi
	move.b	$6649(a5),d3
	ext.w	d3			; n
	bne.s	.d
	tst.w	$6641(a5)
	beq.s	.c3
	move.b	d5,$C284(a5)
	bra	.fin
.c3:	st	$C284(a5)
	bra	.fin
.d:	tst.w	d6
	bne.s	.e
	cmp.w	#-1,d5
	beq.s	.e
	move.w	d5,d0
	add.w	d0,d0
	move.w	C_EQUIPE(a5,d0.w),d1
	cmp.w	C_EQUIPE(a5),d1
	bne.s	.e
	tst.w	$6641(a5)
	bne.s	.d2
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	beq.s	.e
.d2:	move.b	d5,$C284(a5)
	moveq	#0,d7
.e:	tst.w	d7
	beq.s	.fin
	moveq	#0,d2			; di
.e1:	cmp.w	d3,d2
	bge.s	.e2
	move.b	$D240(a5,d2.w),d0
	ext.w	d0
	add.w	d0,d0
	move.w	C_EQUIPE(a5,d0.w),d1
	cmp.w	C_EQUIPE(a5),d1
	bne.s	.e2
	addq.w	#1,d2
	bra.s	.e1
.e2:	move.w	d2,d0
	ext.l	d0
	divs	d3,d0
	swap	d0
	move.b	$D240(a5,d0.w),$C284(a5)
.fin:	move.b	$C284(a5),d0
	ext.w	d0
	cmp.w	d5,d0
	beq.s	.r
	cmp.w	#-1,d5
	beq.s	.g
	cmp.b	#-1,$C284(a5)
	beq.s	.g0
	move.w	d5,d0
	add.w	d0,d0
	move.w	C_EQUIPE(a5,d0.w),d1
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	C_EQUIPE(a5,d0.w),d1
	beq.s	.g
.g0:	clr.w	$6641(a5)
.g:	move.w	#-1,$6638(a5)
.r:	SORTIE

; --- pannes au hasard (0x2deda) : d0.w = si (registre de 0x6e29) ---------------------------------
pannes_2deda:
	ENTREE
	sub.w	#$2DB4,d0
	and.l	#$ffff,d0
	cmp.b	#4,(a5,d0.l)
	bge.s	.f
	move.w	#$1F4,d0
	bsr	m_hasard
	cmp.w	#2,d0
	bge.s	.f
	moveq	#2,d0
	bsr	m_hasard
	tst.w	d0
	bne.s	.u
	cmp.b	#1,$D24E(a5)		; 0x2de87 (2, 1)
	bgt.s	.nm
	bra.s	.f
.u:	cmp.w	#1,d0
	bne.s	.d
	cmp.b	#2,$D24C(a5)		; 0x2de87 (0, 2)
	bgt.s	.nm
	bra.s	.f
.d:	bsr	cls_joueur		; carburant D22C
	move.w	$10(a0),d0
	subq.w	#3,d0
	move.b	$D22C(a5),d1
	ext.w	d1
	cmp.w	d1,d0
	bge.s	.f
	subq.b	#1,$D22C(a5)
.f:	SORTIE
.nm:	NONMOD	80			; (panne et message 0x2de87)

; --- jauges ---------------------------------------------------------------------------------------
; 0x21636 : jauge d0.w a d1.w pour cent
jauge:
	ENTREE
	moveq	#-1,d5			; case de jg_image (deux par jauge, 0-7 ; sinon sans cache)
	cmp.w	#JG_N/2,d0
	bhs.s	.c
	move.w	d0,d5
	add.w	d5,d5
.c:	move.b	$BFF4(a5),d2
	ext.w	d2
	lsl.w	#7,d2
	lsl.w	#4,d0
	add.w	d0,d2
	lea	$443C(a5,d2.w),a2	; table de la jauge
	move.w	$A(a2),d4		; maximum
	muls	d4,d1
	divs	#100,d1			; si
	move.w	2(a2),d0		; x0
	move.w	d0,$A858(a5)
	cmp.w	#-$63,d0
	beq	.f
	move.w	6(a2),$A85C(a5)
	move.w	4(a2),$A85A(a5)
	move.w	8(a2),$A85E(a5)
	move.b	$E(a2),d6		; im1
	ext.w	d6
	move.b	$C(a2),d7		; im2
	ext.w	d7
	move.w	#$A854,p_desc
	clr.w	p_dclip
	move.w	2(a2),p_x
	move.w	4(a2),p_y
	move.l	$9EF8(a5),p_img
	move.w	(a2),d0			; genre
	cmp.w	#2,d0
	bge.s	.h
	cmp.w	#1,d0
	bne.s	.v
	neg.w	d1
	add.w	d4,d1
	exg	d6,d7
.v:	sub.w	d1,$A85E(a5)
	move.w	$A85E(a5),d0
	cmp.w	$A85A(a5),d0
	blt.s	.v1
	move.w	d7,p_idx
	move.w	d5,d0
	bsr	jg_image
.v1:	move.w	$A85E(a5),d0
	addq.w	#1,d0
	move.w	d0,$A85A(a5)
	move.w	8(a2),$A85E(a5)
	move.w	$A85E(a5),d0
	cmp.w	$A85A(a5),d0
	blt.s	.f
	move.w	d6,p_idx
	move.w	d5,d0
	bsr	jg_image1
	bra.s	.f
.h:	cmp.w	#3,d0
	bne.s	.h0
	neg.w	d1
	add.w	d4,d1
	exg	d6,d7
.h0:	sub.w	d1,$A85C(a5)
	move.w	$A85C(a5),d0
	cmp.w	$A858(a5),d0
	blt.s	.h1
	move.w	d7,p_idx
	move.w	d5,d0
	bsr	jg_image
.h1:	move.w	$A85C(a5),d0
	addq.w	#1,d0
	move.w	d0,$A858(a5)
	move.w	6(a2),$A85C(a5)
	move.w	$A85C(a5),d0
	cmp.w	$A858(a5),d0
	blt.s	.f
	move.w	d6,p_idx
	move.w	d5,d0
	bsr	jg_image1
.f:	SORTIE

; Images des jauges (decoupe du descripteur A854, sur l'ecran) : une image sautee si cette case
; (jauge x 2 + partie) l'a deja dessinee avec le meme descripteur (decoupe comprise), la meme
; position, la meme image, et que rien d'autre n'a ecrit dans sa decoupe depuis (jg_salir, appele
; par marquer_zone, pixel_adr et su_recopier) : memes operations de peinture sur la meme zone, memes
; points. d0.w = case (< 0 : tm_image) ; jg_image1 : partie 1.
JG_N		equ	16
JG_T		equ	24		; descripteur (12 octets), p_x/p_y, p_img, p_idx, valide, sale
jg_image1:
	tst.w	d0
	bmi	tm_image
	addq.w	#1,d0
jg_image:
	tst.w	d0
	bmi	tm_image
	cmp.w	#$A000,$A854(a5)	; (sur l'ecran seulement : marques de l'ecran)
	bne	tm_image
	lea	jg_cases,a0
	mulu.w	#JG_T,d0
	add.l	d0,a0
	lea	$A854(a5),a1
	tst.b	22(a0)
	beq.s	.d
	tst.b	23(a0)
	bne.s	.d
	move.l	(a1),d1
	cmp.l	(a0),d1
	bne.s	.d
	move.l	4(a1),d1
	cmp.l	4(a0),d1
	bne.s	.d
	move.l	8(a1),d1
	cmp.l	8(a0),d1
	bne.s	.d
	move.l	p_x,d1
	cmp.l	12(a0),d1
	bne.s	.d
	move.l	p_img,d1
	cmp.l	16(a0),d1
	bne.s	.d
	move.w	p_idx,d1
	cmp.w	20(a0),d1
	bne.s	.d
	rts				; (deja a l'ecran)
.d:	move.l	a0,jg_proprio		; (ses propres marques ne la salissent pas)
	move.l	(a1)+,(a0)+
	move.l	(a1)+,(a0)+
	move.l	(a1),(a0)+
	move.l	p_x,(a0)+
	move.l	p_img,(a0)+
	move.w	p_idx,(a0)+
	st	(a0)+
	sf	(a0)
	movem.w	$A858(a5),d0-d1		; boite des cases (x0, y0 ; puis x1, y1)
	cmp.w	jg_bx0,d0
	bge.s	.b1
	move.w	d0,jg_bx0
.b1:	cmp.w	jg_by0,d1
	bge.s	.b2
	move.w	d1,jg_by0
.b2:	movem.w	$A85C(a5),d0-d1
	cmp.w	jg_bx1,d0
	ble.s	.b3
	move.w	d0,jg_bx1
.b3:	cmp.w	jg_by1,d1
	ble.s	.b4
	move.w	d1,jg_by1
.b4:	bsr	tm_image
	clr.l	jg_proprio
	rts

; cases de jg_image toutes vides. Garde les registres.
jg_vider:
	movem.l	d0/a0,-(sp)
	lea	jg_cases,a0
	move.w	#JG_N*JG_T/2-1,d0
.z:	clr.w	(a0)+
	dbra	d0,.z
	lea	jg_cases+10,a0		; y1 des cases vides = -$8000 (jg_salir : jamais touchees)
	moveq	#JG_N-1,d0
.y:	move.w	#-$8000,(a0)
	lea	JG_T(a0),a0
	dbra	d0,.y
	clr.l	jg_proprio
	move.l	#$7FFF7FFF,jg_bx0
	move.l	#$80008000,jg_bx1
	movem.l	(sp)+,d0/a0
	rts

; zone ecrite de l'ecran (x d2 a d3, y d0 a d1, compris) : cases de jg_image qu'elle touche salies
; (sauf celle qui dessine). Garde les registres.
jg_salir:
	cmp.w	jg_by1,d0
	bgt.s	.f
	cmp.w	jg_by0,d1
	blt.s	.f
	cmp.w	jg_bx1,d2
	bgt.s	.f
	cmp.w	jg_bx0,d3
	blt.s	.f
	movem.l	d4/a0,-(sp)
	lea	jg_cases,a0
	moveq	#JG_N-1,d4
.c:	cmp.w	10(a0),d0		; (case vide : y1 = -$8000)
	bgt.s	.n
	cmp.w	6(a0),d1
	blt.s	.n
	cmp.w	8(a0),d2
	bgt.s	.n
	cmp.w	4(a0),d3
	blt.s	.n
	cmp.l	jg_proprio,a0
	beq.s	.n
	st	23(a0)
.n:	lea	JG_T(a0),a0
	dbra	d4,.c
	movem.l	(sp)+,d4/a0
.f:	rts

; 0x21e3e : carburant (jauge 0, clignotant 6), energie des canons (jauge 1)
jauges_21e3e:
	move.l	d4,-(sp)
	bsr	cls_joueur
	move.l	$BE6C(a5),d0
	muls.l	#100,d0
	move.l	$C(a0),d1
	divs.l	d1,d0
	move.w	d0,d4
	moveq	#6,d1
	bsr	cligno
	moveq	#0,d0
	move.w	d4,d1
	bsr	jauge
	moveq	#1,d0
	move.w	$BE3A(a5),d1
	bsr	jauge
	move.l	(sp)+,d4
	; (puis l'alarme)

; alarme des boucliers (campagne, fin de 0x21e3e) : voyant 3, son (8D98)
alarme:
	tst.w	$3077(a5)
	bne.s	.f
	bsr	degats_6f38
	cmp.w	#3,d0
	blt.s	.ar
	move.w	$C430(a5),d0
	add.w	$C432(a5),d0
	cmp.w	#10,d0
	bge.s	.ar
	moveq	#2,d0
	moveq	#3,d1
	bsr	cligno
	tst.l	$8D98(a5)
	beq.s	.s
	move.w	$C0B8(a5),d0
	ext.l	d0
	divs	#10,d0
	swap	d0
	tst.w	d0
	bne.s	.f
.s:	moveq	#0,d0
	tst.w	$654(a5)
	beq.s	.s0
	bsr	aff_son
.s0:	move.l	d0,$8D98(a5)
	rts
.ar:	tst.l	$8D98(a5)		; (son arrete : 0x8494)
	beq.s	.f
	clr.l	$8D98(a5)
	clr.b	$8D91(a5)
.f:	rts

; 0x6f38 : niveau des degats du joueur (0 a 3) -> d0 : moteur (C17A x 5), structure (D22C x 30 /
; [+0x10] de la classe), blindages (4 x (max - reste) / max, x 2)
degats_6f38:
	movem.l	d2-d4,-(sp)
	bsr	cls_joueur
	move.w	$C17A(a5),d4
	mulu	#5,d4
	move.b	$D22C(a5),d0
	ext.w	d0
	muls	#30,d0
	ext.l	d0
	divs	$10(a0),d0
	add.w	d0,d4
	moveq	#0,d3
	moveq	#0,d2
.k:	move.w	$5F(a0,d2.w),d1
	move.w	d1,d0
	sub.w	$C85E(a5,d2.w),d0
	lsl.w	#2,d0
	ext.l	d0
	divs	d1,d0
	add.w	d0,d3
	addq.w	#2,d2
	cmp.w	#8,d2
	blt.s	.k
	add.w	d3,d3
	add.w	d3,d4
	moveq	#0,d0
	cmp.w	#5,d4
	blt.s	.f
	moveq	#1,d0
	cmp.w	#$28,d4
	blt.s	.f
	moveq	#2,d0
	cmp.w	#$46,d4
	blt.s	.f
	moveq	#3,d0
.f:	movem.l	(sp)+,d2-d4
	rts

; v = d0.w x 100 / d1.w -> d0.w
pour_cent:
	muls	#100,d0
	divs	d1,d0
	rts

; 0x21f2b : boucliers et blindage
jauges_21f2b:
	ENTREE
	bsr	cls_joueur
	move.l	a0,a2
	move.w	$C85E(a5),d0
	move.w	$5F(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#2,d0
	bsr	jauge
	move.w	$C860(a5),d0
	move.w	$61(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#3,d0
	bsr	jauge
	move.w	$C862(a5),d0
	move.w	$65(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#4,d0
	bsr	jauge
	move.w	$C864(a5),d0
	move.w	$63(a2),d1
	bsr	pour_cent
	move.w	d0,d1
	moveq	#5,d0
	bsr	jauge
	move.w	$C430(a5),d0
	move.w	$5B(a2),d1
	bsr	pour_cent
	move.w	d0,d4
	moveq	#0,d1
	bsr	cligno
	moveq	#6,d0
	move.w	d4,d1
	bsr	jauge
	move.w	$C430(a5),d0
	move.w	#I_TAMPON,d1
	bsr	txt_itoa
	moveq	#4,d0
	move.w	#I_TAMPON,d1
	bsr	champ
	move.w	$C432(a5),d0
	move.w	$5D(a2),d1
	bsr	pour_cent
	move.w	d0,d4
	moveq	#1,d1
	bsr	cligno
	moveq	#7,d0
	move.w	d4,d1
	bsr	jauge
	move.w	$C432(a5),d0
	move.w	#I_TAMPON,d1
	bsr	txt_itoa
	moveq	#5,d0
	move.w	#I_TAMPON,d1
	bsr	champ
	SORTIE

; 0x21d42 : voyants 0 a 6, redessines au changement
voyants_21d42:
	ENTREE
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#4,d0
	swap	d0
	tst.w	d0
	bne.s	.a
	bsr	auto_21c4e
	move.b	d0,$8D92(a5)
.a:	move.b	$BFF4(a5),d5
	ext.w	d5			; classe du cockpit
	moveq	#0,d4
.i:	move.b	$8CA8(a5,d4.w),d0
	cmp.b	I_DRAP(a5,d4.w),d0
	beq.s	.n
	move.w	d5,d0
	mulu	#14,d0
	move.w	d4,d1
	add.w	d1,d1
	add.w	d1,d0
	move.w	$436A(a5,d0.w),p_x
	move.w	$43B0(a5,d0.w),p_y
	move.w	d5,d0
	mulu	#7,d0
	add.w	d4,d0
	lea	$43F6(a5),a0
	cmp.b	#1,I_DRAP(a5,d4.w)
	bne.s	.e
	lea	$4419(a5),a0
.e:	move.b	(a0,d0.w),d0
	ext.w	d0
	move.w	d0,p_idx
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.l	$9EF8(a5),p_img
	bsr	tm_image
	move.b	I_DRAP(a5,d4.w),$8CA8(a5,d4.w)
.n:	addq.w	#1,d4
	cmp.w	#7,d4
	blt	.i
	SORTIE

; 0x21c4e (0) -> d0 = 1 si le pilote automatique est permis (voyant AUTO) : pas pres du point de
; navigation (8 000), pas d'ennemi (equipe 1) a moins de 16 000 (0x21bfa, 0x2840a), pas de C362 ;
; auto_21c4e_msg (0x21c4e (1), touche A) : refus annonce en bas de l'ecran de droite (0x21b81 :
; textes 0x814, 0x821, 0x82C).
auto_21c4e:
	moveq	#0,d0
auto_21c4e_msg:
	movem.l	d4-d5/a2,-(sp)
	move.w	d0,d5			; (message)
	lea	-12(sp),sp
	moveq	#0,d0
	tst.b	NAV_N(a5)
	beq	.f
	move.b	$660D(a5),d1
	ext.w	d1
	mulu	#$19,d1
	lea	$D263(a5,d1.l),a0
	moveq	#0,d0
	bsr	F_27de1
	move.w	#$814,d4
	cmp.w	#$1F40,d0
	blt.s	.non
	moveq	#0,d4
.s:	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.sn
	cmp.w	#1,C_EQUIPE(a5,d0.w)
	bne.s	.sn
	move.w	d4,d0
	muls	#12,d0
	lea	O_POS(a5,d0.l),a0
	lea	O_POS(a5),a1
	move.l	sp,a2
	moveq	#3-1,d1
.v:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.v
	move.l	sp,a0
	move.w	#$3E80,d0
	bsr	F_8ee0
	tst.w	d0
	beq.s	.sn
	move.w	#$821,d4
	bra.s	.non
.sn:	addq.w	#1,d4
	cmp.w	#10,d4
	blt.s	.s
	move.w	#$82C,d4
	tst.w	$C362(a5)
	bne.s	.non
	moveq	#1,d0
	bra.s	.f
.non:	tst.w	d5
	beq.s	.n0
	move.w	d4,d0
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#3,d3
	bsr	msg_21b81
.n0:	moveq	#0,d0
.f:	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts

; 0x24217 : voyant 2 (missile ennemi verrouille sur le joueur)
voyant_24217:
	moveq	#0,d0
	bsr	F_45589
	tst.w	d0
	beq.s	.n
	moveq	#1,d0
	moveq	#2,d1
	bra	cligno			; (musique 0x7eeb : sans effet)
.n:	clr.b	$8D90(a5)
	rts

; --- champs de texte ------------------------------------------------------------------------------
; 0x215e6 : rectangle (d0, d1) - (d2, d3) de l'ecran rempli de p_coul (TM 11 sur une copie du
; descripteur), s'il n'est pas vide
rect_215e6:
	cmp.w	d2,d0
	bgt.s	.f
	cmp.w	d3,d1
	bgt.s	.f
	movem.w	d0-d3,p_clip
	move.w	#1,p_dclip
	bsr	tm_remplir
	clr.w	p_dclip
.f:	rts

; 0x21889 : champ d0.w (table 8D48 + 8 champ : contexte, x, y, fin du precedent ; x = -0x63 :
; absent), chaine du DGROUP d1.w : texte, puis fond (2E16) jusqu'a la fin du precedent
champ:
	ENTREE
	lsl.w	#3,d0
	lea	$8D48(a5,d0.w),a4	; table du champ
	cmp.w	#-$63,2(a4)
	beq.s	.f
	move.w	d1,d4
	move.w	(a4),TX_CTX(a5)
	moveq	#0,d0
	move.w	(a4),d0
	lea	(a5,d0.l),a3		; contexte
	move.w	2(a4),2(a3)
	move.w	4(a4),4(a3)
	move.w	d4,d0
	bsr	ch_ds
	bsr	txt_printf
	bsr	tx_ctx
	bsr	tx_haut
	move.w	4(a4),d1		; y
	move.w	d1,d3
	add.w	d0,d3
	subq.w	#1,d3
	move.w	2(a3),d0
	move.w	6(a4),d2
	move.w	#C_ECRAN,p_desc
	moveq	#0,d5
	move.b	$2E16(a5),d5
	move.w	d5,p_coul
	bsr	rect_215e6
	move.w	2(a3),6(a4)
.f:	SORTIE

; 0x21838 : champ d0.w sur le contexte d1.w (position courante, fin 0)
champ_21838:
	lsl.w	#3,d0
	lea	$8D48(a5,d0.w),a0
	move.w	d1,(a0)
	and.l	#$ffff,d1
	lea	(a5,d1.l),a1
	move.w	2(a1),2(a0)
	move.w	4(a1),4(a0)
	clr.w	6(a0)
	rts

; 0x221fa : vitesses (consigne B9F6 >> 8 x 10 : champ 2 ; reelle |CAE2| x 10 : champ 3)
vitesses_221fa:
	move.w	#$9EC4,TX_CTX(a5)
	move.l	$B9F6(a5),d0
	asr.l	#8,d0
	muls	#10,d0
	move.w	#I_TAMPON,d1
	bsr	txt_itoa
	moveq	#2,d0
	move.w	#I_TAMPON,d1
	bsr	champ
	lea	$CAE2(a5),a0
	bsr	m_long
	move.l	#$A00,d1
	bsr	m_fmul
	asr.l	#8,d0
	move.w	#I_TAMPON,d1
	bsr	txt_itoa
	moveq	#3,d0
	move.w	#I_TAMPON,d1
	bra	champ

; --- radar (0x231de) ------------------------------------------------------------------------------
; point (d1, d2) de l'ecran a la couleur d0.w
point_ecran:
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.w	d1,p_x
	move.w	d2,p_y
	move.w	d0,p_coul
	bra	tm_point

; 0x23013 : points du radar effaces (couleur sauvee rendue), marque du point de navigation rendue
radar_23013:
	move.l	d4,-(sp)
	move.w	$77B(a5),d4
	cmp.w	#-1,d4
	beq.s	.a
	add.w	d4,d4
	move.w	I_PX(a5,d4.w),d1
	move.w	I_PY(a5,d4.w),d2
	move.w	I_SOUS(a5,d4.w),d0
	bsr	point_ecran
	clr.w	I_PX(a5,d4.w)
.a:	tst.w	$8CDC(a5)		; marque du point de navigation rendue
	beq.s	.b
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.w	$8CDC(a5),p_x
	move.w	$8CF2(a5),p_y
	move.l	$A84C(a5),p_img
	move.w	#2,p_idx
	move.l	$8CBE(a5),p_buf
	move.w	#1,p_rest
	bsr	tm_sauver
	clr.w	p_rest
	clr.w	$8CDC(a5)
.b:	moveq	#18,d4
.i:	tst.w	I_PX(a5,d4.w)
	beq.s	.n
	move.w	I_PX(a5,d4.w),d1
	move.w	I_PY(a5,d4.w),d2
	move.w	I_SOUS(a5,d4.w),d0
	bsr	point_ecran
	clr.w	I_PX(a5,d4.w)
.n:	subq.w	#2,d4
	bgt.s	.i
	move.w	#-1,$77B(a5)
	move.l	(sp)+,d4
	rts

; 0x2314b : couleur du point de l'objet d0.w -> d0.w, ou -1 (pas de point)
radar_couleur:
	move.w	d0,d1
	add.w	d1,d1
	move.w	I_TYPE(a5,d1.w),d2
	cmp.w	#$B,d2
	blt.s	.non
	move.w	C_EQUIPE(a5,d1.w),d3
	cmp.w	#$C,d2
	bne.s	.d
	move.w	#$2E1A,a0
	cmp.w	#1,d3
	beq.s	.o
	move.w	#$2E18,a0
	tst.w	d3
	beq.s	.o
	move.w	#$2E1C,a0
	bra.s	.o
.d:	cmp.w	#$D,d2
	bne.s	.m
	move.w	#$2E1D,a0
	cmp.w	#1,d3
	beq.s	.o
	move.w	#$2E17,a0
	cmp.w	#8,I_CLASSE(a5,d1.w)
	beq.s	.o
	move.w	#$2E1F,a0
	bra.s	.o
.m:	tst.b	$C284(a5,d0.w)
	bne.s	.non
	move.w	#$2E19,a0
.o:	moveq	#0,d0
	move.b	(a5,a0.w),d0
	rts
.non:	moveq	#-1,d0
	rts

; 0x231de : radar
radar_231de:
	ENTREE
	bsr	radar_23013
	move.b	$C284(a5),d0
	ext.w	d0
	move.w	d0,$77B(a5)
	cmp.w	#-1,d0
	beq.s	.a
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	bge.s	.a
	move.w	#-1,$77B(a5)
.a:	moveq	#1,d4
.i:	move.w	d4,d0
	bsr	radar_couleur
	tst.w	d0
	bmi	.n
	move.w	d0,d7			; couleur
	move.w	d4,d0
	muls	#12,d0
	lea	$CE9A(a5,d0.l),a0
	bsr	p_spherique		; d0 = L, d1 = az, d2 = el
	tst.l	d0
	beq	.nm
	cmp.l	#$EA6000,d0
	bge	.n
	move.w	d4,d0
	bsr	point_22ed7
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.w	d1,p_x
	move.w	d2,p_y
	bsr	tm_lire_point
	move.w	d4,d1
	add.w	d1,d1
	move.w	d0,I_SOUS(a5,d1.w)
	cmp.w	$77B(a5),d4
	beq.s	.n
	move.w	$8CBA(a5),d1
	move.w	$8CBC(a5),d2
	move.w	d7,d0
	bsr	point_ecran
.n:	addq.w	#1,d4
	cmp.w	#9,d4
	ble	.i
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0			; point de navigation choisi : image 2 de [A84C]
	bne.s	.cb
	moveq	#1,d0
	bsr	F_230d2
	tst.l	d0
	beq	.nm2
	moveq	#10,d0
	bsr	point_22ed7
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	move.w	$8CBA(a5),p_x
	move.w	$8CBC(a5),p_y
	move.l	$A84C(a5),p_img
	move.w	#2,p_idx
	move.l	$8CBE(a5),p_buf
	clr.w	p_rest
	bsr	tm_sauver
	bsr	tm_image
.cb:	move.w	$77B(a5),d4
	cmp.w	#-1,d4
	beq.s	.f
	move.w	d4,d0
	bsr	radar_couleur
	tst.w	d0
	bmi.s	.f
	move.w	$C0B8(a5),d1
	btst	#0,d1
	bne.s	.c
	moveq	#0,d0
	move.b	$2E16(a5),d0
.c:	add.w	d4,d4
	move.w	I_PX(a5,d4.w),d1
	move.w	I_PY(a5,d4.w),d2
	bsr	point_ecran
.f:	SORTIE
.nm:	NONMOD	84			; (objet sur la camera)
.nm2:	NONMOD	85			; (point de navigation sur la camera)

; 0x22ed7 : point du radar de l'objet d0.w (10 : point de navigation) pour l'azimut d1.w et
; l'elevation d2.w : x = az / 4 (|az| < 45) ou az / 6, y = -el / 3, + centre, bornes (475C + 12
; cockpit) -> d1, d2 ; 8CBA, 8CBC, PX / PY de l'objet
point_22ed7:
	movem.l	d0/a2,-(sp)
	move.b	$BFF4(a5),d3
	ext.w	d3
	mulu	#12,d3
	lea	$475C(a5,d3.w),a2
	move.w	d1,d0
	bpl.s	.p
	neg.w	d0
.p:	ext.l	d1
	cmp.w	#$2D,d0
	bge.s	.q6
	divs	#4,d1
	bra.s	.q
.q6:	divs	#6,d1
.q:	add.w	(a2),d1			; x
	neg.w	d2
	ext.l	d2
	divs	#3,d2
	add.w	2(a2),d2		; y
	cmp.w	8(a2),d1
	ble.s	.x1
	move.w	8(a2),d1
.x1:	cmp.w	4(a2),d1
	bge.s	.x2
	move.w	4(a2),d1
.x2:	cmp.w	$A(a2),d2
	ble.s	.y1
	move.w	$A(a2),d2
.y1:	cmp.w	6(a2),d2
	bge.s	.y2
	move.w	6(a2),d2
.y2:	move.w	d1,$8CBA(a5)
	move.w	d2,$8CBC(a5)
	move.l	(sp)+,d0
	add.w	d0,d0
	move.w	d1,I_PX(a5,d0.w)
	move.w	d2,I_PY(a5,d0.w)
	move.l	(sp)+,a2
	rts

; --- ecrans de gauche et de droite (0x24a1f) ---------------------------------------------------------
; 0x2211a : ecran d0.w efface (2E16) ; mode retenu en CA46 + 2 i
ecran_2211a:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_22029
	tst.w	d0
	beq.s	.nm
	move.w	#$9F36,p_desc
	tst.w	d4
	beq.s	.a
	move.w	#$9F4A,p_desc
.a:	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	move.w	d4,d0
	bsr	F_22029
	add.w	d4,d4
	move.w	d0,$CA46(a5,d4.w)
	move.l	(sp)+,d4
	rts
.nm:	NONMOD	86			; (ecran eteint 0x23f12)

; 0x22178 : d0.w = ecran -> d0 = 1 si son mode a change (efface)
ecran_22178:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_22029
	move.w	d4,d1
	add.w	d1,d1
	cmp.w	$CA46(a5,d1.w),d0
	beq.s	.n
	move.w	d4,d0
	bsr	ecran_2211a
	moveq	#1,d0
	bra.s	.f
.n:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; image p_img / d0.w a l'ecran desc p_desc en (d1, d2)
image_en:
	move.w	d0,p_idx
	move.w	d1,p_x
	move.w	d2,p_y
	bra	tm_image

; 0x25480 : ecran de droite, mode 3 (cible)
cible_25480:
	ENTREE
	move.w	#$A70,d0		; (0x7597 : paragraphe vide, centre)
	move.w	#$9F24,d1
	move.w	$9F4E(a5),d2
	move.w	$9F50(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	lea	txt_args,a1
	tst.w	$6641(a5)
	beq.s	.a
	moveq	#0,d0
	move.b	$2E1A(a5),d0
	move.l	d0,(a1)+
	move.l	#$A78,(a1)+
	move.b	$2E22(a5),d0
	move.l	d0,(a1)+
	move.w	#$A71,d0
	bra.s	.b
.a:	moveq	#0,d0
	move.b	$2E22(a5),d0
	move.l	d0,(a1)+
	move.l	#$A8E,(a1)+
	move.w	#$A89,d0
.b:	bsr	ch_ds
	bsr	txt_printf
	move.b	$C284(a5),d4
	ext.w	d4			; c
	cmp.w	#-1,d4
	beq.s	.c
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.c0
	cmp.w	#9,I_ETAT(a5,d0.w)
	bne.s	.c
.c0:	st	$C284(a5)
	moveq	#-1,d4
.c:	move.b	d4,$663C(a5)
	move.w	#$AA0,d0
	bsr	ch_ds
	bsr	txt_printf
	cmp.w	#-1,d4
	bne.s	.d
	move.w	#$AA9,d0
	bsr	ch_ds
	bsr	txt_printf
	bra	.f
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	I_CLASSE(a5,d0.w),d0
	mulu	#$6F,d0
	lea	$49DC(a5,d0.l),a2	; di
	move.b	$D1A2(a5,d4.w),d0
	ext.w	d0
	lea	txt_args,a1
	tst.w	d0
	bmi.s	.n3
	cmp.w	#7,d0
	bgt.s	.n2
	add.w	d0,d0
	move.w	$98CA(a5,d0.w),d1
	add.w	#$E,d1
	move.l	d1,(a1)
	and.l	#$ffff,(a1)
	move.w	#$AAF,d0
	bra.s	.n4
.n2:	cmp.w	#9,d0
	blt.s	.n3
	cmp.w	#12,d0
	bgt.s	.n3
	add.w	d0,d0
	moveq	#0,d1
	move.w	$ACF(a5,d0.w),d1
	move.l	d1,(a1)
	move.w	#$AB3,d0
	bra.s	.n4
.n3:	moveq	#0,d1
	move.w	(a2),d1
	move.l	d1,(a1)
	move.w	#$AB7,d0
.n4:	bsr	ch_ds
	bsr	txt_printf
	move.w	#$ABB,d0
	bsr	ch_ds
	bsr	txt_printf
	moveq	#1,d0
	move.w	#$9F24,d1
	bsr	champ_21838
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	bne.s	.e
	st	$663C(a5)
	bra	.f
.e:	move.w	$9F4E(a5),d5
	add.w	#$25,d5			; x
	move.w	$9F50(a5),d6
	add.w	#$26,d6			; y
	move.w	d4,d0
	lsl.w	#2,d0
	move.w	$C432(a5,d0.w),d0
	muls	#6,d0
	divs	$5D(a2),d0
	cmp.w	#3,d0
	ble.s	.k1
	moveq	#3,d0
.k1:	neg.w	d0
	addq.w	#3,d0
	add.w	d0,d0
	cmp.w	#6,d0
	bge.s	.k2
	move.w	#$9F4A,p_desc
	clr.w	p_dclip
	move.l	$A99E(a5),p_img
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
.k2:	moveq	#0,d7			; 4 parties
.pa:	move.w	d7,d0
	lsl.w	#3,d0
	move.w	$A50(a5,d0.w),d1
	add.w	d5,d1
	move.w	d1,p_clip
	move.w	$A52(a5,d0.w),d1
	add.w	d6,d1
	move.w	d1,p_clip+2
	move.w	$A54(a5,d0.w),d1
	add.w	d5,d1
	move.w	d1,p_clip+4
	move.w	$A56(a5,d0.w),d1
	add.w	d6,d1
	move.w	d1,p_clip+6
	move.w	d4,d0
	lsl.w	#3,d0
	move.w	d7,d1
	add.w	d1,d1
	add.w	d1,d0
	move.w	$C85E(a5,d0.w),d0
	move.w	d7,d1
	add.w	d1,d1
	move.w	$5F(a2,d1.w),d1
	asr.w	#1,d1
	moveq	#1,d2			; plein si la protection n'est pas au-dessus de la moitie
	cmp.w	d1,d0
	ble.s	.pl
	moveq	#0,d2
.pl:	move.w	#$9F4A,p_desc
	move.w	#1,p_dclip
	move.l	$6B(a2),p_img
	move.w	d2,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
	clr.w	p_dclip
	addq.w	#1,d7
	cmp.w	#4,d7
	blt	.pa
	move.w	#$9F4A,p_desc
	move.l	$6B(a2),p_img
	moveq	#2,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
	move.w	d4,d0
	lsl.w	#2,d0
	move.w	$C430(a5,d0.w),d0
	muls	#6,d0
	divs	$5B(a2),d0
	cmp.w	#3,d0
	ble.s	.k3
	moveq	#3,d0
.k3:	neg.w	d0
	addq.w	#3,d0
	add.w	d0,d0
	cmp.w	#6,d0
	bge.s	.f
	addq.w	#1,d0
	move.w	#$9F4A,p_desc
	move.l	$A99E(a5),p_img
	move.w	d5,d1
	move.w	d6,d2
	bsr	image_en
.f:	SORTIE

; strcpy dans le DGROUP : d0.w = destination, d1.w = source
strcpy_ds:
	and.l	#$ffff,d0
	and.l	#$ffff,d1
	lea	(a5,d0.l),a0
	lea	(a5,d1.l),a1
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	rts

; 0x2575d : ecran de droite, mode 3, a chaque tour
cible_2575d:
	ENTREE
	move.b	$C284(a5),d4
	ext.w	d4
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#9,I_ETAT(a5,d0.w)
	beq	.nm
	cmp.w	#-1,d4
	beq.s	.a
	cmp.w	#$C,I_TYPE(a5,d0.w)
	bge.s	.a
	st	$C284(a5)
	moveq	#-1,d4
.a:	move.b	$663C(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	bne.s	.r
	move.w	$C752(a5),d0
	ext.l	d0
	divs	#8,d0
	swap	d0
	tst.w	d0
	bne.s	.b
.r:	moveq	#1,d0
	bsr	ecran_2211a
	bsr	cible_25480
.b:	cmp.w	#-1,d4
	beq	.f
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#-$7fff,V_X(a5,d0.w)
	beq.s	.loin
	move.w	I_PROF(a5,d0.w),d0
	cmp.w	#$7530,d0
	bls.s	.nb
	move.w	#I_TAMPON,d0
	move.w	#$AC5,d1
	bsr	strcpy_ds
	bra.s	.ch
.nb:	move.w	#I_TAMPON,d1
	bsr	txt_itoa
	lea	I_TAMPON(a5),a0
	moveq	#0,d0
.l:	tst.b	(a0,d0.w)
	beq.s	.l2
	addq.w	#1,d0
	bra.s	.l
.l2:	add.w	#I_TAMPON,d0
	move.w	#$ACD,d1
	bsr	strcpy_ds
	bra.s	.ch
.loin:	move.w	#I_TAMPON,d0
	move.w	#$AD0,d1
	bsr	strcpy_ds
.ch:	moveq	#1,d0
	move.w	#I_TAMPON,d1
	bsr	champ
	tst.w	$6638(a5)
	bne.s	.v
	cmp.w	#1,$663F(a5)
	bne.s	.f
	clr.w	$663F(a5)
	bra.s	.f
.v:	tst.w	$6636(a5)
	beq.s	.f
	move.w	#$9F4A,p_desc
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_coul
	move.w	$9F4E(a5),d0
	move.w	$9F54(a5),d1
	subq.w	#6,d1
	move.w	$9F52(a5),d2
	move.w	$9F54(a5),d3
	bsr	rect_215e6
	clr.w	$6636(a5)
.f:	SORTIE
.nm:	NONMOD	87			; (cible detruite 0x221a9)

; 0x225d3 : ecran de gauche, mode 1 (armes)
armes_225d3:
	ENTREE
	moveq	#0,d0
	bsr	ecran_2211a
	move.w	#$83F,d0
	move.w	#$9F02,d1
	move.w	$9F3A(a5),d2
	move.w	$9F3C(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	move.w	#$9F36,p_desc
	clr.w	p_dclip
	move.w	$9F3A(a5),d0
	addq.w	#2,d0
	move.w	d0,p_x
	move.w	$9F3C(a5),d0
	addq.w	#5,d0
	move.w	d0,p_y
	move.w	d0,p_y2
	move.w	$9F3E(a5),d0
	subq.w	#2,d0
	move.w	d0,p_x2
	moveq	#0,d0
	move.b	$2E1C(a5),d0
	move.w	d0,p_coul
	bsr	tm_ligne
	lea	txt_args,a1
	move.w	#$770,d1
	move.w	$6632(a5),d0
	cmp.w	#-1,d0
	beq.s	.a
	muls	#5,d0
	move.w	$C473(a5,d0.l),d0
	mulu	#$6F,d0
	move.w	$49DC(a5,d0.l),d1
.a:	and.l	#$ffff,d1
	move.l	d1,(a1)
	move.w	#$858,d0
	bsr	ch_ds
	bsr	txt_printf
	lea	txt_args,a1
	move.w	$6630(a5),d0
	move.w	#$770,d1
	cmp.w	#-1,d0
	beq.s	.b
	move.w	#$84E,d1
	cmp.w	#$80,d0
	beq.s	.b
	mulu	#$6F,d0
	move.w	$49DC(a5,d0.l),d1
.b:	and.l	#$ffff,d1
	move.l	d1,(a1)
	move.w	#$864,d0
	bsr	ch_ds
	bsr	txt_printf
	move.b	$BFF4(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.w	$9F3A(a5),d1
	add.w	$64CE(a5,d0.w),d1
	move.w	d1,$8DE6(a5)
	move.w	$9F3C(a5),d1
	add.w	$64D0(a5,d0.w),d1
	move.w	d1,$8DE8(a5)
	move.w	#$9F36,p_desc
	move.l	$A864(a5),p_img
	moveq	#0,d0
	move.w	$8DE6(a5),d1
	move.w	$8DE8(a5),d2
	bsr	image_en
	lea	$C473(a5),a2		; armes du joueur
	moveq	#0,d4
.w:	move.b	$C472(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	ble.s	.f
	move.w	(a2),d0			; type
	sub.w	#$18,d0
	add.w	d0,d0
	move.b	4(a2),d1
	ext.w	d1
	add.w	d1,d0
	addq.w	#1,d0			; image
	move.w	2(a2),d3		; emplacement
	lsl.w	#2,d3
	move.w	$8DE6(a5),d1
	add.w	$6452(a5,d3.w),d1
	move.w	$8DE8(a5),d2
	add.w	$6454(a5,d3.w),d2
	move.w	#$9F36,p_desc
	move.l	$A864(a5),p_img
	bsr	image_en
	addq.w	#1,d4
	addq.l	#5,a2
	bra.s	.w
.f:	SORTIE

; 0x24a1f : ecrans du cockpit (0 : gauche, contexte 9F02 ; 1 : droite, 9F24)
ecrans_24a1f:
	move.w	#$9F02,TX_CTX(a5)
	moveq	#0,d0
	bsr	ecran_22178
	move.l	d0,-(sp)
	moveq	#0,d0
	bsr	F_22029
	move.l	(sp)+,d1
	cmp.w	#1,d0
	bne.s	.a
	tst.w	d1
	beq.s	.b
	bsr	armes_225d3
	bra.s	.b
.a:	tst.w	d0
	beq	.nm0
	cmp.w	#2,d0
	beq	.nm0
	cmp.w	#8,d0
	beq	.nm0
.b:	moveq	#0,d0
	bsr	F_22029
	tst.w	d0
	bne.s	.c
	clr.l	$8D2B(a5)
	bra.s	.d
.c:	lea	$8D20(a5),a0
	bsr	msg_21b55
.d:	move.w	#$9F24,TX_CTX(a5)
	moveq	#1,d0
	bsr	ecran_22178
	move.l	d0,-(sp)
	moveq	#1,d0
	bsr	F_22029
	move.l	(sp)+,d1
	cmp.w	#3,d0
	bne.s	.e
	tst.w	d1
	beq.s	.e1
	bsr	cible_25480
	bra.s	.g
.e1:	bsr	cible_2575d
	bra.s	.g
.e:	tst.w	d0
	beq	.nm1
	cmp.w	#5,d0
	bne.s	.e5
	tst.w	d1
	beq.s	.e6
	bsr	nav_2288d
	bra.s	.g
.e6:	bsr	nav_22e95
	bra.s	.g
.e5:	cmp.w	#4,d0			; the radio (radio.i)
	bne.s	.e7
	tst.w	d1
	beq.s	.e8
	bsr	rd_25e36
	bra.s	.g
.e8:	bsr	rd_25dc4
	bra.s	.g
.e7:	cmp.w	#6,d0
	beq	.nm1
.g:	moveq	#1,d0
	bsr	F_22029
	tst.w	d0
	beq.s	.h
	cmp.w	#6,d0
	bne.s	.h2
.h:	clr.l	$8D3A(a5)
	bra.s	.i
.h2:	lea	$8D2F(a5),a0
	bsr	msg_21b55
.i:	tst.w	$3077(a5)
	beq.s	.f
	tst.l	$A88C(a5)
	bne.s	.nm2
.f:	rts
.nm2:	NONMOD	91
.nm0:	NONMOD	88			; (ecran 0 : mode 0, 2 ou 8)
.nm1:	NONMOD	89			; (ecran 1 : mode 0 ou 6)

; --- curseur des messages, divers -------------------------------------------------------------------
; 0x2472c
messages_2472c:
	cmp.w	#$7FFF,$767(a5)
	bne.s	.a
	clr.w	$767(a5)
.a:	cmp.w	#8,$767(a5)
	blt.s	.b
	tst.l	$763(a5)
	bne.s	.nm
	rts
.b:	tst.w	$767(a5)
	bne.s	.c
	bsr	aff_son
.c:	addq.w	#1,$767(a5)
	cmp.w	#3,$767(a5)
	beq.s	.nm2
	cmp.w	#8,$767(a5)
	bge.s	.f
	tst.l	$763(a5)
	beq.s	.f
	tst.l	$75F(a5)
	beq.s	.f
	bsr	curseur_msg_params
	clr.w	p_rest
	bsr	tm_sauver
	bsr	tm_image
	st	$712(a5)
.f:	rts
.nm:	NONMOD	92			; (memoire du curseur rendue)
.nm2:	NONMOD	93			; (curseur des messages 0x24660)

; 0x224e6 : arme qui part sur l'ecran des armes (76D : image dans [A864])
arme_224e6:
	cmp.b	#-1,$76D(a5)
	beq	.f
	moveq	#0,d1			; voir
	tst.w	$6624(a5)
	bne.s	.v
	moveq	#0,d0
	bsr	F_22029
	cmp.w	#1,d0
	bne.s	.v
	moveq	#1,d1
.v:	move.w	d1,-(sp)
	move.w	#$9F36,p_desc
	clr.w	p_dclip
	move.w	$8CC2(a5),p_x
	move.w	$8CC4(a5),p_y
	move.l	$A864(a5),p_img
	move.b	$76D(a5),d0
	ext.w	d0
	move.w	d0,p_idx
	move.l	$769(a5),d0		; (769 et 76B : mots du DGROUP)
	swap	d0
	move.l	d0,p_buf
	tst.b	$76F(a5)
	beq.s	.a
	move.w	#1,p_rest
	bsr	tm_sauver
	clr.w	p_rest
.a:	move.w	$9F3C(a5),d0
	sub.w	#10,d0
	cmp.w	$8CC4(a5),d0
	bge.s	.fin
	move.w	$8CC4(a5),d0
	cmp.w	$9F40(a5),d0
	bge.s	.fin
	move.b	$76E(a5),d0
	ext.w	d0
	cmp.w	#$21,$8D9E(a5)
	beq.s	.b
	neg.w	d0
.b:	add.w	d0,$8CC4(a5)
	addq.b	#1,$76E(a5)
	tst.w	(sp)
	beq.s	.c
	move.w	$8CC4(a5),p_y
	bsr	tm_sauver
	bsr	tm_image
.c:	move.w	(sp)+,d0
	move.b	d0,$76F(a5)
	rts
.fin:	addq.l	#2,sp
	st	$76D(a5)
.f:	rts

; 0x24bba : instruments, a chaque tour de la boucle du vol (0x6ee3)
aff_24bba:
	bsr	cible_240b1
	move.w	si_6e29,d0
	bsr	pannes_2deda
	move.b	NAV_N(a5),d1		; un point de navigation par tour (C0B8 modulo leur nombre)
	ext.w	d1
	beq.s	.n0
	move.w	$C0B8(a5),d0
	ext.l	d0
	divs	d1,d0
	swap	d0
	bsr	nav_22d87
.n0:	tst.w	$6624(a5)
	bne.s	.a
	bsr	aff_23dcc		; (0x246e6)
	bsr	jauges_21e3e
	bsr	voyant_24217
	bsr	radar_231de
	bsr	vitesses_221fa
	bsr	ecrans_24a1f
	tst.l	$A88C(a5)		; (0x243cc)
	bne.s	.nm2
	bsr	jauges_21f2b
	bsr	voyants_21d42
	bsr	messages_2472c
	tst.w	$AC(a5)			; (0x2449b : campagne)
	bne.s	.a
	tst.w	$3077(a5)
	bne.s	.a
	bsr	com_2449b
.a:	bsr	arme_224e6
	bra	fin_249ea
.nm2:	NONMOD	95

; Tour sans image (aff_sauter : rattrapage de VOL.PRG) : de 0x24bba, ce qui change l'etat du jeu
; seulement (monde.py, instruments.F_24bba_logique) : cible, pannes, points de navigation, et en vue
; du cockpit : alarme, distance du radar (0x230d2), suivi du point choisi (ecran de droite deja en
; mode 5), voyant AUTO, communications ; fin de mission.
aff_24bba_logique:
	bsr	cible_240b1
	move.w	si_6e29,d0
	bsr	pannes_2deda
	move.b	NAV_N(a5),d1
	ext.w	d1
	beq.s	.n0
	move.w	$C0B8(a5),d0
	ext.l	d0
	divs	d1,d0
	swap	d0
	bsr	nav_22d87
.n0:	tst.w	$6624(a5)
	bne	.a
	bsr	alarme
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#5,d0
	bne.s	.b
	moveq	#1,d0
	bsr	F_230d2
	cmp.w	#5,$CA48(a5)
	bne.s	.b
	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22e38
	tst.w	d0
	beq.s	.b0
	bsr	nav_22a5f
	clr.w	$CA48(a5)
	bra.s	.b
.b0:	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22d87
.b:	moveq	#1,d0			; (the radio's menu refreshed)
	bsr	F_22029
	cmp.w	#4,d0
	bne.s	.b1
	cmp.w	#4,$CA48(a5)
	bne.s	.b1
	bsr	rd_25dc4
.b1:	move.w	$C752(a5),d0
	ext.l	d0
	divs	#4,d0
	swap	d0
	tst.w	d0
	bne.s	.c
	bsr	auto_21c4e
	move.b	d0,$8D92(a5)
.c:	tst.w	$AC(a5)
	bne.s	.a
	tst.w	$3077(a5)
	bne.s	.a
	bsr	com_2449b
.a:	bra	fin_249ea

; --- points de navigation (0x22d87 : un par tour) -----------------------------------------------
; d0.w = n : position (0x22b25), vu a moins de 16 000 si son vaisseau est a l'ecran (0x22d18 : bit
; 4 de D25E), arrivee (0x22d4f : 6 000 pour un vaisseau de type 3 ou 4, sinon 1 500 ; non modelisee)
nav_22d87:
	ENTREE_L 12
	move.w	d0,d4			; n
	bsr	F_22b25
	move.w	d0,d5			; j (1, 0 ou -1 : rendu de 0x460dc, pris pour un objet)
	move.w	d4,d6
	mulu	#$19,d6
	move.b	$D25E(a5,d6.l),d0
	and.b	#5,d0
	cmp.b	#5,d0
	bne.s	.a
	move.b	$660D(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	bne	.f
.a:	lea	$D263(a5,d6.l),a0
	lea	O_POS(a5),a1
	lea	-12(a6),a2
	moveq	#3-1,d1
.v:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.v
	lea	-12(a6),a0
	bsr	m_long
	bsr	en_mot
	move.w	d0,d7			; d
	btst	#2,$D25E(a5,d6.l)
	bne.s	.b
	cmp.w	#$3E80,d7
	bge.s	.b
	cmp.w	#-1,d5
	beq.s	.vu
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#SANS_ECRAN,O_ECRAN_X(a5,d0.w)
	beq.s	.b
.vu:	or.b	#4,$D25E(a5,d6.l)
.b:	move.w	$D25B(a5,d6.l),d0	; vaisseau (types 1 a 4 : 0x22fc2) ?
	beq.s	.w
	cmp.w	#4,d0
	bhi.s	.w
	cmp.w	#-1,d5
	beq.s	.f
	bra.s	.arr
.w:	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	muls	#$4D,d0
	cmp.b	#1,$689A(a5,d0.l)
	blt.s	.f
.arr:	move.w	#$5DC,d0
	move.w	$D25B(a5,d6.l),d1
	cmp.w	#3,d1
	beq.s	.g
	cmp.w	#4,d1
	bne.s	.h
.g:	move.w	#$1770,d0
.h:	cmp.w	d7,d0
	ble.s	.f
	move.w	d4,d0
	moveq	#0,d1
	bsr	nav_22bb7
.f:	SORTIE_L

; 0x22b64 -> d0 : un vaisseau 0-9 en vol (type >= 12) en mode 10 (AE4C) dont le point (C8AE) n'est
; pas au-dela du point courant de la liste (C684) ; 0x22b9c : ou le joueur en mode 1
nav_22b9c:
	cmp.w	#1,$AE4C(a5)
	beq.s	.o
	moveq	#0,d1
	moveq	#0,d0
.l:	cmp.w	#$C,I_TYPE(a5,d1.w)
	blt.s	.n
	cmp.w	#$A,$AE4C(a5,d1.w)
	bne.s	.n
	move.w	d1,d0
	lsr.w	#1,d0
	move.b	$C8AE(a5,d0.w),d0
	cmp.b	$C684(a5),d0
	ble.s	.o
.n:	addq.w	#2,d1
	cmp.w	#20,d1
	blt.s	.l
	moveq	#0,d0
	rts
.o:	moveq	#1,d0
	rts

; 0x22a5f -> d0 : point suivant de la liste (C684 + 1) ; apres trois tours de liste sans point
; valable : retour au premier (C684 = 0, 660D = C462) ; 1 si un point a ete trouve
nav_22a5f:
	move.l	d4,-(sp)
	moveq	#0,d4
.l:	cmp.w	#3,d4
	bge.s	.t
	move.b	$C684(a5),d0
	ext.w	d0
	addq.w	#1,d0
	bsr	F_229d5
	tst.w	d0
	bne.s	.t
	tst.b	$C684(a5)
	bne.s	.l
	addq.w	#1,d4
	bra.s	.l
.t:	moveq	#1,d0
	cmp.w	#3,d4
	blt.s	.f
	clr.b	$C684(a5)
	move.b	$C462(a5),$660D(a5)
	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts

; 0x22ab4 : objectif atteint : premier point de la liste (C462) ni a sauter ni deja visite ; au bout
; de la liste : le premier, puis le suivant valable (0x22a5f) ; ecran de droite a redessiner
nav_22ab4:
	moveq	#0,d0
	bsr	F_229d5
.l:	move.b	$C684(a5),d0
	ext.w	d0
	bsr	F_229d5
	tst.w	d0
	beq.s	.s
	move.b	$C684(a5),d0
	ext.w	d0
	move.b	$C462(a5,d0.w),d0
	ext.w	d0
	mulu	#$19,d0
	btst	#0,$D25E(a5,d0.l)
	beq.s	.b
.s:	addq.b	#1,$C684(a5)
	bsr.s	.fin
	bne.s	.l
.b:	bsr.s	.fin
	bne.s	.r
	moveq	#0,d0
	bsr	F_229d5
	bsr	nav_22a5f
.r:	clr.w	$CA48(a5)		; (0x221a9 (1))
	rts
.fin:	move.b	$C684(a5),d0		; -> Z : au bout de la liste
	cmp.b	NAV_N(a5),d0
	bge.s	.z
	ext.w	d0
	cmp.b	#-1,$C462(a5,d0.w)
	beq.s	.z
	moveq	#1,d0
	rts
.z:	moveq	#0,d0
	rts

; 0x22bb7 : d0.w = n, d1.w = force : arrivee au point n. Point choisi (660D) : "Objective Reached"
; (ou "Already Visited"), objectif suivant (0x22ab4) ; sauf si un vaisseau du groupe (D3E6) attend
; (0x22b9c) et que le point en a un autre : "Wait for <classe>" (type 1 : rien si son vaisseau
; 0x6EA6 est en etat 1). Point d'un autre type que 1, pas choisi ou atteint : visite (bit 1 de
; D25E) ; message radio 6 de son vaisseau s'il est du groupe et pas encore visite.
nav_22bb7:
	ENTREE
	move.w	d0,d4			; n
	move.w	d1,a4			; force
	move.w	d4,d6
	mulu	#$19,d6			; r
	move.w	$D3E6(a5),d0
	bsr	F_45353
	move.w	d0,d5			; di
	moveq	#0,d7			; (bit 0 : autre ; bit 1 : suite)
	move.b	$660D(a5),d0
	ext.w	d0
	cmp.w	d4,d0
	beq.s	.choisi
	moveq	#1,d7
	bra	.v
.choisi:
	tst.w	a4
	bne.s	.msg
	bsr	nav_22b9c
	tst.w	d0
	beq.s	.msg
	cmp.w	#-1,d5
	beq.s	.msg
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	cmp.w	$D3E6(a5),d0
	bne.s	.att
.msg:	move.w	#$8F6,d0		; Objective Reached
	btst	#0,$D25E(a5,d6.l)
	beq.s	.m1
	move.w	#$8E6,d0		; Already Visited
.m1:	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#4,d3
	bsr	msg_21bac
	moveq	#3,d7
	bra.s	.v
.att:	cmp.w	#1,$D25B(a5,d6.l)
	bne.s	.w
	move.w	$D3E6(a5),d0
	mulu	#$2A,d0
	cmp.b	#1,$6EA6(a5,d0.l)
	beq.s	.v
.w:	moveq	#0,d0			; "Wait for " + nom de la classe du vaisseau di
	move.w	$779(a5),d0
	lea	(a5,d0.l),a1
	lea	.wait(pc),a0
.c1:	move.b	(a0)+,(a1)+
	bne.s	.c1
	subq.l	#1,a1
	move.w	d5,d0
	add.w	d0,d0
	move.w	I_CLASSE(a5,d0.w),d0
	mulu	#$6F,d0
	moveq	#0,d1
	move.w	$49DC(a5,d0.l),d1
	lea	(a5,d1.l),a0
.c2:	move.b	(a0)+,(a1)+
	bne.s	.c2
	move.w	$779(a5),d0
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#4,d3
	bsr	msg_21bac
.v:	cmp.w	#1,$D25B(a5,d6.l)
	beq.s	.s
	btst	#0,d7
	beq.s	.s
	btst	#0,$D25E(a5,d6.l)
	bne.s	.vis
	cmp.w	#-1,d5
	beq.s	.vis
	move.b	$D25D(a5,d6.l),d0
	ext.w	d0
	cmp.w	$D3E6(a5),d0
	bne.s	.vis
	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#8,I_CLASSE(a5,d0.w)
	beq.s	.vis
	move.w	d5,d0
	moveq	#6,d1
	bsr	F_24410
.vis:	or.b	#1,$D25E(a5,d6.l)
.s:	btst	#1,d7
	beq.s	.f
	bsr	nav_22ab4
.f:	SORTIE
.wait:	dc.b	"Wait for ",0
	even

; --- ecran de navigation (mode 5 de l'ecran de droite) -----------------------------------------
; d0.w = n -> d0.w : nom du point (NONE au-dela de la table, UNKNOWN : texte en '?' pas encore vu)
nav_22848:
	move.b	NAV_N(a5),d1
	ext.w	d1
	cmp.w	d0,d1
	bgt.s	.a
	move.w	#$87D,d0
	rts
.a:	move.w	d0,d1
	mulu	#$19,d1
	moveq	#0,d2
	move.w	$D261(a5,d1.l),d2
	cmp.b	#$3F,(a5,d2.l)
	bne.s	.n
	btst	#2,$D25E(a5,d1.l)
	bne.s	.n
	move.w	#$882,d0
	rts
.n:	move.w	$D25F(a5,d1.l),d0
	rts

; 0x227e5 : distance au point (champ 0) : "n km" (C686 > 0) ou CALCULATING ; 775 = C686
nav_227e5:
	move.l	$C686(a5),d0
	ble.s	.c
	bsr	aff_ld			; (a0 = chaine)
	lea	I_TAMPON(a5),a1
.cp:	move.b	(a0)+,(a1)+
	bne.s	.cp
	subq.l	#1,a1
	move.b	#' ',(a1)+
	move.b	#'k',(a1)+
	move.b	#'m',(a1)+
	clr.b	(a1)
	moveq	#0,d0
	move.w	#I_TAMPON,d1
	bsr	champ
	bra.s	.s
.c:	moveq	#0,d0
	move.w	#$86D,d1
	bsr	champ
.s:	move.l	$C686(a5),$775(a5)
	rts

; 0x2288d : ecran de droite, mode 5 : COMP NAVIGATION, destination, distance (champ 0), (N)ew
; Objective
nav_2288d:
	ENTREE
	move.w	#$88A,d0
	move.w	#$9F24,d1
	move.w	$9F4E(a5),d2
	move.w	$9F50(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22848
	and.l	#$ffff,d0
	move.l	d0,txt_args
	move.w	#$89A,d0
	bsr	ch_ds
	bsr	txt_printf
	move.w	#$8AD,d0
	bsr	ch_ds
	bsr	txt_printf
	moveq	#0,d0
	move.w	#$9F24,d1
	bsr	champ_21838
	move.w	#$8B8,d0
	bsr	ch_ds
	bsr	txt_printf
	bsr	nav_227e5
	SORTIE

; d0.w = n -> d0 = 1 si le point n est un vaisseau perdu (types 2, 3 : fiche +0x26 non nulle ; 4 :
; +0x26 = 3) (0x22e38)
nav_22e38:
	mulu	#$19,d0
	move.b	$D25D(a5,d0.l),d1
	ext.w	d1
	muls	#$2A,d1
	move.b	$6EA6(a5,d1.l),d1
	move.w	$D25B(a5,d0.l),d2
	cmp.w	#2,d2
	beq.s	.v
	cmp.w	#3,d2
	beq.s	.v
	cmp.w	#4,d2
	bne.s	.non
	cmp.b	#3,d1
	bne.s	.non
	bra.s	.oui
.v:	tst.b	d1
	beq.s	.non
.oui:	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts

; 0x22e95 : mise a jour de l'ecran de navigation : point choisi suivi (0x22d87), distance
; redessinee quand elle change
nav_22e95:
	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22e38
	tst.w	d0
	beq.s	.s
	bsr	nav_22a5f
	clr.w	$CA48(a5)
	bra.s	.d
.s:	move.b	$660D(a5),d0
	ext.w	d0
	bsr	nav_22d87
.d:	move.l	$775(a5),d0
	cmp.l	$C686(a5),d0
	beq.s	.f
	bsr	nav_227e5
.f:	rts

; --- communications, fin de mission (campagne) -------------------------------------------------
; 0x2449b : messages radio en attente (D236 + k) dits ; rarement (1 sur 5 000), un ennemi au combat
; (modes 4, 6 ; pilote nomme, ou 1 fois sur 5) en prepare un (2, 3)
com_2449b:
	move.l	d4,-(sp)
	moveq	#1,d4
.l:	tst.w	$8D96(a5)
	bgt.s	.ins
	cmp.w	#9,d4
	bgt.s	.ins
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.n
	cmp.b	#-1,$D236(a5,d4.w)
	beq.s	.n
	bsr	com_2498d
	st	$D236(a5,d4.w)
.n:	addq.w	#1,d4
	bra.s	.l
.ins:	move.w	#$1388,d0
	bsr	m_hasard
	cmp.w	#$1386,d0
	ble.s	.f
	moveq	#1,d4
.i:	cmp.w	#-1,$B04(a5)
	bne.s	.f
	cmp.w	#9,d4
	bgt.s	.f
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#$C,I_TYPE(a5,d0.w)
	blt.s	.in
	cmp.w	#1,C_EQUIPE(a5,d0.w)
	bne.s	.in
	move.w	O_MODE(a5,d0.w),d1
	cmp.w	#6,d1
	beq.s	.m
	cmp.w	#4,d1
	bne.s	.in
.m:	cmp.b	#-1,$D1A2(a5,d4.w)
	bne.s	.d
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#$14,d0
	bge.s	.in
.d:	moveq	#2,d0
	bsr	m_hasard
	addq.w	#2,d0
	move.b	d0,$D236(a5,d4.w)
	bra.s	.f
.in:	addq.w	#1,d4
	bra.s	.i
.f:	move.l	(sp)+,d4
	rts

; 0x2498d : message radio du vaisseau d4 montre (0x26230) si l'ecran de droite
; n'est pas en mode 4, hors TrainSim et lancement, vue du cockpit, pas de message en cours
com_2498d:
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	beq.s	.f
	tst.w	$3077(a5)
	bne.s	.f
	tst.w	$AC(a5)
	bne.s	.f
	tst.w	$6624(a5)
	bne.s	.f
	tst.w	$8D96(a5)
	bgt.s	.f
	move.w	d4,d0
	move.b	$D236(a5,d4.w),d1
	ext.w	d1
	bra	radio_26230
.f:	rts

; 0x249ea : campagne : le vaisseau de la fiche 8CF4 (porte-avions) perdu et plus d'ennemi a moins
; de 30 000 du joueur : fin du vol (AE = 3)
fin_249ea:
	tst.w	$3077(a5)
	bne.s	.f
	move.w	$8CF4(a5),d0
	muls	#$2A,d0
	cmp.b	#3,$6EA6(a5,d0.l)
	bne.s	.f
	moveq	#0,d0
	move.w	#$7530,d1
	bsr	F_45afa
	tst.w	d0
	bne.s	.f
	move.w	#3,$AE(a5)
.f:	rts

	section	bss
jg_cases:	ds.b	JG_N*JG_T	; (jg_image)
jg_proprio:	ds.l	1		; case en train de dessiner (0 : aucune)
jg_bx0:		ds.w	1		; boite des cases (jg_salir ; vide : jg_vider)
jg_by0:		ds.w	1
jg_bx1:		ds.w	1
jg_by1:		ds.w	1
si_6e29:	ds.w	1		; registre si de 0x6e29 : [8501] avant la boucle (lu par 0x2deda)
	section	text
