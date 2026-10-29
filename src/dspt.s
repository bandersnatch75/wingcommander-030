; dspt.s - etude du DSP en coprocesseur (docs/dsp_geometrie.md) : les cas de build/data/dspt.bin
; (tools-py/wc/test_geom.py cas) sont calcules par src/geom.a56 (un aller-retour par le port hote
; par cas), puis par flight.i (68030), temps de chacun en tics de 200 Hz ; tout est ecrit dans
; C:\DSPT.BIN (test_geom.py comparer ; scripts/geom_test.sh).

	include	"falcon.i"

HOST_ISR	equ	$ffffa202	; port hote du DSP : bit 0 mot recu, bit 1 emetteur libre
HOST_DATA	equ	$ffffa204	; (mot long : octets 1-3 = le mot de 24 bits)

main:
	cmp.w	#60,cpu_type		; (flight.i : 64 bits sauf sur 68060)
	slo	flight_fast
	lea	state,a5
	bsr	flight_factors_ready
	clr.w	-(sp)			; Dsp_ExecBoot(chargeur) : DSP remis a zero, puis le binaire de
	move.l	#DSP_LOADER_BOOT_WORDS,-(sp) ;  geom.a56 par le port hote, et le type 3 (fin)
	pea	chargeur
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	lea	geom,a0
	move.w	#DSP_GEOM_WORDS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	dsp_write
	dbra	d1,.c
	moveq	#3,d0
	bsr	dsp_write
	moveq	#5,d0			; echo : le programme tourne ?
	bsr	dsp_write
	move.l	#$123456,d0
	bsr	dsp_write
	bsr	dsp_read
	moveq	#4,d0			; tables des facteurs
	bsr	dsp_write
	lea	tables,a0
	move.w	(a0)+,d1
	subq.w	#1,d1
.t:	move.l	(a0)+,d0
	bsr	dsp_write
	dbra	d1,.t
	; DSP : chaque lot
	lea	case,a4
	lea	output,a3
	lea	tics,a2
	moveq	#1,d6			; operation
.batch:	move.l	(a4)+,d7		; nombre
	bne.s	.lot0
	move.l	a4,proj_case		; (puis le lot des projections)
	bra	.m68
.lot0:
	bsr	tic
	move.l	d0,(a2)
	bra.s	.s2
.s:	move.l	d6,d0
	bsr	dsp_write
	move.l	(a4)+,d0
	bsr	ecrire32
	move.l	(a4)+,d0
	bsr	ecrire32
	cmp.w	#3,d6
	bne.s	.s1
	move.l	(a4),d0
	bsr	ecrire32
.s1:	addq.l	#4,a4
	bsr	dsp_read		; bits 24-31, puis 0-23
	move.l	d0,d2
	lsl.l	#8,d2
	lsl.l	#8,d2
	lsl.l	#8,d2
	bsr	dsp_read
	or.l	d2,d0
	move.l	d0,(a3)+
.s2:	subq.l	#1,d7
	bpl.s	.s
	bsr	tic
	sub.l	(a2),d0
	move.l	d0,(a2)
	addq.l	#8,a2
	addq.w	#1,d6
	bra.s	.batch
	; 68030 : les memes cas (flight.i)
.m68:	lea	case,a4
	lea	tics+4,a2
	moveq	#1,d6
.lot2:	move.l	(a4)+,d7
	beq	.scr
	bsr	tic
	move.l	d0,(a2)
	bra.s	.u2
.u:	movem.l	d6-d7/a2-a4,-(sp)
	cmp.w	#1,d6
	bne.s	.u0
	movem.l	(a4),d0-d1
	bsr	flight_fmul
	bra.s	.u1
.u0:	cmp.w	#2,d6
	bne.s	.u00
	movem.l	(a4),d0-d1
	bsr	flight_fdiv
	bra.s	.u1
.u00:	move.l	a4,a0
	bsr	flight_length
.u1:	movem.l	(sp)+,d6-d7/a2-a4
	move.l	d0,(a3)+
	lea	12(a4),a4
.u2:	subq.l	#1,d7
	bpl.s	.u
	bsr	tic
	sub.l	(a2),d0
	move.l	d0,(a2)
	addq.l	#8,a2
	addq.w	#1,d6
	bra.s	.lot2
	; bancs : calcul seul sur le DSP (commande 6 : 1 000 fois le premier cas du lot, 20 fois), puis
	; echo (20 000 allers-retours d'un mot)
.scr:	move.l	a3,-(sp)
	lea	benches,a3
	lea	case,a4
	moveq	#1,d6
.b0:	move.l	(a4)+,d7
	beq	.b9
	bsr	tic
	move.l	d0,-(sp)
	moveq	#20-1,d5
.b1:	moveq	#6,d0
	bsr	dsp_write
	move.l	#1000,d0
	bsr	dsp_write
	move.l	d6,d0
	bsr	dsp_write
	move.l	(a4),d0
	bsr	ecrire32
	move.l	4(a4),d0
	bsr	ecrire32
	cmp.w	#3,d6
	bne.s	.b2
	move.l	8(a4),d0
	bsr	ecrire32
.b2:	bsr	dsp_read
	bsr	dsp_read
	dbra	d5,.b1
	bsr	tic
	sub.l	(sp)+,d0
	move.l	d0,(a3)+
	mulu.l	#12,d7
	add.l	d7,a4
	addq.w	#1,d6
	bra	.b0
.b9:	bsr	tic
	move.l	d0,-(sp)
	move.w	#20000-1,d5
.b3:	moveq	#5,d0
	bsr	dsp_write
	moveq	#0,d0
	bsr	dsp_write
	bsr	dsp_read
	dbra	d5,.b3
	bsr	tic
	sub.l	(sp)+,d0
	move.l	d0,(a3)+
	move.l	(sp)+,a3
	bsr	projections
	bsr	bench_proj
	move.l	tics,(a3)+
	move.l	tics+4,(a3)+
	move.l	tics+8,(a3)+
	move.l	tics+12,(a3)+
	move.l	tics+16,(a3)+
	move.l	tics+20,(a3)+
	move.l	benches,(a3)+
	move.l	benches+4,(a3)+
	move.l	benches+8,(a3)+
	move.l	benches+12,(a3)+
	lea	output_p,a0		; projections : 12 mots par cas, puis les tics
	move.l	proj_n,d0
	mulu.l	#12,d0
	bra.s	.p2
.p1:	move.l	(a0)+,(a3)+
.p2:	subq.l	#1,d0
	bpl.s	.p1
	move.l	proj_tics,(a3)+
	move.l	bproj_tics,(a3)+
	clr.w	-(sp)			; Fcreate("DSPT.BIN")
	pea	name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.over
	move.w	d0,d7
	pea	output			; Fwrite
	move.l	a3,d0
	sub.l	#output,d0
	move.l	d0,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.over:	rts

; projections (commande 7) : un objet par cas -> sortie_p (12 mots par cas), proj_tics
projections:
	move.l	a3,-(sp)
	move.l	proj_case,a4
	move.l	(a4)+,d7
	move.l	d7,proj_n
	lea	output_p,a3
	bsr	tic
	move.l	d0,proj_tics
	bra	.s2
.s:	moveq	#7,d0
	bsr	dsp_write
	moveq	#3+9-1,d5		; LIM, K, L16, camera
.e:	move.l	(a4)+,d0
	bsr	ecrire32
	dbra	d5,.e
	bsr	send_obj
	moveq	#-1,d0			; fin du tour
	and.l	#$ffffff,d0
	bsr	dsp_write
	move.l	a3,a1			; reponse : etat, puis selon ses bits
	moveq	#12-1,d5
.z:	clr.l	(a1)+
	dbra	d5,.z
	bsr	dsp_read
	move.l	d0,(a3)+
	move.l	-24(a4),d6		; (type)
	bsr	words_rep
	bra.s	.l2
.l:	bsr	dsp_read
	move.l	d0,(a3)+
.l2:	dbra	d3,.l
	move.l	a1,a3
.s2:	subq.l	#1,d7
	bpl	.s
	bsr	tic
	sub.l	proj_tics,d0
	move.l	d0,proj_tics
	move.l	(sp)+,a3
	rts

; banc de la projection (commande 9) : les 50 premiers cas, 200 fois chacun sur le DSP
bench_proj:
	movem.l	d3-d7/a3-a4,-(sp)
	move.l	proj_case,a4
	addq.l	#4,a4
	bsr	tic
	move.l	d0,bproj_tics
	moveq	#50-1,d7
.c:	moveq	#9,d0
	bsr	dsp_write
	move.l	#200,d0
	bsr	dsp_write
	moveq	#7,d0
	bsr	dsp_write
	moveq	#3+9-1,d5
.e:	move.l	(a4)+,d0
	bsr	ecrire32
	dbra	d5,.e
	move.l	(a4),d6		; type
	bsr	send_obj
	moveq	#-1,d0
	and.l	#$ffffff,d0
	bsr	dsp_write
	bsr	dsp_read		; etat, puis selon ses bits
	bsr	words_rep
	bra.s	.l2
.l:	bsr	dsp_read
.l2:	dbra	d3,.l
	dbra	d7,.c
	bsr	tic
	sub.l	bproj_tics,d0
	move.l	d0,bproj_tics
	movem.l	(sp)+,d3-d7/a3-a4
	rts

; objet a4 (type, v (3), R = rayon << 8, taille) envoye au format empaquete ; a4 avance de 6 longs
send_obj:
	movem.l	d1-d3,-(sp)
	move.l	(a4)+,d0		; type << 16 | taille
	swap	d0
	clr.w	d0
	move.w	18(a4),d0
	bsr	dsp_write
	movem.l	(a4)+,d1-d3		; 24 bits bas de v0, v1, v2, puis leurs octets hauts
	move.l	d1,d0
	bsr	dsp_write
	move.l	d2,d0
	bsr	dsp_write
	move.l	d3,d0
	bsr	dsp_write
	rol.l	#8,d1
	rol.l	#8,d2
	rol.l	#8,d3
	moveq	#0,d0
	move.b	d1,d0
	lsl.w	#8,d0
	move.b	d2,d0
	lsl.l	#8,d0
	move.b	d3,d0
	bsr	dsp_write
	move.l	(a4)+,d0		; rayon (R >> 8)
	asr.l	#8,d0
	bsr	dsp_write
	addq.l	#4,a4			; (taille : deja envoyee)
	movem.l	(sp)+,d1-d3
	rts
; etat d0, type d6 -> d3 = mots de la reponse apres l'etat
words_rep:
	moveq	#0,d3
	btst	#1,d0
	beq.s	.a
	addq.w	#4,d3
.a:	btst	#0,d0
	beq.s	.f
	addq.w	#2,d3
	cmp.l	#4,d6
	bne.s	.f
	addq.w	#1,d3
.f:	rts

; d0 = tics de 200 Hz
tic:	move.l	$4ba.w,d0
	rts

; valeur de 32 bits d0 : bits 24-31 (signe etendu), puis 0-23
ecrire32:
	move.l	d0,-(sp)
	asr.l	#8,d0
	asr.l	#8,d0
	asr.l	#8,d0
	bsr.s	dsp_write
	move.l	(sp)+,d0
	and.l	#$ffffff,d0
dsp_write:
	btst	#1,HOST_ISR.w
	beq.s	dsp_write
	move.l	d0,HOST_DATA.w
	rts
dsp_read:
	btst	#0,HOST_ISR.w
	beq.s	dsp_read
	move.l	HOST_DATA.w,d0
	and.l	#$ffffff,d0
	rts

	include	"flight.i"
	include	"loader_dsp.i"
	include	"geom_dsp.i"

	section	data
name:	dc.b	"DSPT.BIN",0
	even
chargeur:	incbin	"loader.boot"
	even
geom:	incbin	"geom.dsp"
	even
tables:	incbin	"geom_tab.bin"
	even
state:	incbin	"volt.bin"		; (etat du vol et tables : vol_longueur)
case:	incbin	"dspt.bin"	; (nom d'etiquette : avertissement de vasm sans effet)

	section	bss
tics:		ds.l	6
proj_case:	ds.l	1
proj_n:		ds.l	1
proj_tics:	ds.l	1
bproj_tics:	ds.l	1
output_p:	ds.l	12*20000
benches:		ds.l	4
output:		ds.l	3*40000+8
