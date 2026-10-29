; ia.i - IA des vaisseaux de Wing Commander en 68030, au bit pres comme l'original (modele :
; tools-py/wc/ia.py, memes noms F_xxxxx = offset de la fonction dans WC.EXE ; docs/analysis.md,
; "IA des vaisseaux") : perception, menaces, choix de la cible, situation, choix et execution des
; manoeuvres, ordres et formations. A inclure apres vol.i ; combats : combat.i.
; Verifie contre le modele par build/tests/IAT.PRG (scripts/ia68_test.sh).
;
; Conventions (ia.i, combat.i) : arguments dans d0-d3 (objets : mots signes), a0-a1 (vecteurs :
; adresses) ; resultat dans d0 (mot, etendu en mot long) ; d0-d3 et a0-a1 detruits ; d4-d7,
; a2-a4 et a6 gardes ; a5 = etat du vol (vol.i). Variables locales dans la pile (link a6) : les
; degats, explosions et collisions s'appellent en cascade.
; Hors modele (crochets fournis par le programme) : pilote du son (crochet_son : d0 = son, d1 =
; objet, d2 = priorite, d3 = volume -> d0 = poignee), affichages du cockpit (crochet_affichage :
; d0 = offset de la fonction de l'original -> d0), branches non modelisees (vol_non_modelise :
; d0 = code ; retour a nm_retour, pile nm_sp).

; --- tableaux et variables de l'original (DGROUP) ------------------------------------------------
O_RAYON		equ	$C3B0		; mots par objet
O_ECRAN_X	equ	$ACC4
O_MENACE	equ	$9E2E
O_DELAI		equ	$9E18
O_EQUIPE	equ	$BE94
O_MANOEUVRE	equ	$C69E
O_SITUATION	equ	$31C4
O_C34E		equ	$C34E
O_BE26		equ	$BE26
O_MODE		equ	$CDE2		; mode tactique
O_ORDRE		equ	$AE4C
O_GROUPE	equ	$D3E6
O_FICHE		equ	$C974		; fiche de pilote de la mission
O_CHEF		equ	$C960
O_C17A		equ	$C17A
O_TAILLE	equ	$C6D2
O_IMAGE		equ	$BB02
O_C28E		equ	$C28E
O_B976		equ	$B976
O_B7CA		equ	$B7CA
O_BEB2		equ	$BEB2
O_MASSE		equ	$C0BA
O_INERTIE	equ	$C9BA
O_B862		equ	$B862
O_BFE0		equ	$BFE0
O_BE3A		equ	$BE3A		; energie des canons
O_C430		equ	$C430		; boucliers (2 mots par objet)
O_C988		equ	$C988		; boucliers maximaux (2 mots)
O_C85E		equ	$C85E		; blindage (4 mots)
O_C754		equ	$C754		; mots longs par objet
O_ADC4		equ	$ADC4		; vecteurs par objet
O_CA6A		equ	$CA6A
O_C1FA		equ	$C1FA		; 3 mots par objet
O_CIBLE		equ	$C284		; octets par objet
O_AGR		equ	$BE4E		; agressivite
O_ETAPE		equ	$BEA8
O_C854		equ	$C854		; menace en cours
O_C9B0		equ	$C9B0
O_C236		equ	$C236
O_CA4C		equ	$CA4C
O_C942		equ	$C942
O_TIREUR	equ	$C30E
O_AE75		equ	$AE75
O_C078		equ	$C078
O_D236		equ	$D236		; message radio
O_D22C		equ	$D22C		; degats de structure
O_C3A0		equ	$C3A0		; degats moteur
O_C8B8		equ	$C8B8		; pilote (blessures)
O_BD0E		equ	$BD0E
O_BFD6		equ	$BFD6
O_CA3C		equ	$CA3C		; dernier attaquant
O_B84A		equ	$B84A		; mode de visee
O_D1A0		equ	$D1A0
O_C8AE		equ	$C8AE
O_C16E		equ	$C16E
O_ARMES		equ	$C472		; armes : 0x33 octets par objet (nombre, puis 5 octets par arme)
G_VEC		equ	$BAF6		; vecteur vers la cible
G_DIR		equ	$913E		; direction normalisee
G_DIST		equ	$CE96
G_COS_I		equ	$B854
G_COS_J		equ	$ACC2
G_COLLISION	equ	$C6B2
G_CAMERA	equ	$CE9A
G_SECURITE	equ	$9E46
G_FIN_MAN	equ	$9E44		; octet
G_CA4A		equ	$CA4A
G_9E14		equ	$9E14
G_AILIER	equ	$662C
G_TRAINSIM	equ	$3077
G_RAND		equ	$87F2		; rand() du C : mot bas, mot haut (87F4)
G_HASARD3	equ	$7728		; troisieme generateur : mot bas, mot haut (772A)
G_PAS		equ	$C0B8
SANS_ECRAN	equ	-$7fff

; --- macros d'acces : \1 tableau, \2 objet (registre, mot signe) --------------------------------
OW	macro				; mot -> \3 (registre de donnees, sert d'index)
	move.w	\2,\3
	add.w	\3,\3
	move.w	\1(a5,\3.w),\3
	endm
OWS	macro				; \3 (registre ou immediat) -> mot ; \4 : registre d'index
	move.w	\2,\4
	add.w	\4,\4
	move.w	\3,\1(a5,\4.w)
	endm
OB	macro				; octet signe -> \3 (mot)
	move.w	\2,\3
	move.b	\1(a5,\3.w),\3
	ext.w	\3
	endm
OBS	macro				; \3 -> octet ; \4 : registre d'index
	move.w	\2,\4
	move.b	\3,\1(a5,\4.w)
	endm
OL	macro				; mot long -> \3
	move.w	\2,\3
	add.w	\3,\3
	add.w	\3,\3
	move.l	\1(a5,\3.w),\3
	endm
OLS	macro				; \3 -> mot long ; \4 : registre d'index
	move.w	\2,\4
	add.w	\4,\4
	add.w	\4,\4
	move.l	\3,\1(a5,\4.w)
	endm
OV	macro				; adresse du vecteur -> \3 (registre d'adresse) ; \4 : index
	move.w	\2,\4
	muls.w	#12,\4
	lea	\1(a5,\4.l),\3
	endm
ENTREE	macro
	movem.l	d4-d7/a2-a4,-(sp)
	endm
SORTIE	macro
	movem.l	(sp)+,d4-d7/a2-a4
	rts
	endm
ENTREE_L macro				; avec \1 octets de variables locales (-\1(a6))
	link	a6,#-\1
	movem.l	d4-d7/a2-a4,-(sp)
	endm
SORTIE_L macro
	movem.l	(sp)+,d4-d7/a2-a4
	unlk	a6
	rts
	endm
poignee	macro				; pointeur d'images : \1 = fichier, \2 = bloc -> \3 (registre de donnees,
					; autre que \1)
	moveq	#0,\3
	move.w	\1,\3
	and.w	#$ff,\3
	or.w	#$100,\3		; (segment 0x1nn : jamais nul, meme pour le fichier 0)
	swap	\3
	move.w	\2,\3
	addq.w	#1,\3
	endm
NONMOD	macro				; branche non modelisee (code \1)
	move.w	#\1,d0
	bra	vol_non_modelise
	endm

; --- crochets ------------------------------------------------------------------------------------
vol_non_modelise:
	move.w	d0,nm_code
	move.l	nm_sp,sp
	move.l	nm_retour,-(sp)
	rts
appel_son:
	move.l	crochet_son,a0
	jmp	(a0)
appel_affichage:			; d0 = offset ; registres d1-d7/a2-a6 gardes
	tst.l	crochet_rapide		; (crochet qui garde lui-meme d1-d3/a0-a1 : saut direct)
	beq.s	.l
	move.l	crochet_rapide,-(sp)
	rts
.l:	movem.l	d1-d3/a0-a1,-(sp)
	move.l	crochet_affichage,a0
	jsr	(a0)
	movem.l	(sp)+,d1-d3/a0-a1
	rts

; --- primitives de vol.i aux conventions ci-dessus ----------------------------------------------
m_fmul:	tst.b	vol_rapide
	bne	fm_r
	movem.l	d4-d6,-(sp)
	bsr	vol_fmul
	movem.l	(sp)+,d4-d6
	rts
; vol_fmul_r sans registre a garder (68030 / 68040 : mulu.l 64 bits) : d0 x d1 >> 8 -> d0 ;
; detruit d1-d3.
fm_r:	muls.l	d1,d3:d0		; (comme FM_SOMME)
	bpl.s	.p
	add.l	#255,d0
	bcc.s	.p
	addq.l	#1,d3
.p:	move.b	d3,d0
	ror.l	#8,d0
	rts
m_fdiv:	tst.b	vol_rapide		; (68030 / 68040 : divu.l 64 bits, comme vol_fdiv_r, sans
	beq.s	.l			;  registre a garder ; b nul ou quotient de plus de 32 bits :
	tst.l	d1			;  la division de l'original)
	beq.s	.l
	movem.l	d0-d1,-(sp)
	move.l	d0,d3			; (divs.l 64 bits : comme vol_fdiv_r)
	moveq	#24,d2
	asr.l	d2,d3
	lsl.l	#8,d0
	divs.l	d1,d3:d0
	bvs.s	.v
	addq.l	#8,sp
	rts
.v:	movem.l	(sp)+,d0-d1
.l:	move.l	d4,-(sp)
	bsr	vol_fdiv_l
	move.l	(sp)+,d4
	rts
m_long:	tst.b	fac_pret		; a0 -> d0 (longueur, non signee) ; (table des facteurs :
	bne	vol_longueur_r		;  sans registre a garder)
	movem.l	d4-d6,-(sp)
	bsr	vol_longueur
	movem.l	(sp)+,d4-d6
	rts
; d4 += fm_r(\1(a0), \1(a1)) (68030 / 68040 : muls.l 64 bits). Detruit d0, d3.
; Produit signe sur 64 bits (muls.l) : signe x (|a| x |b| >> 8) de l'original = produit >> 8
; tronque vers zero (+255 avant le decalage si negatif) ; bits 8-39 : octet bas de d3 mis a la
; place de l'octet bas de d0, puis rotation.
FM_SOMME	macro
	move.l	\1(a0),d0
	muls.l	\1(a1),d3:d0
	bpl.s	.p\@
	add.l	#255,d0
	bcc.s	.p\@
	addq.l	#1,d3
.p\@:	move.b	d3,d0
	ror.l	#8,d0
	add.l	d0,d4
	endm
m_scal:	tst.b	vol_rapide		; a0, a1 -> d0
	bne.s	.r
	movem.l	d4-d7,-(sp)
	bsr	vol_scalaire
	movem.l	(sp)+,d4-d7
	rts
.r:	move.l	d4,-(sp)		; (68030 / 68040 : somme des trois fm_r, ecrits sur place :
	moveq	#0,d4			;  pas d'appel, chaque appel coute 4 mots de bus)
	FM_SOMME	0
	FM_SOMME	4
	FM_SOMME	8
	move.l	d4,d0
	move.l	(sp)+,d4
	rts
m_norm:	tst.b	fac_pret		; a0 normalise sur place ; d0 = 0 si nul
	beq.s	.l
	tst.b	vol_rapide
	bne.s	.r
.l:	movem.l	d4-d7/a0,-(sp)
	bsr	vol_normaliser
	movem.l	(sp)+,d4-d7/a0
	rts
.r:	bsr	vol_longueur_r		; (68030 / 68040, table des facteurs : comme vol_normaliser,
	tst.l	d0			;  sans registre a garder ; d0-d3 detruits)
	beq.s	.f
	move.l	d0,-(sp)		; (longueur)
	move.l	(a0),d0
	move.l	(sp),d1
	bsr	m_fdiv
	move.l	d0,(a0)
	move.l	4(a0),d0
	move.l	(sp),d1
	bsr	m_fdiv
	move.l	d0,4(a0)
	move.l	8(a0),d0
	move.l	(sp)+,d1
	bsr	m_fdiv
	move.l	d0,8(a0)
	moveq	#1,d0
.f:	rts
m_vect:	movem.l	d4-d7,-(sp)		; a0 x a1 -> a2
	bsr	vol_vectoriel
	movem.l	(sp)+,d4-d7
	rts
m_hasard:				; d0.w = n -> d0 (0 a n)
	move.l	d4,-(sp)
	bsr	vol_hasard
	move.l	(sp)+,d4
	ext.l	d0
	rts
m_hypot:				; 0x8cd1 : d0, d1 -> d0
	movem.l	d4-d6,-(sp)
	bsr	vol_hypot
	movem.l	(sp)+,d4-d6
	rts
m_acos:	bsr	vol_acos		; 0x8bcb
	ext.l	d0
	rts
m_asin:	bsr	vol_asin		; 0x8ba1
	ext.l	d0
	rts

; Fonctions d'un objet de vol.i : d0.w = objet.
o_consigne:				; 0x2d09b : d1 = delta
	ENTREE
	move.l	d1,-(sp)
	bsr	vol_objet
	move.l	(sp)+,d0
	bsr	vol_consigne
	SORTIE
o_vers:					; 0x2d124 : d1 = vitesse voulue
	ENTREE
	move.l	d1,-(sp)
	bsr	vol_objet
	move.l	(sp)+,d0
	bsr	vol_consigne_vers
	SORTIE
o_postcombustion:			; 0x2f80d : d1 = n
	ENTREE
	bsr	vol_postcombustion
	SORTIE
o_rotations:
	ENTREE
	bsr	vol_rotations
	SORTIE
o_mouvement:
	ENTREE
	bsr	vol_mouvement
	SORTIE
o_actionneur:
	ENTREE
	bsr	vol_actionneur
	SORTIE
o_reorthonormer:			; 0x27c33
	ENTREE
	bsr	vol_objet
	bsr	vol_reorthonormer
	SORTIE
o_tenue:				; 0x45fcd -> d0
	ENTREE
	bsr	vol_objet
	bsr	vol_tenue
	ext.l	d0
	SORTIE

; --- vecteurs ------------------------------------------------------------------------------------
v_copie:				; a0 -> a1
	move.l	(a0),(a1)
	move.l	4(a0),4(a1)
	move.l	8(a0),8(a1)
	rts
v_zero:	clr.l	(a0)
	clr.l	4(a0)
	clr.l	8(a0)
	rts
v_moins:				; a1 = a1 - a0
	move.l	(a0),d0
	sub.l	d0,(a1)
	move.l	4(a0),d0
	sub.l	d0,4(a1)
	move.l	8(a0),d0
	sub.l	d0,8(a1)
	rts
v_plus:					; a1 = a1 + a0
	move.l	(a0),d0
	add.l	d0,(a1)
	move.l	4(a0),d0
	add.l	d0,4(a1)
	move.l	8(a0),d0
	add.l	d0,8(a1)
	rts
v_neg:	neg.l	(a0)
	neg.l	4(a0)
	neg.l	8(a0)
	rts
v_fois:					; a0 = fmul(a0, d0) composante par composante
	movem.l	d4/a2,-(sp)
	move.l	d0,d4
	move.l	a0,a2
	move.l	(a2),d0
	move.l	d4,d1
	bsr	m_fmul
	move.l	d0,(a2)
	move.l	4(a2),d0
	move.l	d4,d1
	bsr	m_fmul
	move.l	d0,4(a2)
	move.l	8(a2),d0
	move.l	d4,d1
	bsr	m_fmul
	move.l	d0,8(a2)
	movem.l	(sp)+,d4/a2
	rts
v_ajout_fois:				; a0 += fmul(a1, d0)
	movem.l	d4/a2-a3,-(sp)
	move.l	d0,d4
	move.l	a0,a2
	move.l	a1,a3
	move.l	(a3),d0
	move.l	d4,d1
	bsr	m_fmul
	add.l	d0,(a2)
	move.l	4(a3),d0
	move.l	d4,d1
	bsr	m_fmul
	add.l	d0,4(a2)
	move.l	8(a3),d0
	move.l	d4,d1
	bsr	m_fmul
	add.l	d0,8(a2)
	movem.l	(sp)+,d4/a2-a3
	rts
v_div:					; a0 = fdiv(a0, d0) composante par composante
	movem.l	d4/a2,-(sp)
	move.l	d0,d4
	move.l	a0,a2
	move.l	(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	move.l	d0,(a2)
	move.l	4(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	move.l	d0,4(a2)
	move.l	8(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	move.l	d0,8(a2)
	movem.l	(sp)+,d4/a2
	rts
; d0.w = objet, a0 = vecteur (monde) -> a1 = ses composantes sur les axes de l'objet (0x27cc0).
v_repere:
	tst.b	vol_rapide
	bne	v_repere_r
	movem.l	d4/a2-a4,-(sp)
	move.l	a0,a2
	move.l	a1,a3
	OV	O_DROITE,d0,a4,d4
	move.l	a2,a0
	move.l	a4,a1
	bsr	m_scal
	move.l	d0,(a3)
	move.l	a2,a0
	lea	O_HAUT-O_DROITE(a4),a1
	bsr	m_scal
	move.l	d0,4(a3)
	move.l	a2,a0
	lea	O_AVANT-O_DROITE(a4),a1
	bsr	m_scal
	move.l	d0,8(a3)
	movem.l	(sp)+,d4/a2-a4
	rts
; v_repere sur 68030 / 68040 : les trois m_scal ecrits sur place (FM_SOMME), deux registres
; gardes au lieu de quatre (memoire). Comme v_repere : a0 garde, a1 sur le troisieme axe.
v_repere_r:
	movem.l	d4/a2,-(sp)
	move.l	a1,a2			; sortie
	move.w	d0,d4
	muls.w	#12,d4
	lea	O_DROITE(a5,d4.l),a1
	moveq	#0,d4
	FM_SOMME	0
	FM_SOMME	4
	FM_SOMME	8
	move.l	d4,(a2)
	lea	O_HAUT-O_DROITE(a1),a1
	moveq	#0,d4
	FM_SOMME	0
	FM_SOMME	4
	FM_SOMME	8
	move.l	d4,4(a2)
	lea	O_AVANT-O_HAUT(a1),a1
	moveq	#0,d4
	FM_SOMME	0
	FM_SOMME	4
	FM_SOMME	8
	move.l	d4,8(a2)
	movem.l	(sp)+,d4/a2
	rts
; 0x26cb5 : a0 = point (modifie), a1 = vecteur (garde), d0.w = k : point += v normalise x k.
v_decaler:
	tst.w	d0
	beq	.f
	movem.l	d4/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.l	a0,a2
	move.l	sp,a0			; copie normalisee
	exg	a0,a1
	bsr	v_copie
	move.l	sp,a0
	bsr	m_norm
	move.w	d4,d0
	ext.l	d0
	asl.l	#8,d0
	move.l	a2,a0
	move.l	sp,a1
	bsr	v_ajout_fois
	lea	12(sp),sp
	movem.l	(sp)+,d4/a2
.f:	rts

; --- entiers ---------------------------------------------------------------------------------------
; 0x26d7c : d0 (24.8) -> d0 = entier 16 bits sature (etendu).
en_mot:	cmp.l	#-$7fff00,d0
	bge	.a
	move.l	#-$7fff,d0
	rts
.a:	cmp.l	#$7fff00,d0
	ble	.b
	move.l	#$7fff,d0
	rts
.b:	asr.l	#8,d0
	ext.l	d0
	rts
; 0x26ea1 : d0.w -> d0 dans [-180, 180] (reste du C : signe du dividende).
angle180:
	ext.l	d0
	divs.w	#360,d0
	swap	d0
	ext.l	d0
	cmp.w	#-180,d0
	bge	.a
	add.w	#360,d0
.a:	cmp.w	#180,d0
	ble	.b
	sub.w	#360,d0
.b:	ext.l	d0
	rts
; Valeur absolue d'un mot long (non signee : -2^31 -> 2^31).
abs_l	macro
	tst.l	\1
	bpl	.\@
	neg.l	\1
.\@:
	endm

; rand() de Turbo C (0x2276) -> d0 (0 a 0x7FFF).
c_rand:	move.w	G_RAND+2(a5),d0
	swap	d0
	move.w	G_RAND(a5),d0
	mulu.l	#$015a4e35,d0
	addq.l	#1,d0
	move.w	d0,G_RAND(a5)
	swap	d0
	move.w	d0,G_RAND+2(a5)
	and.l	#$7fff,d0
	rts
pourcent:				; (rand() x 100) / 0x8000
	bsr	c_rand
	mulu.w	#100,d0
	moveq	#15,d1
	lsr.l	d1,d0
	rts
; d0.w = n -> d0 = hasard(2 n) - n (0x44de3).
F_44de3:
	move.l	d4,-(sp)
	move.w	d0,d4
	add.w	d0,d0
	bsr	m_hasard
	sub.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; Troisieme generateur (0xae06) -> d0 (mot haut).
F_ae06:	move.w	G_HASARD3+2(a5),d0
	swap	d0
	move.w	G_HASARD3(a5),d0
	move.l	d0,d1
	add.l	d1,d1
	add.l	d1,d0			; 3 e
	move.l	d0,d1
	swap	d1
	clr.w	d1			; (e bas) << 16 : e de depart
	move.w	G_HASARD3(a5),d1
	swap	d1
	clr.w	d1
	add.l	d1,d0
	move.w	d0,G_HASARD3(a5)
	swap	d0
	move.w	d0,G_HASARD3+2(a5)
	and.l	#$ffff,d0
	rts
; d0.w = a, d1.w = b -> d0 = entier au hasard entre a et b (non signes, bornes comprises)
; (0xae23).
F_ae23:	movem.l	d4-d5,-(sp)
	moveq	#0,d4
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5
	cmp.l	d5,d4			; d4 = max, d5 = min
	bcc	.o
	exg	d4,d5
.o:	bsr	F_ae06
	sub.l	d5,d4
	addq.l	#1,d4
	and.l	#$ffff,d4		; n
	beq	.z
	divu.w	d4,d0
	clr.w	d0
	swap	d0			; h % n
	bra	.s
.z:	moveq	#0,d0
.s:	add.w	d5,d0
	ext.l	d0
	movem.l	(sp)+,d4-d5
	rts
; 0x27135 : d0.w = a, d1.w = b -> entier au hasard, signe au hasard.
hasard_signe:
	move.l	d4,-(sp)
	bsr	F_ae23
	move.w	d0,d4
	moveq	#1,d0
	moveq	#0,d1
	bsr	F_ae23
	tst.w	d0
	beq	.p
	neg.w	d4
.p:	move.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; 0x271cc : d0.w = n, a0 = sortie : composantes au hasard dans +-n (entiers << 8).
vecteur_hasard:
	movem.l	d4-d5/a2,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	moveq	#3-1,d5
.c:	moveq	#0,d0
	move.w	d4,d1
	bsr	hasard_signe
	asl.l	#8,d0
	move.l	d0,(a2)+
	dbra	d5,.c
	movem.l	(sp)+,d4-d5/a2
	rts

; --- perception (110B) ---------------------------------------------------------------------------
; d0.w = i, a0 = point : G_VEC = point - position de i ; d0 = distance (entier) - rayon de i.
F_27de1:
	ENTREE
	move.w	d0,d4
	lea	G_VEC(a5),a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	lea	G_VEC(a5),a1
	bsr	v_moins
	lea	G_VEC(a5),a0
	bsr	m_long
	bsr	en_mot
	OW	O_RAYON,d4,d1
	sub.w	d1,d0
	ext.l	d0
	SORTIE
; d0.w = i, d1.w = j : distance entre i et j, rayons deduits.
F_27e1d:
	ENTREE
	move.w	d1,d5
	OV	O_POS,d5,a0,d2
	bsr	F_27de1
	OW	O_RAYON,d5,d1
	sub.w	d1,d0
	ext.l	d0
	SORTIE
; d0.w = i, a0 = point : G_DIST = distance - 2 rayons de i, G_DIR = direction normalisee, G_COS_I.
F_27e41:
	ENTREE
	move.w	d0,d4
	bsr	F_27de1
	OW	O_RAYON,d4,d1
	sub.w	d1,d0
	move.w	d0,G_DIST(a5)
	lea	G_VEC(a5),a0
	lea	G_DIR(a5),a1
	bsr	v_copie
	lea	G_DIR(a5),a0
	bsr	m_norm
	lea	G_DIR(a5),a0
	OV	O_AVANT,d4,a1,d0
	bsr	m_scal
	bsr	cos100
	move.w	d0,G_COS_I(a5)
	SORTIE
cos100:					; d0 = m16(m16(d0) x 100) >> 8
	muls.w	#100,d0
	ext.l	d0
	asr.l	#8,d0
	rts
; d0.w = i, d1.w = j : perception de j par i (0x27e41 vers j, G_DIST - rayon de j, G_COS_J).
F_27ead:
	ENTREE
	move.w	d1,d5
	OV	O_POS,d5,a0,d1
	bsr	F_27e41
	OW	O_RAYON,d5,d1
	sub.w	d1,G_DIST(a5)
	lea	G_DIR(a5),a0
	bsr	v_neg
	lea	G_DIR(a5),a0
	OV	O_AVANT,d5,a1,d0
	bsr	m_scal
	bsr	cos100
	move.w	d0,G_COS_J(a5)
	SORTIE

; --- drapeaux, etats (11E9) ----------------------------------------------------------------------
F_44df8:				; d0.w = i, d1.w = masque -> d0 = 0 / 1
	OW	O_DRAPEAUX,d0,d0
	and.w	d1,d0
	beq	.f
	moveq	#1,d0
.f:	ext.l	d0
	rts
F_44e25:				; d0.w = i, d1.w = masque
	add.w	d0,d0
	or.w	d1,O_DRAPEAUX(a5,d0.w)
	rts
F_44e3f:				; d0.w = i
	move.w	d0,d1
	add.w	d1,d1
	clr.w	O_DRAPEAUX(a5,d1.w)
	clr.w	O_BE26(a5,d1.w)
	move.b	#-1,O_C854(a5,d0.w)
	rts
F_4588f:				; d0.w = i, d1.w = etat
	add.w	d0,d0
	move.w	O_ETAT(a5,d0.w),d2
	cmp.w	#7,d2
	blt	.e
	cmp.w	d1,d2
	bge	.v
.e:	move.w	d1,O_ETAT(a5,d0.w)
.v:	cmp.w	#8,O_ETAT(a5,d0.w)
	bne	.f
	btst	#0,O_DRAPEAUX+1(a5,d0.w)
	beq	.f
	move.w	#-1,O_ETAT(a5,d0.w)
.f:	rts
F_2d1c9:				; d0.w = i : angles vises a 0
	add.w	d0,d0
	clr.w	O_VISE_L(a5,d0.w)
	clr.w	O_VISE_T(a5,d0.w)
	clr.w	O_VISE_R(a5,d0.w)
	rts
; d0.w = i, d1.w = j : reaction a la menace j.
F_44e62:
	ENTREE
	move.w	d0,d4
	OB	O_C854,d4,d2
	cmp.w	d1,d2
	beq	.m
	OBS	O_C854,d4,d1,d2
	move.w	d4,d0
	bsr	F_2d1c9
.m:	OWS	O_BE26,d4,#3,d0
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_44e25
	OWS	O_MINUTEUR,d4,#0,d0
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_4588f
	SORTIE

; --- menaces (11E9) -------------------------------------------------------------------------------
; d0.w = i, d1.w = s -> d0 = delai (pas) avant que s passe a moins des rayons + 30 de i.
F_44f12:
	ENTREE_L 48
	move.w	d0,d4			; i
	move.w	d1,d5			; s
	OW	O_RAYON,d4,d6
	OW	O_RAYON,d5,d0
	add.w	d0,d6
	add.w	#30,d6			; R (mot)
	OV	O_POS,d5,a0,d0		; d = pos(s) - pos(i)
	lea	-12(a6),a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	lea	-12(a6),a1
	bsr	v_moins
	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,d7			; L
	move.w	d6,d0
	ext.l	d0
	asl.l	#8,d0
	add.l	#$5dc00,d0
	cmp.l	d7,d0
	bge	.pres
	move.l	#$7fff,d0
	bra	.f
.pres:	OV	O_VIT,d5,a0,d0		; v = vit(s) - vit(i)
	lea	-24(a6),a1
	bsr	v_copie
	OV	O_VIT,d4,a0,d0
	lea	-24(a6),a1
	bsr	v_moins
	lea	-24(a6),a0
	bsr	m_long
	tst.l	d0
	bne	.w
	move.l	#$7fbc,d0
	bra	.f
.w:	move.l	d0,d1			; T = en_mot(fdiv(L, W))
	move.l	d7,d0
	bsr	m_fdiv
	bsr	en_mot
	move.w	d0,d7			; T
	cmp.w	#30,d7
	bge	.f
	move.w	d7,d0
	bsr	.proche
	cmp.w	d6,d0			; dist > R ?
	ble	.dicho
	move.w	d6,d1
	add.w	d1,d1
	asr.w	#4,d1
	cmp.w	d0,d1
	ble	.loin
	moveq	#25,d0
	bra	.f
.loin:	move.l	#$7d00,d0
	bra	.f
.dicho:	moveq	#0,d4			; k (i n'est plus utile)
.k:	cmp.w	d7,d4
	bge	.kf
	move.w	d7,d0
	sub.w	d4,d0
	asr.w	#1,d0
	cmp.w	#1,d0
	bge	.k1
	moveq	#1,d0
.k1:	add.w	d0,d4
	move.w	d4,d0
	bsr	.proche
	cmp.w	d6,d0
	bgt	.k
.kf:	move.w	d4,d0
	ext.l	d0
.f:	SORTIE_L
.proche:				; d0.w = k -> en_mot(longueur(d + v x (k << 8)))
	ext.l	d0
	asl.l	#8,d0
	move.l	d0,-(sp)
	lea	-12(a6),a0
	lea	-36(a6),a1
	bsr	v_copie
	move.l	(sp)+,d0
	lea	-36(a6),a0
	lea	-24(a6),a1
	bsr	v_ajout_fois
	lea	-36(a6),a0
	bsr	m_long
	bra	en_mot
; d0.w = i, d1.w = s -> d0 = delai (menace deja connue, objets hors ecran, sinon 0x44f12).
F_450f5:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	OW	O_MENACE,d4,d0
	cmp.w	d5,d0
	bne	.a
	OW	O_DELAI,d4,d0
	bra	.r
.a:	cmp.w	#10,d5
	bge	.b
	OW	O_MENACE,d5,d0
	cmp.w	d4,d0
	bne	.b
	OW	O_DELAI,d5,d0
	bra	.r
.b:	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	bne	.c
	OW	O_ECRAN_X,d5,d0
	cmp.w	#SANS_ECRAN,d0
	beq	.loin
	OW	O_ECRAN_X,d4,d0
	cmp.w	#SANS_ECRAN,d0
	bne	.c
.loin:	move.w	#$7fff,d0
	bra	.r
.c:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_44f12
.r:	ext.l	d0
	SORTIE
; d0.w = i -> d0 = menace la plus proche (delai < 30 ; MENACE / DELAI) ou -1.
F_45162:
	ENTREE
	move.w	d0,d4
	moveq	#-1,d6			; meilleur
	moveq	#30,d7			; delai
	moveq	#0,d5
.s:	cmp.w	d4,d5
	beq	.n
	OW	O_TYPE,d5,d0
	cmp.w	#9,d0
	blt	.n
	cmp.w	#11,d0
	beq	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_450f5
	cmp.w	d7,d0
	bge	.n
	move.w	d0,d7
	move.w	d5,d6
.n:	addq.w	#1,d5
	cmp.w	#61,d5
	blt	.s
	cmp.w	#-1,d6
	beq	.f
	OWS	O_MENACE,d4,d6,d0
	OWS	O_DELAI,d4,d7,d0
.f:	move.w	d6,d0
	ext.l	d0
	SORTIE
; d0.w = j -> d0 = premier vaisseau en vol dont la fiche (C974) est j, ou -1 (aussi en 9E14).
F_45353:
	ENTREE
	move.w	#-1,G_9E14(a5)
	move.w	d0,d4
	cmp.w	#-1,d4
	beq	.r
	moveq	#0,d5
.s:	OW	O_TYPE,d5,d0
	cmp.w	#12,d0
	blt	.t1
	OW	O_ETAT,d5,d1
	cmp.w	#9,d1
	bne	.ok
.t1:	cmp.w	#1,d0
	bne	.n
.ok:	OW	O_FICHE,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d5,G_9E14(a5)
	bra	.r
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
.r:	move.w	G_9E14(a5),d0
	ext.l	d0
	SORTIE

; --- consigne, vitesse voulue (1135, 11E9) ---------------------------------------------------------
F_2d09b	equ	o_consigne
F_2d124	equ	o_vers
F_2d1ed:				; d0.w = i -> |vitesse| en entier sature
	OV	O_VIT,d0,a0,d1
	bsr	m_long
	bra	en_mot
F_4596c:				; consigne vers la vitesse maximale
	OW	O_VMAX,d0,d1
	ext.l	d1
	asl.l	#8,d1
	bra	o_vers
F_458e1:				; consigne vers 0
	moveq	#0,d1
	bra	o_vers
F_44eb2:				; d0.w = i : decompte BE26
	move.w	d0,d1
	add.w	d1,d1
	subq.w	#1,O_BE26(a5,d1.w)
	tst.w	O_BE26(a5,d1.w)
	ble	F_44e3f
	or.w	#2,O_DRAPEAUX(a5,d1.w)
	rts
F_44ee4:				; d0.w = i -> 1 si l'etat n'est pas 1 et |vitesse| <= maximum
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_ETAT,d4,d1
	cmp.w	#1,d1
	beq	.non
	bsr	F_2d1ed
	OW	O_VMAX,d4,d1
	cmp.w	d1,d0
	bgt	.non
	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts
F_45440:				; d0.w = i -> 1 si les trois angles vises sont nuls
	add.w	d0,d0
	move.w	O_VISE_R(a5,d0.w),d1
	or.w	O_VISE_L(a5,d0.w),d1
	or.w	O_VISE_T(a5,d0.w),d1
	seq	d0
	and.l	#1,d0
	rts
; d0.w = i, d1.w = a : virage au hasard (lacet a, -a, tangage a, -a).
F_43ed8:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	add.w	d4,d4
	move.w	d1,d5
	moveq	#3,d0
	bsr	m_hasard
	tst.w	d0
	bne	.r1
	move.w	d5,O_VISE_L(a5,d4.w)
	bra	.f
.r1:	cmp.w	#1,d0
	bne	.r2
	neg.w	d5
	move.w	d5,O_VISE_L(a5,d4.w)
	bra	.f
.r2:	cmp.w	#2,d0
	bne	.r3
	move.w	d5,O_VISE_T(a5,d4.w)
	bra	.f
.r3:	neg.w	d5
	move.w	d5,O_VISE_T(a5,d4.w)
.f:	movem.l	(sp)+,d4-d5
	rts
; d0.w = i, d1.w = j, d2.w = k, d3.w = a : virage par rapport a la position de j predite a k
; pas, vue de i (0x43bc7) ; F_43af5 (d2.w = a) : a un pas, axes echanges.
F_43bc7:
	sub.l	a0,a0
	bra	p_virage
F_43af5:
	move.w	d2,d3
	move.w	#1,a0
p_virage:
	ENTREE_L 24
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	move.w	d3,d7
	move.l	a0,a4			; 0 : 0x43bc7, 1 : 0x43af5
	OWS	O_VISE_R,d4,#0,d0
	OV	O_POS,d5,a0,d0		; p = pos(j) + vit(j) x (k << 8)
	lea	-12(a6),a1
	bsr	v_copie
	OV	O_VIT,d5,a1,d0
	lea	-12(a6),a0
	tst.l	a4
	beq	.k
	exg	a0,a1
	bsr	v_plus			; (0x43af5 : p = pos + vit)
	bra	.rel
.k:	move.w	d6,d0
	ext.l	d0
	asl.l	#8,d0
	bsr	v_ajout_fois
.rel:	OV	O_POS,d4,a0,d0		; repere de i
	lea	-12(a6),a1
	bsr	v_moins
	lea	-12(a6),a0
	lea	-24(a6),a1
	move.w	d4,d0
	bsr	v_repere
	move.l	-24(a6),d0		; x
	move.l	-20(a6),d1		; y
	move.l	d0,d2
	abs_l	d2
	move.l	d1,d3
	abs_l	d3
	tst.l	a4
	bne	.af5
	cmp.l	d2,d3			; |y| > |x| ?
	bls	.tg
	tst.l	d0			; lacet = a (-a si x < 0)
	bpl	.lc1
	neg.w	d7
.lc1:	OWS	O_VISE_L,d4,d7,d0
	bra	.f
.af5:	cmp.l	d3,d2			; |x| < |y| ?
	bcc	.tg
	tst.l	d0			; lacet = a (-a si x > 0)
	ble	.lc1
	neg.w	d7
	bra	.lc1
.tg:	tst.l	d1			; tangage = a (-a si y > 0)
	ble	.tg1
	neg.w	d7
.tg1:	OWS	O_VISE_T,d4,d7,d0
.f:	SORTIE_L
F_2f80d	equ	o_postcombustion

; --- reaction, esquive, sequenceur (11DF) ---------------------------------------------------------
; d0.w = i : esquive de la menace (octet C854).
F_43cb3:
	ENTREE
	move.w	d0,d4
	OB	O_C854,d4,d5		; j
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	bsr	F_44e3f
	bra	.f
.a:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_450f5
	move.w	d0,d6			; delai
	cmp.w	#30,d6
	blt	.b
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_44eb2
	bra	.f
.b:	OV	O_POS,d5,a0,d0
	move.w	d4,d0
	bsr	F_27e41
	cmp.w	#75,G_COS_I(a5)
	ble	.c
	cmp.w	#-70,G_COS_J(a5)
	bge	.max
	move.w	d4,d0
	bsr	F_458e1
	bra	.vir
.c:	cmp.w	#-70,G_COS_I(a5)
	bge	.max
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_2f80d
	bra	.vir
.max:	move.w	d4,d0
	bsr	F_4596c
.vir:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	cmp.w	#-60,G_COS_I(a5)
	bge	.bc7
	cmp.w	#60,G_COS_J(a5)
	ble	.bc7
	move.w	d4,d0
	moveq	#14,d1
	bsr	F_43ed8
	bra	.f
.bc7:	move.w	G_COS_I(a5),d3		; max(min(cos_i, 25), 0)
	cmp.w	#25,d3
	ble	.m1
	moveq	#25,d3
.m1:	tst.w	d3
	bge	.m2
	moveq	#0,d3
.m2:	move.w	d6,d2
	asr.w	#1,d2
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_43bc7
.f:	SORTIE
; d0.w = i -> d0 = 1 si une reaction est en cours (drapeau 1).
F_43db7:
	ENTREE
	move.w	d0,d4
	bsr	F_45162
	cmp.w	#-1,d0
	beq	.a
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_44e62
.a:	move.w	d4,d0
	moveq	#1,d1
	bsr	F_44df8
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_43cb3
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_44df8
.f:	SORTIE
; d0.w = i -> d0 = 1 si occupe, 0 quand une nouvelle decision est due (sequenceur).
F_43e01:
	ENTREE
	move.w	d0,d4
	OW	O_ETAT,d4,d0
	cmp.w	#9,d0
	beq	.oc
	OW	O_TYPE,d4,d0
	cmp.w	#13,d0
	beq	.d
	move.w	d4,d0
	bsr	F_43db7
	tst.w	d0
	bne	.oc
.d:	subq.b	#1,O_C9B0(a5,d4.w)
	tst.b	O_C9B0(a5,d4.w)
	bgt	.oc
	addq.b	#1,O_C236(a5,d4.w)
	move.b	O_CA4C(a5,d4.w),O_C9B0(a5,d4.w)
	moveq	#0,d0
	bra	.f
.oc:	moveq	#1,d0
.f:	SORTIE

; --- sante, interpolation ------------------------------------------------------------------------
; d0.w = i -> d0 = sante (pourcentage : boucliers, blindage, structure, ponderes par la classe).
F_4646e:
	ENTREE
	move.w	d0,d4
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	bge	.v
	moveq	#100,d0
	bra	.f
.v:	move.w	d4,d0
	bsr	fiche
	move.w	d4,d1
	lsl.w	#3,d1
	lea	O_C85E(a5,d1.w),a1
	lea	.poids(pc),a2
	moveq	#0,d5			; s
	moveq	#4-1,d6
.k:	move.w	(a1)+,d0
	muls.w	(a2)+,d0
	ext.l	d0
	move.w	(a2)+,d1
	divs.w	(a0,d1.w),d0
	add.w	d0,d5
	dbra	d6,.k
	OB	O_D22C,d4,d0
	muls.w	#26,d0
	ext.l	d0
	divs.w	$10(a0),d0
	add.w	#26,d5
	sub.w	d0,d5
	move.w	d5,d0
.f:	ext.l	d0
	SORTIE
.poids:	dc.w	23,$5f,27,$61,12,$63,12,$65
; d0.w = objet -> a0 = fiche de sa classe.
fiche:	add.w	d0,d0
	move.w	O_CLASSE(a5,d0.w),d0
fiche_classe:				; d0.w = classe -> a0
	mulu.w	#$6f,d0
	lea	CLASSES(a5,d0.l),a0
	rts
; d2.w = x, a0 -> x0, x1, y0, y1 (mots) : interpolation lineaire bornee (0x46435).
F_46435:
	cmp.w	(a0),d2
	bge	.a
	move.w	4(a0),d0
	bra	.f
.a:	cmp.w	2(a0),d2
	ble	.b
	move.w	6(a0),d0
	bra	.f
.b:	move.w	6(a0),d0
	sub.w	4(a0),d0
	sub.w	(a0),d2
	muls.w	d2,d0
	ext.l	d0
	move.w	2(a0),d1
	sub.w	(a0),d1
	divs.w	d1,d0
	add.w	4(a0),d0
.f:	ext.l	d0
	rts

; --- etats des manoeuvres, cibles (11E9) -------------------------------------------------------
F_45841:				; d0.w = i, d1.w = manoeuvre
	move.w	d0,d2
	add.w	d2,d2
	move.w	d1,O_MANOEUVRE(a5,d2.w)
	clr.w	O_C34E(a5,d2.w)
	clr.b	O_ETAPE(a5,d0.w)
	rts
F_457fa:				; d0.w = i, d1.w = v
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	moveq	#-1,d1
	bsr	F_45841
	OWS	O_C364,d4,d5,d0
	move.b	#-1,O_CIBLE(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts
F_457a6:				; d0.w = i, d1.w = mode tactique
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_2d1c9
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457fa
	OWS	O_MODE,d4,d5,d0
	movem.l	(sp)+,d4-d5
	rts
F_45589:				; d0.w = j -> 1 si un vaisseau de type 11 le vise (dans d1 : lequel)
	moveq	#0,d1
.s:	move.w	d1,d2
	add.w	d2,d2
	cmp.w	#11,O_TYPE(a5,d2.w)
	bne	.n
	move.b	O_CIBLE(a5,d1.w),d2
	ext.w	d2
	cmp.w	d0,d2
	bne	.n
	moveq	#1,d0
	rts
.n:	addq.w	#1,d1
	cmp.w	#10,d1
	blt	.s
	moveq	#0,d0
	rts
F_451dd:				; d0.w = j -> 1 si absent, pas un chasseur, ou en manoeuvre 9
	cmp.w	#-1,d0
	beq	.v
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.v
	cmp.w	#9,O_MANOEUVRE(a5,d0.w)
	beq	.v
	moveq	#0,d0
	rts
.v:	moveq	#1,d0
	rts
F_45f97:				; d0.w = fiche k -> 1 si -1 ou octet 6EA6 + 0x2A k = 2 ou 3
	cmp.w	#-1,d0
	beq	.v
	muls.w	#$2a,d0
	move.b	$6ea6(a5,d0.l),d0
	cmp.b	#3,d0
	beq	.v
	cmp.b	#2,d0
	beq	.v
	moveq	#0,d0
	rts
.v:	moveq	#1,d0
	rts
; d0.w = i, d1.w = v -> d0 = premiere arme de i de type v, ou -1.
F_2f637:
	muls.w	#$33,d0
	lea	O_ARMES(a5,d0.l),a0
	move.b	(a0)+,d2
	ext.w	d2
	moveq	#0,d0
.s:	cmp.w	d2,d0
	bge	.non
	cmp.w	(a0),d1
	beq	.f
	addq.l	#5,a0
	addq.w	#1,d0
	bra	.s
.non:	moveq	#-1,d0
.f:	ext.l	d0
	rts
F_46513:				; missile (0x21) ?
	moveq	#$21,d1
	bra	F_2f637
; d0.w = s, d1.w = i -> Z = 0 (d0 = 1) si s est un ennemi de i en vol (type >= 12, etat != 9).
ennemi_vivant:
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.non
	cmp.w	#9,O_ETAT(a5,d0.w)
	beq	.non
	add.w	d1,d1
	move.w	O_EQUIPE(a5,d0.w),d0
	cmp.w	O_EQUIPE(a5,d1.w),d0
	beq	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
; d0.w = i, d1.w = dmax -> 1 si un ennemi est a moins de dmax (G_CA4A).
F_45afa:
	ENTREE
	move.w	d0,d4
	move.w	d1,d6
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	ennemi_vivant
	beq	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
	cmp.w	d6,d0
	bge	.n
	move.w	d5,G_CA4A(a5)
	moveq	#1,d0
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	moveq	#0,d0
.f:	SORTIE
; d0.w = j, d1.w = dmax -> 1 si un ennemi de j le vise a moins de dmax (non signe).
F_45cb9:
	ENTREE
	move.w	d0,d4
	move.w	d1,d6
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	ennemi_vivant
	beq	.n
	OB	O_CIBLE,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
	cmp.w	d6,d0
	bcc	.n
	move.w	d5,G_CA4A(a5)
	moveq	#1,d0
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d0
.f:	SORTIE
; d0.w = i, d1.w = dmax -> d0 = ennemi le plus proche (distance non signee < dmax) ou -1.
F_45a56:
	ENTREE
	move.w	d0,d4
	move.w	d1,d6
	clr.w	G_DIST(a5)
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	ennemi_vivant
	beq	.n
	OV	O_POS,d4,a0,d0
	move.w	d5,d0
	bsr	F_27de1
	cmp.w	d6,d0
	bcc	.n
	cmp.w	#-1,G_CA4A(a5)
	beq	.m
	cmp.w	G_DIST(a5),d0
	bge	.n
.m:	move.w	d5,G_CA4A(a5)
	move.w	d0,G_DIST(a5)
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	move.w	G_CA4A(a5),d5
	cmp.w	#-1,d5
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	move.w	d0,G_DIST(a5)
.f:	move.w	G_CA4A(a5),d0
	ext.l	d0
	SORTIE
; d0.w = a, d1.w = b -> 1 si b est derriere a, le nez sur lui, a moins de 7 000.
F_4546b:
	bsr	F_27ead
	cmp.w	#-60,G_COS_I(a5)
	bge	.non
	cmp.w	#85,G_COS_J(a5)
	ble	.non
	cmp.w	#7000,G_DIST(a5)
	bge	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
; d0.w = j -> d0 = un ennemi qui prend j en chasse, ou -1.
F_45500:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5
.s:	move.w	d5,d0
	move.w	d4,d1
	bsr	ennemi_vivant
	beq	.n
	OB	O_CIBLE,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_4546b
	tst.w	d0
	beq	.n
	move.w	d5,d0
	bra	.f
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	moveq	#-1,d0
.f:	ext.l	d0
	SORTIE
; d0.w = i -> 1 si sa cible reste valable.
F_46388:
	move.l	d4,-(sp)
	move.w	d0,d4
	OB	O_CIBLE,d4,d0
	move.w	d0,-(sp)
	bsr	F_451dd
	move.w	(sp)+,d1
	tst.w	d0
	bne	.non
	add.w	d1,d1
	move.w	d4,d2
	add.w	d2,d2
	move.w	O_EQUIPE(a5,d1.w),d0
	cmp.w	O_EQUIPE(a5,d2.w),d0
	beq	.non
	moveq	#1,d0
	bra	.f
.non:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts
; d0.w = i : nouvelle cible (le joueur, ou l'ennemi le plus proche a moins de 16 000).
F_43e60:
	ENTREE
	move.w	d0,d4
	OW	O_EQUIPE,d4,d0
	cmp.w	#1,d0
	bne	.p
	bsr	pourcent
	cmp.w	#50,d0
	bge	.p
	moveq	#0,d0
	move.w	#16000,d1
	bsr	F_45cb9
	tst.w	d0
	bne	.p
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	#5000,d0
	bge	.p
	clr.b	O_CIBLE(a5,d4.w)
	bra	.f
.p:	move.w	d4,d0
	move.w	#16000,d1
	bsr	F_45a56
	move.b	d0,O_CIBLE(a5,d4.w)
.f:	SORTIE
; d0.w = i : ordre 0 (attaque, 0x427bb), selon le mode tactique : -1 -> mode 5, C364 = 0xB ; 6 ->
; cible (0x42069) puis 0x421ac ; 5, 8, 9 et les autres : non modelises.
F_427bb:
	ENTREE
	move.w	d0,d4
	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne.s	.b
	OWS	O_MODE,d4,#5,d0
	OWS	O_C364,d4,#$B,d0
	bra.s	.f
.b:	cmp.w	#5,d0
	beq.s	.p
	cmp.w	#8,d0
	bne.s	.b6
.p:	move.w	d4,d0
	bsr	F_4264a
	bra.s	.f
.b6:	cmp.w	#6,d0
	bne.s	.b9
	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra.s	.f
.b9:	cmp.w	#9,d0
	bne.s	.ba
	move.w	d4,d0
	bsr	F_421cd
	bra.s	.f
.ba:	move.w	d4,d0			; (0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	SORTIE

; d0.w = i : mode 9, le groupe s'egaille (0x421cd) : vitesse maximale, cap sur le point de fuite
; (CA6A + 0xC i) quand les angles vises sont atteints ; apres 10 pas (C34E), retour au combat (mode 4
; si ordre 2, sinon 6 : 0x46337).
F_421cd:
	ENTREE
	move.w	d0,d4
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.b	d0
	beq.s	.c
	OV	$CA6A,d4,a0,d0
	move.w	d4,d0
	moveq	#0,d1
	bsr	p_viser_vec
.c:	move.w	d4,d0
	add.w	d0,d0
	addq.w	#1,O_C34E(a5,d0.w)
	cmp.w	#9,O_C34E(a5,d0.w)
	ble.s	.f
	moveq	#6,d2
	cmp.w	#2,O_ORDRE(a5,d0.w)
	bne.s	.m
	moveq	#4,d2
.m:	OB	O_CIBLE,d4,d1
	move.w	d4,d0
	bsr	F_46337
.f:	SORTIE

; d0.w = i, d1.w = dmax, d2.w = e : ennemi le plus proche a moins de dmax -> cible ; s'il y en a un :
; etape e (C364) -> d0 = 1, sinon 0 (0x4260f).
F_4260f:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d2,d5
	bsr	F_45a56
	move.b	d0,O_CIBLE(a5,d4.w)
	cmp.b	#-1,d0
	beq.s	.n
	OWS	O_C364,d4,d5,d0
	moveq	#1,d0
	bra.s	.f
.n:	moveq	#0,d0
.f:	movem.l	(sp)+,d4-d5
	rts

G_GROUPE	equ	$AE3C		; groupe : chef et ses ailiers (octets, fin -1)

; d0.w = i : groupe de i dans G_GROUPE : i, puis les vaisseaux dont il est le chef (0x455ef).
F_455ef:
	lea	G_GROUPE(a5),a0
	move.b	d0,(a0)+
	st	(a0)
	moveq	#0,d1
.s:	move.w	d1,d2
	add.w	d2,d2
	cmp.w	O_CHEF(a5,d2.w),d0
	bne.s	.n
	move.b	d1,(a0)+
	st	(a0)
.n:	addq.w	#1,d1
	cmp.w	#10,d1
	blt.s	.s
	rts

; d0.w = i : le groupe de i s'egaille (0x4567e) : pour chacun, point de fuite CA6A + 0xC s =
; position + 10 x (position - centre du groupe) (0x45629 : centre, dans la pile), mode tactique 9.
F_4567e:
	ENTREE
	bsr	F_455ef
	lea	-12(sp),sp		; centre
	move.l	sp,a3
	clr.l	(a3)
	clr.l	4(a3)
	clr.l	8(a3)
	moveq	#0,d6			; n
.c:	move.b	G_GROUPE(a5,d6.w),d0
	ext.w	d0
	cmp.w	#-1,d0
	beq.s	.c2
	OV	O_POS,d0,a0,d0
	move.l	a3,a1
	bsr	v_plus
	addq.w	#1,d6
	bra.s	.c
.c2:	tst.w	d6
	beq.s	.g
	moveq	#3-1,d5
	move.l	a3,a2
.d:	move.l	(a2),d0
	move.l	d6,d1
	and.l	#$ffff,d1
	lsl.l	#8,d1
	bsr	m_fdiv
	move.l	d0,(a2)+
	dbra	d5,.d
.g:	moveq	#0,d7			; k
.l:	move.b	G_GROUPE(a5,d7.w),d4
	ext.w	d4			; s
	cmp.w	#-1,d4
	beq.s	.f
	OV	O_POS,d4,a2,d0
	OV	$CA6A,d4,a4,d0
	move.l	(a2),(a4)		; point = position - centre
	move.l	4(a2),4(a4)
	move.l	8(a2),8(a4)
	move.l	a3,a0
	move.l	a4,a1
	bsr	v_moins
	move.l	a4,a0
	move.l	#$a00,d0
	bsr	v_fois
	move.l	a2,a0
	move.l	a4,a1
	bsr	v_plus
	move.w	d4,d0
	bsr	F_2d1c9
	move.w	d4,d0
	moveq	#9,d1
	bsr	F_457a6
	addq.w	#1,d7
	bra.s	.l
.f:	lea	12(sp),sp
	SORTIE

; d0.w = i : ordre 0, modes 5 et 8 (0x4264a), selon l'etape (C364) : 10 croisiere vers le point de
; l'ordre (ADC4 + 0xC i), ennemi a moins de 14 000 -> 11, a plus de 8 000 du point -> 8 ; 8 retour au
; point (a moins de 3 000 -> 10) ; 11 attaque de la cible (perdue : nouvelle, sinon 10 ; a moins de
; 10 000 : 0x4567e, non modelise) ; -1 -> 11 ; autres : mode -1 (0x41e94).
F_4264a:
	ENTREE
	move.w	d0,d4
	OB	O_CIBLE,d4,d5		; di
	move.w	d4,d0
	mulu.w	#$c,d0
	add.w	#$adc4,d0
	lea	(a5,d0.l),a2		; point de l'ordre
	OW	O_C364,d4,d0
	cmp.w	#10,d0
	bne	.e8
	move.w	d4,d0
	bsr	F_4593e
	bsr	.cherche
	bne	.f
	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27de1
	cmp.w	#$1f40,d0
	ble	.f
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_457fa
	bra	.f
.e8:	cmp.w	#8,d0
	bne.s	.e11
	move.w	d4,d0
	bsr	F_4593e
	bsr	.cherche
	bne	.f
	move.w	d4,d0
	move.l	a2,a0
	bsr	F_27e41
	cmp.w	#$bb8,G_DIST(a5)
	bge.s	.e8b
	move.w	d4,d0
	moveq	#$a,d1
	bsr	F_457fa
	bra	.f
.e8b:	move.w	d4,d0
	move.l	a2,a0
	bsr	p_viser_point
	move.w	d4,d0
	moveq	#7,d1
	bsr	F_4522e
	bra	.f
.e11:	cmp.w	#11,d0
	bne.s	.em
	move.w	d4,d0
	bsr	F_4596c
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq.s	.e11b
	bsr	.cherche
	bne.s	.f
	move.w	d4,d0			; (0x45821 : manoeuvre finie, etape 10)
	moveq	#-1,d1
	bsr	F_45841
	OWS	O_C364,d4,#$a,d0
	bra.s	.f
.e11b:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	cmp.w	#$2710,G_DIST(a5)
	bge.s	.e11c
	move.w	d4,d0			; (cible a moins de 10 000 : le groupe s'egaille)
	bsr	F_4567e
	bra.s	.f
.e11c:	move.w	d4,d0
	bsr	F_45440
	tst.b	d0
	beq.s	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra.s	.f
.em:	cmp.w	#-1,d0
	bne.s	.ea
	move.w	d4,d0
	moveq	#$b,d1
	bsr	F_457fa
	bra.s	.f
.ea:	move.w	d4,d0			; (0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	SORTIE
.cherche:				; ennemi a moins de 14 000 -> etape 11 (Z = 0 si trouve)
	move.w	d4,d0
	move.w	#$36b0,d1
	moveq	#$b,d2
	bsr	F_4260f
	tst.w	d0
	rts
; d0.w = i -> d0 = cible (prise en chasse, sinon cible valable, sinon nouvelle).
F_42069:
	ENTREE
	move.w	d0,d4
	bsr	F_45500
	move.w	d0,d5
	cmp.w	#-1,d5
	beq	.b
	OB	O_CIBLE,d4,d0
	cmp.w	d5,d0
	beq	.b
	move.b	d5,O_CIBLE(a5,d4.w)
	bra	.f
.b:	move.w	d4,d0
	bsr	F_46388
	tst.w	d0
	bne	.f
	move.w	d4,d0
	bsr	F_43e60
.f:	OB	O_CIBLE,d4,d0
	ext.l	d0
	SORTIE
; d0.w = i -> d0 = cible (ordre 2 : celle du chef si la sante le permet, sinon 0x42069).
F_420b3:
	ENTREE
	move.w	d0,d4
	OW	O_GROUPE,d4,d0
	bsr	F_45353
	move.w	d0,d5			; p
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	bsr	F_42069
	move.b	d0,O_CIBLE(a5,d4.w)
	bra	.r
.a:	OW	O_TYPE,d5,d0
	cmp.w	#1,d0
	beq	.b
	OW	O_GROUPE,d4,d0
	bsr	F_45f97
	tst.w	d0
	beq	.c
.b:	move.w	d4,d0
	bsr	F_42069
	bra	.r
.c:	move.w	d4,d0
	bsr	F_4646e
	move.w	d0,d6			; h
	OW	O_PILOTE,d4,d1
	cmp.w	#4,d1
	ble	.c1
	moveq	#4,d1
.c1:	tst.w	d1
	bge	.c2
	moveq	#0,d1
.c2:	muls.w	#15,d1
	moveq	#70,d0
	sub.w	d1,d0
	cmp.w	d0,d6
	ble	.d
	move.b	d5,O_CIBLE(a5,d4.w)
	OW	O_EQUIPE,d5,d0
	OW	O_EQUIPE,d4,d1
	cmp.w	d1,d0
	bne	.r
	move.b	#-1,O_CIBLE(a5,d4.w)
	bra	.r
.d:	move.w	d4,d0
	bsr	F_46388
	tst.w	d0
	beq	.e
	bsr	pourcent
	cmp.w	#3,d0
	ble	.e
	move.w	d4,d0
	bsr	F_42069
	bra	.r
.e:	move.b	d5,O_CIBLE(a5,d4.w)
.r:	OB	O_CIBLE,d4,d0
	ext.l	d0
	SORTIE

; --- choix de la manoeuvre (11DF) -------------------------------------------------------------------
F_44541:				; d0.w = i -> agressivite en 3 niveaux
	move.b	O_AGR(a5,d0.w),d1
	moveq	#0,d0
	cmp.b	#15,d1
	blt	.f
	moveq	#1,d0
	cmp.b	#30,d1
	blt	.f
	moveq	#2,d0
.f:	rts
; d0.w = i -> d0 = manoeuvre au hasard dans la liste du pilote (pointeur DGROUP:3200).
F_44565:
	move.l	d4,-(sp)
	OW	O_PILOTE,d0,d0
	add.w	d0,d0
	moveq	#0,d4
	move.w	$3200(a5,d0.w),d4	; p
	moveq	#0,d0			; n
	move.l	d4,d1
.n:	cmp.b	#$ff,(a5,d1.l)
	beq	.t
	addq.w	#1,d0
	addq.w	#1,d1
	and.l	#$ffff,d1
	bra	.n
.t:	bsr	m_hasard
	add.w	d0,d4
	move.b	(a5,d4.l),d0
	ext.w	d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
; d0.w = i, d1.w = adresse de la ligne (seuil, manoeuvre A, B) -> d0 = manoeuvre (0x44740).
F_44740:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5			; tab
	OW	O_MANOEUVRE,d4,d6	; cur
	moveq	#0,d7			; change
	cmp.w	#-1,d6
	bne	.a
	moveq	#1,d7
.a:	move.b	1(a5,d5.l),d0
	ext.w	d0
	cmp.w	d6,d0
	beq	.b
	move.b	2(a5,d5.l),d0
	ext.w	d0
	cmp.w	d6,d0
	beq	.b
	bsr	pourcent
	cmp.w	#10,d0
	bge	.b
	cmp.b	#45,1(a5,d5.l)
	bge	.b
	cmp.b	#45,2(a5,d5.l)
	bge	.b
	moveq	#1,d7
.b:	tst.w	d7
	bne	.c
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#5,d0
	bge	.r
	moveq	#1,d7
.c:	moveq	#100,d0
	bsr	m_hasard
	move.b	(a5,d5.l),d1
	ext.w	d1
	cmp.w	d1,d0
	bge	.c2
	move.b	1(a5,d5.l),d6
	bra	.c3
.c2:	move.b	2(a5,d5.l),d6
.c3:	ext.w	d6
.r:	move.w	d6,d0
	ext.l	d0
	SORTIE
; d0.w = i, d1.w = situation -> manoeuvre (pilotes de l'equipe 1 : table 3627).
F_447f2:
	ENTREE
	move.w	d0,d4
	OW	O_PILOTE,d4,d5
	muls.w	#$51,d5
	mulu.w	#9,d1
	add.w	d1,d5
	move.w	d4,d0
	bsr	F_44541
	mulu.w	#3,d0
	add.w	d0,d5
	add.w	#$3627,d5
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_44740
	cmp.w	#$2d,d0
	bne	.a
	moveq	#$1d,d0
	bra	.f
.a:	cmp.w	#$2e,d0
	bne	.f
	move.w	d4,d0
	bsr	F_44565
.f:	SORTIE
; d0.w = i, d1.w = situation -> manoeuvre d'un pilote sans table (0x44596).
F_44596:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5			; sit
	moveq	#1,d6			; neuf
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#3,d0
	blt	.a
	OW	O_MANOEUVRE,d4,d0
	cmp.w	#-1,d0
	beq	.a
	moveq	#0,d6
.a:	move.w	d4,d0
	bsr	F_44541
	cmp.w	#2,d0
	bne	.b
	moveq	#$15,d0
	bra	.f
.b:	OW	O_SITUATION,d4,d0
	cmp.w	d5,d0
	beq	.b1
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#20,d0
	bge	.c
.b1:	tst.w	d6
	bne	.c
	cmp.w	#0,d5
	beq	.b2
	cmp.w	#3,d5
	beq	.b2
	cmp.w	#4,d5
	beq	.b2
	cmp.w	#7,d5
	bne	.c
.b2:	OW	O_MANOEUVRE,d4,d0
	bra	.f
.c:	OW	O_PILOTE,d4,d7		; niv
	tst.w	d5
	bne	.s1
	OB	O_CIBLE,d4,d0		; situation 0
	OW	O_TYPE,d0,d0
	cmp.w	#13,d0
	bne	.s0
	moveq	#$1d,d0
	bra	.f
.s0:	bsr	pourcent
	move.w	d7,d1
	mulu.w	#5,d1
	add.w	#60,d1
	cmp.w	d1,d0
	bge	.liste
	moveq	#$28,d0
	bra	.f
.s1:	cmp.w	#1,d5
	bne	.s2
	moveq	#$e,d0
	bra	.f
.s2:	cmp.w	#2,d5
	bne	.s3
	moveq	#$27,d0
	bra	.f
.s3:	cmp.w	#3,d5
	bne	.s4
	move.w	d4,d0
	bsr	F_46513
	cmp.w	#-1,d0
	beq	.liste
	bsr	pourcent
	cmp.w	#10,d0
	bge	.liste
	moveq	#$16,d0
	bra	.f
.s4:	cmp.w	#4,d5
	bne	.s5
	moveq	#100,d0
	bsr	m_hasard
	move.w	d7,d1
	mulu.w	#20,d1
	add.w	#30,d1
	cmp.w	d1,d0
	bge	.liste
	moveq	#$1d,d0
	bra	.f
.s5:	cmp.w	#5,d5
	bne	.s6
	moveq	#$1a,d0
	bra	.f
.s6:	cmp.w	#6,d5
	bne	.s7
	moveq	#$d,d0
	cmp.w	#2,d7
	blt	.f
	moveq	#$f,d0
	bra	.f
.s7:	cmp.w	#7,d5
	beq	.liste
	cmp.w	#8,d5
	bne	.s9
	moveq	#$2a,d0
	bra	.f
.s9:	moveq	#$e,d0
	bra	.f
.liste:	move.w	d4,d0
	bsr	F_44565
.f:	ext.l	d0
	SORTIE
; d0.w = i, d1.w = situation : nouvelle manoeuvre (tables des pilotes nommes 320A, 3627, ou
; 0x44596).
F_44859:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	OW	O_MANOEUVRE,d4,d6	; cur
	OB	O_D1A2,d4,d7		; k
	cmp.w	#-1,d7
	bne	.t
	OW	O_EQUIPE,d4,d0
	cmp.w	#1,d0
	bne	.s
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_447f2
	bra	.r
.s:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_44596
	bra	.r
.t:	muls.w	#$51,d7
	mulu.w	#9,d5
	add.w	d5,d7
	move.w	d4,d0
	bsr	F_44541
	mulu.w	#3,d0
	add.w	d0,d7
	add.w	#$320a,d7
	move.w	d4,d0
	move.w	d7,d1
	bsr	F_44740
.r:	cmp.w	d0,d6
	beq	.f
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_45841
.f:	SORTIE
; d0.w = i, d1.w = situation : agressivite (octet BE4E) selon la situation et la sante.
F_448ed:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	OW	O_PILOTE,d4,d6		; niv
	move.b	$37bc(a5,d6.w),d7	; base (octet)
	OB	O_AGR,d4,d0		; a
	cmp.w	#-1,d5
	beq	.m2
	cmp.w	#2,d5
	bne	.a
.m2:	sub.b	$37ce(a5,d6.w),d0
	bra	.e
.a:	cmp.w	#3,d5
	beq	.p
	cmp.w	#4,d5
	beq	.p
	cmp.w	#7,d5
	bne	.b
.p:	add.b	d7,d0
	bra	.e
.b:	cmp.w	#5,d5
	bne	.c
	sub.b	d7,d0
	bra	.e
.c:	cmp.w	#6,d5
	bne	.d
	move.b	d7,d1
	add.b	d1,d1
	add.b	d1,d0
	bra	.e
.d:	cmp.w	#8,d5
	bne	.e
	ext.w	d0
	ext.l	d0
	divs.w	#2,d0
.e:	move.b	d0,O_AGR(a5,d4.w)
	move.w	d4,d0
	bsr	F_4646e			; h
	move.b	O_AGR(a5,d4.w),d1
	cmp.w	#40,d0
	bge	.h1
	move.b	d7,d2
	add.b	d2,d2
	add.b	d2,d1
	bra	.h
.h1:	cmp.w	#75,d0
	bge	.h2
	ext.w	d1
	move.b	d7,d2
	ext.w	d2
	add.w	d2,d1
	cmp.w	#28,d1
	ble	.h
	moveq	#28,d1
	bra	.h
.h2:	cmp.b	#7,d1
	ble	.h
	moveq	#7,d1
.h:	move.b	d1,O_AGR(a5,d4.w)
	cmp.w	#6,d5
	bne	.g
	cmp.b	#30,d1
	blt	.g
	move.b	#29,O_AGR(a5,d4.w)
.g:	tst.b	O_AGR(a5,d4.w)
	bpl	.f
	clr.b	O_AGR(a5,d4.w)
.f:	SORTIE
; d0.w = i : agressivite selon la sante (objets 12 et plus seulement : sans effet sur les
; vaisseaux 0-9, seuls a l'appeler ; le reste, comme dans l'original, n'est jamais atteint).
F_444c9:
	cmp.w	#12,d0
	blt	.r
	ENTREE
	move.w	d0,d4
	OW	O_PILOTE,d4,d0
	tst.b	$37bc(a5,d0.w)
	bne	.a
	moveq	#100,d2
	bra	.b
.a:	move.w	d4,d0
	bsr	F_4646e
	move.w	d0,d2
.b:	moveq	#30,d0
	cmp.w	#30,d2
	blt	.e
	lea	.t1(pc),a0
	cmp.w	#75,d2
	blt	.c
	lea	.t2(pc),a0
.c:	bsr	F_46435
.e:	move.b	d0,O_AGR(a5,d4.w)
	SORTIE
.r:	rts
.t1:	dc.w	30,74,29,15
.t2:	dc.w	75,100,14,0
; d0.w = i : situation tactique vis-a-vis de la cible (31C4 + 2 i), agressivite, manoeuvre.
F_449d4:
	ENTREE
	move.w	d0,d4
	OB	O_CIBLE,d4,d5		; c
	OB	O_AGR,d4,d0
	move.w	d0,-(sp)		; agr0
	moveq	#-1,d6			; sit
	moveq	#0,d7			; sans
	move.w	d4,d0
	bsr	F_45589
	tst.w	d0
	beq	.a
	moveq	#6,d6
	bra	.sit
.a:	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.b
	moveq	#1,d7
	bra	.sit
.b:	OW	O_ETAT,d5,d0
	cmp.w	#9,d0
	bne	.c
	moveq	#8,d6
	bra	.sit
.c:	moveq	#0,d6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	cmp.w	#8000,G_DIST(a5)
	ble	.c1
	moveq	#2,d6
	bra	.sit
.c1:	tst.b	O_C942(a5,d4.w)
	ble	.c2
	moveq	#7,d6
	bra	.sit
.c2:	cmp.w	#55,G_COS_I(a5)
	ble	.c3
	cmp.w	#-55,G_COS_J(a5)
	bge	.c3
	moveq	#5,d6
	bra	.sit
.c3:	cmp.w	#75,G_COS_I(a5)
	ble	.c4
	cmp.w	#75,G_COS_J(a5)
	ble	.c4
	moveq	#4,d6
	bra	.sit
.c4:	cmp.w	#-60,G_COS_I(a5)
	bge	.c5
	cmp.w	#85,G_COS_J(a5)
	ble	.c5
	cmp.w	#7000,G_DIST(a5)
	bge	.c5
	moveq	#3,d6
	bra	.sit
.c5:	OL	O_CONSIGNE,d5,d0
	cmp.l	#$14,d0
	bge	.sit
	moveq	#1,d6
.sit:	move.w	d4,d0
	move.w	d6,d1
	bsr	F_448ed
	cmp.w	#-1,d6
	beq	.d
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_44859
	bra	.radio
.d:	tst.w	d7
	beq	.radio
	move.w	d4,d0
	move.w	#16000,d1
	bsr	F_45afa
	tst.w	d0
	bne	.d1
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
	bra	.d2
.d1:	move.w	d4,d0
	bsr	F_43e60
.d2:	move.w	d4,d0
	bsr	F_444c9
.radio:	cmp.w	G_AILIER(a5),d4		; l'ailier designe : messages radio
	bne	.fin
	cmp.w	#12,O_TYPE(a5)
	bne	.fin
	move.w	G_AILIER(a5),d0
	cmp.b	#-1,O_D236(a5,d0.w)
	bne	.fin
	cmp.w	#15,(sp)
	bge	.r1
	cmp.b	#15,O_AGR(a5,d4.w)
	blt	.r1
	move.w	d4,d0			; devenu agressif : message 4
	moveq	#4,d1
	bsr	F_24410
	bra	.fin
.r1:	moveq	#0,d0
	bsr	F_4646e
	move.w	d0,d5			; h0
	bsr	c_rand
	mulu.w	#1000,d0
	moveq	#15,d1
	lsr.l	d1,d0
	cmp.w	#4,d0
	bge	.fin
	cmp.w	#35,d5
	bge	.fin
	move.w	d4,d0			; le joueur faiblit : 8 si l'ailier va mieux, sinon 4
	bsr	F_4646e
	moveq	#4,d1
	cmp.w	d5,d0
	ble	.r2
	moveq	#8,d1
.r2:	move.w	d4,d0
	bsr	F_24410
.fin:	addq.l	#2,sp
	OWS	O_SITUATION,d4,d6,d0
	SORTIE

; --- visee (110B) -------------------------------------------------------------------------------
; a0 = vecteur -> d0 = longueur (0 : nul), d1 = azimut, d2 = elevation (0x27262).
p_spherique:
	movem.l	d4-d5/a2,-(sp)
	move.l	a0,a2
	bsr	m_long
	move.l	d0,d4			; L
	beq	.f
	move.l	(a2),d0
	move.l	8(a2),d1
	bsr	m_hypot
	move.l	d0,d1
	move.l	8(a2),d0
	bsr	m_fdiv
	bsr	m_acos
	move.w	d0,d5			; azimut
	tst.l	(a2)
	bpl	.a
	neg.w	d5
.a:	move.l	4(a2),d0
	move.l	d4,d1
	bsr	m_fdiv
	bsr	m_acos
	sub.w	#90,d0
	move.w	d0,d2
	ext.l	d2
	move.w	d5,d1
	ext.l	d1
	move.l	d4,d0
.f:	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = k, a0 = vecteur (monde) : angles de lacet et de tangage vises pour amener le
; nez de i sur le vecteur, a k degres pres (0x28149 / 0x28026, mode : octet B84A + i) ; d0 = 1 si
; le vecteur est nul.
p_viser_vec:
	ENTREE_L 12
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; c : vecteur dans le repere de i
	bsr	v_repere
	cmp.b	#1,O_B84A(a5,d4.w)
	bne	.m0
	lea	-12(a6),a0		; mode 1 : azimut, elevation
	bsr	p_spherique
	tst.l	d0
	beq	.nul
	move.w	d1,d6			; a
	move.w	d2,d7			; b
	tst.w	d6
	ble	.m1
	sub.w	d5,d6
	bra	.ecr
.m1:	add.w	d5,d6
	bra	.ecr
.m0:	lea	-12(a6),a0
	bsr	m_long
	move.l	d0,a2			; L
	tst.l	d0
	beq	.nul
	move.l	-12(a6),d0
	move.l	-4(a6),d1
	bsr	m_hypot
	move.l	d0,d1
	move.l	-12(a6),d0
	bsr	m_fdiv
	bsr	m_asin
	move.w	d0,d6			; a
	move.l	-8(a6),d0
	move.l	a2,d1
	bsr	m_fdiv
	bsr	m_asin
	move.w	d0,d7
	neg.w	d7			; b
	tst.l	-4(a6)			; cible derriere
	bpl	.k
	neg.w	d6
	tst.w	d7
	ble	.b1
	add.w	#180,d7
	bra	.k
.b1:	sub.w	#180,d7
.k:	tst.w	d7
	ble	.k1
	sub.w	d5,d7
	bra	.ecr
.k1:	add.w	d5,d7
.ecr:	move.w	d6,d0
	neg.w	d0
	bsr	angle180
	OWS	O_VISE_L,d4,d0,d1
	move.w	d7,d0
	neg.w	d0
	bsr	angle180
	OWS	O_VISE_T,d4,d0,d1
	moveq	#0,d0
	bra	.f
.nul:	moveq	#1,d0
.f:	SORTIE_L
; d0.w = i, a0 = point : viser le point (0x28177).
p_viser_point:
	movem.l	d4,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.l	sp,a1
	bsr	v_copie
	OV	O_POS,d4,a0,d0
	move.l	sp,a1
	bsr	v_moins
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_viser_vec
	lea	12(sp),sp
	movem.l	(sp)+,d4
	rts
F_281ac:				; d0.w = i, d1.w = j : viser l'objet j
	OV	O_POS,d1,a0,d1
	bra	p_viser_point
; d0.w = i, d1.w = j : viser derriere j (0x28205, rayon + 500) ; au-dessus (0x28268).
F_28205:
	moveq	#0,d2
	bra	p_viser_decale
F_28268:
	moveq	#1,d2
p_viser_decale:
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copie
	OW	O_RAYON,d5,d0
	add.w	#500,d0
	OV	O_HAUT,d5,a1,d1
	tst.w	d2
	bne	.d
	neg.w	d0
	OV	O_AVANT,d5,a1,d1
.d:	move.l	sp,a0
	bsr	v_decaler
	move.w	d4,d0
	move.l	sp,a0
	bsr	p_viser_point
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i, d1.w = s : axes de s = axes de i (0x27bc4).
F_27bc4:
	movem.l	a2-a3,-(sp)
	OV	O_DROITE,d0,a2,d0
	OV	O_DROITE,d1,a3,d1
	moveq	#3-1,d0
.v:	move.l	a2,a0
	move.l	a3,a1
	bsr	v_copie
	lea	O_HAUT-O_DROITE(a2),a2
	lea	O_HAUT-O_DROITE(a3),a3
	dbra	d0,.v
	movem.l	(sp)+,a2-a3
	rts

; --- execution des manoeuvres (1205, 11E9) -------------------------------------------------------
F_465fb:				; d0.w = i : fin de la manoeuvre
	move.l	d0,-(sp)
	moveq	#-1,d1
	bsr	F_4588f
	move.l	(sp)+,d0
	moveq	#-1,d1
	bra	F_45841
F_45865:				; d0.w = i, d1.w = manoeuvre
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_MANOEUVRE,d4,d2
	cmp.w	d1,d2
	beq	.f
	bsr	F_45841
	move.w	d4,d0
	bsr	F_2d1c9
.f:	move.l	(sp)+,d4
	rts
F_46709:				; d0.w = i : etape suivante
	OW	O_MANOEUVRE,d0,d1
	cmp.w	#-1,d1
	beq	.f
	addq.b	#1,O_ETAPE(a5,d0.w)
.f:	rts
F_4593e:				; d0.w = i : consigne vers la vitesse de croisiere de la classe
	move.l	d0,-(sp)
	bsr	fiche
	move.w	$16(a0),d1
	ext.l	d1
	asl.l	#8,d1
	move.l	(sp)+,d0
	bra	o_vers
F_45a3b:				; d0.w = dmin -> 1 si G_DIST < dmin et G_COS_J < -50
	cmp.w	G_DIST(a5),d0
	ble	.non
	cmp.w	#-50,G_COS_J(a5)
	bge	.non
	moveq	#1,d0
	rts
.non:	moveq	#0,d0
	rts
F_44b9c:				; d0.w = i, d1.w = d : tenir la distance d
	cmp.w	G_DIST(a5),d1
	bge	.a
	bra	F_4596c
.a:	beq	.b
	bra	F_458e1
.b:	OB	O_CIBLE,d0,d1
	OL	O_CONSIGNE,d1,d1
	bra	o_vers
F_2f87d:				; d0.w = i : etat 3 pour 10 pas
	OWS	O_MINUTEUR,d0,#10,d1
	moveq	#3,d1
	bra	F_4588f
; d0.w = i -> d0 = acceleration de la classe (+0x1C, + un tiers si octet D1A2 > 8) (0x26bda).
F_26bda:
	move.w	d0,d2
	bsr	fiche
	move.l	$1c(a0),d0
	cmp.w	#10,d2
	bge	.f
	cmp.b	#8,O_D1A2(a5,d2.w)
	ble	.f
	move.l	d0,d1
	divs.l	#3,d1
	add.l	d1,d0
.f:	rts
; d0.w = i, d1.w = lim : angles de lacet et de tangage bornes a +-lim.
F_4522e:
	add.w	d0,d0
	move.w	d1,d2
	neg.w	d2
	lea	O_VISE_L(a5,d0.w),a0
	bsr	.b
	lea	O_VISE_T(a5,d0.w),a0
.b:	cmp.w	(a0),d1
	bge	.b1
	move.w	d1,(a0)
	rts
.b1:	cmp.w	(a0),d2
	ble	.b2
	move.w	d2,(a0)
.b2:	rts
; d0.w = i, d1.w = j -> d0 = roulis pour aligner le haut de i sur celui de j (0x27f90).
F_27f90:
	movem.l	d4-d5/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	move.w	d1,d5
	OV	O_HAUT,d4,a2,d0
	move.l	a2,a0
	OV	O_DROITE,d5,a1,d0
	bsr	m_scal
	move.l	d0,(sp)
	move.l	a2,a0
	OV	O_HAUT,d5,a1,d0
	bsr	m_scal
	move.l	d0,4(sp)
	clr.l	8(sp)
	move.l	sp,a0
	bsr	m_norm
	move.l	4(sp),d0
	bsr	m_acos
	tst.l	(sp)
	bmi	.a
	neg.w	d0
	add.w	#360,d0
.a:	bsr	angle180
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5/a2
	rts
; d0.w = i, d1.w = d, d2 = c (mot long) : consigne vers c, directement ou par pas (0x44018).
F_44018:
	movem.l	d4-d7,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.l	d2,d6
	OL	O_CONSIGNE,d4,d0
	bsr	en_mot
	cmp.w	#1,d0
	bge	.a
	moveq	#1,d0
.a:	moveq	#0,d7
	move.w	d5,d7
	divu.w	d0,d7			; q = d / max(...) (non signes)
	and.l	#$ffff,d7
	move.w	d4,d0
	bsr	F_26bda
	muls.l	d7,d0			; e
	OL	O_CONSIGNE,d4,d1
	move.l	d6,d2
	sub.l	d1,d2
	abs_l	d2
	sub.l	d2,d0			; h
	bgt	.b
	move.w	d4,d0
	move.l	d6,d1
	bsr	o_vers
	bra	.f
.b:	cmp.l	#$3200,d0
	bge	.c
	move.w	d4,d0
	move.l	#$100,d1
	bsr	o_consigne
	bra	.f
.c:	move.w	d4,d0
	bsr	F_26bda
	move.l	d0,d1
	move.w	d4,d0
	bsr	o_consigne
.f:	movem.l	(sp)+,d4-d7
	rts
; d0.w = i, a0 = point, d1.w = j : tenir la formation au point (0x440ed).
p_formation:
	ENTREE_L 40
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; p
	bsr	v_copie
	moveq	#0,d7			; drapeau
	OL	O_CONSIGNE,d5,d0	; c = max(consigne de j - 0x200, 0)
	sub.l	#$200,d0
	bpl	.c
	moveq	#0,d0
.c:	move.l	d0,-40(a6)
	OV	O_AVANT,d5,a0,d0	; t1 = avant de j x (15 x consigne de j)
	lea	-24(a6),a1
	bsr	v_copie
	OL	O_CONSIGNE,d5,d0
	muls.l	#15,d0
	lea	-24(a6),a0
	bsr	v_fois
	lea	-12(a6),a0		; t2 = p + t1
	lea	-36(a6),a1
	bsr	v_copie
	lea	-24(a6),a0
	lea	-36(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-36(a6),a0
	bsr	F_27e41
	move.w	G_COS_I(a5),d6		; cos1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_27e41
	tst.w	G_COS_I(a5)
	bge	.d
	move.w	d4,d0
	moveq	#0,d1
	bsr	o_vers
	OL	O_CONSIGNE,d5,d0
	bsr	en_mot
	cmp.w	#1,d0
	bge	.d1
	moveq	#1,d0
.d1:	move.w	G_DIST(a5),d1
	ext.l	d1
	divs.w	d0,d1
	cmp.w	#$31,d1
	ble	.e
	moveq	#1,d7
	bra	.e
.d:	cmp.w	#175,G_DIST(a5)
	ble	.e
	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
.e:	move.w	d4,d0
	move.w	G_DIST(a5),d1
	move.l	-40(a6),d2
	bsr	F_44018
	cmp.w	#85,G_COS_I(a5)
	ble	.g
	cmp.w	#175,G_DIST(a5)
	ble	.g
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27f90
	OWS	O_VISE_R,d4,d0,d1
.g:	tst.w	d7
	beq	.h
	lea	G_VEC(a5),a0
	lea	-36(a6),a1
	bsr	v_copie
	move.w	d4,d0
	moveq	#0,d1
	lea	-36(a6),a0
	bsr	p_viser_vec
.h:	cmp.w	#175,G_DIST(a5)
	bge	.k
	cmp.w	#90,d6
	ble	.i
	move.w	d5,d0			; en place : axes et vitesse de j
	move.w	d4,d1
	bsr	F_27bc4
	move.w	d4,d0
	bsr	F_2d1c9
	OL	O_CONSIGNE,d5,d1
	move.w	d4,d0
	bsr	o_vers
	bra	.f
.i:	move.w	d4,d0
	moveq	#0,d1
	lea	-24(a6),a0
	bsr	p_viser_vec
.k:	cmp.w	#600,G_DIST(a5)
	bge	.f
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_4522e
.f:	SORTIE_L

; --- les manoeuvres : d0.w = i, d1.w = j (cible) ; d4 = i, d5 = j ---------------------------------
MAN	macro				; entree d'une manoeuvre
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	endm
ETAPE	macro				; \1 = etape (octet BEA8 + i, mot signe)
	OB	O_ETAPE,d4,\1
	endm

F_476b7:				; manoeuvre 2 : degagement
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	moveq	#10,d2
	cmp.w	#80,G_COS_I(a5)
	ble	.a0
	moveq	#40,d2
.a0:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_43af5
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	OW	O_RAYON,d5,d0
	mulu.w	#3,d0
	cmp.w	G_DIST(a5),d0
	bge	.b
	move.w	d4,d0			; assez loin : virage au hasard et fin
	moveq	#8,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.b:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.c
	cmp.w	#80,G_COS_I(a5)
	ble	.b1
	move.w	d4,d0
	move.w	d5,d1
	moveq	#40,d2
	bsr	F_43af5
	bra	.c
.b1:	cmp.w	#-65,G_COS_I(a5)
	blt	.b2
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#4,d0
	bge	.c
.b2:	move.w	d4,d0
	moveq	#16,d1
	bsr	F_43ed8
.c:	move.w	G_DIST(a5),d0
	cmp.w	G_SECURITE(a5),d0
	ble	.c1
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#10,d0
	bge	.max
.c1:	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.f
.max:	move.w	d4,d0
	bsr	F_4596c
.f:	SORTIE
; d0.w = i, d1.w = j, d2.w = a : lacet -35 / +35 en alternance, cycle de 6 etapes (0x4754c).
F_4754c:
	MAN
	move.w	d2,d6			; a
	moveq	#1,d7			; di
	move.w	d4,d0
	bsr	F_4596c
	ETAPE	d0
	ext.l	d0
	divs.w	#6,d0
	swap	d0			; reste (signe du dividende)
	tst.w	d0
	bne	.r3
	OWS	O_VISE_L,d4,#-35,d1
	OWS	O_VISE_T,d4,d6,d1
	bra	.fin
.r3:	cmp.w	#3,d0
	bne	.r1
	OWS	O_VISE_L,d4,#35,d1
	neg.w	d6
	OWS	O_VISE_T,d4,d6,d1
	bra	.fin
.r1:	cmp.w	#1,d0
	beq	.r14
	cmp.w	#4,d0
	bne	.r2
.r14:	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	OWS	O_C34E,d4,#0,d1
	bra	.fin
.r2:	cmp.w	#2,d0
	beq	.r25
	cmp.w	#5,d0
	bne	.fin
.r25:	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	moveq	#0,d7
	cmp.w	#4,O_C34E(a5,d1.w)
	blt	.fin
	moveq	#1,d7
.fin:	ETAPE	d0
	cmp.w	#12,d0
	blt	.d
	move.w	d4,d0
	bsr	F_465fb
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	SORTIE
F_47602:				; manoeuvre 24
	moveq	#0,d2
	bra	F_4754c
F_47617:				; manoeuvre 34
	moveq	#35,d2
	bra	F_4754c
F_47304:				; manoeuvre 29 : poursuite
	MAN
	move.w	d4,d0
	bsr	F_4593e
	moveq	#0,d6			; di
	OW	O_VISE_T,d4,d0
	OW	O_VISE_L,d4,d1
	or.w	d1,d0
	bne	.t
	moveq	#1,d6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.t:	move.w	d4,d0
	bsr	F_45c3f
	SORTIE
F_46f4d:				; manoeuvre 39 : viser j a vitesse maximale
	MAN
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.b:	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#4,d0
	bge	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_43ed8
.f:	SORTIE
F_470dc:				; manoeuvre 26 : serrer j et tirer
	MAN
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	OW	O_RAYON,d4,d1
	mulu.w	#6,d1
	OW	O_RAYON,d5,d0
	add.w	d0,d1
	asr.w	#1,d1
	move.w	d4,d0
	bsr	F_44b9c
	move.w	d4,d0
	bsr	F_45c3f
	SORTIE
F_4712d:				; manoeuvre 40
	MAN
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	OW	O_RAYON,d5,d0
	add.w	#2000,d0
	bsr	F_45a3b
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_470dc
	bra	.f
.b:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	cmp.w	#80,G_COS_J(a5)
	ble	.c
	bsr	F_28268
	bra	.f
.c:	bsr	F_28205
.f:	SORTIE
F_46ca9:				; manoeuvre 12 : postcombustion puis demi-tour
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.suiv
.a:	cmp.w	#1,d0
	bne	.b
	OW	O_ETAT,d4,d0
	cmp.w	#-1,d0
	bne	.f
	OWS	O_VISE_L,d4,#180,d0
.suiv:	move.w	d4,d0
	bsr	F_46709
	bra	.f
.b:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
; d0.w = i, d1.w = angle : premiere etape, lacet = angle ; ensuite, virage fini -> fin.
p_quart:
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	OWS	O_VISE_L,d4,d5,d0
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_46fab:				; manoeuvre 17 : quart de tour
	moveq	#90,d1
	bra	p_quart
F_46fe6:				; manoeuvre 23 : quart de tour de l'autre cote
	moveq	#-90,d1
	bra	p_quart
F_46902:				; manoeuvre 8 : deux demi-tours en tangage
	MAN
	move.w	d4,d0
	bsr	F_4593e
	ETAPE	d0
	tst.w	d0
	beq	.n02
	cmp.w	#2,d0
	bne	.n1
.n02:	OWS	O_VISE_T,d4,#180,d0
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.n1:	cmp.w	#1,d0
	bne	.n3
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.n1b
	move.w	d4,d0
	bsr	F_46709
.n1b:	move.w	d4,d0
	bsr	F_4593e
	bra	.f
.n3:	cmp.w	#3,d0
	bne	.fin
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
.fin:	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_46d0a:				; manoeuvre 19 : postcombustion jusqu'a son terme
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	OW	O_ETAT,d4,d0
	cmp.w	#-1,d0
	bne	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_47372:				; manoeuvres 27, 30, 36, 45
	cmp.w	#80,G_COS_J(a5)
	blt	F_47304
	bra	F_4712d
F_47397:				; manoeuvre 18
	MAN
	OW	O_TYPE,d5,d0
	cmp.w	#13,d0
	bne	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_47372
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.b:	move.w	d4,d0
	cmp.w	#3000,G_DIST(a5)
	ble	.c
	bsr	F_4593e
	bra	.d
.c:	bsr	F_458e1
.d:	move.w	d4,d0
	bsr	F_45c3f
.f:	SORTIE
F_474d6:				; manoeuvre 37
	MAN
	cmp.w	#2000,G_DIST(a5)
	ble	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	cmp.w	#700,G_DIST(a5)
	bge	.max
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.b
.max:	move.w	d4,d0
	bsr	F_4596c
.b:	tst.w	G_COS_I(a5)
	ble	.f
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	moveq	#20,d2
	cmp.w	G_COS_I(a5),d2
	ble	.c
	move.w	G_COS_I(a5),d2
.c:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_43af5
.f:	SORTIE
; d0.w -> d0 = (hasard(2) x 2 - 1) x d0 (cote au hasard).
cote_hasard:
	move.l	d4,-(sp)
	move.w	d0,d4
	moveq	#2,d0
	bsr	m_hasard
	add.w	d0,d0
	subq.w	#1,d0
	muls.w	d4,d0
	ext.l	d0
	move.l	(sp)+,d4
	rts
F_46e03:				; manoeuvre 15 : demi-tour en lacet, d'un cote au hasard
	MAN
	move.w	d4,d0
	bsr	F_4596c
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	#180,d0
	bsr	cote_hasard
	OWS	O_VISE_L,d4,d0,d1
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_473f4:				; manoeuvre 31 : tonneau en attendant le tir
	OW	O_BB8E,d0,d2
	tst.w	d2
	ble	F_47304
	OWS	O_VISE_R,d0,#45,d2
	rts
F_47280:				; manoeuvre 41
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	cmp.w	#1,d0
	bne	.b
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a1
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a1:	move.w	d4,d0
	bsr	F_4596c
	bra	.f
.b:	OW	O_ETAT,d4,d0
	cmp.w	#-1,d0
	bne	.c
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.c:	cmp.w	#95,G_COS_I(a5)
	ble	.f
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_43ed8
.f:	SORTIE
; d0.w = i -> d0 = tir de la premiere arme de categorie 11 (leurre...), ou -1 (0x2f67e).
F_2f67e:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5			; k
.k:	move.w	d4,d0
	muls.w	#$33,d0
	lea	O_ARMES(a5,d0.l),a2
	move.b	(a2),d0
	ext.w	d0
	cmp.w	d0,d5
	bge	.non
	move.w	d5,d0
	mulu.w	#5,d0
	move.w	1(a2,d0.w),d0		; type de l'arme
	bsr	fiche_classe
	cmp.w	#11,2(a0)
	bne	.n
.tir:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2f228
	bra	.f
.n:	addq.w	#1,d5
	bra	.k
.non:	moveq	#-1,d0
.f:	SORTIE
F_4680a:				; manoeuvre 4 : vitesse maximale, C34E pas
	MAN
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d1
	add.w	d1,d1
	move.w	O_C34E(a5,d1.w),d0
	subq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#1,d0
	bge	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_468c3:				; manoeuvre 5 : vitesse de croisiere un pas
	MAN
	move.w	d4,d0
	bsr	F_4593e
	move.w	d4,d1
	add.w	d1,d1
	tst.w	O_C34E(a5,d1.w)
	bne	.a
	move.w	#2,O_C34E(a5,d1.w)
.a:	subq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#1,O_C34E(a5,d1.w)
	bgt	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_47238:				; manoeuvre 6 : viser, leurre si j est devant et proche
	MAN
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	cmp.w	#75,G_COS_I(a5)
	ble	.f
	cmp.w	#6000,G_DIST(a5)
	bge	.f
	move.w	d4,d0
	bsr	F_2f67e
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_46d45:				; manoeuvres 7, 20 : grand virage puis postcombustion
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#90,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	cmp.w	#1,d0
	bne	.b
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a1
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a1:	move.w	d4,d0
	bsr	F_4596c
	bra	.f
.b:	cmp.w	#2,d0
	bne	.f
	OW	O_ETAT,d4,d0
	cmp.w	#-1,d0
	bne	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_46988:				; manoeuvre 9 : etats 5 puis 3
	MAN
	moveq	#1,d7			; di
	ETAPE	d6
	tst.w	d6
	bne	.a
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	bra	.d
.a:	cmp.w	#1,d6
	beq	.a13
	cmp.w	#3,d6
	bne	.b
.a13:	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	moveq	#0,d7
	cmp.w	#3,O_C34E(a5,d1.w)
	ble	.d
	moveq	#1,d7
	cmp.w	#1,d6
	bne	.a3
	clr.w	O_C34E(a5,d1.w)
	bra	.d
.a3:	move.w	d4,d0
	bsr	F_465fb
	bra	.d
.b:	cmp.w	#2,d6
	bne	.d
	move.w	d4,d0
	bsr	F_2f87d
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	SORTIE
F_46a25:				; manoeuvre 10 (11 etapes)
	MAN
	moveq	#1,d7			; di
	ETAPE	d6
	move.w	d4,d3
	add.w	d3,d3			; (index mot de i)
	tst.w	d6
	bne	.n1
	addq.w	#1,O_C34E(a5,d3.w)
	cmp.w	#4,O_C34E(a5,d3.w)
	bge	.n0b
	OL	O_CONSIGNE,d5,d1
	move.w	d4,d0
	bsr	o_vers
	lea	-12(sp),sp		; point a 2 x distance sur l'axe de j
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copie
	move.w	G_DIST(a5),d0
	add.w	d0,d0
	ext.l	d0
	OV	O_AVANT,d5,a1,d1
	move.l	sp,a0
	bsr	v_ajout_fois
	move.w	d4,d0
	move.l	sp,a0
	bsr	p_viser_point
	lea	12(sp),sp
	moveq	#0,d7
	bra	.d
.n0b:	clr.w	O_C34E(a5,d3.w)
	bra	.d
.n1:	cmp.w	#1,d6
	bne	.n3
	move.w	d4,d0
	bsr	F_2d1c9
	move.w	#1000,d0
	bsr	F_45a3b
	tst.w	d0
	bne	.d
	move.w	d4,d0
	moveq	#$2b,d1
	bsr	F_45841
	move.b	#10,O_ETAPE(a5,d4.w)
	moveq	#0,d7
	bra	.d
.n3:	cmp.w	#3,d6
	bne	.n4
	OL	O_CONSIGNE,d4,d0
	OL	O_CONSIGNE,d5,d1
	sub.l	d1,d0
	abs_l	d0
	cmp.l	#$200,d0		; (signe : s32(|d|))
	bge	.d
	OL	O_CONSIGNE,d5,d1
	move.w	d4,d0
	bsr	o_vers
	moveq	#0,d7
	bra	.d
.n4:	cmp.w	#4,d6
	bne	.n5
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	bra	.d
.n5:	cmp.w	#5,d6
	bne	.n69
	move.w	d4,d0
	bsr	F_2d1c9
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.d
.n69:	cmp.w	#6,d6
	beq	.n6
	cmp.w	#9,d6
	bne	.n7
.n6:	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	bra	.d
.n7:	cmp.w	#7,d6
	bne	.n8
	cmp.w	#85,G_COS_I(a5)
	ble	.n7b
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_2ea1d
.n7b:	move.w	d4,d3
	add.w	d3,d3
	addq.w	#1,O_C34E(a5,d3.w)
	cmp.w	#5,O_C34E(a5,d3.w)
	bgt	.d
	moveq	#0,d7
	bra	.d
.n8:	cmp.w	#8,d6
	bne	.n10
	move.w	d4,d0
	moveq	#35,d1
	bsr	F_43ed8
	bra	.d
.n10:	cmp.w	#10,d6
	bne	.d
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_4588f
	move.w	d4,d0
	moveq	#$e,d1
	bsr	F_45841
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	SORTIE
F_46bfe:				; manoeuvre 11
	MAN
	moveq	#1,d7
	ETAPE	d6
	tst.w	d6
	bne	.a
	move.w	d4,d0
	moveq	#90,d1
	bsr	F_43ed8
	bra	.d
.a:	cmp.w	#1,d6
	bne	.b
	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	moveq	#0,d7
	cmp.w	#2,O_C34E(a5,d1.w)
	ble	.d
	moveq	#1,d7
	bra	.d
.b:	cmp.w	#2,d6
	bne	.c
	moveq	#0,d7
	cmp.w	#80,G_COS_J(a5)
	bgt	.b1
	moveq	#1,d7
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.d
.b1:	move.w	d4,d0
	bsr	F_465fb
	bra	.d
.c:	cmp.w	#3,d6
	bne	.d
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.d
	move.w	d4,d0
	bsr	F_465fb
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	SORTIE
F_4666f:				; manoeuvre 13 : 20 pas d'ecarts au hasard
	MAN
	move.w	d4,d6
	add.w	d6,d6
	addq.w	#1,O_C34E(a5,d6.w)
	cmp.w	#20,O_C34E(a5,d6.w)
	ble	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	moveq	#2,d0
	bsr	m_hasard
	move.w	d0,d7
	moveq	#6,d0
	cmp.w	#2,d7
	bne	.b
	moveq	#10,d0
.b:	bsr	F_44de3
	mulu.w	#5,d0
	tst.w	d7
	bne	.c
	move.w	d0,O_VISE_L(a5,d6.w)
	bra	.f
.c:	cmp.w	#1,d7
	bne	.e
	move.w	d0,O_VISE_T(a5,d6.w)
	bra	.f
.e:	move.w	d0,O_VISE_R(a5,d6.w)
.f:	SORTIE
F_46db4:				; manoeuvre 14 : demi-tonneau
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	bsr	F_46709
	move.w	#180,d0
	bsr	cote_hasard
	OWS	O_VISE_R,d4,d0,d1
	bra	.f
.a:	OW	O_VISE_R,d4,d0
	tst.w	d0
	bne	.b
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.b:	move.w	d4,d0
	bsr	F_4596c
.f:	SORTIE
F_46e55:				; manoeuvre 16 : virages et postcombustions (6 etapes)
	MAN
	moveq	#1,d7
	ETAPE	d6
	tst.w	d6
	bne	.n1
	moveq	#120,d0
	bsr	cote_hasard
	OWS	O_VISE_L,d4,d0,d1
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_2f80d
	bra	.d
.n1:	cmp.w	#1,d6
	bne	.n2
	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	move.w	d4,d0
	bsr	F_4596c
	bra	.d
.n2:	cmp.w	#2,d6
	bne	.n3
	move.w	d4,d0
	bsr	F_2f87d
	moveq	#45,d0
	bsr	cote_hasard
	OWS	O_VISE_L,d4,d0,d1
	bra	.d
.n3:	cmp.w	#3,d6
	bne	.n4
	move.w	d4,d0
	bsr	F_2d1ed
	move.w	d0,d2
	move.w	d4,d0
	bsr	fiche
	moveq	#0,d7
	cmp.w	$16(a0),d2
	bgt	.d
	moveq	#1,d7
	bra	.d
.n4:	cmp.w	#4,d6
	bne	.n5
	move.w	d4,d0
	bsr	F_45440
	move.w	d0,d7
	bra	.d
.n5:	cmp.w	#5,d6
	bne	.n6
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.d
.n6:	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.d
	move.w	d4,d0
	bsr	F_465fb
.d:	tst.w	d7
	beq	.f
	move.w	d4,d0
	bsr	F_46709
.f:	SORTIE
F_477c6:				; manoeuvre 21 : fuite
	bsr	F_453a9
	rts
F_46884:				; manoeuvre 22 : missile au-dela de 1 500
	MAN
	moveq	#-1,d0
	cmp.w	#1500,G_DIST(a5)
	ble	.a
	move.w	d4,d0
	bsr	F_46513
.a:	cmp.w	#-1,d0
	beq	.b
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_2f228
.b:	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_465fb
	SORTIE
F_47021:				; manoeuvre 25 : etat 5, tangage 15 puis -30
	MAN
	ETAPE	d0
	tst.w	d0
	bne	.a
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4588f
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.a:	cmp.w	#1,d0
	bne	.b
	OWS	O_VISE_T,d4,#15,d0
	bsr	pourcent
	cmp.w	#50,d0
	bge	.f
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.b:	OWS	O_VISE_T,d4,#-30,d0
	bsr	pourcent
	cmp.w	#50,d0
	bge	.f
	move.w	d4,d1
	add.w	d1,d1
	addq.w	#1,O_C34E(a5,d1.w)
	cmp.w	#10,O_C34E(a5,d1.w)
	bge	.c
	move.b	#1,O_ETAPE(a5,d4.w)
	bra	.f
.c:	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_471a4:				; manoeuvre 28 : poursuite, leurre au hasard
	MAN
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.a
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.a:	move.w	d4,d0
	bsr	F_4593e
	moveq	#0,d6
.s:	OB	O_TIREUR,d6,d0
	cmp.w	d4,d0
	bne	.n
	OW	O_TYPE,d6,d0
	cmp.w	#11,d0
	bne	.n
	move.w	d4,d0
	moveq	#$1d,d1
	bsr	F_45841
	bra	.f
.n:	addq.w	#1,d6
	cmp.w	#10,d6
	blt	.s
	cmp.w	#85,G_COS_I(a5)
	ble	.f
	cmp.w	#6000,G_DIST(a5)
	bge	.f
	move.w	G_COS_J(a5),d0
	cmp.w	#80,d0
	bgt	.b
	cmp.w	#-80,d0
	bge	.f
.b:	moveq	#5,d0
	bsr	m_hasard
	tst.w	d0
	bne	.f
	move.w	d4,d0
	bsr	F_2f67e
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_47420:				; manoeuvre 32 : riposte a un type 11 qui me vise
	MAN
	move.w	d4,d0
	bsr	F_45589
	tst.w	d0
	bne	.a
	move.w	d4,d0
	bsr	F_465fb
	bra	.f
.a:	move.w	G_CA4A(a5),d6		; c
	move.w	d4,d0
	move.w	d6,d1
	bsr	F_27ead
	tst.w	G_COS_I(a5)
	bge	.b
	move.w	d4,d0
	moveq	#16,d1
	bsr	F_45841
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_46e55
	bra	.f
.b:	cmp.w	#80,G_COS_I(a5)
	bge	.c
	move.w	d4,d0
	moveq	#12,d1
	bsr	F_45841
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_46ca9
	bra	.f
.c:	move.w	d4,d0
	move.w	d6,d1
	bsr	F_281ac
	cmp.w	#8000,G_DIST(a5)
	bge	.f
	OB	O_CIBLE,d4,d1
	move.w	d4,d0
	bsr	F_2ea1d
.f:	SORTIE
F_474ac:				; manoeuvre 33 : viser j a vitesse maximale
	MAN
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
.f:	SORTIE
F_46722:				; manoeuvre 35 (4 etapes)
	MAN
	move.w	d4,d6
	add.w	d6,d6
	ETAPE	d0
	tst.w	d0
	bne	.n1
	cmp.w	#750,G_DIST(a5)
	blt	.n0b
	addq.w	#1,O_C34E(a5,d6.w)
	cmp.w	#10,O_C34E(a5,d6.w)
	ble	.f
.n0b:	move.w	d4,d0
	bsr	F_46709
	clr.w	O_C34E(a5,d6.w)
	bra	.f
.n1:	cmp.w	#1,d0
	bne	.n2
	move.w	d4,d0
	moveq	#45,d1
	bsr	F_43ed8
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.n2:	cmp.w	#2,d0
	bne	.n3
	addq.w	#1,O_C34E(a5,d6.w)
	cmp.w	#5,O_C34E(a5,d6.w)
	ble	.n2b
	clr.b	O_ETAPE(a5,d4.w)
	clr.w	O_C34E(a5,d6.w)
.n2b:	cmp.w	#75,G_COS_J(a5)
	bge	.f
	move.w	d4,d0
	bsr	F_46709
	bra	.f
.n3:	cmp.w	#3,d0
	bne	.f
	lea	-12(sp),sp
	lea	G_VEC(a5),a0
	move.l	sp,a1
	bsr	v_copie
	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_viser_vec
	lea	12(sp),sp
	move.w	d4,d0
	move.l	#$500,d1
	bsr	o_vers
	cmp.w	#10,G_COS_I(a5)
	ble	.n3b
	move.w	d4,d0
	moveq	#$1a,d1
	bsr	F_45841
.n3b:	cmp.w	#1500,G_DIST(a5)
	bgt	.n3c
	cmp.w	#80,G_COS_J(a5)
	ble	.f
.n3c:	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_4762d:				; manoeuvre 38 : zigzags de 20 degres, 8 etapes
	MAN
	move.w	d4,d6
	add.w	d6,d6
	move.w	d4,d0
	bsr	F_4596c
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.b
	subq.w	#1,O_C34E(a5,d6.w)
	tst.w	O_C34E(a5,d6.w)
	bgt	.b
	ETAPE	d0
	ext.l	d0
	divs.w	#4,d0
	swap	d0
	tst.w	d0
	bne	.r2
	move.w	#-20,O_VISE_L(a5,d6.w)
	bra	.r
.r2:	cmp.w	#2,d0
	bne	.r13
	move.w	#20,O_VISE_L(a5,d6.w)
	bra	.r
.r13:	cmp.w	#1,d0
	beq	.r1
	cmp.w	#3,d0
	bne	.r
.r1:	move.w	#20,O_VISE_R(a5,d6.w)
.r:	move.w	#4,O_C34E(a5,d6.w)
	move.w	d4,d0
	bsr	F_46709
.b:	ETAPE	d0
	cmp.w	#8,d0
	ble	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE
F_4661e:				; manoeuvre 42 : viser j et tonneau complet
	MAN
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	OWS	O_VISE_R,d4,#360,d0
.f:	SORTIE
F_46834:				; manoeuvre 43 : en formation a 900 devant j
	MAN
	lea	-12(sp),sp
	OV	O_POS,d5,a0,d0
	move.l	sp,a1
	bsr	v_copie
	OV	O_AVANT,d5,a1,d0
	move.l	sp,a0
	move.l	#900<<8,d0
	bsr	v_ajout_fois
	move.w	d4,d0
	move.w	d5,d1
	move.l	sp,a0
	bsr	p_formation
	lea	12(sp),sp
	move.w	#1000,d0
	bsr	F_45a3b
	tst.w	d0
	beq	.f
	ETAPE	d1			; (sic : le numero de l'etape)
	move.w	d4,d0
	bsr	F_45841
.f:	SORTIE
p_rien:	rts				; manoeuvres 0, 1
p_finir	equ	F_465fb			; manoeuvres 3, 46
F_4779e:				; manoeuvre 44
	clr.b	O_AGR(a5,d0.w)
	bra	F_465fb

; manoeuvre -> fonction (table de pointeurs DGROUP:38BB, 47 entrees)
MANOEUVRES:
	dc.l	p_rien,p_rien,F_476b7,p_finir,F_4680a,F_468c3,F_47238,F_46d45
	dc.l	F_46902,F_46988,F_46a25,F_46bfe,F_46ca9,F_4666f,F_46db4,F_46e03
	dc.l	F_46e55,F_46fab,F_47397,F_46d0a,F_46d45,F_477c6,F_46884,F_46fe6
	dc.l	F_47602,F_47021,F_470dc,F_47372,F_471a4,F_47304,F_47372,F_473f4
	dc.l	F_47420,F_474ac,F_47617,F_46722,F_47372,F_474d6,F_4762d,F_46f4d
	dc.l	F_4712d,F_47280,F_4661e,F_46834,F_4779e,F_47372,p_finir

; d0.w = i : execution de la manoeuvre en cours vis-a-vis de la cible (0x477e8).
F_477e8:
	ENTREE
	move.w	d0,d4
	OB	O_CIBLE,d4,d5		; c
	OW	O_MANOEUVRE,d4,d6	; old
	move.b	$388c(a5,d6.w),G_FIN_MAN(a5)
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27ead
	move.w	G_DIST(a5),d7		; d
	OW	O_RAYON,d4,d0
	tst.w	G_COS_J(a5)
	bge	.r6
	asl.w	#2,d0
	bra	.r
.r6:	mulu.w	#6,d0
.r:	OW	O_RAYON,d5,d1
	add.w	d1,d0
	asr.w	#1,d0
	move.w	d0,G_SECURITE(a5)
	OW	O_MANOEUVRE,d4,d2	; man
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.cible
	cmp.w	#2,d2
	beq	.go
	cmp.w	#$19,d2
	beq	.go
	cmp.w	#$2a,d2
	beq	.go
	bra	.fin
.cible:	cmp.w	#$2f,d2
	bcc	.fin			; (hors de 0..0x2e)
.go:	add.w	d2,d2
	add.w	d2,d2
	lea	MANOEUVRES(pc),a0
	move.l	(a0,d2.w),a0
	move.w	d4,d0
	move.w	d5,d1
	jsr	(a0)
	bra	.ap
.fin:	move.w	d4,d0
	bsr	F_465fb
.ap:	cmp.w	G_SECURITE(a5),d7
	bge	.h
	move.w	d4,d0
	moveq	#2,d1
	bsr	F_45865
	bra	.f
.h:	OW	O_MANOEUVRE,d4,d0
	cmp.w	d6,d0
	bne	.f
	moveq	#100,d0
	bsr	m_hasard
	moveq	#0,d1
	move.b	G_FIN_MAN(a5),d1
	cmp.w	d1,d0
	bcc	.f
	move.w	d4,d0
	bsr	F_465fb
.f:	SORTIE

; --- racines (11CA) ------------------------------------------------------------------------------
F_421ac:				; d0.w = i, d1.w = c : nouvelle cible, situation, manoeuvre
	move.l	d4,-(sp)
	move.w	d0,d4
	move.b	d1,O_CIBLE(a5,d4.w)
	bsr	F_449d4
	move.w	d4,d0
	bsr	F_477e8
	move.l	(sp)+,d4
	rts
F_42c7c:				; d0.w = i : chef perdu, ordre 5 ou 0
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_GROUPE,d4,d0
	bsr	F_45f97
	moveq	#0,d1
	tst.w	d0
	beq	.a
	moveq	#5,d1
.a:	move.w	d4,d0
	bsr	F_4573c
	move.l	(sp)+,d4
	rts
; d0.w = i : ordre 5, fuite (0x41f68).
F_41f68:
	ENTREE
	move.w	d0,d4
	OW	O_CHEF,d4,d5
	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	bne	.a
	OW	O_ORDRE,d5,d0
	cmp.w	#5,d0
	bne	.a
	NONMOD	4
.a:	OW	O_EQUIPE,d4,d0
	tst.w	d0
	bne	.b
	NONMOD	5
.b:	lea	-12(sp),sp
	move.l	sp,a0
	bsr	v_zero
	move.l	#256,4(sp)
	btst	#0,d4
	beq	.c
	neg.l	4(sp)
.c:	move.w	d4,d0
	moveq	#0,d1
	move.l	sp,a0
	bsr	p_viser_vec
	lea	12(sp),sp
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	bsr	pourcent
	cmp.w	#50,d0
	blt	.pc
	move.w	d4,d0
	move.w	#16000,d1
	bsr	F_45afa
	tst.w	d0
	beq	.max
.pc:	move.w	d4,d0
	moveq	#40,d1
	bsr	F_2f80d
	bra	.d
.max:	move.w	d4,d0
	bsr	F_4596c
.d:	move.w	d4,d0
	moveq	#0,d1
	bsr	F_27e1d
	cmp.w	#16000,d0
	ble	.f
	move.w	d4,d0
	bsr	F_286e6
.f:	SORTIE
; d0.w = i : ordre 2 (combat).
F_42df7:
	ENTREE
	move.w	d0,d4
	OW	O_GROUPE,d4,d0
	bsr	F_45353
	move.w	d0,d5			; di
	cmp.w	#-1,d5
	bne	.a
	cmp.w	#1,O_TYPE-2(a5)
	beq	.a
	move.w	d4,d0
	bsr	F_42c7c
.a:	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne	.b
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_457a6
	bra	.f
.b:	cmp.w	#4,d0
	beq	.c
	cmp.w	#6,d0
	bne	.d
.c:	move.w	d4,d0
	bsr	F_420b3
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.d:	cmp.w	#1,d0
	beq	.e
	cmp.w	#8,d0
	bne	.nm
.e:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_42d29
.f:	SORTIE
.nm:	NONMOD	6
; d0.w = i : decision d'un vaisseau a chaque pas (sequenceur, puis l'ordre).
F_4310f:
	ENTREE
	move.w	d0,d4
	bsr	F_43e01
	tst.w	d0
	bne	.f
	OW	O_ORDRE,d4,d0
	tst.w	d0
	bne	.o2
	move.w	d4,d0
	bsr	F_427bb
	bra	.c
.o2:	cmp.w	#2,d0
	bne	.o3
	move.w	d4,d0
	bsr	F_42df7
	bra	.c
.o3:	cmp.w	#3,d0
	bne	.o4
	move.w	d4,d0
	bsr	F_42ee7
	bra	.c
.o4:	cmp.w	#4,d0
	bne	.o5
	move.w	d4,d0
	bsr	F_425d0
	bra	.c
.o5:	cmp.w	#5,d0
	bne	.nm
	move.w	d4,d0
	bsr	F_41f68
.c:	tst.b	O_C942(a5,d4.w)
	ble	.f
	subq.b	#1,O_C942(a5,d4.w)
.f:	SORTIE
.nm:	NONMOD	7

; --- ordres (11E9, 11CA) -------------------------------------------------------------------------
; d0.w = cas -> 1 si un ami (equipe 1) en vol : 0 tout ami ; 1 pas en ordre 5 a moins de 16 000
; du joueur (sinon vague suivante) ; 2 en mode 4 ou 6.
F_45299:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5
.s:	move.w	d5,d6
	add.w	d6,d6
	cmp.w	#12,O_TYPE(a5,d6.w)
	blt	.n
	cmp.w	#9,O_ETAT(a5,d6.w)
	beq	.n
	cmp.w	#1,O_EQUIPE(a5,d6.w)
	bne	.n
	tst.w	d4
	beq	.oui
	cmp.w	#1,d4
	bne	.c2
	cmp.w	#5,O_ORDRE(a5,d6.w)
	beq	.n
	moveq	#0,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#16000,d0
	blt	.oui
	bra	.n
.c2:	cmp.w	#2,d4
	bne	.n
	move.w	O_MODE(a5,d6.w),d0
	cmp.w	#4,d0
	beq	.oui
	cmp.w	#6,d0
	beq	.oui
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	cmp.w	#1,d4
	bne	.non
	bsr	F_2e008
.non:	moveq	#0,d0
	bra	.f
.oui:	moveq	#1,d0
.f:	SORTIE
F_4573c:				; d0.w = i, d1.w = o : nouvel ordre
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	cmp.w	#5,d5
	bne	.a
	OW	O_EQUIPE,d4,d0
	cmp.w	#1,d0
	bne	.a
	moveq	#1,d0
	bsr	F_45299
.a:	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
	OWS	O_ORDRE,d4,d5,d0
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i -> d0 = 1 si la fuite (ordre 5) est ordonnee (0x453a9).
F_453a9:
	ENTREE
	move.w	d0,d4
	tst.w	G_TRAINSIM(a5)
	bne	.reste
	OW	O_EQUIPE,d4,d6
	moveq	#0,d5
.s:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#13,O_TYPE(a5,d0.w)
	bne	.n
	cmp.w	#9,O_ETAT(a5,d0.w)
	beq	.n
	cmp.w	O_EQUIPE(a5,d0.w),d6
	beq	.reste
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_4573c
	cmp.w	G_AILIER(a5),d4
	bne	.o
	move.w	d4,d0
	moveq	#9,d1
	bsr	F_24410
.o:	moveq	#1,d0
	bra	.f
.reste:	clr.b	O_AGR(a5,d4.w)
	move.w	d4,d0
	bsr	F_465fb
	moveq	#0,d0
.f:	SORTIE
F_45779:				; d0.w = i, d1.w = o
	move.w	d0,d2
	add.w	d2,d2
	cmp.w	#6,O_MODE(a5,d2.w)
	bne	F_4573c
	move.w	d1,O_ORDRE(a5,d2.w)
	rts
F_45eaa:				; d0.w = i : prend l'ordre, le groupe et le point du chef
	OW	O_CHEF,d0,d1
	cmp.w	#-1,d1
	beq	.f
	move.w	d0,d2
	add.w	d2,d2
	cmp.w	#12,O_TYPE(a5,d2.w)
	blt	.f
	move.w	d1,d3
	add.w	d3,d3
	move.w	O_ORDRE(a5,d3.w),O_ORDRE(a5,d2.w)
	move.w	O_GROUPE(a5,d3.w),O_GROUPE(a5,d2.w)
	move.w	#-1,O_CHEF(a5,d2.w)
	move.l	d0,-(sp)
	OV	O_ADC4,d1,a0,d1
	move.l	(sp)+,d0
	OV	O_ADC4,d0,a1,d0
	bsr	v_copie
.f:	rts
F_45f18:				; d0.w = i : le chef est perdu, i le remplace
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_CHEF,d4,d5		; c
	cmp.w	#-1,d5
	beq	.f
	OW	O_TYPE,d4,d0
	cmp.w	#12,d0
	blt	.f
	move.w	d4,d0
	bsr	F_45eaa
	OW	O_CHEF,d5,d0
	OWS	O_CHEF,d4,d0,d1
	moveq	#0,d0
.s:	move.w	d0,d1
	add.w	d1,d1
	cmp.w	O_CHEF(a5,d1.w),d5
	bne	.n
	move.w	d4,O_CHEF(a5,d1.w)
.n:	addq.w	#1,d0
	cmp.w	#10,d0
	blt	.s
.f:	movem.l	(sp)+,d4-d5
	rts
F_44d82:				; d0.w = i : message du pilote nomme
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	OW	O_PILOTE,d4,d5
	sub.w	#14,d5			; x
	move.w	d5,d0
	moveq	#4,d1
	bsr	F_44d10
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_24410
	move.w	d5,d0
	moveq	#8,d1
	bsr	F_44d44
	movem.l	(sp)+,d4-d5
	rts
F_46337:				; d0.w = i, d1.w = c, d2.w = mode
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	OW	O_MODE,d4,d0
	cmp.w	d2,d0
	beq	.c
	move.w	d4,d0
	move.w	d2,d1
	bsr	F_457a6
	cmp.b	#8,O_D1A2(a5,d4.w)
	ble	.c
	OW	O_PILOTE,d4,d0
	sub.w	#14,d0
	moveq	#8,d1
	bsr	F_44d10
	tst.w	d0
	bne	.c
	move.w	d4,d0
	bsr	F_44d82
.c:	move.b	d5,O_CIBLE(a5,d4.w)
	movem.l	(sp)+,d4-d5
	rts

; --- formations (11DF) ---------------------------------------------------------------------------
; d0.w = c, a0 = decalage (3 mots), a1 = sortie : place du chef + decalage (avant, haut, droite)
; + 3 x sa vitesse (0x43fbe).
p_place_formation:
	movem.l	d4/a2-a3,-(sp)
	move.w	d0,d4
	move.l	a0,a2
	move.l	a1,a3
	OV	O_POS,d4,a0,d0
	bsr	v_copie
	OV	O_AVANT,d4,a1,d0
	move.w	4(a2),d0
	move.l	a3,a0
	bsr	v_decaler
	OV	O_HAUT,d4,a1,d0
	move.w	2(a2),d0
	move.l	a3,a0
	bsr	v_decaler
	OV	O_DROITE,d4,a1,d0
	move.w	(a2),d0
	move.l	a3,a0
	bsr	v_decaler
	OV	O_VIT,d4,a0,d0
	moveq	#3-1,d1
.c:	move.l	(a0)+,d0
	move.l	d0,d2
	add.l	d0,d0
	add.l	d2,d0
	add.l	d0,(a3)+
	dbra	d1,.c
	movem.l	(sp)+,d4/a2-a3
	rts
; d0.w = i, a0 = place, d1.w = c (chef) : rejoindre sa place dans la formation (0x4432e).
p_rejoindre:
	ENTREE_L 24
	move.w	d0,d4
	move.w	d1,d5
	lea	-12(a6),a1		; p
	bsr	v_copie
	OV	O_POS,d4,a0,d0		; pos(i) + avant du chef
	lea	-24(a6),a1
	bsr	v_copie
	OV	O_AVANT,d5,a0,d0
	lea	-24(a6),a1
	bsr	v_plus
	move.w	d4,d0
	lea	-24(a6),a0
	bsr	F_27e41
	move.w	G_COS_I(a5),d6		; cos1
	move.w	d4,d0
	lea	-12(a6),a0
	bsr	F_27e41
	cmp.w	#40,G_COS_I(a5)
	bge	.a
	move.w	d4,d0
	move.l	#$500,d1
	bsr	o_vers
	bra	.b
.a:	cmp.w	#2000,G_DIST(a5)
	ble	.a2
	move.w	d4,d0
	bsr	F_4596c
	cmp.w	#3000,G_DIST(a5)
	ble	.b
	cmp.w	#70,G_COS_I(a5)
	ble	.b
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.b
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_2f80d
	bra	.b
.a2:	OL	O_CONSIGNE,d5,d2
	cmp.w	#200,G_DIST(a5)
	ble	.a3
	move.w	d4,d0
	move.w	G_DIST(a5),d1
	bsr	F_44018
	bra	.b
.a3:	move.l	d2,d1
	move.w	d4,d0
	bsr	o_vers
.b:	cmp.w	#200,G_DIST(a5)
	bge	.c
	move.w	d4,d0
	bsr	F_2d1c9
	cmp.w	#90,d6
	ble	.b1
	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27bc4
	bra	.f
.b1:	cmp.w	#-1,d5
	beq	.d
	OV	O_AVANT,d5,a0,d0
	lea	-24(a6),a1
	bsr	v_copie
	bra	.vis
.c:	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.d
	lea	G_VEC(a5),a0
	lea	-24(a6),a1
	bsr	v_copie
.vis:	move.w	d4,d0
	moveq	#0,d1
	lea	-24(a6),a0
	bsr	p_viser_vec
.d:	cmp.w	#700,G_DIST(a5)
	bge	.f
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_4522e
	cmp.w	#90,d6
	ble	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27f90
	OWS	O_VISE_R,d4,d0,d1
.f:	SORTIE_L
F_44473:				; d0.w = i : mode 8, tenir sa place dans la formation
	movem.l	d4-d5,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	OW	O_CHEF,d4,d5
	move.w	d4,d0
	mulu.w	#6,d0
	lea	O_C1FA(a5,d0.l),a0
	move.l	sp,a1
	move.w	d5,d0
	bsr	p_place_formation
	OV	O_CA6A,d4,a1,d0
	move.l	sp,a0
	bsr	v_copie
	move.w	d4,d0
	move.w	d5,d1
	move.l	sp,a0
	bsr	p_rejoindre
	lea	12(sp),sp
	movem.l	(sp)+,d4-d5
	rts
; d0.w = i : ordre 4, escorte du chef (C960).
F_424f2:
	ENTREE
	move.w	d0,d4
	OW	O_CHEF,d4,d5		; c
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_45779
	bra	.f
.a:	move.w	d5,d0
	bsr	F_451dd
	tst.w	d0
	beq	.b
	move.w	d4,d0
	bsr	F_45f18
	bra	.f
.b:	OW	O_MODE,d5,d2
	cmp.w	#6,d2
	beq	.b1
	cmp.w	#4,d2
	bne	.c
.b1:	OW	O_MODE,d4,d0
	cmp.w	d2,d0
	beq	.c
	OB	O_CIBLE,d4,d1
	move.w	d4,d0
	bsr	F_46337
.c:	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne	.d
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_457a6
	bra	.f
.d:	cmp.w	#4,d0
	beq	.e
	cmp.w	#6,d0
	bne	.g
.e:	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.g:	cmp.w	#8,d0
	bne	.g9
	move.w	d4,d0
	bsr	F_44473
	bra	.f
.g9:	cmp.w	#9,d0
	bne	.ga
	move.w	d4,d0
	bsr	F_421cd
	bra	.f
.ga:	move.w	d4,d0			; (0x41e94)
	moveq	#-1,d1
	bsr	F_457a6
.f:	SORTIE
F_425d0:
	OW	O_EQUIPE,d0,d1
	tst.w	d1
	bne	F_424f2
	; (equipe 0 : l'ailier du joueur, 0x42466)
; d0.w = i : ordre 4 d'un vaisseau de l'equipe 0, selon son mode tactique : -1 -> 8, 4 / 6 combat,
; 8 formation (0x422ac), 9 virage (0x423f4), les autres -> -1 (0x42466).
F_42466:
	move.l	d4,-(sp)
	move.w	d0,d4
	OW	O_MODE,d4,d1
	cmp.w	#-1,d1
	bne	.a
	moveq	#8,d1
	bra	.mode
.a:	cmp.w	#4,d1
	bne	.b
	bsr	F_420b3
	bra	.c
.b:	cmp.w	#6,d1
	bne	.d
	bsr	F_42069
.c:	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.d:	cmp.w	#8,d1
	bne	.e
	bsr	F_422ac
	bra	.f
.e:	cmp.w	#9,d1
	bne	.g
	bsr	F_423f4
	bra	.f
.g:	moveq	#-1,d1
.mode:	move.w	d4,d0
	bsr	F_457a6
.f:	move.l	(sp)+,d4
	rts
F_42250:				; l'ailier rompt la formation (6645) : plus de compte
	move.w	#1,$6645(a5)
	move.w	#-1,$6647(a5)
	rts
; d0.w = k : fin du compte de l'ailier selon son pilote : il rompt, ou attend encore (-40) ;
; pilote 5 : une chance sur deux (0x42261).
F_42261:
	cmp.w	#4,d0
	ble	F_42250
	cmp.w	#8,d0
	beq	F_42250
	cmp.w	#$b,d0
	beq	F_42250
	cmp.w	#6,d0
	beq	F_42250
	cmp.w	#5,d0
	bne	.a
	moveq	#100,d0
	bsr	m_hasard
	cmp.w	#50,d0
	blt	F_42250
.a:	move.w	#-40,$6647(a5)
	rts
; d0.w = i, a0 = point -> d0 : cosinus (x 100) entre l'avant de i et la direction de i vers le
; point (B854) (0x27f36).
F_27f36:
	movem.l	d4/a2,-(sp)
	lea	-12(sp),sp
	move.w	d0,d4
	OV	O_POS,d4,a1,d1
	move.l	sp,a2
	moveq	#3-1,d1
.d:	move.l	(a0)+,d0
	sub.l	(a1)+,d0
	move.l	d0,(a2)+
	dbra	d1,.d
	move.l	sp,a0
	bsr	m_norm
	move.l	sp,a0
	OV	O_AVANT,d4,a1,d0
	bsr	m_scal
	muls.w	#100,d0			; (produit 16 bits, puis >> 8 sur le mot)
	asr.w	#8,d0
	ext.l	d0
	move.w	d0,G_COS_I(a5)
	lea	12(sp),sp
	movem.l	(sp)+,d4/a2
	rts
F_4598f:				; d0.w = i, d1.w = j : vitesse de j (0x4598f)
	OL	O_CONSIGNE,d1,d1
	bra	F_2d124
; d0.w = i : ailier, mode 8 (0x422ac) : sa place dans la formation ; un ennemi qui vise le chef a
; moins de 12 000 : compte (6647), puis il rompt, ou message 3 ; sinon un ennemi a moins de 16 000 :
; message 2 ; loin du chef : le rejoindre (postcombustion s'il lui tourne le dos et va lentement).
F_422ac:
	ENTREE
	move.w	d0,d4
	OW	O_CHEF,d4,d5
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d5
.a:	move.w	d4,d0
	bsr	F_44473
	move.w	d5,d0
	move.w	#$2ee0,d1
	bsr	F_45cb9
	tst.w	d0
	beq	.sans
	move.w	G_AILIER(a5),d0
	cmp.w	d4,d0
	beq	.c
	cmp.w	#-1,d0
	bne	.r
.c:	move.w	$6647(a5),d0
	cmp.w	#-1,d0
	bge	.c1
	addq.w	#1,$6647(a5)
	bra	.r
.c1:	beq	.r
	subq.w	#1,$6647(a5)
	bne	.r
	OW	O_PILOTE,d4,d0
	bsr	F_42261
.r:	tst.w	$6645(a5)
	beq	.r1
	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	moveq	#6,d2
	bsr	F_46337
	bra	.loin
.r1:	cmp.w	G_AILIER(a5),d4
	bne	.loin
	cmp.w	#-1,$6647(a5)
	bne	.loin
	move.w	d4,d0
	moveq	#3,d1
	bsr	F_24410
	move.w	#$28,$6647(a5)
	bra	.loin
.sans:	cmp.w	G_AILIER(a5),d4
	bne	.loin
	move.w	$31c2(a5),d0
	cmp.w	$660b(a5),d0
	beq	.loin
	move.w	d4,d0
	move.w	#$3e80,d1
	bsr	F_45afa
	tst.w	d0
	beq	.loin
	tst.w	$8d96(a5)		; (message de la radio en cours : 0x221c4)
	bgt	.loin
	tst.w	$6624(a5)
	bne	.loin
	move.w	d4,d0
	moveq	#2,d1
	bsr	F_24410
	move.w	$660b(a5),$31c2(a5)
.loin:	OW	O_ETAT,d4,d0
	cmp.w	#-1,d0
	bne	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$2328,d0
	ble	.f
	OV	O_POS,d5,a0,d0
	move.w	d4,d0
	bsr	F_27f36
	cmp.w	#$55,d0
	ble	.vis
	move.w	d4,d0
	bsr	F_2d1ed
	cmp.w	#$6e,d0
	bge	.vis
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.f
.vis:	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_4598f
.f:	SORTIE
; d0.w = i : ailier, mode 9 (etape BEA8) : 0 -> virage impose (angles vises), 1 -> fini, combat de
; sa cible ; ensuite remis a 0 (0x423f4).
F_423f4:
	move.l	d4,-(sp)
	move.w	d0,d4
	move.b	O_ETAPE(a5,d4.w),d1
	bne	.a
	bsr	F_2d1c9
	OWS	O_VISE_L,d4,#-30,d0
	OWS	O_VISE_R,d4,#-45,d0
	OWS	O_VISE_T,d4,#-20,d0
	addq.b	#1,O_ETAPE(a5,d4.w)
	bra	.f
.a:	cmp.b	#1,d1
	bne	.b
	bsr	F_45440
	tst.w	d0
	beq	.f
	OB	O_CIBLE,d4,d1
	move.w	d4,d0
	moveq	#6,d2
	bsr	F_46337
	bra	.f
.b:	clr.b	O_ETAPE(a5,d4.w)
.f:	move.l	(sp)+,d4
	rts
; d0.w = j -> d0 = 1 s'il y a un vaisseau (types 12-13, pas en etat 9, d'une autre equipe) qui
; vise j : le plus proche (CA4A, distance CE96 ; non signee) (0x45d23).
F_45d23:
	ENTREE
	move.w	d0,d4
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d5
.s:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#12,O_TYPE(a5,d0.w)
	blt	.n
	cmp.w	#9,O_ETAT(a5,d0.w)
	beq	.n
	move.w	d4,d1
	add.w	d1,d1
	move.w	O_EQUIPE(a5,d0.w),d2
	cmp.w	O_EQUIPE(a5,d1.w),d2
	beq	.n
	OB	O_CIBLE,d5,d0
	cmp.w	d4,d0
	bne	.n
	move.w	d5,d0
	move.w	d4,d1
	bsr	F_27e1d
	cmp.w	#-1,G_CA4A(a5)
	beq	.p
	cmp.w	G_DIST(a5),d0
	bcc	.n
.p:	move.w	d5,G_CA4A(a5)
	move.w	d0,G_DIST(a5)
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt	.s
	moveq	#0,d0
	cmp.w	#-1,G_CA4A(a5)
	beq	.f
	moveq	#1,d0
.f:	SORTIE
F_4590e:				; d0.w = i : demi-vitesse de sa classe (0x4590e)
	OW	O_CLASSE,d0,d1
	mulu.w	#$6f,d1
	add.w	#$49f2,d1
	and.l	#$ffff,d1
	move.w	(a5,d1.l),d1
	asr.w	#1,d1
	ext.l	d1
	asl.l	#8,d1
	bra	F_2d124
; d0.w = i, a0 = point : le viser, puis lacet vise retourne (+-90) (0x282c9).
F_282c9:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	p_viser_point
	move.w	d4,d0
	add.w	d0,d0
	move.w	O_VISE_L(a5,d0.w),d1
	bmi	.n
	sub.w	#$5a,d1
	bra	.s
.n:	add.w	#$5a,d1
.s:	move.w	d1,O_VISE_L(a5,d0.w)
	move.l	(sp)+,d4
	rts
F_282fd:				; d0.w = i, d1.w = j (0x282fd)
	OV	O_POS,d1,a0,d1
	bra	F_282c9
; d0.w = i, d1.w = j : rejoindre j ; a moins de 5 000 : mode 5, se detourner (0x42ea2).
F_42ea2:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_27e1d
	move.w	d0,d6
	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_42caa
	cmp.w	#$1388,d6
	bge	.f
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_457a6
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_282fd
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = i : ordre 3, attaque du vaisseau designe (D3E6) : sans lui, ordre 0 ; tous les 10 pas, un
; vaisseau qui le vise a moins de 6 000 -> combat ; parfois loin de lui -> mode 1 ; puis selon le
; mode : -1 -> 5, 1 rejoindre, 5 ennemi proche ou demi-vitesse et detour, 6 combat (0x42ee7).
F_42ee7:
	ENTREE
	move.w	d0,d4
	OW	O_GROUPE,d4,d0
	bsr	F_45353
	move.w	d0,d5			; j
	cmp.w	#-1,d5
	bne	.a
	move.w	d4,d0
	moveq	#0,d1
	bsr	F_45779
	bra	.f
.a:	move.b	O_C236(a5,d4.w),d0
	ext.w	d0
	ext.l	d0
	divs.w	#10,d0
	swap	d0
	tst.w	d0
	bne	.b
	move.w	d5,d0
	bsr	F_45d23
	tst.w	d0
	beq	.b
	cmp.w	#$1770,G_DIST(a5)
	bge	.b
	OW	O_MODE,d4,d0
	cmp.w	#6,d0
	beq	.b
	move.w	d4,d0
	move.w	G_CA4A(a5),d1
	moveq	#6,d2
	bsr	F_46337
.b:	OW	O_MODE,d4,d0
	cmp.w	#1,d0
	beq	.c
	move.b	O_C236(a5,d4.w),d0
	and.w	#7,d0
	cmp.w	#4,d0
	bne	.c
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_27e1d
	cmp.w	#$2710,d0
	ble	.c
	move.w	d4,d0
	moveq	#1,d1
	bsr	F_457a6
.c:	OW	O_MODE,d4,d0
	cmp.w	#-1,d0
	bne	.m1
	move.w	d4,d0
	moveq	#5,d1
	bsr	F_457a6
	bra	.f
.m1:	cmp.w	#1,d0
	bne	.m5
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_42ea2
	bra	.f
.m5:	cmp.w	#5,d0
	bne	.m6
	move.w	d4,d0
	move.w	#$1b58,d1
	bsr	F_45a56
	move.b	d0,O_CIBLE(a5,d4.w)
	cmp.b	#-1,d0
	beq	.m5b
	ext.w	d0
	move.w	d0,d1
	move.w	d4,d0
	moveq	#6,d2
	bsr	F_46337
	bra	.f
.m5b:	move.w	d4,d0
	bsr	F_4590e
	move.w	d4,d0
	bsr	F_45440
	tst.w	d0
	beq	.f
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_282fd
	bra	.f
.m6:	cmp.w	#6,d0
	bne	.g
	move.w	d4,d0
	bsr	F_42069
	move.w	d0,d1
	move.w	d4,d0
	bsr	F_421ac
	bra	.f
.g:	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_457a6
.f:	SORTIE
; d0.w = i : decision d'un grand vaisseau (type 13) : sequenceur, puis l'ordre ; sans ordre (-1) :
; rien, sauf la classe 0x15 (non modelisee) ; 5 : 0x41f68 ; les autres : non modelises (0x4334e).
F_4334e:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	F_43e01
	tst.w	d0
	bne	.f
	OW	O_ORDRE,d4,d0
	cmp.w	#-1,d0
	bne	.o5
	OW	O_CLASSE,d4,d0
	cmp.w	#$15,d0
	bne	.f
	NONMOD	11			; grand vaisseau de classe 0x15 (0x43323)
.o5:	cmp.w	#5,d0
	bne	.nm
	move.w	d4,d0
	bsr	F_41f68
.f:	move.l	(sp)+,d4
	rts
.nm:	NONMOD	12			; ordre d'un grand vaisseau (0x4334e)
; d0.w = i, d1.w = j, d2.w = d (non signee) : rejoindre j.
F_42caa:
	movem.l	d4-d6,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	move.w	d2,d6
	bsr	F_45440
	tst.w	d0
	beq	.a
	bsr	pourcent
	cmp.w	#95,d0
	bge	.v
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_281ac
	bra	.a
.v:	move.w	d4,d0
	moveq	#20,d1
	bsr	F_43ed8
.a:	cmp.w	#2000,d6
	bls	.max
	move.w	d4,d0
	bsr	F_44ee4
	tst.w	d0
	beq	.max
	move.w	d4,d0
	moveq	#10,d1
	bsr	F_2f80d
	bra	.f
.max:	move.w	d4,d0
	bsr	F_4596c
.f:	movem.l	(sp)+,d4-d6
	rts
; d0.w = i, d1.w = j : modes 1 et 8 de l'ordre 2, rejoindre le chef j.
F_42d29:
	ENTREE
	move.w	d0,d4
	move.w	d1,d5
	bsr	F_27e1d
	move.w	d0,d6			; d (non signee)
	OW	O_TYPE,d5,d0
	cmp.w	#1,d0
	beq	.b
	OW	O_PILOTE,d4,d1
	cmp.w	#4,d1
	ble	.a1
	moveq	#4,d1
.a1:	tst.w	d1
	bge	.a2
	moveq	#0,d1
.a2:	muls.w	#15,d1
	moveq	#70,d7
	sub.w	d1,d7			; seuil
	move.w	d4,d0
	bsr	F_4646e
	cmp.w	d7,d0
	ble	.b
	cmp.w	#5000,d6
	bls	.b
.rej:	move.w	d4,d0
	move.w	d5,d1
	move.w	d6,d2
	bsr	F_42caa
	bra	.f
.b:	move.w	d4,d0
	move.w	#10000,d1
	bsr	F_45a56
	cmp.w	#-1,d0
	beq	.c
	move.w	G_DIST(a5),d0
	mulu.w	#3,d0
	cmp.w	d6,d0
	bcs	.nm
	OW	O_TYPE,d5,d0
	cmp.w	#1,d0
	beq	.nm
.c:	cmp.w	#5000,d6
	bcc	.rej
	move.w	d4,d0
	move.w	d5,d1
	moveq	#4,d2
	bsr	F_46337
.f:	SORTIE
.nm:	NONMOD	10

; --- messages radio, pilotes nommes (10C8, 11E9) -------------------------------------------------
; d0.w = i, d1.w = msg : message radio de i (octet D236, dit plus tard par le cockpit).
F_24410:
	tst.w	G_TRAINSIM(a5)
	bne	.f
	move.w	d0,d2
	add.w	d2,d2
	tst.w	O_TYPE(a5,d2.w)
	beq	.f
	tst.w	$ac(a5)
	bne	.f
	move.w	G_AILIER(a5),d3
	cmp.w	#-1,d3
	beq	.a
	cmp.w	d3,d0
	bne	.a
	tst.b	$ade(a5)
	beq	.a
	move.b	#-1,O_D236(a5,d0.w)
	rts
.a:	cmp.w	#10,d0
	bcc	.f			; (0 <= i < 10)
	cmp.w	#12,O_TYPE(a5,d2.w)
	blt	.f
	cmp.b	#-1,O_D1A2(a5,d0.w)
	bne	.m
	cmp.w	#8,O_CLASSE(a5,d2.w)
	beq	.m
	move.w	O_FICHE(a5,d2.w),d3
	cmp.w	O_GROUPE(a5),d3
	beq	.m
	cmp.w	#1,O_EQUIPE(a5,d2.w)
	bne	.f
.m:	move.b	d1,O_D236(a5,d0.w)
.f:	rts
O_C270	equ	$C270			; drapeaux des pilotes nommes (octets)
F_44d10:				; d0.w = k, d1.w = bits -> 1 si tous leves
	move.b	O_C270(a5,d0.w),d0
	and.b	d1,d0
	cmp.b	d1,d0
	seq	d0
	and.l	#1,d0
	rts
F_44d2b:				; d0.w = k, d1.w = bits : baisses
	not.b	d1
	and.b	d1,O_C270(a5,d0.w)
	rts
F_44d44:				; leves
	or.b	d1,O_C270(a5,d0.w)
	rts
F_44d53:				; d0.w = k : pilote nomme tue
	move.l	d0,-(sp)
	moveq	#1,d1
	bsr	F_44d10
	move.l	(sp)+,d2
	tst.w	d0
	beq	.f
	move.w	d2,d0
	moveq	#1,d1
	bsr	F_44d2b
	move.w	d2,d0
	moveq	#2,d1
	bsr	F_44d44
.f:	rts

	section	bss
crochet_son:		ds.l	1	; pilote du son (hors modele)
crochet_affichage:	ds.l	1	; affichages du cockpit (hors modele)
crochet_rapide:	ds.l	1		; (0, ou crochet qui garde d1-d3/a0-a1 lui-meme)
nm_sp:			ds.l	1	; branche non modelisee : pile et retour
nm_retour:		ds.l	1
nm_code:		ds.w	1
	section	text
