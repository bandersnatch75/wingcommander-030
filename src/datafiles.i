; datafiles.i - the data taken from the player's copy of the game (tools-py/wc/make_*.py), read at the start
; from WCDATA\*.DAT into the BSS : the program itself contains nothing of the original (docs/diffusion.md,
; step E1). The labels are those of the former incbin : payload (the starting state, make_vol.py),
; data_mission (make_mission.py), images_bin (make_images.py, DISPLAY), music_bin (make_music.py, MT32),
; dg_tables (test_geom.py tables, DSP_GEOM). Their sizes : build/data/datasizes.i (make_datafiles.py).
; WCDATA\STATE.DAT missing : the installation (once) : the player's copy (WC.EXE, GAMEDAT\) converted by the
; 68030 (convert.i) straight into the BSS, then the files written for the next times.

	include	"datasizes.i"

	section	text

; Reads the files -> d0 = 0, or the address of the error's message (a file missing or too big).
data_load:
	movem.l	d1-d7/a0-a6,-(sp)
	clr.w	-(sp)			; WCDATA\STATE.DAT there ? (Fsfirst) Else the installation
	pea	df_n_state(pc)
	move.w	#$4e,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq.s	.rd
	bsr	data_install
	bra.s	.r
.rd:	lea	df_table(pc),a4
.f:	move.l	(a4)+,d0		; name
	beq.s	.ok
	move.l	d0,a3
	move.l	(a4)+,a5		; place
	move.l	(a4)+,d5		; size
	addq.l	#4,a4			; (its converter)
	clr.w	-(sp)			; Fopen(name, read)
	move.l	a3,-(sp)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.miss
	move.w	d0,d6
	move.l	a5,-(sp)		; Fread(handle, size + 1, place) : one byte more to see a file too big
	move.l	d5,d0
	addq.l	#1,d0
	move.l	d0,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,d7
	move.w	d6,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	cmp.l	d5,d7			; (exactly its size : the copy expected)
	bne.s	.size
	bra.s	.f
.ok:	moveq	#0,d0
	bra.s	.r
.miss:	lea	df_t_miss(pc),a0
	bra.s	.e
.size:	lea	df_t_size(pc),a0
.e:	lea	df_msg,a1		; message : text, then the name
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	subq.l	#1,a1
.n:	move.b	(a3)+,(a1)+
	bne.s	.n
	subq.l	#1,a1
	lea	df_t_end(pc),a0
.d:	move.b	(a0)+,(a1)+
	bne.s	.d
	lea	df_msg,a0
	move.l	a0,d0
.r:	movem.l	(sp)+,d1-d7/a0-a6
	rts

; The installation : the copy recognised (cv_check : size and CRC32 of each file read), each file converted
; into its place (its size checked), then written -> d0 = 0, or the address of the error's message.
data_install:
	movem.l	d1-d7/a0-a6,-(sp)
	pea	df_t_inst(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	pea	df_t_check(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	cv_check
	tst.l	d0
	bne	.copy
	pea	df_t_ok(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	lea	df_table(pc),a4
.f:	move.l	(a4)+,d0		; name
	beq.s	.w
	move.l	d0,a3
	move.l	(a4)+,a5		; place
	move.l	(a4)+,d5		; size
	move.l	(a4)+,d0		; converter
	beq	.nc
	move.l	d0,a2
	move.l	a3,-(sp)		; ("WCDATA\NAME.DAT ")
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	a5,a0
	jsr	(a2)
	cmp.l	d5,d0
	bne.s	.bad
	pea	df_t_ok(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	bra.s	.f
.w:	pea	df_dir(pc)		; written : Dcreate(WCDATA) (already there : without effect), the files
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp
	lea	df_table(pc),a4
.wf:	move.l	(a4)+,d0
	beq.s	.ok
	move.l	d0,a3
	move.l	(a4)+,a5
	move.l	(a4)+,d5
	addq.l	#4,a4
	clr.w	-(sp)			; Fcreate
	move.l	a3,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.ok			; (a read-only disk : the data in memory all the same)
	move.w	d0,d6
	move.l	a5,-(sp)		; Fwrite
	move.l	d5,-(sp)
	move.w	d6,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d6,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	bra.s	.wf
.ok:	moveq	#0,d0
	bra.s	.r
.nc:	lea	df_t_nc(pc),a0		; (a file without a converter : DSP_GEOM)
	bra.s	.e
.bad:	lea	df_t_copy(pc),a0
	bra.s	.e
.copy:	move.l	d0,a0			; message : what is wrong, then what to do
	lea	df_msg,a1
	lea	df_t_your(pc),a2
.c1:	move.b	(a2)+,(a1)+
	bne.s	.c1
	subq.l	#1,a1
.c2:	move.b	(a0)+,(a1)+
	bne.s	.c2
	subq.l	#1,a1
	lea	df_t_todo(pc),a2
.c3:	move.b	(a2)+,(a1)+
	bne.s	.c3
	lea	df_msg,a0
.e:	move.l	a0,d0
.r:	movem.l	(sp)+,d1-d7/a0-a6
	rts
df_cv_state:				; (cv_state -> its length)
	bsr	cv_state
	tst.l	d0
	bne.s	.e
	move.l	#$10000,d0
	rts
.e:	moveq	#-1,d0
	rts

df_table:
	dc.l	df_n_state,payload,DF_STATE,df_cv_state
	dc.l	df_n_mission,data_mission,DF_MISSION,cv_mission
	ifd	DISPLAY
	dc.l	df_n_images,images_bin,DF_IMAGES,cv_images
	endc
	ifd	MT32
	dc.l	df_n_music,music_bin,DF_MUSIC,cv_music
	endc
	ifd	DSP_GEOM
	dc.l	df_n_geom,dg_tables,DF_GEOM,0
	endc
	dc.l	0
df_n_state:	dc.b	"WCDATA\STATE.DAT",0
df_n_mission:	dc.b	"WCDATA\MISSION.DAT",0
df_n_images:	dc.b	"WCDATA\IMAGES.DAT",0
df_n_music:	dc.b	"WCDATA\MUSIC.DAT",0
df_n_geom:	dc.b	"WCDATA\GEOMTAB.DAT",0
df_t_miss:	dc.b	13,10,13,10,"File missing : ",0
df_t_size:	dc.b	13,10,13,10,"File of an unknown size : ",0
df_t_end:	dc.b	13,10,"(the data made from your copy of the game : see readme.txt)",13,10,0
df_dir:		dc.b	"WCDATA",0
df_t_inst:	dc.b	27,"Y",32+18,32,"Converting your copy of Wing Commander (once) :",13,10,0   ; (row 18 : below
										;  the screen of the machine)
df_t_ok:	dc.b	" done",13,10,0
df_t_check:	dc.b	"Checking your copy",0
df_t_copy:	dc.b	13,10,"Your copy of Wing Commander is missing or not the expected one :"
df_t_todo:	dc.b	13,10,"copy WC.EXE and the folder GAMEDAT of the GOG version next to this program.",13,10,0
df_t_your:	dc.b	13,10,13,10,"Your copy of Wing Commander : ",0
df_t_nc:	dc.b	13,10,"WCDATA",92,"GEOMTAB.DAT missing (made on the Mac only)",13,10,0
	even

	section	bss
df_msg:		ds.b	256
	cnop	0,4
payload:	ds.b	DF_STATE
	cnop	0,4
data_mission:	ds.b	DF_MISSION
	ifd	DISPLAY
	cnop	0,4
images_bin:	ds.b	DF_IMAGES
	endc
	ifd	MT32
	cnop	0,4
music_bin:	ds.b	DF_MUSIC
	endc
	ifd	DSP_GEOM
	cnop	0,4
dg_tables:	ds.b	DF_GEOM
	endc
	even

	section	text
