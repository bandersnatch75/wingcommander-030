; briefing.i - briefing minimal d'une mission de la campagne (modele : tools-py/wc/briefing.py) : les
; repliques de BRIEFING.000 en sous-titres sur un ecran noir, sans les scenes. Sous-titre comme
; l'original (verif_briefing.py : 24 repliques sur 24 au pixel pres) : police 0 de FONTS.FNT (gardee
; en 9EB4), paragraphe centre en y = 160, couleur du parleur (table 2E34), codes remplaces (0x355e4).
; Donnees : mission.bin, 6e partie (make_mission.py) : par mission, serie, numero, nombre de
; repliques, taille des textes (mots) ; repliques de 8 octets (scene, parleur, c, 0, duree en ticks
; de 60 Hz, decalage du texte) ; textes. A inclure apres cockpit.i (LOCAUX, CHIFFRES).

BR_Y		equ	160		; haut du sous-titre
BR_FIN		equ	254		; scene de fin
BR_SCENE	equ	$9ED6		; tampon de la scene (Falcon : l'ecran a partir de la ligne 24)
BR_PLAN		equ	4		; scene du plan de navigation (carte.i)
POIGNEE_CADRE	equ	$01080003	; COCKPIT.VGA (fichier 8) bloc 2 : cadre du plan
POIGNEE_BRIEF	equ	$01040001	; poignee du bloc 0 de BRIEFING.VGA (fichier 4) ; + bloc
POIGNEE_VISAGE	equ	$01060001	; TALKING.VGA (fichier 6)

	section	text

; d0.w = serie, d1.w = numero -> a0 = briefing de la mission (0 : aucun). Modifie d2-d3.
brief_mission:
	move.l	donnees_mission+20,d2
	lea	donnees_mission,a0
	add.l	d2,a0
	move.w	(a0)+,d2		; nombre de missions
	bra.s	.t
.l:	cmp.w	(a0),d0
	bne.s	.s
	cmp.w	2(a0),d1
	beq.s	.f
.s:	move.w	4(a0),d3
	lsl.w	#3,d3
	add.w	6(a0),d3
	lea	8(a0,d3.w),a0
.t:	dbra	d2,.l
	sub.l	a0,a0
.f:	rts

; a0 = briefing, d0.w = k -> a1 = replique k, a2 = son texte. Modifie d1.
brief_replique:
	move.w	d0,d1
	lsl.w	#3,d1
	lea	8(a0,d1.w),a1
	move.w	4(a0),d1
	lsl.w	#3,d1
	lea	8(a0,d1.w),a2
	moveq	#0,d1
	move.w	6(a1),d1
	add.l	d1,a2
	rts

; ecran efface (noir) avant la premiere replique ; tampon de la scene = l'ecran a partir de la ligne 24
; (l'original : tampon hors ecran recopie en y = 24) ; images de la salle
brief_debut:
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	clr.w	p_coul
	bsr	tm_remplir
	lea	BR_SCENE(a5),a0
	lea	.desc(pc),a1
	moveq	#8-1,d0
.d:	move.w	(a1)+,(a0)+
	dbra	d0,.d
	lea	$988C(a5),a0		; (images : fonds, ecran mural, corps, tetes)
	moveq	#0,d0
	bsr.s	.c
	lea	$975A(a5),a0
	moveq	#1,d0
	bsr.s	.c
	lea	$987E(a5),a0
	moveq	#4,d0
	bsr.s	.c
	lea	$9872(a5),a0
	moveq	#5,d0
.c:	tst.l	(a0)			; a0 = pointeur, d0 = bloc de BRIEFING.VGA : charge s'il est nul
	bne.s	.cf
	add.l	#POIGNEE_BRIEF,d0
	move.l	d0,(a0)
.cf:	rts
.desc:	dc.w	$A000,TABLE_VGA+48,0,0,319,127,0,$A000

; a0 = briefing, d0.w = k : replique k jouee (scene de la precedente, -1 pour la premiere)
brief_jouer:
	movem.l	d4/a3,-(sp)
	move.l	a0,a3
	move.w	d0,d4
	moveq	#-1,d1
	subq.w	#1,d0
	bmi.s	.p
	bsr	brief_replique
	moveq	#0,d1
	move.b	(a1),d1
.p:	move.w	d1,-(sp)
	move.l	a3,a0
	move.w	d4,d0
	bsr	brief_replique
	move.w	(sp)+,d0
	bsr	brief_replique_jouer
	movem.l	(sp)+,d4/a3
	rts

; fin de la scene 4 : ecran rempli de 2E16 des lignes 4 a 151 (descripteur LOCAUX + $12)
brief_fin_plan:
	lea	C_ECRAN(a5),a0
	lea	LOCAUX+$12(a5),a1
	moveq	#16-1,d0
.c:	move.b	(a0)+,(a1)+
	dbra	d0,.c
	lea	LOCAUX+$12(a5),a0
	clr.w	4(a0)
	move.w	#4,6(a0)
	move.w	#319,8(a0)
	move.w	#$97,$a(a0)
	move.w	#LOCAUX+$12,p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2E16(a5),d0
	move.w	d0,p_coul
	bra	tm_remplir

; d0.w = serie, d1.w = numero : avant le briefing (comme l'original a son debut), donnees de la
; mission (0x3601a) et points de navigation (0x31c3e), que le plan montre
brief_preparer:
	bsr	F_3601a
	bra	F_31c3e

; scene 4 (0x3633b, 0x32c84) : zone de la scene effacee (2E16), point choisi 660D = [1659], plan de
; navigation (carte.i) : l'original le dessine hors ecran et le recopie en y = 4 ; ici a l'ecran a
; partir de la ligne 4 (descripteur de la scene garde et rendu ; police 2 rendue : 0x7550)
brief_plan:
	movem.l	d4,-(sp)
	move.b	$2E16(a5),d0
	bsr	brief_remplir
	move.b	$1659+1(a5),$660D(a5)
	lea	BR_SCENE(a5),a0
	lea	brief_desc,a1
	moveq	#16-1,d0
.s:	move.b	(a0)+,(a1)+
	dbra	d0,.s
	move.l	#POIGNEE_CADRE,$117C(a5)
	lea	BR_SCENE(a5),a0
	lea	.desc(pc),a1
	moveq	#8-1,d0
.d:	move.w	(a1)+,(a0)+
	dbra	d0,.d
	move.b	$2E16(a5),d0
	bsr	brief_remplir
	moveq	#0,d4			; (0x22b25 : positions des points de vaisseau)
.p:	move.b	NAV_N(a5),d0
	ext.w	d0
	cmp.w	d0,d4
	bge.s	.c
	move.w	d4,d0
	bsr	F_22b25
	addq.w	#1,d4
	bra.s	.p
.c:	move.w	#$12C4,d0		; "Briefing Nav Map"
	bsr	carte_32a62
	clr.l	$9EBC(a5)
	lea	brief_desc,a0
	lea	BR_SCENE(a5),a1
	moveq	#16-1,d0
.r:	move.b	(a0)+,(a1)+
	dbra	d0,.r
	movem.l	(sp)+,d4
	rts
.desc:	dc.w	$A000,TABLE_VGA+8,0,0,$103,$9B,0,$A000

; a1 = replique, a2 = texte, d0.w = scene de la precedente (-1 au debut) : 1659 = 3e octet (sauf
; FE), scene redessinee si elle change (le plan : a chaque replique), sous-titre
brief_replique_jouer:
	movem.l	a1-a2,-(sp)
	move.b	2(a1),d1
	cmp.b	#$FE,d1
	beq.s	.c
	ext.w	d1
	move.w	d1,$1659(a5)
.c:	moveq	#0,d1
	move.b	(a1),d1
	cmp.w	#BR_PLAN,d0		; (on quitte le plan : lignes 4 a 151 effacees, 0x3633b)
	bne.s	.c1
	cmp.w	#BR_PLAN,d1
	beq.s	.c1
	movem.l	d0-d1,-(sp)
	bsr	brief_fin_plan
	movem.l	(sp)+,d0-d1
.c1:	cmp.w	#BR_PLAN,d1
	bne.s	.c2
	bsr	brief_plan		; (a chaque replique : le point choisi suit 1659)
	bra.s	.t
.c2:	cmp.w	d1,d0
	beq.s	.t
	move.w	d1,d0
	bsr	brief_scene
.t:	movem.l	(sp)+,a1-a2
	bra	brief_sous_titre

; --- scenes (premiere image ; modele : briefing.py, verif_scenes.py) -----------------------------

; image d2.l / d3.w en (d0.w, d1.w) au tampon de la scene. Modifie d0-d1/a0-a1.
brief_image:
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	d2,p_img
	move.w	d3,p_idx
	bra	tm_image

; tampon de la scene rempli de la couleur (octet) d0. Modifie d0-d1/a0-a1.
brief_remplir:
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	and.w	#$ff,d0
	move.w	d0,p_coul
	bra	tm_remplir

; 0x35151 : d0.w = pilote p du public, d1.w = trame f, d2.w = v : tete (SUPERTM, image [1379]
; (+ v si v < [137A]), angle 14E8 + 0x18 p + 2 f, echelle [1376], decalages 1428 / 1488 + 0xC p + f)
; puis corps (image f, sans angle) ; rien si absent (1378 = 0)
brief_pilote:
	ENTREE
	move.w	d1,d5			; f
	move.w	d0,d4
	lsl.w	#4,d0
	lea	$136E(a5,d0.w),a2
	tst.b	$a(a2)
	beq	.f
	move.b	$b(a2),d7
	ext.w	d7
	move.b	$c(a2),d0
	ext.w	d0
	cmp.w	d2,d0
	ble.s	.n
	add.w	d2,d7
.n:	move.w	d4,d0
	mulu	#$18,d0
	add.w	d5,d0
	add.w	d5,d0
	move.w	$14E8(a5,d0.w),p_angle
	move.w	d4,d0
	mulu	#$C,d0
	add.w	d5,d0
	move.b	$1428(a5,d0.w),d1
	ext.w	d1
	add.w	4(a2),d1
	move.w	d1,p_x
	move.b	$1488(a5,d0.w),d1
	ext.w	d1
	add.w	6(a2),d1
	move.w	d1,p_y
	move.w	#BR_SCENE,p_desc
	clr.w	p_dclip
	move.l	$9872(a5),p_img
	move.w	d7,p_idx
	move.w	8(a2),p_ech
	clr.w	p_drap
	bsr	su_dessiner
	move.w	(a2),p_x
	move.w	2(a2),d0
	add.w	#$A,d0
	move.w	d0,p_y
	move.l	$987E(a5),p_img
	move.w	d5,p_idx
	clr.w	p_angle
	move.w	8(a2),p_ech
	clr.w	p_drap
	bsr	su_dessiner
.f:	SORTIE

; salle : d0.w = image de l'ecran mural, d1.w = 1 : v du public lu dans sa table [137B] (trame 0),
; 0 : v = 0 (0x33c57, 0x33da0, 0x33e5e)
brief_salle:
	ENTREE
	move.w	d0,d6
	move.w	d1,d7
	lea	$987E(a5),a0		; (public rendu par une scene du commandant : recharge)
	moveq	#4,d0
	bsr	.c
	lea	$9872(a5),a0
	moveq	#5,d0
	bsr	.c
	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#0,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$3C,d1
	move.l	$975A(a5),d2
	move.w	d6,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$40,d1
	move.l	$975A(a5),d2
	moveq	#$16,d3
	bsr	brief_image
	moveq	#0,d4
.p:	moveq	#0,d2
	tst.w	d7
	beq.s	.v
	move.w	d4,d0
	lsl.w	#4,d0
	moveq	#0,d1
	move.w	$137B(a5,d0.w),d1
	move.b	(a5,d1.l),d2
	ext.w	d2
.v:	move.w	d4,d0
	moveq	#0,d1
	bsr	brief_pilote
	addq.w	#1,d4
	cmp.w	#8,d4
	blt.s	.p
	SORTIE
.c:	tst.l	(a0)
	bne.s	.cf
	add.l	#POIGNEE_BRIEF,d0
	move.l	d0,(a0)
.cf:	rts

; commandant devant l'ecran (0x35061, 0x34037) : d0.w = son image (bloc 2 de BRIEFING.VGA)
brief_commandant:
	move.l	d4,-(sp)
	move.w	d0,d4
	clr.l	$9888(a5)		; (images rendues)
	clr.l	$987E(a5)
	clr.l	$9872(a5)
	move.l	#POIGNEE_BRIEF+2,$9888(a5)
	move.w	#-$60,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#1,d3
	bsr	brief_image
	move.w	#$E0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#2,d3
	bsr	brief_image
	move.w	#$F0,d0
	moveq	#$7F,d1
	move.l	$9888(a5),d2
	move.w	d4,d3
	bsr	brief_image
	move.w	#$FC,d0
	moveq	#$7F,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	move.l	(sp)+,d4
	rts

; gros plan du parleur d0.w (0x357c2, 0x35b0c(-1, -1)) : fond [165D] (selon 1659), visage (TALKING.VGA
; bloc si, image 0), avant-plans [9AE0] (1659 = 5, 6) ; zoom (1659 = 2, 8), effet ou accessoire : non
; modelises
brief_visage:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4			; si
	move.w	$1659(a5),d5		; c
	cmp.w	#2,d5
	beq	.nm
	cmp.w	#8,d5
	beq	.nm
	moveq	#-1,d0
	cmp.w	#13,d5
	bhi.s	.f0
	move.b	.fonds(pc,d5.w),d0
	ext.w	d0
.f0:	move.w	d0,$165D(a5)
	cmp.w	$165B(a5),d4
	beq.s	.l
	clr.l	$9888(a5)
.l:	tst.l	$9888(a5)
	bne.s	.l2
	moveq	#0,d0
	move.w	d4,d0
	add.l	#POIGNEE_VISAGE,d0
	move.l	d0,$9888(a5)
.l2:	move.w	d4,$165B(a5)
	tst.l	$9890(a5)
	bne.s	.l3
	move.l	#POIGNEE_VISAGE+$B,$9890(a5)
.l3:	move.w	d4,d0
	lsl.w	#3,d0
	lea	$12EA(a5,d0.w),a0
	move.w	(a0)+,$98A4(a5)
	move.w	(a0)+,$98A6(a5)
	move.w	(a0)+,$98A0(a5)
	move.w	(a0)+,$98A2(a5)
	cmp.w	#1,$165F(a5)
	beq	.nm
	tst.w	$1661(a5)
	bne	.nm
	move.w	$9770(a5),d0
	cmp.w	#3,d0
	bne.s	.t1
	move.b	C_FOND(a5),d0
	bsr	brief_remplir
	bra.s	.v
.t1:	cmp.w	#5,d0
	bhi.s	.t2
	move.w	$165D(a5),d3
	cmp.w	#-1,d3
	beq.s	.t2
	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	bsr	brief_image
	bra.s	.v
.t2:	move.b	$2E16(a5),d0
	bsr	brief_remplir
.v:	moveq	#0,d0
	moveq	#0,d1
	move.l	$9888(a5),d2
	moveq	#0,d3
	bsr	brief_image
	cmp.w	#5,d5
	beq.s	.a5
	cmp.w	#6,d5
	bne.s	.f
	moveq	#0,d0
	moveq	#0,d1
	move.l	$9AE0(a5),d2
	moveq	#$A,d3
	bsr	brief_image
	moveq	#$B,d3
	bra.s	.a
.a5:	moveq	#$A,d3
.a:	moveq	#0,d0
	moveq	#0,d1
	move.l	$9AE0(a5),d2
	bsr	brief_image
.f:	movem.l	(sp)+,d4-d5
	rts
.nm:	NONMOD	139			; (gros plan : zoom, effet ou accessoire)
.fonds:	dc.b	4,5,-1,1,2,-1,-1,-1,-1,2,0,1,0,1

; d0.w = scene : premiere image (0 salle et ecran mural, 1 salle, 5 fin, 2 et 3 commandant devant
; l'ecran, 20 a 30 gros plan) ; autres : non modelisees
brief_scene:
	cmp.w	#20,d0
	blt.s	.s
	cmp.w	#30,d0
	bgt.s	.nm
	sub.w	#20,d0
	bra	brief_visage
.s:	tst.w	d0
	bne.s	.s1
	moveq	#0,d0
	moveq	#1,d1
	bra	brief_salle
.s1:	cmp.w	#1,d0
	bne.s	.s5
	moveq	#$15,d0
	moveq	#0,d1
	bra	brief_salle
.s5:	cmp.w	#5,d0
	bne.s	.s2
	moveq	#0,d0
	moveq	#0,d1
	bra	brief_salle
.s2:	cmp.w	#2,d0
	bne.s	.s3
	moveq	#0,d0
	bsr	brief_commandant
	clr.l	$9888(a5)		; (rendu apres l'image : 0x35061)
	rts
.s3:	cmp.w	#3,d0
	bne.s	.nm
	move.b	$15FA(a5),d0
	ext.w	d0
	bra	brief_commandant
.nm:	NONMOD	139			; (scene du briefing)

; a1 = replique, a2 = texte : zone du sous-titre (y 160 a 199) effacee, texte centre (police 0,
; couleur du parleur [2E34 + 2 p]) ; contexte et descripteur dans LOCAUX (copies de 9EE6 et 9EA2)
brief_sous_titre:
	ENTREE
	move.l	a1,a3
	move.l	a2,a4
	lea	C_ECRAN(a5),a0
	lea	LOCAUX+$12(a5),a1
	moveq	#16-1,d0
.c1:	move.b	(a0)+,(a1)+
	dbra	d0,.c1
	lea	LOCAUX+$12(a5),a0
	clr.w	4(a0)
	move.w	#BR_Y,6(a0)
	move.w	#319,8(a0)
	move.w	#199,$a(a0)
	move.w	#LOCAUX+$12,p_desc
	clr.w	p_dclip
	clr.w	p_coul
	bsr	tm_remplir
	lea	$9EE6(a5),a0
	lea	LOCAUX(a5),a1
	moveq	#17-1,d0
.c2:	move.b	(a0)+,(a1)+
	dbra	d0,.c2
	move.w	#LOCAUX+$12,LOCAUX(a5)
	tst.l	$9EB4(a5)		; police 0 (poignee : fichier 0, bloc 0), gardee en 9EB4
	bne.s	.p
	move.l	#$01000001,$9EB4(a5)
.p:	move.l	$9EB4(a5),LOCAUX+6(a5)
	moveq	#0,d0
	move.b	1(a3),d0		; parleur
	add.w	d0,d0
	move.w	$2E34(a5,d0.w),d0
	move.b	d0,LOCAUX+$a(a5)
	move.l	a4,a0
	bsr	brief_codes
	move.w	#CHIFFRES,d0
	move.w	#LOCAUX,d1
	moveq	#0,d2
	move.w	#BR_Y,d3
	moveq	#2,d4
	bsr	txt_7597
	SORTIE

; 0x355e4 : a0 = texte (adresse) -> CHIFFRES, codes remplaces : $C indicatif du joueur ([C240] + 0xE),
; $N / $P son nom, $R son grade (17BE ; '.' double evite), $S serie (9574), $T heure ([9556] : %02d:%02d
; des octets heure, minutes), $D date ([9558] : %03d.%03d de l'annee puis du jour), $E (12E8, 12E6),
; $K / $L (9E12, 9E16 : %d) ; A, W : non modelises ; autre : rien
brief_codes:
	ENTREE
	lea	CHIFFRES(a5),a1
	moveq	#0,d7
	move.w	$C240(a5),d7		; fiche du joueur
.l:	move.b	(a0)+,d0
	beq	.fin
	cmp.b	#'$',d0
	beq.s	.code
	move.b	d0,(a1)+
	bra.s	.l
.code:	move.b	(a0)+,d0
	beq	.fin
	cmp.b	#'C',d0
	bne.s	.n
	lea	$E(a5,d7.l),a2
	bsr	.cat
	bra.s	.l
.n:	cmp.b	#'N',d0
	beq.s	.np
	cmp.b	#'P',d0
	bne.s	.r
.np:	lea	(a5,d7.l),a2
	bsr	.cat
	bra.s	.l
.r:	cmp.b	#'R',d0
	bne.s	.s
	move.w	$1E(a5,d7.l),d1
	add.w	d1,d1
	moveq	#0,d2
	move.w	$17BE(a5,d1.w),d2
	lea	(a5,d2.l),a2
	bsr	.cat
	cmp.b	#'.',-1(a1)
	bne.s	.l
	cmp.b	#'.',(a0)
	bne.s	.l
	subq.l	#1,a1
	bra.s	.l
.s:	cmp.b	#'S',d0
	bne.s	.t
	lea	$9574(a5),a2
	bsr	.cat
	bra	.l
.t:	cmp.b	#'T',d0
	bne.s	.d
	moveq	#0,d2
	move.w	$9556(a5),d2
	lea	(a5,d2.l),a2
	move.b	(a2),d0
	ext.w	d0
	moveq	#2,d1
	bsr	brief_dec
	move.b	#':',(a1)+
	move.b	1(a2),d0
	ext.w	d0
	moveq	#2,d1
	bsr	brief_dec
	bra	.l
.d:	cmp.b	#'D',d0
	bne.s	.e
	moveq	#0,d2
	move.w	$9558(a5),d2
	lea	(a5,d2.l),a2
	move.w	2(a2),d0
	moveq	#3,d1
	bsr	brief_dec
	move.b	#'.',(a1)+
	move.w	(a2),d0
	moveq	#3,d1
	bsr	brief_dec
	bra	.l
.e:	cmp.b	#'E',d0
	bne.s	.k
	move.w	$12E8(a5),d0
	moveq	#3,d1
	bsr	brief_dec
	move.b	#'.',(a1)+
	move.w	$12E6(a5),d0
	moveq	#3,d1
	bsr	brief_dec
	bra	.l
.k:	cmp.b	#'K',d0
	bne.s	.k2
	move.w	$9E12(a5),d0
	moveq	#0,d1
	bsr	brief_dec
	bra	.l
.k2:	cmp.b	#'L',d0
	bne.s	.a
	move.w	$9E16(a5),d0
	moveq	#0,d1
	bsr	brief_dec
	bra	.l
.a:	cmp.b	#'A',d0
	beq.s	.nm
	cmp.b	#'W',d0
	beq.s	.nm
	bra	.l
.fin:	clr.b	(a1)
	SORTIE
.cat:	move.b	(a2)+,(a1)+		; a2 ajoute en a1 (a1 : sur le 0 final)
	bne.s	.cat
	subq.l	#1,a1
	rts
.nm:	NONMOD	138			; (code $A ou $W du briefing)

; d0.w = valeur (signee), d1.w = largeur (zeros a gauche, signe compris ; 0 : sans) : chiffres
; ajoutes en a1 (comme printf %0nd). Modifie d0-d1.
brief_dec:
	movem.l	d2-d3/a2,-(sp)
	ext.l	d0
	lea	brief_chiffres+8,a2
	moveq	#0,d2			; signe
	tst.l	d0
	bpl.s	.p
	neg.l	d0
	moveq	#1,d2
.p:	moveq	#0,d3			; chiffres
.c:	divu	#10,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a2)
	addq.w	#1,d3
	clr.w	d0
	swap	d0
	tst.w	d0
	bne.s	.c
.z:	move.w	d3,d0
	add.w	d2,d0
	cmp.w	d1,d0
	bge.s	.g
	move.b	#'0',-(a2)
	addq.w	#1,d3
	bra.s	.z
.g:	tst.w	d2
	beq.s	.k
	move.b	#'-',-(a2)
	addq.w	#1,d3
.k:	subq.w	#1,d3
.cp:	move.b	(a2)+,(a1)+
	dbra	d3,.cp
	clr.b	(a1)
	movem.l	(sp)+,d2-d3/a2
	rts

	section	bss
brief_chiffres:	ds.b	8
brief_desc:	ds.b	16		; (descripteur de la scene garde pendant le plan)
	section	text
