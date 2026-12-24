; sound.i - the sound player of VOL.PRG : a Roland MT-32 on the Falcon's MIDI port (the original's path,
; 772C = 1 ; music.i : the sequencer and the sound effects of WC.EXE). The MIDI bytes : the ring of
; music.i, sent by the MIDI ACIA's interrupt (ikbd.i : midi_tx -> mu_tx ; the transmitter's interrupt on
; while bytes wait : mu_kick) ; the original's 60 Hz interrupt (0xc129) : Timer A at 59.94 Hz
; (2 457 600 / 200 / 205 ; mu_timer). The start : the original's 76 messages to the MT-32 (its display,
; 37 timbres and patches of WINGLDR.TIM : music.bin, make_music.py), each followed by 40 ms (the original :
; 240 ms, 18 s), on the screen of the machine (snd_mt32, before the video ; Esc : skipped) : ~6 s. The game's calls : call_snd (ia.i : the original's offset in d0,
; the arguments in d1-d5 / a0) -> snd_hook, the 60 Hz interrupt masked during each.
; Pieces : the blocks of MUSIC.MID, all in memory (the original : two buffers, loaded on demand ; 0x3f764,
; 0x3f7b4 : nothing here).

SND_LOG		equ	$30000		; (DEBUG_MEM : bytes logged)
SND_WAIT	equ	8		; ticks of 200 Hz after each start message (40 ms ; the original : 240 ms)
MFP_ISRA	equ	$fffffa0f
MFP_IMRA	equ	$fffffa13
VEC_TIMER_A	equ	$134
ACIA_TX_ON	equ	$b5		; MIDI ACIA : 8N1, /16, receiver's and transmitter's interrupts
ACIA_TX_OFF	equ	$95		; (the receiver's only : the TOS's setting)

SND_LOCK	macro				; the sequencer (Timer A) held off : its interrupt masked
	move.w	sr,-(sp)			;  (not the IPL : the keyboard ACIA must stay served,
	or.w	#$0700,sr			;  1.28 ms per byte of the mouse)
	bclr	#5,MFP_IMRA.w
	sne	-(sp)
	move.w	2(sp),sr
	endm
SND_UNLOCK	macro
	bsr	mu_kick
	tst.b	(sp)+
	beq.s	.\@
	bset	#5,MFP_IMRA.w
.\@:	move.w	(sp)+,sr
	endm

	section	text

; Installs the player (supervisor ; a5 = the state) : the sound's state (772C = 1 : Roland MT-32, as the
; original after its start 0xc4ae), Timer A, call_snd
snd_install:
	tst.b	snd_off				; (Esc during the MT-32's start : no sound for the session)
	bne.s	.n
	tst.w	snd_card			; (no sound chosen)
	bne.s	.i
.n:	rts
.i:	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a5,snd_a5
	lea	MU_SLOTS(a5),a0			; (the state of the DGROUP : bytes of the PC ; the words and
	move.w	#14*$20-1,d0			;  the longs : set here, 68000 order)
.c:	clr.b	(a0)+
	dbra	d0,.c
	move.w	snd_card,MU_CARD(a5)		; (1 the MT-32 ; 2 the AdLib : its writes through ad_buf to the DSP)
	move.w	#1,MU_FREE(a5)
	clr.w	MU_POS(a5)
	clr.w	MU_BRANCH(a5)
	move.w	#1,MU_ENDING(a5)
	move.w	#1,MU_ON(a5)
	move.w	#$100,MU_VOL(a5)
	move.w	#$100,MU_VOLT(a5)
	clr.l	MU_FADE(a5)			; (773C, 773E)
	clr.l	MU_NOSTOP(a5)			; (7740, 7742)
	clr.l	MU_NEXT(a5)
	clr.l	MU_PIECE(a5)
	move.l	#10000,MU_TICKT(a5)
	clr.l	MU_TIME(a5)
	move.w	#1,MU_OVER(a5)
	clr.w	MU_FLAGS(a5)
	clr.w	MU_NTRACKS(a5)
	clr.w	mu_head
	clr.w	mu_tail
	sf	mu_txon
	move.l	#mu_tx,midi_tx			; (the MT-32's start : snd_mt32, before the video)
	move.l	VEC_TIMER_A.w,snd_old_ta
	pea	mu_timer			; Xbtimer(Timer A, prescaler 200, 205 : 59.94 Hz)
	move.w	#205,-(sp)
	move.w	#7,-(sp)
	clr.w	-(sp)
	move.w	#31,-(sp)
	trap	#14
	lea	12(sp),sp
	move.l	snd_a5,a5
	move.l	#snd_hook,hook_snd
	SND_LOCK				; (the game's volume : 200, set by the original before the
	ifd	ADLIB				;  introduction)
	cmp.w	#2,snd_card
	bne.s	.a
	ifd	TT_GAME				; (the TT : no DSP ; the OPL2 on the 68030, the DMA sound)
	bsr	snd_dma_start
	ifd	O68_LOG
	move.l	#o68_lgw,$3e0.w
	move.l	#o68_lgo,$3e4.w
	move.l	#o68_lgw,$3e8.w
	move.l	#o68_lgo,$3ec.w
	endc
	move.w	#O68_EG,o68_rd
	bsr	opl68_init
	endc
	ifnd	TT_GAME
	bsr	snd_opl_start
	endc
	bsr	snd_adlib
.a:
	endc
	ifd	PAULA
	cmp.w	#3,snd_card
	bne.s	.pa
	bsr	pa_install
.pa:
	endc
	move.w	#$c8,d0
	bsr	mu_c985
	SND_UNLOCK
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Removes the player : the sound stopped (0xc622), the bytes sent, Timer A off, the MIDI ACIA as the
; TOS's
snd_remove:
	movem.l	d0-d2/a0-a2/a5,-(sp)
	tst.l	hook_snd
	beq.s	.f
	clr.l	hook_snd
	move.l	snd_a5,a5
	SND_LOCK
	bsr	mu_c622
	SND_UNLOCK
	ifd	ADLIB
	cmp.w	#2,snd_card
	bne.s	.a
	ifd	TT_GAME
	clr.b	$ffff8901.w			; (the TT : the DMA sound stopped)
	endc
	ifnd	TT_GAME
	bsr	snd_opl_stop
	endc
.a:
	endc
	ifd	PAULA
	cmp.w	#3,snd_card
	bne.s	.pa
	bsr	pa_remove
.pa:
	endc
	bsr	snd_flush
	move.w	#13,-(sp)			; Jdisint(Timer A)
	move.w	#26,-(sp)
	trap	#14
	addq.l	#4,sp
	move.l	snd_old_ta,VEC_TIMER_A.w
	clr.l	midi_tx
	move.b	#ACIA_TX_OFF,ACIA_MIDI.w
	sf	mu_txon
.f:	movem.l	(sp)+,d0-d2/a0-a2/a5
	rts

; The ring sent (at most 1 s : nothing connected, an emulator without MIDI)
snd_flush:
	move.l	$4ba.w,d1
	add.l	#200,d1
.w:	move.w	mu_tail,d0
	cmp.w	mu_head,d0
	beq.s	.f
	cmp.l	$4ba.w,d1
	bhi.s	.w
	move.w	mu_head,mu_tail
.f:	rts

	ifd	PRE_VIDEO
; The MT-32's start (pre_video : the TOS's text screen of hardware.i, before the game) : the 76 messages
; of music.bin by Midiws, each followed by SND_WAIT ticks of 200 Hz (the MT-32 needs ~40 ms after a long
; message ; the original waits 240 ms : 18 s) ; their number shown ; Esc : the rest skipped (no MT-32).
snd_mt32:
	movem.l	d3-d7/a4-a6,-(sp)
	move.w	mt_line,d0
	lea	snd_t_start(pc),a0
	bsr	mt_centre
	move.w	mt_line,d0
	addq.w	#1,d0
	lea	snd_t_esc(pc),a0
	bsr	mt_centre
	lea	music_bin,a4
	move.l	(a4),d0
	lsl.l	#2,d0
	move.l	4(a4,d0.l),d0
	lea	(a4,d0.l),a4
	move.w	(a4)+,d6			; messages
	moveq	#0,d5				; sent
.m:	bsr	mt_esc				; (Esc : at once, before each message)
	bne	.x
	move.w	(a4)+,d4			; length
	move.l	a4,-(sp)			; Midiws(length - 1, bytes)
	move.w	d4,d0
	subq.w	#1,d0
	move.w	d0,-(sp)
	move.w	#12,-(sp)
	trap	#14
	addq.l	#8,sp
	add.w	d4,a4
	btst	#0,d4
	beq.s	.e
	addq.l	#1,a4
.e:	addq.w	#1,d5
	move.w	mt_line,d0			; "n / 76"
	addq.w	#3,d0
	moveq	#0,d1
	move.w	mt_c0,d1
	add.w	#MT_WIDTH/2-3,d1
	bsr	mt_pos
	lea	mt_buf,a1
	moveq	#0,d0
	move.w	d5,d0
	bsr	mt_dec_buf
	move.b	#' ',(a1)+
	move.b	#'/',(a1)+
	move.b	#' ',(a1)+
	moveq	#0,d0
	move.w	d6,d0
	bsr	mt_dec_buf
	clr.b	(a1)
	lea	mt_buf,a0
	bsr	mt_txt
	move.l	$4ba.w,d7
	add.l	#SND_WAIT,d7
.w:	bsr	mt_esc				; (Esc : the rest skipped)
	bne.s	.x
	cmp.l	$4ba.w,d7
	bhi.s	.w
	cmp.w	d6,d5
	blt	.m
	bra.s	.y
.x:	st	snd_off				; (Esc : no MT-32, the player not installed : no sound)
.y:	bsr	mt_empty			; (the text stays until the game's screen)
	movem.l	(sp)+,d3-d7/a4-a6
	rts
; the keys waiting read (Bconin) -> Z = 0 if one of them is Esc
mt_esc:
	move.l	d3,-(sp)
	moveq	#0,d3
.k:	bsr	mt_key
	beq.s	.f
	move.w	#2,-(sp)
	move.w	#2,-(sp)
	trap	#13
	addq.l	#4,sp
	swap	d0
	cmp.b	#1,d0
	bne.s	.k
	moveq	#1,d3
	bra.s	.k
.f:	tst.w	d3
	movem.l	(sp)+,d3		; (movem : the flags kept)
	rts
snd_t_start:	dc.b	"PREPARING THE ROLAND MT-32 (MIDI)",0
snd_t_esc:	dc.b	"(ESC : SKIP, NO SOUND)",0
	even
	endc

; The MIDI ACIA's transmitter free (ikbd.i, interrupt ; d0-d1/a0) : the next byte of the ring ; the ring
; empty : the transmitter's interrupt off
mu_tx:
	move.w	mu_tail,d0
	cmp.w	mu_head,d0
	beq.s	.off
	lea	mu_buf,a0
	move.b	(a0,d0.w),ACIA_MIDI+2.w
	ifd	DEBUG_MEM
	move.l	d0,-(sp)			; (the bytes sent : count at $3e0, the first ones in snd_log)
	move.b	(a0,d0.w),d0
	move.l	$3e0.w,d1
	cmp.l	#SND_LOG,d1
	bhs.s	.lg
	lea	snd_log,a0
	move.b	d0,(a0,d1.l)
.lg:	addq.l	#1,$3e0.w
	move.l	(sp)+,d0
	endc
	addq.w	#1,d0
	and.w	#MU_BUF-1,d0
	move.w	d0,mu_tail
	cmp.w	mu_head,d0
	bne.s	.r
.off:	tst.b	mu_txon
	beq.s	.r
	move.b	#ACIA_TX_OFF,ACIA_MIDI.w
	sf	mu_txon
.r:	rts

; Bytes waiting : the transmitter's interrupt on (the ACIA asks at once if it is free ; interrupts masked)
mu_kick:
	move.l	d0,-(sp)
	move.w	mu_tail,d0
	cmp.w	mu_head,d0
	beq.s	.f
	tst.b	mu_txon
	bne.s	.f
	st	mu_txon
	move.b	#ACIA_TX_ON,ACIA_MIDI.w
.f:	move.l	(sp)+,d0
	rts

; Timer A (59.94 Hz) : the original's interrupt 0xc129
mu_timer:
	bclr	#5,MFP_IMRA.w			; (no re-entry) ; end of interrupt at once and the IPL down :
	bclr	#5,MFP_ISRA.w			;  the keyboard ACIA served meanwhile (a byte every 1.28 ms
	move.w	#$2500,sr			;  when the mouse moves : lost, the packets out of step, Esc)
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	snd_a5,a5
	ifd	DEBUG_MEM
	addq.l	#1,$3e4.w			; (ticks ; 7730, 772C ; the ring : head, tail ; snd_log)
	move.w	MU_POS(a5),$3e8.w
	move.w	MU_CARD(a5),$3ea.w
	move.l	#snd_log,$3f0.w
	move.w	mu_head,$3ec.w
	move.w	mu_tail,$3ee.w
	endc
	ifd	PAULA
	cmp.w	#3,MU_CARD(a5)
	bne.s	.np
	bsr	pa_timer
	bra.s	.u2
.np:
	endc
	cmp.w	#2,MU_CARD(a5)			; (the AdLib's interrupt first, the original's int 8 chain)
	bne.s	.t
	bsr	ad_tick
.t:	bsr	mu_c129
	ifd	ADLIB
	cmp.w	#2,snd_card
	bne.s	.u
	ifd	TT_GAME
	bsr	snd_dma_send
	endc
	ifnd	TT_GAME
	bsr	snd_opl_send
	endc
.u:
	endc
	ifd	PAULA
.u2:
	endc
	bsr	mu_kick
	movem.l	(sp)+,d0-d7/a0-a6
	move.w	#$2600,sr
	bset	#5,MFP_IMRA.w
	rte

	ifd	ADLIB
OPL_ISR		equ	$ffffa202	; the DSP's host port : bit 1 transmitter free
OPL_DATA	equ	$ffffa204
; The matrix to the DAC from the DSP (24 585 Hz), opl.a56 loaded, its tables, its sound started : src/opl.a56 (as
; beast-falcon's, the machine's path). Falcon only ; the matrix given back by snd_opl_stop
snd_opl_start:
	movem.l	d0-d2/a0-a2,-(sp)
	lea	snd_matrix,a0
	move.w	$ffff8930.w,(a0)+
	move.w	$ffff8932.w,(a0)+
	move.w	$ffff8934.w,(a0)+
	move.w	$ffff8936.w,(a0)+
	move.w	$ffff8938.w,(a0)+
	move.w	$ffff893a.w,(a0)+
	move.w	$ffff8920.w,(a0)+
	move.w	#$0091,$ffff8930.w		; source : the DSP's transmitter, 25 MHz, no handshake
	move.w	#$2000,$ffff8932.w		; destination : the DAC <- the DSP
	move.b	#3,$ffff8935.w			; 25.175 MHz / 256 / 4 = 24 585 Hz
	move.b	#2,$ffff8937.w			; the DAC : the matrix
	clr.w	$ffff8920.w			; one stereo track
	clr.b	$ffff8939.w
	clr.w	$ffff893a.w
	clr.w	-(sp)				; Dsp_ExecBoot(loader, 512 words), then the program
	move.l	#512,-(sp)
	pea	dg_loader
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	clr.b	$ffffa200.w			; (no interrupt of the host port on the 68030's side)
	lea	opl_code,a0
	move.w	#DSP_OPL_WORDS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr.s	.w
	dbra	d1,.c
	moveq	#3,d0
	bsr.s	.w
	moveq	#1,d0				; the tables
	bsr.s	.w
	lea	opl_tables,a0
	move.w	#OPL_TABLE_WORDS-1,d1
.t:	move.l	(a0)+,d0
	bsr.s	.w
	dbra	d1,.t
	moveq	#5,d0				; the sound
	bsr.s	.w
	movem.l	(sp)+,d0-d2/a0-a2
	rts
.w:	btst	#1,OPL_ISR.w
	beq.s	.w
	move.l	d0,OPL_DATA.w
	rts
; The writes waiting (ad_buf) to the DSP : Timer A's interrupt ; the DSP takes each at once (fast interrupt)
snd_opl_send:
	lea	ad_buf,a0
	move.w	ad_tail,d1
.l:	cmp.w	ad_head,d1
	beq.s	.f
	moveq	#100,d2				; (the port busy too long : the rest at the next tick)
.w:	btst	#1,OPL_ISR.w
	bne.s	.o
	subq.w	#1,d2
	bne.s	.w
	bra.s	.f
.o:	moveq	#0,d0
	move.w	(a0,d1.w),d0
	move.l	d0,OPL_DATA.w
	addq.w	#2,d1
	and.w	#2*AD_BUF-1,d1
	bra.s	.l
.f:	move.w	d1,ad_tail
	rts
; The DSP silent, the matrix back
snd_opl_stop:
	movem.l	d0-d1/a0-a1,-(sp)
	bsr	snd_opl_send
	move.l	#20000,d1
.w:	btst	#1,OPL_ISR.w
	bne.s	.o
	subq.l	#1,d1
	bne.s	.w
	bra.s	.m
.o:	move.l	#$ffffff,OPL_DATA.w
.m:	lea	snd_matrix,a0
	move.w	(a0)+,$ffff8930.w
	move.w	(a0)+,$ffff8932.w
	move.w	(a0)+,$ffff8934.w
	move.w	(a0)+,$ffff8936.w
	move.w	(a0)+,$ffff8938.w
	move.w	(a0)+,$ffff893a.w
	move.w	(a0)+,$ffff8920.w
	movem.l	(sp)+,d0-d1/a0-a1
	rts

	ifd	TT_GAME
; The TT (no DSP) : the DMA sound started on its ring (ST-RAM, allocated once ; none : no sound), looped, mono, 12 517 Hz
; (O68_RATE), silent
DMA_RING	equ	2048		; bytes (a power of 2)
DMA_AHEAD	equ	512		; samples written ahead of the DMA's reading (41 ms ; a tick : 209)
snd_dma_start:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	dma_ring,d0
	bne.s	.a
	clr.w	-(sp)				; Mxalloc(DMA_RING, ST-RAM)
	move.l	#DMA_RING,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	move.l	d0,dma_ring
	beq.s	.f
.a:	move.l	d0,a0
	move.w	#DMA_RING/4-1,d1
.c:	clr.l	(a0)+
	dbra	d1,.c
	clr.w	dma_wr
	clr.b	$ffff8901.w
	move.l	d0,d1
	swap	d1
	move.b	d1,$ffff8903.w			; start
	move.l	d0,d1
	lsr.w	#8,d1
	move.b	d1,$ffff8905.w
	move.b	d0,$ffff8907.w
	add.l	#DMA_RING,d0
	move.l	d0,d1
	swap	d1
	move.b	d1,$ffff890f.w			; end
	move.l	d0,d1
	lsr.w	#8,d1
	move.b	d1,$ffff8911.w
	move.b	d0,$ffff8913.w
	move.b	#$81,$ffff8921.w		; mono, 12 517 Hz
	move.b	#3,$ffff8901.w			; played, looped
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; Timer A on the TT : the AdLib's writes waiting (ad_buf) to the 68030's OPL2 (opl68.i) ; the ring filled up to DMA_AHEAD
; samples past the DMA's reading with its samples : output() of opl2.py (as opl.a56's), >> 8. Uses d0-d7/a0-a4.
snd_dma_send:
	move.l	dma_ring,d6
	beq	.f
	tst.l	o68_expt			; the AdLib's writes (no table : dropped, silence)
	bne.s	.w0
	move.w	ad_head,ad_tail
	bra.s	.nw
.w0:	lea	ad_buf,a0
	move.w	ad_tail,d1
.wr:	cmp.w	ad_head,d1
	beq.s	.we
	move.w	(a0,d1.w),d0
	bsr	opl68_write
	ifd	O68_LOG				; (the test : blocks made before it, the write ; scripts/opl68_live.sh)
	move.l	$3e0.w,a2
	move.l	o68_blocks,(a2)+
	move.l	d0,(a2)+
	move.l	a2,$3e0.w
	endc
	addq.w	#2,d1
	and.w	#2*AD_BUF-1,d1
	bra.s	.wr
.we:	move.w	d1,ad_tail
.nw:	move.l	d6,a1
	moveq	#0,d1				; where the DMA reads
	move.b	$ffff8909.w,d1
	lsl.l	#8,d1
	move.b	$ffff890b.w,d1
	lsl.l	#8,d1
	move.b	$ffff890d.w,d1
	sub.l	d6,d1
	cmp.l	#DMA_RING,d1
	blo.s	.in
	moveq	#0,d1
.in:	move.w	dma_wr,d5
	move.w	d1,d2
	add.w	#DMA_AHEAD,d2
	sub.w	d5,d2
	and.w	#DMA_RING-1,d2			; samples to write
	cmp.w	#DMA_AHEAD,d2
	bls.s	.ok
	move.w	d1,d5				; (behind the DMA : from where it reads)
	move.w	#DMA_AHEAD,d2
.ok:	tst.l	o68_expt
	bne	.e
	bra.s	.ze
.z:	clr.b	(a1,d5.w)			; (silence)
	addq.w	#1,d5
	and.w	#DMA_RING-1,d5
.ze:	dbra	d2,.z
	bra	.x
.l:	move.w	o68_rd,d0			; the next sum (a block when they are used)
	cmp.w	#O68_EG,d0
	blo.s	.h
	lea	o68_buf,a4
	bsr	opl68_block
	moveq	#0,d0
.h:	lea	o68_buf,a4
	move.l	(a4,d0.w*4),d1
	addq.w	#1,d0
	move.w	d0,o68_rd
	move.l	d1,d0				; output() : x 3, above 6000h an eighth of the rest, saturated
	bpl.s	.p
	neg.l	d0
.p:	move.l	d0,d3
	add.l	d0,d0
	add.l	d3,d0
	cmp.l	#$6000,d0
	bhs.s	.k
	lsl.l	#3,d0
	bra.s	.q
.k:	add.l	#$6000*8-$6000,d0
.q:	tst.l	d1
	bpl.s	.r
	neg.l	d0
.r:	asr.l	#3,d0
	cmp.l	#32767,d0
	ble.s	.c1
	move.l	#32767,d0
.c1:	cmp.l	#-32768,d0
	bge.s	.c2
	move.l	#-32768,d0
.c2:	asr.l	#8,d0				; (8 bits)
	move.b	d0,(a1,d5.w)
	ifd	O68_LOG				; (the bytes to the DMA)
	move.l	$3e4.w,a2
	move.b	d0,(a2)+
	move.l	a2,$3e4.w
	endc
	addq.w	#1,d5
	and.w	#DMA_RING-1,d5
.e:	dbra	d2,.l
.x:	move.w	d5,dma_wr
.f:	rts
	include	"opl68.i"
	section	bss
dma_wr:		ds.w	1		; the next byte written in the DMA's ring
	even
dma_ring:	ds.l	1		; its address (ST-RAM ; 0 : none)
o68_rd:		ds.w	1		; the next sum of the block (O68_EG : none left)
	even
o68_buf:	ds.l	O68_EG		; the block's sums
	ifd	O68_LOG
o68_lgw:	ds.l	2*65536
o68_lgo:	ds.b	1600000
	endc
	section	text
	endc

; The AdLib's start (0xc348 : the driver's entry 2, the timbres ; 0xc4ae : the drums' programs, channels 10-26)
snd_adlib:
	movem.l	d0-d1/a0,-(sp)
	lea	music_bin,a0			; (the AdLib's data : the offset after the messages')
	move.l	(a0),d0
	lsl.l	#2,d0
	move.l	8(a0,d0.l),d0
	add.l	d0,a0
	bsr	ad_start
	lea	snd_drums(pc),a0
	moveq	#$a,d0
.d:	moveq	#0,d1
	move.b	(a0)+,d1
	bsr	mu_prog
	addq.w	#1,d0
	cmp.w	#$1a,d0
	bls.s	.d
	movem.l	(sp)+,d0-d1/a0
	rts
snd_drums:	dc.b	$80,$72,$83,$71,$86,$87,$85,$84,$81,$88,$8d,$8f,$90,$91,$93,$8c,$8b
	even
	include	"opl_dsp.i"
	ifnd	DSP_GEOM		; (else flight_game.s's)
	include	"loader_dsp.i"
	endc
	section	data
	ifnd	DSP_GEOM
dg_loader:	incbin	"loader.boot"
	dcb.b	(512-DSP_LOADER_BOOT_WORDS)*3,0
	even
	endc
opl_code:	incbin	"opl.dsp"
	even
opl_tables:	incbin	"opl_tab.bin"
OPL_TABLE_WORDS	equ	(*-opl_tables)/4
	section	bss
snd_matrix:	ds.w	7
	section	text
	endc

; d1.w = number of a piece (block of MUSIC.MID) -> a0 = its address
snd_piece:
	lea	music_bin,a0
	and.l	#$ffff,d1
	lsl.l	#2,d1
	move.l	4(a0,d1.l),d1
	add.l	d1,a0
	rts

; call_snd (ia.i) : d0 = the original's function, arguments d1-d5 / a0 -> d0 ; the other registers kept
snd_hook:
	movem.l	d1-d7/a0-a6,-(sp)
	move.l	snd_a5,a5
	cmp.l	#$7f4f,d0			; (a wait : the interrupt on)
	bne.s	.k
	bsr	snd_7f4f
	bra.s	.y
.k:	SND_LOCK
	ifd	PAULA
	cmp.w	#3,snd_card
	bne.s	.npa
	lea	pa_table,a1
	bra.s	.l
.npa:
	endc
	lea	snd_table(pc),a1
.l:	move.l	(a1)+,d6
	beq.s	.n
	move.l	(a1)+,a2
	cmp.l	d6,d0
	bne.s	.l
	jsr	(a2)
	bra.s	.x
.n:	moveq	#0,d0
.x:	SND_UNLOCK
.y:	movem.l	(sp)+,d1-d7/a0-a6
	rts
snd_table:
	dc.l	$7eeb,snd_7eeb,$7f11,snd_7f11,$7f2e,snd_7f2e,$c942,snd_c942,$c8aa,snd_c8aa
	dc.l	$c2ee,snd_c2ee,$8a88,snd_8a88,$b76f,mu_b76f,$b724,snd_b724,$8494,snd_8494
	dc.l	$83f6,snd_83f6,$8465,snd_8465,$b4ce,snd_b4ce,$c9cf,snd_c9cf,$3f764,snd_none,$3f7b4,snd_none
	dc.l	SND_BRIEF_FREE,snd_brief_free
	dc.l	0

; The end of the briefing (the original : pieces 0x18, 0x19, 0x1A freed, 0x3f7b4 ; the bench, 2026-10-31 :
; the music then stops with its queue, so that 0x1A, queued by the last scene, is never played and the
; take-off's 0x1B starts at once) : the piece playing or queued one of them : stopped at once, queue emptied.
snd_brief_free:
	moveq	#$18,d4
.l:	move.w	d4,d1
	bsr	snd_piece
	cmp.l	MU_PIECE(a5),a0
	beq.s	.s
	cmp.l	MU_NEXT(a5),a0
	beq.s	.s
	addq.w	#1,d4
	cmp.w	#$1a,d4
	bls.s	.l
	rts
.s:	moveq	#0,d0
	bra	mu_c2ee

snd_none:
	moveq	#0,d0
	rts

; 0x7f4f : the end of the piece awaited (nothing after it ; 652 = 0 : stopped at once) ; a new key :
; stopped (the interrupt on : not locked)
snd_7f4f:
	tst.w	$652(a5)
	beq.s	.s
	SND_LOCK
	sub.l	a0,a0
	moveq	#0,d0
	bsr	mu_c942
	SND_UNLOCK
	bsr	kb_reset
.l:	tst.w	MU_OVER(a5)
	bne.s	.f
	bsr	vsync
	move.l	snd_a5,a5
	bsr	kb_next
	move.l	snd_a5,a5
	tst.w	d0
	beq.s	.l
.s:	SND_LOCK
	moveq	#0,d0
	bsr	mu_c2ee
	SND_UNLOCK
.f:	moveq	#0,d0
	rts

; 0x7eeb : d1.w = piece, d2.w = mode (0 at once, 1 after the current one, 2 after a fade of d3.w ticks,
; 3 after the current one, then the current one again, 4 : stopped, faded in d3.w ticks) -> 1 (0x7d96 :
; nothing if a piece is queued or the same one plays)
snd_7eeb:
	ifd	MUSIC_TRACE		; (the requests : $3e0 + 4 k, k = $3ef (0-3) : piece, mode, next already queued)
	movem.l	d0/a0,-(sp)
	moveq	#0,d0
	move.b	$3ef.w,d0
	and.w	#3,d0
	lsl.w	#2,d0
	lea	$3e0.w,a0
	move.b	d1,(a0,d0.w)
	move.b	d2,1(a0,d0.w)
	tst.l	MU_NEXT(a5)
	sne	2(a0,d0.w)
	addq.b	#1,$3ef.w
	movem.l	(sp)+,d0/a0
	endc
	cmp.w	#-1,d1
	beq.s	.f
	tst.l	MU_NEXT(a5)
	bne.s	.f
	bsr	snd_piece
	ifd	MUSIC_TRACE		; (the piece's address, low word, in the request's slot)
	movem.l	d0/a1,-(sp)
	moveq	#0,d0
	move.b	$3ef.w,d0
	subq.w	#1,d0
	and.w	#3,d0
	lsl.w	#2,d0
	lea	$3e2.w,a1
	move.w	a0,(a1,d0.w)
	movem.l	(sp)+,d0/a1
	endc
	cmp.l	MU_PIECE(a5),a0
	beq.s	.f
	tst.w	d2
	bne.s	.m1
	bsr	mu_c8aa
	bra.s	.f
.m1:	cmp.w	#1,d2
	bne.s	.m2
	moveq	#0,d0
	bsr	mu_c942
	bra.s	.f
.m2:	cmp.w	#2,d2
	bne.s	.m3
	move.w	d3,d0
	moveq	#0,d1
	bsr	mu_c8d6
	bra.s	.f
.m3:	cmp.w	#3,d2
	bne.s	.m4
	moveq	#4,d0
	bsr	mu_c942
	bra.s	.f
.m4:	cmp.w	#4,d2
	bne.s	.f
	move.w	d3,d0
	bsr	mu_c2ee
.f:	moveq	#1,d0
	rts

snd_7f11:				; 0x7f11 : the music stopped
	moveq	#0,d0
	bra	mu_c2ee

snd_7f2e:				; 0x7f2e : -> d0.w = 1 when the piece is over
	moveq	#0,d0
	tst.w	MU_OVER(a5)
	beq.s	.f
	moveq	#1,d0
.f:	rts

snd_c942:				; 0xc942 : d1.l = piece (handle of file 7 : block + 1 ; 0 : none),
	sub.l	a0,a0			;  d2.w = flags
	tst.l	d1
	beq.s	.n
	subq.w	#1,d1
	bsr	snd_piece
.n:	move.w	d2,d0
	bra	mu_c942

snd_c8aa:				; 0xc8aa : d1.l = piece (handle of file 7 : block + 1) at once
	subq.w	#1,d1
	bsr	snd_piece
	bra	mu_c8aa

snd_c2ee:				; 0xc2ee : d1.w = 0 at once, else faded in d1 ticks
	move.w	d1,d0
	bra	mu_c2ee

snd_8a88:				; the driver's note : d1.w = channel, d2.w = note, d3.w = velocity
	move.w	d1,d0
	move.w	d2,d1
	move.w	d3,d2
	bra	mu_note

snd_b724:				; 0xb724 : d1.l = slot (DGROUP offset, 0 : all), d2.w = id
	move.l	d1,d0
	move.w	d2,d1
	bra	mu_b724

snd_8494:				; 0x8494 : d1.w = slot (DGROUP offset ; 0 : none), d2.w = its segment,
	and.l	#$ffff,d1		;  d3.w = id
	beq.s	.f
	move.l	d1,d0
	move.w	d3,d1
	bra	mu_b724
.f:	rts

snd_b4ce:				; 0xb4ce : d1.l = slot, d2.w = controller, d3.w = value, d4.w = id
	move.l	d1,d0
	and.l	#$ffff,d0
	move.w	d2,d1
	move.w	d3,d2
	move.w	d4,d3
	bra	mu_b4ce

snd_c9cf:				; 0xc9cf : d1.w = the music on / off (Ctrl M)
	move.w	d1,d0
	bra	mu_c9cf

snd_83f6:				; 0x83f6 : the sound effects stopped, the handles of the flight cleared
	bsr	mu_b76f
	clr.l	$9152(a5)
	clr.l	$8d98(a5)
	rts

; 0x8465 : a sound effect (if 654) : d1.w = its record (DGROUP offset), d2.w = flags, d3.w = volume,
; d4.w = pan, d5.w = id, a0.w = priority -> d0.l = handle (the slot's DGROUP offset, 0 : none)
snd_8465:
	moveq	#0,d0
	tst.w	$654(a5)
	beq.s	.f
	move.w	a0,d6
	moveq	#0,d0
	move.w	d1,d0
	lea	(a5,d0.l),a0
	move.w	d2,d0
	move.w	d3,d1
	move.w	d4,d2
	move.w	d5,d3
	move.w	d6,d4
	bra	mu_b343
.f:	rts

	section	bss
snd_a5:		ds.l	1		; the state (DGROUP)
snd_off:	ds.b	1		; Esc at the MT-32's start : the player never installed
	even
snd_old_ta:	ds.l	1		; Timer A's vector before us
mu_txon:	ds.b	1		; the MIDI ACIA's transmitter interrupt on
	even
	ifd	DEBUG_MEM
snd_log:	ds.b	SND_LOG
	endc
	section	text

	ifd	PAULA
	include	"paula.i"
	endc				; (its data : paula_load, datafiles.i)

	section	data
snd_card:				; 772C : 0 no sound, 1 the MT-32, 2 the AdLib (the choice : hardware.i screen_sound)
	ifd	SND_MENU
	dc.w	0
	endc
	ifnd	SND_MENU
	ifd	PAULA_FORCE
	dc.w	3
	endc
	ifnd	PAULA_FORCE
	ifd	ADLIB
	dc.w	2
	endc
	ifnd	ADLIB
	dc.w	1
	endc
	endc
	endc
	section	text
