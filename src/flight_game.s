; flight_game.s - flight loop of Wing Commander on the Falcon (VOL.PRG) : the 68030 logic (flight.i,
; ia.i, combat.i, loop.i, to the bit like the original) runs at 25 steps per second
;  (one loop turn 0x6ec3 every two ticks of 50 Hz, 4 caught up at most), with
; the commands of the player (keyboard, mouse : inputs.i, the way of module 0xcfc). Start :
; the head of a TrainSim stage built from the player's WC.EXE (build/data/flight_state.bin,
; make_vol.py ; data of the mission : mission.bin, make_mission.py) ; opponent chosen by the
; keys 1 to 4 in the first two seconds (1 Salthi, 2 Dralthi, 3 Krant, 4 Gratha), or 5 :
; first mission of the campaign (Enyo 1 ; -DCAMPAIGN : forced) ; then preparation of the mission
; and launch (TrainSim : 40 steps, "Get Ready" ; campaign : 25 steps, tube) (mission.i), one step per
; turn.
; Display (default) : that of the original, to the pixel, in 68030 (scale.i,
; pilots.i, text.i, cockpit.i, instruments.i, departure.i : view, cockpit, texts, instruments,
; "Get Ready") in a screen in index like the PC's VGA, converted to true colour (display.i : the
; changed pixels) ; images, fonts and tables taken from the player's files (images.bin,
; make_images.py) ; flames of the engines : without effect (R4).
; -DNO_DISPLAY : minimal rendering, separate from the logic : the objects projected by the turn
; (SCREEN_X ACC4, AD44, scale B8F6) as coloured squares, the mouse cursor, the time of the
; TrainSim (9D96), the name of the mission (bar) during the launch.
; True colour screen 320x200 (falcon.i default).
; -DBENCH=1 (VOLB) : simulated commands, BENCH_TURNS turns in a row without waiting for the VBL ; average
; time of a turn (logic and drawing in index) and of the conversion, on the console (MEASURE).
;
; Commands (those of the original, PC codes) : arrows / numeric keypad = stick, Space = fire,
; Return = decoy, + / - = speed, Backspace = speed 0, Tab = afterburner, mouse =
; stick (left button : fire, right : roll), Esc = end.
; Exit : message (end of the flight and AE, or branch not modelled and its code ; number of turns).
; -DLOOK_SCENERY=n (with START_MISSION) : from turn n the player faces each planet of the series, 25 turns each
; -DAUTOTEST=1 (VOLT... ) : simulated commands (captures without intervention), Esc at turn 400
; (-DPROFILE : endless, scripts/profile_flight.sh).

	ifnd	NO_DISPLAY
DISPLAY	equ	1
	ifnd	SCORE_VIEW		; TrainSim score and time on the wall above the view, only the
SCORE_SCREEN	equ	1		; changed ends redrawn (Performance way, cockpit.i) ; -DSCORE_VIEW :
	endc				; in the view, as the original
SCL_BPP		equ	1		; (scale.i : one byte per pixel, lines of 320 bytes)
SCL_LINE	equ	320
	ifd	SCREEN8			; (-DSCREEN8 : 8-bit screen in planes, display.i ; measure : not
VSETMODE_MODE	equ	$23		;  faster, real 68030 84.8 ms per turn against 81.4 in true
SCR_SIZE	equ	320*200		;  colour, 68060 ~28 ms for both ; 2026-10-24)
	else
SCREEN16		equ	1		; true colour screen (default)
	endc
	endc
	ifd	BENCH
AUTOTEST	equ	1
	ifd	BENCH_FIGHT
	ifnd	AP_REPEAT
AP_REPEAT	equ	1
	endc
	endc
	ifd	BENCH_FIGHT		; (the fight of Enyo 1 : from turn ~150 to the death of the player
BENCH_TURNS	equ	120		;  without input, turn 451)
	ifnd	BENCH_FROM
BENCH_FROM	equ	160
	endc
	else
BENCH_TURNS	equ	300
	endc
	ifd	BENCH_FIGHT
	endc
	endc

	ifd	DISPLAY			; the interactive program : the screen of the machine at the start
	ifnd	AUTOTEST		;  (hardware.i, pre_video) ; the sound on a Roland MT-32 (MIDI port :
PRE_VIDEO	equ	1		;  sound.i ; -DNO_MUSIC : without)
	ifnd	NO_MUSIC
MT32		equ	1
	endc
	endc
	endc
	ifd	PRE_VIDEO		; (the interactive program : Alt X quits, anywhere, as the original : quit_poll)
QUIT_KEY	equ	1
	endc
	ifd	SND_MENU		; (-DSND_MENU, the game : the choice on the screen of the machine, hardware.i :
ADLIB		equ	1		;  no sound, the AdLib on the DSP, the MT-32, Paula ; snd_card)
PAULA		equ	1
	endc
	ifd	SOUND_BENCH		; (-DSOUND_BENCH : the sound in a measure, VOLBS)
MT32		equ	1
	endc
MACH_TARGETS	equ	12		; machcheck.i: Falcon and TT; other machines: TOS message, desktop
MACH_MSG	equ	1
	section	data
mach_msg:	dc.b	"Wing Commander 030 needs an Atari",13,10,"Falcon030 or a TT030.",13,10,0
	even
	section	text
	include	"falcon.i"
	include	"ikbd.i"
	include	"diag.i"
	include	"datafiles.i"		; (the data of the player's copy : WCDATA\*.DAT, read at the start ;
	; (convert.i : the last thing of this file, its buffers given back : data_free)
					;  made from the copy by the 68030 at the first start)

SND_BRIEF_FREE	equ	$134a00		; (call_snd : the briefing's pieces freed, sound.i ; not an offset of the original)
TURNS_MAX	equ	8		; turns caught up at most per frame (all without a frame except the
					;  last one : disp_skip ; 68030 : logic ~30 ms per turn)
	include	"rate.i"		; (the cost of a step of the original : turn_cost)
	ifd	AUTOTEST		; (the tests : 25 fixed steps/s, a turn every two ticks, as their references)
FIXED_RATE	equ	1
	endc
CX		equ	160		; centre of the view on screen
CY		equ	90

main:
	ifnd	PRE_VIDEO		; (with the screen of the machine : read there, pre_video)
	bsr	data_load
	tst.l	d0
	beq.s	.dl
	move.l	d0,exit_msg
	move.w	#1,exit_wait
	rts
.dl:
	endc
	cmp.w	#60,cpu_type		; (64-bit multiplication and division of the 68030 / 68040 : flight.i)
	slo	flight_fast
	ifnd	DIAG
	move.l	sp,ex_stack		; (an exception : a clean exit, ex_trap)
	bsr	ex_set
	endc
	ifd	DIAG
	move.l	sp,diag_stack		; (traps : return from main)
	endc
	move.l	#ent_pad_vbl,cmd_poll	; (the joypad sampled at each VBL : inputs.i)
	bsr	install_ikbd
	bsr	enable_mouse
	bsr	ikbd_resync		; (the joysticks' state from the start : ikbd.i)
	move.l	a6,screen_front		; two true colour screens
	ifd	SCREEN8
	move.l	palette_addr,a0		; system palette kept, given back at the exit (like Beast,
	lea	pal_saved,a1		; which goes back to the desktop on the real Falcon : registers written
	move.w	#256-1,d0		; directly, never VsetRGB / VgetRGB)
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	bsr	pal8_on			; (the game's palette : at the start of the VBL, display.i)
	endc
	ifd	SCREEN16
	move.l	palette_addr,a0		; border of the screen to black (black_border) ; registers of the desktop
	move.l	(a0),old_border	; kept, given back at the exit
	tst.w	machine_tt
	bne.s	.bt
	move.w	$ffff8240.w,border_st
.bt:	bsr	black_border
	endc
	ifd	DIAG
	bsr	diag_start
	else
	ifd	DISPLAY
	move.l	a6,a0			; our screen given to the Videl from the start (real Falcon : after
	bsr	show_screen		; VsetScreen, it still showed the TOS's ; VOLDIAG.TXT,
	bsr	vsync			; 2026-10-24), taken at the next VBL
	bsr	vsync
	endc
	endc
	move.l	#SCR_SIZE,d0
	move.l	vga_margin,d1
	bsr	alloc_margin_tt
	beq	.memoire
	move.l	d0,screen_back
	bsr	state_start		; starting state
	ifd	SCREEN16
	ifnd	NO_PAL_PART
	bsr	pp_reset		; (the lines of the colours : unknown)
	endc
	endc
	ifd	DSP_GEOM
	tst.w	machine_tt		; projection on the DSP (Falcon 68030 ; not the TT, nor the CT60 :
	bne.s	.step_dsp		;  its 68060 computes faster than the round trips of the host port)
	cmp.w	#40,cpu_type
	bhs.s	.step_dsp
	ifd	SND_MENU		; (the AdLib or Paula : the DSP for the sound, the projection on the 68030)
	cmp.w	#2,snd_card
	beq.s	.step_dsp
	cmp.w	#3,snd_card
	beq.s	.step_dsp
	endc
	ifd	PAULA_FORCE		; (Paula forced without SND_MENU : the DSP for the sound too)
	bra.s	.step_dsp
	endc
	bsr	dg_load
	st	dsp_geom
.step_dsp:
	endc
	bsr	machine_full		; faces of the radio, the pilot's hands : an accelerated machine (instruments.i)
	sne	ems_on
	ifd	EMS_ON
	st	ems_on
	endc
	ifd	INSTR_HALF		; (a slower 68030 : the instruments drawn one frame in two, instruments.i)
	bsr	machine_full
	seq	instr_half
	endc
	ifnd	FIXED_RATE
	bsr	machine_full		; speed limiter on by default on an accelerated machine (F10 : loop.i)
	sne	speed_limiter
	endc
	move.l	#c_sound,hook_sound
	ifd	DISPLAY
	move.l	#disp_hook,hook_display
	move.l	#disp_hook_r,hook_fast
	move.l	#image_cine,hook_image
	move.l	#pause_wait,hook_pause	; (P : cockpit.i disp_62af)
	move.l	#freeze_wait,hook_freeze	; (F12 : loop.i)
	move.l	#wait_db,hook_wait	; (debriefing : debriefing.i)	; (autopilot : autopilot.i ; death : death.i)
	move.l	#fade_screen,hook_fade	; (death : death.i)
	move.l	#fade_in_screen,en_fadein	; (the ending's "The End" : ending.i)
	move.l	#esc_held,hook_esc	; (death : death.i, Esc shortens it)
	bsr	images_ready		; (disp_images : IMAGES.DAT, or the cache of its blocks)
	move.l	#screen_idx,disp_screen
	move.l	#view_idx,disp_view
	move.l	#heap_far,disp_heap
	move.l	#map_pc,disp_map
	ifd	SCREEN16
	move.l	screen_front,disp_tc	; (copy of the view directly in true colour : pilots.i)
	move.l	#disp_pal565,disp_tc_pal
	move.l	#disp_shadow,d0		; (the direct copies keep the shadow true)
	sub.l	disp_screen,d0
	move.l	d0,disp_tc_shd
	endc
	else
	move.l	#c_display,hook_display
	endc
	move.l	#ent_hook,hook_entry
	move.w	#CX,ent_x		; (mouse at the centre)
	move.w	#CY,ent_y
	move.w	#CX,ent_px
	move.w	#CY,ent_py
	ifd	CAMPAIGN
	st	campaign_on		; (-DCAMPAIGN : first mission of the campaign)
	ifd	CAMPAIGN_NUM
	move.w	#CAMPAIGN_NUM,campaign_num
	endc
	endc
	lea	ms_select,a0		; (ms_base : Vega by default, or CAMPAIGN_NUM)
	bsr	logique
	tst.l	d0
	bne	.quit
	ifnd	AUTOTEST
	ifnd	DISPLAY		; (with the display : the title menu, below)
	moveq	#100-1,d4		; opponent : keys 1 to 4 (2 seconds) ; 5 : campaign
.ch:	bsr	vsync
	lea	keys+2,a0
	moveq	#5-1,d0
.ct:	tst.b	(a0,d0.w)
	bne.s	.cc
	dbra	d0,.ct
	dbra	d4,.ch
	bra.s	.cf
.cc:	cmp.w	#4,d0
	bne.s	.ca
	st	campaign_on
	bra.s	.cf
.ca:	lea	state_mem,a5
	move.w	d0,$3079(a5)
.cf:
	endc
	endc
	ifd	DISPLAY
	move.l	screen_front,a0		; VGA margins to black (the TOS may have written them when changing
	move.l	vga_margin,d0		; mode)
	beq.s	.mg2
	move.l	a0,a1
	sub.l	d0,a1
	lea	SCR_SIZE(a0),a0
	lsr.l	#2,d0
.mg:	clr.l	(a1)+
	clr.l	(a0)+
	subq.l	#1,d0
	bne.s	.mg
.mg2:	lea	state_mem,a5		; screen of the game at the start (world.init_screen)
	bsr	init_display
	bsr	init_screen
	ifd	MT32
	bsr	snd_install		; (772C = 1 : the original's path with a Roland MT-32)
	lea	state_mem,a5
	endc
	ifd	DIAG
	bsr	diag_state
	endc
	ifd	CHEAT_ON		; (test variants : the player invulnerable from the start, as Ctrl I)
	move.b	#1,cheat_invul
	endc
	move.w	$8501(a5),si_6e29
	ifnd	AUTOTEST
	ifd	START_BARRACKS
	move.w	#1,$300c(a5)		; (test : the barracks first, a game loaded)
	bra	.brk
	endc
	ifd	START_MISSION
	move.w	#1,$300c(a5)		; (test : a mission at once : briefing, flight ; series 1, or
	ifd	START_SERIES		;  START_SERIES, mission START_MISSION - 1 ; the ship_class flown
	move.b	#START_SERIES,$c256(a5)	;  C242 : START_CLASS, that the end of the series before gives)
	else
	move.b	#1,$c256(a5)
	endc
	ifd	START_CLASS
	move.w	#START_CLASS,$c242(a5)
	endc
	move.b	#START_MISSION-1,$c255(a5)
	ifd	START_CAMP		; (-DSTART_CAMP=p : a mission of the campaign p)
	move.w	#START_CAMP,campaign_num
	move.w	#START_CAMP,$c282(a5)
	move.w	#START_CAMP,$9d90(a5)
	move.w	#-1,$9d92(a5)
	bsr	ms_set_campaign
	bsr	sm2_loaded
	endc
	st	campaign_on
	bra	.tm2
	endc
	ifd	START_OFFICE		; (test : the colonel's office at once, like after Enyo 2 won with a
	move.w	#1,$300c(a5)		;  promotion : the Scimitar ; then the bar of McAuliffe)
	move.b	#2,$c256(a5)
	clr.b	$c255(a5)
	move.w	#1,$2ffa(a5)
	move.w	#1,$2ffc(a5)
	move.w	#1,$3000(a5)
	move.w	#2,$c242(a5)
	move.b	#2,fm_ns
	moveq	#1,d0
	moveq	#1,d1
	bsr	F_3601a
	bsr	office_play
	cmp.l	#-1,d0
	beq	.quit
	bra	.bar
	endc
	ifd	START_END		; (test : the end of the campaign at once : 1 the victory, 2 the defeat ; then the
	move.w	#1,$300c(a5)		;  introduction again)
	move.b	#-1,$c256(a5)
	clr.b	$c255(a5)
	move.w	#-1,$3006(a5)
	move.w	#$3f+START_END,$3008(a5)
	move.b	#-1,fm_ns
	moveq	#1,d0
	moveq	#1,d1
	bsr	F_3601a
	bsr	end_play
	cmp.l	#-1,d0
	beq	.quit
	bsr	.scrn
	bra	.restart
	endc
	ifd	START_CINE		; (test : the cinematic START_CINE - 1 at once (variant CINE_V, default 0),
	move.w	#1,$300c(a5)		;  like after the end of a series ; then the bar of McAuliffe)
	move.b	#2,$c256(a5)
	clr.b	$c255(a5)
	move.w	#START_CINE-1,$3008(a5)
	ifd	CINE_CAMP		; (-DCINE_CAMP=p : the campaign p ; its cinematics' lines)
	move.w	#CINE_CAMP,campaign_num
	move.w	#CINE_CAMP,$c282(a5)
	bsr	ms_set_campaign
	endc
	ifd	CINE_V
	move.w	#CINE_V,$300A(a5)
	else
	clr.w	$300A(a5)
	endc
	move.b	#2,fm_ns
	moveq	#1,d0
	moveq	#1,d1
	bsr	F_3601a
	bsr	cine_play
	cmp.l	#-1,d0
	beq	.quit
	bra	.bar
	endc
	ifd	START_MEDAL		; (test : the medal ceremony at once, medal START_MEDAL - 1, like after
	move.w	#1,$300c(a5)		;  Enyo 2 won ; then the bar of McAuliffe)
	move.b	#2,$c256(a5)
	clr.b	$c255(a5)
	move.w	#START_MEDAL-1,$3006(a5)
	move.b	#2,fm_ns
	moveq	#1,d0
	moveq	#1,d1
	bsr	F_3601a
	bsr	medal_play
	cmp.l	#-1,d0
	beq	.quit
	bra	.bar
	endc
	ifd	START_BAR
	move.w	#1,$300c(a5)		; (test : the bar first, the mouse on Shotglass ; series 1,
	move.b	#1,$c256(a5)		;  mission 0)
	clr.b	$c255(a5)
	bra	.bar
	endc
.intro:
	ifnd	NO_INTRO
	ifnd	SKIP_INTRO_PLAY
	bsr	intro_play		; the introduction (the conductor), then the title : the attract
	endc
	bsr	demo_play		;  demo, the menu
	endc
	bsr	title_menu		; title menu : Start Campaign, Continue, SM1, SM2, or keys 1 to 4 :
	lea	state_mem,a5		;  TrainSim
	tst.w	d0
	bmi	.quit			; (a branch not done)
	cmp.w	#TM_CONTINUE,d0		; Continue Campaign : the barracks (0x40514 with 3004 : a game to load)
	beq.s	.cont
	cmp.w	#TM_SM1,d0		; Secret Missions 1 or 2
	beq.s	.sm
	cmp.w	#TM_SM2,d0
	beq.s	.sm
	tst.w	d0
	bne	.tm
	clr.w	campaign_num		; Vega : campaign 0
	bra.s	.nc
.sm:	sub.w	#TM_SM1-1,d0		; SM1 (4) -> 1, SM2 (5) -> 2
	move.w	d0,campaign_num
.nc:	bsr	new_campaign		; (new campaign : the TrainSim forced, its Game Over, the name, the
	lea	state_mem,a5		;  high scores)
	tst.l	d0
	bne	.over
.bar:	lea	state_mem,a5
	bsr	fm_loop_start		; (0x40514 : flags of the end of the mission reset, 1BB6 = 0)
	bsr	bar_play		; the bar : the door -> the barracks, the TrainSim -> a training
	lea	state_mem,a5		;  flight (its choice of enemy : not yet)
	tst.l	d0
	bmi	.quit			; (a branch not done)
	cmp.w	#BAR_TRAINSIM,d0
	bne.s	.brk
	st	nc_bar			; the TrainSim (0x419ee) : the choice of the enemy, the stages, the score, the bar
	bsr	new_campaign
	lea	state_mem,a5
	tst.l	d0
	beq.s	.bar
	bra	.quit			; (a branch not done)
.cont:	bsr	fm_loop_start
.brk:	bsr	barracks_play		; the barracks : "Mission Hangar" -> the mission, "Return to the
	lea	state_mem,a5		;  Bar"
	cmp.l	#BR_BACK,d0
	beq.s	.bar
	cmp.l	#BR_QUIT,d0			; ("Exit to DOS" : no message)
	beq	.output
	cmp.l	#BR_MISSION,d0
	bne	.quit			; (a branch not done)
	st	campaign_on
	bra.s	.tm2
.tm:	and.w	#3,d0			; ($100 + opponent)
	move.w	d0,$3079(a5)
.tm2:	move.w	$8501(a5),si_6e29
	endc
	tst.b	campaign_on		; (campaign : briefing first ; AUTOTEST : -DBRIEFING)
	beq.s	.nb
	ifd	AUTOTEST
	ifd	BRIEFING
	bsr	briefing_play
	endc
	else
	ifd	START_BRIEFING		; (test, with START_MISSION : the briefing all the same, VOLBM)
	bsr	briefing_play
	endc
	ifnd	START_MISSION		; (test : no briefing)
	bsr	briefing_play
	lea	F_scramble,a0		; the take-off : the pilots run, the fighter in the hangar (scramble.i)
	bsr	logique
	endc
	ifd	START_SCRAMBLE		; (test, with START_MISSION : the take-off, then the mission)
	lea	F_scramble,a0
	bsr	logique
	endc
	endc
.nb:
	endc
	lea	F_stage_start,a0	; preparation of the mission, start of the launch
	move.l	#F_3b4ee_step,launch_step
	move.l	#F_stage_end,launch_end
	move.w	#LAUNCH_STEP,d0
	tst.b	campaign_on
	beq.s	.lt
	lea	mission_start,a0	; (campaign : mission 1 of Enyo, launch of 25 steps)
	move.l	#F_3c0bb_step,launch_step
	move.l	#F_mission_end,launch_end
	move.w	#LAUNCH_C,d0
.lt:	move.w	d0,launch_left
	bsr	logique
	cmp.l	#-1,d0
	beq	.over
	ifd	BENCH
	ifnd	BENCH_FIGHT
	bsr	mesurer
	bra	.output
	endc
	endc
	bsr	fly
	ifd	BENCH_FIGHT		; (the measure in the fight : fly measured, then the exit)
	tst.l	exit_msg
	bne	.output
	endc
	bra	.over


.over:
	ifd	MISSION_LOOP		; (test : the mission again, MISSION_LOOP times in all, as after a failure and a
	lea	state_mem,a5		;  game loaded : the cockpit released, the end of the mission ; the flights
	addq.w	#1,ml_count		;  counted at $3f6)
	move.w	ml_count,$3f6.w
	cmp.w	#MISSION_LOOP,ml_count
	bhs.s	.ml9
	bsr	F_3f459
	bsr	F_3f63c
	bsr	fm_loop_start
	lea	state_mem,a5
	clr.l	turns
	sf	keys+KEY_ESC		; (the Esc of autotest's end released)
	bra	.nb
.ml9:
	endc
	ifd	DISPLAY
	tst.b	campaign_on
	beq	.fm
	move.w	#1,disp_dac_change	; (cinematic : first image converted entirely ; the shadow
					;  of the conversion may differ from the screen shown)
	cmp.l	#1,d0			; campaign, landing (AE = 1 : 0x3f459, 0x3c22e, landing.i)
	bne	.fej
	bsr	clock50
	move.l	d0,last
	lea	F_landing,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.quit
	bsr	debriefing_cdr		; (debriefing of the commander)
	cmp.l	#-1,d0
	beq	.quit
	ifnd	AUTOTEST		; the next mission : the colonel's office (2FFA = 1), date, the TrainSim
	bsr	office_play		;  of the other pilots, back to the bar (0x40514 called again ; the
	cmp.l	#-1,d0			;  scenes not done yet : stop)
	beq	.quit
	bsr	medal_play		; (the medal ceremony, 3006)
	cmp.l	#-1,d0
	beq	.quit
	bsr	cine_play		; (the cinematic of the end of the series, 3008)
	cmp.l	#-1,d0
	beq	.quit
	cmp.b	#-1,fm_ns		; the end of the campaign : the medal, the victory or the defeat (or the
	bne.s	.fmb			;  cinematic), the credits, then the introduction again (0x40514 : 0)
	bsr	end_play
	cmp.l	#-1,d0
	beq	.quit
	bsr	.scrn
	bra	.restart
.fmb:	lea	fm_between,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.quit
	sf	campaign_on
	bra	.bar
	endc
	moveq	#1,d0
	bra	.quit
.fej:	cmp.l	#2,d0			; campaign, ejection (AE = 2 : 0x3b960, ejection.i), then the
	bne	.fmo			;  pilot rescued or lost (0x249ea : AE = 3 -> 0x3be82)
	bsr	clock50
	move.l	d0,last
	lea	F_3b960,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.quit
	bsr	.scrn
	lea	F_249ea,a0
	bsr	logique
	lea	state_mem,a5
	cmp.w	#3,$ae(a5)
	bne.s	.fej_r
	bsr	clock50
	move.l	d0,last
	lea	F_3be82,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.quit
	bsr	.scrn
	ifnd	AUTOTEST		; (pilot lost : the original goes back to the introduction too)
	bra	.restart
	endc
	moveq	#3,d0
	bra	.quit
.fej_r:	move.w	#1,$2ffe(a5)		; rescued : ejection flag (skips promotion), then the same
	bsr	debriefing_cdr		;  path as landing (debriefing, office, next mission)
	cmp.l	#-1,d0
	beq	.quit
	ifnd	AUTOTEST
	bsr	office_play
	cmp.l	#-1,d0
	beq	.quit
	bsr	medal_play
	cmp.l	#-1,d0
	beq	.quit
	bsr	cine_play
	cmp.l	#-1,d0
	beq	.quit
	cmp.b	#-1,fm_ns
	bne.s	.fejb
	bsr	end_play
	cmp.l	#-1,d0
	beq	.quit
	bsr	.scrn
	bra	.restart
.fejb:	lea	fm_between,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.quit
	sf	campaign_on
	bra	.bar
	endc
	moveq	#2,d0
	bra	.quit
.fmo:	cmp.l	#4,d0			; campaign, player dead (AE = 4) : cinematic of the death
	bne	.fm			; (0x3b300, death.i), until the black screen
	bsr	clock50
	move.l	d0,last
	lea	F_3b300,a0
	bsr	logique
	cmp.l	#-1,d0
	beq	.quit
	bsr	esc_release		; (Esc of the death released : it would end the funeral's lines)
	lea	.f3f(pc),a0		; end of the mission (0x3f63c), funeral of the player (0x3a385(1))
	bsr	logique
	moveq	#1,d0
	bsr	funeral
	cmp.l	#-1,d0
	beq	.quit
	bsr	.scrn
	ifnd	AUTOTEST		; back to the introduction (the original, after the player's funeral) :
.restart:
	ifd	MT32			;  the starting state again, like a new launch (the MT-32 player
	bsr	snd_remove		;  removed first : its interrupt reads the DGROUP)
	endc
	bsr	state_start
	sf	campaign_on
	bsr	init_display		; (as at the start : .mg2)
	bsr	init_screen
	ifd	MT32
	bsr	snd_install
	endc
	lea	state_mem,a5
	move.w	$8501(a5),si_6e29
	bra	.intro
	endc
	moveq	#4,d0
	bra	.quit
.f3f:	bsr	F_3f63c
	moveq	#0,d0
	rts
.scrn:	move.l	screen_front,a0		; (screen filled, palette given back)
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	bsr	vsync
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	rts
.fm:
	endc
	ifd	DISPLAY
	ifnd	AUTOTEST
	cmp.l	#-1,d0			; (the keys 1-4 of the menu, ours : a flight, then the introduction)
	bne	.restart
	endc
	endc
.quit:	lea	msg,a0			; exit message
	lea	msg_nm(pc),a1
	cmp.l	#-1,d0
	bne.s	.m0
	tst.w	nm_code			; (-1 without a code : the end asked, not a branch)
	bne.s	.m1
	ifnd	AUTOTEST
	bra	.output			; (nothing to read)
	endc
	lea	msg_esc(pc),a1
	bsr	copy_str
	bra.s	.m2
.m0:
	lea	msg_ae(pc),a1
	move.w	d0,nm_code
.m1:	move.w	nm_code,d1		; (DATAERR, INTERR : the data or the port, not a branch of the game)
	btst	#14,d1
	beq.s	.m1i
	lea	msg_data(pc),a1
.m1i:	btst	#13,d1
	beq.s	.m1c
	lea	msg_int(pc),a1
.m1c:	bsr	copy_str
	move.w	nm_code,d0
	and.w	#$1fff,d0
	bsr	utoa
.m2:	lea	msg_turns(pc),a1
	bsr	copy_str
	move.l	turns,d0
	bsr	utoa
	ifd	CHECK_TC
	lea	msg_vt(pc),a1
	bsr	copy_str
	move.l	check_tc,d0
	cmp.l	#$ffff,d0
	bls.s	.vt
	move.l	#$ffff,d0
.vt:	bsr	utoa
	endc
	ifd	CHECK_VW		; (the screen against the view after each copy)
	lea	msg_vw(pc),a1
	bsr	copy_str
	move.l	vw_bad,d0
	bsr	utoa
	endc
	ifd	PLAY_STATS		; the flights : seconds, steps (drawn), steps / s, images / s, ms per drawn
	bsr	play_stats		;  step, late beyond TURNS_MAX
	endc
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	clr.b	(a0)
	ifd	SUM_STATE
	clr.w	-(sp)			; Fcreate("SOMME.BIN"), Fwrite, Fclose
	pea	name_sum
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.sf
	move.w	d0,-(sp)
	pea	sums
	move.l	sums_n,d1
	lsl.l	#2,d1
	move.l	d1,-(sp)
	move.w	d0,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
.sf:
	endc
	move.l	#msg,exit_msg
	ifnd	NO_WAIT		; (-DNO_WAIT : relaunch test, RELVOLG.PRG)
	move.w	#1,exit_wait	; (message read before the return to the desktop)
	endc
	bra.s	.output
.memoire:
	move.l	#msg_memory,exit_msg
.output:
main_output	equ	*		; (ex_trap : the exit after an exception)
	ifd	PAD_LOG			; (the joypad's records : PADLOG.BIN, inputs.i pl_step)
	clr.w	-(sp)
	pea	.npl(pc)
	move.w	#$3c,-(sp)		; Fcreate
	trap	#1
	addq.l	#8,sp
	tst.w	d0
	bmi.s	.pl
	move.w	d0,d7
	pea	pl_count
	move.l	pl_count,d1
	mulu.l	#6,d1
	addq.l	#4,d1
	move.l	d1,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)		; Fwrite
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)
	move.w	#$3e,-(sp)		; Fclose
	trap	#1
	addq.l	#4,sp
	bra.s	.pl
.npl:	dc.b	"PADLOG.BIN",0
	even
.pl:
	endc
	ifd	MT32
	bsr	snd_remove
	endc
	ifd	DSP_GEOM
	tst.b	dsp_geom		; DSP at rest (command 8 : host port interrupts
	beq.s	.sd			;  off, waiting) ; the next program reloads it by
	moveq	#8,d0			;  Dsp_ExecBoot (relaunch : RELVOLG.PRG)
	bsr	dg_write
	sf	dsp_geom
.sd:
	endc
	ifd	SCREEN8
	bsr	pal8_off
	lea	pal_saved,a0		; (system palette given back)
	move.l	palette_addr,a1
	move.w	#256-1,d0
.pr:	move.l	(a0)+,(a1)+
	dbra	d0,.pr
	endc
	ifd	SCREEN16
	move.l	palette_addr,a0		; (colour 0 of the desktop given back)
	move.l	old_border,(a0)
	tst.w	machine_tt
	bne.s	.st
	move.w	border_st,$ffff8240.w
.st:
	endc
	ifd	DIAG
	NOTE	"end : nm_code",nm_code
	NOTE	"  turns",turns
	bsr	traps_restore
	endc
	NOTE	"exit : palette given back",d0
	ifnd	DIAG
	bsr	ex_restore
	endc
	bsr	remove_ikbd
	rts

	ifnd	DIAG
; Traps on the vectors 2-8 (bus error, address error, illegal instruction, division by zero, CHK, TRAPV,
; privilege), the game's whole life : instead of the TOS's bombs (drawn on its screen, not shown : the image
; frozen, our interrupts going on : the music, the keyboard kept ; real Falcon, 2026-10-31), the exit of the
; game (sound, DSP, palette, keyboard, video) and "Exception n, PC +x (position in a -L listing), address a".
ex_set:
	movem.l	d0/a0-a2,-(sp)
	lea	8.w,a0
	lea	ex_old,a1
	lea	ex_stubs,a2
	moveq	#7-1,d0
.p:	move.l	(a0),(a1)+
	move.l	a2,(a0)+
	addq.l	#4,a2			; (each entry : bsr.s + nop = 4 bytes)
	dbra	d0,.p
	st	ex_on
	movem.l	(sp)+,d0/a0-a2
	rts
ex_restore:
	movem.l	d0/a0-a1,-(sp)
	tst.b	ex_on
	beq.s	.f
	lea	8.w,a0
	lea	ex_old,a1
	moveq	#7-1,d0
.r:	move.l	(a1)+,(a0)+
	dbra	d0,.r
	sf	ex_on
.f:	movem.l	(sp)+,d0/a0-a1
	rts
ex_stubs:
	rept	7
	bsr.s	ex_trap
	nop
	endr
ex_trap:				; (sp) = return of the bsr (-> number), then the exception frame
	move.w	#$2700,sr
	move.l	(sp)+,d1
	sub.l	#ex_stubs+2,d1
	lsr.l	#2,d1
	addq.l	#2,d1			; number of the vector
	move.l	2(sp),d3		; PC
	moveq	#0,d4
	move.w	6(sp),d0		; format $a / $b (bus error) : faulty address at +$10
	lsr.w	#8,d0
	lsr.w	#4,d0
	cmp.w	#$a,d0
	blo.s	.a
	move.l	$10(sp),d4
.a:
	ifd	DG_DIAG			; (a wait of the host port : its registers ICR, CVR, ISR, IVR)
	tst.l	d4
	bne.s	.a1
	move.l	dg_regs,d4
.a1:
	endc
	move.l	ex_stack,sp
	bsr	ex_restore
	clr.b	$fffffa0f.w		; (an exception in an interrupt : its MFP in-service bits, ISRA and
	clr.b	$fffffa11.w		;  ISRB, cleared)
	lea	ex_text,a0		; the message
	lea	ex_t1(pc),a1
	bsr	copy_str
	move.l	d1,d0
	moveq	#1,d2
	bsr	ex_hex
	lea	ex_t2(pc),a1
	bsr	copy_str
	move.l	d3,d0
	sub.l	#start,d0
	moveq	#6,d2
	bsr	ex_hex
	lea	ex_t3(pc),a1
	bsr	copy_str
	move.l	d4,d0
	moveq	#8,d2
	bsr	ex_hex
	lea	ex_t4(pc),a1
.c:	move.b	(a1)+,(a0)+
	bne.s	.c
	move.l	#ex_text,exit_msg
	move.w	#1,exit_wait
	move.w	#$2300,sr
	lea	state_mem,a5
	bra	main_output
; d0.l -> d2.w hexadecimal digits at a0 (a0 advanced)
ex_hex:
	movem.l	d1/d3,-(sp)
	move.w	d2,d1
	subq.w	#1,d1
	lsl.w	#2,d2
	ror.l	d2,d0			; (the first digit in the high nibble)
.l:	rol.l	#4,d0
	move.b	d0,d3
	and.w	#$f,d3
	move.b	.d(pc,d3.w),(a0)+
	dbra	d1,.l
	movem.l	(sp)+,d1/d3
	rts
.d:	dc.b	"0123456789ABCDEF"
ex_t1:	dc.b	13,10,"Exception ",0
ex_t2:	dc.b	", PC +",0
ex_t3:	dc.b	", address ",0
ex_t4:	dc.b	13,10,"(please report it : the machine, what you did)",13,10,0
	even
	endc

copy_str:	move.b	(a1)+,(a0)+		; string a1 -> a0 (without the 0)
	bne.s	copy_str
	subq.l	#1,a0
	rts

	ifd	DISPLAY
; Briefing of the mission (briefing.i) : lines played step by step (brief_step : one step of the original
; = one vertical retrace of the VGA, 70 Hz ; here 7 steps every 5 VBLs of 50 Hz) ; after the
; steps of a VBL, the screen is shown if it has changed (the last state ; the steps without a frame count
; too : gestures of the commander). Space : next line, Esc : end.
briefing_play:
	lea	state_mem,a5
	bsr	campaign_pos
	bsr	brief_mission
	move.l	a0,brief_m
	beq.s	.f
	clr.w	brief_k
	lea	brief_un,a0
	bsr.s	replies_loop
	move.l	#SND_BRIEF_FREE,d0	; (its pieces freed : the music stopped if one of them plays or is queued)
	bra	call_snd
.f:	rts
; Loop of the lines (briefing, debriefing of the commander) : a0 = line brief_k ready (logic ;
; -> d0 = 1, 0 at the end), then its steps (brief_step) ; Space : next line, Esc : end (rl_esc).
replies_loop:
	sf	rl_esc
	move.l	a0,rb_un
	clr.l	brief_credit
	clr.w	brief_seen
	bsr	clock50
	move.l	d0,last
.l:	move.l	rb_un,a0
	bsr	logique
	tst.l	d0
	ble	.f			; (end, or branch not modelled)
.p:	cmp.l	#5,brief_credit		; (steps due)
	blt.s	.m
	subq.l	#5,brief_credit
	lea	brief_step,a0
	bsr	logique
	tst.l	d0
	bmi	.f
	beq	.s			; (line finished)
	cmp.l	#BR_IMAGE,d0
	bne.s	.p
	st	brief_seen
	bra.s	.p
.m:	tst.b	brief_seen
	beq.s	.w
	clr.b	brief_seen
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
.w:	bsr	vsync
	ifd	MUSIC_TRACE		; (VOLBM : the piece playing and the next one at $3f0, scripts/memtrace.sh)
	move.l	snd_a5,a0
	move.l	MU_PIECE(a0),$3f0.w
	move.l	MU_NEXT(a0),$3f4.w
	endc
	bsr	clock50
	move.l	d0,d1
	sub.l	last,d1
	move.l	d0,last
	cmp.l	#10,d1			; (late : 10 VBLs caught up at most)
	bls.s	.w2
	moveq	#10,d1
.w2:	mulu	#7,d1
	add.l	d1,brief_credit
	lea	keys,a0
	tst.b	KEY_ESC(a0)
	bne.s	.e
	tst.b	KEY_SPACE(a0)
	beq	.p
.r:	bsr	vsync			; (Space released)
	lea	keys,a0
	tst.b	KEY_SPACE(a0)
	bne.s	.r
	bsr	clock50
	move.l	d0,last
.s:	addq.w	#1,brief_k
	bra	.l
.e:	st	rl_esc
.f:	bsr	vsync			; (Esc released : it would end the flight)
	lea	keys,a0
	tst.b	KEY_ESC(a0)
	bne.s	.f
	rts

; Starting state of the game (payload -> state_mem, 64 KB) ; table of the factors (flight.i, tables
; of the tree in the state).
state_start:
	lea	payload,a0
	lea	state_mem,a1
	move.w	#$10000/16-1,d0
.cp:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d0,.cp
	lea	state_mem,a5
	lea	vv_right,a0		; vectors of the views (9F5A, A242 : computed by the original at its start ;
	lea	$9F5A(a5),a1		;  start_state.view_vectors)
	move.w	#62*3-1,d0
.v1:	move.l	(a0)+,(a1)+
	dbra	d0,.v1
	lea	vv_top,a0
	lea	$A242(a5),a1
	move.w	#62*3-1,d0
.v2:	move.l	(a0)+,(a1)+
	dbra	d0,.v2
	bra	flight_factors_ready

	ifd	DISPLAY
; 0x6137 (P : hook_pause) : the screen shown, 20 ticks of 60 Hz (0xee36), the keys held forgotten, a new key
; (or a button of the joypad, after its Pause released) awaited (0xe86e), then all released (else P, still
; held, would pause again at the next step) ; the flight goes
; on from now (last : no catching up), the pause counted in fly_ticks (84B4, real time).
pause_wait:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
	bsr	clock50
	move.l	d0,d7
	moveq	#17,d6			; (20 ticks of 60 Hz)
	add.l	d0,d6
.w:	bsr	vsync
	bsr	clock50
	cmp.l	d6,d0
	blt.s	.w
	bsr	kb_reset
	moveq	#0,d5			; (the joypad seen at rest : its Pause released)
.k:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.u
	bsr	.pad
	beq.s	.k0
	tst.w	d5			; a button of the joypad, newly : the end too
	bne.s	.u
	bra.s	.k
.k0:	moveq	#1,d5
	bra.s	.k
.u:	bsr	vsync			; (released : all the keys, the joypad)
	bsr	.pad
	bne.s	.u
	lea	keys,a0
	moveq	#128-1,d0
.u1:	tst.b	(a0)+
	dbne	d0,.u1
	bne.s	.u
	bsr	clock50
	move.l	d0,last
	sub.l	d7,d0
	add.l	d0,fly_ticks
	movem.l	(sp)+,d0-d7/a0-a6
	rts
.pad:	bsr	ikbd_check		; (the joystick asked again after an overrun : ikbd.i)
	bsr	read_pad		; -> Z = 0 if the joypad of port A or the joystick is pressed (directions,
	bsr	ent_joy			;  buttons, keypad)
	moveq	#0,d0
	move.b	pad,d0
	or.b	pad_buttons,d0
	or.w	pad_keys,d0
	rts
	endc

; F12 (hook_freeze, 0x4843d) : the game frozen until F9 is pressed (the original : the keyboard's driver,
; DOS's keys until F9), the keys released ; the time frozen given back to the flight (as the pause).
freeze_wait:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	clock50
	move.l	d0,d7
	bsr	kb_reset
.k:	bsr	vsync
	bsr	kb_next
	cmp.w	#$43,d0			; F9
	bne.s	.k
.u:	bsr	vsync			; (released : all the keys)
	lea	keys,a0
	moveq	#128-1,d0
.u1:	tst.b	(a0)+
	dbne	d0,.u1
	bne.s	.u
	bsr	clock50
	move.l	d0,last
	sub.l	d7,d0
	add.l	d0,fly_ticks
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Esc held (hook_esc : the cinematics of the flight) -> d0.w <> 0
esc_held:
	moveq	#0,d0
	move.b	keys+KEY_ESC,d0
	rts

; wait until Esc is released
esc_release:
	bsr	vsync
	tst.b	keys+KEY_ESC
	bne.s	esc_release
	rts

; Image of a cinematic (hook_image : autopilot, 120 steps shown during one loop
; turn) : screen converted and shown, then wait for its tick (one step every two ticks of 50 Hz,
; like the turns) ; the loop then starts again from now (last).
image_cine:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	tst.w	cine_pace60
	bne.s	.pace
.w:	bsr	clock50
	move.l	d0,d1
	sub.l	last,d1
	cmp.l	#2,d1
	bge.s	.ok
	bsr	vsync
	bra.s	.w
.ok:	move.l	d0,last
	movem.l	(sp)+,d0-d7/a0-a6
	rts
.pace:	bsr	clock50			; (cine_pace60 : an image every n ticks of 60 Hz, in 1/300 s : the
	mulu.l	#6,d0			;  take-off, 5 like the original on its PC of reference)
	move.w	cine_pace60,d1
	mulu.w	#5,d1
	add.l	cine_due,d1
	move.l	d0,d2
	sub.l	#30,d2			; (late by 0.1 s, or the first image : from now)
	cmp.l	d2,d1
	bge.s	.d
	move.l	d0,d1
.d:	move.l	d1,cine_due
.w2:	bsr	clock50
	mulu.l	#6,d0
	cmp.l	cine_due,d0
	bge.s	.ok2
	bsr	vsync
	bra.s	.w2
.ok2:	bsr	clock50
	bra.s	.ok

; Wait of the debriefing (hook_wait, 0x7adb) : d0.w = ticks of 60 Hz, or a key newly
; pressed (the keys already held, or those of the autotest, do not count) ; image shown first.
wait_db:
	movem.l	d0-d7/a0-a6,-(sp)
	mulu	#5,d0			; (ticks of 50 Hz)
	divu	#6,d0
	and.l	#$ffff,d0
	move.l	d0,d4
	lea	keys,a0		; keys held at the start
	lea	at_held,a1
	moveq	#128/4-1,d1
.c:	move.l	(a0)+,(a1)+
	dbra	d1,.c
	bsr	image_cine
	bsr	clock50
	move.l	d0,d5
.w:	bsr	vsync
	lea	keys,a0
	lea	at_held,a1
	moveq	#128-1,d1
.k:	move.b	(a1)+,d2
	not.b	d2
	and.b	(a0)+,d2
	bne.s	.f
	dbra	d1,.k
	bsr	clock50
	sub.l	d5,d0
	cmp.l	d4,d0
	blt.s	.w
.f:	bsr	clock50
	move.l	d0,last
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Fade of the death (hook_fade, 0xee9b) : d0 = target colour ; one step per VBL of 70 Hz like
; the original (wait for the vertical retrace, port 3DA) : 7 steps every 5 ticks of 50 Hz, screen
; converted and shown after those of each tick.
fade_screen:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	fade_start
	bra.s	fade_run
; Fade in (0xf1e8) : d0 = the colour of the start (the scene's corner) : the colours present on the screen from
; it to their values, the same pace.
fade_in_screen:
	movem.l	d0-d7/a0-a6,-(sp)
	bsr	fade_in_start
fade_run:
	bsr	clock50
	move.l	d0,fd_t
	clr.w	fd_credit
.l:	bsr	clock50
	move.l	d0,d1
	sub.l	fd_t,d1
	move.l	d0,fd_t
	mulu	#7,d1
	add.w	d1,fd_credit
	moveq	#0,d5			; (finished ?)
.p:	cmp.w	#5,fd_credit
	blt.s	.m
	subq.w	#5,fd_credit
	bsr	fade_step
	bne.s	.p
	moveq	#1,d5
.m:	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
	bsr	vsync
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	tst.w	d5
	beq.s	.l
	bsr	clock50
	move.l	d0,last
	movem.l	(sp)+,d0-d7/a0-a6
	rts

	section	bss
fd_t:		ds.l	1		;  of the last step
fd_credit:	ds.w	1		; steps of 70 Hz due, x 5
	section	text

; Debriefing of the commander after the summary (0x406e0 : promotion, 0x35cf8 ; briefing.i, mission_end.i).
debriefing_cdr:
	lea	fm_before_debrief,a0
	bsr	logique
	move.w	d0,db_played
	ble.s	.f
	lea	.begin,a0
	bsr	logique
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	lea	debrief_end,a0
	bsr	logique
.f:	lea	.after,a0
	bsr	logique
	lea	state_mem,a5		; dead wingman (9E42), campaign not finished : his funeral
	tst.w	$9e42(a5)		; (0x3a385(0) ; series and mission of the one just finished)
	beq.s	.s
	cmp.b	#-1,fm_ns
	beq.s	.s
	moveq	#0,d0
	bsr	funeral
.s:	lea	.next,a0		; next series and mission (0x4082a)
	bra	logique
.next:	bsr	fm_next
	moveq	#0,d0
	rts
.begin:	move.b	fm_a,d0
	ext.w	d0
	move.b	fm_b,d1
	ext.w	d1
	bsr	debrief_start
	moveq	#0,d0
	rts
.after:	move.w	db_played,d0
	bsr	fm_after_debrief
	moveq	#0,d0
	rts

; The colonel's office (0x35e33 ; 2FFA = 1 : promotion, ejection, new fighter ; the campaign not finished),
; between the debriefing and the next mission (briefing.i office_*) -> d0.l = -1 : a branch not modelled.
office_play:
	lea	state_mem,a5
	cmp.w	#1,$2ffa(a5)
	bne.s	.f
	cmp.b	#-1,fm_ns
	beq.s	.f
	lea	office_start,a0
	bsr	logique
	tst.l	d0
	bmi.s	.r
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	tst.w	nm_code
	bne.s	.nm
	lea	office_end,a0
	bra	logique
.nm:	moveq	#-1,d0
.r:	rts
.f:	moveq	#0,d0
	rts

; The medal ceremony (0x33511 ; 3006 : the medal ; the campaign not finished), after the colonel's office
; (briefing.i medal_*) -> d0.l = -1 : a branch not modelled.
medal_play:
	lea	state_mem,a5
	cmp.w	#-1,$3006(a5)
	beq.s	.f
	cmp.b	#-1,fm_ns
	beq.s	.f
	move.w	$3006(a5),d0
	lea	medal_start,a0
	bsr	logique
	tst.l	d0
	bmi.s	.r
	bne.s	.f			; (the Golden Sun a second time : nothing)
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	tst.w	nm_code
	bne.s	.nm
	lea	medal_end,a0
	bra	logique
.nm:	moveq	#-1,d0
.r:	rts
.f:	moveq	#0,d0
	rts

; The cinematic of the end of a series (0x4847b ; 3008 : the cinematic, 300A its variant ; the campaign not
; finished), after the medal ceremony (briefing.i cine_*) : "Meanwhile..." for 100 ticks of 60 Hz, then the lines
; -> d0.l = -1 : a branch not modelled.
cine_play:
	lea	state_mem,a5
	cmp.w	#-1,$3008(a5)
	beq	.f
	cmp.b	#-1,fm_ns
	beq	.f
	move.w	$3008(a5),d0
	move.w	$300A(a5),d1
	lea	cine_start,a0
	bsr	logique
	tst.l	d0
	bmi	.r
	moveq	#0,d0			; "Meanwhile..." faded in (0xf1e8 : from the scene's corner)
	move.l	disp_screen,a0
	move.b	24*320(a0),d0
	bsr	fade_in_screen
	bsr	clock50
	move.l	d0,last
.t:	bsr	vsync			; (100 ticks of 60 Hz : 83 of 50 Hz ; Space, Esc : at once)
	lea	keys,a0
	tst.b	KEY_ESC(a0)
	bne.s	.e
	tst.b	KEY_SPACE(a0)
	bne.s	.e
	bsr	clock50
	sub.l	last,d0
	cmp.l	#83,d0
	blo.s	.t
.e:	lea	cine_title_end,a0
	bsr	logique
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	tst.w	nm_code
	bne.s	.nm
	lea	cine_end,a0
	bra	logique
.nm:	moveq	#-1,d0
.r:	rts
.f:	moveq	#0,d0
	rts

; The end of the campaign (0x4077a, the next series -1 ; ending.i) : the medal (3006), then by 3008 : 0x40 the
; victory and the credits with fireworks, 0x41 the defeat and the credits, -1 the credits, else the series'
; cinematic and the credits (fireworks if 300A = 0) ; 300C = 0. -> d0.l = -1 : a branch not modelled.
end_play:
	lea	state_mem,a5
	move.l	#end_key,en_key_hook
	cmp.w	#-1,$3006(a5)
	beq.s	.e
	move.w	$3006(a5),d0
	lea	medal_start,a0
	bsr	logique
	tst.l	d0
	bmi	.r
	bne.s	.e
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	tst.w	nm_code
	bne	.nm
	lea	medal_end,a0
	bsr	logique
.e:	moveq	#0,d4			; (fireworks)
	move.w	$3008(a5),d0
	cmp.w	#-1,d0
	beq.s	.c
	cmp.w	#$40,d0
	bne.s	.d
	lea	en_victory,a0
	bsr	logique
	tst.l	d0
	bmi.s	.r
	moveq	#1,d4
	bra.s	.c
.d:	cmp.w	#$41,d0
	bne.s	.m
	lea	en_defeat,a0
	bsr	logique
	tst.l	d0
	bmi.s	.r
	bra.s	.c
.m:	tst.w	$300A(a5)		; (another cinematic : 0x4847b)
	seq	d4
	and.w	#1,d4
	move.b	#0,fm_ns		; (cine_play : the campaign not finished)
	bsr	cine_play
	move.b	#-1,fm_ns
	tst.l	d0
	bmi.s	.r
.c:	lea	state_mem,a5
	move.w	d4,d0
	lea	en_credits,a0
	bsr	logique
	tst.l	d0
	bmi.s	.r
	clr.w	$300C(a5)
	moveq	#0,d0
.r:	clr.l	en_key_hook
	rts
.nm:	moveq	#-1,d0
	bra.s	.r
; the uniform's wait (0x79fe) : a key, a click, or 10 s
end_key:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	screen_front,a0		; (the subtitle drawn after the image : the screen shown)
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	bsr	clock50
	move.l	d0,d4
.w:	bsr	vsync
	lea	keys,a0
	tst.b	KEY_ESC(a0)
	bne.s	.f
	tst.b	KEY_SPACE(a0)
	bne.s	.f
	tst.b	mouse_buttons
	bne.s	.f
	bsr	clock50
	sub.l	d4,d0
	cmp.l	#500,d0
	blo.s	.w
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts

; The introduction (intro.i : F_492c0) : an image per VBL at most, the music's clock the real VBLs ;
; a key newly pressed or a click : Esc ; the fade in (0xf1e8) one step per VBL.
intro_play:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	hook_image,-(sp)
	move.l	#ip_image,hook_image
	move.l	#ip_key,hook_key
	move.l	#ip_clock,hook_clock
	move.l	#vsync,hook_tick
	move.l	#ip_fadein,hook_fadein
	bsr	kb_reset
	move.b	mouse_buttons,tmn_buttons
	bsr	clock50
	move.l	d0,ip_t0
	move.w	#1,disp_dac_change
	lea	F_492c0,a0
	bsr	logique
	move.l	(sp)+,hook_image
	clr.l	hook_key
	clr.l	hook_clock
	clr.l	hook_tick
	clr.l	hook_fadein
	ifd	PAULA
	clr.l	in_pa_music
	endc
	move.w	#1,disp_dac_change
	movem.l	(sp)+,d0-d7/a0-a6
	rts
; The attract demo (attract.i : at_demo) : a step every two ticks of 50 Hz (image_cine, like the
; flight) ; a key newly pressed or a click : the end.
demo_play:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	#ip_key,hook_key
	bsr	kb_reset
	move.b	mouse_buttons,tmn_buttons
	bsr	clock50
	move.l	d0,last
	move.w	#1,disp_dac_change
	lea	at_demo,a0
	bsr	logique
	clr.l	hook_key
	move.w	#1,disp_dac_change
	movem.l	(sp)+,d0-d7/a0-a6
	rts
ip_image:				; (the screen converted, shown, a VBL)
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
	bsr	vsync
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	movem.l	(sp)+,d0-d7/a0-a6
	rts
ip_clock:				; -> d0.l = VBLs since the start
	bsr	clock50
	sub.l	ip_t0,d0
	rts
ip_key:					; -> d0.w <> 0 : a key newly pressed or a click
	bsr	kb_next
	tst.w	d0
	bne.s	.f
	move.b	mouse_buttons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	and.w	#1,d0
.f:	rts
ip_fadein:				; (0xf1e8 : from the colour of the scene's corner, a step per VBL)
	movem.l	d0-d7/a0-a6,-(sp)
	lea	state_mem,a5
	ifd	PAULA
	move.l	in_pa_music,d1		; deferred Paula music : start at the fade
	beq.s	.nm
	move.l	#$c8aa,d0
	bsr	call_snd
	clr.l	in_pa_music
	move.w	#1,pa_gate_order
.nm:
	endc
	moveq	#0,d0
	move.l	disp_screen,a0
	move.b	24*320(a0),d0
	bsr	fade_in_start
.l:	bsr	ip_image
	bsr	fade_step
	bne.s	.l
	bsr	ip_image
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Title menu (title_menu.i), interactive : mouse (relative moves of ikbd.i, left button : click),
; new key presses (S, C, Enter, Space ; 1 to 4 : the TrainSim against that opponent, a test until
; the bar is done ; Esc : quit) ; the cursor drawn over a clean copy of the screen, shown when it
; changes. A saved game in SAVEGAME.WLD : three buttons ; Secret Missions : the SM choice (key 1 or
; 2, Esc : back). -> d0.w = 0 Start Vega Campaign, 1 Continue Campaign, TM_SM1 Secret Missions 1,
; TM_SM2 Secret Missions 2, $100 + n : TrainSim against opponent n (0 to 3), -1 : Esc.
title_menu:
	movem.l	d2-d7/a2-a4,-(sp)
	bsr	sg_read			; (a saved game : three buttons, 0x37c7e)
	lea	state_mem,a5
	move.w	#1,$9a8a(a5)		; SM always available (three campaigns)
	bsr	sg_has_game
	bsr	tm_start
	bsr	.clean
	bsr	.held
	clr.l	mouse_dx
.l:	bsr	vsync
	lea	state_mem,a5
	move.w	mouse_dx,d0		; mouse : cursor moved, kept on the screen
	move.w	mouse_dy,d1
	clr.l	mouse_dx
	move.w	d0,d2
	or.w	d1,d2
	beq.s	.b
	add.w	$84a4(a5),d0
	bpl.s	.x1
	moveq	#0,d0
.x1:	cmp.w	#319,d0
	ble.s	.x2
	move.w	#319,d0
.x2:	add.w	$84a6(a5),d1
	bpl.s	.y1
	moveq	#0,d1
.y1:	cmp.w	#199,d1
	ble.s	.y2
	move.w	#199,d1
.y2:	move.w	d0,$84a4(a5)
	move.w	d1,$84a6(a5)
	st	tmn_show
.b:	move.b	mouse_buttons,d0	; left button pressed : a click
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	btst	#0,d0
	beq.s	.k
	moveq	#TM_CLICK,d0
	moveq	#0,d1
	bsr	.event
	bne	.r
.k:	lea	.key_list(pc),a2		; keys newly pressed
.k1:	moveq	#0,d1
	move.b	(a2)+,d1
	beq.s	.k3
	lea	keys,a0
	lea	tmn_held,a1
	tst.b	(a0,d1.w)
	bne.s	.kp
	clr.b	(a1,d1.w)		; (released)
	bra.s	.k1
.kp:	tst.b	(a1,d1.w)		; (held before : not a new press)
	bne.s	.k1
	st	(a1,d1.w)
	cmp.w	#1,d1			; (Esc : nothing, as the original)
	beq.s	.k1
.k2:	cmp.w	#5,d1			; 1 to 4 (codes 2 to 5) : TrainSim
	bgt.s	.k4
	move.w	d1,d0
	sub.w	#2-$100,d0
	bra	.r
.k4:	moveq	#TM_KEY,d0
	bsr	.event
	bne	.r
	bra.s	.k1
.k3:	tst.b	tmn_show
	beq	.l
	bsr	.show
	bra	.l
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.key_list:	dc.b	1,2,3,4,5,$1f,$2e,$1c,$39,0
	even

; event d0 (kind), d1 (key) at the mouse -> Z = 0 and d0 = choice when one is made (screen faded)
.event:
	move.w	$84a4(a5),d2
	move.w	$84a6(a5),d3
	bsr	tm_event
	tst.w	d0
	bmi	.e0
	cmp.w	#TM_MESSAGE,d0
	beq.s	.em
	cmp.w	#TM_SECRET,d0
	beq	.es
	move.w	d0,-(sp)
	bsr	tm_finish
	move.w	(sp)+,d0
	moveq	#-1,d1			; (Z = 0)
	rts
.em:	bsr	tm_message		; Secret Missions : their message until a new key or click
	bsr	.screen
.w:	bsr	vsync
	move.b	mouse_buttons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	bne.s	.w2
	lea	keys,a0
	lea	tmn_held,a1
	move.w	#128-1,d1
.wk:	move.b	(a0,d1.w),d0
	beq.s	.wz
	tst.b	(a1,d1.w)
	beq.s	.w2
	bra.s	.wn
.wz:	clr.b	(a1,d1.w)
.wn:	dbra	d1,.wk
	bra.s	.w
.w2:	bsr	.held
	lea	state_mem,a5
	bsr	tm_redraw
	bsr	.clean
	bra	.e0
; SM choice : the screen, keys 1, 2 (scan codes 2, 3), Esc (1)
.es:	bsr	tm_sm_choose
	bsr	.screen
.sw:	bsr	vsync
	lea	keys,a0
	lea	tmn_held,a1
	tst.b	2(a0)			; key 1 : SM1
	beq.s	.sr1
	tst.b	2(a1)
	bne.s	.sr2
	st	2(a1)
	moveq	#TM_SM1,d0
	bra.s	.sf
.sr1:	clr.b	2(a1)
.sr2:	tst.b	3(a0)			; key 2 : SM2
	beq.s	.sr3
	tst.b	3(a1)
	bne.s	.sr4
	st	3(a1)
	moveq	#TM_SM2,d0
	bra.s	.sf
.sr3:	clr.b	3(a1)
.sr4:	tst.b	1(a0)			; Esc : back to the menu
	beq.s	.sr5
	tst.b	1(a1)
	bne.s	.sr6
	st	1(a1)
	bra.s	.sb
.sr5:	clr.b	1(a1)
.sr6:	bra	.sw
.sf:	move.w	d0,-(sp)		; SM chosen : fade and return
	bsr	tm_finish
	move.w	(sp)+,d0
	moveq	#-1,d1			; (Z = 0)
	rts
.sb:	bsr	.held			; Esc : back to the menu
	lea	state_mem,a5
	bsr	tm_redraw
	bsr	.clean
.e0:	moveq	#0,d0			; (Z = 1)
	rts

; clean copy of the screen (without the cursor) ; to be shown
.clean:
	lea	screen_idx,a0
	lea	tmn_clean,a1
	move.w	#64000/16-1,d0
.c:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d0,.c
	st	tmn_show
	rts

; keys held now : marked held (a key counts when pressed again)
.held:
	lea	keys,a0
	lea	tmn_held,a1
	move.w	#128-1,d0
.h:	tst.b	(a0,d0.w)
	sne	(a1,d0.w)
	dbra	d0,.h
	move.b	mouse_buttons,tmn_buttons
	rts

; the clean screen, the cursor (image tm_cursor of [84F7]) at the mouse, shown
.show:
	clr.b	tmn_show
	lea	tmn_clean,a0
	lea	screen_idx,a1
	move.w	#64000/16-1,d0
.s:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	dbra	d0,.s
	move.w	#TM_SCREEN,p_desc	; (copied : every line to be converted again, the old cursor
	clr.w	p_dclip			;  with them)
	bsr	surface
	moveq	#0,d0
	move.w	#199,d1
	bsr	mark_lines
	bsr	tm_cursor
	move.w	#TM_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$84a4(a5),p_x
	move.w	$84a6(a5),p_y
	move.l	$84f7(a5),p_img
	move.w	d0,p_idx
	bsr	tm_image
.screen:
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	rts

; Funeral (0x3a385, funeral.i) : d0.w = p (1 : the player, 0 : a wingman) ; eulogies played by
; replies_loop (debrief_un) -> d0 = -1 if a branch is not modelled.
; Esc (a line, an image : fu_esc) : to the end (0x3a9c3 : fu_end).
funeral:
	move.w	d0,fu_arg
	sf	fu_esc
	bsr	clock50
	move.l	d0,last
	lea	.begin(pc),a0
	bsr	logique
	tst.l	d0
	bmi.s	.f
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	tst.b	rl_esc
	bne.s	.x
	lea	fu_ceremony,a0
	bsr	logique
	tst.l	d0
	bmi.s	.f
	tst.b	fu_esc
	bne.s	.x
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	tst.b	rl_esc
	bne.s	.x
	lea	fu_volleys,a0
	bsr	logique
	bra.s	.r
.x:	lea	.end(pc),a0
	bsr	logique
.r:	move.l	d0,-(sp)
	bsr	esc_release		; (Esc released : it would act on what follows)
	move.l	(sp)+,d0
.f:	rts
.begin:	move.w	fu_arg,d0
	bra	fu_start
.end:	bsr	fu_eulogy_end		; (face and eyes of the eulogy released)
	bra	fu_end

; (logic) line of the debriefing from brief_k (conditions : debrief_reply) ready -> d0 = 1
; (brief_k = the line played), 0 at the end
debrief_un:
	move.w	brief_k,d0
	bsr	debrief_reply
	tst.w	d0
	bmi.s	.f
	move.w	d0,brief_k
	moveq	#1,d0
	rts
.f:	moveq	#0,d0
	rts

; (logic) line brief_k ready (brief_play) ; before the first one : mission, navigation points,
; screen cleared -> d0 = 1, 0 at the end
brief_un:
	tst.w	brief_k			; (before the first line : mission and navigation points)
	bne.s	.m
	bsr	campaign_pos
	bsr	brief_prepare
.m:	move.l	brief_m,a0
	move.w	brief_k,d0
	bsr	brief_reply
	cmp.b	#BR_END,(a1)
	beq.s	.over
	tst.w	brief_k
	bne.s	.s
	bsr	brief_start
.s:	move.l	brief_m,a0
	move.w	brief_k,d0
	bsr	brief_play
	moveq	#1,d0
	rts
.over:	moveq	#0,d0
	rts
	endc

; Campaign mission played (campaign_pos) : preparation, start of the launch.
mission_start:
	bsr	campaign_pos
	bra	F_mission_start

; -> d0.w = series (C256), d1.w = mission (C255) of the campaign ; series 0 (tests, starting state
; without a campaign) : Enyo 1 (1, 0).
campaign_pos:
	move.b	$c256(a5),d0
	ext.w	d0
	bgt.s	.c
	moveq	#1,d0
	moveq	#0,d1
	rts
.c:	move.b	$c255(a5),d1
	ext.w	d1
	rts

; The flight loop (0x6e29's turns) until its end -> d0.l = AE, or -1 (a branch not done : its code in
; nm_code). The rate of the original (docs/decisions.md 2026-10-31) : a step lasts what its frame costs on the
; PC of reference (GOG's DOSBox, 4 000 000 instructions / s : turn_cost) : credit of RATE_TICK per tick of
; 50 Hz, a turn as long as it is not negative, its cost taken off (TURNS_MAX caught up at most, the frame
; drawn by the last one) ; ~22 steps/s in a quiet flight, 10-12 in a fight of the campaign. -DFIXED_RATE
; (AUTOTEST) : a turn every two ticks (25 steps/s).
	ifnd	FIXED_RATE
fly:
	bsr	ikbd_resync		; (a joystick's event lost on the way here, loadings : ikbd.i ; the flight
	bsr	clock50			;  is the only place that reads it, with the pause)
	move.l	d0,last
	clr.l	credit
	move.l	#RATE_MIN,cost_last
	ifd	RATE_SLACK		; (-DRATE_SLACK=n : on a machine not accelerated, the reference PC n % slower :
	move.l	#RATE_TICK,rate_tick	;  a step late by less than n % is drawn, not caught up by steps without a frame ;
	bsr	machine_full		;  docs/decisions.md 2026-11-07)
	bne.s	.pace
	move.l	#RATE_TICK*(100-RATE_SLACK)/100,rate_tick
.pace:	tst.b	speed_limiter		; F10 : the non-accelerated rate on an accelerated machine (loop.i)
	beq.s	.nsl
	move.l	#RATE_TICK*(100-RATE_SLACK)/100,rate_tick
.nsl:
	endc
.loop:
	bsr	clock50
	move.l	d0,d1
	sub.l	last,d1
	add.l	d1,fly_ticks
	move.l	d0,last
	ifd	RATE_TRACE		; (VOLRT : turns and ticks of the flight at $3f0, scripts/memtrace.sh)
	move.l	turns,$3f0.w
	move.l	fly_ticks,$3f4.w
	endc
	ifd	RATE_SLACK
	mulu.l	rate_tick,d1
	else
	mulu.l	#RATE_TICK,d1
	endc
	add.l	d1,credit
	bmi	.render
	moveq	#TURNS_MAX-1,d1
.turn:
	ifd	DISPLAY			; (another turn follows : this one without a frame ; the last one draws)
	ifd	IMAGE_EVERY
	move.l	turns,d0
	addq.l	#1,d0
	divu	#IMAGE_EVERY,d0
	swap	d0
	cmp.w	#IMAGE_EVERY-1,d0
	sne	disp_skip
	else
	sf	disp_skip
	tst.w	d1
	beq.s	.dr
	move.l	credit,d0
	sub.l	cost_last,d0
	spl	disp_skip
.dr:
	endc
	endc
	ifd	PLAY_STATS		; (-DPLAY_STATS : the steps of the flights, with / without a frame, and the
	tst.b	disp_skip		;  time of the drawn ones : shown at the exit)
	beq.s	.sd
	addq.l	#1,st_skip
	bsr	one_turn
	bra.s	.se
.sd:	addq.l	#1,st_drawn
	move.l	$4ba.w,-(sp)
	bsr	one_turn
	move.l	$4ba.w,d2
	sub.l	(sp)+,d2
	add.l	d2,st_dtime
.se:
	else
	bsr	one_turn
	endc
	tst.l	d0
	bne	.end
	ifd	BENCH_FIGHT		; (VOLMF : the fight there, BENCH_FIGHT active objects or more : the measure)
	cmp.l	#BENCH_FROM,turns	; (after the launch and the arrival at the point : VOLAC at 300)
	blo.s	.nf
	bsr	active_count
	cmp.w	#BENCH_FIGHT,d0
	blt.s	.nf
	move.w	d0,b_active
	move.l	turns,b_start
	bsr	mesurer
	moveq	#5,d0
	bra	.end
.nf:
	endc
	bsr	turn_cost
	move.l	d0,cost_last
	sub.l	d0,credit
	bmi	.render
	dbra	d1,.turn
	ifd	PLAY_STATS
	addq.l	#1,st_lost		; (TURNS_MAX steps caught up and still late : the game slowed down)
	endc
	clr.l	credit			; (too late : we start again from now)
	bra	.render
	else
fly:
	bsr	ikbd_resync		; (as above)
	bsr	clock50
	move.l	d0,last
.loop:
	ifd	QUIT_KEY
	bsr	quit_poll
	endc
	bsr	clock50		; one turn every two ticks of 50 Hz
	move.l	d0,d1
	sub.l	last,d1
	lsr.l	#1,d1
	beq.s	.render
	cmp.l	#TURNS_MAX,d1
	bls.s	.n
	move.l	d0,last		; (too late : we start again from now)
	moveq	#TURNS_MAX,d1
	bra.s	.t0
.n:	move.l	d1,d0
	add.l	d0,d0
	add.l	d0,last
.t0:	subq.w	#1,d1
.turn:
	ifd	DISPLAY
	ifd	IMAGE_EVERY		; (test : -DIMAGE_EVERY=n, one frame every n turns, imposed)
	move.l	turns,d0
	addq.l	#1,d0
	divu	#IMAGE_EVERY,d0
	swap	d0
	cmp.w	#IMAGE_EVERY-1,d0
	sne	disp_skip
	else
	tst.w	d1			; (other turns follow : this one without a frame ; the
	sne	disp_skip		;  last one draws : cockpit.i, disp_hook)
	endc
	endc
	bsr	one_turn
	tst.l	d0
	bne	.end
	ifd	BENCH_FIGHT		; (VOLMF : the fight there : the measure)
	cmp.l	#BENCH_FROM,turns	; (after the launch and the arrival at the point : VOLAC at 300)
	blo.s	.nf2
	bsr	active_count
	cmp.w	#BENCH_FIGHT,d0
	blt.s	.nf2
	move.w	d0,b_active
	move.l	turns,b_start
	bsr	mesurer
	moveq	#5,d0
	bra	.end
.nf2:
	endc
	dbra	d1,.turn
	endc
.render:
	ifd	DISPLAY
	move.l	screen_front,a0		; (a single screen, like the VGA)
	bsr	disp_convert
	ifd	CHECK_TC
	move.l	screen_front,a0		; (check : frame = screen in index)
	bsr	disp_check
	endc
	move.l	screen_front,a0		; address given again to the Videl at each frame : the TOS 4.04 of a
	bsr	show_screen		; real Falcon does not keep that of VsetScreen (white screen,
	bsr	vsync			; 2026-10-24 ; Hatari keeps it)
	ifd	SCREEN16
	bsr	black_border
	endc
	ifd	SCREEN8
	bsr	disp_palette_write	; (palette of the game written again after each VBL : the TOS 4.04 may
	endc				;  put its own back)
	ifd	DIAG
	addq.l	#1,diag_img		; state after the frames 1, 2, 50 and 200
	move.l	diag_img,d0
	cmp.l	#2,d0
	bls.s	.dg
	cmp.l	#50,d0
	beq.s	.dg
	cmp.l	#200,d0
	bne.s	.dg2
.dg:	bsr	diag_state
.dg2:
	endc
	bra	.loop
	endc
	move.l	screen_back,a0
	bsr	draw
	move.l	screen_back,a0
	bsr	show_screen
	bsr	vsync
	move.l	screen_front,d0
	move.l	screen_back,screen_front
	move.l	d0,screen_back
	bra	.loop
.end:	ifd	DISPLAY			; (the loop's end, 0x6f12 : the colours of the lights and of the view's background,
	move.l	d0,-(sp)		;  a hit's red not left on the next screens)
	lea	colours_3e9f7,a0
	bsr	logique
	move.l	(sp)+,d0
	endc
	rts

; New campaign (0x404c3 with 0x419ee and [3004]) : reset (0x37869) ; the TrainSim from stage 2 with
; 4 000 points, the wave forced (mission.i, ts_forced_wave), each stage launched and flown (fly) :
; won, "Victory" after the third, else the next ; lost (the time out) : "Game Over" ; then the end of
; the stages (0x30cea, 0x3f459, 0x3f63c), the score placed, the name and callsign entered, the high
; score screen until a key ; [3004] = 0, series 0 (9D90, C282), 9D92 = -1. -> d0.l = 0, AE (Esc in
; flight : 5) or -1 (a branch not done).
new_campaign:
	movem.l	d2-d7/a2-a4,-(sp)
	lea	ms_select,a0
	bsr	logique
	tst.l	d0
	bne	.r
	move.w	campaign_num,$c282(a5)	; (saved games : C282 = the campaign)
	tst.b	nc_bar
	bne	.bi
	lea	.reset(pc),a0
	bsr	logique
	tst.l	d0
	bne	.r
.go:	lea	state_mem,a5
	move.w	$c282(a5),nc_c282
	move.w	$9d90(a5),nc_9d90
	clr.w	$c282(a5)
	clr.w	$9d90(a5)
.st:	lea	F_stage_start,a0	; a stage : launched (40 steps), flown
	move.l	#F_3b4ee_step,launch_step
	move.l	#F_stage_end,launch_end
	move.w	#LAUNCH_STEP,launch_left
	bsr	logique
	cmp.l	#-1,d0			; (F_stage_start leaves d0 : only -1 counts)
	beq	.r
	bsr	fly
	lea	state_mem,a5
	cmp.l	#1,d0
	beq.s	.won
	cmp.l	#5,d0			; (Esc : lost, as the original's stage)
	beq.s	.lost
	cmp.l	#4,d0
	bne	.r			; (a branch not done)
.lost:	move.w	#4,$ae(a5)		; lost : "Game Over"
	bsr	clock50
	move.l	d0,last
	lea	ts_game_over,a0
	bsr	logique
	tst.l	d0
	bne	.r
	lea	state_mem,a5
	move.w	#4,$3079(a5)
	bra.s	.nx
.won:	cmp.w	#3,$3079(a5)
	bge.s	.vic
	clr.w	$307b(a5)
	bra.s	.inc
.vic:	bsr	clock50
	move.l	d0,last
	lea	ts_victory,a0
	bsr	logique
	tst.l	d0
	bne	.r
	lea	state_mem,a5
.inc:	addq.w	#1,$3079(a5)
.nx:	cmp.w	#4,$3079(a5)
	blt	.st
	move.w	nc_c282,$c282(a5)
	move.w	nc_9d90,$9d90(a5)
	lea	.end(pc),a0		; end of the stages, the score placed
	bsr	logique
	tst.l	d0
	bne	.r
	tst.b	nc_bar
	bne	.bs
	lea	ts_ne_start,a0		; the name and callsign
	bsr	.logic0
	bne	.r
	move.w	#1,disp_dac_change	; (screen converted whole : the cinematic's view was shown
	bsr	screen_show		;  straight in true color)
	bsr	kb_reset
.k:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	beq.s	.k
	bsr	kb_ascii
	tst.w	d0
	beq.s	.k
	move.w	d0,nc_key
	lea	.key(pc),a0
	bsr	logique
	move.l	d0,d7
	bmi	.r
	bsr	screen_show
	tst.l	d7
	beq.s	.k
.hs:	lea	ts_hs_start,a0		; high scores : the table 12 s, then the strip scrolled up (a step
	bsr	.logic0			;  every 3 ticks of 60 Hz), again, until a key
	bne	.r
	move.w	#1,disp_dac_change
	bsr	kb_reset
.t:	lea	ts_hs_table,a0
	bsr	.logic0
	bne	.r
	bsr	screen_show
	bsr	clock50
	move.l	d0,d6
.tw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.e
	bsr	clock50
	sub.l	d6,d0
	cmp.l	#600,d0			; (720 ticks of 60 Hz)
	blt.s	.tw
	lea	ts_hs_scroll_start,a0
	bsr	.logic0
	bne	.r
	bsr	clock50
	mulu.l	#6,d0
	move.l	d0,d6			; (ticks of 60 Hz x 5)
.sw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.e
	bsr	clock50
	mulu.l	#6,d0
	move.l	d0,d1
	sub.l	d6,d1
	cmp.l	#15,d1			; (3 ticks of 60 Hz)
	blt.s	.sw
	add.l	#15,d6
	lea	ts_hs_scroll_step,a0
	bsr	logique
	move.l	d0,d7
	bmi	.r
	bsr	screen_show
	tst.l	d7
	bne.s	.sw
	bra	.t
.e:	lea	state_mem,a5		; [3004] = 0, series 0
	clr.w	$3077(a5)
	tst.b	nc_bar
	beq.s	.e1
	sf	nc_bar			; (at the bar : the campaign's series stay)
	moveq	#0,d0
	bra.s	.r
.e1:
	clr.w	$3004(a5)
	move.w	campaign_num,$c282(a5)
	move.w	campaign_num,$9d90(a5)
	move.w	#-1,$9d92(a5)
	clr.w	$1bb6(a5)
	moveq	#0,d0
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.logic0:			; (logic for a routine that leaves d0 : Z = 1 when done)
	move.l	a0,nc_call
	lea	.call(pc),a0
	bsr	logique
	tst.l	d0
	rts
.call:	move.l	nc_call,a0
	jsr	(a0)
	moveq	#0,d0
	rts
.reset:	move.w	#1,$300c(a5)		; 0x404c3 : a game (the barracks : "Mission Hangar")
	bsr	ts_37869		; 0x37869 ; 0x419ee : stage 2, 4 000 points, the TrainSim cockpit
	move.w	#$10,$c178(a5)		; (as the title leaves it, 0x30e9f(0x10) : the forced wave finds
	move.w	#1,$3004(a5)		;  no wave of its own, the time runs out, as in the original)
	clr.w	$307b(a5)
	move.w	#2,$3079(a5)
	move.l	#$fa0,$9d98(a5)
	clr.w	$c4(a5)
	move.b	#4,$bff4(a5)
	move.b	#$15,$9d64(a5)
	moveq	#0,d0
	rts
.end:	bsr	F_30cea			; (0x419ee after the stages)
	bsr	F_3f459
	bsr	F_3f63c
	move.l	$9d98(a5),d0
	bsr	ts_score_place
	move.w	d0,nc_place
	moveq	#0,d0
	rts
.bi:	lea	.bstart(pc),a0		; the TrainSim asked at the bar : its enemy (Esc : back)
	bsr	logique
	lea	.btab(pc),a0
	st	scene_esc
	bsr	scene_play
	sf	scene_esc
	lea	state_mem,a5
	tst.l	d0
	bmi.s	.b9
	cmp.l	#4,d0
	bge.s	.b8
	move.w	d0,$3079(a5)
	bra	.go
.b8:	moveq	#0,d0
.b9:	sf	nc_bar
	bra	.r
.bstart:
	clr.w	$3004(a5)
	clr.w	$307b(a5)
	clr.w	$3079(a5)
	clr.l	$9d98(a5)
	clr.w	$c4(a5)
	move.b	#4,$bff4(a5)
	move.b	#$15,$9d64(a5)
	moveq	#0,d0
	rts
.btab:	dc.l	ts_sel_start,ts_sel_none,ts_sel_none,ts_sel_click,ts_sel_none
	dc.w	45
	dc.l	0
.bs:	lea	.btext(pc),a0		; the place, or "SORRY", until a key or a click
	bsr	logique
	move.w	#1,disp_dac_change
	bsr	screen_show
	bsr	kb_reset
	move.b	mouse_buttons,tmn_buttons
.bw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne	.hs
	move.b	mouse_buttons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	btst	#0,d0
	beq.s	.bw
	bra	.hs
.btext:	move.w	nc_place,d0
	bra	ts_score_text
.key:	move.w	nc_key,d0
	bsr	ts_ne_key
	ext.l	d0
	rts

; The bar (bar.i), interactive : a step every 9 ticks of 60 Hz (scene_play). -> d0.l = BAR_DOOR,
; BAR_TRAINSIM, or -1 (a branch not done).
bar_play:
	lea	.tab(pc),a0
	bra	scene_play
.tab:	dc.l	bar_start,bar_step,bar_status,bar_click,bar_finish
	dc.w	45			; (9 ticks of 60 Hz)
	dc.l	bar_talk		; (clicks 0-2 : a conversation, 3 : the killboard)

; The barracks (barracks.i), interactive : a step every 2 ticks of 60 Hz ; SAVEGAME.WLD read first (made
; again when it is not there : written whole) ; a slot's zone, "Load a game first." : br_action. -> d0.l
; = BR_MISSION, BR_BACK, BR_QUIT, or -1 (a branch not done).
barracks_play:
	bsr	sg_read
	lea	sg_open,a0
	bsr	logique
	bsr	sg_write
	lea	.tab(pc),a0
	bra	scene_play
.tab:	dc.l	barracks_start,barracks_step,barracks_status,barracks_click,.over
	dc.w	10			; (2 ticks of 60 Hz)
	dc.l	br_action
.over:	move.l	#$7f11,d0		; (0x38cf4 : the music stopped)
	bra	call_snd

; The barracks' results BR_SLOT, BR_FIRST, BR_MEDALS (d0.w) : "View your medals" (the uniform, until a key
; or a click), a slot's zone (0x38943 : savegame.i, its boxes and
; the keys they wait for ; SAVEGAME.WLD written after a save : sg_write ; failed, "Error: Game %s not
; saved." ; then the slots' texts and the scene again), "Load a game first." (0x38061 : until a key or a
; click). The mouse cursor is not shown meanwhile (the original hides it). -> d0.l = 0, or -1 (a branch
; not done).
br_action:
	movem.l	d2-d7/a2-a4,-(sp)
	cmp.w	#BR_FIRST,d0
	beq	.first
	cmp.w	#BR_MEDALS,d0
	beq	.medals
	lea	.begin(pc),a0
	bsr	.logic
	bmi	.r
	cmp.w	#SG_FIRST_BOX,d7
	beq	.fb
	cmp.w	#SG_NAME_EDIT,d7
	beq	.name
	cmp.w	#SG_LOAD_ASK,d7
	beq.s	.load
	bsr	.key			; "Replace %s? (Y/N)"
	lea	.repl(pc),a0
	bsr	.logic
	bmi	.r
	cmp.w	#SG_NAME_EDIT,d7
	beq.s	.name
	bra	.end
.load:	bsr	.key			; "Awaken %s? (Y/N)"
	lea	.lans(pc),a0
	bsr	.logic
	bmi	.r
	tst.w	d7
	beq	.end
	cmp.w	#2,d7
	beq.s	.err
	moveq	#50,d0			; "Loading Game..." : 60 ticks of 60 Hz (0xee36)
	bsr	.ticks
	bra.s	.close
.name:	bsr	.key			; the name, until Enter or Escape
	lea	.nkey(pc),a0
	bsr	.logic
	bmi	.r
	tst.w	d7
	beq.s	.name
	cmp.w	#1,d7
	bne.s	.end
	bsr	sg_write
	tst.l	d0
	beq.s	.end
	lea	sg_save_failed,a0
	bsr	.logic
	bmi	.r
.err:	moveq	#17,d0			; 0x6137 : 20 ticks, then a key
	bsr	.ticks
	bsr	.key
	bra.s	.close
.fb:	bsr	.keyclick
.close:	lea	sg_close,a0
	bsr	.logic
	bmi.s	.r
.end:	lea	br_slot_end,a0
	bsr	.logic
	bmi.s	.r
	moveq	#0,d0
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.first:	lea	sg_first,a0		; 0x38061 (not a slot : no redrawing)
	bsr	.logic
	bmi.s	.r
	bsr	.keyclick
	lea	sg_close,a0
	bsr	.logic
	bmi.s	.r
	moveq	#0,d0
	bra.s	.r
.medals:
	lea	br_medals_start,a0	; "View your medals" : the uniform until a key or a click (0x79fe)
	bsr	.logic
	bmi	.r
	beq.s	.mz
	bsr	.keyclick
	lea	br_medals_end,a0
	bsr	.logic
	bmi	.r
.mz:	moveq	#0,d0
	bra	.r
.logic:	move.l	a0,nc_call		; (routine a0 -> d7.l = its d0.w, or -1 : N = 1 ; the screen shown)
	lea	.call(pc),a0
	bsr	logique
	move.l	d0,d7
	bmi.s	.l1
	move.w	#1,disp_dac_change
	bsr	screen_show
	tst.l	d7
.l1:	rts
.call:	move.w	sg_key,d0
	move.l	nc_call,a0
	jsr	(a0)
	and.l	#$ffff,d0
	rts
.begin:	move.w	br_zone,d0
	bra	sg_begin
.repl:	bra	sg_replace_answer
.lans:	bra	sg_load_answer
.nkey:	bra	sg_name_key
.key:	bsr	kb_reset		; a key (its character) -> sg_key
.k:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	beq.s	.k
	bsr	kb_ascii
	tst.w	d0
	beq.s	.k
	move.w	d0,sg_key
	rts
.keyclick:				; a key or a click (0x79fe)
	bsr	kb_reset
	move.b	mouse_buttons,tmn_buttons
.kc:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.kf
	move.b	mouse_buttons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	beq.s	.kc
.kf:	rts
.ticks:	move.l	d0,d2			; d0 VBL of 50 Hz
	bsr	clock50
	add.l	d0,d2
.t:	bsr	vsync
	bsr	clock50
	cmp.l	d2,d0
	blt.s	.t
	rts

; SAVEGAME.WLD (GAMEDAT, the player's folder) read into sg_file (savegame.i) : sg_size = its length (one
; byte more is read : a bigger file is seen), -1 if it is not there
sg_read:
	movem.l	d0-d2/a0-a2,-(sp)
	move.l	#-1,sg_size
	clr.l	sg_wr_len
	clr.w	-(sp)			; Fopen(name, read)
	pea	sg_name(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.f
	move.w	d0,d2
	pea	sg_file
	move.l	#SG_SIZE+1,-(sp)
	move.w	d2,-(sp)
	move.w	#$3f,-(sp)		; Fread
	trap	#1
	lea	12(sp),sp
	tst.l	d0
	bmi.s	.c
	move.l	d0,sg_size
.c:	move.w	d2,-(sp)
	move.w	#$3e,-(sp)		; Fclose
	trap	#1
	addq.l	#4,sp
.f:	movem.l	(sp)+,d0-d2/a0-a2
	rts

; What savegame.i left to write (sg_wr_off, sg_wr_len : 0 nothing) written into SAVEGAME.WLD (Fopen, Fseek,
; Fwrite ; missing : Fcreate, the whole file ; the folder GAMEDAT missing : Dcreate first) -> d0.l = 0, or -1
; (not written)
sg_write:
	movem.l	d1-d3/a0-a2,-(sp)
	moveq	#0,d3
	tst.l	sg_wr_len
	beq	.f
	move.w	#2,-(sp)		; Fopen(name, read and write)
	pea	sg_name(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bpl.s	.o
	bsr	.create			; Fcreate : the whole file
	bpl.s	.n
	pea	sg_dir(pc)		; (GAMEDAT missing, deleted after the conversion : Dcreate)
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	.create
	bmi.s	.e
.n:	clr.l	sg_wr_off
	move.l	#SG_SIZE,sg_wr_len
.o:	move.w	d0,d2
	clr.w	-(sp)			; Fseek(offset, handle, from the start)
	move.w	d2,-(sp)
	move.l	sg_wr_off,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	lea	sg_file,a0
	add.l	sg_wr_off,a0
	move.l	a0,-(sp)		; Fwrite
	move.l	sg_wr_len,-(sp)
	move.w	d2,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	sg_wr_len,d0
	beq.s	.c
	moveq	#-1,d3
.c:	move.w	d2,-(sp)
	move.w	#$3e,-(sp)		; Fclose
	trap	#1
	addq.l	#4,sp
	tst.l	d0
	bpl.s	.k
.e:	moveq	#-1,d3
.k:	clr.l	sg_wr_len
.f:	move.l	d3,d0
	movem.l	(sp)+,d1-d3/a0-a2
	rts
.create:
	clr.w	-(sp)
	pea	sg_name(pc)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	rts
sg_name:	dc.b	"GAMEDAT",92,"SAVEGAME.WLD",0
sg_dir:		dc.b	"GAMEDAT",0
	even

; d0.w = k : the bar's conversation k (bar_talk_start ; replies played by replies_loop, with
; their conditions : debrief_un ; bar_talk_end), or 3 : the killboard (bar_killboard, shown until a
; new key or click : 0x79fe ; bar_killboard_end) -> d0.l = -1 if a branch is not done.
bar_talk:
	cmp.w	#BAR_KILLBOARD,d0
	beq.s	.kb
	move.w	d0,bt_k
	lea	.start(pc),a0
	bsr	logique
	tst.l	d0
	bmi.s	.f
	move.w	#1,disp_dac_change	; (screen converted whole)
	clr.w	brief_k
	lea	debrief_un,a0
	bsr	replies_loop
	lea	bar_talk_end,a0
	bsr	logique
	move.w	#1,disp_dac_change
.f:	rts
.start:	move.w	bt_k,d0
	bra	bar_talk_start
.kb:	lea	bar_killboard,a0
	bsr	logique
	tst.l	d0
	ble.s	.kf			; (not shown : too soon ; or a branch not done)
	move.w	#1,disp_dac_change
	bsr	screen_show
	bsr	kb_reset
	move.b	mouse_buttons,tmn_buttons
.kw:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.ke
	move.b	mouse_buttons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	beq.s	.kw
.ke:	lea	bar_killboard_end,a0
	bsr	logique
	move.w	#1,disp_dac_change
.kf:	rts

; A scene with zones, interactive (a0 = its routines : start, step, status line, click (d0.w = x, d1.w
; = y -> d0.w = a result, or -1), finish ; then the step's period in units of 1/300 s ; then a routine
; for the results 0-3, after which the scene goes on : d0.w = the result, or 0 : none) : a step each
; period (the clock 84B4 : ticks of 60 Hz) ; the mouse (relative moves of ikbd.i) : status line and
; cursor (bar_cursor) ; a click (left button), Enter or Space on a zone. -> d0.l = the
; click's result, or -1 (a branch not done).
SCENE_BACK	equ	9
scene_play:
	movem.l	d2-d7/a2-a4,-(sp)
	move.l	a0,scene_tab
	lea	.start(pc),a0
	bsr	logique
	tst.l	d0
	bne	.err
	lea	state_mem,a5
	ifd	START_BR_X		; (test : the mouse on a zone of the barracks)
	move.w	#START_BR_X,$84ee(a5)
	move.w	#START_BR_Y,$84f0(a5)
	endc
	ifd	START_BAR
	move.w	#112,$84ee(a5)
	move.w	#77,$84f0(a5)
	ifd	START_BOARD
	move.w	#215,$84ee(a5)		; (the mouse on the killboard)
	move.w	#62,$84f0(a5)
	endc
	endc
	ifd	START_TRAINSIM		; (test : the mouse on the TrainSim ; its choice : on the first enemy)
	move.w	#50,$84ee(a5)
	move.w	#120,$84f0(a5)
	tst.b	nc_bar
	beq.s	.sts
	move.w	#60,$84ee(a5)
	move.w	#40,$84f0(a5)
.sts:
	endc
	move.w	#1,disp_dac_change	; (screen converted whole)
	bsr	kb_reset
	clr.l	mouse_dx
	move.b	mouse_buttons,tmn_buttons
	bsr	clock50
	mulu.l	#6,d0
	move.l	d0,d6			; (ticks of 60 Hz x 5) of the next step
	st	d7			; (a step due now)
.l:	tst.b	d7
	beq.s	.m
	bsr	clock50		; (the clock 84B4)
	mulu.l	#6,d0
	divu.l	#5,d0
	move.l	d0,$84b4(a5)
	move.l	scene_tab,a0
	move.l	4(a0),a0
	bsr	.logic0
	bne	.err
	bsr	scene_show
	sf	d7
.m:	bsr	vsync
	lea	state_mem,a5
	bsr	mouse_poll		; moved : the status line and the cursor
	tst.w	d0
	beq.s	.b
	move.l	scene_tab,a0
	move.l	8(a0),a0
	bsr	.logic0
	bne	.err
	bsr	scene_show
.b:	move.b	mouse_buttons,d0	; left button pressed : a click
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	btst	#0,d0
	bne.s	.c
	bsr	kb_next
	cmp.w	#1,d0			; (Esc : nothing, as the original ; the choice of the enemy : back)
	bne.s	.nb
	tst.b	scene_esc
	beq.s	.nb
	moveq	#SCENE_BACK,d0
	bra	.c2
.nb:	cmp.w	#$1c,d0			; Enter, Space : as a click
	beq.s	.c
	cmp.w	#$39,d0
	beq.s	.c
	bsr	clock50
	mulu.l	#6,d0
	cmp.l	d6,d0
	blt	.l
	move.l	scene_tab,a0
	add.w	20(a0),d6		; (the period)
	st	d7
	bra	.l
.c:	lea	state_mem,a5
	move.w	$84ee(a5),d0
	move.w	$84f0(a5),d1
	move.l	scene_tab,a0
	move.l	12(a0),a0
	jsr	(a0)
	tst.w	d0
	bmi	.l
	cmp.w	#4,d0			; (0-3 : the scene's routine, then on)
	bge.s	.c2
	move.l	scene_tab,a0
	move.l	22(a0),d1
	beq.s	.c2
	move.l	d1,a0
	jsr	(a0)
	tst.l	d0
	bmi	.err
	lea	state_mem,a5
	bsr	kb_reset
	clr.l	mouse_dx
	move.b	mouse_buttons,tmn_buttons
	bsr	clock50
	mulu.l	#6,d0
	move.l	d0,d6
	st	d7
	bra	.l
.c2:	move.w	d0,d7
	lea	.over(pc),a0
	bsr	logique
	ext.l	d7
	move.l	d7,d0
	bra.s	.r
.q:	moveq	#-1,d0
	bra.s	.r
.err:	moveq	#-1,d0
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.start:	move.l	scene_tab,a0
	move.l	(a0),a0
	jsr	(a0)
	moveq	#0,d0
	rts
.over:	move.l	scene_tab,a0
	move.l	16(a0),a0
	jsr	(a0)
	moveq	#0,d0
	rts
.logic0:			; (logic for a routine that leaves d0 : Z = 1 when done)
	move.l	a0,nc_call
	lea	.call(pc),a0
	bsr	logique
	tst.l	d0
	rts
.call:	move.l	nc_call,a0
	jsr	(a0)
	moveq	#0,d0
	rts
; The screen with the cursor (bar_cursor) shown, then its lines put back (and converted again).
scene_show:
	movem.l	d2-d7,-(sp)		; the screen with the cursor (bar_cursor) shown, then its lines
	lea	state_mem,a5		;  put back (and converted again)
	move.l	$84f7(a5),p_img
	move.w	bar_cursor,p_idx
	moveq	#0,d6			; (lines y0 d6 to y1 d7 : none)
	moveq	#-1,d7
	bsr	image_extents		; (d4 top, d5 bottom)
	beq.s	.s0
	move.w	$84f0(a5),d6
	move.w	d6,d7
	sub.w	d4,d6
	bpl.s	.y0
	moveq	#0,d6
.y0:	add.w	d5,d7
	cmp.w	#199,d7
	ble.s	.s0
	move.w	#199,d7
.s0:	bsr	.lines
	bra.s	.s1
.s2:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
.s1:	dbra	d0,.s2
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	move.w	$84ee(a5),p_x
	move.w	$84f0(a5),p_y
	move.l	$84f7(a5),p_img
	move.w	bar_cursor,p_idx
	bsr	tm_image
	bsr	screen_show
	bsr	.lines
	exg	a0,a1
	bra.s	.s3
.s4:	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
	move.l	(a0)+,(a1)+
.s3:	dbra	d0,.s4
	cmp.w	d6,d7
	blt.s	.s5
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	bsr	surface
	move.w	d6,d0
	move.w	d7,d1
	bsr	mark_lines
.s5:	movem.l	(sp)+,d2-d7
	rts
.lines:	lea	state_mem,a5		; (a0 : line y0 of the screen, a1 : of the copy, d0.w : blocks of
	move.w	d6,d0			;  16 bytes in lines y0-y1, 0 if none)
	mulu	#320,d0
	lea	screen_idx,a0
	add.l	d0,a0
	lea	tmn_clean,a1
	add.l	d0,a1
	move.w	d7,d0
	sub.w	d6,d0
	addq.w	#1,d0
	bgt.s	.l1
	moveq	#0,d0
.l1:	mulu	#320/16,d0
	rts

; The navigation map in flight (navmap.i : map_fl_*), interactive : a turn per VBL (clock 84B4) : the map
; drawn, an event : the mouse moved (class 13), a click (left button : 2), a key (3 : Return, Space,
; Esc : the end ; N : the next point ; keypad : the cursor) -> d0.l = 0, or -1 (a branch not done).
map_play:
	movem.l	d2-d7/a2-a4,-(sp)
	lea	map_fl_start,a0
	bsr	logique
	tst.l	d0
	bmi	.r
	beq.s	.go
	move.w	#1,disp_dac_change	; no point to select (0x32f39) : the map shown until a key or a click,
	bsr	screen_show		;  20 ticks, the end
	bsr	kb_reset
	move.b	mouse_buttons,tmn_buttons
.np:	bsr	vsync
	bsr	kb_next
	tst.w	d0
	bne.s	.np1
	move.b	mouse_buttons,d0
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	beq.s	.np
.np1:	moveq	#17-1,d2
.np2:	bsr	vsync
	dbra	d2,.np2
	bra	.fin
.go:	move.w	#1,disp_dac_change	; (screen converted whole)
	clr.w	bar_cursor
	bsr	kb_reset
	clr.l	mouse_dx
	move.b	mouse_buttons,tmn_buttons
.l:	bsr	clock50			; (the clock 84B4)
	mulu.l	#6,d0
	divu.l	#5,d0
	lea	state_mem,a5
	move.l	d0,$84b4(a5)
	lea	map_fl_draw,a0
	bsr	logique
	tst.l	d0
	bmi	.r
	moveq	#0,d6			; event : class d6, code d7
	moveq	#0,d7
	lea	state_mem,a5
	bsr	mouse_poll
	tst.w	d0
	beq.s	.c
	moveq	#13,d6
.c:	move.b	mouse_buttons,d0	; left button pressed : a click
	move.b	tmn_buttons,d1
	move.b	d0,tmn_buttons
	not.b	d1
	and.b	d1,d0
	btst	#0,d0
	beq.s	.k
	moveq	#2,d6
	bra.s	.e
.k:	cmp.w	#13,d6
	beq.s	.e
	bsr	kb_next
	tst.w	d0
	beq.s	.e
	moveq	#3,d6
	move.w	d0,d7
	cmp.w	#$67,d0			; (Atari numeric pad -> PC codes)
	blt.s	.e
	cmp.w	#$72,d0
	bgt.s	.e
	move.b	.pad-$67(pc,d0.w),d7
.e:	move.w	d6,mp_cls
	move.w	d7,mp_code
	lea	.ev(pc),a0
	bsr	logique
	tst.l	d0
	bmi.s	.r
	move.l	d0,d5
	bsr	scene_show
	bsr	vsync
	tst.l	d5
	beq	.l
.fin:	lea	map_fl_finish,a0
	bsr	logique
	move.w	#1,disp_dac_change
.r:	movem.l	(sp)+,d2-d7/a2-a4
	rts
.ev:	move.w	mp_cls,d0
	move.w	mp_code,d1
	bra	map_fl_event
.pad:	dc.b	$47,$48,$49,$4B,$4C,$4D,$4F,$50,$51,$52,$53,$1C	; ($67-$72 : 7 8 9 4 5 6 1 2 3 0 . Enter)
	even

; The mouse : relative moves of ikbd.i, the cursor kept on the screen (84EE, 84F0 ; 84A4, 84A6) ->
; d0.w = 1 if it moved, else 0. Modifies d1-d2.
mouse_poll:
	move.w	mouse_dx,d0
	move.w	mouse_dy,d1
	clr.l	mouse_dx
	move.w	d0,d2
	or.w	d1,d2
	beq.s	.n
	add.w	$84ee(a5),d0
	bpl.s	.x1
	moveq	#0,d0
.x1:	cmp.w	#319,d0
	ble.s	.x2
	move.w	#319,d0
.x2:	add.w	$84f0(a5),d1
	bpl.s	.y1
	moveq	#0,d1
.y1:	cmp.w	#199,d1
	ble.s	.y2
	move.w	#199,d1
.y2:	move.w	d0,$84ee(a5)
	move.w	d1,$84f0(a5)
	move.w	d0,$84a4(a5)
	move.w	d1,$84a6(a5)
	moveq	#1,d0
	rts
.n:	moveq	#0,d0
	rts

; The screen shown now (index screen converted).
screen_show:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	screen_front,a0
	bsr	show_screen
	ifd	SCREEN16
	bsr	black_border
	endc
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	movem.l	(sp)+,d0-d7/a0-a6
	rts

; Keys : kb_reset (the keys held now count once released), kb_next -> d0.w = a key newly pressed
; (its code), or 0 ; kb_ascii : d0.w = code -> d0.w = its character (the TOS keyboard tables,
; Keytbl : shifted with a Shift key), or 0.
kb_reset:
	movem.l	d0/a0-a1,-(sp)
	lea	keys,a0
	lea	kb_held,a1
	move.w	#128-1,d0
.h:	tst.b	(a0,d0.w)
	sne	(a1,d0.w)
	dbra	d0,.h
	movem.l	(sp)+,d0/a0-a1
	rts
	ifd	QUIT_KEY
; Alt X (the original : its int 8's flag, 0xe769, polled at 0xe969) : the program quits, from the main level of any
; scene : the stack of main, its exit. Keeps the registers otherwise.
quit_poll:
	tst.b	keys+$38
	beq.s	.f
	tst.b	keys+$2d
	beq.s	.f
	move.l	ex_stack,sp
	moveq	#0,d0
	jmp	main_output		; (its exit gives the vectors back)
.f:	rts
	endc
kb_next:
	ifd	QUIT_KEY
	bsr	quit_poll
	endc
	movem.l	d1/a0-a1,-(sp)
	lea	keys,a0
	lea	kb_held,a1
	moveq	#1,d1
.l:	tst.b	(a0,d1.w)
	bne.s	.p
	clr.b	(a1,d1.w)
	bra.s	.n
.p:	tst.b	(a1,d1.w)
	bne.s	.n
	st	(a1,d1.w)
	move.w	d1,d0
	bra.s	.f
.n:	addq.w	#1,d1
	cmp.w	#128,d1
	blt.s	.l
	moveq	#0,d0
.f:	movem.l	(sp)+,d1/a0-a1
	rts
kb_ascii:
	movem.l	d1-d2/a0-a2,-(sp)
	move.w	d0,-(sp)
	tst.l	kb_tables
	bne.s	.t
	moveq	#-1,d0			; Keytbl(-1, -1, -1) : its tables
	move.l	d0,-(sp)
	move.l	d0,-(sp)
	move.l	d0,-(sp)
	move.w	#16,-(sp)
	trap	#14
	lea	14(sp),sp
	move.l	d0,kb_tables
.t:	move.w	(sp)+,d1
	move.l	kb_tables,a0
	move.l	(a0),a1			; unshifted
	tst.b	keys+$2a
	bne.s	.s
	tst.b	keys+$36
	beq.s	.u
.s:	move.l	4(a0),a1		; shifted
.u:	and.w	#$7f,d1
	moveq	#0,d0
	move.b	(a1,d1.w),d0
	movem.l	(sp)+,d1-d2/a0-a2
	rts

; A turn : during the launch, a launch step (then the end of the stage), afterwards a turn of
; the flight loop -> d0 = 0, AE (end of the flight), or -1 (branch not modelled : code in
; nm_code). Keeps d1.
; The cost of the turn just played on the original's PC (rate.i, tools-py/wc/rate_fit.py) -> d0.l, in
; instructions : from the objects of its frame (the list 0x42E8 of the last sort : scaled images, images of
; types 2 and 4) and the active objects (type != 0, out of 64).
	ifd	BENCH_FIGHT
; -> d0.w = the active objects (type != 0, out of 64 : turn_cost)
active_count:				; (the ships : objects of type 12)
	movem.l	d1/a0,-(sp)
	lea	state_mem+$BD1A,a0
	moveq	#0,d0
	moveq	#64-1,d1
.n:	cmp.w	#12,(a0)+
	bne.s	.z
	addq.w	#1,d0
.z:	dbra	d1,.n
	movem.l	(sp)+,d1/a0
	rts
	endc

turn_cost:
	movem.l	d1-d4/a0-a1,-(sp)
	lea	state_mem,a0
	moveq	#0,d2			; scaled
	moveq	#0,d3			; types 2, 4
	lea	$42E8(a0),a1
.l:	move.w	(a1)+,d0
	bmi.s	.a
	move.w	$BD1A(a0,d0.w),d0
	beq.s	.l
	cmp.w	#2,d0
	beq.s	.t
	cmp.w	#4,d0
	beq.s	.t
	addq.w	#1,d2
	bra.s	.l
.t:	addq.w	#1,d3
	bra.s	.l
.a:	moveq	#0,d4			; active
	lea	$BD1A(a0),a1
	moveq	#64-1,d1
.n:	tst.w	(a1)+
	beq.s	.nn
	addq.w	#1,d4
.nn:	dbra	d1,.n
	move.l	#RATE_CONST,d0
	mulu.l	#RATE_SCALE,d2
	add.l	d2,d0
	mulu.l	#RATE_TM,d3
	add.l	d3,d0
	mulu.l	#RATE_ACTIVE,d4
	add.l	d4,d0
	cmp.l	#RATE_MIN,d0
	bge.s	.r
	move.l	#RATE_MIN,d0
.r:	movem.l	(sp)+,d1-d4/a0-a1
	rts

	ifd	LOOK_SCENERY
; The rotations of f_3ede9 (mission.i : the series' table, 4 entries of image, yaw, pitch, roll) given to the
; player. Keeps the registers.
look_scenery:
	movem.l	d0-d7/a0-a6,-(sp)
	lea	state_mem,a5
	move.b	#1,cheat_invul
	move.l	turns,d4
	sub.l	#LOOK_SCENERY,d4
	bmi.s	.f
	divu.w	#25,d4
	and.w	#3,d4
	lsl.w	#3,d4
	moveq	#0,d0
	move.b	$c256(a5),d0
	subq.w	#1,d0
	bmi.s	.f
	lsl.w	#5,d0
	add.w	d0,d4
	move.l	ms_base,a2
	move.l	12(a2),d0
	add.l	d0,a2
	add.w	d4,a2
	tst.w	(a2)
	bmi.s	.f
	moveq	#0,d0
	bsr	F_27ae2
	moveq	#0,d0
	move.w	2(a2),d1
	neg.w	d1
	moveq	#1,d2
	bsr	p_rotate_object
	moveq	#0,d0
	move.w	4(a2),d1
	neg.w	d1
	moveq	#0,d2
	bsr	p_rotate_object
.f:	movem.l	(sp)+,d0-d7/a0-a6
	rts
	endc

one_turn:
	move.l	d1,-(sp)
	ifd	LOOK_SCENERY		; (-DLOOK_SCENERY=n, with START_MISSION : from turn n the player faces the series'
	bsr	look_scenery		;  scenery objects (planets), 25 turns each, invulnerable)
	endc
	ifd	TEST_EXCEPTION		; (VOLEX : an illegal instruction at turn TEST_EXCEPTION : ex_trap)
	cmp.l	#TEST_EXCEPTION,turns
	bne.s	.tx
	illegal
.tx:
	endc
	ifd	AUTOTEST
	bsr	autotest
	endc
	ifd	DEATH_AT		; (VOLPD : the player dead at turn DEATH_AT, AE = 4 forced, in the game
	cmp.l	#DEATH_AT,turns		;  itself : its sound, its keys)
	bne.s	.dt
	move.w	#4,state_mem+$AE
.dt:
	endc
	addq.l	#1,turns
	ifd	FIXED_RATE
	move.l	turns,d0		; clock of the original (84B4, ticks of 60 Hz : blinking of the
	mulu.l	#12,d0			; messages) : 2.4 per turn (25 turns/s)
	divu.l	#5,d0
	else
	move.l	fly_ticks,d0		; (the real time of the flights : 6 / 5 of the ticks of 50 Hz)
	mulu.l	#6,d0
	divu.l	#5,d0
	endc
	lea	state_mem,a0
	move.l	d0,$84B4(a0)
	tst.w	launch_left
	beq.s	.b
	move.l	launch_step,a0
	bsr	logique
	cmp.l	#-1,d0
	beq.s	.f
	subq.w	#1,launch_left
	bne.s	.z
	move.l	launch_end,a0
	bsr	logique
	cmp.l	#-1,d0
	beq.s	.f
.z:	moveq	#0,d0
	bra.s	.f
.b:	lea	loop_turn,a0
	bsr	logique
	tst.b	map_request		; key N : the navigation map, then the turn's end
	beq.s	.f
	tst.l	d0
	bmi.s	.f
	bsr	map_play
	clr.b	map_request
	tst.l	d0
	bmi.s	.f
	lea	loop_turn_rest,a0
	bsr	logique
.f:
	ifd	SUM_STATE		; (test : sum of the DGROUP after each turn -> SOMME.BIN)
	movem.l	d0-d2/a0-a1,-(sp)
	lea	state_mem,a0
	moveq	#0,d0
	move.w	#$10000/4-1,d1
.so:	rol.l	#1,d0
	add.l	(a0)+,d0
	dbra	d1,.so
	move.l	turns,d1
	cmp.l	#2000,d1
	bhs.s	.so2
	lea	sums,a1
	move.l	d0,-4(a1,d1.l*4)
	move.l	d1,sums_n
.so2:	movem.l	(sp)+,d0-d2/a0-a1
	endc
	move.l	(sp)+,d1
	rts

; a0 = routine of the logic -> d0 (0 if nothing), -1 for a branch not modelled.
logique:
	move.l	sp,nm_sp
	move.l	#.nm,nm_return
	lea	state_mem,a5
	jsr	(a0)
	ext.l	d0
	rts
.nm:	moveq	#-1,d0
	rts

	ifd	AUTOTEST
; Simulated commands, according to the turn : nothing, up, fire, right + speed, roll, Esc (400).
autotest:
	ifd	CAMPAIGN		; (VOLAC : radio message of the wingman at turn 100 ; at turn 300, player
	move.l	turns,d0		; placed near the chosen navigation point : arrival)
	lea	state_mem,a1
	cmp.l	#100,d0
	bne.s	.r
	clr.b	$D236+1(a1)
.r:
	ifd	DEATH			; (VOLMO : player dead at turn DEATH, AE = 4 forced : death.i)
	cmp.l	#DEATH,d0
	bne.s	.mo
	move.w	#4,$AE(a1)
.mo:
	endc
	ifd	LANDING		; (VOLAN : at turn LANDING, player in front of the carrier, B8 / C9C =
	cmp.l	#LANDING,d0		;  1 : landing, landing.i)
	bne.s	.an
	move.l	a5,-(sp)
	move.l	a1,a5
	bsr	ap_place
	move.l	(sp)+,a5
.an:
	endc
	ifd	CLOSE_UP		; (VOLCU, measure : from turn CLOSE_UP, at each turn the player placed in
	cmp.l	#CLOSE_UP,d0		;  front of the first ship (type 12, 1-9) at its radius + CLOSE_D, facing
	blo.s	.cu			;  it, motionless : a ship in close-up)
	move.l	a5,-(sp)
	move.l	a1,a5
	bsr	cu_place
	move.l	(sp)+,a5
.cu:
	endc
	ifd	KILL_AT			; (VOLKT : Ctrl K, the target destroyed, at turn KILL_AT then every 40 :
	lea	keys,a0			;  loop.i ; the player invulnerable)
	move.b	#1,cheat_invul
	movem.l	d1-d2,-(sp)
	move.l	d0,d1
	sub.l	#KILL_AT,d1
	bmi.s	.kt
	divul.l	#40,d2:d1
	tst.l	d2
	seq	$1d(a0)
	seq	$25(a0)
	bne.s	.kt
	moveq	#1,d1			; (the target : the first ship of another team ; $3f0 : presses, $3f2 :
	addq.w	#1,$3f0.w		;  target, $3f4 : its type, $3f6 : its state)
.kt1:	move.w	d1,d2
	add.w	d2,d2
	cmp.w	#12,O_TYPE(a1,d2.w)
	blt.s	.kt2
	cmp.w	#9,O_STATE(a1,d2.w)
	beq.s	.kt2
	move.w	O_TEAM(a1,d2.w),d0
	cmp.w	O_TEAM(a1),d0
	beq.s	.kt2
	move.b	d1,O_TARGET(a1)
	move.w	d1,$3f2.w
	move.w	O_TYPE(a1,d2.w),$3f4.w
	move.w	O_STATE(a1,d2.w),$3f6.w
	bra.s	.kt3
.kt2:	addq.w	#1,d1
	cmp.w	#64,d1
	blt.s	.kt1
.kt3:	move.l	turns,d0
.kt:	movem.l	(sp)+,d1-d2
	endc
	ifd	EJECTION		; (VOLEJ : ejection at turn EJECTION, AE = 2 forced : ejection.i)
	cmp.l	#EJECTION,d0
	bne.s	.ej
	move.w	#2,$AE(a1)
.ej:
	endc
	ifd	AUTOPILOT		; (VOLAU : key A at turn 30, autopilot ; no forced
	lea	keys,a0		;  arrival)
	ifd	AP_REPEAT		; (VOLMF, -DAP_REPEAT : A again every 150 turns : from point to point,
	divul.l	#150,d1:d0		;  until a wave stops the autopilot)
	cmp.l	#30,d1
	else
	cmp.l	#30,d0
	endc
	seq	$1e(a0)
	bra.s	.n
	endc
	cmp.l	#300,d0
	ifd	FIELD			; (VOLAS : at turn 350, player placed at the next point : the wave of
	beq.s	.p			;  Nav 2 and its asteroid field)
	cmp.l	#350,d0
	endc
	bne.s	.n
.p:	move.b	$660D(a1),d0
	ext.w	d0
	mulu	#$19,d0
	lea	$D263(a1,d0.l),a0
	move.l	(a0)+,$A9C2(a1)
	move.l	(a0)+,$A9C6(a1)
	move.l	(a0),d0
	sub.l	#800,d0
	move.l	d0,$A9CA(a1)
.n:
	ifd	AP_REPEAT		; (VOLMF : no other input)
	ifd	FIGHT_TRACE		; (turns at $3f0, ships at $3f4 : scripts/memtrace.sh)
	move.l	turns,$3f0.w
	bsr	active_count
	move.l	d0,$3f4.w
	movem.l	d0/a0-a1,-(sp)		; (and the types of the 64 objects at $600)
	lea	state_mem+$BD1A,a0
	lea	$600.w,a1
	moveq	#32-1,d0
.ft:	move.l	(a0)+,(a1)+
	dbra	d0,.ft
	movem.l	(sp)+,d0/a0-a1
	endc
	rts
	endc
	endc
	lea	keys,a0
	move.l	turns,d0
	ifd	PAUSE_TEST		; (VOLPZ : P at turn PAUSE_TEST : the box of the pause, no key after it)
	cmp.l	#PAUSE_TEST,d0
	seq	$19(a0)
	endc
	sf	KEY_UP(a0)
	sf	KEY_SPACE(a0)
	sf	KEY_RIGHT(a0)
	sf	$4e(a0)
	sf	$53(a0)
	ifnd	PROFILE
	ifnd	BENCH
	ifd	FIELD
	cmp.l	#700,d0
	else
	ifd	KILL_AT
	cmp.l	#900,d0
	else
	cmp.l	#400,d0
	endc
	endc
	blo.s	.a
	st	KEY_ESC(a0)
	rts
	endc
	endc
.a:	cmp.l	#50,d0
	blo.s	.f
	cmp.l	#100,d0
	bhs.s	.b
	st	KEY_UP(a0)
	rts
.b:	cmp.l	#150,d0
	bhs.s	.c
	st	KEY_SPACE(a0)
	rts
.c:	cmp.l	#250,d0
	bhs.s	.d
	st	KEY_RIGHT(a0)
	st	$4e(a0)			; + (keypad)
	rts
.d:	cmp.l	#300,d0
	bhs.s	.f
	st	$53(a0)			; Del : roll
.f:	rts
	endc

	ifd	BENCH
; BENCH_TURNS turns in a row (launch included) : Timer C (200 Hz) accumulated during the turns and
; during the conversions -> msg (MEASURE, hundredths of ms per turn). d0 = 0 (or end of the flight).
mesurer:
	move.l	screen_front,a0		; (address given to the Videl : see .render of main)
	bsr	show_screen
	bsr	vsync
	ifd	SCREEN16
	bsr	black_border
	endc
	ifd	SCREEN8
	bsr	disp_palette_write
	endc
	clr.l	b_turn
	clr.l	b_conv
	ifd	BENCH_FIGHT		; (in the middle of a flight : the counts from now)
	sf	disp_skip		; (fly may have started there a turn of catching up, without a frame)
	lea	disp_prof,a0
	moveq	#2*32-1,d0
.z:	clr.l	(a0)+
	dbra	d0,.z
	ifd	PROF_SUB
	lea	sub_prof,a0
	moveq	#16-1,d0
.zs:	clr.l	(a0)+
	dbra	d0,.zs
	lea	tx_prof,a0
	moveq	#16-1,d0
.zt:	clr.l	(a0)+
	dbra	d0,.zt
	endc
	move.l	turns,b_t1
	endc
	move.w	#BENCH_TURNS-1,b_n
.t:	move.l	$4ba.w,b_t0
	bsr	one_turn
	move.l	$4ba.w,d1
	sub.l	b_t0,d1
	add.l	d1,b_turn
	tst.l	d0
	bne	.f
	move.l	$4ba.w,b_t0
	move.l	screen_front,a0
	bsr	disp_convert
	move.l	$4ba.w,d1
	sub.l	b_t0,d1
	add.l	d1,b_conv
	subq.w	#1,b_n
	bpl.s	.t
	move.l	turns,b_div		; then BENCH_TURNS turns without a frame (logic only, catching up)
	ifd	BENCH_FIGHT
	move.l	b_t1,d0
	sub.l	d0,b_div
	endc
	move.l	b_div,b_n1
	clr.l	b_skip
	st	disp_skip
	move.w	#BENCH_TURNS-1,b_n
.s:	move.l	$4ba.w,b_t0
	bsr	one_turn
	move.l	$4ba.w,d1
	sub.l	b_t0,d1
	add.l	d1,b_skip
	tst.l	d0
	bne	.f
	subq.w	#1,b_n
	bpl.s	.s
.f:	sf	disp_skip
	lea	msg,a0
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.l	b_div,d0
	bsr	utoa
	lea	msg_b2(pc),a1
	bsr	copy_str
	move.l	b_turn,d0
	bsr	.cms
	lea	msg_b3(pc),a1
	bsr	copy_str
	move.l	b_conv,d0
	bsr	.cms
	lea	msg_b4(pc),a1
	bsr	copy_str
	move.b	#13,(a0)+		; turns without a frame
	move.b	#10,(a0)+
	lea	msg_b5(pc),a1
	bsr	copy_str
	move.l	turns,d0
	sub.l	b_div,d0
	ifd	BENCH_FIGHT
	sub.l	b_t1,d0
	endc
	move.l	d0,-(sp)
	bsr	utoa
	lea	msg_b6(pc),a1
	bsr	copy_str
	move.l	(sp)+,d0
	beq.s	.s0
	move.l	d0,b_div
	move.l	b_skip,d0
	bsr	.cms
.s0:	lea	msg_b4(pc),a1
	bsr	copy_str
	move.l	b_n1,b_div		; (time of the displays : over the drawn turns)
	lea	disp_table,a2		; time of each display (offset of the original : ms)
	lea	disp_prof,a3
.p:	move.l	(a2),d0
	beq.s	.pf
	move.l	(a3),d2
	addq.l	#8,a2
	addq.l	#8,a3
	tst.l	d2
	beq.s	.p
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	bsr	hex
	move.b	#' ',(a0)+
	move.l	d2,d0
	bsr	.cms
	bra.s	.p
.pf:
	ifd	PROF_SUB		; (the parts of 0x24bba : S0 to S15)
	lea	sub_prof,a3
	moveq	#0,d3
.ps:	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.b	#'S',(a0)+
	move.l	d3,d0
	bsr	utoa
	move.b	#' ',(a0)+
	move.l	(a3)+,d0
	bsr	.cms
	addq.w	#1,d3
	cmp.w	#16,d3
	blo.s	.ps
	lea	tx_prof,a3		; (characters : T<context> <count over the measure>)
	moveq	#16-1,d3
.pt:	move.l	(a3)+,d2
	beq.s	.pu
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.b	#'T',(a0)+
	move.l	d2,d0
	swap	d0
	and.l	#$ffff,d0
	bsr	hex
	move.b	#' ',(a0)+
	and.l	#$ffff,d2
	move.l	d2,d0
	bsr	utoa
.pu:	dbra	d3,.pt
	endc
	ifd	BENCH_FIGHT		; (from turn n, m active objects)
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.l	b_start,d0
	bsr	utoa
	move.b	#' ',(a0)+
	moveq	#0,d0
	move.w	b_active,d0
	bsr	utoa
	endc
	ifd	CHECK_TC		; (wrong true colour pixels so far : MEASURE TC n)
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.b	#'T',(a0)+
	move.b	#'C',(a0)+
	move.b	#' ',(a0)+
	move.l	check_tc,d0
	bsr	utoa
	endc
	ifd	CHECK_VW		; (the screen against the view after each copy : MEASURE VW n)
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.b	#'V',(a0)+
	move.b	#'W',(a0)+
	move.b	#' ',(a0)+
	move.l	vw_bad,d0
	bsr	utoa
	endc
	ifd	CHECK_RT		; (rt_copy : what the old copy still wrote after it : MEASURE RT n)
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	msg_b1(pc),a1
	bsr	copy_str
	move.b	#'R',(a0)+
	move.b	#'T',(a0)+
	move.b	#' ',(a0)+
	move.l	rt_bad,d0
	bsr	utoa
	endc
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	clr.b	(a0)
	move.l	#msg,exit_msg
	move.w	#1,exit_wait	; (real machine : figures read before the return to the desktop)
	rts
.cms:	mulu.l	#500,d0			; ticks of 5 ms -> hundredths of ms per turn (b_div turns)
	divu.l	b_div,d0
	divu	#100,d0			; ms, then 2 decimals
	move.l	d0,-(sp)
	bsr	utoa
	move.b	#'.',(a0)+
	move.l	(sp)+,d0
	swap	d0
	cmp.w	#10,d0
	bhs.s	.c2
	move.b	#'0',(a0)+
.c2:	bra	utoa
; d0.l -> hexadecimal digits at a0 (without the leading zeros)
hex:	movem.l	d1-d3,-(sp)
	moveq	#8-1,d1
	moveq	#0,d3
.h:	rol.l	#4,d0
	moveq	#$f,d2
	and.w	d0,d2
	bne.s	.e
	tst.w	d3
	bne.s	.e
	tst.w	d1
	bne.s	.s
.e:	moveq	#1,d3
	move.b	.hexd(pc,d2.w),(a0)+
.s:	dbra	d1,.h
	movem.l	(sp)+,d1-d3
	rts
.hexd:	dc.b	"0123456789ABCDEF"
msg_b1:	dc.b	"MEASURE ",0
msg_b2:	dc.b	" : turn ",0		; (short lines : desktop in 40 columns)
msg_b3:	dc.b	" conv ",0
msg_b4:	dc.b	0
msg_b5:	dc.b	"MEASURE ",0
msg_b6:	dc.b	" no frame ",0
	even
	endc

	ifd	DIAG
; Start (VOLD) : VOLDIAG.TXT empty, traps ; screen, margin, address of the Videl, Physbase, mode ;
; three bands red, green, blue in our screen, shown 3 s (does the Videl show our
; screen in true colour ?).
diag_start:
	bsr	diag_clear
	bsr	traps_set
	NOTE	"start : screen (a6)",a6
	NOTE	"  vga_margin",vga_margin
	NOTE	"  vbl_60",vbl_60
	NOTE	"  videl_mode",videl_mode
	bsr	diag_videl
	move.l	d0,diag_v
	NOTE	"  Videl (address shown)",diag_v
	move.w	#2,-(sp)		; Physbase
	trap	#14
	addq.l	#2,sp
	move.l	d0,diag_v
	NOTE	"  Physbase",diag_v
	move.w	#-1,-(sp)		; VsetMode(-1)
	move.w	#88,-(sp)
	trap	#14
	addq.l	#4,sp
	move.l	d0,diag_v
	NOTE	"  VsetMode(-1)",diag_v
	move.l	screen_front,a0		; bands
	move.w	#200-1,d1
.y:	moveq	#107-1,d0
.r:	move.w	#$f800,(a0)+
	dbra	d0,.r
	moveq	#106-1,d0
.v:	move.w	#$07e0,(a0)+
	dbra	d0,.v
	moveq	#107-1,d0
.b:	move.w	#$001f,(a0)+
	dbra	d0,.b
	dbra	d1,.y
	move.l	screen_front,a0
	bsr	show_screen
	move.w	#150-1,d7
.w:	bsr	vsync
	dbra	d7,.w
	bsr	diag_videl
	move.l	d0,diag_v
	NOTE	"bands shown : Videl",diag_v
	move.w	#2,-(sp)
	trap	#14
	addq.l	#2,sp
	move.l	d0,diag_v
	NOTE	"  Physbase",diag_v
	rts

; state of the display : frame, turns, Videl, sums of the DAC, of the RGB565 palette, of the screen in
; index and of the true colour screen, first colours
diag_state:
	NOTE	"image",diag_img
	NOTE	"  turns",turns
	bsr	diag_videl
	move.l	d0,diag_v
	NOTE	"  Videl",diag_v
	lea	disp_dac,a0
	move.l	#768,d1
	bsr	diag_sum
	move.l	d0,diag_v
	NOTE	"  sum DAC",diag_v
	NOTE	"  DAC 0-3",disp_dac
	ifd	SCREEN16
	lea	disp_pal565,a0
	move.l	#512,d1
	bsr	diag_sum
	move.l	d0,diag_v
	NOTE	"  sum RGB565",diag_v
	NOTE	"  RGB565 0-1",disp_pal565
	else
	lea	disp_pal_v,a0
	move.l	#1024,d1
	bsr	diag_sum
	move.l	d0,diag_v
	NOTE	"  sum palette (Videl)",diag_v
	NOTE	"  palette 0",disp_pal_v
	endc
	move.l	disp_screen,a0
	move.l	#64000,d1
	bsr	diag_sum
	move.l	d0,diag_v
	NOTE	"  sum index",diag_v
	move.l	disp_screen,a0
	move.l	100*320+160(a0),diag_v
	NOTE	"  index (160,100)",diag_v
	move.l	screen_front,a0
	move.l	#SCR_SIZE,d1
	bsr	diag_sum
	move.l	d0,diag_v
	NOTE	"  sum screen",diag_v
	move.l	screen_front,a0
	move.l	(100*320+160)*2(a0),diag_v
	NOTE	"  screen (160,100)",diag_v
	NOTE	"  disp_dac_change",disp_dac_change
	rts
	endc

	ifd	SCREEN16
; Border of the screen to black : in true colour, the Videl takes it from its colour register 0
; ($ff9800 : BORDT.PRG on a real Falcon, 2026-10-24 ; Hatari --borders on). Written after each
; VBL (the TOS 4.04 puts it back to the desktop's white), with register 0 of the ST palette ($ff8240 :
; without effect in BORDT, but it is with both that the border of VOLA became black on the real
; Falcon). Keeps the registers.
black_border:
	move.l	a0,-(sp)
	move.l	palette_addr,a0
	clr.l	(a0)
	tst.w	machine_tt
	bne.s	.f
	clr.w	$ffff8240.w
.f:	move.l	(sp)+,a0
	rts

	endc

; Hooks outside the model : sounds (handle 0), displays (without effect, return 0).
c_sound:
c_display:
	moveq	#0,d0
	rts

; --- rendering (true colour 320x200) : a0 = screen ----------------------------------------------------
draw:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	a0,a6
	lea	SCR_SIZE(a0),a1		; clear
	moveq	#0,d0
	moveq	#0,d1
	moveq	#0,d2
	moveq	#0,d3
	moveq	#0,d4
	moveq	#0,d5
	moveq	#0,d6
	moveq	#0,d7
	sub.l	a2,a2
	move.w	#SCR_SIZE/32-1,d0
.e:	movem.l	d1-d7/a2,-(a1)		; (a2 : 0)
	dbra	d0,.e
	lea	state_mem,a5
	move.w	$9d96(a5),d2		; time of the TrainSim : bar at the top (1 px per 16)
	asr.w	#4,d2
	ble.s	.o
	cmp.w	#320,d2
	ble.s	.t
	move.w	#320,d2
.t:	moveq	#0,d0
	moveq	#2,d1
	moveq	#2,d3
	move.w	#$4208,d4		; grey
	bsr	carre
.o:	move.w	#CX-6,d0		; reticle at the centre
	move.w	#CY,d1
	moveq	#13,d2
	moveq	#1,d3
	move.w	#$07e0,d4		; green
	bsr	carre
	move.w	#CX,d0
	move.w	#CY-6,d1
	moveq	#1,d2
	moveq	#13,d3
	bsr	carre
	moveq	#0,d5			; objects 0 to 60 projected by the turn
.obj:	move.w	d5,d6
	add.w	d6,d6
	move.w	O_SCREEN_X(a5,d6.w),d0
	cmp.w	#-$7fff,d0
	beq	.os
	move.w	O_TYPE(a5,d6.w),d7
	beq	.os
	move.w	$ad44(a5,d6.w),d1
	move.w	$b8f6(a5,d6.w),d2	; scale -> side 2 to 12
	lsr.w	#8,d2
	addq.w	#2,d2
	cmp.w	#12,d2
	bls.s	.c
	moveq	#12,d2
.c:	move.w	d2,d3
	lsr.w	#1,d3
	add.w	#CX,d0
	sub.w	d3,d0
	add.w	#CY,d1
	sub.w	d3,d1
	move.w	d2,d3
	and.w	#15,d7			; colour according to the type
	add.w	d7,d7
	move.w	type_colours(pc,d7.w),d4
	cmp.w	#12*2,d7		; ships : according to the class (opponents of the TrainSim)
	blt.s	.k
	move.w	O_CLASS(a5,d6.w),d7
	sub.w	#9,d7
	cmp.w	#3,d7
	bhi.s	.k
	add.w	d7,d7
	lea	colours_opp(pc),a0
	move.w	(a0,d7.w),d4
.k:	bsr	carre
.os:	addq.w	#1,d5
	cmp.w	#$3d,d5
	blt	.obj
	move.w	#20,d0			; stick : frame, yaw / pitch notches (point), roll (bar)
	move.w	#150,d1
	moveq	#41,d2
	moveq	#41,d3
	move.w	#$2104,d4
	bsr	carre
	move.w	STICK_L(a5),d0
	add.w	d0,d0
	add.w	#20+20-1,d0
	move.w	STICK_T(a5),d1
	add.w	d1,d1
	add.w	#150+20-1,d1
	moveq	#3,d2
	moveq	#3,d3
	move.w	#$ffff,d4
	bsr	carre
	move.w	STICK_R(a5),d2
	move.w	#40,d0
	tst.w	d2
	bpl.s	.r
	add.w	d2,d0
	add.w	d2,d0
	neg.w	d2
.r:	add.w	d2,d2
	addq.w	#1,d2
	move.w	#194,d1
	moveq	#2,d3
	move.w	#$f800,d4
	bsr	carre
	move.w	$3079(a5),d0		; chosen opponent : square of its colour at the top right
	cmp.w	#3,d0
	bhi.s	.na
	add.w	d0,d0
	lea	colours_opp(pc),a0
	move.w	(a0,d0.w),d4
	move.w	#300,d0
	moveq	#8,d1
	moveq	#12,d2
	moveq	#12,d3
	bsr	carre
.na:	tst.w	launch_left		; launch : name of the mission (bar of its size)
	beq.s	.nl
	move.w	launch_size,d2
	lsr.w	#1,d2
	move.w	#CX,d0
	move.w	d2,d1
	lsr.w	#1,d1
	sub.w	d1,d0
	moveq	#30,d1
	moveq	#6,d3
	move.w	#$ffff,d4
	bsr	carre
.nl:	move.w	ent_x,d0		; mouse cursor
	subq.w	#1,d0
	move.w	ent_y,d1
	subq.w	#1,d1
	moveq	#3,d2
	moveq	#3,d3
	move.w	#$ffe0,d4		; yellow
	bsr	carre
	movem.l	(sp)+,d0-d7/a0-a6
	rts

colours_opp:				; Salthi (red), Dralthi (orange), Krant (green), Gratha (purple)
	dc.w	$f800,$fc00,$07e0,$f81f
type_colours:				; RGB565 per object type (0-15)
	dc.w	$ffff,$ffff,$841f,$841f,$8410,$f800,$fc00,$ffff
	dc.w	$ffe0,$f81f,$ffff,$07ff,$07ff,$07ff,$ffff,$ffff

; Filled square clipped to the screen : a6 = screen, d0.w = x, d1.w = y, d2.w = width, d3.w =
; height, d4.w = colour. Keeps the registers.
carre:
	movem.l	d0-d3/d5/a0,-(sp)
	tst.w	d0			; clipping
	bge.s	.x0
	add.w	d0,d2
	moveq	#0,d0
.x0:	tst.w	d1
	bge.s	.y0
	add.w	d1,d3
	moveq	#0,d1
.y0:	move.w	d0,d5
	add.w	d2,d5
	sub.w	#SCR_W,d5
	ble.s	.x1
	sub.w	d5,d2
.x1:	move.w	d1,d5
	add.w	d3,d5
	sub.w	#SCR_H,d5
	ble.s	.y1
	sub.w	d5,d3
.y1:	tst.w	d2
	ble.s	.f
	tst.w	d3
	ble.s	.f
	mulu.w	#SCR_W*2,d1
	move.l	a6,a0
	add.l	d1,a0
	ext.l	d0
	add.l	d0,a0
	add.l	d0,a0
	subq.w	#1,d3
.l:	move.w	d2,d5
	subq.w	#1,d5
	move.l	a0,-(sp)
.p:	move.w	d4,(a0)+
	dbra	d5,.p
	move.l	(sp)+,a0
	lea	SCR_W*2(a0),a0
	dbra	d3,.l
.f:	movem.l	(sp)+,d0-d3/d5/a0
	rts

	ifd	PLAY_STATS
; a0 = the message : the statistics of the flights appended (2 lines)
play_stats:
	movem.l	d0-d3/a1,-(sp)
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	ps_t1(pc),a1		; "Flights : s "
	bsr	copy_str
	move.l	fly_ticks,d0
	divu.l	#50,d0
	bsr	utoa
	lea	ps_t2(pc),a1		; " s, steps "
	bsr	copy_str
	move.l	st_drawn,d0
	add.l	st_skip,d0
	move.l	d0,d3
	bsr	utoa
	lea	ps_t3(pc),a1		; " (drawn "
	bsr	copy_str
	move.l	st_drawn,d0
	bsr	utoa
	lea	ps_t4(pc),a1		; "), lost "
	bsr	copy_str
	move.l	st_lost,d0
	bsr	utoa
	move.b	#13,(a0)+
	move.b	#10,(a0)+
	lea	ps_t5(pc),a1		; "steps/s x10 "
	bsr	copy_str
	move.l	d3,d0
	mulu.l	#500,d0
	move.l	fly_ticks,d1
	beq.s	.z
	divu.l	d1,d0
	bsr	utoa
	lea	ps_t6(pc),a1		; ", images/s x10 "
	bsr	copy_str
	move.l	st_drawn,d0
	mulu.l	#500,d0
	divu.l	fly_ticks,d0
	bsr	utoa
	lea	ps_t7(pc),a1		; ", ms per drawn step x10 "
	bsr	copy_str
	move.l	st_dtime,d0
	mulu.l	#50,d0
	move.l	st_drawn,d1
	beq.s	.z
	divu.l	d1,d0
	bsr	utoa
.z:	movem.l	(sp)+,d0-d3/a1
	rts
ps_t1:	dc.b	"Flights : ",0
ps_t2:	dc.b	" s, steps ",0
ps_t3:	dc.b	" (drawn ",0
ps_t4:	dc.b	"), late beyond 8 : ",0
ps_t5:	dc.b	"steps/s x10 : ",0
ps_t6:	dc.b	", images/s x10 : ",0
ps_t7:	dc.b	", ms per drawn step x10 : ",0
	even
	section	bss
st_drawn:	ds.l	1
st_skip:	ds.l	1
st_lost:	ds.l	1
st_dtime:	ds.l	1		; (ticks of 200 Hz of the drawn steps)
	section	text
	endc
msg_nm:		dc.b	"Branch not modelled ",0
msg_data:	dc.b	"Data error ",0
msg_int:	dc.b	"Internal error ",0
msg_esc:	dc.b	"Quit (Esc)",0
msg_ae:		dc.b	"End of the flight : AE = ",0
msg_turns:	dc.b	", turns : ",0
	ifd	CHECK_TC
msg_vt:		dc.b	", wrong pixels : ",0
	endc
	ifd	CHECK_VW
msg_vw:		dc.b	", view : ",0
	endc
	even

	include	"flight.i"
	include	"dralthi.i"
	include	"ia.i"
	include	"combat.i"
	include	"loop.i"
	include	"mission.i"
	include	"asteroids.i"
	include	"inputs.i"
	ifd	DISPLAY
	include	"scale.i"
	include	"pilots.i"
	include	"text.i"
	include	"cockpit.i"
	include	"instruments.i"
	include	"radio.i"
	include	"navmap.i"
	include	"briefing.i"
	include	"autopilot.i"
	include	"death.i"
	include	"ejection.i"
	include	"landing.i"
	include	"debriefing.i"
	include	"scramble.i"
	include	"mission_end.i"
	include	"funeral.i"
	include	"title_menu.i"
	include	"trainsim.i"
	include	"bar.i"
	include	"barracks.i"
	include	"savegame.i"
	include	"intro.i"
	include	"attract.i"
	include	"ending.i"
	ifd	MT32
	include	"music.i"
	include	"adlib.i"
	include	"sound.i"
	endc
	ifd	PRE_VIDEO
; Before any video change (falcon.i) : the screen of the machine, then the MT-32's start on it -> Z = 1
; if the machine does not fit
pre_video:
	bsr	screen_hardware
	beq.s	.f
	bsr	data_load		; (the data of the player's copy : a file missing -> its name, a key,
	tst.l	d0			;  the desktop)
	beq.s	.d
	move.l	d0,a0			; (aligned on the screen of the machine, df_print)
	bsr	df_print		; (its last CR LF : an empty line)
	lea	df_key(pc),a0
	bsr	df_print
	move.w	#2,-(sp)		; Bconin(2) : a key
	move.w	#2,-(sp)
	trap	#13
	addq.l	#4,sp
	moveq	#0,d0
	rts
.d:
	bsr	mt_below		; (the conversion's lines, if any, went well : off the screen)
	ifd	SND_MENU
	bsr	screen_sound
	endc
	ifd	PAULA
	cmp.w	#3,snd_card		; (its modules and effects read now ; unreadable : the AdLib)
	bne.s	.d2
	bsr	paula_load
	beq.s	.d2
	move.w	#2,snd_card
.d2:
	endc
	ifd	MT32
	cmp.w	#1,snd_card
	bne.s	.d1
	bsr	snd_mt32
.d1:
	endc
	moveq	#1,d0
.f:	rts
	include	"hardware.i"
df_key:	dc.b	"Press a key to return to the desktop.",0
	even
	endc
	include	"departure.i"
	include	"display.i"
	endc
	include	"diag_code.i"
	include	"view_vectors.i"
	ifd	DSP_GEOM
; DSP : loader by Dsp_ExecBoot (resets the DSP), geom.a56 through the host port, type 3 (end),
; then the tables of the factors (command 4 ; docs/dsp_geometry.md)
dg_load:
	movem.l	d0-d2/a0-a2,-(sp)
	clr.w	-(sp)
	move.l	#512,-(sp)		; (padded to 512 words : the boot of the 56001 reads 512 words ; the
	pea	dg_loader		;  real TOS 4.04 does not pad : the start of geom.dsp was taken as boot)
	move.w	#110,-(sp)
	trap	#14
	lea	12(sp),sp
	ifnd	NO_ICR_CLEAR		; (the host port's interrupts and DMA on the 68030 side off : a handler
	clr.b	$ffffa200.w		;  of the TOS would read the DSP's answers ; -DNO_ICR_CLEAR : left)
	endc
	lea	dg_code,a0		; (after a system call : registers reloaded)
	move.w	#DSP_GEOM_WORDS-1,d1
.c:	moveq	#0,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	lsl.l	#8,d0
	move.b	(a0)+,d0
	bsr	dg_write
	dbra	d1,.c
	moveq	#3,d0
	bsr	dg_write
	moveq	#4,d0
	bsr	dg_write
	lea	dg_tables,a0
	move.w	(a0)+,d1
	subq.w	#1,d1
.t:	move.l	(a0)+,d0
	bsr	dg_write
	dbra	d1,.t
	movem.l	(sp)+,d0-d2/a0-a2
	rts
	include	"loader_dsp.i"
	include	"geom_dsp.i"
	endc

	section	data
msg_memory:	dc.b	"Not enough memory",13,10,0
	ifd	SUM_STATE
name_sum:	dc.b	"SOMME.BIN",0
	endc
	even
	ifd	DSP_GEOM
	even
dg_loader:	incbin	"loader.boot"		; (our DSP programs ; dg_tables : datafiles.i)
	dcb.b	(512-DSP_LOADER_BOOT_WORDS)*3,0	; (nop up to 512 words)
	even
dg_code:	incbin	"geom.dsp"
	even
	endc

	section	bss
	ifd	SUM_STATE
sums:		ds.l	2000
sums_n:	ds.l	1
	endc
screen_front:	ds.l	1		; shown
rb_un:		ds.l	1		; next line ready (replies_loop : brief_un, debrief_un)
db_played:	ds.w	1		; debriefing of the commander played (fm_before_debrief)
rl_esc:		ds.b	1		; replies_loop ended by Esc
	even
fu_arg:		ds.w	1		; funeral : 1 the player, 0 a wingman (funeral)
tmn_held:	ds.b	128		; title menu : keys held (a press counts once)
kb_held:	ds.b	128		; keys held (kb_next)
kb_tables:	ds.l	1		; TOS keyboard tables (Keytbl), 0 : not read yet
nc_call:	ds.l	1		; new campaign : routine called by .logic0
scene_tab:	ds.l	1		; scene_play : the scene's routines
ip_t0:		ds.l	1		; intro_play : clock50 at the start
mp_cls:		ds.w	1		; map_play : the event
mp_code:	ds.w	1
bt_k:		ds.w	1		; bar_talk : the conversation
nc_c282:	ds.w	1		; C282, 9D90 kept during the stages
nc_9d90:	ds.w	1
nc_key:		ds.w	1		; key given to ts_ne_key
sg_key:		ds.w	1		; key given to savegame.i (br_action)
tmn_buttons:	ds.b	1		; mouse buttons last seen
tmn_show:	ds.b	1		; cursor moved or screen changed : to be shown
	even
tmn_clean:	ds.b	64000		; the menu screen without the cursor
at_held:	ds.b	128		; keys held at the start of the wait of the debriefing (wait_db)
screen_back:	ds.l	1		; being drawn
last:	ds.l	1		;  of the last turn (steps of 2 ticks)
turns:		ds.l	1		; turns played (launch included)
	ifd	MISSION_LOOP
ml_count:	ds.w	1		; (test : the flights done)
	endc
	ifd	BENCH_FIGHT
b_start:	ds.l	1		; (VOLMF : turn and active objects at the start of the measure)
b_t1:		ds.l	1
b_active:	ds.w	1
	even
	endc
nc_bar:		ds.b	1		; new_campaign : the TrainSim asked at the bar, not a new campaign's
scene_esc:	ds.b	1		; scene_play : Esc -> SCENE_BACK (else nothing)
nc_place:	ds.w	1
ex_stack:	ds.l	1		; stack of main (ex_trap)
ex_old:		ds.l	7		; vectors 2-8 before ours
ex_on:		ds.b	1
ex_text:	ds.b	128
	even
cine_pace60:	ds.w	1		; image_cine : 0 an image every 2 ticks of 50 Hz, else every n ticks of 60 Hz
cine_due:	ds.l	1		;  (the next one, in 1/300 s)
credit:		ds.l	1		; time not yet played, in instructions of the original (fly)
rate_tick:	ds.l	1		; credit per tick of 50 Hz (fly, -DRATE_SLACK)
cost_last:	ds.l	1		; cost of the last turn (turn_cost)
speed_limiter:	ds.b	1		; F10 : the non-accelerated rate on an accelerated machine (loop.i)
cheat_invul:	ds.b	1		; Ctrl I : invulnerability cheat (debug, loop.i)
fly_ticks:	ds.l	1		; ticks of 50 Hz spent in the flight loop (84B4)
launch_step:	ds.l	1		; steps of the launch (TrainSim : F_3b4ee_step ; campaign : F_3c0bb_step)
launch_end:	ds.l	1		; end of the launch and of the stage (F_stage_end, F_mission_end)
brief_m:	ds.l	1		; briefing : data of the mission, current line
brief_k:	ds.w	1
brief_credit:	ds.l	1		; steps of 70 Hz due, x 5
brief_seen:	ds.w	1		; (image to show)
campaign_on:	ds.b	1		; first mission of the campaign (key 5, -DCAMPAIGN)
	even
campaign_num:	ds.w	1		; campaign : 0 Vega, 1 SM1, 2 SM2 (title menu)
launch_left:	ds.w	1		; launch steps left
msg:		ds.b	1024
	even
	ifd	SCREEN8
pal_saved:	ds.l	256		; system palette (registers of the Videl) of the desktop
	endc
	ifd	SCREEN16
old_border:	ds.l	1		; colour register 0 of the desktop
border_st:	ds.w	1		; register 0 of the ST palette ($ff8240) of the desktop
	endc
	cnop	0,4
state_mem:	ds.b	$10000		; data segment of the original (68000 order), a5
	ifd	DISPLAY
screen_idx:	ds.b	64000		; screen of the game in index (VGA of the PC)
view_idx:	ds.b	320*200		; buffer of the view (lines of 320 bytes ; Hornet : 105 lines ; full
					;  screen of the autopilot : 128, of the death : 200 ; table FE70)
heap_far:	ds.b	$10000		; far heap (segments $8000-$8FFF)
map_pc:	ds.w	$10000		; place of each PC byte in a5 (pc_word)
	endc
	ifd	DIAG
diag_v:		ds.l	1
diag_img:	ds.l	1
	endc
	ifd	BENCH
b_turn:		ds.l	1
b_skip:		ds.l	1
b_div:		ds.l	1
b_n1:		ds.l	1
b_conv:		ds.l	1
b_t0:		ds.l	1
b_n:		ds.w	1
	endc

	include	"convert.i"		; (last : the end of its BSS is the end of the program, data_free)
