; briefing.i - briefing d'une mission de la campagne (modele : tools-py/wc/briefing.py) : les
; repliques de BRIEFING.000, scenes (salle, commandant, gros plans, plan de navigation) et leurs
; animations, sous-titres. Sous-titre comme l'original (verif_briefing.py : 24 repliques sur 24 au
; pixel pres) : police 0 de FONTS.FNT (gardee en 9EB4), paragraphe centre en y = 160, couleur du
; parleur (table 2E34), codes remplaces (0x355e4). Animations (verif_anim.py) : brief_pas, un pas par
; retour de balayage du VGA de l'original (70 Hz), durees en ticks de 60 Hz (pas = duree x 7 / 6).
; Donnees : mission.bin, 6e partie (make_mission.py) : par mission, serie, numero, nombre de
; repliques, taille des chaines (octets) ; repliques de 12 octets (scene, parleur, c, 0, duree en
; ticks de 60 Hz, decalages du texte, de la phonetique, de l'animation) ; chaines. A inclure apres
; cockpit.i (LOCAUX, CHIFFRES) et ia.i (m_hasard).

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
	bra.s	br_mission
; d0.w = serie, d1.w = numero -> a0 = debriefing du commandant (meme format). Modifie d2-d3.
debrief_mission:
	move.l	donnees_mission+24,d2
br_mission:
	lea	donnees_mission,a0
	add.l	d2,a0
	move.w	(a0)+,d2		; nombre de missions
	bra.s	.t
.l:	cmp.w	(a0),d0
	bne.s	.s
	cmp.w	2(a0),d1
	beq.s	.f
.s:	move.w	4(a0),d3
	mulu	#14,d3
	add.w	6(a0),d3
	lea	8(a0,d3.w),a0
.t:	dbra	d2,.l
	sub.l	a0,a0
.f:	rts

; a0 = briefing, d0.w = k -> a1 = replique k, a2 = son texte, a0 = ses chaines. Modifie d1.
brief_replique:
	move.w	d0,d1
	mulu	#14,d1
	lea	8(a0,d1.l),a1
	move.w	4(a0),d1
	mulu	#14,d1
	lea	8(a0,d1.l),a0
	moveq	#0,d1
	move.w	6(a1),d1
	lea	(a0,d1.l),a2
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
	lea	$988C(a5),a0		; (images : fonds, ecran mural, gestes, corps, tetes)
	moveq	#0,d0
	bsr.s	.c
	lea	$975A(a5),a0
	moveq	#1,d0
	bsr.s	.c
	lea	$975E(a5),a0
	moveq	#3,d0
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

; a0 = briefing, d0.w = k : replique k prete a etre jouee (brief_pas ; scene de la precedente : -1
; pour la premiere)
brief_jouer:
	movem.l	d4/a3,-(sp)
	move.l	a0,a3
	move.w	d0,d4
	moveq	#-1,d1			; (scene precedente : celle de la derniere replique jouee ; les
	tst.w	d0			;  conditions du debriefing sautent des repliques)
	beq.s	.p
	move.w	br_dern,d1
.p:	move.w	d1,br_prec
	move.l	a3,a0
	move.w	d4,d0
	bsr	brief_replique
	move.l	a1,br_rep
	move.l	a2,br_txt
	moveq	#0,d0
	move.w	8(a1),d0
	lea	(a0,d0.l),a2
	move.l	a2,br_phon
	move.w	10(a1),d0
	lea	(a0,d0.l),a2
	move.l	a2,br_anim
	moveq	#0,d0
	move.b	(a1),d0
	cmp.b	#$ff,d0			; accessory : bit 0x40 of the scene (1661 ; 0xff : unchanged)
	beq.s	.ac
	clr.w	$1661(a5)
	btst	#6,d0
	beq.s	.ac
	move.w	#1,$1661(a5)
.ac:	moveq	#$3f,d1			; (au-dela de 0x3b, 6 bits : pas de preparation, la scene de la
	and.w	d0,d1			;  precedente continue ; 255 : suite d'un gros plan)
	cmp.w	#$3b,d1
	bls.s	.sc
	move.w	br_prec,d1
.sc:	move.w	d1,br_scene
	move.w	d1,br_dern
	move.b	1(a1),d0		; couleur du parleur en 9886 (0xff : celle du precedent)
	cmp.b	#$ff,d0
	beq.s	.cp
	and.w	#$ff,d0
	add.w	d0,d0
	move.w	$2E34(a5,d0.w),$9886(a5)
.cp:
	move.w	4(a1),d0
	mulu	#7,d0			; (pas de 70 Hz)
	divu	#6,d0
	move.w	d0,br_duree
	clr.w	br_phase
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

; salle : d0.w = image de l'ecran mural, d1.w = trame si >= 0 : v du public lu dans sa table
; ([137B] + si), -1 : v = 0 (0x33c57, 0x33da0, 0x33e5e)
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
	bmi.s	.v
	move.w	d4,d0
	lsl.w	#4,d0
	moveq	#0,d1
	move.w	$137B(a5,d0.w),d1
	add.w	d7,d1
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
	beq.s	.st
	cmp.w	#8,d5
	beq.s	.st
	moveq	#-1,d0
	cmp.w	#13,d5
	bhi.s	.f0
	move.b	.fonds(pc,d5.w),d0
	ext.w	d0
.f0:	move.w	d0,$165D(a5)
	bra.s	.f1
.st:	move.w	d5,d0			; stars behind the character (the bar) : 2 : background 0, stars in
	lsr.w	#3,d0			;  the scene cut at y 0x4C (9D46) ; 8 : background 1, stars in the
	move.w	d0,$165D(a5)		;  whole scene
	moveq	#0,d0
	bsr	f_3eeda
	move.w	#BR_SCENE,d0
	cmp.w	#2,d5
	bne.s	.s8
	lea	BR_SCENE(a5),a0
	lea	$9D46(a5),a1
	moveq	#16-1,d0
.sc:	move.b	(a0)+,(a1)+
	dbra	d0,.sc
	move.w	#$4C,$9D50(a5)
	move.w	#$9D46,d0
.s8:	moveq	#-1,d1
	moveq	#$10,d2
	bsr	fu_etoiles_init
	move.w	#1,$165F(a5)
.f1:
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
	movem.l	(sp)+,d4-d5
	moveq	#-1,d0
	moveq	#-1,d1
	bra	brief_visage_image
.fonds:	dc.b	4,5,-1,1,2,-1,-1,-1,-1,2,0,1,0,1

; 0x35b0c : d0.w = bouche, d1.w = yeux : image d'un gros plan : fond (selon [9770] et [165D]), visage
; [9888] image 0, yeux (image yeux + 0xB en (98A4, 98A6)) et bouche (image bouche + 1 en (98A0,
; 98A2)) si > -1, accessory ([9890] image max(165B, 1), 1661), avant-plans [9AE0] (1659 = 5 : image
; 10 ; 6 : 10 et 11) ; stars first when 165F (0x3b07b)
brief_visage_image:
	movem.l	d4-d7,-(sp)
	move.w	d0,d6
	move.w	d1,d7
	move.w	$1659(a5),d5
	cmp.w	#1,$165F(a5)
	bne.s	.e
	bsr	fu_etoiles
.e:	move.w	$9770(a5),d0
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
	tst.w	d7
	bmi.s	.b
	move.w	$98A4(a5),d0
	move.w	$98A6(a5),d1
	move.l	$9888(a5),d2
	moveq	#$B,d3
	add.w	d7,d3
	bsr	brief_image
.b:	tst.w	d6
	bmi.s	.o
	move.w	$98A0(a5),d0
	move.w	$98A2(a5),d1
	move.l	$9888(a5),d2
	moveq	#1,d3
	add.w	d6,d3
	bsr	brief_image
.o:	tst.w	$1661(a5)
	beq.s	.o2
	moveq	#0,d0
	moveq	#0,d1
	move.l	$9890(a5),d2
	move.w	$165B(a5),d3
	cmp.w	#1,d3
	bge.s	.o1
	moveq	#1,d3
.o1:	bsr	brief_image
.o2:	cmp.w	#5,d5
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
.f:	movem.l	(sp)+,d4-d7
	rts

; d0.w = scene : premiere image (0 salle et ecran mural, 1 salle, 5 fin, 2 et 3 commandant devant
; l'ecran, 20 a 30 gros plan) ; autres : non modelisees
; --- debriefing du commandant (0x35cf8) ------------------------------------------------------------
; d0.w = serie, d1.w = numero : avant les repliques : donnees de la mission (0x3601a), scene et contexte
; des sous-titres (0x542b, 0x54aa ; A98E rempli de 2E16), salle (BRIEFING.VGA bloc 6 en [988C]),
; repliques du debriefing (db_m). (Musique : sans effet ici.)
debrief_debut:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_3601a
	bsr	db_542b
	bsr	F_54aa
	move.w	$a82a(a5),p_desc
	clr.w	p_dclip
	moveq	#0,d0
	move.b	$2e16(a5),d0
	move.w	d0,p_coul
	bsr	tm_remplir
	move.w	#$a82a,TX_CTX(a5)
	move.l	#POIGNEE_BRIEF+6,$988C(a5)
	move.w	d4,d0
	move.w	d5,d1
	bsr	debrief_mission
	move.l	a0,db_m
	SORTIE

; d0.w = k -> d0.w = replique jouee (conditions : brief_condition, sauts sans jouer), -1 a la fin ;
; la replique est prete (brief_jouer).
debrief_replique:
	ENTREE
	move.w	d0,d4
.l:	move.l	db_m,a0
	move.w	d4,d0
	bsr	brief_replique
	cmp.b	#BR_FIN,(a1)
	beq.s	.fin
	moveq	#0,d0
	move.w	12(a1),d0		; condition
	tst.b	(a0,d0.l)
	beq.s	.j
	lea	(a0,d0.l),a0
	bsr	brief_condition
	tst.w	d0
	bmi.s	.j
	cmp.w	d4,d0
	beq.s	.j
	move.w	d0,d4
	bra.s	.l
.j:	move.l	db_m,a0
	move.w	d4,d0
	bsr	brief_jouer
	move.w	d4,d0
	SORTIE
.fin:	moveq	#-1,d0
	SORTIE

; apres les repliques : salle rendue, scene rendue, decoupe de l'ecran entier (0x5490).
debrief_fin:
	clr.l	$988C(a5)
	clr.w	$9ed6(a5)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	rts

; a0 = condition (octets, 0 a la fin) -> d0.w = replique visee par la premiere operation vraie, ou -1
; (0x3455c ; operations : briefing.condition). Garde les autres registres.
brief_condition:
	movem.l	d1-d7/a0-a2,-(sp)
	move.l	a0,a2
.op:	moveq	#0,d4
	move.b	(a2)+,d4
	beq	.non
	cmp.w	#1,d4			; aller
	bne.s	.o2
	bsr	.nb
	bra	.oui
.o2:	lea	.deux(pc),a1		; operations a deux nombres
.o2l:	move.b	(a1)+,d0
	beq.s	.un
	cmp.b	d0,d4
	bne.s	.o2l
	bsr	.nb
	move.w	d0,d5			; a
	bsr	.nb
	move.w	d0,d6			; n
	bsr	.deux_v
	tst.w	d0
	bne	.vrai
	bra.s	.op
.un:	cmp.w	#6,d4
	blt.s	.op
	cmp.w	#38,d4
	bgt.s	.op
	bsr	.nb
	move.w	d0,d6
	bsr	.un_v
	tst.w	d0
	bmi.s	.op			; (sans effet)
	bne	.vrai
	bra.s	.op
.vrai:	move.w	d6,d0
.oui:	movem.l	(sp)+,d1-d7/a0-a2
	rts
.non:	moveq	#-1,d0
	bra.s	.oui
.deux:	dc.b	2,3,4,5,11,12,27,28,29,30,31,32,33,34,0
	even

; nombre suivant (jusqu'a ',' ou ')', 0x34518 / atoi) -> d0.w ; a2 avance apres le separateur
.nb:	moveq	#0,d0
	moveq	#0,d1			; signe
.nl:	moveq	#0,d2
	move.b	(a2)+,d2
	cmp.b	#',',d2
	beq.s	.nf
	cmp.b	#')',d2
	beq.s	.nf
	cmp.b	#'-',d2
	bne.s	.nc
	moveq	#1,d1
	bra.s	.nl
.nc:	sub.b	#'0',d2
	bcs.s	.nl
	cmp.b	#9,d2
	bhi.s	.nl
	mulu	#10,d0
	add.w	d2,d0
	bra.s	.nl
.nf:	tst.w	d1
	beq.s	.nr
	neg.w	d0
.nr:	rts

; d4 = operation, d5 = a -> d0.w = 1 vrai, 0 faux
.deux_v:
	cmp.w	#2,d4
	bne.s	.d3
	cmp.w	$c27e(a5),d5
	bgt	.v1
	bra	.v0
.d3:	cmp.w	#3,d4
	bne.s	.d4
	cmp.w	$c27e(a5),d5
	ble	.v1
	bra	.v0
.d4:	cmp.w	#11,d4			; objectif a (D25E + 0x19 a) : bit 1, bit 2
	beq.s	.dob
	cmp.w	#12,d4
	beq.s	.dob
	cmp.w	#27,d4
	beq.s	.dob
	cmp.w	#28,d4
	beq.s	.dob
	cmp.w	#31,d4			; drapeaux de l'ailier a (C270 + a)
	bge.s	.dfl
	move.w	d5,d0			; 4, 5, 29, 30 : etat de l'ailier a (0x344c2)
	bsr	.ailier
	cmp.w	#4,d4
	bne.s	.d5
	cmp.w	#3,d0
	bne	.v1
	bra	.v0
.d5:	cmp.w	#5,d4
	bne.s	.d29
	cmp.w	#3,d0
	beq	.v1
	bra	.v0
.d29:	cmp.w	#29,d4
	bne.s	.d30
	cmp.w	#2,d0
	beq	.v1
	bra	.v0
.d30:	cmp.w	#1,d0
	beq	.v1
	bra	.v0
.dob:	move.w	d5,d0
	muls	#$19,d0
	add.w	#$d25e,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d0
	moveq	#2,d1
	cmp.w	#27,d4
	blt.s	.dob2
	moveq	#4,d1
.dob2:	and.b	d1,d0
	cmp.w	#11,d4
	beq.s	.dnul
	cmp.w	#28,d4
	beq.s	.dnul
	tst.b	d0
	bne	.v1
	bra	.v0
.dnul:	tst.b	d0
	beq	.v1
	bra	.v0
.dfl:	move.w	d5,d0
	add.w	#$c270,d0
	and.l	#$ffff,d0
	move.b	(a5,d0.l),d0
	cmp.w	#31,d4
	bne.s	.f32
	btst	#0,d0
	beq	.v1
	bra	.v0
.f32:	cmp.w	#32,d4
	bne.s	.f33
	btst	#0,d0
	bne	.v1
	bra	.v0
.f33:	cmp.w	#33,d4
	bne.s	.f34
	and.b	#3,d0
	beq	.v1
	bra	.v0
.f34:	btst	#1,d0
	bne	.v1
.v0:	moveq	#0,d0
	rts
.v1:	moveq	#1,d0
	rts

; d0.w = ailier p -> d0.w = son etat (0x344c2 : 3 vivant, 1 mort pendant cette mission, 2 avant ;
; plus tard : C255)
.ailier:
	add.w	d0,d0
	move.w	$c260(a5,d0.w),d1
	bne.s	.a1
	moveq	#3,d0
	rts
.a1:	move.b	$c256(a5),d0
	ext.w	d0
	lsl.w	#2,d0
	move.b	$c255(a5),d2
	ext.w	d2
	add.w	d2,d0
	cmp.w	d1,d0
	bne.s	.a2
	moveq	#1,d0
	rts
.a2:	bgt.s	.a3
	move.w	d2,d0
	rts
.a3:	moveq	#2,d0
	rts

; d4 = operation (6 a 38, un nombre) -> d0.w = 1 vrai, 0 faux, -1 sans effet
.un_v:
	move.w	d4,d0
	sub.w	#6,d0
	add.w	d0,d0
	move.w	.ut(pc,d0.w),d0
	jmp	.ut(pc,d0.w)
.ut:	dc.w	.u6-.ut,.u7-.ut,.u8-.ut,.u9-.ut,.u10-.ut,.ux-.ut,.ux-.ut,.u13-.ut,.u14-.ut
	dc.w	.u15-.ut,.u16-.ut,.u17-.ut,.u18-.ut,.u19-.ut,.u20-.ut,.u21-.ut,.u22-.ut,.u23-.ut
	dc.w	.u24-.ut,.u25-.ut,.u26-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut,.ux-.ut
	dc.w	.ux-.ut,.u35-.ut,.u36-.ut,.u37-.ut,.u38-.ut
.ux:	moveq	#-1,d0
	rts
.u6:	tst.w	$9e12(a5)
	beq	.w1
	bra	.w0
.u7:	tst.w	$9e12(a5)
	bne	.w1
	bra	.w0
.u8:	tst.w	$9e16(a5)
	beq	.w1
	bra	.w0
.u9:	tst.w	$9e16(a5)
	bne	.w1
	bra	.w0
.u10:	tst.w	$2ffa(a5)
	beq	.w1
	bra	.w0
.u13:	cmp.w	#4,$976e(a5)
	beq	.w1
	bra	.w0
.u14:	cmp.w	#3,$976e(a5)
	blt	.w1
	bra	.w0
.u15:	cmp.w	#3,$976e(a5)
	beq	.w1
	bra	.w0
.u16:	cmp.w	#1,$2ffc(a5)
	bne	.w1
	bra	.w0
.u17:	tst.w	$2ffe(a5)
	beq	.w1
	bra	.w0
.u18:	cmp.w	#1,$2ffe(a5)
	bne	.w0
	cmp.w	#1,$c27a(a5)
	beq	.w1
	bra	.w0
.u19:	cmp.w	#1,$3000(a5)
	bne	.w1
	bra	.w0
.u20:	tst.w	$c242(a5)
	bne	.w1
	bra	.w0
.u21:	cmp.w	#2,$c242(a5)
	bne	.w1
	bra	.w0
.u22:	cmp.w	#3,$c242(a5)
	bne	.w1
	bra	.w0
.u23:	cmp.w	#1,$c242(a5)
	bne	.w1
	bra	.w0
.u24:	cmp.w	#1,$c242(a5)
	beq	.w0
	move.w	$c242(a5),d0
	cmp.w	$3002(a5),d0
	blt	.w1
	bra	.w0
.u25:	cmp.w	#1,$c242(a5)
	beq	.w1
	move.w	$c242(a5),d0
	cmp.w	$3002(a5),d0
	bge	.w1
	bra	.w0
.u26:	cmp.w	#1,$2ffe(a5)
	bne	.w0
	cmp.w	#1,$c27a(a5)
	bgt	.w1
	bra	.w0
.u35:	bsr	fm_points		; (d0 possibles, d1 remplis)
	cmp.w	d0,d1
	beq	.w1
	bra	.w0
.u36:	bsr	fm_points
	cmp.w	d0,d1
	blt	.w1
	bra	.w0
.u37:	bsr	.tous
	bne	.w1
	bra	.w0
.u38:	bsr	.tous
	beq	.w1
.w0:	moveq	#0,d0
	rts
.w1:	moveq	#1,d0
	rts
; -> Z = 0 si les objectifs 0 a BD18 - 1 sont tous remplis (0x34494)
.tous:	moveq	#0,d1
	lea	$d25e(a5),a1
.tl:	move.b	$bd18(a5),d2
	ext.w	d2
	cmp.w	d2,d1
	bge.s	.tv
	btst	#1,(a1)
	beq.s	.tf
	lea	$19(a1),a1
	addq.w	#1,d1
	bra.s	.tl
.tv:	moveq	#1,d0
	rts
.tf:	moveq	#0,d0
	rts

; 0x3422f : salle du debriefing (BRIEFING.VGA bloc 6, [988C]) : fond (images 2, 3 en x [164F]),
; plans (4, 5 en [1651] ; 8 en [1657] ; 7 en [1653]), l'ailier de la serie (D90 : image D90 + 9, et 6,
; en [1655]) s'il est vivant (C260).
brief_salle_debrief:
	movem.l	d4,-(sp)
	move.l	$988C(a5),d2
	move.w	$164F(a5),d0
	moveq	#0,d1
	moveq	#2,d3
	bsr	brief_image
	move.w	$164F(a5),d0
	add.w	#$140,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	move.w	$1651(a5),d0
	subq.w	#1,d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#4,d3
	bsr	brief_image
	move.w	$1651(a5),d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#5,d3
	bsr	brief_image
	move.w	$1657(a5),d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#8,d3
	bsr	brief_image
	move.w	$D90(a5),d4		; ailier de la serie
	move.w	d4,d0
	add.w	d0,d0
	tst.w	$C260(a5,d0.w)
	bne.s	.m
	tst.w	d4
	beq.s	.a6
	bsr.s	.ai
.a6:	move.w	$1655(a5),d0
	moveq	#$20,d1
	move.l	$988C(a5),d2
	moveq	#6,d3
	bsr	brief_image
	tst.w	d4
	bne.s	.m
	bsr.s	.ai
.m:	move.w	$1653(a5),d0
	moveq	#$7f,d1
	move.l	$988C(a5),d2
	moveq	#7,d3
	bsr	brief_image
	movem.l	(sp)+,d4
	rts
.ai:	move.w	$1655(a5),d0
	moveq	#$20,d1
	move.l	$988C(a5),d2
	move.w	d4,d3
	add.w	#9,d3
	bra	brief_image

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
	moveq	#0,d1
	bra	brief_salle
.s1:	cmp.w	#1,d0
	bne.s	.s5
	moveq	#$15,d0
	moveq	#-1,d1
	bra	brief_salle
.s5:	cmp.w	#5,d0
	bne.s	.s2
	moveq	#0,d0
	moveq	#-1,d1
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
	move.b	1(a3),d0		; parleur (0xff : couleur du precedent, 9886)
	cmp.b	#$ff,d0
	bne.s	.pc
	move.w	$9886(a5),d0
	bra.s	.pd
.pc:	add.w	d0,d0
	move.w	$2E34(a5,d0.w),d0
.pd:	move.b	d0,LOCAUX+$a(a5)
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

; --- animations (modele : briefing.jouer ; verif_anim.py) ----------------------------------------

BR_IMAGE	equ	2		; brief_pas : image a montrer
BR_PAS		equ	1		; pas sans image
BR_LMAX		equ	128		; elements d'une liste (phonetique, animation : 67 au plus)

; Un pas de la replique preparee par brief_jouer (l'original : un retour de balayage du VGA, 70 Hz)
; -> d0 = BR_IMAGE, BR_PAS, ou 0 (replique finie). Premier pas : 1659, fin du plan, scene preparee si
; elle change (gros plans, commandant, salle : image montree), sous-titre ; puis l'animation de la
; scene ; enfin l'attente de la duree (0x7adb).
brief_pas:
	ENTREE
	move.w	br_phase,d0
	beq.s	.debut
	cmp.w	#1,d0
	beq	.anim
	cmp.w	#2,d0
	beq	.att
	moveq	#0,d0
	SORTIE
.debut:	move.l	br_rep,a1
	move.b	2(a1),d1
	cmp.b	#$FE,d1
	beq.s	.c
	ext.w	d1
	move.w	d1,$1659(a5)
.c:	move.w	br_scene,d1
	move.w	br_prec,d0
	cmp.w	#BR_PLAN,d0		; (on quitte le plan : lignes 4 a 151 effacees, 0x3633b)
	bne.s	.c1
	cmp.w	#BR_PLAN,d1
	beq.s	.c1
	bsr	brief_fin_plan
.c1:	move.w	br_scene,d1
	cmp.w	#17,d1			; (funerailles : ceremonie)
	beq	.s17d
	cmp.w	#BR_PLAN,d1
	bne.s	.c2
	bsr	brief_plan		; (a chaque replique : le point choisi suit 1659)
	bsr	.st
	bsr	.attente
	bra	.image
.c2:	cmp.w	br_prec,d1		; (changement : gros plans, commandant, salle : image montree)
	beq.s	.c4
	cmp.w	#1,d1
	beq.s	.c3
	cmp.w	#2,d1
	beq.s	.c3
	cmp.w	#20,d1
	blt.s	.c4
	cmp.w	#30,d1
	bgt.s	.c4
.c3:	move.w	d1,d0
	bsr	brief_scene
	bsr	.st
	bsr	.init
	bra	.image
.c4:	bsr	.st
	bsr	.init
	bra	.anim

.st:	move.l	br_rep,a1		; sous-titre
	move.l	br_txt,a2
	bra	brief_sous_titre

.init:	move.w	#1,br_phase		; debut de l'animation de la scene
	clr.w	br_n
	clr.w	br_itere
	move.w	#-1,br_mint
	move.w	br_scene,d0
	cmp.w	#20,d0			; (close-ups : B0 = 1, 0x3595f)
	blt.s	.i0
	cmp.w	#30,d0
	bgt.s	.i0
	move.w	#1,$B0(a5)
.i0:
	cmp.w	#10,d0			; (debriefing : travelling de la salle)
	bne.s	.i11
	clr.w	$164F(a5)
	move.w	#$50,$1651(a5)
	move.w	#$116,$1653(a5)
	move.w	#$C8,$1655(a5)
	move.w	#$158,$1657(a5)
	rts
.i11:	cmp.w	#11,d0			; (debriefing : gestes dans cette salle)
	beq.s	.i2
	cmp.w	#2,d0
	bne.s	.i3
.i2:
	move.l	br_phon,a0
	lea	br_lph,a1
	bra	br_lphon
.i3:	cmp.w	#3,d0
	bne.s	.i5
	move.w	#-$60,br_x0
	move.w	#$F0,br_xc
	move.w	#$FC,br_xf
	clr.w	br_di
	clr.w	br_v8
	clr.w	br_va
	clr.w	br_vc
	move.b	$15FA(a5),d0
	and.w	#$ff,d0
	bra	brief_commandant
.i5:	cmp.w	#5,d0
	bne.s	.iv
	lea	$15A8(a5),a0
	lea	br_debout,a1
	moveq	#8-1,d0
.id:	move.b	(a0)+,(a1)+
	dbra	d0,.id
	lea	$137D(a5),a0
	moveq	#8-1,d0
.iz:	clr.b	(a0)
	lea	16(a0),a0
	dbra	d0,.iz
	rts
.iv:	cmp.w	#20,d0
	blt.s	.if
	cmp.w	#30,d0
	bgt.s	.if
	move.l	br_phon,a0
	lea	br_lph,a1
	bsr	br_lphon
	move.l	br_anim,a0
	lea	br_lan,a1
	bra	br_lanim
.if:	rts

.attente:			; attente de la duree (pas de 70 Hz)
	move.w	br_duree,br_n
	move.w	#2,br_phase
	rts

.anim:	move.w	br_scene,d0
	beq	.s0
	cmp.w	#1,d0
	beq.s	.s1
	cmp.w	#2,d0
	beq	.s2
	cmp.w	#3,d0
	beq	.s3
	cmp.w	#5,d0
	beq	.s5
	cmp.w	#10,d0
	beq	.s10
	cmp.w	#11,d0
	beq	.s11
	cmp.w	#17,d0
	beq	.s17
	cmp.w	#20,d0
	blt.s	.nm
	cmp.w	#30,d0
	bgt.s	.nm
	bra	.sv
.nm:	NONMOD	139			; (animation d'une scene du briefing)

.s1:	bsr	.attente		; 0x36424 (1) : rien, attente
	bra	.att

.s0:	move.w	br_n,d0			; 0x33c57 : 22 trames (ecran mural si, tetes du public)
	cmp.w	#$16,d0
	bne.s	.s0i
	bsr	.attente
	bra	.att
.s0i:	move.w	d0,d1
	bsr	brief_salle
	addq.w	#1,br_n
	bra	.image

.s2:	lea	br_ph,a0		; 0x36424 (2) : gestes du commandant (bloc 3)
	bsr	br_finie
	bne.s	.s2i
	tst.w	br_itere		; (fin lue : minuterie echue, sortie sans attente)
	beq.s	.s2a
	tst.w	br_duree
	beq	.fin
.s2a:	bsr	.attente
	bra	.att
.s2i:	st	br_itere
	lea	br_ph,a0
	bsr	br_lpas
	move.w	br_ph+8,d3
	bmi	.image
	move.w	#$E1,d0
	moveq	#$22,d1
	move.l	$975E(a5),d2
	bsr	brief_image
	bra	.image

.s10:	move.w	br_n,d4			; 0x3436e : travelling de la salle du debriefing (48 trames)
	cmp.w	#$30,d4
	bne.s	.s10i
	bsr	.attente
	bra	.att
.s10i:	move.b	$161D(a5,d4.w),d4
	ext.w	d4
	lea	.s10t(pc),a2
	moveq	#5-1,d5
.s10l:	move.w	(a2)+,d0		; (decalage du plan, ajout)
	move.w	(a2)+,d1
	add.w	d4,d1
	bpl.s	.s10p
	moveq	#0,d1
.s10p:	sub.w	d1,(a5,d0.w)
	dbra	d5,.s10l
	bsr	brief_salle_debrief
	addq.w	#1,br_n
	bra	.image
.s10t:	dc.w	$164F,0,$1651,1,$1657,2,$1655,3,$1653,3

.s11:	lea	br_ph,a0		; 0x36424 (11) : gestes du commandant dans la salle du debriefing
	bsr	br_finie
	bne.s	.s11i
	tst.w	br_itere
	beq.s	.s11a
	tst.w	br_duree
	beq	.fin
.s11a:	bsr	.attente
	bra	.att
.s11i:	st	br_itere
	lea	br_ph,a0
	bsr	br_lpas
	bsr	brief_salle_debrief
	move.w	br_ph+8,d3
	bmi	.image
	add.w	#$11,d3
	move.w	$1657(a5),d0
	moveq	#$35,d1
	move.l	$988C(a5),d2
	bsr	brief_image
	bra	.image

.s17d:	move.l	br_rep,a1		; scene 17 (preparation : 165B = -1 ; 0x3a314) : sous-titre (A98E
	cmp.b	#17,(a1)		;  rempli de 2E16 ; 0x109b2 "%X%Y%F%s%P" : x 0, y 160, couleur [9886])
	bne.s	.s17s
	move.w	#-1,$165B(a5)
.s17s:	move.l	br_txt,a0
	bsr	brief_codes
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_remplir
	move.w	#$a82a,TX_CTX(a5)	; (contexte des scenes : les autres sous-titres, LOCAUX)
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	moveq	#0,d0
	move.b	$9886+1(a5),d0
	move.l	d0,(a1)+
	move.l	#CHIFFRES,(a1)+
	move.w	#$246a,d0
	bsr	ch_ds
	bsr	txt_tampon
	move.w	#1,$b0(a5)
	move.w	br_duree,br_n
	move.w	#1,br_phase
.s17:	tst.w	br_n			; une image de la ceremonie (F_3a15e) par pas, jusqu'a la fin de
	beq	.fin			; la duree
	subq.w	#1,br_n
	bsr	F_3a15e
	tst.w	d0
	bne	.image
	moveq	#BR_PAS,d0
	SORTIE

.s3:	move.w	br_n,d4			; 0x34037 : travelling (32 trames)
	beq	.s3d
	subq.w	#1,d4			; (pas si de la trame precedente)
	cmp.w	#$22,br_di
	bge.s	.s3a
	addq.w	#1,br_di
.s3a:	cmp.w	#$C,d4
	bge.s	.s3b
	move.w	d4,d0
	add.w	d0,d0
	move.w	$15B2(a5,d0.w),br_v8
	move.w	$15CA(a5,d0.w),br_va
	move.w	$15E2(a5,d0.w),br_vc
.s3b:	cmp.w	#$18,d4
	ble.s	.s3c
	moveq	#$23,d0
	sub.w	d4,d0
	add.w	d0,d0
	move.w	$15B2(a5,d0.w),br_v8
.s3c:	move.w	br_v8,d0
	add.w	d0,br_x0
	move.w	br_va,d0
	add.w	d0,br_xc
	move.w	br_vc,d0
	add.w	d0,br_xf
	cmp.w	#$20,br_n
	bne.s	.s3d
	move.w	#1,br_post		; (apres l'attente : commandant rendu)
	bsr	.attente
	bra	.att
.s3d:	move.w	br_x0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#1,d3
	bsr	brief_image
	move.w	br_x0,d0
	add.w	#$140,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#2,d3
	bsr	brief_image
	move.w	br_di,d0
	moveq	#0,d3
	move.b	$15FA(a5,d0.w),d3
	move.w	br_xc,d0
	moveq	#$7F,d1
	move.l	$9888(a5),d2
	bsr	brief_image
	move.w	br_xf,d0
	moveq	#$7F,d1
	move.l	$988C(a5),d2
	moveq	#3,d3
	bsr	brief_image
	addq.w	#1,br_n
	bra	.image

.s5:	cmp.w	#$28,br_n		; 0x33e5e : le public se leve (40 trames)
	bne.s	.s5i
	bsr	.attente
	bra	.att
.s5i:	lea	$987E(a5),a0		; (public rendu par une scene du commandant : recharge)
	tst.l	(a0)
	bne.s	.s5r
	move.l	#POIGNEE_BRIEF+4,(a0)
.s5r:	lea	$9872(a5),a0
	tst.l	(a0)
	bne.s	.s5f
	move.l	#POIGNEE_BRIEF+5,(a0)
.s5f:	moveq	#0,d0
	moveq	#0,d1
	move.l	$988C(a5),d2
	moveq	#0,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$3C,d1
	move.l	$975A(a5),d2
	moveq	#0,d3
	bsr	brief_image
	move.w	#$F1,d0
	moveq	#$40,d1
	move.l	$975A(a5),d2
	moveq	#$16,d3
	bsr	brief_image
	moveq	#0,d4			; p
	lea	br_debout,a3
.s5p:	tst.b	(a3,d4.w)
	bne.s	.s5d
	moveq	#5,d0
	bsr	m_hasard
	tst.w	d0
	bne.s	.s5d
	move.b	#1,(a3,d4.w)
.s5d:	move.w	d4,d0
	lsl.w	#4,d0
	lea	$137D(a5,d0.w),a4
	moveq	#0,d5
	move.b	(a4),d5			; f
	move.w	d4,d0
	move.w	d5,d1
	moveq	#0,d2
	bsr	brief_pilote
	cmp.b	#1,(a3,d4.w)
	bne.s	.s5s
	cmp.w	#$B,d5
	bge.s	.s5s
	addq.b	#1,(a4)
.s5s:	addq.w	#1,d4
	cmp.w	#8,d4
	blt.s	.s5p
	addq.w	#1,br_n
	bra	.image

.sv:	tst.w	br_itere		; 0x3595f : gros plan, bouche et yeux
	beq.s	.sv1
	move.w	br_mint,d0		; (apres l'image : minuterie 0x260:6)
	bmi.s	.sv1
	beq	.fin
	subq.w	#1,br_mint
.sv1:	lea	br_ph,a0
	bsr	br_finie
	bne.s	.svi
	lea	br_an,a0
	bsr	br_finie
	bne.s	.svi
	tst.w	br_mint			; (listes finies : minuterie partie, fin)
	bpl	.fin
	moveq	#-1,d0
	moveq	#-1,d1
	bsr	brief_visage_image
	bsr	.attente
	bra	.image
.svi:	st	br_itere
	lea	br_ph,a0
	bsr	br_lpas
	tst.w	d0
	beq.s	.sv2
	tst.w	br_mint
	bpl.s	.sv2
	move.w	br_duree,br_mint
.sv2:	lea	br_an,a0
	bsr	br_lpas
	cmp.w	#$A,br_an+8
	bne.s	.sv3
	move.w	#-1,br_an+8
.sv3:	subq.w	#1,$B0(a5)		; (an image every [B2] steps)
	bgt.s	.svp
	move.w	$B2(a5),$B0(a5)
	move.w	br_ph+8,d0
	move.w	br_an+8,d1
	bsr	brief_visage_image
	bra.s	.image
.svp:	moveq	#BR_PAS,d0
	SORTIE

.att:	tst.w	br_n			; attente
	beq.s	.fin
	subq.w	#1,br_n
	moveq	#BR_PAS,d0
	SORTIE
.fin:	tst.w	br_post
	beq.s	.fin2
	clr.w	br_post
	clr.l	$9888(a5)		; (commandant rendu)
.fin2:	move.w	#3,br_phase
	moveq	#0,d0
	SORTIE
.image:	moveq	#BR_IMAGE,d0
	SORTIE

; Listes (0x3553e, 0x354a0) : elements de 2 mots (valeur, nombre de pas), fin : -1 ; lecture : br_ph,
; br_an (adresse de la liste, decalage de l'element courant, compteur, valeur courante).

; a0 = phonetique, a1 = liste (br_lph) : bouche de chaque lettre (table 167A ; '$' : 9) et son nombre
; de pas (chiffres qui suivent, 1 sinon) ; autres caracteres : rien. Initialise br_ph.
br_lphon:
	move.l	a1,br_ph
	clr.l	br_ph+4
	clr.w	br_ph+8
.l:	move.b	(a0)+,d0
	beq.s	.f
	cmp.b	#'$',d0
	bne.s	.a
	moveq	#9,d1
	bra.s	.n
.a:	cmp.b	#'a',d0
	blo.s	.l
	cmp.b	#'z',d0
	bhi.s	.l
	and.w	#$ff,d0
	add.w	d0,d0
	move.w	$167A(a5,d0.w),d1
.n:	move.w	d1,(a1)+
	moveq	#1,d2
	moveq	#0,d1
.c:	move.b	(a0),d0
	cmp.b	#'0',d0
	blo.s	.e
	cmp.b	#'9',d0
	bhi.s	.e
	addq.l	#1,a0
	mulu	#10,d1
	sub.b	#'0',d0
	and.w	#$f,d0
	add.w	d0,d1
	move.w	d1,d2
	bra.s	.c
.e:	move.w	d2,(a1)+
	bra.s	.l
.f:	move.l	#$FFFF0000,(a1)
	rts

; a0 = animation ("RA45,81,01,..."), a1 = liste (br_lan) : R : reprise (-2) ; sinon chiffre
; hexadecimal (yeux) et nombre (atoi) jusqu'a la virgule. Initialise br_an.
br_lanim:
	move.l	a1,br_an
	clr.l	br_an+4
	clr.w	br_an+8
	moveq	#0,d3			; elements
.l:	move.b	(a0)+,d0
	beq.s	.f
	ext.w	d0
	cmp.w	#'R',d0
	bne.s	.h
	move.w	#-2,(a1)+
	move.w	d3,(a1)+
	bra.s	.l
.h:	cmp.w	#'A',d0
	blt.s	.d
	cmp.w	#'F',d0
	bgt.s	.d
	sub.w	#$37,d0
	bra.s	.v
.d:	sub.w	#$30,d0
.v:	move.w	d0,(a1)+
	moveq	#0,d1
	moveq	#0,d2			; (1 : fin des chiffres)
.c:	move.b	(a0),d0
	beq.s	.e
	addq.l	#1,a0
	cmp.b	#',',d0
	beq.s	.e
	tst.w	d2
	bne.s	.c
	cmp.b	#'0',d0
	blo.s	.x
	cmp.b	#'9',d0
	bhi.s	.x
	mulu	#10,d1
	sub.b	#'0',d0
	and.w	#$f,d0
	add.w	d0,d1
	bra.s	.c
.x:	moveq	#1,d2
	bra.s	.c
.e:	move.w	d1,(a1)+
	addq.w	#1,d3
	bra.s	.l
.f:	move.l	#$FFFF0000,(a1)
	rts

; a0 = lecture : element courant = la fin (-1) ? -> Z = 1 si oui. Modifie d0/a1.
br_finie:
	move.l	(a0),a1
	move.w	4(a0),d0
	cmp.w	#-1,(a1,d0.w)
	rts

; a0 = lecture : un pas (0x3595f, 0x36424) : compteur ecoule -> element suivant (le premier est saute,
; comme l'original), -2 : reprise au debut -> d0 = 1 si la fin vient d'etre lue, 0 sinon. Modifie
; d1/a1.
br_lpas:
	move.w	6(a0),d0
	subq.w	#1,6(a0)
	tst.w	d0
	bne.s	.r
	move.l	(a0),a1
	move.w	4(a0),d1
	cmp.w	#-1,(a1,d1.w)
	beq.s	.l
	addq.w	#4,d1
.l:	cmp.w	#-2,(a1,d1.w)
	bne.s	.l2
	moveq	#0,d1
.l2:	move.w	d1,4(a0)
	move.w	(a1,d1.w),d0
	move.w	d0,8(a0)
	cmp.w	#-1,d0
	bne.s	.v
	moveq	#1,d0
	rts
.v:	move.w	2(a1,d1.w),d0
	add.w	d0,d0
	move.w	d0,6(a0)
.r:	moveq	#0,d0
	rts

	section	bss
brief_chiffres:	ds.b	8
brief_desc:	ds.b	16		; (descripteur de la scene garde pendant le plan)
	even
br_rep:		ds.l	1		; replique en cours (brief_jouer)
br_txt:		ds.l	1		; son texte, sa phonetique, son animation
br_phon:	ds.l	1
br_anim:	ds.l	1
br_scene:	ds.w	1
br_prec:	ds.w	1		; scene de la precedente (-1 : premiere)
br_dern:	ds.w	1		; scene de la derniere replique jouee (brief_jouer)
db_m:		ds.l	1		; repliques du debriefing (debrief_debut)
br_duree:	ds.w	1		; duree en pas de 70 Hz
br_phase:	ds.w	1		; 0 debut, 1 animation, 2 attente, 3 finie
br_n:		ds.w	1		; trame, ou pas d'attente restants
br_itere:	ds.w	1		; (gestes, gros plans : au moins un pas fait)
br_mint:	ds.w	1		; minuterie des gros plans (pas ; -1 : pas partie)
br_post:	ds.w	1		; (1 : commandant rendu a la fin)
br_x0:		ds.w	1		; travelling (0x34037)
br_xc:		ds.w	1
br_xf:		ds.w	1
br_di:		ds.w	1
br_v8:		ds.w	1
br_va:		ds.w	1
br_vc:		ds.w	1
br_ph:		ds.w	5		; lectures : liste (l), element (decalage), compteur, valeur
br_an:		ds.w	5
br_debout:	ds.b	8		; (scene 5 : pilote qui se leve)
br_lph:		ds.l	BR_LMAX
br_lan:		ds.l	BR_LMAX
	section	text
