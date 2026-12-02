; convt.s - CONVT.PRG : test of the 68030 converter (convert.i) : the player's copy (WC.EXE, GAMEDAT\) ->
; CONV\*.DAT, compared to the bit with the Python tools by scripts/conv_test.sh. Plain GEMDOS, no video.

	section	text
start:
	move.l	4(sp),a5		; basepage : Mshrink
	lea	stack_top,sp
	move.l	$0c(a5),d0
	add.l	$14(a5),d0
	add.l	$1c(a5),d0
	add.l	#$100,d0
	move.l	d0,-(sp)
	move.l	a5,-(sp)
	clr.w	-(sp)
	move.w	#$4a,-(sp)
	trap	#1
	lea	12(sp),sp
	pea	ct_t_start(pc)
	bsr	ct_print
	pea	ct_dir(pc)		; Dcreate("CONV") (already there : an error, without effect)
	move.w	#$39,-(sp)
	trap	#1
	addq.l	#6,sp

	bsr	cv_check		; the copy recognised
	tst.l	d0
	bne	.err
	pea	ct_t_check(pc)
	bsr	ct_print
	lea	ct_state,a0		; STATE.DAT
	bsr	cv_state
	tst.l	d0
	bne	.err
	lea	ct_n_state(pc),a0
	lea	ct_state,a1
	move.l	#$10000,d0
	bsr	ct_write
	lea	ct_files(pc),a4		; the blocks of a few files : CONV\Bn.BLK (long : length, the block)
	moveq	#'0',d7
.fl:	tst.b	(a4)
	beq.s	.fd
	lea	ct_out,a3
	moveq	#0,d6			; n
.bl:	move.l	a4,a0
	move.w	d6,d0
	lea	4(a3),a1
	bsr	cv_block
	tst.l	d0
	bmi.s	.bw
	move.l	d0,(a3)+
	add.l	d0,a3
	addq.w	#1,d6
	bra.s	.bl
.bw:	lea	ct_n_blk(pc),a0
	move.b	d7,6(a0)
	lea	ct_out,a1
	move.l	a3,d0
	sub.l	a1,d0
	bsr	ct_write
	addq.b	#1,d7
.fs:	tst.b	(a4)+
	bne.s	.fs
	bra.s	.fl
.fd:	lea	ct_out,a0		; MUSIC.DAT
	bsr	cv_music
	tst.l	d0
	bmi	.err0
	lea	ct_n_music(pc),a0
	lea	ct_out,a1
	bsr	ct_write
	lea	ct_out,a0		; MISSION.DAT
	bsr	cv_mission
	tst.l	d0
	bmi	.err0
	lea	ct_n_mission(pc),a0
	lea	ct_out,a1
	bsr	ct_write
	lea	ct_out,a0		; GEOMTAB.DAT
	bsr	cv_geom
	tst.l	d0
	bmi	.err0
	lea	ct_n_geom(pc),a0
	lea	ct_out,a1
	bsr	ct_write
	lea	ct_out,a0		; IMAGES.DAT
	bsr	cv_images
	tst.l	d0
	bmi	.err0
	lea	ct_n_images(pc),a0
	lea	ct_out,a1
	bsr	ct_write
	pea	ct_t_ok(pc)
	bsr	ct_print
	bra.s	.end
.err0:	pea	ct_t_err(pc)
	bsr	ct_print
	bra.s	.end
.err:	move.l	d0,-(sp)
	bsr	ct_print
.end:	clr.w	-(sp)			; Pterm0
	trap	#1

; (sp) -> the text written (Cconws), the argument taken off
ct_print:
	move.l	4(sp),-(sp)
	move.w	#9,-(sp)
	trap	#1
	addq.l	#6,sp
	move.l	(sp)+,(sp)
	rts

; a0 = name, a1 = data, d0.l = length : the file written
ct_write:
	movem.l	d0-d7/a0-a6,-(sp)
	move.l	d0,d6
	move.l	a1,a5
	clr.w	-(sp)			; Fcreate
	move.l	a0,-(sp)
	move.w	#$3c,-(sp)
	trap	#1
	addq.l	#8,sp
	move.w	d0,d7
	move.l	a5,-(sp)		; Fwrite
	move.l	d6,-(sp)
	move.w	d7,-(sp)
	move.w	#$40,-(sp)
	trap	#1
	lea	12(sp),sp
	move.w	d7,-(sp)		; Fclose
	move.w	#$3e,-(sp)
	trap	#1
	addq.l	#4,sp
	movem.l	(sp)+,d0-d7/a0-a6
	rts

ct_t_start:	dc.b	"CONVT : the 68030 converter",13,10,0
ct_t_ok:	dc.b	"CONVT : done",13,10,0
ct_t_check:	dc.b	"CONVT : copy recognised",13,10,0
ct_dir:		dc.b	"CONV",0
ct_n_state:	dc.b	"CONV\STATE.DAT",0
ct_n_blk:	dc.b	"CONV\B0.BLK",0
ct_n_music:	dc.b	"CONV\MUSIC.DAT",0
ct_n_mission:	dc.b	"CONV\MISSION.DAT",0
ct_n_images:	dc.b	"CONV\IMAGES.DAT",0
ct_n_geom:	dc.b	"CONV\GEOMTAB.DAT",0
ct_t_err:	dc.b	"CONVT : a file of GAMEDAT missing",13,10,0
ct_files:	dc.b	"MODULE.000",0,"BRIEFING.000",0,"MUSIC.MID",0,"STRAX.DRV",0,"WINGLDR.TIM",0
		dc.b	"CAMP.000",0,"TITLE.VGA",0,"BRIEFING.VGA",0,"FONTS.FNT",0,"PCSHIP.V00",0,0
	even

	include	"convert.i"
	include	"datasizes.i"
	include	"view_vectors.i"

	section	bss
ct_state:	ds.b	$10000
ct_out:		ds.b	DF_IMAGES	; (the biggest file)
		ds.b	4096
stack_top:
