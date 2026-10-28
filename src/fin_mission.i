; fin_mission.i - fin d'une mission de la campagne (0x40514 : 0x3f63c avant le debriefing, 0x40143 et
; 0x40301 apres ; modele : mission.F_3f63c, F_40143, F_40301)
; Liberation (vue, decor, asteroides, objets, images), fiches du joueur et des ailiers (missions,
; victoires, paliers), bilan de la mission (points, mission ou serie suivante, medaille). Les scenes
; qui suivent : debriefing du commandant (briefing.i), funerailles d'un ailier (funerailles.i) ;
; ceremonies, retour au bar : a faire.

	section	text

; Fin de la mission (0x3f63c, si 2E12) : tampon de la vue, decor (9F46, objets 2E08), asteroides
; (0x487be), objets 0 a 63 (0x286e6), images des listes 2CDA / 2D22, escorte 3, pointeurs d'images des
; classes remis.
F_3f63c:
	tst.w	$2e12(a5)
	beq	.f
	ENTREE
	clr.w	$2e12(a5)
	move.l	#$5363,d0
	bsr	appel_affichage
	clr.w	$c2(a5)
	clr.l	$9f46(a5)		; (0x3ef82 : 0x70c4)
	moveq	#0,d4
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	$2e08(a5,d0.w),d5
	cmp.w	#-1,d5
	beq.s	.d1
	move.w	#-1,$2e08(a5,d0.w)
	OLS	$c754,d5,#0,d0		; (0x3eeb7 : image rendue, fin de l'objet)
	move.w	d5,d0
	bsr	F_286e6
.d1:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.d
	bsr	F_487be
	moveq	#0,d4
.o:	move.w	d4,d0
	bsr	F_286e6
	addq.w	#1,d4
	cmp.w	#$40,d4
	blt.s	.o
	lea	$2cda(a5),a0		; (0x3f66b)
	bsr	F_3e946
	lea	$2d22(a5),a0
	bsr	F_3e946
	moveq	#3,d0
	bsr	f_30afb
	moveq	#0,d0
	move.l	d0,$5667(a5)
	move.l	d0,$57b4(a5)
	move.l	d0,$5745(a5)
	move.l	d0,$5618(a5)
	move.l	d0,$5765(a5)
	move.l	d0,$56f6(a5)
	move.l	$5ea4(a5),d0
	move.l	d0,$5e35(a5)
	move.l	d0,$5dc6(a5)
	move.l	d0,$5c79(a5)
	move.l	d0,$5c0a(a5)
	move.l	$5ce8(a5),$5d57(a5)
	SORTIE
.f:	rts

; d0.w = p, d1.w = n, d2.w = k : fiche du pilote p (98CA + 2 p) : missions + n, victoires + k (0x40120).
F_40120:
	add.w	d0,d0
	moveq	#0,d3
	move.w	$98ca(a5,d0.w),d3
	add.w	d1,$20(a5,d3.l)
	add.w	d2,$22(a5,d3.l)
	rts

; Fiches (0x40143) : joueur (C240) : seuils de victoires 5 (C250) et 25 (C251), classe pilotee (C24C),
; missions (1, 5, 10, 15 : C24B, C252 a C254), victoires (+ 9E12 ; palier de 5 -> C27C + 1) ; ailiers
; 0-7 : celui de la mission (662C, D1A2) une mission et 9E16 victoires, les autres vivants (C260) :
; tirage 0 a 2 missions (0 : rien), victoires 0 a 9E12.
F_40143:
	ENTREE
	moveq	#0,d6
	move.w	$c240(a5),d6		; fiche du joueur
	lea	(a5,d6.l),a2
	move.w	$22(a2),d4		; victoires
	move.w	$9e12(a5),d5		; de la mission
	move.w	d4,d0
	add.w	d5,d0
	cmp.w	#5,d4
	bge.s	.v2
	cmp.w	#5,d0
	blt.s	.v2
	move.b	#1,$c250(a5)
	bra.s	.v3
.v2:	cmp.w	#$19,d4
	bge.s	.v3
	cmp.w	#$19,d0
	blt.s	.v3
	move.b	#1,$c251(a5)
.v3:	move.w	$c242(a5),d0
	tst.b	$c24c(a5,d0.w)
	bne.s	.c
	move.b	#1,$c24c(a5,d0.w)
.c:	ext.l	d4
	divs	#5,d4			; (paliers de 5)
	addq.w	#1,$20(a2)
	move.w	$20(a2),d0
	cmp.w	#1,d0
	bne.s	.m5
	move.b	#1,$c24b(a5)
	move.b	#1,$c252(a5)
	bra.s	.m
.m5:	cmp.w	#5,d0
	bne.s	.m10
	move.b	#1,$c252(a5)
	bra.s	.m
.m10:	cmp.w	#10,d0
	bne.s	.m15
	move.b	#1,$c253(a5)
	bra.s	.m
.m15:	cmp.w	#15,d0
	bne.s	.m
	move.b	#1,$c254(a5)
.m:	add.w	d5,$22(a2)
	move.w	$22(a2),d0
	ext.l	d0
	divs	#5,d0
	cmp.w	d4,d0
	ble.s	.a
	addq.w	#1,$c27c(a5)
.a:	moveq	#0,d7			; ailiers
.al:	move.w	$662c(a5),d0
	cmp.w	#-1,d0
	beq.s	.a2
	move.b	$d1a2(a5,d0.w),d0
	ext.w	d0
	cmp.w	d7,d0
	bne.s	.a2
	move.w	d7,d0
	moveq	#1,d1
	move.w	$9e16(a5),d2
	bsr	F_40120
	bra.s	.a4
.a2:	move.w	d7,d0
	add.w	d0,d0
	tst.w	$c260(a5,d0.w)
	bne.s	.a4
	moveq	#2,d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d4			; missions
	moveq	#0,d2
	tst.w	d4
	beq.s	.a3
	move.w	$9e12(a5),d0
	moveq	#0,d1
	bsr	F_ae23
	move.w	d0,d2
.a3:	move.w	d7,d0
	move.w	d4,d1
	bsr	F_40120
.a4:	addq.w	#1,d7
	cmp.w	#8,d7
	blt.s	.al
	SORTIE

; 0x406e0 : serie et mission suivantes gardees, celles de la mission (fm_a, fm_b) remises ; sans
; ejection (2FFE), promotion (0x406fa) -> d0 = 1 : le debriefing du commandant suit, 0 sinon.
fm_avant_debrief:
	move.b	$c256(a5),fm_ns
	move.b	$c255(a5),fm_nm
	move.b	fm_a,$c256(a5)
	move.b	fm_b,$c255(a5)
	moveq	#0,d0
	tst.w	$2ffe(a5)
	bne.s	.f
	ENTREE
	moveq	#5,d0			; (tirage 0 a 5 ; C27C + tirage > 7 : promotion possible)
	moveq	#0,d1
	bsr	F_ae23
	add.w	$c27c(a5),d0
	cmp.w	#7,d0
	bls.s	.p
	clr.w	$c27c(a5)
	moveq	#0,d1
	move.w	$c240(a5),d1
	move.w	$1e(a5,d1.l),d1		; grade
	moveq	#0,d0
	tst.w	$9d90(a5)
	bne.s	.p1
	cmp.w	#3,d1
	blt.s	.p2
	bra.s	.p3
.p1:	ble.s	.p3
	cmp.w	#4,d1
	bge.s	.p3
.p2:	moveq	#1,d0
.p3:	move.w	d0,$2ffc(a5)
	tst.w	$2ffa(a5)
	bne.s	.p4
	tst.w	d0
	beq.s	.p5
.p4:	moveq	#1,d0
.p5:	move.w	d0,$2ffa(a5)
.p:	moveq	#1,d0
	SORTIE
.f:	rts

; d0.w = debriefing joue : promu (2FFC) -> grade + 1. (Puis les scenes qui suivent, la serie et la
; mission de celle qui vient de finir : funerailles d'un ailier... ; enfin fm_suivante.)
fm_apres_debrief:
	tst.w	d0
	beq.s	.r
	tst.w	$2ffc(a5)
	beq.s	.r
	moveq	#0,d1
	move.w	$c240(a5),d1
	addq.w	#1,$1e(a5,d1.l)
.r:	rts

; 0x4082a : serie et mission suivantes remises.
fm_suivante:
	move.b	fm_ns,$c256(a5)
	move.b	fm_nm,$c255(a5)
	rts

; -> a0 = fiche de la mission courante (9A88 + 0x5A (serie - 1) + 0x14 mission + 0xA)
fm_fiche:
	move.b	$c256(a5),d0
	ext.w	d0
	subq.w	#1,d0
	muls	#$5a,d0
	move.b	$c255(a5),d1
	ext.w	d1
	muls	#$14,d1
	add.w	d1,d0
	add.w	#$a,d0
	add.w	$9a88(a5),d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a0
	rts

; -> d0.w = points possibles de la mission (0x4026e : 16 objectifs, octets +4) ; d1.w = points des
; objectifs remplis (0x402af : 0x227ac, D25E + 0x19 i, bit 1).
fm_points:
	movem.l	d2-d4,-(sp)
	bsr	fm_fiche
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2			; i
	lea	$d25e(a5),a1
.l:	move.b	4(a0,d2.w),d3
	ext.w	d3
	add.w	d3,d0
	btst	#1,(a1)
	beq.s	.n
	add.w	d3,d1
.n:	lea	$19(a1),a1
	addq.w	#1,d2
	cmp.w	#$10,d2
	blt.s	.l
	movem.l	(sp)+,d2-d4
	rts

; Bilan (0x40301) : date (12E6) ; points (tous -> C27C + 1) cumules (C280) ; mission suivante (C255) ;
; fin de la serie : serie et classe suivantes selon les points (fiche de la serie : +2 missions, +3
; seuil, +5 cinematique 3008, +6/+7 si atteint, +8/+9 sinon ; 300A), series faites (C258, C257),
; changement de chasseur (3000, 2FFA) ; medaille (3006) : seuil de la mission (+2), 9D94.
F_40301:
	ENTREE
	moveq	#0,d0
	move.w	$9558(a5),d0
	move.l	(a5,d0.l),$12e6(a5)	; (date : deux mots)
	move.b	$c256(a5),d0		; fiche de la serie
	ext.w	d0
	subq.w	#1,d0
	muls	#$5a,d0
	add.w	$9a88(a5),d0
	and.l	#$ffff,d0
	lea	(a5,d0.l),a2
	bsr	fm_fiche
	move.l	a0,a3			; fiche de la mission
	bsr	fm_points
	cmp.w	d0,d1
	bne.s	.p
	addq.w	#1,$c27c(a5)
.p:	add.w	d1,$c280(a5)
	addq.b	#1,$c255(a5)
	move.b	$c255(a5),d0
	cmp.b	2(a2),d0
	blt	.md
	move.w	$c242(a5),$3002(a5)	; fin de la serie
	move.b	5(a2),d0
	ext.w	d0
	move.w	d0,$3008(a5)
	move.b	$c257(a5),d0
	ext.w	d0
	move.b	$c256(a5),$c258(a5,d0.w)
	addq.b	#1,$c257(a5)
	move.w	3(a2),d0
	cmp.w	$c280(a5),d0
	bgt.s	.e
	move.b	6(a2),$c256(a5)
	move.b	7(a2),d0
	ext.w	d0
	move.w	d0,$c242(a5)
	clr.w	$300a(a5)
	bra.s	.e2
.e:	move.b	8(a2),$c256(a5)
	move.b	9(a2),d0
	ext.w	d0
	move.w	d0,$c242(a5)
	move.w	#1,$300a(a5)
.e2:	move.w	$3002(a5),d0
	cmp.w	$c242(a5),d0
	beq.s	.e3
	move.w	#1,$3000(a5)
	move.w	#1,$2ffa(a5)
.e3:	clr.w	$c280(a5)
	clr.b	$c255(a5)
	move.b	$c256(a5),d0		; (fiche de la nouvelle serie, sans - 1)
	ext.w	d0
	muls	#$5a,d0
	add.w	$9a88(a5),d0
	and.l	#$ffff,d0
	move.b	5(a5,d0.l),d0
	ext.w	d0
	cmp.w	$3008(a5),d0
	bne.s	.md
	cmp.w	#$40,$3008(a5)
	bge.s	.md
	move.w	#-1,$3008(a5)
.md:	tst.w	$9e42(a5)		; medaille
	beq.s	.m2
	move.w	$c27e(a5),d0
	sub.w	#$f,d0
	bpl.s	.m1
	moveq	#0,d0
.m1:	move.w	d0,$9d94(a5)
.m2:	move.w	2(a3),d0
	cmp.w	$9d94(a5),d0
	bgt.s	.f
	cmp.w	#-1,$3006(a5)
	bne.s	.f
	moveq	#0,d0
	move.w	$9558(a5),d0
	move.l	(a5,d0.l),$12e6(a5)
	move.w	(a3),$3006(a5)
.f:	SORTIE

	section	bss
fm_a:	ds.b	1			; serie et mission jouees (avant 0x40301)
fm_b:	ds.b	1
fm_ns:	ds.b	1			; serie et mission suivantes (gardees pendant le debriefing)
fm_nm:	ds.b	1
	section	text
