; border_t.s - BORDT.PRG : d'ou vient la couleur du bord de l'ecran en true color sur un vrai Falcon ?
; (VOL : bord blanc, 2026-10-24.) Ecran true color 320x200 noir, trois phases de 5 s, le registre
; ecrit apres chaque VBL : 1) $ff9800 (registre 0 du Videl) rouge ; 2) $ff8240 (registre 0 de la
; palette du ST) vert ; 3) les deux bleus. Noter la couleur du bord a chaque phase. Puis registres
; rendus, retour au bureau. (Hatari --borders on : le bord suit $ff9800.)

	include	"falcon.i"

PHASE	equ	250			; VBL par phase (5 s)

main:
	move.l	$ffff9800.w,old_9800
	move.w	$ffff8240.w,old_8240
	move.l	a6,a0			; ecran au noir
	move.w	#SCR_SIZE/4-1,d0
.e:	clr.l	(a0)+
	dbra	d0,.e
	move.l	a6,a0
	bsr	show_screen
	move.w	#PHASE-1,d7		; 1) $ff9800 rouge
.p1:	bsr	vsync
	move.l	#$fc000000,$ffff9800.w
	dbra	d7,.p1
	move.l	old_9800,$ffff9800.w
	move.w	#PHASE-1,d7		; 2) $ff8240 vert
.p2:	bsr	vsync
	move.w	#$00f0,$ffff8240.w
	dbra	d7,.p2
	move.w	old_8240,$ffff8240.w
	move.w	#PHASE-1,d7		; 3) les deux bleus
.p3:	bsr	vsync
	move.l	#$000000fc,$ffff9800.w
	move.w	#$000f,$ffff8240.w
	dbra	d7,.p3
	move.l	old_9800,$ffff9800.w
	move.w	old_8240,$ffff8240.w
	rts

	section	bss
old_9800:	ds.l	1
old_8240:	ds.w	1
