; falcon.i - common system routines (to include at the head of a program)
; (atari-port-kit, from Shadow of the Beast : Falcon RGB/VGA, TT, CT60)
;
; The main program defines the label `main`, called once the screen is ready
; (a6 = address of the screen), in supervisor mode (access to the system variables).
; On return from `main`, the video is restored, the message pointed to by `exit_msg`
; (string ended by 0) is shown if there is one (then a key awaited if exit_wait ; launched with a
; command line : the message added to the file it names instead, no key : SEQUENCE.PRG),
; and the program quits.
;
; VGA monitor (mon_type = 2) : the modes are given for an RGB/TV (PAL) screen and converted
; by screen_mode (VGA, doubled lines : 200 -> 240 lines, 400 interlaced -> 480). The image is
; centred : shown vga_margin bytes before the screen (show_screen), black margins allocated before and
; after (alloc_screen ; the other screens : mode_margin). In RGB, vga_margin = 0 (nothing changes).
;
; TT (cookie _MCH, machine_tt) : no Videl ; TT low (320x480, 256 colours, same interleaved
; planes). The program always draws in 320x200 ; show_screen copies the window
; doubling the lines into one of the two TT screens (centred : TT_TOP black lines at the top). Palette : written to pal_shadow (palette_addr), converted at each VBL (tt_vbl) to the
; TT's registers ($ff8400, 4 bits per component). VBL at ~60 Hz : vbl_60 (clock50).

	ifnd	VSETMODE_MODE
VSETMODE_MODE	equ	$24		; BPS16 (4) | PAL (32), 40 columns, RGB screen
	endc
SCR_W		equ	320
SCR_H		equ	200
	ifnd	SCR_SIZE		; (size of the screen allocated here : true colour by default)
SCR_SIZE	equ	SCR_W*SCR_H*2
	endc
; Window copied (8 bits : 1 byte = 1 pixel) by fast_to_st and tt_show : WIN_X0 first
; pixel (multiple of 16), WIN_W width (multiple of 4), WIN_H lines. Default : 288 x 200 from
; x 16 (the Amiga's window, black borders) ; full screen : -DWIN_X0=0 -DWIN_W=320.
	ifnd	WIN_X0
WIN_X0		equ	16
	endc
	ifnd	WIN_W
WIN_W	equ	288
	endc
	ifnd	WIN_H
WIN_H		equ	200
	endc
WIN_BLOCKS	equ	WIN_W/36		; copies of 36 bytes (movem.l of 9 registers)
WIN_REST	equ	(WIN_W-WIN_BLOCKS*36)/4	; then longs
WIN_SKIP	equ	320-WIN_W		; bytes skipped at the end of a line

	section	text

start:
	move.l	4(sp),a5		; basepage
	lea	stack_top,sp
	move.l	a5,basepage
	lea	$80(a5),a0		; the command line kept for exit_log (the default DTA is there)
	lea	log_name,a1
	moveq	#0,d0
	move.b	(a0)+,d0
	cmp.w	#63,d0
	bls.s	.cl
	moveq	#0,d0
.cl:	subq.w	#1,d0
	bmi.s	.ce
.cc:	move.b	(a0)+,d1
	cmp.b	#' ',d1
	bls.s	.ce
	move.b	d1,(a1)+
	dbra	d0,.cc
.ce:	clr.b	(a1)

	; Mshrink : give the unused memory back to the system
	move.l	$0c(a5),d0		; TEXT size
	add.l	$14(a5),d0		; + DATA
	add.l	$1c(a5),d0		; + BSS
	add.l	#$100,d0		; + basepage
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp

	clr.l	-(sp)			; Super(0) : to supervisor mode
	move.w	#$20,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	d0,old_ssp
	include	"machcheck.i"		; not a target machine (ST, STE...): TOS message, key, desktop. Up
					;  to here, 68000 code only (machcheck.i: no far bsr = bsr.l)
	dc.w	$a00a			; Line-A: hide the mouse (after the check: TOS 1.62, machcheck.i)
	move.b	$484.w,old_conterm	; the TOS's key click and repeat off from the start (conterm, bits 0, 1) :
	and.b	#$fc,$484.w		;  a key held at install_ikbd, its release no longer seen by the TOS, would
	ifd	PRE_VIDEO		;  repeat and click for ever (2026-11-06) ; given back at the exit
	bsr	pre_video		; (the program, before any video change, TOS text : Z = 1 to quit)
	bne.s	.pv_go
	move.b	old_conterm,$484.w
	bra	sys_exit
.pv_go:
	endc

	; save the video state
	move.w	#2,-(sp)		; Physbase
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_phys
	move.w	#3,-(sp)		; Logbase
	trap	#14
	addq.l	#2,sp
	move.l	d0,old_log
	bsr	read_cpu
	move.l	#$ffff9800,palette_addr	; (Videl)
	move.w	#3,old_rez		; (Falcon : VsetScreen, mode)
	tst.w	machine_tt
	beq.s	.falcon
	move.w	#4,-(sp)		; TT : Getrez
	trap	#14
	addq.l	#2,sp
	move.w	d0,old_rez
	move.w	#1,vbl_60
	move.l	#pal_shadow,palette_addr
	bra.s	.scrn
.falcon:
	move.w	#-1,-(sp)		; VsetMode(-1) = read the current mode
	move.w	#88,-(sp)
	trap	#14
	addq.l	#4,sp
	move.w	d0,old_mode
	bsr	save_videl		; the desktop's Videl registers (restore_videl at the exit)
	lea	$ffff9800.w,a0		; the desktop's palettes (Videl, ST), before any video change:
	lea	desk_pal,a1		;  given back last at the exit (desk_pal_restore)
	move.w	#255,d0
.dsk1:	move.l	(a0)+,(a1)+
	dbra	d0,.dsk1
	lea	$ffff8240.w,a0
	moveq	#15,d0
.dsk2:	move.w	(a0)+,(a1)+
	dbra	d0,.dsk2
	move.w	#89,-(sp)		; mon_type : 2 = VGA
	trap	#14
	addq.l	#2,sp
	cmp.w	#2,d0
	bne.s	.rgb
	move.w	#1,vga_monitor
	move.w	#1,vbl_60
.rgb:	move.w	#VSETMODE_MODE,d0
	bsr	screen_mode
	move.w	d0,videl_mode
.scrn:
	bsr	alloc_screen
	beq	sys_exit
	move.l	d0,screen
	tst.w	machine_tt
	beq.s	.vset
	bsr	tt_init
	beq	sys_exit
	bra.s	.main

.vset:	; VsetScreen(log, phys, 3, mode)
	move.w	videl_mode,-(sp)
	move.w	#3,-(sp)
	sub.l	vga_margin,d0
	move.l	d0,-(sp)
	move.l	d0,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	videl_mode,d0
	bsr	set_pal_mode
	bsr	screen_settle		; (the address given again after the mode change: CT60 TOS 4.04)
	bsr	measure_vbl

.main:	move.l	$70.w,old_vbl70		; exit cleanup (all programs, owner 2026-11-29): the VBL vector,
	tst.w	machine_tt		;  and on a Falcon the crossbar, given back as they were at exit
	bne.s	.mn
	bsr	save_crossbar
.mn:	move.l	screen,a6
	bsr	main

	move.w	sr,-(sp)		; exit cleanup: the VBL vector back; Falcon: DMA playback stopped,
	or.w	#$0700,sr		;  the crossbar back, the DSP unlocked (Dsp_Unlock is XBIOS 105)
	move.l	old_vbl70,$70.w
	move.w	(sp)+,sr
	tst.w	machine_tt
	bne.s	.nosnd
	clr.w	-(sp)			; Buffoper(0)
	move.w	#136,-(sp)
	trap	#14
	addq.l	#4,sp
	bsr	restore_crossbar
	move.w	#105,-(sp)		; Dsp_Unlock
	trap	#14
	addq.l	#2,sp
.nosnd:

	tst.w	machine_tt
	beq.s	.vrest
	bsr	tt_exit
.vrest:	; restore the video : VsetScreen(log, phys, 3, mode) ; TT : Setscreen(log, phys, rez)
	move.w	old_mode,-(sp)
	move.w	old_rez,-(sp)
	move.l	old_phys,-(sp)
	move.l	old_log,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	tst.w	machine_tt
	bne.s	.tt_pr
	move.w	old_mode,d0		; VsetMode(desktop mode) again: VsetScreen(.., 3, mode) of TOS 4.04 keeps
	bsr	set_pal_mode		;  bits of the game's mode (VERTFLAG: an ST medium VGA desktop, $0099,
					;  read back $0199 by VsetMode(-1) after the exit, Hatari 2026-12-06)
	bsr	restore_videl		; Falcon: the desktop's Videl registers, as they were
	bsr	desk_pal_restore	; the desktop's colours once its mode is back
	bra.s	.pr
.tt_pr:	bsr	tt_palette_restore
.pr:
	move.b	old_conterm,$484.w	; (the TOS's key click and repeat as they were)
	move.l	old_ssp,-(sp)		; back to user mode
	move.w	#$20,-(sp)
	trap	#1
	addq.l	#6,sp

	dc.w	$a009			; Line-A : show the mouse

	move.l	exit_msg,d0		; exit message (captured by Hatari --conout 2)
	beq.s	sys_exit
	move.l	d0,-(sp)
	move.w	#9,-(sp)		; Cconws
	trap	#1
	addq.l	#6,sp
	bsr	exit_log		; (launched with a file name : the message added to it, no key)
	bne.s	sys_exit
	tst.w	exit_wait		; (test tools : the time to read, before the desktop
	beq.s	sys_exit		;  redraws the screen)
	bsr	wait_key
sys_exit:
	clr.w	-(sp)			; Pterm0
	trap	#1

; Allocate a screen in ST-RAM, aligned on 256 bytes, with vga_margin black bytes before and after.
; Output : d0 = address (0 if it failed, Z flag set)
alloc_screen:
	move.l	#SCR_SIZE,d0
	move.l	vga_margin,d1

; Allocate d0 bytes in ST-RAM, with d1 bytes of black margin before and after (aligned on 256).
; alloc_margin_tt : the same, in fast memory if possible on the TT (screen never shown by the
; video : copied by tt_show). Output : d0 = address after the margin (0 if it failed, Z)
alloc_margin_tt:
	tst.w	machine_tt
	beq.s	alloc_margin
	move.w	#3,mx_mode
alloc_margin:
	movem.l	d1/a0,-(sp)
	add.l	d1,d0
	add.l	d1,d0
	move.l	d0,-(sp)
	bsr.s	alloc_stram
	clr.w	mx_mode
	move.l	(sp)+,d1		; (total size)
	tst.l	d0
	beq.s	.f
	move.l	d0,a0			; all black (Mxalloc does not clear it)
	lsr.l	#2,d1
.e:	clr.l	(a0)+
	subq.l	#1,d1
	bne.s	.e
	bsr	flush_caches		; (68040 / 68060, ST-RAM in copyback: the last 8 KB of zeros would stay
					;  in the data cache, the old memory shown below the picture; real CT60,
					;  Viewpoint 0.9.5, 2026-12-19: garbage under the screen until drawn over)
	add.l	(sp),d0
.f:	movem.l	(sp)+,d1/a0
	tst.l	d0
	rts

; d0.w = VsetMode mode intended for an RGB/TV screen -> d1.l = display margin in VGA (0 else) :
; 20 lines (40 with 400 lines) of the mode's width.
mode_margin:
	moveq	#0,d1
	tst.w	vga_monitor
	beq.s	.f
	movem.l	d0/d2,-(sp)
	move.l	#320,d1			; bytes per line : 320 or 640 px (COL80) x bits per pixel / 8
	btst	#3,d0
	beq.s	.c
	add.l	d1,d1
.c:	moveq	#7,d2
	and.w	d0,d2
	lsl.l	d2,d1
	lsr.l	#3,d1
	moveq	#20,d2
	btst	#8,d0			; VERTFLAG (interlaced in RGB : 400 lines)
	beq.s	.l
	moveq	#40,d2
.l:	mulu	d2,d1
	movem.l	(sp)+,d0/d2
.f:	rts

; d0.w = VsetMode mode intended for an RGB/TV screen -> d0.w = mode for the monitor plugged in, and
; vga_margin (mode_margin). VGA : VGA bit, no PAL, VERTFLAG inverted (in VGA : doubled lines).
screen_mode:
	move.l	d1,-(sp)
	bsr.s	mode_margin
	move.l	d1,vga_margin
	move.l	(sp)+,d1
	tst.w	vga_monitor
	beq.s	.f
	eor.w	#$100,d0
	or.w	#$10,d0
	and.w	#$ffdf,d0
.f:	rts

; Allocate d0 bytes in ST-RAM (Mxalloc mode 0, readable by the video), aligned on 256.
; Output : d0 = address (0 if it failed, Z flag set)
alloc_stram:
	add.l	#256,d0
	move.w	mx_mode,-(sp)		; (0 : ST-RAM ; alloc_margin_tt : 3)
	move.l	d0,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq.s	.over
	add.l	#255,d0
	and.l	#$ffffff00,d0
.over:	rts

; Show screen a0 at the next VBL : Setscreen(-1, a0 - vga_margin, -1, -1). In VGA, the
; 1024 bytes before the screen (drawing overflows before line 0, hidden in RGB) are cleared.
; TT : copy with doubled lines into the hidden TT screen, shown (tt_show).
; 68040/68060 : data cache flushed to memory first (if the ST-RAM is in copyback, a
; part of the image would still be in the cache and not in the screen read by the Videl).
; Drawing buffer in fast memory (fast_active) : copied into its screen in ST-RAM (fast_to_st).
show_screen:
	tst.w	machine_tt
	bne	tt_show
	bsr.s	fast_to_st
	cmp.w	#40,cpu_type
	blo.s	.v
	nop
	dc.w	$f478			; cpusha dc (not assembled with -m68030)
	nop
.v:	move.l	vga_margin,d0
	beq.s	.a
	move.l	a0,a1
	moveq	#0,d1
	move.w	#1024/16-1,d2
.e:	move.l	d1,-(a1)
	move.l	d1,-(a1)
	move.l	d1,-(a1)
	move.l	d1,-(a1)
	dbra	d2,.e
	sub.l	d0,a0
.a:	move.w	#-1,-(sp)
	move.w	#-1,-(sp)
	move.l	a0,-(sp)
	move.l	#-1,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	rts

; Falcon with fast memory (a CT60's FastRAM, TT-RAM ; fast_active, set up by the
; program) : it draws into two buffers in fast memory (fast_buf1/2), which the Videl cannot
; read ; each has its screen in ST-RAM (fast_st1/2), with the same layout (fast_before bytes
; before the address, fast_total in all). a0 = address to show -> a0 = address in ST-RAM : for
; a fast buffer, its window (WIN_W x WIN_H from x WIN_X0) is copied at the
; same offset into its screen (the borders stay black there) ; else a0 as it is. Keeps the
; other registers.
fast_to_st:
	tst.w	fast_active
	beq	.f
	movem.l	d0-d7/a1-a4,-(sp)
	move.l	a0,d0
	sub.l	fast_buf1,d0
	move.l	fast_st1,a1
	add.l	fast_before,d0
	cmp.l	fast_total,d0
	blo.s	.c
	move.l	a0,d0
	sub.l	fast_buf2,d0
	move.l	fast_st2,a1
	add.l	fast_before,d0
	cmp.l	fast_total,d0
	bhs	.r			; (not a fast buffer)
.c:	sub.l	fast_before,d0
	add.l	d0,a1			; same offset in the screen in ST-RAM
	move.l	a1,a2
	lea	WIN_X0(a0),a0
	lea	WIN_X0(a1),a1
	move.w	#WIN_H-1,d0
.l:	rept	WIN_BLOCKS
	movem.l	(a0)+,d1-d7/a3-a4
	movem.l	d1-d7/a3-a4,(a1)
	lea	36(a1),a1
	endr
	rept	WIN_REST
	move.l	(a0)+,(a1)+
	endr
	lea	WIN_SKIP(a0),a0
	lea	WIN_SKIP(a1),a1
	dbra	d0,.l
	move.l	a2,a0
.r:	movem.l	(sp)+,d0-d7/a1-a4
.f:	rts

; The speed of a 68030, measured (0.1 s : a loop in the instruction cache, against the 200 Hz clock ; Hatari : ~195
; per MHz at 16 and 32 MHz ; the Falcon's registers do not know an accelerator) -> d0.l = MHz. Interrupts on. Keeps
; the other registers.
measure_mhz:
	movem.l	d1-d2,-(sp)
	move.l	$4ba.w,d1
.a:	cmp.l	$4ba.w,d1
	beq.s	.a
	move.l	$4ba.w,d1
	add.l	#20,d1
	moveq	#0,d0
.l:	move.w	#255,d2
.i:	dbra	d2,.i
	addq.l	#1,d0
	cmp.l	$4ba.w,d1
	bhi.s	.l
	add.l	#97,d0			; (rounded)
	divu.w	#195,d0
	and.l	#$ffff,d0
	movem.l	(sp)+,d1-d2
	rts

; An accelerated machine : a 68040 / 68060, or at least 28 MHz (32 announced) with fast memory -> Z = 0, d0 kept
; only as the flag ; result kept after the first call. Interrupts on, supervisor.
machine_full:
	tst.b	mfull_done
	bne.s	.r
	st	mfull_done
	cmp.w	#40,cpu_type
	bhs.s	.y
	cmp.l	#$1357bd13,$5a8.w	; ramvalid : ramtop valid
	bne.s	.r
	cmp.l	#$1000000,$5a4.w	; (ramtop : fast memory above 16 MB)
	bls.s	.r
	move.l	d0,-(sp)
	bsr	measure_mhz
	cmp.l	#28,d0
	movem.l	(sp)+,d0		; (the flags kept)
	blo.s	.r
.y:	st	mfull_flag
.r:	tst.b	mfull_flag
	rts

; Processor (cookie _CPU : 30, 40, 60 ; 30 without cookie) -> cpu_type ; machine (cookie _MCH :
; $00020000 = TT) -> machine_tt. In supervisor mode.
read_cpu:
	move.w	#30,cpu_type
	move.l	#'_CPU',d1
	bsr.s	cookie
	bmi.s	.m
	move.w	d0,cpu_type
.m:	move.l	#'_MCH',d1
	bsr.s	cookie
	bmi.s	.f
	swap	d0
	cmp.w	#2,d0
	bne.s	.f
	move.w	#1,machine_tt
.f:	rts

; d1.l = name of the cookie -> d0.l = value (N = 1 : missing). Modifies a0.
cookie:
	move.l	$5a0.w,d0		; cookie jar
	beq.s	.non
	move.l	d0,a0
.c:	move.l	(a0)+,d0
	beq.s	.non
	cmp.l	d1,d0
	beq.s	.aye
	addq.l	#4,a0
	bra.s	.c
.aye:	move.l	(a0),d0
	and.b	#$f7,ccr		; (N = 0)
	rts
.non:	moveq	#-1,d0
	rts

; ---- TT ----
TT_LINE	equ	320			; bytes per line (TT low : 320 px, 8 planes)
TT_SCREEN	equ	TT_LINE*480
TT_TOP		equ	(480-2*WIN_H)/2		; black lines above the image
TT_PALETTE	equ	$ffff8400		; 256 words 0000RRRRGGGGBBBB

; Two TT low screens (ST-RAM), TT low shown, palette converted at the VBL. Z = 1 if it failed.
tt_init:
	move.l	#2*TT_SCREEN,d0
	moveq	#0,d1
	bsr	alloc_margin
	beq.s	.f
	move.l	d0,tt_visible
	add.l	#TT_SCREEN,d0
	move.l	d0,tt_hidden
	lea	TT_PALETTE.w,a0		; the system's palette (restored by tt_exit)
	lea	tt_pal_saved,a1
	move.w	#256/2-1,d0
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	move.w	#-1,-(sp)		; Setscreen(e, e, 7) : TT low
	move.w	#7,-(sp)
	move.l	tt_visible,-(sp)
	move.l	tt_visible,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	$70.w,tt_vbl_old
	move.l	#tt_vbl,$70.w
	move.w	(sp)+,sr
	moveq	#1,d0
.f:	rts

tt_exit:
	move.w	sr,-(sp)
	or.w	#$0700,sr
	move.l	tt_vbl_old,$70.w
	move.w	(sp)+,sr
	rts

; TT : the system's palette restored (after the return to the original resolution)
tt_palette_restore:
	lea	tt_pal_saved,a0
	lea	TT_PALETTE.w,a1
	move.w	#256/2-1,d0
.p:	move.l	(a0)+,(a1)+
	dbra	d0,.p
	rts

; TT : both TT screens in black (after a wide screen, written on its whole width : the
; borders outside the window are no longer copied afterwards)
tt_clear:
	movem.l	d0-d1/a0,-(sp)
	move.l	tt_visible,a0
	move.l	tt_hidden,d0
	cmp.l	a0,d0
	bhs.s	.a
	move.l	d0,a0			; (the first of both, allocated together)
.a:	moveq	#0,d1
	move.l	#2*TT_SCREEN/16-1,d0
.e:	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	move.l	d1,(a0)+
	subq.l	#1,d0
	bpl.s	.e
	movem.l	(sp)+,d0-d1/a0
	rts

; The TT's VBL : pal_shadow (the Videl's format : RRRRRRxx GGGGGGxx 00000000 BBBBBBxx) -> the TT's palette
tt_vbl:
	movem.l	d0-d3/a0-a1,-(sp)
	tst.b	tt_pal_flip		; a palette staged by tt_show with its screen : taken at the VBL
	beq.s	.n			;  where that screen is shown (never one frame before its image)
	sf	tt_pal_flip
	lea	pal_stage,a0
	lea	pal_shadow,a1
	move.w	#256-1,d3
.s:	move.l	(a0)+,(a1)+
	dbra	d3,.s
.n:	lea	pal_shadow,a0
	lea	TT_PALETTE.w,a1
	move.w	#255,d3
.c:	move.l	(a0)+,d0
	move.l	d0,d1
	swap	d1			; RRRRRRxx GGGGGGxx
	move.w	d1,d2
	lsr.w	#4,d2
	and.w	#$0f00,d2		; R
	and.w	#$00f0,d1		; G
	or.w	d1,d2
	lsr.b	#4,d0			; B
	and.w	#$000f,d0
	or.w	d0,d2
	move.w	d2,(a1)+
	dbra	d3,.c
	movem.l	(sp)+,d0-d3/a0-a1
	move.l	tt_vbl_old,-(sp)
	rts

; a0 = the program's 320x200 screen -> hidden TT screen (doubled lines, from line
; TT_TOP), shown at the next VBL ; the two TT screens swap their roles.
tt_show:
	movem.l	d3-d7/a3-a4,-(sp)
	move.l	tt_hidden,a1
	lea	TT_TOP*TT_LINE+WIN_X0(a1),a1	; only the window (the borders stay black)
	lea	WIN_X0(a0),a0
	move.w	#WIN_H-1,d0
	tst.w	tt_scanlines
	bne	.b
.l:	rept	WIN_BLOCKS		; each line written twice
	movem.l	(a0)+,d1-d7/a3-a4
	movem.l	d1-d7/a3-a4,(a1)
	movem.l	d1-d7/a3-a4,TT_LINE(a1)
	lea	36(a1),a1
	endr
	rept	WIN_REST
	move.l	(a0),TT_LINE(a1)
	move.l	(a0)+,(a1)+
	endr
	lea	WIN_SKIP(a0),a0
	lea	TT_LINE+WIN_SKIP(a1),a1
	dbra	d0,.l
	bra	.a
.b:	rept	WIN_BLOCKS		; scanlines (mode SCANLINES) : one line in two,
	movem.l	(a0)+,d1-d7/a3-a4	;  the other stays black (copy half as expensive)
	movem.l	d1-d7/a3-a4,(a1)
	lea	36(a1),a1
	endr
	rept	WIN_REST
	move.l	(a0)+,(a1)+
	endr
	lea	WIN_SKIP(a0),a0
	lea	TT_LINE+WIN_SKIP(a1),a1
	dbra	d0,.b
.a:	moveq	#0,d3			; palette staged (tt_pal_staged, display.i) : copied now, given to
	tst.b	tt_pal_staged		;  tt_vbl with the screen (pal_stage, tt_pal_flip)
	beq.s	.np
	sf	tt_pal_staged
	move.l	tt_pal_src,a3
	lea	pal_stage,a4
	move.w	#256-1,d0
.pc:	move.l	(a3)+,(a4)+
	dbra	d0,.pc
	moveq	#-1,d3
.np:	move.l	tt_hidden,a0
	move.l	tt_visible,tt_hidden
	move.l	a0,tt_visible
	move.w	sr,-(sp)		; (no VBL between the screen and its palette)
	or.w	#$0700,sr
	move.w	#-1,-(sp)		; Setscreen(-1, a0, -1)
	move.w	#-1,-(sp)
	move.l	a0,-(sp)
	move.l	#-1,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	tst.b	d3
	beq.s	.nf
	st	tt_pal_flip
.nf:	move.w	(sp)+,sr
	movem.l	(sp)+,d3-d7/a3-a4
	rts

; Flush the instruction and data caches (after a code modification). 68030 :
; bits CI/CD of the CACR ; 68040/68060 (CT60 card...) : cpusha bc (the CACR no longer has these bits) ;
; 68060 : also the branch cache (bit CABC of the CACR), which cpusha does not flush.
; In supervisor mode. Keeps the registers.
flush_caches:
	move.l	d0,-(sp)
	cmp.w	#40,cpu_type
	bhs.s	.c40
	movec	cacr,d0
	or.w	#$0808,d0
	movec	d0,cacr
	bra.s	.f
.c40:	nop
	dc.w	$f4f8			; cpusha bc (not assembled with -m68030)
	nop
	cmp.w	#60,cpu_type
	bne.s	.f
	movec	cacr,d0
	or.l	#$00400000,d0		; CABC
	movec	d0,cacr
.f:	move.l	(sp)+,d0
	rts

; After the mode change: the whole screen cleared again, the cache pushed, and its address given
; again by Setscreen and written into the Videl at the start of a VBL. Real CT60 (TOS 4.04 of 2019),
; Viewpoint 0.9.5 and 0.9.6: a 240-line screen showed old memory on its lines 200-239 from the mode
; change to the first picture shown; fixed by this (0.9.7, confirmed on the CT60). Not seen under
; Hatari (EmuTOS or TOS 4.04, even with the ST-RAM filled with a pattern first). Falcon only.
screen_settle:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	screen,a0
	move.l	#SCR_SIZE/16,d1
	moveq	#0,d0
.c:	move.l	d0,(a0)+
	move.l	d0,(a0)+
	move.l	d0,(a0)+
	move.l	d0,(a0)+
	subq.l	#1,d1
	bne.s	.c
	bsr	flush_caches
	move.l	screen,d0
	sub.l	vga_margin,d0
	move.l	d0,-(sp)
	move.w	#-1,-(sp)		; Setscreen(-1, screen, -1, -1)
	move.w	#-1,-(sp)
	move.l	d0,-(sp)
	move.l	#-1,-(sp)
	move.w	#5,-(sp)
	trap	#14
	lea	14(sp),sp
	move.w	#37,-(sp)		; Vsync: then the Videl's base, at the start of the blank
	trap	#14
	addq.l	#2,sp
	move.l	(sp)+,d0
	move.l	d0,d1
	swap	d1
	move.b	d1,$ffff8201.w		; (high, middle, then low: else the low byte is reset)
	move.l	d0,d1
	lsr.w	#8,d1
	move.b	d1,$ffff8203.w
	move.b	d0,$ffff820d.w
	move.w	#37,-(sp)		; Vsync
	trap	#14
	addq.l	#2,sp
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; d0.w = mode already set by VsetScreen(.., 3, mode) -> VsetMode(mode) (Falcon). The original TOS 4.04
; keeps the desktop's PAL bit in VsetScreen (desktop in NTSC : mode read $0003 after VsetScreen($23),
; 60 Hz) ; VsetMode honours it (VBLTEST of beast-falcon, 2026-10-23 : 50 Hz). Destroys d0-d2/a0-a2 (XBIOS).
set_pal_mode:
	move.w	d0,-(sp)
	move.w	#88,-(sp)
	trap	#14
	addq.l	#4,sp
	rts

; Real VBL frequency after the first mode change (Falcon in RGB/TV ; in VGA,
; vbl_60 already set) : a real Falcon's TOS 4.04 can give 60 Hz despite the PAL bit (beast-falcon,
; The desktop's Videl state (Falcon only, supervisor mode), saved at startup before any video
; change; restore_videl writes it back at the exit, after the TOS's VsetMode / VsetScreen (which
; set the TOS's own variables: mode, addresses, line-A). Saved: the screen address, $ff820a,
; $ff820e, $ff8210, $ff8265, the horizontal ($ff8282-$ff8290: HHT HBB HBE HDB HDE HSS HFS HEE)
; and vertical ($ff82a2-$ff82ac: VFT VBB VBE VDB VDE VSS) timings, $ff82c0 (VCO), $ff82c2 (VDM:
; line doubling, interlace) and the shift mode ($ff8260 ST, $ff8266 Falcon). Order and waits of
; the Videl save / restore of Miro Kropacek's (mikrosk) ScummVM Atari backend
; (backends/graphics/atari/atari-graphics-asm.S, 2023), after FreeMiNT: the registers just after
; a VBL; a mode of the ST shifter (HHT <= $b0, ScummVM's test: ST low, ST medium and the Falcon's
; 4-colour modes, whose shift mode is $ff8260): $ff8266, then $ff8260, then $ff82c2, $ff8210 and
; $ff820e again (writing $ff8260 changes them); a Falcon mode (2, 16, 256 colours, true colour, ST
; high): $ff8266 cleared at a VBL and written at the next one (otherwise monochrome sync errors on
; a real Falcon: Draco / Yescrew). Also gives back SVGA modes (Screenblaster, Blowup) that
; VsetMode(-1) does not describe. (Until 2026-12-06: 17 words at shifted offsets: $ff82a0, the
; read-only VFC counter, written back; HSS and $ff82c2 never; $ff8266 written last, outside a VBL,
; $ff8260 never: from a 4-colour desktop (ST medium, Falcon 4 colours) the Videl was left reading
; 4 planes, the desktop scrambled, seen under Hatari too; testers 2026-12-06: the desktop's
; resolution not given back on a real Falcon, even booted with Control.)
VS_BASE		equ	0			; 3 bytes: $ff8201, $ff8203, $ff820d
VS_SYNC		equ	3			; $ff820a (byte)
VS_OFF		equ	4			; $ff820e
VS_WRAP		equ	6			; $ff8210
VS_HSCR		equ	8			; $ff8265 (byte)
VS_ST		equ	9			; $ff8260 (byte)
VS_SP		equ	10			; $ff8266
VS_H		equ	12			; $ff8282-$ff8290 (8 words)
VS_V		equ	28			; $ff82a2-$ff82ac (6 words)
VS_VCO		equ	40			; $ff82c0
VS_VDM		equ	42			; $ff82c2
VS_STM		equ	44			; -1: a mode of the ST shifter (HHT <= $b0), 0: a Falcon mode
VS_SIZE		equ	46
; Changes d0, a0-a2.
save_videl:
	lea	videl_saved,a1
	move.b	$ffff8201.w,VS_BASE(a1)
	move.b	$ffff8203.w,VS_BASE+1(a1)
	move.b	$ffff820d.w,VS_BASE+2(a1)
	move.b	$ffff820a.w,VS_SYNC(a1)
	move.w	$ffff820e.w,VS_OFF(a1)
	move.w	$ffff8210.w,VS_WRAP(a1)
	move.b	$ffff8265.w,VS_HSCR(a1)
	move.b	$ffff8260.w,VS_ST(a1)
	move.w	$ffff8266.w,VS_SP(a1)
	lea	$ffff8282.w,a0
	lea	VS_H(a1),a2
	moveq	#8-1,d0
.h:	move.w	(a0)+,(a2)+
	dbra	d0,.h
	lea	$ffff82a2.w,a0
	moveq	#6-1,d0
.v:	move.w	(a0)+,(a2)+
	dbra	d0,.v
	move.w	$ffff82c0.w,VS_VCO(a1)
	move.w	$ffff82c2.w,VS_VDM(a1)
	cmp.w	#$b0,$ffff8282.w	; HHT <= $b0: a mode of the ST shifter
	sle	d0
	ext.w	d0
	move.w	d0,VS_STM(a1)
	rts

; Write back the Videl state saved by save_videl (Falcon only, supervisor mode, interrupts on:
; Vsync). Preserves the registers.
restore_videl:
	movem.l	d0-d2/a0-a2,-(sp)
	bsr	.vbl			; just after a VBL (ScummVM: "avoid flickering")
	lea	videl_saved,a1
	move.b	VS_BASE(a1),$ffff8201.w	; screen address (high, middle, then low)
	move.b	VS_BASE+1(a1),$ffff8203.w
	move.b	VS_BASE+2(a1),$ffff820d.w
	lea	VS_H(a1),a2
	lea	$ffff8282.w,a0
	moveq	#8-1,d0
.h:	move.w	(a2)+,(a0)+
	dbra	d0,.h
	lea	$ffff82a2.w,a0
	moveq	#6-1,d0
.v:	move.w	(a2)+,(a0)+
	dbra	d0,.v
	move.w	VS_VCO(a1),$ffff82c0.w
	move.w	VS_VDM(a1),$ffff82c2.w
	move.w	VS_OFF(a1),$ffff820e.w
	move.w	VS_WRAP(a1),$ffff8210.w
	move.b	VS_SYNC(a1),$ffff820a.w
	move.b	VS_HSCR(a1),$ffff8265.w
	tst.w	VS_STM(a1)
	beq.s	.falc
	move.w	VS_SP(a1),$ffff8266.w	; ST shifter: Falcon shift, ST shift, then what it changed
	move.b	VS_ST(a1),$ffff8260.w
	move.w	VS_VDM(a1),$ffff82c2.w
	move.w	VS_OFF(a1),$ffff820e.w
	move.w	VS_WRAP(a1),$ffff8210.w
	bra.s	.f
.falc:	bsr.s	.vbl			; Falcon mode: $ff8266 cleared at a VBL, written at the next
	clr.w	$ffff8266.w
	bsr.s	.vbl
	move.w	videl_saved+VS_SP,$ffff8266.w
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts
.vbl:	move.w	#37,-(sp)		; Vsync
	trap	#14
	addq.l	#2,sp
	rts

; The desktop's palettes saved at startup (Falcon), written back last at the exit, once its mode
; is back (a palette saved by the game in its own mode is not the desktop's: in true colour,
; colour 0 is the border). Changes d0, a0-a1.
desk_pal_restore:
	lea	desk_pal,a0
	lea	$ffff9800.w,a1
	move.w	#255,d0
.c:	move.l	(a0)+,(a1)+
	dbra	d0,.c
	lea	$ffff8240.w,a1
	moveq	#15,d0
.c2:	move.w	(a0)+,(a1)+
	dbra	d0,.c2
	rts

; Exit cleanup: the crossbar (sound matrix, clocks, DMA modes) saved at start-up, given back at exit
save_crossbar:
	lea	old_crossbar,a0
	move.w	$ffff8930.w,(a0)+
	move.w	$ffff8932.w,(a0)+
	move.w	$ffff8934.w,(a0)+
	move.w	$ffff8936.w,(a0)+
	move.w	$ffff8938.w,(a0)+
	move.w	$ffff893a.w,(a0)+
	move.w	$ffff8920.w,(a0)+
	rts
restore_crossbar:
	lea	old_crossbar,a0
	move.w	(a0)+,$ffff8930.w
	move.w	(a0)+,$ffff8932.w
	move.w	(a0)+,$ffff8934.w
	move.w	(a0)+,$ffff8936.w
	move.w	(a0)+,$ffff8938.w
	move.w	(a0)+,$ffff893a.w
	move.w	(a0)+,$ffff8920.w
	rts

; 2026-10-23) ; logic and music at 60 ticks per second. 25 VBLs counted on the Timer C (200 Hz :
; 100 at 50 Hz, 83 at 60 Hz) : at 60 Hz, vbl_60 = 1, as in VGA (clock50, vsync). ~0.5 s at the
; launch. -DVBL_60 : (test) vbl_60 forced ; -DNO_VBL_MEASURE : none.
measure_vbl:
	ifd	NO_VBL_MEASURE		; (test : the former behaviour)
	rts
	endif
	ifd	VBL_60
	move.w	#1,vbl_60
	endif
	ifd	TEST_VBL_MEASURE		; (test in VGA under Hatari : the measure must find 60 Hz again)
	clr.w	vbl_60
	endif
	tst.w	vbl_60
	bne.s	.f
	movem.l	d0-d1,-(sp)
	move.l	$462.w,d0
.a:	cmp.l	$462.w,d0		; start of a VBL
	beq.s	.a
	move.l	$4ba.w,d1
	move.l	$462.w,d0
	add.l	#25,d0
.b:	cmp.l	$462.w,d0
	bhi.s	.b
	move.l	$4ba.w,d0
	sub.l	d1,d0
	move.l	d0,vbl_measured
	cmp.l	#92,d0
	bhs.s	.r
	move.w	#1,vbl_60
.r:
	ifd	TEST_VBL_MEASURE		; (result at $3e0 : measure.l, vbl_60.w ; scripts/memtrace.sh)
	move.l	vbl_measured,$3e0.w
	move.w	vbl_60,$3e4.w
	endif
	movem.l	(sp)+,d0-d1
.f:	rts

; Wait for the VBL (Vsync). In VGA (60 Hz) : one more VBL if no tick of 50 Hz (clock50)
; has passed since the previous return : 50 returns per second, always at a VBL (the
; loops counting the vsyncs keep their duration ; one VBL in 6 is skipped).
vsync:
	ifd	QUIT_KEY
	bsr	quit_poll
	endc
	move.w	#37,-(sp)
	trap	#14
	addq.l	#2,sp
	tst.w	vbl_60
	beq.s	.f
	bsr.s	clock50
	cmp.l	vsync_tick,d0
	bne.s	.t
	move.w	#37,-(sp)
	trap	#14
	addq.l	#2,sp
	bsr.s	clock50
.t:	move.l	d0,vsync_tick
.f:	rts

; d0.l = the game's clock at 50 Hz : VBL counter ($462) in RGB/TV (PAL : 50 Hz) ; in VGA
; (60 Hz), the system's 200 Hz counter ($4ba, Timer C) / 4. (Only modifies d0.)
clock50:
	tst.w	vbl_60
	bne.s	.vga
	move.l	$462.w,d0
	rts
.vga:	move.l	$4ba.w,d0
	lsr.l	#2,d0
	rts

; Key available ? (Cconis) -> d0 = -1 if so, 0 else
key_pressed:
	move.w	#11,-(sp)
	trap	#1
	addq.l	#2,sp
	tst.w	d0
	rts

; Convert d0.w (0..65535) to decimal ASCII at address a0 (advances a0)
utoa:
	movem.l	d1-d2/a1,-(sp)
	lea	.tmp+6,a1
	and.l	#$ffff,d0
.div:	divu	#10,d0
	swap	d0
	add.b	#'0',d0
	move.b	d0,-(a1)
	clr.w	d0
	swap	d0
	tst.w	d0
	bne.s	.div
.cpy:	move.b	(a1)+,(a0)+
	cmp.l	#.tmp+6,a1
	bne.s	.cpy
	movem.l	(sp)+,d1-d2/a1
	rts
.tmp:	ds.b	6

; Wait for a key (Crawcin)
wait_key:
	move.w	#7,-(sp)
	trap	#1
	addq.l	#2,sp
	rts

; Command line (Pexec's, e.g. SEQUENCE.PRG ; log_name, kept by start) = a file name : exit_msg added at
; its end (created if needed) -> d0 = 1, else 0 (flags set).
exit_log:
	tst.b	log_name
	beq	.no
	move.w	#1,-(sp)		; Fopen(name, write)
	pea	log_name
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bpl.s	.o
	clr.w	-(sp)			; Fcreate(name, 0)
	pea	log_name
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
.o:	move.w	d0,d3
	move.w	#2,-(sp)		; Fseek(0, h, end)
	move.w	d3,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	exit_msg,a0
	move.l	a0,a1
.l:	tst.b	(a1)+
	bne.s	.l
	sub.l	a0,a1
	subq.l	#1,a1
	move.l	a0,-(sp)		; Fwrite(h, length, message)
	move.l	a1,-(sp)
	move.w	d3,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d3,-(sp)		; Fclose(h)
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	moveq	#1,d0
	rts
.no:	moveq	#0,d0
	rts

	section	bss

old_phys:	ds.l	1
old_log:	ds.l	1
screen:		ds.l	1
old_ssp:	ds.l	1
old_conterm:	ds.w	1		; (a byte) the TOS's conterm ($484) at the start
mfull_done:	ds.b	1		; machine_full : measured
mfull_flag:	ds.b	1		; machine_full : accelerated
exit_msg:	ds.l	1
exit_wait:	ds.w	1		; 1 : wait for a key after the exit message
vsync_tick:	ds.l	1		; (vsync in VGA) clock50 at the previous return
vga_margin:	ds.l	1		; bytes shown before the screen (VGA : centred image), else 0
old_mode:	ds.w	1
videl_saved:	ds.b	VS_SIZE		; the desktop's Videl state (save_videl)
desk_pal:	ds.l	256+8		; (Falcon) the desktop's Videl palette, then its ST palette
videl_mode:	ds.w	1		; the program's mode (VSETMODE_MODE adapted to the monitor)
vga_monitor:	ds.w	1		; 1 : VGA monitor (mon_type = 2)
vbl_measured:	ds.l	1		; Timer C (200 Hz) during 25 VBLs at the launch (measure_vbl ; 0 in VGA)
vbl_60:		ds.w	1		; 1 : VBL at ~60 Hz (VGA, TT) : clock50 on the Timer C
machine_tt:	ds.w	1		; 1 : TT (cookie _MCH)
basepage:	ds.l	1
log_name:	ds.b	64		; (exit_log)
mx_mode:	ds.w	1		; Mxalloc mode of alloc_stram (0, except alloc_margin_tt)
old_rez:	ds.w	1		; (restoring : 3 = Falcon, else the TT's resolution)
palette_addr:	ds.l	1		; colour registers (Falcon : $ff9800 ; TT : pal_shadow)
tt_scanlines:	ds.w	1		; 1 : scanlines (one line in two : mode SCANLINES)
fast_active:	ds.w	1		; 1 : drawing into buffers in fast memory (fast_to_st)
fast_buf1:	ds.l	1		; buffers in fast memory
fast_buf2:	ds.l	1
fast_st1:		ds.l	1		; their screens in ST-RAM
fast_st2:		ds.l	1
fast_before:	ds.l	1		; bytes before a buffer's address (margins)
fast_total:	ds.l	1		; size of a buffer, margins included
tt_visible:	ds.l	1		; TT low screens (shown, hidden)
tt_hidden:	ds.l	1
tt_vbl_old:	ds.l	1
pal_shadow:	ds.l	256		; TT : palette in the Videl's format (converted by tt_vbl)
pal_stage:	ds.l	256		; TT : the palette of the screen given by tt_show, for tt_vbl
tt_pal_src:	ds.l	1		; TT : palette staged for the next tt_show (Videl's format)
tt_pal_staged:	ds.b	1		; TT : -1 : tt_pal_src to give with the next screen
tt_pal_flip:	ds.b	1		; TT : -1 : pal_stage to take at the next VBL
tt_pal_saved:	ds.w	256		; TT : the system's palette
cpu_type:	ds.w	1		; 30, 40 or 60 (read_cpu)
old_vbl70:	ds.l	1		; (exit cleanup)
old_crossbar:	ds.w	7
		ds.b	4096
stack_top:

	section	text
