; flight.i - logique du vol de Wing Commander : primitives en virgule fixe 24.8, au bit pres comme
; l'original (modele : tools-py/wc/flight.py et ia.py ; docs/analysis.md "Logique du vol", "IA").
; Verifie contre le modele Python par build/tests/VOLT.PRG (scripts/flight68_test.sh).
;
; Etat du vol : bloc de 64 Ko pointe par a5, aux memes adresses que le segment des donnees de
; l'original (DGROUP), mais en ordre 68000 (mots et mots longs grand-boutistes). Tables lues dans
; le WC.EXE du joueur : cosinus (3C92), arc cosinus (3D48), arbre des hypotenuses (3F54, 4008,
; 4060, 40BC, 416E). Pas d'instruction absente du 68060 (mulu.l / divu.l 64 bits), sauf dans les
; chemins rapides de flight_fmul / flight_fdiv, pris seulement si flight_fast (mis par le programme sur
; 68030 / 68040 ; meme resultat au bit pres : 200 000 cas, bords compris, 2026-10-24).
;
; Conventions : arguments et resultat dans d0 / d1 (vecteurs : a0, a1 ; sortie a2) ; d2-d6
; detruits sauf mention ; a5 = etat.

T_COS		equ	$3C92		; 91 mots : cos 0..90 degres (256 = 1)
T_ACOS		equ	$3D48		; 257 mots : arc cosinus de 0 a 1 (8.8), degres
T_LINKS		equ	$3F54		; octets : fils gauche / droit des noeuds (2 par noeud)
T_ROOT	equ	$3F4A		; somme 64 bits de flight_hypot (laissee a 0)
T_ROOT_N	equ	$3F52		; nombre d'appels de flight_hypot
T_KEYS		equ	$4008		; mots : cles des noeuds
T_CLE0		equ	$4060		; cle du noeud de depart (0x2A)
T_FACTORS	equ	$40BC		; mots : facteurs (8.8) des noeuds
T_FACTEUR0	equ	$416E		; facteur quand A = 0
E_RANDOM	equ	$3BD0		; mot long : etat du registre a decalage (haut, bas)

; d0 = a, d1 = b (24.8) -> d0 = (|a| x |b|) >> 8 (32 bits gardes), signe remis (0x8a7a).
flight_fmul:
	tst.b	flight_fast
	bne	flight_fmul_r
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
flight_fdiv:
	tst.b	flight_fast
	bne	flight_fdiv_r
flight_fdiv_l:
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
	bcs.s	.turn
	subq.w	#1,d3
	bne.s	.zero
	moveq	#0,d0			; a = 0
	bra.s	.s
.turn:	roxl.l	#1,d2			; reste = reste << 1 | bit sortant
	cmp.l	d1,d2
	bcs.s	.t1
	sub.l	d1,d2
	or.b	#1,d0
.t1:	subq.w	#1,d3
	beq.s	.huit
	lsl.l	#1,d0
	bra.s	.turn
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

; flight_fmul par muls.l 64 bits (68030 / 68040) : produit d5:d0, bits 8 a 39.
flight_fmul_r:
	muls.l	d1,d5:d0		; (produit signe 64 bits : FM_SUM, ia.i)
	bpl.s	.p
	add.l	#255,d0
	bcc.s	.p
	addq.l	#1,d5
.p:	move.b	d5,d0
	ror.l	#8,d0
	rts

; flight_fdiv par divs.l 64 bits (68030 / 68040) : (a << 8) / b tronque vers zero = signe x
; (|a| << 8) / |b| de l'original ; b nul ou quotient hors de 32 bits signes : la division de
; l'original (flight_fdiv_l), avec les arguments d'origine.
flight_fdiv_r:
	tst.l	d1
	beq	flight_fdiv_l
	movem.l	d0-d1,-(sp)
	move.l	d0,d3			; dividende 64 bits d3:d0 = a << 8 (signe etendu)
	moveq	#24,d4
	asr.l	d4,d3
	lsl.l	#8,d0
	divs.l	d1,d3:d0
	bvs.s	.v
	addq.l	#8,sp
	rts
.v:	movem.l	(sp)+,d0-d1
	bra	flight_fdiv_l

; d0 = A, d1 = B (non signes) -> d0.w = facteur (8.8) tel que hyp(A, B) ~ A x f >> 8 (0x8d72) :
; rapport B / A en 8.8 (division 16 bits), puis le plus proche des cles de l'arbre.
flight_factor:
	moveq	#8,d2			; cl
	move.l	d0,d3
	clr.w	d3
	tst.l	d3
	beq.s	.a16
.r1:	bfffo	d0{0:32},d3		; A >= 2^16 : on decale A et B tant que A >= 2^16 (de 16 -
	sub.w	#16,d3			;  zeros de tete de A, d'un coup)
	neg.w	d3
	lsr.l	d3,d0
	lsr.l	d3,d1
.r2:	bfffo	d1{0:32},d3		; puis tant que B >= 2^16
	sub.w	#16,d3
	bge.s	.rcl
	neg.w	d3
	lsr.l	d3,d0
	lsr.l	d3,d1
.rcl:	lsr.l	d2,d0
	bra.s	.div
.a16:	tst.l	d0
	beq	flight_factor_f0
	move.l	d1,d3
	clr.w	d3
	tst.l	d3
	bne.s	.r2			; B >= 2^16
	bfffo	d1{16:16},d3		; B << 1 tant que son bit 15 est nul, au plus 8 fois (d2 = 8) :
	sub.w	#16,d3			; d3 = zeros de tete de B.w (16 si nul), borne a 8
	cmp.w	d2,d3
	bls.s	.n1
	move.w	d2,d3
.n1:	lsl.w	d3,d1
	sub.w	d3,d2
	bra.s	.rcl
.div:	tst.l	d0
	beq	flight_factor_f0
	and.l	#$ffff,d1
	divu.w	d0,d1			; q = B / A (A < 2^16, B < 2^16)
	tst.b	fac_ready		; (table des 65 536 quotients : flight_factors_ready)
	beq.s	fac_tree
	moveq	#0,d0
	move.w	d1,d0
	move.w	(fac_table,d0.l*2),d0
	rts
; d1.w = q -> d0.l = facteur du noeud le plus proche (arbre de l'original). Detruit d2-d6.
fac_tree:
	moveq	#$2a,d5			; meilleur noeud
	move.w	T_CLE0(a5),d3
	move.w	d1,d6
	sub.w	d3,d6			; d = q - cle
	cmp.w	d3,d1
	bcc.s	.d1
	neg.w	d6
	move.b	T_LINKS+$54(a5),d0	; fils gauche
	bra.s	.d2
.d1:	move.b	T_LINKS+$55(a5),d0	; fils droit
.d2:	move.w	d6,d4			; meilleur ecart
.tree:	cmp.b	#$ff,d0
	beq.s	.over
	and.w	#$ff,d0
	move.w	d0,d2
	add.w	d2,d2
	move.w	T_KEYS(a5,d2.w),d3
	move.w	d1,d6
	sub.w	d3,d6
	cmp.w	d3,d1
	bcc.s	.a1
	neg.w	d6
	move.b	T_LINKS(a5,d2.w),d3
	bra.s	.a2
.a1:	move.b	T_LINKS+1(a5,d2.w),d3
.a2:	cmp.w	d4,d6
	bcc.s	.a3
	move.w	d6,d4
	move.w	d0,d5
.a3:	move.b	d3,d0
	bra.s	.tree
.over:	add.w	d5,d5
	moveq	#0,d0
	move.w	T_FACTORS(a5,d5.w),d0
	rts

; Table des facteurs pour les 65 536 quotients (fac_tree de chacun), une fois au lancement (tables
; de l'arbre dans a5) : flight_factor n'y fait plus qu'une lecture. Meme resultat par construction.
flight_factors_ready:
	movem.l	d0-d7/a0,-(sp)
	lea	fac_table,a0
	moveq	#0,d7			; (fac_tree detruit d2-d6)
.q:	move.w	d7,d1
	move.l	a0,-(sp)
	bsr	fac_tree
	move.l	(sp)+,a0
	move.w	d0,(a0)+
	addq.l	#1,d7
	cmp.l	#$10000,d7
	blo.s	.q
	st	fac_ready
	movem.l	(sp)+,d0-d7/a0
	rts
flight_factor_f0:
	moveq	#0,d0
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
flight_length:
	tst.b	fac_ready		; (table des facteurs : flight_length_r, qui garde plus de
	bne	flight_length_r		;  registres que celle-ci)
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
	bra.s	.order
.xz:	exg	d1,d2			; (x, z, y)
	bra.s	.order
.yx:	cmp.l	d1,d2			; z > y ?
	bls.s	.yxz
	exg	d0,d2			; (z, x, y)
	exg	d1,d2
	bra.s	.order
.yxz:	exg	d0,d1			; (y, x, z)
.order:	move.l	d2,-(sp)		; b2
	move.l	d0,d7			; m
	bsr	flight_factor		; facteur(m, b1)
	move.w	d0,d1
	move.l	d7,d0
	bsr	mul32x16_8		; h
	move.l	d0,d7
	move.l	(sp)+,d1
	bsr	flight_factor		; facteur(h, b2)
	move.w	d0,d1
	move.l	d7,d0
	bsr	mul32x16_8
	movem.l	(sp)+,d7/a1
	rts

; flight_length avec la table des facteurs (fac_ready) : meme calcul, sans sauvegarde de registres
; ni appel de mul32x16_8 (memoire : chaque mot de bus compte sur le vrai 030). Garde d4-d7/a0-a1 ;
; d0-d3 detruits. (m_long, m_norm.)
MUL16_8	macro				; d0 x d1.w >> 8 -> d0 (comme mul32x16_8) ; detruit d2
	move.w	d0,d2
	mulu.w	d1,d2
	swap	d0
	mulu.w	d1,d0
	lsr.l	#8,d2
	lsl.l	#8,d0
	add.l	d2,d0
	endm
; flight_factor sur place, table des facteurs prete (fac_ready) : d0 = A, d1 = B -> d0.l = facteur ;
; detruit d1-d3 (memes etapes que flight_factor).
FACTOR_R	macro
	moveq	#8,d2
	move.l	d0,d3
	clr.w	d3
	tst.l	d3
	beq.s	.a\@
	bfffo	d0{0:32},d3
	sub.w	#16,d3
	neg.w	d3
	lsr.l	d3,d0
	lsr.l	d3,d1
.b\@:	bfffo	d1{0:32},d3
	sub.w	#16,d3
	bge.s	.c\@
	neg.w	d3
	lsr.l	d3,d0
	lsr.l	d3,d1
.c\@:	lsr.l	d2,d0
	bra.s	.d\@
.a\@:	tst.l	d0
	beq.s	.z\@
	move.l	d1,d3
	clr.w	d3
	tst.l	d3
	bne.s	.b\@
	bfffo	d1{16:16},d3
	sub.w	#16,d3
	cmp.w	d2,d3
	bls.s	.n\@
	move.w	d2,d3
.n\@:	lsl.w	d3,d1
	sub.w	d3,d2
	bra.s	.c\@
.d\@:	tst.l	d0
	beq.s	.z\@
	and.l	#$ffff,d1
	divu.w	d0,d1
	moveq	#0,d0
	move.w	d1,d0
	move.w	(fac_table,d0.l*2),d0
	bra.s	.x\@
.z\@:	moveq	#0,d0
	move.w	T_FACTEUR0(a5),d0
.x\@:
	endm
flight_length_r:
	move.l	a1,-(sp)
	move.l	(a0),d0
	bpl.s	.rx
	neg.l	d0
.rx:	move.l	4(a0),d1
	bpl.s	.ry
	neg.l	d1
.ry:	move.l	8(a0),d2
	bpl.s	.rz
	neg.l	d2
.rz:	cmp.l	d1,d0			; x > y ?
	bls.s	.yx
	cmp.l	d0,d2			; z > x ?
	bls.s	.xz
	exg	d0,d2			; (z, x, y)
	exg	d1,d2
	bra.s	.order
.xz:	exg	d1,d2			; (x, z, y)
	bra.s	.order
.yx:	cmp.l	d1,d2			; z > y ?
	bls.s	.yxz
	exg	d0,d2			; (z, x, y)
	exg	d1,d2
	bra.s	.order
.yxz:	exg	d0,d1			; (y, x, z)
.order:	move.l	a0,-(sp)
	move.l	d2,a0			; b2
	move.l	d0,a1			; m
	FACTOR_R			; facteur(m, b1)
	move.w	d0,d1
	move.l	a1,d0
	MUL16_8				; h
	move.l	d0,a1
	move.l	a0,d1
	FACTOR_R			; facteur(h, b2)
	move.w	d0,d1
	move.l	a1,d0
	MUL16_8
	move.l	(sp)+,a0
	move.l	(sp)+,a1
	rts

; a0, a1 -> vecteurs ; d0 = somme des fmul des composantes (0x273f4). Detruit d1-d7.
flight_dot:
	move.l	(a0),d0
	move.l	(a1),d1
	bsr	flight_fmul
	move.l	d0,d7
	move.l	4(a0),d0
	move.l	4(a1),d1
	bsr	flight_fmul
	add.l	d0,d7
	move.l	8(a0),d0
	move.l	8(a1),d1
	bsr	flight_fmul
	add.l	d7,d0
	rts

; a0 = a, a1 = b, a2 = sortie (peut etre a ou b) : a x b (0x2748e). Detruit d0-d7.
flight_cross:
	move.l	4(a0),d0		; x = a.y b.z - a.z b.y
	move.l	8(a1),d1
	bsr	flight_fmul
	move.l	d0,d7
	move.l	8(a0),d0
	move.l	4(a1),d1
	bsr	flight_fmul
	sub.l	d0,d7
	move.l	d7,-(sp)
	move.l	8(a0),d0		; y = a.z b.x - a.x b.z
	move.l	(a1),d1
	bsr	flight_fmul
	move.l	d0,d7
	move.l	(a0),d0
	move.l	8(a1),d1
	bsr	flight_fmul
	sub.l	d0,d7
	move.l	d7,-(sp)
	move.l	(a0),d0			; z = a.x b.y - a.y b.x
	move.l	4(a1),d1
	bsr	flight_fmul
	move.l	d0,d7
	move.l	4(a0),d0
	move.l	(a1),d1
	bsr	flight_fmul
	sub.l	d0,d7
	move.l	d7,8(a2)
	move.l	(sp)+,4(a2)
	move.l	(sp)+,(a2)
	rts

; a0 -> vecteur normalise sur place (longueur 256, 0x2754f) ; d0 = 0 si nul (inchange), 1
; sinon. Detruit d1-d7.
flight_normalise:
	bsr	flight_length
	tst.l	d0
	beq.s	.nul
	move.l	d0,d7
	moveq	#3-1,d6
	move.l	a0,-(sp)
.c:	move.l	(a0),d0
	move.l	d7,d1
	move.l	d6,-(sp)
	bsr	flight_fdiv
	move.l	(sp)+,d6
	move.l	d0,(a0)+
	dbra	d6,.c
	move.l	(sp)+,a0
	moveq	#1,d0
.nul:	rts

; d0.w = n (non signe) -> d0.w = nombre de 0 a n (0x86b6 : registre a decalage, E_RANDOM).
flight_random:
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
	move.l	E_RANDOM(a5),d4
.shot:	move.w	d1,d2
	subq.w	#1,d2
.dec:	lsl.l	#1,d4
	bcc.s	.d1
	eor.w	#$b400,d4
.d1:	dbra	d2,.dec
	move.l	d4,d2
	swap	d2
	and.l	d3,d2
	cmp.w	d0,d2
	bhi.s	.shot
	move.l	d4,E_RANDOM(a5)
	move.l	d2,d0
.f:	rts

; d0 = a, d1 = b (24.8) -> d0 = racine entiere de a^2 + b^2 (0x8cd1 : somme 64 bits, racine par
; paires de bits, reste garde 32 bits comme l'original) ; T_ROOT laissee a 0, T_ROOT_N + 1.
flight_hypot:
	movem.l	d7/a0,-(sp)
	bsr.s	.carre			; d0 -> d3:d2 = d0^2
	move.l	d2,d6
	move.l	d3,d7
	move.l	d1,d0
	bsr.s	.carre
	add.l	d6,d2
	addx.l	d7,d3			; somme : d3:d2
	clr.l	T_ROOT(a5)
	clr.l	T_ROOT+4(a5)
	addq.w	#1,T_ROOT_N(a5)
	moveq	#0,d0			; racine
	moveq	#0,d1			; reste (32 bits)
	moveq	#32-1,d4
	tst.l	d3			; paires de bits de tete nulles sautees d'un coup (ces tours ne
	bne.s	.h			;  font que decaler des zeros)
	tst.l	d2
	beq.s	.bit			; (valeur nulle)
	move.l	d2,d3
	moveq	#0,d2
	moveq	#32-1-16,d4
.h:	bfffo	d3{0:32},d5
	lsr.w	#1,d5			; paires
	beq.s	.bit
	sub.w	d5,d4
	add.w	d5,d5			; d3:d2 decale de 2 x paires
	move.l	d2,d6
	lsl.l	d5,d3
	lsl.l	d5,d2
	moveq	#32,d7
	sub.w	d5,d7
	lsr.l	d7,d6
	or.l	d6,d3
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

; d0.w = angle (degres, -360..359) -> d0.w = cosinus (256 = 1) (0x8b45) ; flight_sin : sinus (0x8ae9).
flight_cos:
	ext.l	d0
	bpl.s	.p
	add.w	#360,d0
.p:	cmp.w	#90,d0
	bge.s	.q2
	bra.s	flight_table
.q2:	cmp.w	#180,d0
	bge.s	.q3
	neg.w	d0
	add.w	#180,d0
	bra.s	flight_table_neg
.q3:	cmp.w	#270,d0
	bge.s	.q4
	sub.w	#180,d0
	bra.s	flight_table_neg
.q4:	neg.w	d0
	add.w	#360,d0
	bra.s	flight_table
flight_sin:
	ext.l	d0
	bpl.s	.p
	add.w	#360,d0
.p:	cmp.w	#90,d0
	bge.s	.q2
	neg.w	d0
	add.w	#90,d0
	bra.s	flight_table
.q2:	cmp.w	#180,d0
	bge.s	.q3
	sub.w	#90,d0
	bra.s	flight_table
.q3:	cmp.w	#270,d0
	bge.s	.q4
	neg.w	d0
	add.w	#270,d0
	bra.s	flight_table_neg
.q4:	sub.w	#270,d0
flight_table_neg:
	add.w	d0,d0
	move.w	T_COS(a5,d0.w),d0
	neg.w	d0
	ext.l	d0
	rts
flight_table:
	add.w	d0,d0
	move.w	T_COS(a5,d0.w),d0
	ext.l	d0
	rts

; d0 = x (24.8 ; mot bas utilise) -> d0.w = arc cosinus (degres, 0x8bcb) ; flight_asin : arc sinus
; (0x8ba1). |x| > 1 : |x| rendu tel quel.
flight_acos:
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
flight_asin:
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

; --- un objet : rotations, mouvement, actionneur, consigne, postcombustion -----------------------
; Tableaux par objet (i de 0 a 61 ; 61 : la camera) aux adresses de l'original.
O_POS		equ	$A9C2		; vecteurs (3 mots longs)
O_SPEED		equ	$CAE2
O_RIGHT	equ	$AEB6
O_TOP		equ	$B1B6
O_FRONT		equ	$B4B6
O_TYPE		equ	$BD1A		; mots
O_STATE		equ	$CA56
O_C364		equ	$C364
O_CLASS	equ	$BFF8
O_TIMER	equ	$C68A
O_AIMED_T	equ	$C6BE
O_AIMED_L	equ	$C378
O_AIMED_R	equ	$B8E2
O_PITCH	equ	$BF42
O_YAW		equ	$BD9A
O_ROLL	equ	$D1AC
O_FLAGS	equ	$C38C
O_VMAX		equ	$AE60
O_BB8E		equ	$BB8E
O_PILOT	equ	$C94C
O_ENERGY	equ	$BE6C		; mots longs
O_SETPOINT	equ	$B9F6
O_C458		equ	$C458		; octets
O_D1A2		equ	$D1A2
CLASSES		equ	$49DC		; fiches des classes, 0x6F octets
G_SOUND_PC	equ	$9152		; poignee du son de la postcombustion (mot long)
G_ACC		equ	$BB82		; pas d'acceleration du joueur (vecteur)

; d0.w = objet -> vo_i, et pointeurs vo_pos, vo_speed, vo_right, vo_top, vo_front ; a4 = fiche
; de la classe. Detruit d0, d1.
flight_object:
	move.w	d0,vo_i
	move.w	d0,d1
	mulu.w	#12,d1
	lea	O_POS(a5,d1.l),a4
	move.l	a4,vo_pos
	lea	O_SPEED(a5,d1.l),a4
	move.l	a4,vo_speed
	lea	O_RIGHT(a5,d1.l),a4
	move.l	a4,vo_right
	lea	O_TOP(a5,d1.l),a4
	move.l	a4,vo_top
	lea	O_FRONT(a5,d1.l),a4
	move.l	a4,vo_front
flight_record:				; a4 = fiche de la classe de vo_i
	move.w	vo_i,d0
	add.w	d0,d0
	move.w	O_CLASS(a5,d0.w),d0
	mulu.w	#$6f,d0
	lea	CLASSES(a5,d0.l),a4
	rts

; Index de l'objet courant : mot (x 2) ou mot long (x 4) dans \1.
IW	macro
	move.w	vo_i,\1
	add.w	\1,\1
	endm
IL	macro
	move.w	vo_i,\1
	add.w	\1,\1
	add.w	\1,\1
	endm

; d0.w = angle, a0 = vecteur a, a1 = vecteur b, d1.w = 0 (tangage, roulis) ou 1 (lacet) :
; a, b tournes (0x27641 / 0x277cc / 0x27957). Detruit d0-d7.
flight_rotate:
	move.w	d1,vt_yaw
	move.w	d0,-(sp)
	bsr	flight_cos
	move.l	d0,vt_c
	move.w	(sp)+,d0
	bsr	flight_sin
	move.l	d0,vt_s
	moveq	#0,d7			; (composante ; flight_fmul garde d7)
.k:	move.l	(a0,d7.w),d0		; a.c
	move.l	vt_c,d1
	bsr	flight_fmul
	move.l	d0,vt_ac
	move.l	(a1,d7.w),d0		; b.s
	move.l	vt_s,d1
	bsr	flight_fmul
	move.l	d0,vt_bs
	move.l	(a1,d7.w),d0		; b.c
	move.l	vt_c,d1
	bsr	flight_fmul
	move.l	d0,vt_bc
	move.l	(a0,d7.w),d0		; a.s
	move.l	vt_s,d1
	bsr	flight_fmul
	tst.w	vt_yaw
	bne.s	.yaw
	move.l	vt_ac,d1		; a = a.c - b.s ; b = a.s + b.c
	sub.l	vt_bs,d1
	add.l	vt_bc,d0
	bra.s	.written
.yaw:	move.l	vt_bc,d2		; a = a.c + b.s ; b = b.c - a.s
	sub.l	d0,d2
	move.l	vt_ac,d1
	add.l	vt_bs,d1
	move.l	d2,d0
.written:	move.l	d1,(a0,d7.w)
	move.l	d0,(a1,d7.w)
	addq.w	#4,d7
	cmp.w	#12,d7
	bne	.k
	rts

; Axes de l'objet courant reorthonormes (0x27c33). Detruit d0-d7, a0-a2.
flight_reorthonormalise:
	move.l	vo_top,a0		; droite = haut x avant
	move.l	vo_front,a1
	move.l	vo_right,a2
	bsr	flight_cross
	move.l	vo_front,a0		; haut = avant x droite
	move.l	vo_right,a1
	move.l	vo_top,a2
	bsr	flight_cross
	move.l	vo_right,a0
	bsr	flight_normalise
	move.l	vo_top,a0
	bsr	flight_normalise
	move.l	vo_front,a0
	bra	flight_normalise

; d0.w = objet : rotations de tangage, lacet, roulis appliquees si non nulles, chacune ramenee de
; 1 vers 0 (0x2b155).
flight_rotations:
	bsr	flight_object
	lea	rot_axes(pc),a3
.axis:	moveq	#0,d2
	move.w	(a3)+,d2		; tableau de la vitesse
	beq.s	.over
	IW	d3
	add.w	d3,d2			; (adresse >= 0x8000 : index long)
	move.w	(a5,d2.l),d0
	beq.s	.next
	move.l	d2,-(sp)
	move.w	(a3)+,d3
	move.l	(a3)+,a0
	move.l	(a0),a0			; vecteur a
	move.l	(a3)+,a1
	move.l	(a1),a1			; vecteur b
	move.w	d3,d1
	move.l	a3,-(sp)
	bsr	flight_rotate
	bsr	flight_reorthonormalise
	move.l	(sp)+,a3
	move.l	(sp)+,d2
	move.w	(a5,d2.l),d0		; ramenee de 1 vers 0
	bpl.s	.pos
	addq.w	#1,d0
	bra.s	.scr
.pos:	subq.w	#1,d0
.scr:	move.w	d0,(a5,d2.l)
	bra.s	.axis
.next:	lea	10(a3),a3
	bra.s	.axis
.over:	rts
rot_axes:
	dc.w	O_PITCH,0
	dc.l	vo_top,vo_front
	dc.w	O_YAW,1
	dc.l	vo_right,vo_front
	dc.w	O_ROLL,0
	dc.l	vo_right,vo_top
	dc.w	0

; Objet courant : d0 = acceleration de la classe (+0x1C), + un tiers pour les objets 0-9 dont
; l'octet D1A2 depasse 8 (0x26bda). Detruit d1.
flight_acceleration:
	move.l	$1c(a4),d0
	move.w	vo_i,d1
	cmp.w	#10,d1
	bge.s	.f
	cmp.b	#8,O_D1A2(a5,d1.w)
	ble.s	.f
	move.l	d0,d1
	divs.l	#3,d1
	add.l	d1,d0
.f:	rts

; d0 = delta : consigne += delta, bornee par la vitesse maximale << 8 puis par 0 (0x2d09b).
flight_setpoint:
	IL	d1
	add.l	O_SETPOINT(a5,d1.w),d0
	IW	d2
	move.w	O_VMAX(a5,d2.w),d2
	ext.l	d2
	lsl.l	#8,d2
	cmp.l	d2,d0
	ble.s	.m
	move.l	d2,d0
.m:	tst.l	d0
	bpl.s	.p
	moveq	#0,d0
.p:	move.l	d0,O_SETPOINT(a5,d1.w)
	rts

; d0 = vitesse voulue : consigne vers elle d'au plus l'acceleration (x 2 si drapeau 1) (0x2d124).
flight_setpoint_to:
	IL	d1
	sub.l	O_SETPOINT(a5,d1.w),d0	; d
	move.l	d0,-(sp)
	bsr	flight_acceleration	; a
	IW	d1
	btst	#0,O_FLAGS+1(a5,d1.w)
	beq.s	.d
	add.l	d0,d0
.d:	move.l	(sp)+,d1
	move.w	d1,d2			; |mot bas de d|, 16 bits
	bpl.s	.abs
	neg.w	d2
.abs:	ext.l	d2
	cmp.l	d0,d2
	ble.s	.ok
	move.l	d0,d2			; d = fmul(signe(d), a)
	moveq	#0,d0
	tst.l	d1
	beq.s	.sg
	move.l	#256,d0
	tst.l	d1
	bpl.s	.sg
	neg.l	d0
.sg:	move.l	d2,d1
	bsr	flight_fmul
	move.l	d0,d1
.ok:	move.l	d1,d0
	bra	flight_setpoint

; d0.w = etat s : 0x4588f (etat < 7 ou < s -> s ; 8 avec drapeau 1 -> -1).
flight_state:
	IW	d1
	move.w	O_STATE(a5,d1.w),d2
	cmp.w	#7,d2
	blt.s	.e
	cmp.w	d0,d2
	bge.s	.v
.e:	move.w	d0,O_STATE(a5,d1.w)
.v:	cmp.w	#8,O_STATE(a5,d1.w)
	bne.s	.f
	btst	#0,O_FLAGS+1(a5,d1.w)
	beq.s	.f
	move.w	#-1,O_STATE(a5,d1.w)
.f:	rts

; d0.w = objet, d1.w = n : postcombustion (0x2f80d) : si |vitesse| < 5 x vitesse de la classe
; (+0x14, + un tiers si octet D1A2 > 8), etat 1 et minuteur n (0 si l'etat n'est pas 1).
flight_afterburner:
	move.w	d1,-(sp)
	bsr	flight_object
	move.l	vo_speed,a0
	bsr	flight_length
	move.l	d0,d7			; |vitesse|
	move.w	$14(a4),d0
	move.w	vo_i,d1
	cmp.w	#10,d1
	bge.s	.v
	cmp.b	#8,O_D1A2(a5,d1.w)
	ble.s	.v
	move.w	d0,d1
	ext.l	d1
	divs.w	#3,d1
	add.w	d1,d0
.v:	ext.l	d0
	lsl.l	#8,d0
	move.l	d0,d1
	add.l	d0,d0
	add.l	d0,d0
	add.l	d1,d0			; seuil = 5 x (v << 8)
	move.w	(sp)+,d1
	cmp.l	d0,d7
	bcc.s	.f
	move.w	d1,-(sp)
	moveq	#1,d0
	bsr	flight_state
	move.w	(sp)+,d1
	IW	d2
	cmp.w	#1,O_STATE(a5,d2.w)
	beq.s	.m
	moveq	#0,d1
.m:	move.w	d1,O_TIMER(a5,d2.w)
.f:	rts

; d0.w = objet : vitesse puis position (0x2b1e0) : etats 5 (derive) et 6 (freinage) ; vaisseaux
; (type >= 11, etat < 5, C364 != 1) : vitesse visee (postcombustion, etat 3, consigne), pas
; d'acceleration borne ; pour tout objet, position += vitesse.
flight_motion:
	bsr	flight_object
	IW	d0
	cmp.w	#11,O_TYPE(a5,d0.w)
	blt	.pos
	move.w	O_STATE(a5,d0.w),d1
	cmp.w	#5,d1
	bne.s	.e6
	move.w	vo_i,d1			; etat 5 : derive, fin une fois sur 10
	clr.b	O_C458(a5,d1.w)
	moveq	#100,d0
	bsr	flight_random
	cmp.w	#10,d0
	bge.s	.vais
	moveq	#-1,d0
	bsr	flight_state
	bra.s	.vais
.e6:	cmp.w	#6,d1
	bne.s	.vais
	moveq	#0,d0			; etat 6 : freinage
	bsr	flight_setpoint_to
	move.l	vo_speed,a0
	bsr	flight_normalise
	IL	d1
	move.l	O_SETPOINT(a5,d1.w),vm_k
	move.l	vo_speed,a0
	moveq	#3-1,d7
.f6:	move.l	(a0),d0
	move.l	vm_k,d1
	bsr	flight_fmul
	move.l	d0,(a0)+
	dbra	d7,.f6
	tst.l	vm_k
	bne.s	.vais
	moveq	#-1,d0
	bsr	flight_state
.vais:	IW	d0			; vaisseau en vol ?
	clr.l	vm_acc
	clr.l	vm_acc+4
	clr.l	vm_acc+8
	cmp.w	#11,O_TYPE(a5,d0.w)
	blt	.pos
	move.w	O_STATE(a5,d0.w),d1
	move.w	d1,vm_etat0
	cmp.w	#5,d1
	bge	.pos
	cmp.w	#1,O_C364(a5,d0.w)
	beq	.pos
	cmp.w	#1,d1			; etats 1 (postcombustion), 3
	beq.s	.e13
	cmp.w	#3,d1
	bne.s	.cons
.e13:	subq.w	#1,O_TIMER(a5,d0.w)
	bne.s	.e13b
	move.w	#-1,O_STATE(a5,d0.w)
	bra.s	.cons
.e13b:	IL	d2
	cmp.w	#1,d1
	bne.s	.e3
	move.w	$14(a4),d1		; visee = avant x ((v x 2 + 0x28) << 8)
	add.w	d1,d1
	add.w	#$28,d1
	ext.l	d1
	lsl.l	#8,d1
	sub.l	#200,O_ENERGY(a5,d2.w)
	move.w	vo_i,d3
	move.b	#3,O_C458(a5,d3.w)
	bra.s	.aim
.e3:	sub.l	#140,O_ENERGY(a5,d2.w)
	clr.l	vm_d			; visee nulle
	clr.l	vm_d+4
	clr.l	vm_d+8
	bra.s	.gap
.cons:	IL	d2
	move.l	O_SETPOINT(a5,d2.w),d1
.aim:	move.l	d1,vm_k
	move.l	vo_front,a0
	lea	vm_d,a1
	moveq	#3-1,d7
.v:	move.l	(a0)+,d0
	move.l	vm_k,d1
	bsr	flight_fmul
	move.l	d0,(a1)+
	dbra	d7,.v
.gap:	lea	vm_d,a0			; d = visee - vitesse
	move.l	vo_speed,a1
	moveq	#3-1,d6
.e:	move.l	(a1)+,d0
	sub.l	d0,(a0)+
	dbra	d6,.e
	lea	vm_d,a0
	bsr	flight_length
	move.l	d0,vm_n
	ble	.ajout			; (|d| <= 0, signe)
	bsr	flight_acceleration
	IW	d1
	btst	#0,O_FLAGS+1(a5,d1.w)
	beq.s	.a1
	cmp.l	#$500,d0
	bge.s	.a1
	move.l	#$500,d0
.a1:	move.w	O_STATE(a5,d1.w),d2
	cmp.w	#1,d2
	beq.s	.a2
	cmp.w	#3,d2
	bne.s	.a3
.a2:	add.l	d0,d0
.a3:	move.l	d0,vm_a
	lea	vm_d,a0			; cos = (d . avant) / |d|
	move.l	vo_front,a1
	bsr	flight_dot
	move.l	vm_n,d1
	bsr	flight_fdiv
	add.l	#$200,d0
	move.l	d0,d1
	move.l	vm_a,d0
	bsr	flight_fmul
	lsr.l	#1,d0
	move.l	vm_n,d1
	bsr	flight_fdiv
	cmp.l	#$100,d0
	ble.s	.r
	move.l	#$100,d0
.r:	move.l	d0,vm_k
	lea	vm_d,a0
	lea	vm_acc,a1
	moveq	#3-1,d7
.acc:	move.l	(a0)+,d0
	move.l	vm_k,d1
	bsr	flight_fmul
	move.l	d0,(a1)+
	dbra	d7,.acc
	IW	d1
	cmp.w	#1,O_STATE(a5,d1.w)
	beq.s	.ajout
	move.w	vo_i,d1
	move.b	#2,O_C458(a5,d1.w)
.ajout:	lea	vm_acc,a0		; vitesse += acc
	move.l	vo_speed,a1
	moveq	#3-1,d6
.aj:	move.l	(a0)+,d0
	add.l	d0,(a1)+
	dbra	d6,.aj
	cmp.w	#1,vm_etat0		; fin de la postcombustion : son arrete
	bne.s	.player
	IW	d1
	cmp.w	#-1,O_STATE(a5,d1.w)
	bne.s	.player
	clr.l	G_SOUND_PC(a5)
.player:
	tst.w	vo_i			; joueur : pas d'acceleration garde
	bne.s	.pos
	movem.l	vm_acc,d0-d2
	movem.l	d0-d2,G_ACC(a5)
.pos:	IW	d0			; position += vitesse (type > 3)
	cmp.w	#3,O_TYPE(a5,d0.w)
	ble.s	.f
	move.l	vo_speed,a0
	move.l	vo_pos,a1
	moveq	#3-1,d6
.p:	move.l	(a0)+,d0
	add.l	d0,(a1)+
	dbra	d6,.p
.f:	rts

; d0.w = vitesse, d1.w = angle vise, d2.w = effort, d3.w = maximum -> d0.w, d1.w (0x2cdd0).
flight_servo:
	tst.w	d2
	beq	.aimed
	cmp.w	#180,d1
	ble.s	.a
	sub.w	#360,d1
.a:	cmp.w	#-180,d1
	bge.s	.b
	add.w	#360,d1
.b:	move.w	d0,d4			; pas = max(|vitesse - vise| x maximum / effort, 1)
	sub.w	d1,d4
	bpl.s	.c
	neg.w	d4
.c:	muls.w	d3,d4
	ext.l	d4			; (produit garde 16 bits)
	divs.w	d2,d4
	ext.l	d4
	cmp.l	#1,d4
	bge.s	.d
	moveq	#1,d4
.d:	cmp.w	d0,d1			; deja egale et |vitesse| <= pas : rien
	bne.s	.e
	move.w	d0,d5
	ext.l	d5
	bpl.s	.d1
	neg.l	d5
.d1:	cmp.l	d4,d5
	ble.s	.aimed
.e:	move.w	d4,d5
	neg.w	d5			; -pas
	tst.w	d1
	ble.s	.neg
	move.w	d1,d6			; min(vise, pas) - vitesse, borne a [-pas, pas]
	cmp.w	d4,d6
	ble.s	.p1
	move.w	d4,d6
.p1:	sub.w	d0,d6
	cmp.w	d4,d6
	ble.s	.p2
	move.w	d4,d6
.p2:	cmp.w	d5,d6
	bge.s	.ajd
	move.w	d5,d6
	bra.s	.ajd
.neg:	move.w	d1,d6			; max(vise, -pas) - vitesse, borne a [-pas, pas]
	cmp.w	d5,d6
	bge.s	.n1
	move.w	d5,d6
.n1:	sub.w	d0,d6
	cmp.w	d5,d6
	bge.s	.n2
	move.w	d5,d6
.n2:	cmp.w	d4,d6
	ble.s	.ajd
	move.w	d4,d6
.ajd:	add.w	d6,d0
.aimed:	tst.w	d1			; l'angle restant diminue sans changer de signe
	beq.s	.f
	bmi.s	.vn
	sub.w	d0,d1
	bpl.s	.f
	moveq	#0,d1
	rts
.vn:	sub.w	d0,d1
	ble.s	.f
	moveq	#0,d1
.f:	rts

; d0.w = objet : actionneur de l'IA (0x2ceb6) : etat 8 (ebranle) ; sinon effort = somme des
; |vitesse - angle vise|, chaque axe asservi (maxima de la classe +0x22, +0x20, +0x24).
flight_actuator:
	bsr	flight_object
	IW	d0
	cmp.w	#8,O_STATE(a5,d0.w)
	bne.s	.act
	btst	#0,O_FLAGS+1(a5,d0.w)
	beq.s	.ebr
	moveq	#-1,d0
	bsr	flight_state
	bra.s	.act
.ebr:	cmp.w	#-1,O_BB8E(a5,d0.w)
	bne.s	.f
	moveq	#7,d0			; 0x46036 : tenue du pilote > hasard(min(8, 7))
	bsr	flight_random
	move.w	d0,d2
	bsr	flight_hold
	cmp.w	d2,d0
	ble.s	.f
	IW	d0
	move.w	#-1,O_STATE(a5,d0.w)
.f:	rts
.act:	IW	d3			; effort
	moveq	#0,d2
	lea	act_axes(pc),a3
.ef:	moveq	#0,d0
	move.w	(a3),d0
	beq.s	.efok
	add.w	d3,d0			; (adresse >= 0x8000 : index long)
	move.w	(a5,d0.l),d4
	moveq	#0,d0
	move.w	2(a3),d0
	add.w	d3,d0
	sub.w	(a5,d0.l),d4
	bpl.s	.ef1
	neg.w	d4
.ef1:	add.w	d4,d2
	addq.l	#6,a3
	bra.s	.ef
.efok:	move.w	d2,vm_effort
	lea	act_axes(pc),a3
.ax:	moveq	#0,d6
	move.w	(a3),d6
	beq.s	.f
	IW	d3
	add.w	d3,d6
	moveq	#0,d7
	move.w	2(a3),d7
	add.w	d3,d7
	move.w	(a5,d6.l),d0
	move.w	(a5,d7.l),d1
	move.w	vm_effort,d2
	move.w	4(a3),d3
	move.w	(a4,d3.w),d3
	movem.l	d6-d7/a3,-(sp)
	bsr	flight_servo
	movem.l	(sp)+,d6-d7/a3
	move.w	d0,(a5,d6.l)
	move.w	d1,(a5,d7.l)
	addq.l	#6,a3
	bra.s	.ax
act_axes:
	dc.w	O_PITCH,O_AIMED_T,$22
	dc.w	O_YAW,O_AIMED_L,$20
	dc.w	O_ROLL,O_AIMED_R,$24
	dc.w	0

; Objet courant : d0.w = tenue du pilote face aux chocs (0x45fcd). Garde d2.
flight_hold:
	IW	d0
	move.w	O_PILOT(a5,d0.w),d0
	cmp.w	#4,d0
	bgt.s	.a
	cmp.w	#2,d0
	bge.s	.f
	moveq	#2,d0
	rts
.a:	cmp.w	#13,d0
	bne.s	.b
	moveq	#5,d0
	rts
.b:	cmp.w	#14,d0
	bge.s	.c
	subq.w	#5,d0
	asr.w	#1,d0
	addq.w	#4,d0
	rts
.c:	sub.w	#10,d0
.f:	rts

	section	bss
flight_fast:	ds.b	1		; 1 : mulu.l / divu.l 64 bits (68030, 68040 ; pas le 68060)
fac_ready:	ds.b	1		; 1 : fac_table remplie (flight_factors_ready)
	even
fac_table:	ds.w	$10000		; facteur de chaque quotient (flight_factor)
	even
vo_i:		ds.w	1
vo_pos:		ds.l	1
vo_speed:		ds.l	1
vo_right:	ds.l	1
vo_top:	ds.l	1
vo_front:	ds.l	1
vt_c:		ds.l	1
vt_s:		ds.l	1
vt_ac:		ds.l	1
vt_bs:		ds.l	1
vt_bc:		ds.l	1
vt_yaw:	ds.w	1
vm_d:		ds.l	3
vm_acc:		ds.l	3
vm_n:		ds.l	1
vm_a:		ds.l	1
vm_etat0:	ds.w	1
vm_effort:	ds.w	1
vm_k:		ds.l	1
	section	text
