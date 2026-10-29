; relaunch.s - test launcher : runs VOLRG.PRG twice (VOLAG without waiting for a key), to check the relaunch
; after a return to the desktop (DSP loaded by Dsp_ExecBoot, flight_game.s ; taken from tempest-falcon). The 1st
; ends by itself (simulated controls : Esc at turn 400). Console : two "Fin du vol", then
; "DEUX LANCEMENTS FINIS", a key to go back to the desktop. VOLRG.PRG is looked for in the
; current folder (the launcher's when it is opened from the desktop : WC\ of the kit).
	move.l	4(sp),a5
	lea	stack,sp
	move.l	#$1000,-(sp)		; Mshrink
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	bsr	lancer
	bsr	lancer
	pea	done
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
	pea	name
	clr.w	-(sp)
	move.w	#$4b,-(sp)
	trap	#1
	lea	16(sp),sp
	rts
name:	dc.b	"VOLRG.PRG",0
vide:	dc.b	0
done:	dc.b	27,"E","DEUX LANCEMENTS FINIS",13,10,0
	even
	bss
	ds.b	2048
stack:
