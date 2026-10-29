; diag.i - diagnostic sur une vraie machine (-DDIAG : VOLD.PRG ; docs/hardware-tests.md, V4),
; repris de tempest-falcon. Macro NOTE "texte",valeur : ajoute la ligne "texte XXXXXXXX" (valeur
; en hexadecimal) a VOLDIAG.TXT (dossier courant), ouvert puis ferme a chaque ligne : apres un
; blocage, le fichier montre la derniere etape franchie. Sans DIAG, rien. Preserve les registres ;
; valeur : pas d'adressage par sp. Routines : diag_code.i.

NOTE	macro
	ifd	DIAG
	movem.l	d0/a1,-(sp)
	move.l	\2,d0
	lea	.dt\@,a1
	bsr	diag_note
	movem.l	(sp)+,d0/a1
	section	data
.dt\@:	dc.b	\1,0
	even
	section	text
	endc
	endm
