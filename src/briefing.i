; briefing.i - briefing minimal d'une mission de la campagne (modele : tools-py/wc/briefing.py) : les
; repliques de BRIEFING.000 en sous-titres sur un ecran noir, sans les scenes. Sous-titre comme
; l'original (verif_briefing.py : 24 repliques sur 24 au pixel pres) : police 0 de FONTS.FNT (gardee
; en 9EB4), paragraphe centre en y = 160, couleur du parleur (table 2E34), codes remplaces (0x355e4).
; Donnees : mission.bin, 6e partie (make_mission.py) : par mission, serie, numero, nombre de
; repliques, taille des textes (mots) ; repliques de 8 octets (scene, parleur, c, 0, duree en ticks
; de 60 Hz, decalage du texte) ; textes. A inclure apres cockpit.i (LOCAUX, CHIFFRES).

BR_Y		equ	160		; haut du sous-titre
BR_FIN		equ	254		; scene de fin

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

; ecran efface (noir) avant la premiere replique
brief_debut:
	move.w	#C_ECRAN,p_desc
	clr.w	p_dclip
	clr.w	p_coul
	bra	tm_remplir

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
	section	text
