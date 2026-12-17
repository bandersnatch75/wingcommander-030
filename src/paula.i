; paula.i - ProTracker MOD player for the Falcon030, DSP Paula emulation (snd_card = 3).
;
; 4-channel ProTracker sequencer on the 68030 ; the DSP (pa_dsp.a56, adapted from the
; atari-port-kit's son.a56) resamples and mixes the 4 voices at 32780 Hz via SSI.
; All samples streamed through the host port (no resident samples in the DSP's P-memory).
;
; Data : paula.bin (make_paula.py : 41 MODs from the Amiga CD32 version, pieces 0x00-0x28).
; The game's calls : pa_table (sound.i snd_hook, snd_card = 3), same interface as the MT-32
; and the AdLib. The sequencer tick : pa_timer, called from mu_timer at 59.94 Hz.
; BPM accumulator for correct ProTracker tempo (50 ticks/s at 125 BPM).
;
; Effects found in the 41 Wing Commander MODs (by frequency) :
;   Axx (28127), Cxx (1700), Fxx (809), 3xx (288), 4xx (225), E9x (106),
;   6xx (104), EBx (98), Dxx (90), 0xx (34), 1xx (21), Bxx (9), 2xx (5).

PA_RATE		equ	32780		; DSP output rate (25175000 / 256 / 3)
PA_AMIGA_CLK	equ	3546895		; Amiga PAL clock
PA_K		equ	1815345440	; PA_AMIGA_CLK * 2^24 / PA_RATE : step (0.24) = PA_K / period
PA_N_PIECES	equ	41
PA_DIVISEUR	equ	2		; crossbar prescale ($ff8935 : n -> /(n+1) -> 32780 Hz)
PA_BPM_THRESH	equ	300		; BPM accumulator threshold (~60 Hz * 5 ticks)
PA_ISR		equ	$ffffa202	; DSP host port : bit 0 received, bit 1 transmitter free
PA_DATA		equ	$ffffa204
PA_PER_MIN	equ	113		; minimum period (B-3)
PA_PER_MAX	equ	856		; maximum period (C-1)

; Channel state (4 channels)
		rsreset
PA_CH_ACT:	rs.w	1	; voice triggered (active)
PA_CH_START:	rs.w	1	; just (re)started this tick
PA_CH_SMP:	rs.l	1	; sample data base pointer
PA_CH_LEN:	rs.l	1	; sample length (bytes)
PA_CH_LOOP:	rs.l	1	; loop start (absolute pointer)
PA_CH_LLEN:	rs.l	1	; loop length (bytes ; always >= 2)
PA_CH_POS:	rs.l	1	; current byte position (pointer, for streaming)
PA_CH_REM:	rs.l	1	; bytes remaining in current segment
PA_CH_FRAC:	rs.l	1	; fractional position (24 bits, for the DSP)
PA_CH_PERIOD:	rs.w	1	; current period (modified by porta, arpeggio)
PA_CH_VOL:	rs.w	1	; current volume (0-64)
PA_CH_SAMPN:	rs.w	1	; sample number (1-31, 0 = none)
PA_CH_NPER:	rs.w	1	; note period (unmodified, for arpeggio)
PA_CH_TARGET:	rs.w	1	; portamento target period (3xx)
PA_CH_PSPEED:	rs.w	1	; portamento / porta speed
PA_CH_VIBCMD:	rs.w	1	; vibrato speed:depth (4xx)
PA_CH_VIBPOS:	rs.w	1	; vibrato position (0-63)
PA_CH_VSLIDE:	rs.w	1	; volume slide parameter (Axx / 5xx / 6xx)
PA_CH_FTUNE:	rs.w	1	; finetune (0-15)
PA_CH_EFFECT:	rs.w	1	; current effect number (0-$f, for per-tick)
PA_CH_EPARAM:	rs.w	1	; current effect parameter
PA_CH_ONCE:	rs.w	1	; sound effect played once : off at its end, no loop (0 : MOD voices)
PA_CH_SIZE:	rs.w	0	; = 58

; Sample info (31 entries)
		rsreset
PA_SI_PTR:	rs.l	1	; sample data pointer
PA_SI_LEN:	rs.l	1	; length in bytes
PA_SI_LOOP:	rs.l	1	; loop start pointer
PA_SI_LLEN:	rs.l	1	; loop length in bytes
PA_SI_VOL:	rs.w	1	; default volume (0-64)
PA_SI_FTUNE:	rs.w	1	; finetune (0-15)
PA_SI_SIZE:	rs.w	0	; = 20

; Sequencer state
		rsreset
PA_SQ_ORDER:	rs.w	1
PA_SQ_ROW:	rs.w	1
PA_SQ_TICK:	rs.w	1
PA_SQ_SPEED:	rs.w	1	; ticks per row (default 6)
PA_SQ_TEMPO:	rs.w	1	; BPM (default 125)
PA_SQ_ORDERS:	rs.w	1	; song length
PA_SQ_PLAYING:	rs.w	1
PA_SQ_BREAK:	rs.w	1	; pattern break target (-1 = none)
PA_SQ_JUMP:	rs.w	1	; position jump (-1 = none)
PA_SQ_LROW:	rs.w	1	; pattern loop start row (E6x)
PA_SQ_LCNT:	rs.w	1	; pattern loop counter
PA_SQ_SIZE:	rs.w	0	; = 22

; MOD offsets
PA_MOD_SONGLEN	equ	950
PA_MOD_ORDERS	equ	952
PA_MOD_PATTERNS	equ	1084
PA_SINFO	equ	30		; bytes per sample header in MOD
PA_MOD_SAMPLES	equ	20		; offset of sample headers

	include	"pa_dsp_dsp.i"

	section	text

; ---- DSP host port I/O ----
pa_dsp_write:
	btst	#1,PA_ISR.w
	beq.s	pa_dsp_write
	move.l	d0,PA_DATA.w
	rts
pa_dsp_read:
	btst	#0,PA_ISR.w
	beq.s	pa_dsp_read
	move.l	PA_DATA.w,d0
	and.l	#$ffffff,d0
	rts

; ---- Install ----
; Crossbar : DSP transmitter -> DAC at 32780 Hz. DSP program loaded. State cleared.
pa_install:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	pa_matrix,a0
	move.w	$ffff8930.w,(a0)+
	move.w	$ffff8932.w,(a0)+
	move.w	$ffff8934.w,(a0)+
	move.w	$ffff8936.w,(a0)+
	move.w	$ffff8938.w,(a0)+
	move.w	$ffff893a.w,(a0)+
	move.w	$ffff8920.w,(a0)+
	move.w	#$0091,$ffff8930.w	; source : DSP transmitter, 25 MHz
	move.w	#$2000,$ffff8932.w	; destination : DAC <- DSP
	move.b	#PA_DIVISEUR,$ffff8935.w
	move.b	#2,$ffff8937.w		; DAC : the matrix
	clr.w	$ffff8920.w		; one stereo track
	clr.b	$ffff8939.w
	clr.w	$ffff893a.w
	clr.w	-(sp)			; Dsp_ExecBoot(loader, 512 words), then the program through it
	move.l	#512,-(sp)		;  (Dsp_ExecProg needs the TOS's loader in the DSP : at the second
	pea	dg_loader		;  install, back to the introduction after the player's funeral, the
	move.w	#110,-(sp)		;  DSP still ran this program, which took the words for its own :
	trap	#14			;  the TOS waited for ever, a black screen ; loader.a56, as the AdLib)
	lea	12(sp),sp
	clr.b	$ffffa200.w		; (no interrupt of the host port on the 68030's side)
	lea	pa_dsp_code,a0
	move.w	#DSP_PA_DSP_WORDS-1,d1
.ld:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	pa_dsp_write
	dbra	d1,.ld
	moveq	#3,d0			; (the loader : the end, P:0)
	bsr	pa_dsp_write
	lea	pa_channels,a0		; clear channels
	move.w	#6*PA_CH_SIZE/2-1,d0
.cc:	clr.w	(a0)+
	dbra	d0,.cc
	lea	pa_seq,a0		; clear sequencer
	move.w	#PA_SQ_SIZE/2-1,d0
.cs:	clr.w	(a0)+
	dbra	d0,.cs
	clr.w	pa_accum
	clr.l	pa_mod
	ifd	PA_TRACE
	move.l	#pa_channels,$3b0.w
	move.l	#pa_seq,$3b4.w
	move.l	#pa_samples,$3b8.w
	move.l	paula_bin,$3bc.w
	endc
	moveq	#3,d0			; DSP : silence
	bsr	pa_dsp_write
	movem.l	(sp)+,d0-d2/a0-a2
	rts

; ---- Remove ----
pa_remove:
	movem.l	d0/a0,-(sp)
	moveq	#3,d0
	bsr	pa_dsp_write
	lea	pa_matrix,a0
	move.w	(a0)+,$ffff8930.w
	move.w	(a0)+,$ffff8932.w
	move.w	(a0)+,$ffff8934.w
	move.w	(a0)+,$ffff8936.w
	move.w	(a0)+,$ffff8938.w
	move.w	(a0)+,$ffff893a.w
	move.w	(a0)+,$ffff8920.w
	movem.l	(sp)+,d0/a0
	rts

; ---- Load a MOD ----
; d0.w = piece number (0-40) -> MOD parsed, channels reset, sequencer at row 0, tick 0.
pa_load_mod:
	movem.l	d1-d7/a0-a6,-(sp)
	; Deactivate all channels first (race safety : if Timer A fires during
	; the clear below, pa_dsp_tick sees inactive channels and skips them)
	lea	pa_channels,a0
	clr.w	PA_CH_ACT(a0)
	clr.w	PA_CH_ACT+PA_CH_SIZE(a0)
	clr.w	PA_CH_ACT+2*PA_CH_SIZE(a0)
	clr.w	PA_CH_ACT+3*PA_CH_SIZE(a0)
	move.l	paula_bin,a0
	and.l	#$ffff,d0
	cmp.l	(a0),d0
	bhs	.err
	lsl.l	#2,d0
	move.l	4(a0,d0.l),d0
	lea	(a0,d0.l),a1		; a1 = MOD data
	move.l	a1,pa_mod
	; Sample data start : after the patterns (max pattern + 1 patterns of 1024 bytes)
	moveq	#0,d1
	moveq	#0,d2
	move.b	PA_MOD_SONGLEN(a1),d2
	lea	PA_MOD_ORDERS(a1),a2
	subq.w	#1,d2
.mx:	moveq	#0,d3
	move.b	(a2)+,d3
	cmp.w	d3,d1
	bhi.s	.nm
	move.w	d3,d1
.nm:	dbra	d2,.mx
	addq.w	#1,d1
	move.l	d1,d3
	lsl.l	#8,d3
	lsl.l	#2,d3			; * 1024
	lea	PA_MOD_PATTERNS(a1),a3
	add.l	d3,a3			; a3 = sample data
	; 31 sample headers -> pa_samples (20 bytes each)
	lea	PA_MOD_SAMPLES(a1),a2
	lea	pa_samples,a4
	moveq	#31-1,d4
	move.l	a3,a5
.si:	moveq	#0,d5
	move.b	22(a2),d5
	lsl.w	#8,d5
	move.b	23(a2),d5
	add.w	d5,d5			; length in bytes
	move.l	a5,PA_SI_PTR(a4)
	move.l	d5,PA_SI_LEN(a4)
	moveq	#0,d6
	move.b	26(a2),d6
	lsl.w	#8,d6
	move.b	27(a2),d6
	add.w	d6,d6			; repeat offset in bytes
	moveq	#0,d7
	move.b	28(a2),d7
	lsl.w	#8,d7
	move.b	29(a2),d7
	add.w	d7,d7			; repeat length in bytes
	cmp.w	#2,d7
	bhi.s	.lp
	move.l	a5,PA_SI_LOOP(a4)	; no real loop : 2 bytes at sample start
	move.l	#2,PA_SI_LLEN(a4)
	bra.s	.nl
.lp:	lea	(a5,d6.l),a6
	move.l	a6,PA_SI_LOOP(a4)
	move.l	d7,PA_SI_LLEN(a4)
.nl:	moveq	#0,d6
	move.b	25(a2),d6		; default volume
	cmp.w	#64,d6
	bls.s	.vk
	moveq	#64,d6
.vk:	move.w	d6,PA_SI_VOL(a4)
	moveq	#0,d6
	move.b	24(a2),d6
	and.w	#$0f,d6
	move.w	d6,PA_SI_FTUNE(a4)
	add.l	d5,a5
	lea	PA_SINFO(a2),a2
	lea	PA_SI_SIZE(a4),a4
	dbra	d4,.si
	; Clear channels
	lea	pa_channels,a0
	move.w	#4*PA_CH_SIZE/2-1,d0
.cc:	clr.w	(a0)+
	dbra	d0,.cc
	; Reset sequencer
	lea	pa_seq,a0
	clr.w	PA_SQ_ORDER(a0)
	clr.w	PA_SQ_ROW(a0)
	clr.w	PA_SQ_TICK(a0)
	move.w	#6,PA_SQ_SPEED(a0)
	move.w	#125,PA_SQ_TEMPO(a0)
	moveq	#0,d0
	move.b	PA_MOD_SONGLEN(a1),d0
	move.w	d0,PA_SQ_ORDERS(a0)
	move.w	#1,PA_SQ_PLAYING(a0)
	move.w	#-1,PA_SQ_BREAK(a0)
	move.w	#-1,PA_SQ_JUMP(a0)
	clr.w	PA_SQ_LROW(a0)
	clr.w	PA_SQ_LCNT(a0)
	clr.w	pa_accum
	clr.l	pa_pos_count
	clr.w	pa_gate
	move.w	#-1,pa_gate_order
	move.l	snd_a5,a5
	clr.w	MU_OVER(a5)
	bsr	pa_process_row
	movem.l	(sp)+,d1-d7/a0-a6
	rts
.err:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; ---- Timer (called from mu_timer at 59.94 Hz in place of mu_c129 when snd_card = 3) ----
pa_timer:
	move.l	snd_a5,a5
	tst.w	MU_CARD(a5)
	beq	.r
	addq.l	#1,pa_pos_count
	ifd	PA_TRACE		; (VOLPT : Timer A ticks at $3e0, order.row at $3e4, speed.tempo at $3e8,
	addq.l	#1,$3e0.w		;  last N at $3ec ; ZONE='$3e0-$3f0' scripts/memtrace.sh)
	lea	pa_seq,a0
	move.w	PA_SQ_ORDER(a0),$3e4.w
	move.w	PA_SQ_ROW(a0),$3e6.w
	move.w	PA_SQ_SPEED(a0),$3e8.w
	move.w	PA_SQ_TEMPO(a0),$3ea.w
	endc
	; Fade
	tst.w	MU_FADE(a5)
	beq.s	.nf
	tst.w	MU_OVER(a5)
	bne.s	.nf
	move.w	MU_FADE(a5),d0
	add.w	d0,MU_FADEL(a5)
	bpl.s	.fv
	clr.w	MU_FADE(a5)
	tst.w	MU_NOSTOP(a5)
	bne.s	.fs
	bsr	pa_do_stop
.fs:	move.w	MU_VOLT(a5),d0
	move.w	d0,MU_VOL(a5)
	bra.s	.nf
.fv:	move.w	MU_FADEL(a5),d0
	asr.w	#8,d0
	muls.w	MU_VOLT(a5),d0
	asr.w	#7,d0
	bpl.s	.fvp
	clr.w	d0
.fvp:	move.w	d0,MU_VOL(a5)
.nf:	; MU_OVER : play the queued piece
	tst.w	MU_OVER(a5)
	beq.s	.sq
	tst.l	MU_NEXT(a5)
	beq.s	.sq
	move.l	MU_NEXT(a5),a0
	clr.l	MU_NEXT(a5)
	bsr	pa_play_addr
.sq:	; BPM accumulator : ProTracker ticks
	lea	pa_seq,a0
	tst.w	PA_SQ_PLAYING(a0)
	beq.s	.dsp
	tst.w	pa_gate
	beq.s	.bpm
	cmp.w	#2,pa_gate
	bne.s	.dsp
	clr.w	pa_gate
	bsr	pa_process_row
.bpm:	move.w	PA_SQ_TEMPO(a0),d0
	add.w	d0,d0
	add.w	d0,pa_accum
.tk:	cmp.w	#PA_BPM_THRESH,pa_accum
	blo.s	.dsp
	sub.w	#PA_BPM_THRESH,pa_accum
	bsr	pa_seq_tick
	bra.s	.tk
.dsp:	bsr	pa_dsp_tick
.r:	rts

; ---- Sequencer tick ----
pa_seq_tick:
	lea	pa_seq,a0
	move.w	PA_SQ_TICK(a0),d0
	addq.w	#1,d0
	cmp.w	PA_SQ_SPEED(a0),d0
	blo	.nt
	; New row
	clr.w	PA_SQ_TICK(a0)
	move.w	PA_SQ_BREAK(a0),d1
	bmi.s	.nb
	move.w	d1,PA_SQ_ROW(a0)
	move.w	#-1,PA_SQ_BREAK(a0)
	move.w	PA_SQ_JUMP(a0),d1
	bmi.s	.nj2
	move.w	d1,PA_SQ_ORDER(a0)
	move.w	#-1,PA_SQ_JUMP(a0)
	bra.s	.pr
.nj2:	move.w	PA_SQ_ORDER(a0),d1
	addq.w	#1,d1
	bra.s	.co
.nb:	move.w	PA_SQ_JUMP(a0),d1
	bmi.s	.nj
	move.w	d1,PA_SQ_ORDER(a0)
	clr.w	PA_SQ_ROW(a0)
	move.w	#-1,PA_SQ_JUMP(a0)
	bra.s	.pr
.nj:	move.w	PA_SQ_ROW(a0),d1
	addq.w	#1,d1
	cmp.w	#64,d1
	blo.s	.nr
	clr.w	d1
	move.w	PA_SQ_ORDER(a0),d2
	addq.w	#1,d2
	bra.s	.co2
.co:	cmp.w	PA_SQ_ORDERS(a0),d1
	blo.s	.no
	clr.w	d1
	bsr	pa_signal_over
.no:	move.w	d1,PA_SQ_ORDER(a0)
	bra.s	.pr
.co2:	cmp.w	PA_SQ_ORDERS(a0),d2
	blo.s	.noo
	clr.w	d2
	bsr	pa_signal_over
.noo:	move.w	d2,PA_SQ_ORDER(a0)
.nr:	move.w	d1,PA_SQ_ROW(a0)
.pr:	move.w	pa_gate_order,d1
	bmi.s	.ngt
	cmp.w	PA_SQ_ORDER(a0),d1
	bne.s	.ngt
	move.w	#1,pa_gate
	rts
.ngt:	bsr	pa_process_row
	rts
.nt:	move.w	d0,PA_SQ_TICK(a0)
	bsr	pa_tick_effects
	rts

pa_signal_over:
	move.l	snd_a5,a5
	move.w	#1,MU_OVER(a5)
	clr.l	MU_PIECE(a5)
	rts

; ---- Process row (tick 0) ----
pa_process_row:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	pa_mod,a1
	tst.l	a1
	beq	.done
	lea	pa_seq,a0
	moveq	#0,d0
	move.w	PA_SQ_ORDER(a0),d0
	lea	PA_MOD_ORDERS(a1),a2
	moveq	#0,d1
	move.b	(a2,d0.w),d1
	move.l	d1,d2
	lsl.l	#8,d2
	lsl.l	#2,d2			; * 1024
	moveq	#0,d3
	move.w	PA_SQ_ROW(a0),d3
	lsl.w	#4,d3			; * 16
	add.l	d3,d2
	lea	PA_MOD_PATTERNS(a1),a3
	add.l	d2,a3
	lea	pa_channels,a4
	moveq	#4-1,d7
.ch:	moveq	#0,d0
	move.b	(a3)+,d0
	moveq	#0,d1
	move.b	(a3)+,d1
	moveq	#0,d2
	move.b	(a3)+,d2
	moveq	#0,d3
	move.b	(a3)+,d3
	move.w	d0,d4			; sample number
	and.w	#$f0,d4
	move.w	d2,d5
	lsr.w	#4,d5
	and.w	#$0f,d5
	or.w	d5,d4
	and.w	#$0f,d0			; period
	lsl.w	#8,d0
	or.w	d1,d0
	and.w	#$0f,d2			; effect
	; Store effect for per-tick processing
	move.w	d2,PA_CH_EFFECT(a4)
	move.w	d3,PA_CH_EPARAM(a4)
	; ---- Sample ----
	tst.w	d4
	beq.s	.nos
	move.w	d4,PA_CH_SAMPN(a4)
	move.w	d4,d5
	subq.w	#1,d5
	mulu.w	#PA_SI_SIZE,d5
	lea	pa_samples,a5
	add.l	d5,a5
	move.l	PA_SI_PTR(a5),PA_CH_SMP(a4)
	move.l	PA_SI_LEN(a5),PA_CH_LEN(a4)
	move.l	PA_SI_LOOP(a5),PA_CH_LOOP(a4)
	move.l	PA_SI_LLEN(a5),PA_CH_LLEN(a4)
	move.w	PA_SI_VOL(a5),PA_CH_VOL(a4)
	move.w	PA_SI_FTUNE(a5),PA_CH_FTUNE(a4)
.nos:	; ---- Note ----
	; Tone portamento : note sets target, does not trigger
	cmp.b	#3,d2
	beq.s	.porta
	cmp.b	#5,d2
	beq.s	.porta
	tst.w	d0
	beq.s	.nop
	move.w	d0,PA_CH_PERIOD(a4)
	move.w	d0,PA_CH_NPER(a4)
	move.l	PA_CH_SMP(a4),PA_CH_POS(a4)
	move.l	PA_CH_LEN(a4),PA_CH_REM(a4)
	ifd	PA_TRACE
	tst.l	PA_CH_REM(a4)
	bne.s	.rok
	addq.w	#1,$3cc.w
	cmp.w	#1,$3cc.w
	bne.s	.rok
	move.l	$3e0.w,$3c0.w		; Timer A ticks at first LEN=0 trigger
	move.w	PA_SQ_ORDER(a0),$3c4.w	; order (a0 = pa_seq)
	move.w	PA_SQ_ROW(a0),$3c6.w	; row
	move.w	d7,$3c8.w		; 3-d7 = channel
	move.w	PA_CH_SAMPN(a4),$3ca.w	; sample number in channel state
.rok:
	endc
	clr.l	PA_CH_FRAC(a4)
	move.w	#1,PA_CH_ACT(a4)
	move.w	#1,PA_CH_START(a4)
	clr.w	PA_CH_VIBPOS(a4)
	bra.s	.nop
.porta:	tst.w	d0
	beq.s	.nop
	move.w	d0,PA_CH_TARGET(a4)
.nop:	; ---- Tick-0 effects ----
	bsr	pa_effect_0
	lea	PA_CH_SIZE(a4),a4
	dbra	d7,.ch
.done:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ---- Tick-0 effects ---- (d2 = effect, d3 = param, a4 = channel, a0 = pa_seq)
pa_effect_0:
	cmp.b	#3,d2
	beq.s	.e3
	cmp.b	#4,d2
	beq.s	.e4
	cmp.b	#$a,d2
	beq.s	.ea
	cmp.b	#6,d2
	beq.s	.ea
	cmp.b	#$b,d2
	beq.s	.eb
	cmp.b	#$c,d2
	beq.s	.ec
	cmp.b	#$d,d2
	beq	.ed
	cmp.b	#$e,d2
	beq	.ee
	cmp.b	#$f,d2
	beq	.ef
	rts
.e3:	tst.b	d3			; 3xx : portamento speed
	beq.s	.r
	move.w	d3,PA_CH_PSPEED(a4)
.r:	rts
.e4:	tst.b	d3			; 4xx : vibrato speed:depth
	beq.s	.r
	move.w	d3,d5
	and.w	#$f0,d5
	beq.s	.v4d
	and.w	#$0f,PA_CH_VIBCMD(a4)
	or.w	d5,PA_CH_VIBCMD(a4)
.v4d:	move.w	d3,d5
	and.w	#$0f,d5
	beq.s	.r
	and.w	#$f0,PA_CH_VIBCMD(a4)
	or.w	d5,PA_CH_VIBCMD(a4)
	rts
.ea:	move.w	d3,PA_CH_VSLIDE(a4)	; Axx / 6xx : volume slide
	rts
.eb:	move.w	d3,PA_SQ_JUMP(a0)	; Bxx : position jump
	rts
.ec:	cmp.w	#64,d3			; Cxx : set volume
	bls.s	.vc
	moveq	#64,d3
.vc:	move.w	d3,PA_CH_VOL(a4)
	rts
.ed:	move.w	d3,d5			; Dxx : pattern break (BCD)
	lsr.w	#4,d5
	mulu.w	#10,d5
	and.w	#$0f,d3
	add.w	d5,d3
	cmp.w	#63,d3
	bls.s	.bd
	clr.w	d3
.bd:	move.w	d3,PA_SQ_BREAK(a0)
	rts
.ee:	move.w	d3,d5			; Exx : extended
	lsr.w	#4,d5
	and.w	#$0f,d3
	cmp.b	#6,d5
	beq.s	.e6
	cmp.b	#9,d5
	beq.s	.r			; E9x : retrigger (per-tick only)
	cmp.b	#$b,d5
	beq.s	.eeb
	rts
.e6:	tst.b	d3			; E6x : pattern loop
	bne.s	.e6l
	move.w	PA_SQ_ROW(a0),PA_SQ_LROW(a0)
	rts
.e6l:	tst.w	PA_SQ_LCNT(a0)
	bne.s	.e6d
	move.w	d3,PA_SQ_LCNT(a0)
	move.w	PA_SQ_LROW(a0),PA_SQ_BREAK(a0)
	rts
.e6d:	subq.w	#1,PA_SQ_LCNT(a0)
	beq.s	.r2
	move.w	PA_SQ_LROW(a0),PA_SQ_BREAK(a0)
.r2:	rts
.eeb:	sub.w	d3,PA_CH_VOL(a4)	; EBx : fine volume down
	bpl.s	.r2
	clr.w	PA_CH_VOL(a4)
	rts
.ef:	tst.b	d3			; Fxx : speed / tempo
	beq.s	.r2
	cmp.b	#$20,d3
	bhs.s	.tp
	move.w	d3,PA_SQ_SPEED(a0)
	rts
.tp:	move.w	d3,PA_SQ_TEMPO(a0)
	rts

; ---- Per-tick effects (ticks 1..speed-1) ----
pa_tick_effects:
	movem.l	d0-d6/a0-a4,-(sp)
	lea	pa_channels,a4
	lea	pa_seq,a0
	moveq	#4-1,d7
.ch:	move.w	PA_CH_EFFECT(a4),d2
	move.w	PA_CH_EPARAM(a4),d3
	tst.w	d2
	bne.s	.e1
	; 0xx : arpeggio
	tst.w	d3
	beq	.nx
	bsr	pa_arpeggio
	bra	.nx
.e1:	cmp.b	#1,d2
	bne.s	.e2
	; 1xx : portamento up
	move.w	PA_CH_PERIOD(a4),d0
	sub.w	d3,d0
	cmp.w	#PA_PER_MIN,d0
	bge.s	.p1
	move.w	#PA_PER_MIN,d0
.p1:	move.w	d0,PA_CH_PERIOD(a4)
	bra	.nx
.e2:	cmp.b	#2,d2
	bne.s	.e3
	; 2xx : portamento down
	move.w	PA_CH_PERIOD(a4),d0
	add.w	d3,d0
	cmp.w	#PA_PER_MAX,d0
	ble.s	.p2
	move.w	#PA_PER_MAX,d0
.p2:	move.w	d0,PA_CH_PERIOD(a4)
	bra	.nx
.e3:	cmp.b	#3,d2
	bne.s	.e4
	; 3xx : tone portamento
	bsr	pa_tone_porta
	bra	.nx
.e4:	cmp.b	#4,d2
	bne.s	.e5
	; 4xx : vibrato
	bsr	pa_vibrato_tick
	bra	.nx
.e5:	cmp.b	#5,d2
	bne.s	.e6
	; 5xx : tone porta + volume slide
	bsr	pa_tone_porta
	bsr	pa_vol_slide
	bra	.nx
.e6:	cmp.b	#6,d2
	bne.s	.ea
	; 6xx : vibrato + volume slide
	bsr	pa_vibrato_tick
	bsr	pa_vol_slide
	bra.s	.nx
.ea:	cmp.b	#$a,d2
	bne.s	.ee
	; Axx : volume slide
	bsr	pa_vol_slide
	bra.s	.nx
.ee:	cmp.b	#$e,d2
	bne.s	.nx
	; E9x : retrigger
	move.w	d3,d5
	lsr.w	#4,d5
	cmp.b	#9,d5
	bne.s	.nx
	and.w	#$0f,d3
	beq.s	.nx
	move.w	PA_SQ_TICK(a0),d0
	divu.w	d3,d0
	swap	d0
	tst.w	d0
	bne.s	.nx
	; Retrigger : reset position
	move.l	PA_CH_SMP(a4),PA_CH_POS(a4)
	move.l	PA_CH_LEN(a4),PA_CH_REM(a4)
	ifd	PA_TRACE
	tst.l	PA_CH_REM(a4)
	bne.s	.rrok
	addq.w	#1,$3cc.w
	cmp.w	#1,$3cc.w
	bne.s	.rrok
	move.l	$3e0.w,$3c0.w
	move.w	PA_SQ_ORDER(a0),$3c4.w
	move.w	PA_SQ_ROW(a0),$3c6.w
	move.w	d7,$3c8.w
	move.w	PA_CH_SAMPN(a4),$3ca.w
.rrok:
	endc
	clr.l	PA_CH_FRAC(a4)
	move.w	#1,PA_CH_START(a4)
.nx:	lea	PA_CH_SIZE(a4),a4
	dbra	d7,.ch
	movem.l	(sp)+,d0-d6/a0-a4
	rts

; Tone portamento : slide PA_CH_PERIOD toward PA_CH_TARGET at PA_CH_PSPEED
pa_tone_porta:
	move.w	PA_CH_TARGET(a4),d0
	beq.s	.r
	move.w	PA_CH_PERIOD(a4),d1
	move.w	PA_CH_PSPEED(a4),d4
	cmp.w	d0,d1
	bhi.s	.dn
	; Slide up (period increases toward target)
	add.w	d4,d1
	cmp.w	d0,d1
	blo.s	.ok
	move.w	d0,d1
	bra.s	.ok
.dn:	sub.w	d4,d1
	cmp.w	d0,d1
	bhi.s	.ok
	move.w	d0,d1
.ok:	move.w	d1,PA_CH_PERIOD(a4)
.r:	rts

; Volume slide : PA_CH_VSLIDE high nibble up, low nibble down
pa_vol_slide:
	move.w	PA_CH_VSLIDE(a4),d0
	move.w	d0,d1
	lsr.w	#4,d1			; up
	and.w	#$0f,d0			; down
	tst.w	d1
	beq.s	.dn
	add.w	d1,PA_CH_VOL(a4)
	cmp.w	#64,PA_CH_VOL(a4)
	ble.s	.vr
	move.w	#64,PA_CH_VOL(a4)
.vr:	rts
.dn:	sub.w	d0,PA_CH_VOL(a4)
	bpl.s	.vr
	clr.w	PA_CH_VOL(a4)
	rts

; Vibrato : oscillate (not applied to PA_CH_PERIOD ; used in pa_dsp_tick for the step)
pa_vibrato_tick:
	move.w	PA_CH_VIBCMD(a4),d0
	lsr.w	#4,d0
	and.w	#$0f,d0
	add.w	d0,PA_CH_VIBPOS(a4)
	and.w	#63,PA_CH_VIBPOS(a4)
	rts

; Arpeggio : cycle period through base, +x, +y semitones
pa_arpeggio:
	move.w	PA_SQ_TICK(a0),d0
	divu.w	#3,d0
	swap	d0			; d0.w = tick mod 3
	tst.w	d0
	beq.s	.base
	cmp.w	#1,d0
	beq.s	.x
	; y
	move.w	d3,d0
	and.w	#$0f,d0
	bra.s	.look
.x:	move.w	d3,d0
	lsr.w	#4,d0
	and.w	#$0f,d0
.look:	tst.w	d0
	beq.s	.base
	move.w	PA_CH_NPER(a4),d1
	bsr	pa_period_add
	move.w	d0,PA_CH_PERIOD(a4)
	rts
.base:	move.w	PA_CH_NPER(a4),PA_CH_PERIOD(a4)
	rts

; d1.w = base period, d0.w = semitones to add -> d0.w = new period
pa_period_add:
	movem.l	d1-d3/a1,-(sp)
	lea	pa_periods,a1
	moveq	#36-1,d2
	moveq	#0,d3
.l:	cmp.w	(a1,d3.w*2),d1
	bge.s	.f
	addq.w	#1,d3
	dbra	d2,.l
.f:	add.w	d0,d3
	cmp.w	#47,d3
	ble.s	.ok
	moveq	#47,d3
.ok:	move.w	(a1,d3.w*2),d0
	movem.l	(sp)+,d1-d3/a1
	rts

; ---- DSP tick : voice state + streaming ----
pa_dsp_tick:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	snd_a5,a5
	moveq	#1,d0			; command 1 = tick
	bsr	pa_dsp_write
	bsr	pa_dsp_read
	move.l	d0,d6			; d6 = N (frames to produce)
	ifd	PA_TRACE
	move.l	d6,$3ec.w
	endc
	move.l	paula_bin,a3		; a3 / a2 = data bounds for the current group
	move.l	paula_bin_end,a2
	lea	pa_channels,a4
	moveq	#4-1,d7
	bra.s	.vloop
.sfx_pass:
	move.l	sfx_bin,a3
	move.l	sfx_bin_end,a2
	moveq	#2-1,d7
.vloop:
.v:	tst.w	PA_CH_ACT(a4)
	beq	.inact
	; Validate channel state BEFORE any DSP communication
	tst.l	PA_CH_LLEN(a4)
	beq.s	.deact0
	move.l	PA_CH_POS(a4),d5
	cmp.l	a3,d5
	blo.s	.fixrem
	cmp.l	a2,d5
	bhs.s	.fixrem
	tst.l	PA_CH_REM(a4)
	bgt.s	.act
.fixrem:	; POS out of range or REM <= 0 : try to recover from LOOP
	ifd	PA_TRACE
	addq.w	#1,$3d4.w
	move.l	PA_CH_POS(a4),$3d8.w
	move.l	PA_CH_REM(a4),$3dc.w
	endc
	move.l	PA_CH_LOOP(a4),d5
	cmp.l	a3,d5
	blo.s	.deactf
	cmp.l	a2,d5
	bhs.s	.deactf
	tst.l	PA_CH_LLEN(a4)
	ble.s	.deactf
	move.l	PA_CH_LOOP(a4),PA_CH_POS(a4)
	move.l	PA_CH_LLEN(a4),PA_CH_REM(a4)
	ifd	PA_TRACE
	addq.w	#1,$3d6.w
	endc
	bra.s	.act
.deact0:
	ifd	PA_TRACE
	addq.w	#1,$3d0.w
	endc
	bra.s	.deact
.deactf:
	ifd	PA_TRACE
	addq.w	#1,$3d2.w
	endc
.deact:	clr.w	PA_CH_ACT(a4)
.inact:	moveq	#0,d0			; inactive : ctrl = 0
	bsr	pa_dsp_write
	bra	.nv
.act:
	ifd	SFX_TRACE		; (-DSFX_TRACE : ticks of a sound effect voice playing, $3e4)
	cmp.l	sfx_bin,a3
	bne.s	.atr
	addq.w	#1,$3e4.w
.atr:
	endc
	moveq	#6,d5			; ctrl = active + streamed
	tst.w	PA_CH_START(a4)
	beq.s	.ns
	bset	#0,d5			; start bit
	clr.w	PA_CH_START(a4)
.ns:	move.l	d5,d0
	bsr	pa_dsp_write
	; Step = PA_K / period (with vibrato offset)
	move.w	PA_CH_PERIOD(a4),d1
	; Vibrato : modify period for the step only
	cmp.w	#4,PA_CH_EFFECT(a4)
	beq.s	.vib
	cmp.w	#6,PA_CH_EFFECT(a4)
	bne.s	.nvib
.vib:	move.w	PA_CH_VIBPOS(a4),d0
	and.w	#31,d0
	lea	pa_sintab,a0
	moveq	#0,d2
	move.b	(a0,d0.w),d2		; sine value (0-255)
	move.w	PA_CH_VIBCMD(a4),d0
	and.w	#$0f,d0			; depth
	mulu.w	d0,d2
	lsr.w	#7,d2			; /128
	btst	#5,PA_CH_VIBPOS+1(a4)
	beq.s	.vadd
	sub.w	d2,d1			; pos >= 32 : subtract
	bra.s	.nvib
.vadd:	add.w	d2,d1			; pos < 32 : add
.nvib:	cmp.w	#PA_PER_MIN,d1
	bge.s	.pk
	move.w	#PA_PER_MIN,d1
.pk:	and.l	#$ffff,d1
	move.l	#PA_K,d0
	divu.l	d1,d0			; step (0.24)
	move.l	d0,d4			; d4 = step
	bsr	pa_dsp_write
	; Volume : (ch_vol * MU_VOL >> 8) << 16
	moveq	#0,d0
	move.w	PA_CH_VOL(a4),d0
	mulu.w	MU_VOL(a5),d0
	lsr.l	#8,d0
	cmp.l	#64,d0
	bls.s	.vok
	moveq	#64,d0
.vok:	swap	d0			; << 16 : DSP format (0.5 scale per voice)
	bsr	pa_dsp_write
	; Fraction
	move.l	PA_CH_FRAC(a4),d0
	bsr	pa_dsp_write
	; C = integer bytes to advance. d2:d1 = step * N + frac (two mulu.w for 68060)
	move.l	d4,d1
	move.l	d4,d2
	swap	d2
	mulu.w	d6,d1			; (step & $ffff) * N
	mulu.w	d6,d2			; (step >> 16) * N
	move.l	d2,d0
	swap	d0
	clr.w	d0
	clr.w	d2
	swap	d2
	add.l	d0,d1
	moveq	#0,d3
	addx.l	d3,d2
	add.l	PA_CH_FRAC(a4),d1
	addx.l	d3,d2
	move.l	d1,d0
	and.l	#$ffffff,d0
	move.l	d0,PA_CH_FRAC(a4)
	rol.l	#8,d1
	and.l	#$ff,d1
	lsl.l	#8,d2
	or.l	d2,d1
	move.l	d1,d4			; d4 = C
	move.l	d1,d0
	bsr	pa_dsp_write
	; Stream C+1 bytes (POS and REM validated above)
	move.l	PA_CH_POS(a4),a0
	move.l	PA_CH_REM(a4),d3
	moveq	#0,d1			; current host word
	moveq	#3,d2			; bytes left in word
.oct:	lsl.l	#8,d1
	move.b	(a0),d1
	subq.w	#1,d2
	bne.s	.ps
.att:	btst	#1,PA_ISR.w
	beq.s	.att
	move.l	d1,PA_DATA.w
	moveq	#0,d1
	moveq	#3,d2
.ps:	subq.l	#1,d4
	bmi.s	.foct
	addq.l	#1,a0
	subq.l	#1,d3
	bne.s	.oct
	ifd	SFX_TRACE		; (a sound effect voice at its end : looped, or silenced if played once, $3e0)
	cmp.l	sfx_bin,a3
	bne.s	.ltr
	addq.w	#1,$3e0.w
.ltr:
	endc
	tst.w	PA_CH_ONCE(a4)
	bne.s	.sil
	move.l	PA_CH_LOOP(a4),a0	; end : loop
	cmp.l	a3,a0			; bounds check on loop pointer
	blo.s	.lbad
	cmp.l	a2,a0
	blo.s	.lok
.lbad:	move.l	a3,a0			; corrupt loop : fall back to data start
.lok:	move.l	PA_CH_LLEN(a4),d3
	bne.s	.oct
	moveq	#2,d3			; safety : LLEN = 0 should not happen
	bra.s	.oct
.sil:	clr.w	PA_CH_ACT(a4)		; a sound effect played once is over : silence to the end of the
.sb:	lsl.l	#8,d1			;  tick (zero bytes), the voice off from the next one
	subq.w	#1,d2
	bne.s	.sp
.att3:	btst	#1,PA_ISR.w
	beq.s	.att3
	move.l	d1,PA_DATA.w
	moveq	#0,d1
	moveq	#3,d2
.sp:	subq.l	#1,d4
	bpl.s	.sb
.foct:	cmp.w	#3,d2
	beq.s	.fm
.dec:	lsl.l	#8,d1
	subq.w	#1,d2
	bne.s	.dec
.att2:	btst	#1,PA_ISR.w
	beq.s	.att2
	move.l	d1,PA_DATA.w
.fm:
	ifd	PA_TRACE
	tst.l	d3
	bne.s	.fmok
	addq.w	#1,$3ce.w
.fmok:
	endc
	move.l	a0,PA_CH_POS(a4)
	move.l	d3,PA_CH_REM(a4)
.nv:	lea	PA_CH_SIZE(a4),a4
	dbra	d7,.v
	cmp.l	sfx_bin,a3
	bne	.sfx_pass		; first pass done : switch to SFX
	ifd	PA_TRACE
	lea	pa_channels,a0
	move.w	PA_CH_ACT(a0),$3f0.w
	move.w	PA_CH_ACT+PA_CH_SIZE(a0),$3f2.w
	move.w	PA_CH_ACT+2*PA_CH_SIZE(a0),$3f4.w
	move.w	PA_CH_ACT+3*PA_CH_SIZE(a0),$3f6.w
	move.w	PA_CH_VOL(a0),$3f8.w
	move.w	PA_CH_VOL+PA_CH_SIZE(a0),$3fa.w
	move.w	PA_CH_VOL+2*PA_CH_SIZE(a0),$3fc.w
	move.w	PA_CH_VOL+3*PA_CH_SIZE(a0),$3fe.w
	endc
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; ---- High-level interface ----

; d0.w = piece number -> play at once
pa_play:
	movem.l	d0/a5,-(sp)
	bsr	pa_load_mod
	move.l	snd_a5,a5
	clr.l	MU_NEXT(a5)
	clr.w	MU_OVER(a5)
	clr.w	MU_FADE(a5)
	move.w	#$7fff,MU_FADEL(a5)
	movem.l	(sp)+,d0/a5
	rts

; a0 = MOD address -> play at once (for MU_NEXT)
pa_play_addr:
	movem.l	d0-d1/a0-a1,-(sp)
	move.l	a0,d1
	move.l	paula_bin,a1
	sub.l	a1,d1			; d1 = offset of MOD in paula_bin
	; Find piece number from offset
	move.l	(a1),d0			; number of pieces
	subq.l	#1,d0
.s:	move.l	4(a1,d0.l*4),d2
	cmp.l	d2,d1
	bhs.s	.f
	subq.l	#1,d0
	bpl.s	.s
	bra.s	.err
.f:	bsr	pa_play
	; Store piece address
	move.l	snd_a5,a5
	move.l	a0,MU_PIECE(a5)
.err:	movem.l	(sp)+,d0-d1/a0-a1
	rts

; Stop the player
pa_do_stop:
	movem.l	a0/a5,-(sp)
	lea	pa_channels,a0
	clr.w	PA_CH_ACT(a0)
	clr.w	PA_CH_ACT+PA_CH_SIZE(a0)
	clr.w	PA_CH_ACT+2*PA_CH_SIZE(a0)
	clr.w	PA_CH_ACT+3*PA_CH_SIZE(a0)
	lea	pa_seq,a0
	clr.w	PA_SQ_PLAYING(a0)
	move.l	snd_a5,a5
	move.w	#1,MU_OVER(a5)
	clr.l	MU_PIECE(a5)
	movem.l	(sp)+,a0/a5
	rts

; ---- Hook entries (pa_table, for snd_hook when snd_card = 3) ----
; a5 = snd_a5 (DGROUP), d1-d5/a0 = the game's arguments. Registers kept by snd_hook.

; d1.w = piece, d2.w = mode, d3.w = fade ticks
pa_7eeb:
	cmp.w	#-1,d1
	beq.s	.f
	tst.l	MU_NEXT(a5)
	bne.s	.f
	bsr	pa_piece
	cmp.l	MU_PIECE(a5),a0
	beq.s	.f
	move.l	a0,-(sp)
	tst.w	d2
	bne.s	.m1
	move.l	(sp)+,a0
	bsr	pa_play_addr
	bra.s	.f
.m1:	cmp.w	#1,d2
	bne.s	.m2
	move.l	(sp)+,a0
	moveq	#0,d0
	bsr	pa_c942
	bra.s	.f
.m2:	cmp.w	#2,d2
	bne.s	.m3
	move.l	(sp)+,a0
	move.w	d3,d0
	moveq	#0,d1
	bsr	pa_c8d6
	bra.s	.f
.m3:	cmp.w	#3,d2
	bne.s	.m4
	move.l	(sp)+,a0
	moveq	#4,d0
	bsr	pa_c942
	bra.s	.f
.m4:	addq.l	#4,sp
	cmp.w	#4,d2
	bne.s	.f
	move.w	d3,d0
	bsr	pa_c2ee
.f:	moveq	#1,d0
	rts

; d1.w = piece number -> a0 = MOD address in paula_bin
pa_piece:
	move.l	paula_bin,a0
	and.l	#$ffff,d1
	lsl.l	#2,d1
	move.l	4(a0,d1.l),d1
	add.l	d1,a0
	rts

; a0 = piece at once
pa_c8aa:
	move.l	a0,-(sp)
	moveq	#0,d0
	bsr	pa_c2ee
	clr.w	MU_FADE(a5)
	move.l	(sp)+,a0
	bsr	pa_play_addr
	rts

; a0 = piece after fade of d0.w ticks (0 = at once), d1.w = flags
pa_c8d6:
	move.w	d1,MU_FLAGS(a5)
	tst.w	MU_FADE(a5)
	bne.s	.a
	move.w	#$7fff,MU_FADEL(a5)
.a:	tst.w	d0
	beq.s	.z
	bsr	pa_step
	move.w	d0,MU_FADE(a5)
	move.l	a0,MU_NEXT(a5)
	clr.w	MU_NOSTOP(a5)
	clr.w	MU_ENDING(a5)
	rts
.z:	clr.w	MU_FADE(a5)
	clr.l	MU_NEXT(a5)
	bsr	pa_play_addr
	rts

; a0 = piece at end of current, d0.w = flags
pa_c942:
	move.l	a0,MU_NEXT(a5)
	move.w	#1,MU_QUEUE(a5)
	clr.w	MU_ENDING(a5)
	move.w	d0,MU_FLAGS(a5)
	rts

; d0.w = 0 at once, else fade in d0 ticks
pa_c2ee:
	and.w	#~2,MU_FLAGS(a5)
	tst.w	MU_CARD(a5)
	beq.s	.r
	tst.w	MU_FADE(a5)
	bne.s	.a
	move.w	#$7fff,MU_FADEL(a5)
.a:	clr.l	MU_NEXT(a5)
	tst.w	d0
	beq.s	.z
	bsr	pa_step
	move.w	d0,MU_FADE(a5)
	clr.w	MU_NOSTOP(a5)
	rts
.z:	clr.w	MU_FADE(a5)
	bsr	pa_do_stop
.r:	rts

; d0.w = ticks -> d0.w = fade step (-(0x8000/n))
pa_step:
	move.w	d0,d1
	move.l	#$8000,d0
	divu.w	d1,d0
	neg.w	d0
	rts

; 0x7f11 : stop
pa_7f11:
	moveq	#0,d0
	bra	pa_c2ee

; 0x7f2e : piece over?
pa_7f2e:
	moveq	#0,d0
	tst.w	MU_OVER(a5)
	beq.s	.f
	moveq	#1,d0
.f:	rts

; 0xc9cf : music on/off (d1.w)
pa_c9cf:
	tst.w	MU_CARD(a5)
	beq.s	.r
	moveq	#0,d0
	tst.w	d1
	beq.s	.b
	moveq	#1,d0
.b:	cmp.w	MU_ON(a5),d0
	beq.s	.r
	move.w	d1,MU_ON(a5)
	tst.w	d0
	bne.s	.r
	bsr	pa_do_stop
.r:	rts

; The briefing's pieces freed (0x18-0x1A)
pa_brief_free:
	moveq	#$18,d4
.l:	move.w	d4,d1
	bsr	pa_piece
	cmp.l	MU_PIECE(a5),a0
	beq.s	.s
	cmp.l	MU_NEXT(a5),a0
	beq.s	.s
	addq.w	#1,d4
	cmp.w	#$1a,d4
	bls.s	.l
	rts
.s:	moveq	#0,d0
	bra	pa_c2ee

pa_none:
	moveq	#0,d0
	rts

; ---- SFX player (pre-rendered PCM on DSP voices 4-5) ----

; d0.w = DGROUP record offset -> SFX index in d0.w, or -1
pa_sfx_lookup:
	sub.w	#SFX_BASE,d0
	blo.s	.nf
	lsr.w	#3,d0			; / 8
	cmp.w	#SFX_TABLE_COUNT,d0
	bhs.s	.nf
	rts
.nf:	moveq	#-1,d0
	rts

; d0.w = SFX index, d1.w = volume (0-127), d2.w = pan (0-127), d3.w = 1 looped (held until stopped),
; 0 played once -> start SFX on voices 4+5
pa_sfx_start:
	movem.l	d3-d6/a0-a2,-(sp)
	ifd	SFX_TRACE		; (sound effects started, $3e2 ; the last one's index, $3e6)
	addq.w	#1,$3e2.w
	move.w	d0,$3e6.w
	tst.w	d3			; (looped ones, $3e8 ; the last one's index, $3ea)
	beq.s	.tro
	addq.w	#1,$3e8.w
	move.w	d0,$3ea.w
.tro:
	endc
	tst.w	d3
	seq	d6			; d6 = once
	ext.w	d6
	move.l	sfx_bin,a0
	move.l	a0,a1
	addq.l	#4,a1
	and.l	#$ffff,d0
	lsl.l	#3,d0			; * 8 (entry size)
	add.l	d0,a1
	move.l	(a1)+,d3		; data offset from sfx_bin
	move.l	(a1),d4			; length
	lea	(a0,d3.l),a2		; PCM pointer
	; Volume : scale 0-127 -> 0-64 for the DSP (Paula convention)
	lsr.w	#1,d1
	cmp.w	#64,d1
	bls.s	.vok
	moveq	#64,d1
.vok:	; Pan -> left/right volume split
	move.w	d1,d3			; d3 = left vol
	move.w	d1,d5			; d5 = right vol
	cmp.w	#$40,d2
	beq.s	.center
	cmp.w	#$40,d2
	bhi.s	.rpan
	; Left-panned : left = full, right = pan * vol / 64
	mulu.w	d2,d5
	lsr.w	#6,d5
	bra.s	.center
.rpan:	; Right-panned : right = full, left = (127-pan) * vol / 64
	moveq	#$7f,d3
	sub.w	d2,d3
	mulu.w	d1,d3
	lsr.w	#6,d3
.center:
	; Voice 4 (left)
	lea	pa_channels+4*PA_CH_SIZE,a1
	move.l	a2,PA_CH_SMP(a1)
	move.l	d4,PA_CH_LEN(a1)
	move.l	a2,PA_CH_LOOP(a1)
	move.l	d4,PA_CH_LLEN(a1)
	move.l	a2,PA_CH_POS(a1)
	move.l	d4,PA_CH_REM(a1)
	clr.l	PA_CH_FRAC(a1)
	move.w	#SFX_PERIOD,PA_CH_PERIOD(a1)
	move.w	d3,PA_CH_VOL(a1)
	clr.w	PA_CH_EFFECT(a1)
	move.w	d6,PA_CH_ONCE(a1)
	move.w	#1,PA_CH_START(a1)
	move.w	#1,PA_CH_ACT(a1)
	; Voice 5 (right)
	lea	PA_CH_SIZE(a1),a1
	move.l	a2,PA_CH_SMP(a1)
	move.l	d4,PA_CH_LEN(a1)
	move.l	a2,PA_CH_LOOP(a1)
	move.l	d4,PA_CH_LLEN(a1)
	move.l	a2,PA_CH_POS(a1)
	move.l	d4,PA_CH_REM(a1)
	clr.l	PA_CH_FRAC(a1)
	move.w	#SFX_PERIOD,PA_CH_PERIOD(a1)
	move.w	d5,PA_CH_VOL(a1)
	clr.w	PA_CH_EFFECT(a1)
	move.w	d6,PA_CH_ONCE(a1)
	move.w	#1,PA_CH_START(a1)
	move.w	#1,PA_CH_ACT(a1)
	movem.l	(sp)+,d3-d6/a0-a2
	rts

pa_sfx_stop:
	lea	pa_channels+4*PA_CH_SIZE,a0
	clr.w	PA_CH_ACT(a0)
	clr.w	PA_CH_ACT+PA_CH_SIZE(a0)
	rts

; ---- Hook dispatch table ----
pa_table:
	dc.l	$7eeb,pa_7eeb,$7f11,pa_7f11,$7f2e,pa_7f2e,$c942,pa_7eeb_c942
	dc.l	$c8aa,pa_7eeb_c8aa,$c2ee,pa_7eeb_c2ee,$c9cf,pa_7eeb_c9cf
	dc.l	SND_BRIEF_FREE,pa_brief_free
	dc.l	$8a88,pa_8a88,$b76f,pa_sfx_b76f,$b724,pa_sfx_b724,$8494,pa_sfx_8494
	dc.l	$83f6,pa_sfx_83f6,$8465,pa_sfx_8465,$b4ce,pa_sfx_b4ce,$3f764,pa_none,$3f7b4,pa_none
	dc.l	0

; Wrappers (argument convention of snd_hook -> pa_* interface)
pa_7eeb_c942:
	sub.l	a0,a0
	tst.l	d1
	beq.s	.n
	subq.w	#1,d1
	bsr	pa_piece
.n:	move.w	d2,d0
	bra	pa_c942
pa_7eeb_c8aa:
	subq.w	#1,d1
	bsr	pa_piece
	bra	pa_c8aa
pa_7eeb_c2ee:
	move.w	d1,d0
	bra	pa_c2ee
pa_7eeb_c9cf:
	move.w	d1,d0
	bra	pa_c9cf

; SFX hook wrappers (called directly from snd_hook via pa_table with the raw
; call_snd arguments in d1-d5/a0, a5 = snd_a5)

; $8465 : sound effect (if $654) -> d0.l = handle (slot DGROUP offset, 0 = none)
; d1.w = record (DGROUP offset), d2.w = flags, d3.w = volume, d4.w = pan,
; d5.w = id, a0.w = priority
pa_sfx_8465:
	ifd	PA_TRACE
	addq.w	#1,$3c0.w		; count all $8465 calls
	move.w	d1,$3c8.w		; last d1 raw value
	endc
	tst.w	$654(a5)
	beq.s	.no
	ifd	PA_TRACE
	addq.w	#1,$3c2.w		; count calls with $654 enabled
	endc
	move.w	d1,-(sp)		; save DGROUP offset for the handle
	move.w	d1,d0
	ifd	PA_TRACE
	move.w	d0,$3ca.w		; d0 value passed to lookup
	endc
	bsr	pa_sfx_lookup		; d0 = SFX index or -1
	tst.w	d0
	bmi.s	.nf
	ifd	PA_TRACE
	addq.w	#1,$3c4.w		; count successful lookups
	move.w	d0,$3c6.w		; last SFX index
	endc
	moveq	#0,d5			; looped : a record of the chain held (flag 4) or played again
	moveq	#0,d6			;  (8), as music.i's mu_b1e6 ; else played once (flag 1 : the next
	move.w	(sp),d6			;  record)
	lea	(a5,d6.l),a1
	moveq	#SFX_TABLE_COUNT-1,d6
.ch:	moveq	#$c,d1
	and.b	(a1),d1
	bne.s	.lp
	btst	#0,(a1)
	beq.s	.go
	addq.l	#8,a1
	dbra	d6,.ch
	bra.s	.go
.lp:	moveq	#1,d5
.go:	move.w	d3,d1			; volume
	move.w	d4,d2			; pan
	move.w	d5,d3			; looped
	bsr	pa_sfx_start
	moveq	#0,d0
	move.w	(sp)+,d0		; handle = DGROUP record offset
	bne.s	.r
	moveq	#1,d0
.r:	rts
.nf:	addq.l	#2,sp
.no:	moveq	#0,d0
	rts

; $b724 : stop SFX : d1.l = slot (DGROUP offset, 0 = all), d2.w = id
pa_sfx_b724:
	bsr	pa_sfx_stop
	moveq	#0,d0
	rts

; $b76f : stop all sound effects
pa_sfx_b76f:
	bsr	pa_sfx_stop
	moveq	#0,d0
	rts

; $83f6 : stop SFX and clear the flight's handles
pa_sfx_83f6:
	bsr	pa_sfx_stop
	clr.l	$9152(a5)
	clr.l	$8d98(a5)
	moveq	#0,d0
	rts

; $8494 : stop a specific SFX : d1.w = slot, d2.w = segment, d3.w = id
pa_sfx_8494:
	tst.w	d1
	beq.s	.f
	bsr	pa_sfx_stop
.f:	moveq	#0,d0
	rts

; $b4ce : controller (volume, pan) of a playing SFX
pa_sfx_b4ce:
	moveq	#0,d0
	rts

; $8a88 : direct note (intro percussion) : d1.w = channel, d2.w = note, d3.w = velocity
pa_8a88:
	tst.w	d3
	beq.s	.off
	move.w	#SFX_TAP,d0
	moveq	#64,d1			; volume
	moveq	#$40,d2			; center pan
	moveq	#0,d3			; played once
	bsr	pa_sfx_start
	moveq	#0,d0
	rts
.off:	bsr	pa_sfx_stop
	moveq	#0,d0
	rts

; ---- Data ----
	section	data
	even

; Period table (3 octaves + 1 overflow, finetune 0, for arpeggio)
pa_periods:
	dc.w	856,808,762,720,678,640,604,570,538,508,480,453	; octave 1
	dc.w	428,404,381,360,339,320,302,285,269,254,240,226	; octave 2
	dc.w	214,202,190,180,170,160,151,143,135,127,120,113	; octave 3
	dc.w	107,101,95,90,85,80,76,71,67,64,60,57		; overflow

; Vibrato sine table (32 entries, 0-255)
pa_sintab:
	dc.b	0,24,49,74,97,120,141,161,180,197,212,224,235,244,250,253
	dc.b	255,253,250,244,235,224,212,197,180,161,141,120,97,74,49,24
	even

pa_dsp_code:
	incbin	"pa_dsp.dsp"
	even

	include	"sfx_tab.i"

	section	bss
	cnop	0,4
pa_mod:		ds.l	1		; current MOD data
pa_samples:	ds.b	31*PA_SI_SIZE	; 31 sample info entries
	cnop	0,4
pa_channels:	ds.b	6*PA_CH_SIZE	; 4 MOD + 2 SFX channel states
pa_seq:		ds.b	PA_SQ_SIZE	; sequencer state
pa_accum:	ds.w	1		; BPM accumulator
pa_pos_count:	ds.l	1		; Timer A ticks since piece start (intro sync)
pa_gate:	ds.w	1		; 1 = sequencer frozen (notes sustain, DSP keeps running)
pa_gate_order:	ds.w	1		; order at which to auto-gate (-1 = never)
pa_matrix:	ds.w	7		; saved crossbar matrix

	section	text
