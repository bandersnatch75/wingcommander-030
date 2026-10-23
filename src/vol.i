; vol.i - logique du vol de Wing Commander : primitives en virgule fixe 24.8, au bit pres comme
; l'original (modele : tools-py/wc/vol.py et ia.py ; docs/analyse.md "Logique du vol", "IA").
; Verifie contre le modele Python par build/tests/VOLT.PRG (scripts/vol68_test.sh).
;
; Etat du vol : bloc de 64 Ko pointe par a5, aux memes adresses que le segment des donnees de
; l'original (DGROUP), mais en ordre 68000 (mots et mots longs grand-boutistes). Tables lues dans
; le WC.EXE du joueur : cosinus (3C92), arc cosinus (3D48), arbre des hypotenuses (3F54, 4008,
; 4060, 40BC, 416E). Pas d'instruction absente du 68060 (mulu.l / divu.l 64 bits).
;
; Conventions : arguments et resultat dans d0 / d1 (vecteurs : a0, a1 ; sortie a2) ; d2-d6
; detruits sauf mention ; a5 = etat.

T_COS		equ	$3C92		; 91 mots : cos 0..90 degres (256 = 1)
T_ACOS		equ	$3D48		; 257 mots : arc cosinus de 0 a 1 (8.8), degres
T_LIENS		equ	$3F54		; octets : fils gauche / droit des noeuds (2 par noeud)
T_RACINE	equ	$3F4A		; somme 64 bits de vol_hypot (laissee a 0)
T_RACINE_N	equ	$3F52		; nombre d'appels de vol_hypot
T_CLES		equ	$4008		; mots : cles des noeuds
T_CLE0		equ	$4060		; cle du noeud de depart (0x2A)
T_FACTEURS	equ	$40BC		; mots : facteurs (8.8) des noeuds
T_FACTEUR0	equ	$416E		; facteur quand A = 0
E_HASARD	equ	$3BD0		; mot long : etat du registre a decalage (haut, bas)

; d0 = a, d1 = b (24.8) -> d0 = (|a| x |b|) >> 8 (32 bits gardes), signe remis (0x8a7a).
vol_fmul:
	move.l	d0,d4
	eor.l	d1,d4			; bit 31 : signes differents
	tst.l	d0
	bpl.s	.a
	neg.l	d0
.a:	tst.l	d1
	bpl.s	.b
	neg.l	d1
.b:	move.w	d0,d2
	mulu.w	d1,d2			; al x bl
	move.l	d0,d3
	swap	d3
	move.w	d3,d5			; ah
	mulu.w	d1,d3			; ah x bl
	swap	d1
	mulu.w	d1,d5			; ah x bh
	mulu.w	d0,d1			; al x bh
	add.l	d1,d3			; termes du milieu (retenue : bit 48)
	bcc.s	.c
	add.l	#$10000,d5
.c:	move.l	d3,d6
	swap	d6
	clr.w	d6			; milieu << 16 (bas)
	swap	d3
	and.l	#$ffff,d3		; milieu >> 16 (haut)
	add.l	d6,d2
	addx.l	d3,d5			; produit 64 bits = d5:d2
	lsr.l	#8,d2
	swap	d5
	clr.w	d5
	lsl.l	#8,d5			; (d5:d2) >> 8, 32 bits bas
	or.l	d5,d2
	move.l	d2,d0
	tst.l	d4
	bpl.s	.s
	neg.l	d0
.s:	rts

; d0 = a, d1 = b -> d0 = (|a| x 256) / |b|, signe remis (0x89ec : division longue de l'original,
; zeros de tete sautes, 32 tours puis 8, le reste garde 32 bits).
vol_fdiv:
	move.l	d0,d4
	eor.l	d1,d4
	tst.l	d0
	bpl.s	.a
	neg.l	d0
.a:	tst.l	d1
	bpl.s	.b
	neg.l	d1
.b:	moveq	#0,d2			; reste
	moveq	#32,d3
.zero:	lsl.l	#1,d0
	bcs.s	.tour
	subq.w	#1,d3
	bne.s	.zero
	moveq	#0,d0			; a = 0
	bra.s	.s
.tour:	roxl.l	#1,d2			; reste = reste << 1 | bit sortant
	cmp.l	d1,d2
	bcs.s	.t1
	sub.l	d1,d2
	or.b	#1,d0
.t1:	subq.w	#1,d3
	beq.s	.huit
	lsl.l	#1,d0
	bra.s	.tour
.huit:	moveq	#8-1,d3
.h:	lsl.l	#1,d0
	lsl.l	#1,d2
	cmp.l	d1,d2
	bcs.s	.h1
	sub.l	d1,d2
	or.b	#1,d0
.h1:	dbra	d3,.h
.s:	tst.l	d4
	bpl.s	.f
	neg.l	d0
.f:	rts

; d0 = A, d1 = B (non signes) -> d0.w = facteur (8.8) tel que hyp(A, B) ~ A x f >> 8 (0x8d72) :
; rapport B / A en 8.8 (division 16 bits), puis le plus proche des cles de l'arbre.
vol_facteur:
	moveq	#8,d2			; cl
	move.l	d0,d3
	clr.w	d3
	tst.l	d3
	beq.s	.a16
.r1:	move.l	d0,d3			; A >= 2^16 : on decale A et B tant que A >= 2^16
	clr.w	d3
	tst.l	d3
	beq.s	.r2
	lsr.l	#1,d0
	lsr.l	#1,d1
	bra.s	.r1
.r2:	move.l	d1,d3			; puis tant que B >= 2^16
	clr.w	d3
	tst.l	d3
	beq.s	.rcl
	lsr.l	#1,d0
	lsr.l	#1,d1
	bra.s	.r2
.rcl:	lsr.l	d2,d0
	bra.s	.div
.a16:	tst.l	d0
	beq	.f0
	move.l	d1,d3
	clr.w	d3
	tst.l	d3
	bne.s	.r2			; B >= 2^16
.norm:	btst	#15,d1			; B << 1 tant que son bit 15 est nul (au plus 8 fois)
	bne.s	.rcl
	tst.w	d2
	beq.s	.rcl
	add.w	d1,d1
	subq.w	#1,d2
	bra.s	.norm
.div:	tst.l	d0
	beq	.f0
	and.l	#$ffff,d1
	divu.w	d0,d1			; q = B / A (A < 2^16, B < 2^16)
	moveq	#$2a,d5			; meilleur noeud
	move.w	T_CLE0(a5),d3
	move.w	d1,d6
	sub.w	d3,d6			; d = q - cle
	cmp.w	d3,d1
	bcc.s	.d1
	neg.w	d6
	move.b	T_LIENS+$54(a5),d0	; fils gauche
	bra.s	.d2
.d1:	move.b	T_LIENS+$55(a5),d0	; fils droit
.d2:	move.w	d6,d4			; meilleur ecart
.arbre:	cmp.b	#$ff,d0
	beq.s	.fin
	and.w	#$ff,d0
	move.w	d0,d2
	add.w	d2,d2
	move.w	T_CLES(a5,d2.w),d3
	move.w	d1,d6
	sub.w	d3,d6
	cmp.w	d3,d1
	bcc.s	.a1
	neg.w	d6
	move.b	T_LIENS(a5,d2.w),d3
	bra.s	.a2
.a1:	move.b	T_LIENS+1(a5,d2.w),d3
.a2:	cmp.w	d4,d6
	bcc.s	.a3
	move.w	d6,d4
	move.w	d0,d5
.a3:	move.b	d3,d0
	bra.s	.arbre
.fin:	add.w	d5,d5
	moveq	#0,d0
	move.w	T_FACTEURS(a5,d5.w),d0
	rts
.f0:	moveq	#0,d0
	move.w	T_FACTEUR0(a5),d0
	rts

; d0 (32 bits non signe) x d1.w (non signe) >> 8 -> d0 (32 bits bas). Detruit d2, d3.
mul32x16_8:
	move.w	d0,d2
	mulu.w	d1,d2			; bas
	swap	d0
	mulu.w	d1,d0			; haut
	lsr.l	#8,d2
	lsl.l	#8,d0
	add.l	d2,d0
	rts

; a0 -> vecteur (3 mots longs) ; d0 = longueur approchee (0x8e41) : hypotenuses successives
; depuis la plus grande composante (x max : z puis y ; y max : x puis z ; z max : x puis y).
vol_longueur:
	movem.l	d7/a1,-(sp)
	move.l	(a0),d0
	bpl.s	.x
	neg.l	d0
.x:	move.l	4(a0),d1
	bpl.s	.y
	neg.l	d1
.y:	move.l	8(a0),d2
	bpl.s	.z
	neg.l	d2
.z:	cmp.l	d1,d0			; x > y ?
	bls.s	.yx
	cmp.l	d0,d2			; z > x ?
	bls.s	.xz
	exg	d0,d2			; (z, x, y)
	exg	d1,d2
	bra.s	.ordre
.xz:	exg	d1,d2			; (x, z, y)
	bra.s	.ordre
.yx:	cmp.l	d1,d2			; z > y ?
	bls.s	.yxz
	exg	d0,d2			; (z, x, y)
	exg	d1,d2
	bra.s	.ordre
.yxz:	exg	d0,d1			; (y, x, z)
.ordre:	move.l	d2,-(sp)		; b2
	move.l	d0,d7			; m
	bsr	vol_facteur		; facteur(m, b1)
	move.w	d0,d1
	move.l	d7,d0
	bsr	mul32x16_8		; h
	move.l	d0,d7
	move.l	(sp)+,d1
	bsr	vol_facteur		; facteur(h, b2)
	move.w	d0,d1
	move.l	d7,d0
	bsr	mul32x16_8
	movem.l	(sp)+,d7/a1
	rts

; a0, a1 -> vecteurs ; d0 = somme des fmul des composantes (0x273f4). Detruit d1-d7.
vol_scalaire:
	move.l	(a0),d0
	move.l	(a1),d1
	bsr	vol_fmul
	move.l	d0,d7
	move.l	4(a0),d0
	move.l	4(a1),d1
	bsr	vol_fmul
	add.l	d0,d7
	move.l	8(a0),d0
	move.l	8(a1),d1
	bsr	vol_fmul
	add.l	d7,d0
	rts

; a0 = a, a1 = b, a2 = sortie (peut etre a ou b) : a x b (0x2748e). Detruit d0-d7.
vol_vectoriel:
	move.l	4(a0),d0		; x = a.y b.z - a.z b.y
	move.l	8(a1),d1
	bsr	vol_fmul
	move.l	d0,d7
	move.l	8(a0),d0
	move.l	4(a1),d1
	bsr	vol_fmul
	sub.l	d0,d7
	move.l	d7,-(sp)
	move.l	8(a0),d0		; y = a.z b.x - a.x b.z
	move.l	(a1),d1
	bsr	vol_fmul
	move.l	d0,d7
	move.l	(a0),d0
	move.l	8(a1),d1
	bsr	vol_fmul
	sub.l	d0,d7
	move.l	d7,-(sp)
	move.l	(a0),d0			; z = a.x b.y - a.y b.x
	move.l	4(a1),d1
	bsr	vol_fmul
	move.l	d0,d7
	move.l	4(a0),d0
	move.l	(a1),d1
	bsr	vol_fmul
	sub.l	d0,d7
	move.l	d7,8(a2)
	move.l	(sp)+,4(a2)
	move.l	(sp)+,(a2)
	rts

; a0 -> vecteur normalise sur place (longueur 256, 0x2754f) ; d0 = 0 si nul (inchange), 1
; sinon. Detruit d1-d7.
vol_normaliser:
	bsr	vol_longueur
	tst.l	d0
	beq.s	.nul
	move.l	d0,d7
	moveq	#3-1,d6
	move.l	a0,-(sp)
.c:	move.l	(a0),d0
	move.l	d7,d1
	move.l	d6,-(sp)
	bsr	vol_fdiv
	move.l	(sp)+,d6
	move.l	d0,(a0)+
	dbra	d6,.c
	move.l	(sp)+,a0
	moveq	#1,d0
.nul:	rts

; d0.w = n (non signe) -> d0.w = nombre de 0 a n (0x86b6 : registre a decalage, E_HASARD).
vol_hasard:
	and.l	#$ffff,d0
	beq.s	.f
	moveq	#0,d1			; bits de n
	move.w	d0,d2
.nb:	addq.w	#1,d1
	lsr.w	#1,d2
	bne.s	.nb
	moveq	#-1,d3
	lsl.l	d1,d3
	not.l	d3			; masque
	move.l	E_HASARD(a5),d4
.tir:	move.w	d1,d2
	subq.w	#1,d2
.dec:	lsl.l	#1,d4
	bcc.s	.d1
	eor.w	#$b400,d4
.d1:	dbra	d2,.dec
	move.l	d4,d2
	swap	d2
	and.l	d3,d2
	cmp.w	d0,d2
	bhi.s	.tir
	move.l	d4,E_HASARD(a5)
	move.l	d2,d0
.f:	rts

; d0 = a, d1 = b (24.8) -> d0 = racine entiere de a^2 + b^2 (0x8cd1 : somme 64 bits, racine par
; paires de bits, reste garde 32 bits comme l'original) ; T_RACINE laissee a 0, T_RACINE_N + 1.
vol_hypot:
	movem.l	d7/a0,-(sp)
	bsr.s	.carre			; d0 -> d3:d2 = d0^2
	move.l	d2,d6
	move.l	d3,d7
	move.l	d1,d0
	bsr.s	.carre
	add.l	d6,d2
	addx.l	d7,d3			; somme : d3:d2
	clr.l	T_RACINE(a5)
	clr.l	T_RACINE+4(a5)
	addq.w	#1,T_RACINE_N(a5)
	moveq	#0,d0			; racine
	moveq	#0,d1			; reste (32 bits)
	moveq	#32-1,d4
.bit:	moveq	#2-1,d5
.deux:	lsl.l	#1,d2
	roxl.l	#1,d3
	roxl.l	#1,d1
	dbra	d5,.deux
	add.l	d0,d0
	move.l	d0,d5
	add.l	d5,d5
	addq.l	#1,d5			; essai = racine << 1 | 1
	cmp.l	d5,d1
	bcs.s	.non
	sub.l	d5,d1
	addq.l	#1,d0
.non:	dbra	d4,.bit
	movem.l	(sp)+,d7/a0
	rts
.carre:	tst.l	d0			; d0 (valeur absolue) au carre -> d3:d2 ; garde d1
	bpl.s	.p
	neg.l	d0
.p:	move.l	d1,-(sp)
	move.l	d0,d1
	move.w	d0,d2
	mulu.w	d1,d2			; bas x bas
	swap	d1
	move.w	d1,d3
	mulu.w	d3,d3			; haut x haut
	mulu.w	d0,d1			; bas x haut
	moveq	#0,d5
	add.l	d1,d1			; x 2 (retenue : bit 49)
	addx.l	d5,d5
	swap	d5
	add.l	d5,d3
	move.l	d1,d5
	swap	d5
	clr.w	d5
	clr.w	d1
	swap	d1
	add.l	d5,d2
	addx.l	d1,d3
	move.l	(sp)+,d1
	rts

; d0.w = angle (degres, -360..359) -> d0.w = cosinus (256 = 1) (0x8b45) ; vol_sin : sinus (0x8ae9).
vol_cos:
	ext.l	d0
	bpl.s	.p
	add.w	#360,d0
.p:	cmp.w	#90,d0
	bge.s	.q2
	bra.s	vol_table
.q2:	cmp.w	#180,d0
	bge.s	.q3
	neg.w	d0
	add.w	#180,d0
	bra.s	vol_table_neg
.q3:	cmp.w	#270,d0
	bge.s	.q4
	sub.w	#180,d0
	bra.s	vol_table_neg
.q4:	neg.w	d0
	add.w	#360,d0
	bra.s	vol_table
vol_sin:
	ext.l	d0
	bpl.s	.p
	add.w	#360,d0
.p:	cmp.w	#90,d0
	bge.s	.q2
	neg.w	d0
	add.w	#90,d0
	bra.s	vol_table
.q2:	cmp.w	#180,d0
	bge.s	.q3
	sub.w	#90,d0
	bra.s	vol_table
.q3:	cmp.w	#270,d0
	bge.s	.q4
	neg.w	d0
	add.w	#270,d0
	bra.s	vol_table_neg
.q4:	sub.w	#270,d0
vol_table_neg:
	add.w	d0,d0
	move.w	T_COS(a5,d0.w),d0
	neg.w	d0
	ext.l	d0
	rts
vol_table:
	add.w	d0,d0
	move.w	T_COS(a5,d0.w),d0
	ext.l	d0
	rts

; d0 = x (24.8 ; mot bas utilise) -> d0.w = arc cosinus (degres, 0x8bcb) ; vol_asin : arc sinus
; (0x8ba1). |x| > 1 : |x| rendu tel quel.
vol_acos:
	moveq	#0,d1
	tst.w	d0
	bpl.s	.p
	moveq	#1,d1
	neg.w	d0
.p:	cmp.w	#$100,d0
	bhi.s	.f
	add.w	d0,d0
	move.w	T_ACOS(a5,d0.w),d0
	tst.w	d1
	beq.s	.f
	neg.w	d0
	add.w	#180,d0
.f:	ext.l	d0
	rts
vol_asin:
	moveq	#0,d1
	tst.w	d0
	bpl.s	.p
	moveq	#1,d1
	neg.w	d0
.p:	cmp.w	#$100,d0
	bhi.s	.f
	add.w	d0,d0
	move.w	T_ACOS(a5,d0.w),d2
	moveq	#90,d0
	sub.w	d2,d0
	tst.w	d1
	beq.s	.f
	neg.w	d0
	add.w	#360,d0
.f:	ext.l	d0
	rts
