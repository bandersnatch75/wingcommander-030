; border_t.s - BORDT.PRG : where does the screen border's colour come from in true colour on a real Falcon ?
; (VOL : white border, 2026-10-24.) True colour screen 320x200 black, three phases of 5 s, the register
; written after each VBL : 1) $ff9800 (register 0 of the Videl) red ; 2) $ff8240 (register 0 of the
; ST palette) green ; 3) both blue. Note the border's colour at each phase. Then registers
; restored, back to the desktop. (Hatari --borders on : the border follows $ff9800.)

	include	"falcon.i"

PHASE	equ	250			; VBL per phase (5 s)

main:
	move.l	$ffff9800.w,old_9800
	move.w	$ffff8240.w,old_8240
	move.l	a6,a0			; screen to black
	move.w	#SCR_SIZE/4-1,d0
.e:	clr.l	(a0)+
	dbra	d0,.e
	move.l	a6,a0
	bsr	show_screen
	move.w	#PHASE-1,d7		; 1) $ff9800 red
.p1:	bsr	vsync
	move.l	#$fc000000,$ffff9800.w
	dbra	d7,.p1
	move.l	old_9800,$ffff9800.w
	move.w	#PHASE-1,d7		; 2) $ff8240 green
.p2:	bsr	vsync
	move.w	#$00f0,$ffff8240.w
	dbra	d7,.p2
	move.w	old_8240,$ffff8240.w
	move.w	#PHASE-1,d7		; 3) both blue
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
