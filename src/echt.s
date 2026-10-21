; echt.s - test de src/echelle.i (reduction tournee) contre le modele Python :
; les cas de build/data/echt.bin (tools-py/wc/test_echelle.py cas) sont dessines un par un dans un
; tampon (fond $ff, ou $00ff en 16 bits avec une palette identite), ecrit avec l'etat final dans
; C:\ECHT.BIN ; puis test_echelle.py comparer (scripts/echelle_test.sh).
; -DECH_BPP=2 : sortie 16 bits ; -DBENCH=1 : mesure (16 bits, dans l'ecran, sans fichier) : tous
; les cas REPET fois, temps par cas sur la console.

	ifnd	ECH_BPP
ECH_BPP		equ	1
	endc
	ifd	BENCH
ECH_LIGNE	equ	640		; l'ecran 16 bits
REPET		equ	20
	else
ECH_LIGNE	equ	320*ECH_BPP
	endc

	include	"falcon.i"
	include	"echelle.i"

main:
	lea	donnees,a0
	lea	2(a0),a1
	move.l	a1,ech_trig
	lea	palette,a1		; palette identite (16 bits : le mot = l'index)
	move.l	a1,ech_palette
	moveq	#0,d0
.pal:	move.w	d0,(a1)+
	addq.w	#1,d0
	cmp.w	#256,d0
	bne.s	.pal
	ifd	BENCH
	move.l	a6,ech_cible
	bra	mesure
	else
	move.l	#tampon,ech_cible
	clr.w	-(sp)			; Fcreate("ECHT.BIN")
	pea	nom
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi	.fin
	move.w	d0,fichier
	moveq	#0,d7			; cas
.cas:	cmp.w	donnees,d7
	beq.s	.ferme
	lea	tampon,a0		; fond
	ifeq	ECH_BPP-1
	move.l	#$ffffffff,d0
	else
	move.l	#$00ff00ff,d0
	endc
	move.w	#320*200*ECH_BPP/4-1,d1
.f:	move.l	d0,(a0)+
	dbra	d1,.f
	move.w	d7,d0
	move.w	d7,-(sp)
	bsr	poser_cas
	bsr	ech_dessiner
	move.w	(sp)+,d7
	move.l	#320*200*ECH_BPP,d0
	lea	tampon,a0
	bsr	ecrire
	moveq	#2,d0
	lea	ech_etat,a0
	bsr	ecrire
	addq.w	#1,d7
	bra.s	.cas
.ferme:	move.w	fichier,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.fin:	rts

; d0.l octets depuis a0 -> fichier (Fwrite). Garde d7.
ecrire:	move.l	a0,-(sp)
	move.l	d0,-(sp)
	move.w	fichier,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	rts
	endc

; d0.w = numero du cas -> variables d'echelle.i, a0 = image. Garde d7.
poser_cas:
	lea	donnees,a1		; (pas de "donnees+722" : mal calcule par vasm en sortie TOS)
	lea	2+720(a1),a1
	mulu	#24,d0
	add.l	d0,a1
	lea	donnees,a0
	add.l	(a1)+,a0
	move.w	(a1)+,ech_x
	move.w	(a1)+,ech_y
	move.w	(a1)+,ech_s
	move.w	(a1)+,ech_angle
	move.w	(a1)+,ech_drap
	lea	ech_clip,a2
	move.l	(a1)+,(a2)+
	move.l	(a1)+,(a2)+
	move.w	(a1)+,ech_etat
	rts

	ifd	BENCH
; Tous les cas REPET fois dans l'ecran (sans effacer) ; compteur a 200 Hz ($4ba).
mesure:
	move.w	#1,sortie_attente
	move.l	$4ba.w,d6
	move.w	#REPET-1,d5
.r:	moveq	#0,d7
.c:	cmp.w	donnees,d7
	beq.s	.s
	move.w	d7,d0
	movem.l	d5-d7,-(sp)
	bsr	poser_cas
	bsr	ech_dessiner
	movem.l	(sp)+,d5-d7
	addq.w	#1,d7
	bra.s	.c
.s:	dbra	d5,.r
	move.l	$4ba.w,d0
	sub.l	d6,d0			; ticks de 5 ms
	mulu	#5000,d0		; -> us
	move.w	donnees,d1
	mulu	#REPET,d1
	divu.l	d1,d0			; us par cas
	lea	texte,a0
	move.l	a0,exit_msg
	lea	t_mes,a1
.t:	move.b	(a1)+,(a0)+
	bne.s	.t
	subq.l	#1,a0
	bsr	utoa
	lea	t_us,a1
.t2:	move.b	(a1)+,(a0)+
	bne.s	.t2
	rts

	endc

	section	data
nom:	dc.b	"ECHT.BIN",0
	ifd	BENCH
t_mes:	dc.b	"MESURE reduction tournee, 16 bits : ",0
t_us:	dc.b	" us par image (moyenne des cas)",13,10,0
	endc
	even
donnees:	incbin	"echt.bin"
	even

	section	bss
fichier:	ds.w	1
palette:	ds.w	256
	ifd	BENCH
texte:		ds.b	256
	else
tampon:		ds.b	320*200*ECH_BPP
	endc
