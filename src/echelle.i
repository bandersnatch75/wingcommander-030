; echelle.i - images tournees et mises a l'echelle comme SUPERTM.DRV (Wing Commander) :
; reduction tournee (echelle < $100, angle hors 0/90/180/270, quatre miroirs), reproduite au pixel
; pres. Specification : tools-py/wc/echelle.py (_rotation_reduite, _ligne_tournee), verifiee
; contre le code original ; ce code-ci est verifie contre elle (scripts/echelle_test.sh).
;
; A definir avant d'inclure : ECH_BPP (1 : index dans un tampon chunky ; 2 : true color 16 bits,
; couleur lue dans la table ech_palette de 256 mots), ECH_LIGNE (octets par ligne de la cible).
;
; rot_reduite : a0 = image au format prepare (mots : etendues droite, gauche, haut, bas, puis les
; segments dans l'ordre des lignes : n, x, y (mots), n pixels (octets, longueur arrondie a pair) ;
; n = 0 : fin). Variables : ech_x, ech_y (point chaud), ech_s (echelle 8.8, < $100), ech_angle
; (0-359, sauf 0, 90, 180, 270), ech_drap (0, $10 miroir horizontal, $20 vertical, $30),
; ech_clip (x0, y0, x1, y1 compris), ech_etat (indicateur garde d'un appel a l'autre, comme
; l'original : une variable globale), ech_cible (adresse du pixel (0, 0)), ech_trig (|cos| puis
; |sin|, 2 x 360 octets, 255 = 1 : tables du pilote du joueur), ech_palette (ECH_BPP = 2).
; Sortie : ech_nboite = 1 et ech_boite (x0, y0, x1, y1, dans ech_clip) : boite de l'original,
; qui contient tous les pixels ecrits ; 0 si l'image est rejetee. Modifie tous les registres
; (sauf sp).
;
; Principe (docs/analysis.md, "Mise a l'echelle des images") : cos' = |cos| x s >> 8, sin' de
; meme ; huit gestionnaires (quadrant x drapeaux) qui ne different que par des signes, decrits par
; la table ech_gest ; d'une ligne de l'image a la suivante, accumulateurs 8 bits (ligne sautee sans
; retenue) ; dans une ligne, un pixel par retenue (boucles ECH_BOUCLE) ; image qui deborde du
; rectangle : trace decoupe (entree par un bord, compteurs de sortie).
; Organisation (docs/prototype.md) : le code execute par ligne et par segment est lu en ST-RAM
; (hors du cache de 256 octets) : il est court, en registres, une version par gestionnaire
; (ECH_RANGS : 16 versions, signes et mode fixes a l'assemblage) ; un segment qui ne franchit
; aucun bord prend le trace simple, meme quand l'image deborde (ech_dedans) ; les autres, le
; trace decoupe general (ech_ligne_dec, variables en memoire).

; ecrire le pixel d'index \1 (octet, bits hauts nuls) en (a2)
ECH_PIX	macro
	ifeq	ECH_BPP-1
	move.b	\1,(a2)
	else
	move.w	(a3,\1.w*2),(a2)
	endc
	endm

; agrandissement tourne (echelle_agr.i, echelle_dec.i) : couleur du pixel courant (index d0.w) dans
; a6 (16 bits), ou rangee a l'octet (a3) = ea_col (8 bits : a3 ne sert pas a la palette) ; ecritures
; en (a4) ; second ajout de x a l'adresse (16 bits : 2 octets par pixel).
ECH_COUL6	macro
	ifeq	ECH_BPP-1
	move.b	d0,(a3)
	else
	move.w	(a3,d0.w*2),a6
	endc
	endm
ECH_ECRP	macro
	ifeq	ECH_BPP-1
	move.b	(a3),(a4)+
	else
	move.w	a6,(a4)+
	endc
	endm
ECH_ECR	macro
	ifeq	ECH_BPP-1
	move.b	(a3),(a4)
	else
	move.w	a6,(a4)
	endc
	endm
ECH_X2	macro
	ifeq	ECH_BPP-2
	add.l	\1,a2
	endc
	endm

	section	text

; Point d'entree : comme l'entree 0x15e9 de SUPERTM.DRV (echelle < $100 : rot_reduite ; sinon
; rot_agrandie, 16 bits ; angles 0, 90, 180, 270 : rot_droit).
ech_dessiner:
	clr.w	ech_manque
	moveq	#0,d0
	move.w	ech_angle,d0
	divu	#90,d0
	swap	d0
	tst.w	d0
	beq	rot_droit		; 0, 90, 180, 270
	cmp.w	#$100,ech_s
	bhs	rot_agrandie
	bra	rot_reduite

; Boite (d0, d1) - (d2, d3) contre ech_clip : Z = 0 si entierement dehors (rien a dessiner) ;
; sinon Z = 1, d4 = 1 si elle deborde, ech_boite / ech_nboite (boite limitee au rectangle).
ech_boite_rect:
	lea	ech_clip,a1
	cmp.w	4(a1),d0
	bgt.s	.dehors
	cmp.w	(a1),d2
	blt.s	.dehors
	cmp.w	6(a1),d1
	bgt.s	.dehors
	cmp.w	2(a1),d3
	blt.s	.dehors
	moveq	#1,d4
	cmp.w	(a1),d0
	blt.s	.dec
	cmp.w	4(a1),d2
	bgt.s	.dec
	cmp.w	2(a1),d1
	blt.s	.dec
	cmp.w	6(a1),d3
	bgt.s	.dec
	moveq	#0,d4
.dec:	lea	ech_boite,a2
	cmp.w	(a1),d0
	bge.s	.b0
	move.w	(a1),d0
.b0:	move.w	d0,(a2)+
	cmp.w	2(a1),d1
	bge.s	.b1
	move.w	2(a1),d1
.b1:	move.w	d1,(a2)+
	cmp.w	4(a1),d2
	ble.s	.b2
	move.w	4(a1),d2
.b2:	move.w	d2,(a2)+
	cmp.w	6(a1),d3
	ble.s	.b3
	move.w	6(a1),d3
.b3:	move.w	d3,(a2)
	move.w	#1,ech_nboite
	cmp.w	d0,d0			; Z = 1
	rts
.dehors:
	moveq	#1,d0			; Z = 0
	rts

; Mode "boite seule" (ech_seule <> 0, SUPERTM entrees 1 et 2) : boite (d0, d1) - (d2, d3) non
; decoupee -> ech_brute, ech_nboite = 0 si elle est entierement hors du rectangle, 1 sinon ; rien
; n'est dessine.
ech_brute_rend:
	lea	ech_brute,a1
	movem.w	d0-d3,(a1)
	clr.w	ech_nboite
	lea	ech_clip,a1
	cmp.w	4(a1),d0
	bgt.s	.f
	cmp.w	(a1),d2
	blt.s	.f
	cmp.w	6(a1),d1
	bgt.s	.f
	cmp.w	2(a1),d3
	blt.s	.f
	move.w	#1,ech_nboite
.f:	rts

; ech_angle, ech_drap -> d0 = angle (0-179 : demi-tour = deux miroirs), d1 = gestionnaire
; (quadrant 91-179 : +4, + drapeaux / $10).
ech_gestionnaire:
	move.w	ech_angle,d0
	move.w	ech_drap,d1
	and.w	#$30,d1
	cmp.w	#180,d0
	blt.s	.a
	sub.w	#180,d0
	eor.w	#$30,d1
.a:	lsr.w	#4,d1
	cmp.w	#90,d0
	blt.s	.q1
	addq.w	#4,d1
.q1:	rts

rot_reduite:
	clr.w	ech_nboite
	move.l	a0,ev_img
	bsr	ech_gestionnaire
	move.w	d1,ev_h
	mulu	#ECH_GEST_T,d1
	lea	ech_gest,a5
	add.l	d1,a5			; a5 = description du gestionnaire
	move.l	ech_trig,a1
	moveq	#0,d1
	move.b	(a1,d0.w),d1		; |cos|
	moveq	#0,d2
	move.b	360(a1,d0.w),d2		; |sin|
	move.w	ech_s,d3
	mulu	d3,d1
	lsr.w	#8,d1			; cl = cos'
	mulu	d3,d2
	lsr.w	#8,d2			; ch = sin'
	move.w	d1,ev_cl
	move.w	d2,ev_ch
	move.b	d1,d0			; comparaison signee des octets cos' et sin' (cmp cl,ch / jl)
	cmp.b	d2,d0
	slt	d0
	ext.w	d0
	move.w	d0,ev_cllt
	moveq	#0,d3
	move.b	5(a0),d3		; T = haut & $ff
	move.w	d3,d4
	mulu	d2,d4
	lsr.w	#8,d4			; tch
	move.w	d3,d5
	mulu	d1,d5
	lsr.w	#8,d5			; tcl
	move.b	3(a0),d3		; G = gauche & $ff
	move.w	d3,d6
	mulu	d1,d6
	lsr.w	#8,d6			; gcl
	move.w	d3,d7
	mulu	d2,d7
	lsr.w	#8,d7			; gch
	move.w	2(a0),d3
	move.w	d3,ev_ga
	add.w	(a0),d3
	addq.w	#1,d3
	and.w	#$ff,d3
	move.w	d3,ev_wn		; wn = (gauche + droite + 1) & $ff
	move.w	4(a0),d0
	add.w	6(a0),d0
	addq.w	#1,d0
	and.w	#$ff,d0
	move.w	d0,ev_hn		; hn = (haut + bas + 1) & $ff
	mulu	d1,d0			; hb = plafond(hn x cl + wn x ch)
	move.w	d3,d1
	mulu	d2,d1
	add.l	d1,d0
	bsr	ech_plafond
	move.w	d0,ev_hb
	move.w	ev_hn,d0		; lb = plafond(hn x ch + wn x cl)
	mulu	ev_ch,d0
	move.w	ev_wn,d1
	mulu	ev_cl,d1
	add.l	d1,d0
	bsr	ech_plafond
	move.w	d0,ev_lb
	; coin de depart : bx = x +- tch +- gcl, bp = y +- tcl +- gch (signes de la table)
	move.b	(a5)+,d0
	ext.w	d0
	muls	d0,d4
	move.b	(a5)+,d0
	ext.w	d0
	muls	d0,d6
	move.w	ech_x,d0
	add.w	d4,d0
	add.w	d6,d0
	move.w	d0,ev_bx
	move.b	(a5)+,d1
	ext.w	d1
	muls	d1,d5
	move.b	(a5)+,d1
	ext.w	d1
	muls	d1,d7
	move.w	ech_y,d1
	add.w	d5,d1
	add.w	d7,d1
	move.w	d1,ev_bp
	; boite englobante : ancre x = bx, y = bp, l'une decalee de +- (m8(P, Q) + 1)
	move.b	(a5)+,d4		; decalage sur x (1) ou y (0)
	move.b	(a5)+,d5		; signe
	ext.w	d5
	move.w	ev_hn,d2		; P : hn (0) ou wn (1)
	tst.b	(a5)+
	beq.s	.p
	move.w	ev_wn,d2
.p:	move.w	ev_cl,d3		; Q : cl (0) ou ch (1)
	tst.b	(a5)+
	beq.s	.q
	move.w	ev_ch,d3
.q:	mulu	d3,d2
	lsr.l	#8,d2
	addq.w	#1,d2
	muls	d5,d2
	tst.b	d4
	beq.s	.dy
	add.w	d2,d0
	bra.s	.bo
.dy:	add.w	d2,d1
.bo:	move.w	d0,d2			; x : [ancre, ancre + lb] (sens +) ou [ancre - lb, ancre]
	tst.b	(a5)+
	bpl.s	.bx
	sub.w	ev_lb,d0
	bra.s	.bx2
.bx:	add.w	ev_lb,d2
.bx2:	move.w	d1,d3			; y, de meme avec hb
	tst.b	(a5)+
	bpl.s	.by
	sub.w	ev_hb,d1
	bra.s	.by2
.by:	add.w	ev_hb,d3
.by2:	; (d0, d1) - (d2, d3) : rejet si hors du rectangle, decoupe s'il deborde
	tst.w	ech_seule
	bne	ech_brute_rend
	lea	ech_clip,a1
	cmp.w	4(a1),d0
	bgt	.fin
	cmp.w	(a1),d2
	blt	.fin
	cmp.w	6(a1),d1
	bgt	.fin
	cmp.w	2(a1),d3
	blt	.fin
	moveq	#1,d4
	cmp.w	(a1),d0
	blt.s	.dec
	cmp.w	4(a1),d2
	bgt.s	.dec
	cmp.w	2(a1),d1
	blt.s	.dec
	cmp.w	6(a1),d3
	bgt.s	.dec
	moveq	#0,d4
.dec:	move.w	d4,ev_dec
	lea	ech_boite,a2		; boite de l'image, limitee au rectangle (tous les pixels ecrits
	cmp.w	(a1),d0			; y sont : rectangles sales du rendu)
	bge.s	.b0
	move.w	(a1),d0
.b0:	move.w	d0,(a2)+
	cmp.w	2(a1),d1
	bge.s	.b1
	move.w	2(a1),d1
.b1:	move.w	d1,(a2)+
	cmp.w	4(a1),d2
	ble.s	.b2
	move.w	4(a1),d2
.b2:	move.w	d2,(a2)+
	cmp.w	6(a1),d3
	ble.s	.b3
	move.w	6(a1),d3
.b3:	move.w	d3,(a2)
	move.w	#1,ech_nboite
	; pas d'une ligne de l'image (rx, ry), mode de l'indicateur, sens du trace (sx, sy)
	move.b	(a5)+,d0
	ext.w	d0
	move.w	d0,ev_rx
	move.b	(a5)+,d0
	ext.w	d0
	move.w	d0,ev_ry
	move.b	(a5)+,d0
	ext.w	d0
	move.w	d0,ev_mode
	move.b	(a5)+,d0
	ext.w	d0
	move.w	d0,ev_sx
	muls	#ECH_BPP,d0
	move.l	d0,ev_pasx
	move.b	(a5)+,d0
	ext.w	d0
	move.w	d0,ev_sy
	muls	#ECH_LIGNE,d0
	move.l	d0,ev_pasy
	; registres des lignes de l'image (ECH_RANGS)
	move.l	ev_img,a0
	lea	8(a0),a6		; segments
	move.w	4(a0),d5
	neg.w	d5			; r = -haut
	move.w	6(a0),d0
	addq.w	#1,d0
	move.w	d0,ev_rfin		; r de fin : bas + 1 (haut + bas + 1 lignes)
	moveq	#0,d1
	move.w	ev_cl,d1
	moveq	#0,d2
	move.w	ev_ch,d2
	moveq	#0,d3			; dl
	moveq	#0,d4			; dh
	move.w	ev_bx,d6
	move.w	ev_bp,d7
	move.w	ech_etat,a0
	ifeq	ECH_BPP-2
	move.l	ech_palette,a3
	endc
	move.l	ev_pasx,a4
	move.l	ev_pasy,a5
	move.w	ev_h,d0			; version : gestionnaire x 2 + (cos' < sin', signe)
	add.w	d0,d0
	sub.w	ev_cllt,d0		; (ev_cllt : 0 ou -1)
	lea	ech_versions,a1
	move.l	(a1,d0.w*4),a1
	jmp	(a1)
.fin:	rts

; d0.l (16 bits utiles) -> d0.w = plafond de l'original : octet haut, + 1 si octet bas non nul
; (sur 8 bits), + 1. Modifie d3.
ech_plafond:
	move.w	d0,d3
	lsr.w	#8,d0
	tst.b	d3
	beq.s	.z
	addq.b	#1,d0
.z:	and.w	#$ff,d0
	addq.w	#1,d0
	rts

; Segment avec decoupe (bord franchi ou possible), trace general : d5 = X, d6 = Y, d3 = fx,
; d4 = fy, d7 = n, a1 = pixels ; ev_e = indicateur ; variables ev_*. Modifie d0-d7, a0-a5.
ech_ligne_dec:
	clr.w	ev_cpt
	clr.w	ev_retro
	; --- decoupe : entree par le cote de depart de chaque axe, puis compteurs de sortie ---
	lea	ech_clip,a0
	moveq	#0,d2			; cotes franchis : 1 gauche, 2 haut, 4 droite, 8 bas
	tst.w	ev_sx
	bmi.s	.xm
	cmp.w	4(a0),d5
	bgt	.ret			; X > x1
	move.w	(a0),d0
	sub.w	d5,d0			; x0 - X
	ble.s	.ydeb
	moveq	#1,d1
	bra.s	.xent
.xm:	cmp.w	(a0),d5
	blt	.ret			; X < x0
	move.w	d5,d0
	sub.w	4(a0),d0		; X - x1
	ble.s	.ydeb
	moveq	#4,d1
.xent:	or.w	d1,d2
	move.w	ev_cl,d1
	bsr	ech_saut		; d0 = k pixels sautes
	add.l	d0,a1
	ext.l	d7
	sub.l	d0,d7
	ble	.ret
	and.w	#$ff,d0
	move.w	d0,d1
	mulu	ev_cl,d1
	add.w	d3,d1			; a = k x cos' + fx
	mulu	ev_ch,d0
	add.w	d4,d0			; b = k x sin' + fy
	move.w	d1,d3
	and.w	#$ff,d3
	lsr.w	#8,d1
	muls	ev_sx,d1
	add.w	d1,d5
	move.w	d0,d4
	and.w	#$ff,d4
	lsr.w	#8,d0
	muls	ev_sy,d0
	add.w	d0,d6
.ydeb:	tst.w	ev_sy
	bmi.s	.ym
	cmp.w	6(a0),d6
	bgt	.ret			; Y > y1
	move.w	2(a0),d0
	sub.w	d6,d0			; y0 - Y
	ble.s	.sorties
	moveq	#2,d1
	bra.s	.yent
.ym:	cmp.w	2(a0),d6
	blt	.ret			; Y < y0
	move.w	d6,d0
	sub.w	6(a0),d0		; Y - y1
	ble.s	.sorties
	moveq	#8,d1
.yent:	or.w	d1,d2
	exg	d3,d4			; (ech_saut lit la fraction dans d3)
	move.w	ev_ch,d1
	bsr	ech_saut
	exg	d3,d4
	add.l	d0,a1
	ext.l	d7
	sub.l	d0,d7
	ble	.ret
	and.w	#$ff,d0
	move.w	d0,d1
	mulu	ev_ch,d1
	add.w	d4,d1			; b
	mulu	ev_cl,d0
	add.w	d3,d0			; a
	move.w	d1,d4
	and.w	#$ff,d4
	lsr.w	#8,d1
	muls	ev_sy,d1
	add.w	d1,d6
	move.w	d0,d3
	and.w	#$ff,d3
	lsr.w	#8,d0
	muls	ev_sx,d0
	add.w	d0,d5
.sorties:
	; colonnes restantes (c56f) et fin du segment en x
	tst.w	ev_sx
	bmi.s	.cxm
	move.w	4(a0),d0
	addq.w	#1,d0
	sub.w	d5,d0			; x1 + 1 - X
	ble	.ret
	move.w	d0,ev_c56f
	move.w	d7,d0
	and.w	#$ff,d0
	mulu	ev_cl,d0
	add.w	d3,d0
	lsr.w	#8,d0
	add.w	d5,d0			; fin_x
	cmp.w	(a0),d0
	blt	.ret
	cmp.w	4(a0),d0
	ble.s	.cy
	or.w	#4,d2
	bra.s	.cy
.cxm:	move.w	d5,d0
	addq.w	#1,d0
	sub.w	(a0),d0			; X + 1 - x0
	ble	.ret
	move.w	d0,ev_c56f
	move.w	d7,d0
	and.w	#$ff,d0
	mulu	ev_cl,d0
	add.w	d3,d0
	lsr.w	#8,d0
	neg.w	d0
	add.w	d5,d0			; fin_x
	cmp.w	4(a0),d0
	bgt	.ret
	cmp.w	(a0),d0
	bge.s	.cy
	or.w	#1,d2
.cy:	; lignes restantes (c571) et fin du segment en y
	tst.w	ev_sy
	bmi.s	.cym
	move.w	6(a0),d0
	addq.w	#1,d0
	sub.w	d6,d0			; y1 + 1 - Y
	ble	.ret
	move.w	d0,ev_c571
	move.w	d7,d0
	and.w	#$ff,d0
	mulu	ev_ch,d0
	add.w	d4,d0
	lsr.w	#8,d0
	add.w	d6,d0			; fin_y
	cmp.w	2(a0),d0
	blt	.ret
	cmp.w	6(a0),d0
	ble.s	.cpt
	or.w	#8,d2
	bra.s	.cpt
.cym:	move.w	d6,d0
	addq.w	#1,d0
	sub.w	2(a0),d0		; Y + 1 - y0
	ble	.ret
	move.w	d0,ev_c571
	move.w	d7,d0
	and.w	#$ff,d0
	mulu	ev_ch,d0
	add.w	d4,d0
	lsr.w	#8,d0
	neg.w	d0
	add.w	d6,d0			; fin_y
	cmp.w	6(a0),d0
	bgt	.ret
	cmp.w	2(a0),d0
	bge.s	.cpt
	or.w	#2,d2
.cpt:	; sortie possible : cotes d'arrivee franchis
	tst.w	d2			; aucun cote franchi : comme sans decoupe
	beq	.trace
	moveq	#4,d0
	tst.w	ev_sx
	bpl.s	.s1
	moveq	#1,d0
.s1:	tst.w	ev_sy
	bpl.s	.s2
	addq.w	#2,d0
	bra.s	.s3
.s2:	addq.w	#8,d0
.s3:	and.w	d2,d0			; d0 = sortie
	cmp.w	#2,ev_e
	bne.s	.sans_e
	moveq	#8,d1			; indicateur : cote d'entree de l'axe qui bouge d'abord
	tst.w	ev_sy
	bmi.s	.ent
	moveq	#1,d1
	tst.w	ev_sx
	bpl.s	.ent
	moveq	#4,d1
.ent:	and.w	d2,d1
	beq.s	.sans_e
	move.w	#1,ev_cpt		; entree : rebouchage du coin, sauf au bord
	tst.w	ev_sy
	bmi.s	.r2
	cmp.w	2(a0),d6		; sy = +1 : Y <> y0
	sne	d0
	bra.s	.r4
.r2:	tst.w	ev_sx
	bmi.s	.r3
	cmp.w	(a0),d5			; (+1, -1) : X <> x0
	sne	d0
	bra.s	.r4
.r3:	cmp.w	4(a0),d5		; (-1, -1) : X < x1
	slt	d0
.r4:	ext.w	d0
	move.w	d0,ev_retro
	bra.s	.trace
.sans_e:
	tst.w	d0
	beq.s	.trace
	move.w	#1,ev_cpt
	; --- trace ---
.trace:	and.w	#$ff,d7			; n & $ff
	beq	.ret
	move.l	ech_cible,a2
	move.w	d6,d0
	muls	#ECH_LIGNE,d0
	add.l	d0,a2
	move.w	d5,d0
	ext.l	d0
	ifeq	ECH_BPP-2
	add.l	d0,d0
	move.l	ech_palette,a3
	endc
	add.l	d0,a2
	move.l	ev_pasx,a4
	move.l	ev_pasy,a5
	moveq	#0,d0
	tst.w	ev_retro
	beq.s	.premier
	; le pas d'entree etait-il diagonal ? on remonte les pixels sautes
	move.w	d3,d1			; a = fx
	move.w	d4,d2			; b = fy
	move.l	a1,a0
.rb:	subq.l	#1,a0
	sub.w	ev_cl,d1
	bpl.s	.rb1
	sub.w	ev_ch,d2
	bpl.s	.premier
	move.l	a2,d1			; pixel precedent, a cote du point d'entree
	tst.w	ev_sy
	bmi.s	.rbx
	sub.l	a5,d1			; (X, Y - sy)
	bra.s	.rbw
.rbx:	sub.l	a4,d1			; (X - sx, Y)
.rbw:	exg	d1,a2
	move.b	(a0),d0
	ECH_PIX	d0
	exg	d1,a2
	bra.s	.premier
.rb1:	sub.w	ev_ch,d2
	bpl.s	.rb
.premier:
	move.b	(a1),d0			; premier pixel
	ECH_PIX	d0
	ifd	ECH_PROFIL		; (mesure : sans les boucles de pixels)
	rts
	endc
	subq.w	#2,d7			; n - 1 pas
	bmi.s	.ret
	move.w	ev_cl,d1
	move.w	ev_ch,d2
	move.w	ev_c571,d6
	swap	d6
	move.w	ev_c56f,d6
	tst.w	ev_cpt
	bne.s	.avec
	cmp.w	#2,ev_e
	bne	ech_bA
	tst.w	ev_sy
	bpl	ech_bB
	bra	ech_bC
.avec:	cmp.w	#2,ev_e
	bne	ech_bAc
	tst.w	ev_sy
	bpl	ech_bBc
	bra	ech_bCc
.ret:	rts

; d0.w = distance d (> 0) au bord, d3.w = fraction, d1.w = pas -> d0.l = k = plafond((d x 256 -
; fraction) / max(pas, 1)). Modifie d1.
ech_saut:
	ext.l	d0
	lsl.l	#8,d0
	sub.l	d3,d0			; (d3 : fraction, bits hauts nuls)
	and.l	#$ffff,d1
	bne.s	.d
	moveq	#1,d1
.d:	add.l	d1,d0
	subq.l	#1,d0
	divu.l	d1,d0
	rts

; Boucles des pixels d'un segment (a1 : pixel courant, a2 : sa place ; d1 = cos', d2 = sin',
; d3 = fx, d4 = fy, d7 = pas - 1 ; a4, a5 : pas de x, de y ; d6 : colonnes (bas) et lignes (haut)
; restantes). \1 : 0 = sans indicateur, 1 = indicateur avec pas en x d'abord (sy = +1 : le
; pixel precedent aussi en (X + sx, Y)), 2 = en y d'abord (sy = -1 : en (X, Y + sy)) ;
; \2 : compteurs de sortie (trace decoupe).
ECH_BOUCLE	macro
.l\@:	add.b	d1,d3			; fx += cos'
	bcs.s	.x\@
	add.b	d2,d4			; fy += sin'
	bcs.s	.y\@
	addq.l	#1,a1			; ni l'un ni l'autre (le plus frequent : sans saut)
	dbra	d7,.l\@
	rts
.y\@:	addq.l	#1,a1			; y seul
	ifne	\2
	swap	d6
	subq.w	#1,d6
	ble.s	.f\@
	swap	d6
	endc
	add.l	a5,a2
	move.b	(a1),d0
	ECH_PIX	d0
	dbra	d7,.l\@
	rts
.x\@:
	ifne	\1-2
	ifne	\2
	subq.w	#1,d6
	ble.s	.f\@
	endc
	add.l	a4,a2			; X += sx
	add.b	d2,d4			; fy += sin'
	bcc.s	.w\@
	ifeq	\1-1
	move.b	(a1),d0			; pixel precedent en (X + sx, Y)
	ECH_PIX	d0
	endc
	ifne	\2
	swap	d6
	subq.w	#1,d6
	ble.s	.f\@
	swap	d6
	endc
	add.l	a5,a2			; Y += sy
	else
	add.b	d2,d4
	bcc.s	.c\@
	ifne	\2
	swap	d6
	subq.w	#1,d6
	ble.s	.f\@
	swap	d6
	endc
	add.l	a5,a2			; Y += sy
	move.b	(a1),d0			; pixel precedent en (X, Y + sy)
	ECH_PIX	d0
.c\@:
	ifne	\2
	subq.w	#1,d6
	ble.s	.f\@
	endc
	add.l	a4,a2			; X += sx
	endc
.w\@:	addq.l	#1,a1
	move.b	(a1),d0
	ECH_PIX	d0
	dbra	d7,.l\@
.f\@:	rts
	endm

ech_bA:	ECH_BOUCLE	0,0
ech_bB:	ECH_BOUCLE	1,0
ech_bC:	ECH_BOUCLE	2,0
ech_bAc:	ECH_BOUCLE	0,1
ech_bBc:	ECH_BOUCLE	1,1
ech_bCc:	ECH_BOUCLE	2,1

; Lignes de l'image, une version par gestionnaire (\1 rx, \2 ry, \3 mode : 0 comparaison,
; 1 anticipe, \4 : cos' < sin' (signe), \5 sx, \6 sy : constantes de l'assemblage).
; Registres : a6 segment courant, d1 = cos', d2 = sin', d3.b = dl, d4.b = dh, d5 = r, d6 = bx,
; d7 = bp, a0 = indicateur ; a3 palette, a4 / a5 pas de x / y (gardes par les boucles de pixels).
ECH_RANGS	macro
.rang\@:
	move.w	(a6),d0			; segments de la ligne r (dans l'ordre des lignes)
	beq	.pas\@
	cmp.w	4(a6),d5
	blt	.pas\@			; segment d'une ligne suivante
	bgt	.saute\@
	ECH_SEG	\5,\6
	move.w	(a6),d0
.saute\@:
	addq.w	#1,d0
	and.w	#-2,d0
	lea	6(a6,d0.w),a6
	bra	.rang\@
.pas\@:	addq.w	#1,d5			; ligne suivante
	cmp.w	ev_rfin,d5
	beq.s	.fini\@
	moveq	#0,d0			; indicateur
	add.b	d2,d3			; dl += sin'
	bcc.s	.sx\@
	ifgt	\1
	addq.w	#1,d6			; x avance
	else
	subq.w	#1,d6
	endc
	ifeq	\3+\4
	moveq	#2,d0
	endc
	add.b	d1,d4			; dh += cos'
	bcc.s	.ok\@
	bra.s	.y\@
.sx\@:	add.b	d1,d4
	bcc.s	.pas\@			; ni x ni y : ligne de l'image sautee
.y\@:
	ifgt	\2
	addq.w	#1,d7			; y avance
	else
	subq.w	#1,d7
	endc
	ifeq	\3
	ifne	\4
	moveq	#2,d0
	endc
	endc
.ok\@:
	ifne	\3			; anticipe : laquelle des deux retenues suivantes d'abord ?
	move.l	d3,a1
	move.l	d4,a2
	ifeq	\4
.a\@:	add.b	d1,d4
	bcs.s	.a2\@
	add.b	d2,d3
	bcs.s	.a3\@
	bra.s	.a\@
	else
.a\@:	add.b	d2,d3
	bcs.s	.a2\@
	add.b	d1,d4
	bcs.s	.a3\@
	bra.s	.a\@
	endc
.a2\@:	moveq	#2,d0
.a3\@:	move.l	a1,d3
	move.l	a2,d4
	endc
	move.w	d0,a0
	bra	.rang\@
.fini\@:
	move.w	a0,ech_etat
	rts
	endm

; Un segment (a6 : n, x, y, pixels) dans le sens (\1 sx, \2 sy), registres d'ECH_RANGS (gardes).
ECH_SEG	macro
	movem.l	d3-d4/d6-d7,-(sp)
	lea	6(a6),a1		; pixels
	move.w	2(a6),d0
	add.w	ev_ga,d0
	and.w	#$ff,d0			; c0 & $ff
	move.w	d0,d3
	mulu	d1,d3			; p = c0 x cos'
	mulu	d2,d0			; q = c0 x sin'
	move.w	d3,d4
	lsr.w	#8,d4
	ifgt	\1
	add.w	d4,d6			; X = bx + sx x (p >> 8)
	else
	sub.w	d4,d6
	endc
	and.w	#$ff,d3			; fx
	move.w	d0,d4
	lsr.w	#8,d0
	ifgt	\2
	add.w	d0,d7			; Y
	else
	sub.w	d0,d7
	endc
	and.w	#$ff,d4			; fy
	tst.w	ev_dec
	bne.s	.dec\@
.dedans\@:
	move.w	d7,d0
	muls	#ECH_LIGNE,d0
	move.l	ech_cible,a2
	add.l	d0,a2
	add.w	d6,a2
	ifeq	ECH_BPP-2
	add.w	d6,a2
	endc
	move.w	(a6),d7
	moveq	#0,d0
	move.b	(a1),d0			; premier pixel
	ECH_PIX	d0
	ifnd	ECH_PROFIL
	subq.w	#2,d7			; n - 1 pas
	bmi.s	.f\@
	cmp.w	#2,a0
	beq.s	.e2\@
	bsr	ech_bA
	bra.s	.f\@
.e2\@:
	ifgt	\2
	bsr	ech_bB
	else
	bsr	ech_bC
	endc
	endc
	bra.s	.f\@
.dec\@:	bsr	ech_dedans		; segment entier dans le rectangle : comme sans decoupe
	beq.s	.dedans\@
	move.w	a0,ev_e
	movem.l	d1-d2/d5/a0/a3-a5,-(sp)
	move.w	d6,d5
	move.w	d7,d6
	move.w	(a6),d7
	bsr	ech_ligne_dec
	movem.l	(sp)+,d1-d2/d5/a0/a3-a5
.f\@:	movem.l	(sp)+,d3-d4/d6-d7
	endm

; Image qui deborde : le segment (d6 = X, d7 = Y, d3 = fx, d4 = fy, a6) est-il entier dans le
; rectangle, debut et fin (exactement comme le trace decoupe le calcule) ? Z = 1 : oui (le trace
; decoupe n'y franchirait aucun bord, et ferait le trace simple). Modifie d0, a2.
ech_dedans:
	move.l	d5,-(sp)
	lea	ech_clip,a2
	move.w	(a6),d0
	and.w	#$ff,d0
	mulu	d1,d0
	add.w	d3,d0
	lsr.w	#8,d0			; etendue en x
	move.w	d6,d5
	tst.w	ev_sx
	bpl.s	.xp
	sub.w	d0,d5			; fin_x (a gauche)
	cmp.w	(a2),d5
	blt.s	.non
	cmp.w	4(a2),d6
	bgt.s	.non
	bra.s	.y
.xp:	add.w	d0,d5
	cmp.w	(a2),d6
	blt.s	.non
	cmp.w	4(a2),d5
	bgt.s	.non
.y:	move.w	(a6),d0
	and.w	#$ff,d0
	mulu	d2,d0
	add.w	d4,d0
	lsr.w	#8,d0			; etendue en y
	move.w	d7,d5
	tst.w	ev_sy
	bpl.s	.yp
	sub.w	d0,d5
	cmp.w	2(a2),d5
	blt.s	.non
	cmp.w	6(a2),d7
	bgt.s	.non
	bra.s	.oui
.yp:	add.w	d0,d5
	cmp.w	2(a2),d7
	blt.s	.non
	cmp.w	6(a2),d5
	bgt.s	.non
.oui:	move.l	(sp)+,d5
	cmp.w	d0,d0
	rts
.non:	move.l	(sp)+,d5
	moveq	#1,d0
	rts

; les 16 versions (gestionnaire 0 a 7, puis cos' < sin')
ech_v0:		ECH_RANGS	-1,1,0,0,1,1
ech_v0l:	ECH_RANGS	-1,1,0,1,1,1
ech_v1:		ECH_RANGS	-1,1,0,0,-1,-1
ech_v1l:	ECH_RANGS	-1,1,0,1,-1,-1
ech_v2:		ECH_RANGS	1,-1,1,0,1,1
ech_v2l:	ECH_RANGS	1,-1,1,1,1,1
ech_v3:		ECH_RANGS	1,-1,1,0,-1,-1
ech_v3l:	ECH_RANGS	1,-1,1,1,-1,-1
ech_v4:		ECH_RANGS	-1,-1,1,0,-1,1
ech_v4l:	ECH_RANGS	-1,-1,1,1,-1,1
ech_v5:		ECH_RANGS	-1,-1,1,0,1,-1
ech_v5l:	ECH_RANGS	-1,-1,1,1,1,-1
ech_v6:		ECH_RANGS	1,1,0,0,-1,1
ech_v6l:	ECH_RANGS	1,1,0,1,-1,1
ech_v7:		ECH_RANGS	1,1,0,0,1,-1
ech_v7l:	ECH_RANGS	1,1,0,1,1,-1

	section	data
ech_versions:
	dc.l	ech_v0,ech_v0l,ech_v1,ech_v1l,ech_v2,ech_v2l,ech_v3,ech_v3l
	dc.l	ech_v4,ech_v4l,ech_v5,ech_v5l,ech_v6,ech_v6l,ech_v7,ech_v7l
; Gestionnaires (quadrant 1-89 : 0 a 3, 91-179 : 4 a 7 ; puis drapeaux / $10) : signes de tch,
; gcl (bx), tcl, gch (bp) ; boite : decalage sur x (1) / y (0), son signe, P (0 : hn, 1 : wn),
; Q (0 : cos', 1 : sin'), sens en x et en y ; pas d'une ligne rx, ry ; mode de l'indicateur
; (0 : comparaison, 1 : anticipe) ; sens du trace sx, sy.
ECH_GEST_T	equ	15
ech_gest:
	dc.b	1,-1,-1,-1,	1,-1,0,1,	1,1,	-1,1,0,	1,1	; 0x9f8
	dc.b	1,1,-1,1,	0,-1,1,1,	-1,1,	-1,1,0,	-1,-1	; 0xa76
	dc.b	-1,-1,1,-1,	0,-1,0,0,	1,1,	1,-1,1,	1,1	; 0xaf6
	dc.b	-1,1,1,1,	1,1,0,1,	-1,-1,	1,-1,1,	-1,-1	; 0xb74
	dc.b	1,1,1,-1,	0,-1,0,0,	-1,1,	-1,-1,1,	-1,1	; 0xbf2
	dc.b	1,-1,1,1,	1,1,1,0,	-1,-1,	-1,-1,1,	1,-1	; 0xc72
	dc.b	-1,1,-1,-1,	1,1,0,1,	-1,1,	1,1,0,	-1,1	; 0xcf0
	dc.b	-1,-1,-1,1,	0,-1,1,1,	1,1,	1,1,0,	1,-1	; 0xd6c
	even

	section	bss
ech_vars:				; (base des variables : adressage d16(a5))
ech_x:		ds.w	1
ech_y:		ds.w	1
ech_s:		ds.w	1
ech_angle:	ds.w	1
ech_drap:	ds.w	1
ech_clip:	ds.w	4
ech_etat:	ds.w	1
ech_cible:	ds.l	1
ech_trig:	ds.l	1
ech_palette:	ds.l	1
ech_seule:	ds.w	1		; boite seule (ech_brute_rend)
ech_brute:	ds.w	4		; boite non decoupee
ech_nboite:	ds.w	1
ech_manque:	ds.w	1
ech_boite:	ds.w	4
ev_img:		ds.l	1
ev_pasx:	ds.l	1
ev_pasy:	ds.l	1
ev_cl:		ds.w	1
ev_ch:		ds.w	1
ev_cllt:	ds.w	1
ev_ga:		ds.w	1
ev_hn:		ds.w	1
ev_wn:		ds.w	1
ev_hb:		ds.w	1
ev_lb:		ds.w	1
ev_bx:		ds.w	1
ev_bp:		ds.w	1
ev_dec:		ds.w	1
ev_rx:		ds.w	1
ev_ry:		ds.w	1
ev_mode:	ds.w	1
ev_sx:		ds.w	1
ev_sy:		ds.w	1
ev_r:		ds.w	1
ev_nlig:	ds.w	1
ev_e:		ds.w	1
ev_cpt:		ds.w	1
ev_retro:	ds.w	1
ev_c56f:	ds.w	1
ev_c571:	ds.w	1
ev_h:		ds.w	1
ev_rfin:	ds.w	1
ev_dl:		ds.b	1		; accumulateurs des lignes (octets)
ev_dh:		ds.b	1
	section	text

	include	"echelle_droit.i"
	include	"echelle_agr.i"
