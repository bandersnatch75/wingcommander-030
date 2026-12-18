; datafiles.i - the data taken from the player's copy of the game (tools-py/wc/make_*.py), read at the start
; from WCDATA\*.DAT into the BSS : the program itself contains nothing of the original (docs/diffusion.md,
; step E1). The labels are those of the former incbin : payload (the starting state, make_vol.py),
; sm2_data (make_sm2.py), data_mission (make_mission.py), images_bin (make_images.py, DISPLAY), music_bin (make_music.py, MT32),
; dg_tables (test_geom.py tables, DSP_GEOM). Their sizes : build/data/datasizes.i (make_datafiles.py).
; WCDATA\STATE.DAT missing : the installation (once) : the player's copy (WC.EXE, GAMEDAT\) converted by the
; 68030 (convert.i) straight into the BSS, then the files written for the next times.
; IMAGES.DAT is outside the program : read whole if the free memory allows it (images_mem), else (a 4 MB
; machine) its header only, the blocks when they are needed (pilots.i, the cache), and its conversion goes
; straight to the file (cv_out). MISSION.DAT is outside the program too : whole where there is room, else the
; section of the campaign played (mission_place, mission_section) ; so are Paula's modules and effects
; (DATA\PAULA.DAT, not from the player's copy), read if this sound is chosen (paula_load). The converter's buffers, last in the BSS, are given back at the end (data_free).

	include	"datasizes.i"
MISSION_DISK	equ	1		; (mission.i, ms_set_campaign)
	ifd	PAULA
	include	"paula_size.i"
	endc

	section	text

; Reads the files -> d0 = 0, or the address of the error's message ; a file missing or of another size : the
; installation again (data_install).
data_load:
	movem.l	d1-d7/a0-a6,-(sp)
	ifd	PRE_VIDEO
	move.w	mt_line,df_row		; (the installation's lines, its messages : one empty line below the
	addq.w	#1,df_row		;  screen of the machine)
	endc
	move.w	#$19,-(sp)		; Dgetdrv : the program's drive (the player's hard disk, not always C:)
	trap	#1
	addq.l	#2,sp
	cmp.w	#2,d0
	bge.s	.drv			; already on a hard drive (>= C:)
	move.w	#2,d0			; --auto may leave the drive on A: : fall back to C:
.drv:	move.w	d0,-(sp)		; Dsetdrv
	move.w	#$0e,-(sp)
	trap	#1
	addq.l	#4,sp
	ifd	DISPLAY
	bsr	images_mem
	endc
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
	move.l	a5,d0			; (IMAGES.DAT : images_load, below)
	beq.s	.f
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
	ifd	DISPLAY
	bsr	images_load
	bne.s	.size
	endc
	bsr	mission_check
	bne.s	.size
	moveq	#0,d0
	bra.s	.r
.miss:					; a file missing or of another size (a new version of the program) :
.size:	bsr	data_install		;  the installation again, from the copy next to the program
.r:	tst.l	d0
	bne.s	.r1
	bsr	data_free
.r1:	movem.l	(sp)+,d1-d7/a0-a6
	tst.l	d0
	rts

; The converter's buffers given back to the system (they are the end of the BSS) ; the memory checked for the
; cache -> d0 = 0, or the address of the message.
data_free:
	move.l	basepage,a0
	move.l	#cv_tail,d0
	sub.l	a0,d0
	move.l	d0,-(sp)		; Mshrink(0, basepage, size)
	move.l	a0,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	bsr	mission_place
	tst.l	d0
	bne.s	.f
	ifd	DISPLAY
	tst.b	img_low
	beq.s	.f
	bsr	images_free
	cmp.l	#IMG_MIN+2*(SCR_SIZE+$1000),d0	; (the second screen and its margins are yet to come)
	bhs.s	.ok
	lea	df_t_mem(pc),a0
	move.l	a0,d0
	rts
.ok:	moveq	#0,d0
.f:
	endc
	rts

; WCDATA\MISSION.DAT there, of the expected size -> Z = 1, its header in ms_head. Modifies d0-d2/a0-a2.
mission_check:
	bsr	mission_open
	bmi.s	.no
	move.w	#2,-(sp)		; Fseek(0, handle, from the end)
	move.w	ms_fh,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	cmp.l	#DF_MISSION,d0
	bne.s	.cl
	moveq	#0,d0
	moveq	#12,d1
	lea	ms_head,a0
	bra.s	mission_read
.cl:	bsr.s	mission_close
.no:	moveq	#1,d0
	rts

; -> ms_fh, N = 1 if it cannot be opened. Modifies d0-d2/a0-a2.
mission_open:
	clr.w	-(sp)			; Fopen(name, read)
	pea	df_n_mission(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,ms_fh
	tst.l	d0
	rts
mission_close:
	move.w	ms_fh,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	rts

; The file open : d1.l bytes from d0.l read at a0, the file closed -> Z = 1 if they are all there. Modifies
; d0-d2/a0-a2.
mission_read:
	movem.l	d1/a0,-(sp)
	clr.w	-(sp)			; Fseek(offset, handle, from the start)
	move.w	ms_fh,-(sp)
	move.l	d0,-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	movem.l	(sp),d1/a0
	move.l	a0,-(sp)		; Fread(handle, size, place)
	move.l	d1,-(sp)
	move.w	ms_fh,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	move.l	d0,-(sp)
	bsr.s	mission_close
	move.l	(sp)+,d0
	movem.l	(sp)+,d1/a0
	cmp.l	d1,d0
	rts

; d0.w = campaign : its section read at mission_ptr -> Z = 1 if it went well. Modifies d0-d2/a0-a2.
mission_section:
	move.w	d0,-(sp)
	move.w	#-1,ms_loaded
	bsr.s	mission_open
	bmi.s	.no
	moveq	#0,d0
	move.w	(sp),d0
	lea	ms_head,a0
	lea	(a0,d0.l*4),a0
	move.l	#DF_MISSION,d1		; (its end : the next one, or the file's)
	cmp.w	#2,d0
	beq.s	.l
	move.l	4(a0),d1
.l:	move.l	(a0),d0
	sub.l	d0,d1
	move.l	mission_ptr,a0
	bsr.s	mission_read
	bne.s	.no
	move.w	(sp)+,ms_loaded
	moveq	#0,d0
	rts
.no:	addq.l	#2,sp
	moveq	#1,d0
	rts

; After the converter's memory is given back : MISSION.DAT's place, whole and read if there is plenty, else a
; section's, read by ms_set_campaign -> d0 = 0, or the address of the message.
MS_PLENTY	equ	$400000
mission_place:
	bsr	images_free
	cmp.l	#MS_PLENTY,d0
	blo.s	.low
	move.l	#DF_MISSION,d0
	bsr	images_alloc
	move.l	d0,mission_ptr
	ble.s	.low
	bsr	mission_open
	bmi.s	.bad
	moveq	#0,d0
	move.l	#DF_MISSION,d1
	move.l	mission_ptr,a0
	bsr	mission_read
	bne.s	.bad
	moveq	#0,d0
	rts
.low:	st	ms_low
	move.w	#-1,ms_loaded
	bsr	images_free		; (memory in pieces : out of the largest one, the cache's, if another will do)
	bsr	images_alloc
	move.l	d0,-(sp)
	move.l	#DF_MISSION_SEC,d0
	bsr	images_alloc
	move.l	d0,mission_ptr
	tst.l	(sp)
	ble.s	.lf
	move.w	#$49,-(sp)		; Mfree (the address on the stack)
	trap	#1
	addq.l	#2,sp
.lf:	addq.l	#4,sp
	tst.l	mission_ptr
	bgt.s	.lk
	move.l	#DF_MISSION_SEC,d0
	bsr	images_alloc
	move.l	d0,mission_ptr
	ble.s	.bad
.lk:	moveq	#0,d0
	rts
.bad:	lea	df_t_mem(pc),a0
	move.l	a0,d0
	rts

; The conversion of MISSION.DAT, a section at a time in a block given back after -> d0 = 0, -1 the copy is bad,
; 1 no memory or no file.
mission_install:
	movem.l	d1-d7/a0-a6,-(sp)
	moveq	#1,d7
	move.l	#DF_MISSION_SEC+$1000,d0
	bsr	images_alloc
	move.l	d0,d6
	ble.s	.r
	clr.w	-(sp)			; Fcreate
	pea	df_n_mission(pc)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.fr
	move.w	d0,cv_mout
	move.w	d0,ms_fh
	move.l	d6,a0
	bsr	cv_mission
	move.l	d0,d5
	bsr	mission_close
	clr.w	cv_mout
	moveq	#-1,d7
	cmp.l	#DF_MISSION,d5
	bne.s	.fr
	bsr	mission_check
	bne.s	.fr
	moveq	#0,d7
.fr:	move.l	d6,-(sp)		; Mfree
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
.r:	move.l	d7,d0
	movem.l	(sp)+,d1-d7/a0-a6
	rts

	ifd	PAULA
; DATA\PAULA.DAT (the Makefile : paula.bin, sfx.bin) can be read -> d0.w = 0 ; 1 not there, 2 not enough memory
; (it, then the least of the images' cache and the screens). Keeps the others.
paula_avail:
	movem.l	d1-d3/a0-a2,-(sp)
	moveq	#1,d3
	clr.w	-(sp)			; Fopen(name, read)
	pea	df_n_paula(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.r
	move.w	d0,ms_fh
	move.w	#2,-(sp)		; Fseek(0, handle, from the end)
	move.w	d0,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	move.l	d0,-(sp)
	bsr	mission_close
	move.l	(sp)+,d0
	cmp.l	#PA_BIN_SIZE+PA_SFX_SIZE,d0
	bne.s	.r
	moveq	#2,d3
	bsr	images_free
	cmp.l	#PA_BIN_SIZE+PA_SFX_SIZE+IMG_MIN+2*(SCR_SIZE+$1000)+IMG_KEEP,d0
	blo.s	.r
	moveq	#0,d3
.r:	move.w	d3,d0
	movem.l	(sp)+,d1-d3/a0-a2
	rts

; Read, its pointers set -> Z = 1 if it went well. Modifies d0-d2/a0-a2.
paula_load:
	move.l	#PA_BIN_SIZE+PA_SFX_SIZE,d0
	bsr	images_alloc
	move.l	d0,paula_bin
	ble.s	.no
	add.l	#PA_BIN_SIZE,d0
	move.l	d0,paula_bin_end
	move.l	d0,sfx_bin
	add.l	#PA_SFX_SIZE,d0
	move.l	d0,sfx_bin_end
	clr.w	-(sp)			; Fopen(name, read)
	pea	df_n_paula(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.fr
	move.w	d0,ms_fh
	moveq	#0,d0
	move.l	#PA_BIN_SIZE+PA_SFX_SIZE,d1
	move.l	paula_bin,a0
	bsr	mission_read
	bne.s	.fr
	moveq	#0,d0
	rts
.fr:	move.l	paula_bin,-(sp)		; Mfree
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
.no:	moveq	#1,d0
	rts
	endc

	ifd	DISPLAY
IMG_SPARE	equ	$80000		; (free beyond IMAGES.DAT to read it whole : the screens, the system)
IMG_KEEP	equ	$10000		; (left to the system by the cache)
IMG_MIN		equ	$c0000		; (the least for the cache : 2 x the biggest block, the screens of a flight)
	endc

; -> d0.l = the largest free block, any memory. Keeps the others.
images_free:
	movem.l	d1-d2/a0-a2,-(sp)
	move.w	#3,-(sp)		; Mxalloc(-1, any)
	move.l	#-1,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	movem.l	(sp)+,d1-d2/a0-a2
	rts

; d0.l = size -> d0.l = a block, any memory.
images_alloc:
	movem.l	d1-d2/a0-a2,-(sp)
	move.w	#3,-(sp)
	move.l	d0,-(sp)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	movem.l	(sp)+,d1-d2/a0-a2
	rts

	ifd	DISPLAY
; IMAGES.DAT whole in memory if it can be, with room left for MISSION.DAT and (a Falcon) Paula's sounds ; else
; img_low.
images_mem:
	tst.l	images_ptr
	bne.s	.f
	tst.b	img_low
	bne.s	.f
	bsr	images_free
	cmp.l	#DF_IMAGES+IMG_SPARE,d0
	blo.s	.low
	move.l	#DF_IMAGES,d0
	bsr	images_alloc
	move.l	d0,images_ptr
	bsr	images_free
	ifd	PAULA
	cmp.w	#4,mt_machine
	bne.s	.np
	sub.l	#PA_BIN_SIZE+PA_SFX_SIZE,d0
.np:
	endc
	cmp.l	#DF_MISSION+IMG_SPARE,d0
	bge.s	.f
	movem.l	d1-d2/a0-a2,-(sp)
	move.l	images_ptr,-(sp)	; Mfree
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
	movem.l	(sp)+,d1-d2/a0-a2
	clr.l	images_ptr
.low:	st	img_low
.f:	rts

; WCDATA\IMAGES.DAT : read whole, or (img_low) its header, the file left open -> Z = 0 if it is missing
; or not of the expected size or number of entries (DF_IMAGES_N : the size alone, at most DF_IMAGES, lets the file of an
; earlier version through). Modifies d0-d2/d6/a0-a2.
images_load:
	clr.w	-(sp)			; Fopen(name, read)
	pea	df_n_images(pc)
	move.w	#$3d,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.bad
	move.w	d0,d6
	move.w	#2,-(sp)		; Fseek(0, handle, from the end) : its size
	move.w	d6,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	cmp.l	#DF_IMAGES,d0		; file size <= max (GOG or disk variant)?
	bhi	.close
	tst.l	d0
	beq	.close
	move.l	d0,df_images_sz
	clr.w	-(sp)			; Fseek(0, handle, from the start)
	move.w	d6,-(sp)
	clr.l	-(sp)
	move.w	#$42,-(sp)
	trap	#1
	lea	10(sp),sp
	tst.b	img_low
	bne.s	.hdr
	move.l	images_ptr,-(sp)	; Fread(handle, size, place)
	move.l	df_images_sz,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	df_images_sz,d0
	bne.s	.close
	move.l	images_ptr,a0
	cmp.w	#DF_IMAGES_N,(a0)
	bne.s	.close
	bsr.s	.cl
	moveq	#0,d0
	rts
.hdr:	pea	img_hdr			; Fread(handle, room, header)
	move.l	#2+16*IMG_MAX,-(sp)
	move.w	d6,-(sp)
	move.w	#$3f,-(sp)
	trap	#1
	lea	12(sp),sp
	cmp.l	#2+16*IMG_MAX,d0
	bne.s	.close
	cmp.w	#DF_IMAGES_N,img_hdr
	bne.s	.close
	move.w	d6,img_fh
	moveq	#0,d0
	rts
.close:	bsr.s	.cl
.bad:	moveq	#1,d0
	rts
.cl:	move.w	d6,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	rts

; After the screens' allocations : disp_images ready (the cache : all the free memory but a little).
images_ready:
	tst.b	img_low
	bne.s	.c
	move.l	images_ptr,disp_images
	rts
.c:	bsr	images_free
	sub.l	#IMG_KEEP,d0
	and.w	#$fffc,d0
	move.l	d0,d1
	bsr	images_alloc
	move.l	d0,img_base
	add.l	d1,d0
	move.l	d0,img_end
	move.l	#img_hdr,disp_images
	bra	img_reset
	endc

; The installation : the copy recognised (cv_check : size and CRC32 of each file read), each file converted
; into its place (its size checked), then written -> d0 = 0, or the address of the error's message.
data_install:
	movem.l	d1-d7/a0-a6,-(sp)
	bsr	df_line
	pea	df_t_inst(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	df_line
	pea	df_t_wait(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	df_line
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
	pea	df_dir(pc)		; Dcreate(WCDATA) (already there : without effect)
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	df_line			; MISSION.DAT : written as it goes
	pea	df_n_mission(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	bsr	mission_install
	tst.l	d0
	bmi	.bad
	bne	.nm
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
	move.l	(a4)+,a2		; converter
	ifd	DISPLAY
	move.l	a5,d4			; (d4 = original place ; 0 for IMAGES.DAT)
	move.l	a5,d0
	bne.s	.pl
	bsr	images_out		; (IMAGES.DAT : a5 = its place)
	bne	.nm
.pl:
	endc
	bsr	df_line
	move.l	a3,-(sp)		; ("WCDATA\NAME.DAT ")
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	a5,a0
	jsr	(a2)
	ifd	DISPLAY
	bsr	images_out_end
	tst.l	d4			; IMAGES.DAT (place was 0) : its size varies (GOG / disk)
	bne.s	.ck
	tst.l	d0
	ble	.bad
	cmp.l	d5,d0
	bhi	.bad
	move.l	d0,df_images_sz
	bra.s	.cv
.ck:	endc
	cmp.l	d5,d0
	bne	.bad
	ifd	DISPLAY
.cv:	endc
	pea	df_t_ok(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	bra.s	.f
.w:	lea	df_table(pc),a4		; written : the files
.wf:	move.l	(a4)+,d0
	beq	.ok
	move.l	d0,a3
	move.l	(a4)+,a5
	move.l	(a4)+,d5
	addq.l	#4,a4
	ifd	DISPLAY
	move.l	a5,d0
	bne.s	.wp
	move.l	images_ptr,a5		; (IMAGES.DAT : written as it went if there is no room for it)
	move.l	df_images_sz,d5		; (its actual size, not the maximum)
	tst.b	img_low
	bne.s	.wf
.wp:
	endc
	clr.w	-(sp)			; Fcreate
	move.l	a3,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi	.ok			; (a read-only disk : the data in memory all the same)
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
	bra	.wf
.ok:	moveq	#0,d0
	ifd	DISPLAY
	tst.b	img_low
	beq.s	.r
	bsr	images_load		; (the header, the file open)
	beq.s	.r
	endc
	bra.s	.r
.nm:	lea	df_t_mem(pc),a0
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
	ifd	DISPLAY
CV_STREAM_MIN	equ	$60000
CV_STREAM	equ	$100000		; (the buffer for cv_out : header and a block, whatever its prepared size)
; The place of IMAGES.DAT's conversion -> a5, Z = 1 ; little memory : the file open (cv_out), the room for the
; header and a block in an allocated buffer (or the game buffers state_mem..cv_tail if it cannot be allocated).
; Z = 0 : no file.
images_out:
	move.l	images_ptr,a5
	tst.b	img_low
	beq.s	.ok
	bsr	images_free		; (CV_STREAM : a buffer large enough for any block ; 4 MB : what there is, if
	sub.l	#$8000,d0		;  it is more than the game buffers)
	cmp.l	#CV_STREAM_MIN,d0
	blt.s	.sm
	cmp.l	#CV_STREAM,d0
	ble.s	.al
	move.l	#CV_STREAM,d0
.al:	bsr	images_alloc
	tst.l	d0
	ble.s	.sm			; (no room : 0, or a negative number)
	move.l	d0,cv_stream_ptr
	move.l	d0,a5
	bra.s	.cr
.sm:	clr.l	cv_stream_ptr
	lea	state_mem,a5
.cr:	clr.w	-(sp)			; Fcreate
	pea	df_n_images(pc)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	bmi.s	.no
	move.w	d0,cv_out
.ok:	moveq	#0,d0
	rts
.no:	move.l	cv_stream_ptr,d0	; (Fcreate failed : free the buffer)
	beq.s	.no2
	move.l	d0,-(sp)
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
	clr.l	cv_stream_ptr
.no2:	moveq	#1,d0
	rts
; The file closed, the buffers clean again. Keeps d0.
images_out_end:
	tst.w	cv_out
	beq.s	.f
	move.l	d0,-(sp)
	move.w	cv_out,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	clr.w	cv_out
	move.l	cv_stream_ptr,d0
	beq.s	.cl
	move.l	d0,-(sp)		; Mfree(cv_stream_ptr)
	move.w	#$49,-(sp)
	trap	#1
	addq.l	#6,sp
	clr.l	cv_stream_ptr
.cl:	lea	state_mem,a0
.c:	clr.l	(a0)+
	cmp.l	#cv_tail,a0
	blo.s	.c
	move.l	(sp)+,d0
.f:	rts
	endc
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
	dc.l	df_n_sm2,sm2_data,DF_SM2,cv_sm2		; (missing, a WCDATA before 1.0.13 : converted again)
	ifd	DISPLAY
	dc.l	df_n_images,0,DF_IMAGES,cv_images	; (its place : images_mem, images_load)
	endc
	ifd	MT32
	dc.l	df_n_music,music_bin,DF_MUSIC,cv_music
	endc
	ifd	DSP_GEOM
	dc.l	df_n_geom,dg_tables,DF_GEOM,cv_geom
	endc
	dc.l	0
df_n_state:	dc.b	"WCDATA\STATE.DAT",0
df_n_mission:	dc.b	"WCDATA\MISSION.DAT",0
	ifd	PAULA
df_n_paula:	dc.b	"DATA\PAULA.DAT",0
	endc
df_n_images:	dc.b	"WCDATA\IMAGES.DAT",0
df_n_music:	dc.b	"WCDATA\MUSIC.DAT",0
df_n_sm2:	dc.b	"WCDATA\SM2.DAT",0
df_n_geom:	dc.b	"WCDATA\GEOMTAB.DAT",0
df_dir:		dc.b	"WCDATA",0
df_t_inst:	dc.b	"Converting your copy (once only) :",0	; (each on its line, df_line : 8 lines,
df_t_wait:	dc.b	"It can take a few minutes, please wait.",0	;  below the screen of the machine)
df_t_ok:	dc.b	" done",0
df_t_crlf:	dc.b	13,10,0
df_t_check:	dc.b	"Checking your copy",0
df_t_copy:	dc.b	13,10,"Your copy of Wing Commander",13,10,"is missing, or not the expected one."	; (lines of 38
df_t_todo:	dc.b	13,10,"Copy WC.EXE, SM2.EXE and the folder",13,10	;  at most : the TT's
		dc.b	"GAMEDAT of your GOG copy next to this",13,10,"program.",13,10,0	;  40 columns ; the
df_t_your:	dc.b	13,10,"Your copy of Wing Commander :",13,10,0		;  block's column, df_print)
df_t_mem:	dc.b	13,10,"Not enough free memory (remove the",13,10,"accessories), or the disk is full.",13,10,0
	even

; The cursor at the start of the installation's next line : the column of the block of the screen of the
; machine (mt_c0, hardware.i), row df_row ; without that screen (tests) : a new line. Keeps the registers.
df_line:
	movem.l	d0-d2/a0-a2,-(sp)
	ifd	PRE_VIDEO
	move.w	df_row,d0
	addq.w	#1,df_row
	move.w	mt_c0,d1
	bsr	mt_pos
	else
	pea	df_t_crlf(pc)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	endc
	movem.l	(sp)+,d0-d2/a0-a2
	rts

	ifd	PRE_VIDEO
; a0 = a message (lines separated by CR LF) -> each line at the next df_line. Keeps the registers.
df_print:
	movem.l	d0-d2/a0-a3,-(sp)
	move.l	a0,a3
.l:	bsr	df_line
	lea	df_msg2,a2
.c:	move.b	(a3)+,d0
	beq.s	.e
	cmp.b	#10,d0
	beq.s	.n
	cmp.b	#13,d0
	beq.s	.c
	move.b	d0,(a2)+
	bra.s	.c
.n:	clr.b	(a2)
	bsr.s	.o
	bra.s	.l
.e:	clr.b	(a2)
	bsr.s	.o
	movem.l	(sp)+,d0-d2/a0-a3
	rts
.o:	pea	df_msg2
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	rts
	endc

	section	bss
df_msg2:		ds.b	256		; (a line of df_print)
df_row:		ds.w	1		; the installation's next line (df_line)
df_msg:		ds.b	256
	cnop	0,4
payload:	ds.b	DF_STATE
sm2_data:	ds.b	DF_SM2		; SM2.DAT : SM2.EXE's pilots, ship records, Dralthi (make_sm2.py)
	even
	cnop	0,4
mission_ptr:	ds.l	1		; MISSION.DAT whole, or (ms_low) the section of the campaign ms_loaded
ms_head:	ds.l	3		; its header : the sections' offsets
ms_loaded:	ds.w	1
ms_fh:		ds.w	1		; (the file open)
ms_low:		ds.b	1
	even
	ifd	PAULA
paula_bin:	ds.l	1		; DATA\PAULA.DAT : the modules (make_paula.py), their end ; the effects
paula_bin_end:	ds.l	1		;  (make_sfx.py), their end
sfx_bin:	ds.l	1
sfx_bin_end:	ds.l	1
	endc
	ifd	DISPLAY
images_ptr:	ds.l	1		; IMAGES.DAT, whole (0 : the cache)
df_images_sz:	ds.l	1		; its actual size (GOG or disk variant)
img_low:	ds.b	1		; not enough memory for it
	even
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
