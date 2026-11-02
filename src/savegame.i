; savegame.i - the saved games (model : tools-py/wc/savegame.py ; the barracks' 8 slots, 0x38943 ; the
; title menu's test 0x37c7e). SAVEGAME.WLD (the player's GAMEDAT folder, the PC's format : 8 slots of
; 0x33C bytes : +0 name (0x11), +0x11 used, +0x12 the pilots' records (9912, 0x156), +0x168 the player's
; record and the campaign (C240, 0x44), +0x1AC the navigation points (D256, 0x190), the PC's byte order :
; copied through disp_map). The file is read by flight_game.s into sg_file (sg_size : its length, -1 :
; missing) ; what is to be written (sg_wr_off, sg_wr_len) is written by flight_game.s after the routine.
; The boxes (0x379c0) on the screen : the screen under kept (pz_save, the pause's), given back by
; sg_close. Each routine is one step of the model (aff68 SAVE=1 compares them). To include after
; barracks.i and trainsim.i.

SG_SLOT		equ	$33c
SG_SIZE		equ	$33c*8
SG_USED		equ	$11
SG_C282		equ	$168+$42	; (the campaign : 0 Vega, else the Secret Missions : not ported)
SG_TEXTS	equ	$F800		; "Awaken %s." of each used slot (0x19 bytes ; the original : far heap)
SG_TEXT_N	equ	$19
SG_NAME		equ	$F8C8		; the edited name (0x11 ; the original : its stack)
SG_MSG		equ	$F8E0		; the text of a box (0x40)
SG_CTX		equ	$FD80		; (the pause's context and descriptor)
SG_DESC		equ	$FDA0
SG_NAME_MAX	equ	16
SG_FIRST_T	equ	$1F1A		; "Load a game first."
SG_PROMPT	equ	$1F2D		; "Game Name: "
SG_M		equ	$1F18		; "M"
SG_LOADING	equ	$1F60		; "Loading Game..."
SG_FAULTY	equ	$1FC7		; "FAULTY DATA"
SG_EMPTY	equ	$1E04		; far pointers : "Save this campaign  "
SG_SAVE_T	equ	$1E08
SG_LOAD_ASK	equ	1		; (what sg_begin and the answers leave waiting)
SG_REPLACE_ASK	equ	2
SG_NAME_EDIT	equ	3
SG_FIRST_BOX	equ	4

	section	text

; 0x37d38 : SAVEGAME.WLD missing or of another size : made again (0x37cc8 : 8 slots "game n", not used ;
; the rest 0), to be written whole.
sg_open:
	cmp.l	#SG_SIZE,sg_size
	beq.s	.f
	lea	sg_file,a0
	move.w	#SG_SIZE/4-1,d0
.c:	clr.l	(a0)+
	dbra	d0,.c
	lea	sg_file,a0
	moveq	#'1',d0
.n:	move.b	#'g',(a0)
	move.b	#'a',1(a0)
	move.b	#'m',2(a0)
	move.b	#'e',3(a0)
	move.b	#' ',4(a0)
	move.b	d0,5(a0)
	lea	SG_SLOT(a0),a0
	addq.b	#1,d0
	cmp.b	#'9',d0
	bne.s	.n
	move.l	#SG_SIZE,sg_size
	clr.l	sg_wr_off
	move.l	#SG_SIZE,sg_wr_len
.f:	rts

; d0.w = slot -> a0 = its bytes, d0.w = 1 if it is used (0x381e3), else 0. Z set by d0.
sg_slot:
	lea	sg_file,a0
	mulu	#SG_SLOT,d0
	add.l	d0,a0
	moveq	#0,d0
	cmp.l	#SG_SIZE,sg_size
	bne.s	.f
	tst.b	SG_USED(a0)
	sne	d0
	and.w	#1,d0
.f:	tst.w	d0
	rts

; -> d0.w = 1 if a slot is used (0x37c7e : the title menu ; 9A8A : not on the Falcon), else 0
sg_has_game:
	movem.l	d1/a0,-(sp)
	moveq	#7,d1
.l:	move.w	d1,d0
	bsr	sg_slot
	bne.s	.f
	dbra	d1,.l
.f:	movem.l	(sp)+,d1/a0
	rts

; 0x38385 : each slot used or not (br_used) ; its two zones' texts : used, "Awaken %s." (SG_TEXTS) and
; [1E08] ; empty, [1E04] twice.
sg_slot_texts:
	ENTER
	moveq	#0,d7
.s:	move.w	d7,d0
	bsr	sg_slot
	lea	br_used,a1
	move.b	d0,(a1,d7.w)
	lea	BR_TEXTS(a5),a2
	move.w	d7,d1
	lsl.w	#3,d1
	add.w	d1,a2
	tst.w	d0
	bne.s	.u
	move.l	SG_EMPTY(a5),(a2)+
	move.l	SG_EMPTY(a5),(a2)
	bra.s	.n
.u:	move.l	a0,a3			; (the slot's name)
	move.w	d7,d0
	mulu	#SG_TEXT_N,d0
	add.w	#SG_TEXTS,d0
	move.w	d0,(a2)
	move.w	SG_EMPTY+2(a5),2(a2)
	move.l	SG_SAVE_T(a5),4(a2)
	lea	(a5,d0.l),a1
	lea	.aw(pc),a0
	moveq	#SG_TEXT_N-1,d1	; (at most 0x18 characters)
.c1:	move.b	(a0)+,d0
	beq.s	.c2
	move.b	d0,(a1)+
	subq.w	#1,d1
	bra.s	.c1
.c2:	moveq	#SG_USED-1,d2
.c3:	tst.w	d1
	beq.s	.c5
	move.b	(a3)+,d0
	beq.s	.c4
	move.b	d0,(a1)+
	subq.w	#1,d1
	dbra	d2,.c3
.c4:	tst.w	d1
	beq.s	.c5
	move.b	#'.',(a1)+
.c5:	clr.b	(a1)
.n:	addq.w	#1,d7
	cmp.w	#8,d7
	blt	.s
	LEAVE
.aw:	dc.b	"Awaken ",0
	even

; --- the boxes (0x379c0) ----------------------------------------------------------------------------
; d4-d7.w = x0, y0, x1, y1 : a box (font 0, colours 2E17 / 2E18, frame 2E1A) : the screen under kept ;
; context SG_CTX (buffer 9772) on SG_DESC (the whole screen, A83C, cut there), current ; filled with 2E18
; (0x408c0), framed with 2E1A ([7A7A]).
sg_window:
	movem.l	d4-d7/a2,-(sp)
	movem.w	d4-d7,sg_rect
	move.w	#C_SCREEN,p_desc	; the screen under the box kept
	clr.w	p_dclip
	bsr	surface
	move.l	s_base,a0
	move.w	d5,d0
	mulu.w	#320,d0
	add.l	d0,a0
	add.w	d4,a0
	lea	pz_save,a1
	move.w	d7,d1
	sub.w	d5,d1
.s:	move.w	d6,d0
	sub.w	d4,d0
	move.l	a0,a2
.s1:	move.b	(a2)+,(a1)+
	dbra	d0,.s1
	lea	320(a0),a0
	dbra	d1,.s
	move.w	#SG_DESC,d0
	move.w	#$a83c,d1
	bsr	ts_copy_desc
	movem.w	d4-d7,SG_DESC+4(a5)
	lea	SG_CTX(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e18(a5),d2
	bsr	F_74e5
	move.w	#SG_DESC,SG_CTX(a5)
	move.w	#$9772,SG_CTX+$c(a5)
	move.w	#$9772,SG_CTX+$e(a5)
	clr.b	$9772(a5)
	move.w	#SG_DESC,d0
	move.b	$2e1a(a5),d1
	bsr	m_fill
	addq.w	#1,SG_DESC+4(a5)	; (the inside)
	addq.w	#1,SG_DESC+6(a5)
	subq.w	#1,SG_DESC+8(a5)
	subq.w	#1,SG_DESC+$a(a5)
	move.w	#SG_DESC,d0
	move.b	$2e18(a5),d1
	bsr	m_fill
	movem.w	sg_rect,d4-d7
	movem.w	d4-d7,SG_DESC+4(a5)
	st	sg_box_on
	movem.l	(sp)+,d4-d7/a2
	rts

; d0.w = dx, d1.w = dy, d2.w = alignment, a0 = text (68030) : 0x37ab9 : the text at (x0 + dx, y0 + dy)
; of the box, a paragraph (the text and "%P" : 0x109b2)
sg_text:
	lea	sg_text_buf,a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	move.b	#'%',-1(a1)
	move.b	#'P',(a1)+
	clr.b	(a1)
	lea	SG_CTX(a5),a1
	add.w	SG_DESC+4(a5),d0
	move.w	d0,2(a1)
	add.w	SG_DESC+6(a5),d1
	move.w	d1,4(a1)
	move.b	d2,$10(a1)
	lea	sg_text_buf,a0
	bra	txt_buffer

; 0x37b13 / 0x37c59 : the screen under the box given back ; the current context of before (80CC) -> d0 = 0
sg_close:
	movem.l	d4-d7/a2,-(sp)
	tst.b	sg_box_on
	beq.s	.f
	sf	sg_box_on
	movem.w	sg_rect,d4-d7
	move.w	#C_SCREEN,p_desc
	clr.w	p_dclip
	bsr	surface
	move.l	s_base,a0
	move.w	d5,d0
	mulu.w	#320,d0
	add.l	d0,a0
	add.w	d4,a0
	lea	pz_save,a1
	move.w	d7,d1
	sub.w	d5,d1
.r:	move.w	d6,d0
	sub.w	d4,d0
	move.l	a0,a2
.r1:	move.b	(a1)+,(a2)+
	dbra	d0,.r1
	lea	320(a0),a0
	dbra	d1,.r
	move.w	d5,d0
	move.w	d7,d1
	move.w	d4,d2
	move.w	d6,d3
	bsr	mark_zone
.f:	move.w	sg_ctx_old,TX_CTX(a5)
	movem.l	(sp)+,d4-d7/a2
	moveq	#0,d0
	rts

; a0 = text (68030) : 0x37b40(0, text) : a box at the lines of 1E5C (40 to 60 : PC words), x 159 - w / 2
; to 161 + w / 2 (w : the width of the text, font 0), the text centred at y0 + 6 (in SG_MSG)
sg_box:
	movem.l	d4-d7/a2,-(sp)
	move.w	TX_CTX(a5),sg_ctx_old
	lea	SG_MSG(a5),a1
.c:	move.b	(a0)+,(a1)+
	bne.s	.c
	lea	SG_CTX(a5),a0
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e18(a5),d2
	bsr	F_74e5
	lea	SG_MSG(a5),a0
	bsr	ts_text_width
	lsr.w	#1,d0
	move.w	#161,d6			; x1
	add.w	d0,d6
	move.w	#159,d4			; x0
	sub.w	d0,d4
	moveq	#0,d5			; y0, y1 : PC words at 1E5E, 1E62
	move.b	$1e5f(a5),d5
	lsl.w	#8,d5
	move.b	$1e5e(a5),d5
	moveq	#0,d7
	move.b	$1e63(a5),d7
	lsl.w	#8,d7
	move.b	$1e62(a5),d7
	bsr	sg_window
	moveq	#0,d0
	moveq	#6,d1
	moveq	#2,d2
	lea	SG_MSG(a5),a0
	bsr	sg_text
	movem.l	(sp)+,d4-d7/a2
	rts

; a0 = format (68030 : one %s, %Fs or %d), a1 = its argument (a string, 68030) -> a0 = sg_fmt_buf
sg_fmt:
	move.l	a2,-(sp)
	lea	sg_fmt_buf,a2
.l:	move.b	(a0)+,d0
	beq.s	.f
	cmp.b	#'%',d0
	beq.s	.p
	move.b	d0,(a2)+
	bra.s	.l
.p:	cmp.b	#'F',(a0)+
	bne.s	.a
	addq.l	#1,a0
.a:	move.b	(a1)+,(a2)+
	bne.s	.a
	subq.l	#1,a2
	bra.s	.l
.f:	clr.b	(a2)
	lea	sg_fmt_buf,a0
	move.l	(sp)+,a2
	rts

; d0.w = slot, a0 = format (DGROUP offset in d1.w) : a box with the slot's name (its 0x11 bytes, to a 0)
sg_box_name:
	move.w	d1,-(sp)
	bsr	sg_slot
	lea	sg_name_buf,a1
	moveq	#SG_USED-1,d1
.c:	move.b	(a0)+,(a1)+
	dbra	d1,.c
	clr.b	(a1)
	lea	sg_name_buf,a1
	moveq	#0,d0
	move.w	(sp)+,d0
	lea	(a5,d0.l),a0
	bsr	sg_fmt
	bra	sg_box

; --- 0x38943 : a slot's zone clicked ----------------------------------------------------------------
; d0.w = zone (0-15) of slot zone / 2 : used, an even zone loads ("Awaken %s? (Y/N)" : SG_LOAD_ASK), an
; odd one saves over it ("Replace %s? (Y/N)" : SG_REPLACE_ASK ; without a game "Load a game first." :
; SG_FIRST_BOX) ; empty : saved (sg_name_start). -> d0.w = what is waited for.
sg_begin:
	ENTER
	move.w	d0,d7
	lsr.w	#1,d0
	move.w	d0,sg_slot_n
	lea	br_used,a0
	tst.b	(a0,d0.w)
	beq.s	.nm
	btst	#0,d7
	bne.s	.r
	move.w	sg_slot_n,d0
	move.w	#$1fb6,d1		; "Awaken %s? (Y/N)"
	bsr	sg_box_name
	moveq	#SG_LOAD_ASK,d0
	LEAVE
.r:	tst.w	$300c(a5)
	beq.s	.first
	move.w	sg_slot_n,d0
	bsr	sg_slot
	bne.s	.r2
	lea	$1fd3(a5),a0		; ("FAULTY DATA" : the file not read)
	lea	SG_FAULTY(a5),a1
	bsr	sg_fmt
	bsr	sg_box
	bra.s	.r3
.r2:	move.w	sg_slot_n,d0
	move.w	#$1fd3,d1		; "Replace %s? (Y/N)"
	bsr	sg_box_name
.r3:	moveq	#SG_REPLACE_ASK,d0
	LEAVE
.first:	bsr	sg_first
	moveq	#SG_FIRST_BOX,d0
	LEAVE
.nm:	bsr	sg_name_start
	LEAVE

; 0x38061 : the box "Load a game first." (a key or a click awaited, then sg_close)
sg_first:
	lea	SG_FIRST_T(a5),a0
	bra	sg_box

; d0.w = 1 if Y (or y) -> Z = 0
sg_yes:
	cmp.b	#'y',d0
	beq.s	.y
	cmp.b	#'Y',d0
	beq.s	.y
	moveq	#0,d0
	rts
.y:	moveq	#1,d0
	rts

; d0.b = the key answering "Awaken" (0x38856) : the box closed ; Y : "Loading Game...", the slot loaded
; (sg_load) -> d0.w = 1 (the box stays 60 ticks, then sg_close) ; else 0 ; a game of the Secret Missions
; (C282 not 0 ; not ported) : "Error: Game %d not loaded." -> 2 (a key awaited, then sg_close).
sg_load_answer:
	ENTER
	move.w	d0,d7
	bsr	sg_close
	move.w	d7,d0
	bsr	sg_yes
	beq.s	.f
	move.w	sg_slot_n,d0
	bsr	sg_slot
	tst.w	SG_C282(a0)
	bne.s	.sm
	lea	SG_LOADING(a5),a0
	bsr	sg_box
	move.w	sg_slot_n,d0
	bsr	sg_load
	moveq	#1,d0
.f:	LEAVE
.sm:	move.w	sg_slot_n,d0
	add.b	#'0',d0
	lea	sg_name_buf,a1
	move.b	d0,(a1)
	clr.b	1(a1)
	lea	$1f70(a5),a0		; "Error: Game %d not loaded."
	bsr	sg_fmt
	bsr	sg_box
	moveq	#2,d0
	LEAVE

; d0.w = slot : 0x38263 (after its box) : the parts copied to the DGROUP (through disp_map) ; 9D90 =
; 9D92 = C282 (the tables of the series : before each mission, campaign_state) ; 0x367a0 : the pilots'
; records' pointers (98CA), C240 = 9A42, 9558 = C274, 9556 = C278 ; [300C] = 1.
sg_load:
	ENTER
	bsr	sg_slot
	beq	.f
	lea	sg_parts(pc),a2
.p:	move.w	(a2)+,d1
	beq.s	.e
	lea	(a0,d1.w),a1
	moveq	#0,d1
	move.w	(a2)+,d1
	move.w	(a2)+,d2
	subq.w	#1,d2
	move.l	disp_map,a3
.c:	move.w	(a3,d1.l*2),d3
	and.l	#$ffff,d3
	move.b	(a1)+,(a5,d3.l)
	addq.l	#1,d1
	dbra	d2,.c
	bra.s	.p
.e:	move.w	$c282(a5),$9d90(a5)
	move.w	$c282(a5),$9d92(a5)
	moveq	#0,d0
	move.w	#$9912,d1
.r:	move.w	d1,$98ca(a5,d0.w*2)
	add.w	#$26,d1
	addq.w	#1,d0
	cmp.w	#8,d0
	blt.s	.r
	move.w	#$9a42,$c240(a5)
	move.w	#$c274,$9558(a5)
	move.w	#$c278,$9556(a5)
	move.w	#1,$300c(a5)
.f:	LEAVE
sg_parts:	dc.w	$12,$9912,$156,$168,$c240,$44,$1ac,$d256,$190,0	; (slot offset, DGROUP, length)

; d0.b = the key answering "Replace" (0x388c2) : the box closed ; Y : the name (sg_name_start) -> d0.w =
; SG_NAME_EDIT ; else 0.
sg_replace_answer:
	ENTER
	move.w	d0,d7
	bsr	sg_close
	move.w	d7,d0
	bsr	sg_yes
	beq.s	.f
	bsr	sg_name_start
.f:	LEAVE

; 0x380b9 : without a game ([300C] = 0) "Load a game first." (-> SG_FIRST_BOX) ; else the name : the
; slot's text ("Awaken X." -> X : after its first space, cut at its '.' ; [1E04] -> empty), then 0x37f6c :
; the box (x0 0x28, y0 0x18, x1 x0 + (w("Game Name: ") + 16 w("M")) x 16 / 15, y1 y0 + 0x14), "Game
; Name: " at (x0 + 3, y0 + 6), the line editor (16 characters, upper case) -> SG_NAME_EDIT.
sg_name_start:
	ENTER
	tst.w	$300c(a5)
	bne.s	.g
	bsr	sg_first
	moveq	#SG_FIRST_BOX,d0
	LEAVE
.g:	move.w	sg_slot_n,d0		; the slot's text
	lsl.w	#3,d0
	moveq	#0,d1
	move.w	BR_TEXTS(a5,d0.w),d1
	lea	(a5,d1.l),a0
	cmp.w	SG_EMPTY(a5),d1
	beq.s	.e
	moveq	#0,d2
	move.w	SG_EMPTY(a5),d2
	lea	(a5,d2.l),a1
	move.l	a0,a2
.cm:	move.b	(a2)+,d0
	cmp.b	(a1)+,d0
	bne.s	.ne
	tst.b	d0
	bne.s	.cm
.e:	lea	.z(pc),a0		; (empty)
.ne:	move.l	a0,a2			; after the first space
.sp:	move.b	(a2)+,d0
	beq.s	.ns
	cmp.b	#' ',d0
	bne.s	.sp
	move.l	a2,a0
.ns:	lea	SG_NAME(a5),a1
	moveq	#$12/2-1,d0
.cl:	clr.w	(a1)+
	dbra	d0,.cl
	lea	SG_NAME(a5),a1
	moveq	#SG_NAME_MAX-1,d1
.cp:	move.b	(a0)+,d0
	beq.s	.w
	cmp.b	#'.',d0
	beq.s	.w
	move.b	d0,(a1)+
	dbra	d1,.cp
.w:	move.w	TX_CTX(a5),sg_ctx_old
	lea	SG_CTX(a5),a0		; (the widths : font 0)
	moveq	#0,d0
	move.b	$2e17(a5),d1
	move.b	$2e18(a5),d2
	bsr	F_74e5
	lea	SG_PROMPT(a5),a0
	bsr	ts_text_width
	move.w	d0,d7
	lea	SG_M(a5),a0
	bsr	ts_text_width
	lsl.w	#4,d0
	add.w	d0,d7
	lsl.w	#4,d7
	ext.l	d7
	divs.w	#15,d7
	moveq	#$28,d4
	moveq	#$18,d5
	move.w	d4,d6
	add.w	d7,d6
	moveq	#$18+$14,d7
	bsr	sg_window
	moveq	#3,d0
	moveq	#6,d1
	moveq	#0,d2
	lea	SG_PROMPT(a5),a0
	bsr	sg_text
	move.w	#SG_NAME,d0
	moveq	#SG_NAME_MAX,d1
	moveq	#1,d2
	bsr	le_start
	moveq	#SG_NAME_EDIT,d0
	LEAVE
.z:	dc.b	0
	even

; d0.b = a key of the name (the line editor, le_key) -> d0.w = 0 ; Enter : the box closed, the slot
; written (sg_save) -> 1 ; Escape : the box closed -> 2
sg_name_key:
	ENTER
	bsr	le_key
	move.w	d0,d7
	beq.s	.f
	bsr	sg_close
	cmp.w	#1,d7
	bne.s	.f
	bsr	sg_save
.f:	move.w	d7,d0
	LEAVE

; 0x380b9 (after the name) : the slot (name, used, the parts of the DGROUP through disp_map) in sg_file,
; to be written (0x37efd : at slot x 0x33C)
sg_save:
	ENTER
	move.w	sg_slot_n,d0
	bsr	sg_slot
	move.l	a0,a1
	move.w	#SG_SLOT/2-1,d0
.c:	clr.w	(a1)+
	dbra	d0,.c
	lea	SG_NAME(a5),a1
	move.l	a0,a2
	moveq	#SG_USED-1,d0
.n:	move.b	(a1)+,d1
	beq.s	.u
	move.b	d1,(a2)+
	dbra	d0,.n
.u:	move.b	#1,SG_USED(a0)
	lea	sg_parts(pc),a2
.p:	move.w	(a2)+,d1
	beq.s	.e
	lea	(a0,d1.w),a1
	moveq	#0,d1
	move.w	(a2)+,d1
	move.w	(a2)+,d2
	subq.w	#1,d2
	move.l	disp_map,a3
.k:	move.w	(a3,d1.l*2),d3
	and.l	#$ffff,d3
	move.b	(a5,d3.l),(a1)+
	addq.l	#1,d1
	dbra	d2,.k
	bra.s	.p
.e:	move.l	a0,d0
	sub.l	#sg_file,d0
	move.l	d0,sg_wr_off
	move.l	#SG_SLOT,sg_wr_len
	LEAVE

; SAVEGAME.WLD not written : "Error: Game %s not saved." (0x616e : a key awaited, then sg_close)
sg_save_failed:
	lea	SG_NAME(a5),a1
	lea	$1f39(a5),a0
	bsr	sg_fmt
	bra	sg_box

	section	bss
sg_file:	ds.b	SG_SIZE+2	; SAVEGAME.WLD (one byte more : read to see a bigger file)
sg_size:	ds.l	1		; its length (read by flight_game.s ; -1 : missing)
sg_wr_off:	ds.l	1		; to be written by flight_game.s : offset, length (0 : nothing)
sg_wr_len:	ds.l	1
sg_slot_n:	ds.w	1		; the slot of the zone clicked
sg_rect:	ds.w	4		; the box's rectangle
sg_ctx_old:	ds.w	1		; the current context before the box
sg_fmt_buf:	ds.b	$40
sg_text_buf:	ds.b	$44		; (a box's text and "%P")
sg_name_buf:	ds.b	$12
sg_box_on:	ds.b	1
	even
	section	text
