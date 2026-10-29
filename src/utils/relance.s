; relance.s - lanceur de test : execute deux fois VOLRG.PRG (VOLAG sans attente de touche), pour verifier la relance apres un
; retour au bureau (DSP charge par Dsp_ExecBoot, voljeu.s ; repris de tempest-falcon). Le 1er se
; termine seul (commandes simulees : Echap au tour 400). Console : deux "Fin du vol", puis
; "DEUX LANCEMENTS FINIS", une touche pour revenir au bureau. VOLRG.PRG est cherche dans le
; dossier courant (celui du lanceur quand on l'ouvre depuis le bureau : WC\ du kit).
	move.l	4(sp),a5
	lea	pile,sp
	move.l	#$1000,-(sp)		; Mshrink
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	bsr	lancer
	bsr	lancer
	pea	fini
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	move.w	#1,-(sp)		; Cconin
	trap	#1
	addq.l	#2,sp
	clr.w	-(sp)			; Pterm0
	trap	#1
lancer:	pea	vide
	pea	vide
	pea	nom
	clr.w	-(sp)
	move.w	#$4b,-(sp)
	trap	#1
	lea	16(sp),sp
	rts
nom:	dc.b	"VOLRG.PRG",0
vide:	dc.b	0
fini:	dc.b	27,"E","DEUX LANCEMENTS FINIS",13,10,0
	even
	bss
	ds.b	2048
pile:
