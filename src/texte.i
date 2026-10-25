; texte.i - textes de Wing Commander en 68030 (polices, printf du jeu, paragraphes), au pixel pres
; comme le modele tools-py/wc/texte.py. A inclure apres pilotes.i.
;
; Contexte du texte courant : [0x80CC] = adresse dans le DGROUP de : +0 descripteur, +2 x, +4 y,
; +6 police (pointeur lointain), +$A / +$B couleurs 1 et 2, +$C tampon d'une chaine, +$E sa fin,
; +$10 alignement. Police (octets du PC) : +0 hauteur (mot petit-boutiste), +2 / +3 couleurs du
; dessin, +4 + c largeur du caractere c, +$104 + c / +$204 + c octets bas / haut de la position de
; son dessin. Table de recoloriage des caracteres de TM.DRV : aff_recol (256 octets, images.bin).
;
; printf (txt_printf) : a0 = format (octets, 0 a la fin), arguments dans txt_args (mots longs : un
; mot par argument du PC ; %s : decalage dans le DGROUP, ou adresse 68030 avec le bit 31) ; sortie :
; txt_sortie = 0 l'ecran (caracteres), 1 le tampon du contexte (0x109b2).

TX_CTX		equ	$80CC
TX_LARG		equ	$80DE		; mot ajoute a x pour le test du bord droit (0xd91e)

	section	text

; contexte -> a1 (adresse), police -> a2 (adresse). Modifie d0-d1/a0.
tx_ctx:
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.l	6(a1),d0
	cmp.l	tx_pol_cle,d0		; (meme police que la fois precedente : adresse gardee)
	bne.s	.c
	move.l	tx_pol_adr,a2
	rts
.c:	move.l	d0,tx_pol_cle
	bsr	loin_adr
	move.l	a0,a2
	move.l	a0,tx_pol_adr
	rts

; hauteur de la police a2 -> d0.w
tx_haut:
	moveq	#0,d0
	move.b	1(a2),d0
	lsl.w	#8,d0
	move.b	(a2),d0
	rts

; descripteur du contexte a1 -> a0 (garde d0)
tx_desc:
	move.l	d0,-(sp)
	moveq	#0,d0
	move.w	(a1),d0
	lea	(a5,d0.l),a0
	move.l	(sp)+,d0
	rts

; 0xd948 : x = x0 du descripteur
tx_retour:
	move.l	a1,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	bsr	tx_desc
	move.w	4(a0),2(a1)
	move.l	(sp)+,a1
	rts

; 0xd955 : x = x0 ; y += hauteur (bas de la zone atteint : defilement, non modelise)
tx_ligne:
	movem.l	d2/a1-a2,-(sp)
	bsr	tx_retour
	bsr	tx_ctx
	bsr	tx_haut
	add.w	4(a1),d0
	bsr	tx_desc
	cmp.w	$a(a0),d0
	bge.s	.nm
	move.w	d0,4(a1)
	movem.l	(sp)+,d2/a1-a2
	rts
.nm:	movem.l	(sp)+,d2/a1-a2
	NONMOD	63

; 0xd8f2 : caractere d0.b (13 : retour, 10 : ligne suivante). Garde d2-d7/a2-a6.
tx_car:
	and.w	#$ff,d0
	cmp.w	#13,d0
	beq	tx_retour
	cmp.w	#10,d0
	beq	tx_ligne
	movem.l	d2/d4-d7/a2-a4,-(sp)
	move.w	d0,d7			; caractere
.r:	moveq	#0,d0			; (tx_ctx sur place quand la police est la meme)
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.l	6(a1),d0
	cmp.l	tx_pol_cle,d0
	bne.s	.rc
	move.l	tx_pol_adr,a2
	bra.s	.rk
.rc:	bsr	tx_ctx
.rk:	moveq	#0,d0			; (tx_desc)
	move.w	(a1),d0
	lea	(a5,d0.l),a0
	move.w	2(a1),d0
	add.w	TX_LARG(a5),d0
	subq.w	#1,d0
	cmp.w	8(a0),d0
	ble.s	.ok
	bsr	tx_ligne
	bra.s	.r
.ok:	moveq	#0,d0			; (tx_haut)
	move.b	1(a2),d0
	lsl.w	#8,d0
	move.b	(a2),d0
	move.w	d0,d6			; hauteur
	move.w	4(a1),d5		; y
	add.w	d5,d0
	cmp.w	$a(a0),d0
	bgt	.f
	; glyphe (TM entree 0, 0x4925)
	move.w	(a1),p_desc
	clr.w	p_dclip
	move.l	a1,a4			; (surface ne change que d0-d1/a0-a1)
	bsr	surface
	move.l	a4,a1
	moveq	#0,d4
	move.b	4(a2,d7.w),d4		; largeur
	subq.w	#1,d6			; (hauteur - 1)
	bmi	.x
	tst.b	s_genre		; zone du caractere a marquer : lignes y a y + h - 1, colonnes
	beq.s	.mf			; x a x + largeur - 1 (afficher.i, recopie de la vue) ; reunie
	move.w	d5,d1			; a la marque en attente si memes lignes et colonnes contigues
	add.w	d6,d1			; (txm_vider)
	move.w	2(a1),d2
	move.w	d2,d0
	add.w	d4,d0
	subq.w	#1,d0
	tst.b	txm_n
	beq.s	.mn
	cmp.w	txm_y0,d5
	bne.s	.mv
	cmp.w	txm_y1,d1
	bne.s	.mv
	move.w	txm_x1,a0
	addq.w	#1,a0
	cmp.w	a0,d2			; (debut au plus a la colonne qui suit la marque
	bgt.s	.mv
	move.w	txm_x0,a0		;  et fin au moins a la colonne qui la precede)
	subq.w	#1,a0
	cmp.w	a0,d0
	blt.s	.mv
	addq.w	#1,a0
	cmp.w	a0,d2
	bge.s	.m1
	move.w	d2,txm_x0
.m1:	cmp.w	txm_x1,d0
	ble.s	.mf
	move.w	d0,txm_x1
	bra.s	.mf
.mv:	bsr	txm_vider
.mn:	move.w	d5,txm_y0
	move.w	d1,txm_y1
	move.w	d2,txm_x0
	move.w	d0,txm_x1
	st	txm_n
.mf:
	move.w	$a(a1),d0		; glyphe compile deja la ? (jeu police / couleurs, puis
	cmp.l	txg_derp,a2		;  caractere ; sans sauvegarde de registres) ; meme jeu que
	bne.s	.gc			;  le caractere precedent : ses pointeurs
	cmp.w	txg_derc,d0
	bne.s	.gc
	move.l	txg_dert,a3
	bra.s	.gp
.gc:	lea	txg_jeux,a4
	moveq	#TXG_JEUX-1,d1
.gj:	cmp.l	(a4),a2
	bne.s	.gn
	cmp.w	4(a4),d0
	beq.s	.gt
.gn:	addq.l	#8,a4
	dbra	d1,.gj
	bra.s	.gl
.gt:	move.l	a4,d1
	sub.l	#txg_jeux,d1
	lsl.l	#7,d1
	lea	txg_ptrs,a3
	add.l	d1,a3
	move.l	a2,txg_derp
	move.w	d0,txg_derc
	move.l	a3,txg_dert
.gp:	move.l	(a3,d7.w*4),d1
	beq.s	.gl
	move.l	d1,a3
	bra.s	.gd
.gl:	bsr	tx_glyphe		; -> a3 : glyphe compile (points opaques, ligne par ligne)
.gd:
	moveq	#0,d0
	move.l	s_table,a0
	move.w	(a0,d5.w*2),d0
	add.w	2(a1),d0		; (comme pixel_adr : decalage 16 bits)
	move.l	s_base,a0
	add.l	d0,a0			; premiere ligne ; les suivantes a PAS octets (tables lineaires)
	moveq	#0,d2
.row:	move.w	(a3)+,d1		; nombre de points opaques de la ligne
	bra.s	.p2
.p:	move.b	(a3)+,d2		; colonne, puis couleur
	move.b	(a3)+,(a0,d2.w)
.p2:	dbra	d1,.p
	lea	PAS(a0),a0
	addq.w	#1,d5
	dbra	d6,.row
.x:	move.w	2(a1),d0		; x += largeur, borne a x1
	add.w	d4,d0
	moveq	#0,d1			; (tx_desc)
	move.w	(a1),d1
	lea	(a5,d1.l),a0
	cmp.w	8(a0),d0
	ble.s	.b
	move.w	8(a0),d0
.b:	move.w	d0,2(a1)
.f:	movem.l	(sp)+,d2/d4-d7/a2-a4
	rts

; Glyphes compiles (memoire : le vrai 030 paie chaque acces) : pour une police, deux couleurs de
; contexte et un caractere, les seuls points opaques, ligne par ligne : (nombre, puis colonne << 8 |
; couleur par point), en mots. Couleur : celle de la police si les couleurs du contexte sont celles
; de la police (copie directe, tous les points), sinon la table de recoloriage de TM.DRV (couleurs
; 1 et 2 de la police remplacees, $FF transparent), comme 0x4925 : memes points par construction.
; TXG_JEUX jeux (police, couleurs) gardes, remplaces tour a tour ; reserve TXG_RESERVE octets (tout
; efface quand elle est pleine).
TXG_JEUX	equ	4
TXG_RESERVE	equ	32768

; a1 = contexte, a2 = police, d7.w = caractere, d4.w = largeur, d6.w = hauteur - 1 -> a3 = glyphe
; compile. Garde les autres registres.
tx_glyphe:
	movem.l	d0-d7/a0-a2/a4,-(sp)
.deb:	move.w	$a(a1),d0		; couleurs du contexte
	lea	txg_jeux,a4
	moveq	#TXG_JEUX-1,d1
.j:	cmp.l	(a4),a2
	bne.s	.jn
	cmp.w	4(a4),d0
	beq.s	.jt
.jn:	addq.l	#8,a4
	dbra	d1,.j
	bsr	txg_nouveau		; -> a4 : jeu (police, couleurs) neuf
.jt:	move.l	a4,d1			; jeu k : pointeurs txg_ptrs + 1024 k, table txg_tables + 256 k
	sub.l	#txg_jeux,d1
	move.l	d1,d2
	lsl.l	#7,d1
	lsl.l	#5,d2
	lea	txg_ptrs,a3
	add.l	d1,a3
	move.l	(a3,d7.w*4),d3
	bne	.ok
	move.l	txg_libre,a0		; compiler : place pour (1 + largeur) x hauteur mots au plus
	move.w	d4,d1
	addq.w	#1,d1
	move.w	d6,d0
	addq.w	#1,d0
	mulu	d0,d1
	add.l	d1,d1
	add.l	a0,d1
	cmp.l	#txg_reserve+TXG_RESERVE,d1
	bls.s	.place
	bsr	txg_vider		; (reserve pleine : tout recommence)
	bra	.deb
.place:	move.l	a0,(a3,d7.w*4)
	move.l	a0,d3
	lea	txg_tables,a3
	add.l	d2,a3			; table de recoloriage du jeu
	moveq	#0,d0			; dessin du caractere dans la police
	move.b	$204(a2,d7.w),d0
	lsl.w	#8,d0
	move.b	$104(a2,d7.w),d0
	lea	(a2,d0.l),a1
	move.w	6(a4),d5		; 1 : copie directe
.l:	move.l	a0,a2			; (nombre de points de la ligne, rempli a la fin)
	addq.l	#2,a0
	moveq	#0,d2			; compte
	moveq	#0,d7			; colonne
	bra.s	.c2
.c:	moveq	#0,d0
	move.b	(a1)+,d0
	tst.w	d5
	bne.s	.cp
	move.b	(a3,d0.w),d0
	cmp.b	#$ff,d0
	beq.s	.cn
.cp:	move.w	d7,d1
	lsl.w	#8,d1
	move.b	d0,d1
	move.w	d1,(a0)+
	addq.w	#1,d2
.cn:	addq.w	#1,d7
.c2:	cmp.w	d4,d7
	blo.s	.c
	move.w	d2,(a2)
	dbra	d6,.l
	move.l	a0,txg_libre
.ok:	move.l	d3,txg_res
	movem.l	(sp)+,d0-d7/a0-a2/a4
	move.l	txg_res,a3
	rts

; nouveau jeu (police a2, couleurs du contexte a1) a la place suivante -> a4. Detruit d0-d1/a0.
txg_nouveau:
	moveq	#0,d0
	move.w	txg_tour,d0
	addq.w	#1,txg_tour
	and.w	#TXG_JEUX-1,txg_tour
	clr.l	txg_derp		; (jeu remplace)
	move.l	d0,d1
	lsl.l	#3,d0
	lea	txg_jeux,a4
	add.l	d0,a4
	move.l	a2,(a4)
	move.w	$a(a1),4(a4)
	lsl.l	#7,d0			; (8 k << 7 = 1024 k) : pointeurs du jeu effaces
	lea	txg_ptrs,a0
	add.l	d0,a0
	move.w	#256-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	lsl.l	#8,d1			; table de recoloriage : celle de TM.DRV, couleurs 1 et 2 de la
	lea	txg_tables,a0		; police remplacees par celles du contexte
	add.l	d1,a0
	move.l	a0,-(sp)
	lea	aff_recol,a3
	moveq	#64-1,d0
.t:	move.l	(a3)+,(a0)+
	dbra	d0,.t
	move.l	(sp)+,a0
	moveq	#0,d0
	move.b	2(a2),d0
	move.b	$a(a1),(a0,d0.w)
	moveq	#0,d0
	move.b	3(a2),d0
	move.b	$b(a1),(a0,d0.w)
	clr.w	6(a4)			; copie directe si les couleurs sont celles de la police
	move.b	$a(a1),d0
	cmp.b	2(a2),d0
	bne.s	.f
	move.b	$b(a1),d0
	cmp.b	3(a2),d0
	bne.s	.f
	move.w	#1,6(a4)
.f:	rts

; tous les jeux et la reserve effaces (init_affichage, reserve pleine). Garde les registres.
txg_vider:
	movem.l	d0/a0,-(sp)
	lea	txg_jeux,a0
	moveq	#TXG_JEUX*2-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	move.l	#txg_reserve,txg_libre
	clr.w	txg_tour
	clr.l	txg_derp
	movem.l	(sp)+,d0/a0
	rts

; caractere d0.b ajoute au tampon du contexte (0xd8bc). Garde les registres sauf d0.
tx_tampon:
	movem.l	d1/a0-a1,-(sp)
	moveq	#0,d1
	move.w	TX_CTX(a5),d1
	lea	(a5,d1.l),a1
	moveq	#0,d1
	move.w	$e(a1),d1
	addq.w	#1,$e(a1)
	lea	(a5,d1.l),a0
	move.b	d0,(a0)+
	clr.b	(a0)
	movem.l	(sp)+,d1/a0-a1
	rts

; sortie d'un caractere d0.b selon txt_sortie
tx_sortie:
	tst.w	txt_sortie
	bne	tx_tampon
	bra	tx_car

; chaine d'octets a0 (0 a la fin) vers la sortie
tx_chaine:
	move.l	a0,-(sp)
.c:	move.l	(sp),a0
	move.b	(a0),d0
	beq.s	.f
	addq.l	#1,(sp)
	bsr	tx_sortie
	bra.s	.c
.f:	addq.l	#4,sp
	rts

; argument suivant -> d0.l (txt_parg)
tx_arg:
	move.l	txt_parg,a0
	move.l	(a0)+,d0
	move.l	a0,txt_parg
	rts

; d0.l = valeur, d1.w = 1 : signee -> chaine decimale dans txt_nombre, a0 = son debut
tx_dec:
	lea	txt_nombre+16,a0
	clr.b	-(a0)
	moveq	#0,d2
	tst.w	d1
	beq.s	.u
	tst.l	d0
	bpl.s	.u
	neg.l	d0
	moveq	#1,d2
.u:	divul.l	#10,d1:d0
	add.b	#'0',d1
	move.b	d1,-(a0)
	tst.l	d0
	bne.s	.u
	tst.w	d2
	beq.s	.f
	move.b	#'-',-(a0)
.f:	rts

; d0.w -> chaine hexadecimale (majuscules) dans txt_nombre, a0
tx_hex:
	lea	txt_nombre+16,a0
	clr.b	-(a0)
	and.l	#$ffff,d0
.h:	move.w	d0,d1
	and.w	#15,d1
	move.b	.chiffres(pc,d1.w),-(a0)
	lsr.w	#4,d0
	bne.s	.h
	rts
.chiffres:	dc.b	"0123456789ABCDEF"

; 0x1074e : format a0, arguments txt_args. Garde d2-d7/a2-a6.
txt_printf:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	#txt_args,txt_parg
	move.l	a0,a3
.c:	move.b	(a3)+,d0
	beq	.f
	cmp.b	#'%',d0
	beq.s	.pc
	bsr	tx_sortie
	bra.s	.c
.pc:	move.b	(a3)+,d3		; code
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a4		; contexte
	cmp.b	#'X',d3
	bne.s	.y
	bsr	tx_arg
	move.w	d0,2(a4)
	bra.s	.c
.y:	cmp.b	#'Y',d3
	bne.s	.cc
	bsr	tx_arg
	move.w	d0,4(a4)
	bra.s	.c
.cc:	cmp.b	#'c',d3
	bne.s	.d
	bsr	tx_arg
	bsr	tx_sortie
	bra.s	.c
.d:	cmp.b	#'d',d3
	bne.s	.u
	bsr	tx_arg
	ext.l	d0
	moveq	#1,d1
	bra.s	.nb
.u:	cmp.b	#'u',d3
	bne.s	.x
	bsr	tx_arg
	and.l	#$ffff,d0
	moveq	#0,d1
.nb:	bsr	tx_dec
.ch:	bsr	tx_chaine
	bra.s	.c
.x:	cmp.b	#'x',d3
	bne.s	.s
	bsr	tx_arg
	bsr	tx_hex
	bra.s	.ch
.s:	cmp.b	#'s',d3
	bne.s	.b
	bsr	tx_arg
	bclr	#31,d0
	bne.s	.sa
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	bra.s	.ch
.sa:	move.l	d0,a0
	bra.s	.ch
.b:	cmp.b	#'B',d3
	bne.s	.ff
	bsr	tx_arg
	move.b	d0,$b(a4)
	bra	.c
.ff:	cmp.b	#'F',d3
	bne.s	.j
	bsr	tx_arg
	move.b	d0,$a(a4)
	bra	.c
.j:	cmp.b	#'J',d3
	bne.s	.dd
	bsr	tx_arg
	move.b	d0,$10(a4)
	bra	.c
.dd:	cmp.b	#'D',d3
	bne.s	.uu
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	moveq	#1,d1
	bra	.nb
.uu:	cmp.b	#'U',d3
	bne.s	.ss
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	moveq	#0,d1
	bra	.nb
.ss:	cmp.b	#'S',d3
	bne.s	.p
	bsr	tx_arg
	move.w	d0,d2
	bsr	tx_arg
	swap	d0
	move.w	d2,d0
	bsr	loin_adr
	bra	.ch
.p:	cmp.b	#'P',d3
	bne.s	.autre
	move.w	#SEG_DS,d0
	swap	d0
	move.w	$c(a4),d0
	bsr	txt_paragraphe
	bra	.c
.autre:	move.b	d3,d0
	bsr	tx_sortie
	bra	.c
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts

; 0x109b2 : comme txt_printf, vers le tampon du contexte (+$C, fin en +$E)
txt_tampon:
	movem.l	d0/a1,-(sp)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a1
	move.w	$c(a1),$e(a1)
	movem.l	(sp)+,d0/a1
	move.w	#1,txt_sortie
	bsr	txt_printf
	clr.w	txt_sortie
	rts

; largeur du caractere d0.b de la police du contexte -> d0.w
tx_larg_car:
	movem.l	d1/a0-a2,-(sp)
	move.w	d0,-(sp)
	bsr	tx_ctx
	move.w	(sp)+,d0
	and.w	#$ff,d0
	move.b	4(a2,d0.w),d0
	and.w	#$ff,d0
	movem.l	(sp)+,d1/a0-a2
	rts

; 0xd596 / 0xd5a9 : paragraphe, chaine d0.l (pointeur lointain) ; alignement [ctx + $10] : 0
; gauche, 1 droite, 2 centre, autre : non modelise. Variables de l'original (DGROUP) : 80E2
; (chaine), 80E6 (position), 80E8 / 80EA (ligne), 80EC / 80EE (x0, x1), 80F0 (alignement), 80F3
; (place), 80F5 (largeur).
txt_paragraphe:
	movem.l	d2-d7/a2-a4,-(sp)
	move.w	d0,$80E2(a5)		; (deux mots du PC : decalage, segment)
	swap	d0
	move.w	d0,$80E4(a5)
	swap	d0
	bsr	loin_adr
	move.l	a0,a3			; chaine (octets)
	clr.w	$80E6(a5)
	moveq	#0,d0
	move.w	TX_CTX(a5),d0
	lea	(a5,d0.l),a4		; contexte
	move.b	$10(a4),$80F0(a5)
	moveq	#0,d0
	move.w	(a4),d0
	lea	(a5,d0.l),a0
	move.w	8(a0),$80EE(a5)
	move.w	4(a0),$80EC(a5)
.ligne:	moveq	#0,d6
	move.w	$80E6(a5),d6		; si
	move.w	d6,$80E8(a5)
	tst.b	(a3,d6.l)
	beq.s	.e
.m:	move.b	(a3,d6.l),d0
	addq.w	#1,d6
	tst.b	d0
	beq.s	.e
	cmp.b	#10,d0
	beq.s	.e
	cmp.b	#' ',d0
	bne.s	.m
	subq.w	#1,d6
.e:	move.w	d6,$80EA(a5)
	move.w	2(a4),d5		; cx = x
	moveq	#0,d6
	move.w	$80E6(a5),d6
.w:	move.b	(a3,d6.l),d0
	beq.s	.fin
	cmp.b	#10,d0
	beq.s	.fin
	cmp.b	#' ',d0
	bne.s	.w2
	move.w	d6,$80EA(a5)
.w2:	addq.w	#1,d6
	bsr	tx_larg_car
	add.w	d0,d5
	cmp.w	$80EE(a5),d5
	blo.s	.w
	bra.s	.pl
.fin:	addq.w	#1,d6
	move.w	d6,$80EA(a5)
.pl:	move.w	$80EE(a5),d0		; place = x1 - x + 1
	sub.w	2(a4),d0
	addq.w	#1,d0
	move.w	d0,$80F3(a5)
	moveq	#0,d5			; largeur de la ligne
	moveq	#0,d6
	move.w	$80E8(a5),d6
.lg:	cmp.w	$80EA(a5),d6
	bhs.s	.lg2
	move.b	(a3,d6.l),d0
	bsr	tx_larg_car
	add.w	d0,d5
	addq.w	#1,d6
	bra.s	.lg
.lg2:	move.w	d5,$80F5(a5)
	moveq	#0,d6
	move.w	$80E8(a5),d6		; debut
	move.b	$80F0(a5),d0
	cmp.b	#1,d0
	bne.s	.c2
	tst.b	(a3,d6.l)		; droite
	beq.s	.d0
	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhi.s	.d0
	move.w	$80EE(a5),d1
	sub.w	$80F5(a5),d1
	addq.w	#1,d1
	move.w	d1,2(a4)
	bra.s	.tr
.d0:	move.w	$80EC(a5),2(a4)
	bra.s	.tr
.c2:	cmp.b	#2,d0
	bne.s	.c0
	tst.b	(a3,d6.l)		; centre
	beq.s	.tr
	move.w	$80F5(a5),d1
	cmp.w	$80F3(a5),d1
	bhi.s	.tr
	move.w	$80F3(a5),d1
	sub.w	$80F5(a5),d1
	addq.w	#1,d1
	lsr.w	#1,d1
	add.w	d1,2(a4)
	bra.s	.tr
.c0:	tst.b	d0
	bne.s	.nm
.tr:	cmp.w	$80EA(a5),d6		; caracteres de la ligne
	bhs.s	.tf
	move.b	(a3,d6.l),d0
	beq.s	.tf
	bsr	tx_car
	addq.w	#1,d6
	bra.s	.tr
.tf:	moveq	#0,d6
	move.w	$80EA(a5),d6
	move.w	d6,$80E6(a5)
	move.b	-1(a3,d6.l),d0
	beq.s	.f
	cmp.b	#10,d0
	beq	.ligne
	bsr	tx_ligne
.sp:	moveq	#0,d6
	move.w	$80E6(a5),d6
	cmp.b	#' ',(a3,d6.l)
	bne	.ligne
	addq.w	#1,$80E6(a5)
	bra.s	.sp
.f:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.nm:	movem.l	(sp)+,d2-d7/a2-a4
	NONMOD	64

; 0x7597 : paragraphe d'une chaine du DGROUP d0.w au contexte d1.w en (d2.w, d3.w), alignement
; d4.b ; +$C et +$10 du contexte rendus ensuite.
txt_7597:
	movem.l	d2-d7/a2-a4,-(sp)
	moveq	#0,d5
	move.w	d1,d5
	move.w	d5,TX_CTX(a5)		; (0xd820)
	lea	(a5,d5.l),a4
	move.w	d2,2(a4)		; (0xd83e)
	move.w	d3,4(a4)
	move.w	$c(a4),-(sp)
	move.b	$10(a4),-(sp)
	move.w	d0,$c(a4)
	move.b	d4,$10(a4)
	swap	d0
	move.w	#SEG_DS,d0
	swap	d0
	bsr	txt_paragraphe
	move.b	(sp)+,$10(a4)
	move.w	(sp)+,$c(a4)
	movem.l	(sp)+,d2-d7/a2-a4
	rts

; 0x32b1 : d0.w signe -> chaine decimale au DGROUP d1.w (0 a la fin) -> d0.w = d1
txt_itoa:
	movem.l	d1-d2/a0-a1,-(sp)
	ext.l	d0
	move.w	d1,-(sp)
	moveq	#1,d1
	bsr	tx_dec
	moveq	#0,d1
	move.w	(sp)+,d1
	lea	(a5,d1.l),a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	movem.l	(sp)+,d1-d2/a0-a1
	move.w	d1,d0
	rts

	section	bss
txt_args:	ds.l	16
txt_parg:	ds.l	1
txt_sortie:	ds.w	1
txt_nombre:	ds.b	16
tx_table:	ds.b	256
tx_cle_p:	ds.l	1		; police et couleurs de tx_table
tx_cle_c:	ds.w	1
txg_jeux:	ds.l	TXG_JEUX*2	; (police.l, couleurs.w, copie.w) par jeu
txg_derp:	ds.l	1		; dernier jeu trouve par tx_car : police (0 : aucun),
txg_dert:	ds.l	1		;  ses pointeurs, ses couleurs
txg_derc:	ds.w	1
txg_ptrs:	ds.l	TXG_JEUX*256	; glyphe compile de chaque caractere (0 : pas encore)
txg_tables:	ds.b	TXG_JEUX*256	; table de recoloriage de chaque jeu
txg_libre:	ds.l	1
txg_res:	ds.l	1
txg_tour:	ds.w	1
txg_reserve:	ds.b	TXG_RESERVE
	even
tx_pol_cle:	ds.l	1		; police (pointeur lointain) et son adresse (tx_ctx)
tx_pol_adr:	ds.l	1
aff_recol:	ds.b	256		; recoloriage des caracteres (TM.DRV cs:0x4819)
	even
	section	text
