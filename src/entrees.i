; entrees.i - module d'entrees du vol sur le Falcon : crochet_entree de boucle.i, a la maniere du
; module 0xcfc de l'original (desassemble : docs/analyse.md, "Module d'entrees"), avec le clavier
; et la souris d'ikbd.i. A inclure apres ikbd.i et boucle.i.
;
; File d'evenements (8 mots : classe, code, ecart y, temps (mot bas, mot haut), boutons, x, y),
; refaite a chaque pas par ENT_PEEK (0xcfc:0x7d0, drapeaux 0xff) :
; - une classe 3 par touche enfoncee (code PC, du plus grand au plus petit), sauf Ctrl et Alt ;
; - boutons de la souris changes (0xe5a1) : classe 2 (appui) ou 1 (relachement), code 1 gauche,
;   2 droit ; position notee, alors pas de deplacement ce pas-ci ;
; - souris deplacee : classe 13, code = ecart x, ecart y ;
; puis le premier evenement est retire (ENT_POLL), et remis en fin de file par ENT_D8D.
; Boutons (mot 5) : bit 0 un bouton, bits 1-3 gauche, droit, milieu ; bit 4 double clic (deux
; appuis en moins de [84C0] tops). Temps : tops a 60 Hz (horloge50 x 6 / 5). Joystick (classe 6,
; rappels de 0xcfc) : pas encore.

ENT_FILE	equ	32		; evenements de la file (16 octets)

ent_crochet:
	cmp.w	#ENT_CLAVIER,d0
	bne.s	.p
	moveq	#0,d0			; Ctrl, Alt, Maj (0 / 1)
	tst.b	touches+$1d
	sne	d0
	and.b	#1,d0
	move.b	d0,(a0)
	tst.b	touches+$38
	sne	d0
	and.b	#1,d0
	move.b	d0,1(a0)
	tst.b	touches+$2a
	sne	d0
	tst.b	touches+$36
	sne	d1
	or.b	d1,d0
	and.b	#1,d0
	move.b	d0,2(a0)
	moveq	#0,d0
	rts
.p:	cmp.w	#ENT_PEEK,d0
	bne.s	.q
	bsr	ent_refaire
	bra	ent_retirer
.q:	cmp.w	#ENT_POLL,d0
	beq	ent_retirer
	cmp.w	#ENT_ETAT,d0
	beq	ent_etat
	cmp.w	#ENT_D8D,d0
	bne.s	.c
	move.w	(a0),d0			; evenement du peek, remis en fin de file
	move.w	2(a0),d1
	move.w	4(a0),d2
	bra	ent_poster
.c:	cmp.w	#ENT_CURSEUR,d0
	bne.s	.f
	move.w	d1,ent_x		; (curseur replace : la souris y est, sans evenement)
	move.w	d2,ent_y
.f:	moveq	#0,d0
	rts

; File refaite (0xcfc:0x7d0) : touches, boutons, deplacement.
ent_refaire:
	movem.l	d3-d4/a0/a2,-(sp)
	bsr	horloge50		; temps (tops a 60 Hz)
	mulu.l	#6,d0
	divu.l	#5,d0
	move.l	d0,ent_temps
	clr.w	ent_n
	clr.w	ent_tete
	clr.w	ent_queue
	move.w	ent_btn,ent_hist
	moveq	#$7f,d3			; touches : codes PC de $7f a 1
	lea	pc_atari,a2
.t:	cmp.w	#$1d,d3			; (Ctrl, Alt : pas d'evenement)
	beq.s	.ts
	cmp.w	#$38,d3
	beq.s	.ts
	moveq	#0,d4
	cmp.w	#$54,d3			; touche Atari de meme code (jusqu'a $53)
	bcc.s	.t2
	lea	touches,a0
	move.b	(a0,d3.w),d4
.t2:	moveq	#0,d0
	move.b	(a2,d3.w),d0		; autre touche Atari (pave numerique...)
	beq.s	.t3
	lea	touches,a0
	or.b	(a0,d0.w),d4
.t3:	tst.b	d4
	beq.s	.ts
	moveq	#3,d0
	move.w	d3,d1
	moveq	#0,d2
	bsr	ent_poster
.ts:	subq.w	#1,d3
	bne.s	.t
	move.w	sr,-(sp)		; souris : deplacement cumule par ikbd.i
	or.w	#$0700,sr
	move.w	souris_dx,d0
	move.w	souris_dy,d1
	clr.l	souris_dx
	move.b	souris_boutons,d4	; (bit 0 gauche, bit 1 droit)
	move.w	(sp)+,sr
	add.w	ent_x,d0
	bpl.s	.x0
	moveq	#0,d0
.x0:	cmp.w	#319,d0
	ble.s	.x1
	move.w	#319,d0
.x1:	move.w	d0,ent_x
	add.w	ent_y,d1
	bpl.s	.y0
	moveq	#0,d1
.y0:	cmp.w	#199,d1
	ble.s	.y1
	move.w	#199,d1
.y1:	move.w	d1,ent_y
	moveq	#0,d0			; boutons (0xe5a1) : bits 1-3, bit 0 si l'un d'eux
	move.b	d4,d0
	add.b	d0,d0
	beq.s	.b0
	or.b	#1,d0
.b0:	and.w	#$fff0,ent_btn
	or.w	d0,ent_btn
	move.b	ent_btn_av,d3		; boutons changes -> classe 2 / 1 par bouton
	move.b	d4,ent_btn_av
	eor.b	d4,d3
	beq.s	.dep
	move.w	ent_x,ent_px		; (position notee : pas de deplacement)
	move.w	ent_y,ent_py
	moveq	#1,d1			; code : bouton 1, 2
.b:	lsr.b	#1,d3
	bcc.s	.bs
	moveq	#1,d0			; relachement
	btst	#0,d4
	beq.s	.b1
	moveq	#2,d0			; appui
.b1:	moveq	#0,d2
	move.l	d1,-(sp)
	bsr	ent_poster
	move.l	(sp)+,d1
.bs:	lsr.b	#1,d4
	addq.w	#1,d1
	cmp.w	#3,d1
	bne.s	.b
.dep:	move.w	ent_x,d1		; deplacement : classe 13 (code = ecart x, ecart y)
	sub.w	ent_px,d1
	move.w	ent_y,d2
	sub.w	ent_py,d2
	move.w	d1,d0
	or.w	d2,d0
	beq.s	.f
	move.w	ent_x,ent_px
	move.w	ent_y,ent_py
	moveq	#13,d0
	bsr	ent_poster
.f:	movem.l	(sp)+,d3-d4/a0/a2
	rts

; Evenement poste (0xe456) : d0 = classe, d1 = code, d2 = ecart y.
ent_poster:
	movem.l	d3/a1,-(sp)
	cmp.w	#3,d0
	bge.s	.c3
	and.w	#$ffe0,ent_hist		; boutons : appui (2) ou relachement (1) du bouton d1
	and.w	#$f,ent_btn
	move.w	d1,d3
	add.w	d3,d3
	cmp.w	#2,d0
	bne.s	.rel
	or.w	d3,ent_btn
	bra.s	.ev
.rel:	not.w	d3
	and.w	d3,ent_btn
	bra.s	.ev
.c3:	cmp.w	#9,d0
	bge.s	.c9
	and.w	#$ffe0,ent_btn
	and.w	#$f,ent_hist
	bra.s	.ev
.c9:	cmp.w	#13,d0
	bne.s	.ev
	and.w	#$ffe0,ent_hist
	and.w	#$f,ent_btn
.ev:	lea	ent_file,a1
	moveq	#0,d3
	move.w	ent_queue,d3
	lsl.w	#4,d3
	add.l	d3,a1
	move.w	d0,(a1)
	move.w	ent_temps+2,6(a1)	; temps : mot bas, mot haut
	move.w	ent_temps,8(a1)
	move.w	ent_btn,d3
	or.w	ent_hist,d3
	move.w	d3,ent_hist
	move.w	d3,10(a1)
	move.w	d1,2(a1)
	move.w	d2,4(a1)
	move.w	ent_px,12(a1)
	move.w	ent_py,14(a1)
	cmp.w	#2,d0			; appui : double clic ?
	bne.s	.file
	cmp.w	#3,d2
	beq.s	.dbl
	move.l	ent_temps,d3
	sub.l	ent_clic,d3
	cmp.l	$84c0(a5),d3
	bcc.s	.ndbl
	move.w	ent_code,4(a1)
.dbl:	or.w	#$10,10(a1)
.ndbl:	move.l	ent_temps,ent_clic
	move.w	d1,ent_code
.file:	move.w	ent_queue,d3		; file pleine : le plus ancien est perdu
	tst.w	ent_n
	beq.s	.aj
	cmp.w	ent_tete,d3
	bne.s	.aj
	addq.w	#1,d3
	and.w	#ENT_FILE-1,d3
	move.w	d3,ent_tete
	move.w	d3,ent_queue
	subq.w	#1,ent_n
	bra.s	.n
.aj:	addq.w	#1,d3
	and.w	#ENT_FILE-1,d3
	move.w	d3,ent_queue
.n:	addq.w	#1,ent_n
	movem.l	(sp)+,d3/a1
	rts

; Evenement suivant (0xd8e:0xa) -> (a0), d0 = classe ; file vide : classe 0 et position seules
; (les autres mots restent ceux de l'evenement precedent, comme dans l'original).
ent_retirer:
	tst.w	ent_n
	bne.s	.e
	clr.w	(a0)
	move.w	ent_x,12(a0)
	move.w	ent_y,14(a0)
	moveq	#0,d0
	rts
.e:	lea	ent_file,a1
	moveq	#0,d0
	move.w	ent_tete,d0
	lsl.w	#4,d0
	add.l	d0,a1
	move.l	(a1)+,(a0)
	move.l	(a1)+,4(a0)
	move.l	(a1)+,8(a0)
	move.l	(a1)+,12(a0)
	move.w	ent_tete,d0
	addq.w	#1,d0
	and.w	#ENT_FILE-1,d0
	move.w	d0,ent_tete
	subq.w	#1,ent_n
	move.w	(a0),d0
	cmp.w	#-1,d0
	beq.s	ent_retirer
	rts

; Etat de la commande d1 (0xcfc:0x795) : d1 si un evenement de la file est de cette classe (octet
; bas), sinon 0.
ent_etat:
	move.w	ent_n,d2
	move.w	ent_tete,d0
	lea	ent_file,a1
	bra.s	.s
.l:	move.w	d0,d3
	lsl.w	#4,d3
	cmp.b	1(a1,d3.w),d1
	beq.s	.oui
	addq.w	#1,d0
	and.w	#ENT_FILE-1,d0
.s:	dbra	d2,.l
	moveq	#0,d0
	rts
.oui:	move.w	d1,d0
	rts

	section	data
; codes PC -> autre touche Atari (0 : aucune ; jusqu'a $53, la touche Atari de meme code compte
; aussi) : pave numerique 7 8 9 4 5 6 1 2 3 0 . * Entree
pc_atari:
	dcb.b	$1c,0
	dc.b	$72			; $1c Entree : aussi Entree du pave
	dcb.b	$37-$1d,0
	dc.b	$66			; $37 * du pave
	dcb.b	$47-$38,0
	dc.b	$67,$68,$69,0,$6a,$6b,$6c,0,$6d,$6e,$6f,$70,$71	; $47-$53
	dcb.b	$80-$54,0
	even

	section	bss
ent_file:	ds.b	16*ENT_FILE
ent_temps:	ds.l	1		; temps du pas (tops a 60 Hz)
ent_clic:	ds.l	1		; temps du dernier appui (double clic)
ent_n:		ds.w	1		; evenements dans la file
ent_tete:	ds.w	1
ent_queue:	ds.w	1
ent_btn:	ds.w	1		; boutons (mot 5 des evenements : 84DA de l'original)
ent_hist:	ds.w	1		; (84DE)
ent_code:	ds.w	1		; code du dernier appui
ent_x:		ds.w	1		; position de la souris (0-319, 0-199)
ent_y:		ds.w	1
ent_px:		ds.w	1		; position notee au dernier evenement (84A4, 84A6)
ent_py:		ds.w	1
ent_btn_av:	ds.b	1		; boutons au pas precedent
	even
	section	text
