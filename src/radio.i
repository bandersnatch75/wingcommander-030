; radio.i - the radio (VID-COM : right screen of the cockpit, mode 4 ; model : tools-py/wc/radio.py) : C
; opens or closes the menu, 1-9 choose the recipient (the wingman, the enemy target, a friendly ship),
; then the message, which acts on the recipient (0x267f7). Mode stacks of the screens : BF32 + 8 i +
; 2 [D1A0 + i]. Menu : ADD state (0 none, 1 recipient, 2 message), B03 recipient, AD8 options, ADA (0 :
; to be redrawn), option texts [8EC8 + 2 k], values 8E89 + k, title [8E4A] (built in 8E4C), ADE radio
; silence. To include after ia.i, cockpit.i, instruments.i, texte.i.

RD_STATE	equ	$ADD
RD_RECIPIENT	equ	$B03
RD_COUNT	equ	$AD8
RD_VALID	equ	$ADA
RD_SILENCE	equ	$ADE
RD_TEXTS	equ	$8EC8
RD_VALUES	equ	$8E89
RD_TITLE	equ	$8E4A
RD_TITLE_BUF	equ	$8E4C
RD_MESSAGES	equ	$AE9		; texts of the messages 0-12
O_ROLE		equ	$C94C		; (the pilot's role : 0x26787, 0x26695)

	section	text

; --- mode stacks of the screens ------------------------------------------------------------------
; d0.w = i -> a0 = the mode's word at its depth. Modifies d1.
rd_mode_adr:
	moveq	#0,d1
	move.b	$D1A0(a5,d0.w),d1
	ext.w	d1
	add.w	d1,d1
	lea	$BF32(a5,d1.w),a0
	move.w	d0,d1
	lsl.w	#3,d1
	add.w	d1,a0
	rts

; d0.w = i : the screen's message removed (0x21aa4 on 8D20 + 0xF i). Keeps d0.
rd_erase:
	movem.l	d0/a0,-(sp)
	mulu	#$f,d0
	lea	$8D20(a5,d0.l),a0
	bsr	aff_21aa4
	movem.l	(sp)+,d0/a0
	rts

; d0.w = i, d1.w = mode : pushed (0x220c6)
rd_push:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	move.w	d1,d5
	bsr	rd_erase
	addq.b	#1,$D1A0(a5,d4.w)
	move.w	d4,d0
	bsr	rd_mode_adr
	move.w	d5,(a0)
	movem.l	(sp)+,d4-d5
	rts

; d0.w = i : popped (0x220fc)
rd_pop:
	move.l	d4,-(sp)
	move.w	d0,d4
	bsr	rd_erase
	subq.b	#1,$D1A0(a5,d4.w)
	move.l	(sp)+,d4
	rts

; d0.w = i : the mode kept : the screen redrawn at the next image (0x221a9)
rd_221a9:
	add.w	d0,d0
	clr.w	$CA46(a5,d0.w)
	rts

; d0.w = i : the pushed modes popped (the face, mode 6 : 0x26004) (0x24c3d)
rd_24c3d:
	move.l	d4,-(sp)
	move.w	d0,d4
.l:	tst.b	$D1A0(a5,d4.w)
	ble	.f
	move.w	d4,d0
	bsr	F_22029
	cmp.w	#6,d0
	bne.s	.p
	bsr	radio_26004
	bra.s	.l
.p:	move.w	d4,d0
	bsr	rd_pop
	bra.s	.l
.f:	move.l	(sp)+,d4
	rts

; 0x24c6d(1, 4) (C) : view 0 only ; a damaged system (0x222c0(3), then (4)) : not done ; sound 0x5de ;
; mode changed : pushed modes popped, redrawn, the menu (0x25e36), the screens (0x24a1f) ; already in
; mode 4 : the menu refreshed (0x25f58).
rd_24c6d:
	tst.w	$6624(a5)
	bne	.f
	moveq	#3,d0
	bsr	F_222c0
	tst.w	d0
	bne	.nm
	moveq	#4,d0
	bsr	F_222c0
	tst.w	d0
	bne	.nm
	bsr	aff_son			; (sound 0x5de)
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	beq	rd_25dc4
	moveq	#1,d0
	bsr	rd_24c3d
	moveq	#1,d0
	bsr	rd_221a9
	bsr	rd_25e36
	bra	ecrans_24a1f
.f:	rts
.nm:	NONMOD	220			; (radio or screen damaged : 0x222fa)

; --- the menu ------------------------------------------------------------------------------------
; -> Z = 0 if the menu is open (mode 4 on the right screen). Modifies d0-d1/a0.
rd_open:
	moveq	#1,d0
	bsr	F_22029
	cmp.w	#4,d0
	seq	d0
	tst.b	d0
	rts

; the menu closed (0x25a64)
rd_close:
	bsr	rd_open
	beq	.nm
	moveq	#1,d0
	bra	rd_pop
.nm:	NONMOD	221			; (closed when not open : '!stop')

; d0.w = valid : options cleared (0x2594e)
rd_clear:
	tst.w	d0
	bne.s	.n
	lea	RD_TEXTS(a5),a0
	lea	RD_VALUES(a5),a1
	moveq	#7-1,d1
.c:	clr.w	(a0)+
	st	(a1)+
	dbra	d1,.c
.n:	clr.w	RD_COUNT(a5)
	move.w	d0,RD_VALID(a5)
	rts

; d0.w = text, d1.w = value : an option (not the one there before : to be redrawn) (0x25993).
; Modifies d2/a0.
rd_add:
	move.w	RD_COUNT(a5),d2
	cmp.w	#1,RD_VALID(a5)
	bne.s	.s
	cmp.w	RD_TEXTS(a5,d2.w*2),d0
	bne.s	.r
	cmp.b	RD_VALUES(a5,d2.w),d1
	beq.s	.s
.r:	clr.w	RD_VALID(a5)
.s:	move.w	d0,RD_TEXTS(a5,d2.w*2)
	move.b	d1,RD_VALUES(a5,d2.w)
	addq.w	#1,RD_COUNT(a5)
	rts

; d0.w = k : the message k as an option (0x259de)
rd_add_msg:
	move.w	d0,d1
	move.w	RD_MESSAGES(a5,d0.w*2),d0
	bra.s	rd_add

; d0.w = title, d1.w = prompt (DGROUP) : the prompt on the screen's line (0x21bac, colour 2E19), the
; title (0x259f5)
rd_title:
	move.w	d0,-(sp)
	move.w	d1,d0
	move.w	#SEG_DS,d1
	moveq	#0,d2
	move.b	$2E19(a5),d2
	moveq	#-1,d3
	bsr	msg_21bac
	move.w	(sp)+,RD_TITLE(a5)
	rts

; -> Z = 1 if no target (0x25aa5 : 0x451dd([C284])). Modifies d0-d2/a0.
rd_no_target:
	move.b	$C284(a5),d0
	ext.w	d0
	bsr	F_451dd
	tst.w	d0
	eor.b	#4,ccr			; (Z inverted : Z = 1 when 0x451dd says absent)
	rts

; d0.w = j : the recipient, state 2 (0x25ad6)
rd_recipient:
	move.b	d0,RD_RECIPIENT(a5)
	move.b	#2,RD_STATE(a5)
	rts

; d0.w = pilot p -> d0.w = his name (p < 8 : [98CA + 2 p] + 0xE ; aces : [ACF + 2 p])
rd_pilot_name:
	cmp.w	#8,d0
	bge.s	.a
	move.w	$98CA(a5,d0.w*2),d0
	add.w	#$e,d0
	rts
.a:	move.w	$ACF(a5,d0.w*2),d0
	rts

; d0.w = j -> d0.w = its class's name ([49DC + 0x6F class])
rd_class_name:
	add.w	d0,d0
	move.w	$BFF8(a5,d0.w),d0
	mulu	#$6f,d0
	move.w	$49DC(a5,d0.l),d0
	rts

; 0x25aea : the recipient : no wingman : the target ; no target (or the wingman) : the wingman ; else
; the wingman (his name, 1), an enemy fighter ("ENEMY TARGET", 2), a friend (the carrier, or a
; fighter with an enemy near : its class, 3) ; "Never mind" (0)
rd_menu_recipient:
	ENTREE
	move.w	RD_VALID(a5),d0
	bsr	rd_clear
	move.w	#$C00,d0
	move.w	#$C23,d1
	bsr	rd_title
	move.b	$C284(a5),d4
	ext.w	d4			; t
	move.w	$662C(a5),d5		; the wingman
	cmp.w	#-1,d5
	bne.s	.w
	move.w	d4,d0
	bsr	rd_recipient
	SORTIE
.w:	bsr	rd_no_target
	beq.s	.ww
	cmp.w	d5,d4
	bne.s	.m
.ww:	move.w	d5,d0
	bsr	rd_recipient
	SORTIE
.m:	move.b	$D1A2(a5,d5.w),d0
	ext.w	d0
	bsr	rd_pilot_name
	moveq	#1,d1
	bsr	rd_add
	cmp.w	#-1,d4
	beq.s	.n
	move.w	d4,d6
	add.w	d6,d6
	cmp.w	#1,O_EQUIPE(a5,d6.w)
	bne.s	.f0
	cmp.w	#$C,O_TYPE(a5,d6.w)
	bne.s	.f0
	move.w	#$C2A,d0		; "ENEMY TARGET"
	moveq	#2,d1
	bsr	rd_add
	bra.s	.n
.f0:	tst.w	O_EQUIPE(a5,d6.w)
	bne.s	.n
	cmp.w	#$C,O_TYPE(a5,d6.w)
	bne.s	.f1
	moveq	#0,d0
	move.w	#$36B0,d1
	bsr	F_45afa
	tst.w	d0
	bne.s	.f2
.f1:	cmp.w	#8,O_CLASSE(a5,d6.w)
	bne.s	.n
.f2:	move.w	d4,d0
	bsr	rd_class_name
	moveq	#3,d1
	bsr	rd_add
.n:	moveq	#0,d0
	bsr	rd_add_msg
	SORTIE

; 0x25bdc : the messages possible to the recipient, then the title "To: <name>"
rd_menu_message:
	ENTREE
	move.w	RD_VALID(a5),d0
	bsr	rd_clear
	move.b	RD_RECIPIENT(a5),d4
	ext.w	d4			; j
	move.w	d4,d6
	add.w	d6,d6
	move.w	$662C(a5),d5		; a
	cmp.w	d5,d4
	bne.s	.t
	move.w	d5,d7
	add.w	d7,d7
	cmp.w	#8,O_MODE(a5,d7.w)
	bne.s	.a1
	moveq	#0,d0
	move.w	#$36B0,d1
	bsr	F_45afa
	tst.w	d0
	beq.s	.a1
	moveq	#7,d0
	bsr	rd_add_msg
.a1:	cmp.w	#-1,$6647(a5)
	beq.s	.a2
	moveq	#8,d0
	bra.s	.a3
.a2:	cmp.w	#8,O_MODE(a5,d7.w)
	beq.s	.a4
	moveq	#9,d0
.a3:	bsr	rd_add_msg
.a4:	moveq	#10,d0
	tst.b	RD_SILENCE(a5)
	beq.s	.a5
	moveq	#11,d0
.a5:	bsr	rd_add_msg
.t:	move.w	O_EQUIPE(a5,d6.w),d0
	cmp.w	O_EQUIPE(a5),d0
	bne.s	.r
	cmp.w	#8,O_CLASSE(a5,d6.w)
	bne.s	.t1
	tst.b	$C9C(a5)
	bne.s	.t1
	moveq	#$C,d0
	bsr	rd_add_msg
.t1:	bsr	rd_no_target
	beq.s	.t2
	move.b	$C284(a5),d0
	ext.w	d0
	add.w	d0,d0
	cmp.w	#1,O_EQUIPE(a5,d0.w)
	bne.s	.t2
	moveq	#1,d0
	bsr	rd_add_msg
.t2:	moveq	#0,d0
	bsr	F_4646e
	cmp.w	#$32,d0
	bge.s	.r
	moveq	#0,d0
	move.w	#$36B0,d1
	bsr	F_45afa
	tst.w	d0
	beq.s	.r
	moveq	#2,d0
	bsr	rd_add_msg
.r:	cmp.w	d5,d4
	bne.s	.e
	moveq	#3,d0
	bsr	rd_add_msg
.e:	cmp.w	#1,O_EQUIPE(a5,d6.w)
	bne.s	.c
	moveq	#4,d0
	bsr	rd_add_msg
	moveq	#5,d0
	bsr	rd_add_msg
	moveq	#6,d0
	bsr	rd_add_msg
.c:	tst.w	RD_COUNT(a5)
	bne.s	.c1
	bsr	rd_close
	bra.s	.c2
.c1:	moveq	#0,d0
	bsr	rd_add_msg
.c2:	bsr	rd_open
	beq	.f
	lea	RD_TITLE_BUF(a5),a1	; "VID-COM SYSTEM\n\nTo: " + name + "\n"
	move.w	#$C37,d0
	bsr	.cat
	move.b	$D1A2(a5,d4.w),d0
	ext.w	d0
	cmp.w	#-1,d0
	bne.s	.p
	move.w	d4,d0
	bsr	rd_class_name
	bra.s	.p2
.p:	bsr	rd_pilot_name
.p2:	bsr	.cat
	move.w	#$C4C,d0
	bsr	.cat
	clr.b	(a1)
	move.w	#RD_TITLE_BUF,d0
	move.w	#$C4E,d1		; "CHOOSE"
	bsr	rd_title
.f:	SORTIE
.cat:	and.l	#$ffff,d0		; (string d0.w of the DGROUP appended at a1)
	lea	(a5,d0.l),a0
.k:	move.b	(a0)+,(a1)+
	bne.s	.k
	subq.l	#1,a1
	rts

; 0x25dc4 : the menu refreshed (each image in mode 4 : 0x25f58), by the state ; changed : redrawn
rd_25dc4:
	bsr	rd_open
	beq	.f
	cmp.b	#1,RD_STATE(a5)
	bne.s	.s2
	bsr	rd_menu_recipient
.s2:	cmp.b	#2,RD_STATE(a5)
	bne.s	.v
	bsr	rd_menu_message
.v:	tst.w	RD_VALID(a5)
	bne	.f
	moveq	#1,d0
	bra	rd_221a9
.f:	rts

; 0x25dfc : the menu opened (no message on, someone to talk to : the target 0x25aa5, or the
; wingman) : mode 4 pushed, state 1
rd_25dfc:
	bsr	rd_open
	beq.s	.c
	bsr	rd_close
.c:	tst.w	$8D96(a5)		; (0x221c4 : a message on)
	bgt	.f
	bsr	rd_open
	bne	.f
	bsr	rd_no_target
	bne.s	.o
	cmp.w	#-1,$662C(a5)
	beq	.f
.o:	moveq	#1,d0
	moveq	#4,d1
	bsr	rd_push
	move.b	#1,RD_STATE(a5)
	moveq	#0,d0
	bsr	rd_clear
	bra	rd_25dc4
.f:	rts

; 0x25e36 : the menu (mode 4 new) : opened if not ; drawn : screen cleared, title, options "\n%d %s",
; image 0x19 of [A822] ; ADA = 1
rd_25e36:
	ENTREE
	bsr	rd_open
	bne.s	.d
	bsr	rd_25dfc
	bsr	rd_open
	beq	.f
.d:	moveq	#1,d0
	bsr	ecran_2211a
	move.w	RD_TITLE(a5),d0
	move.w	#$9F24,d1
	move.w	$9F4E(a5),d2
	move.w	$9F50(a5),d3
	moveq	#2,d4
	bsr	txt_7597
	moveq	#0,d5
.o:	cmp.w	RD_COUNT(a5),d5
	bge.s	.i
	lea	txt_args,a1
	moveq	#1,d0
	add.w	d5,d0
	move.l	d0,(a1)+
	moveq	#0,d0
	move.w	RD_TEXTS(a5,d5.w*2),d0
	move.l	d0,(a1)+
	move.w	#$C55,d0		; "\n%d %s"
	bsr	ch_ds
	bsr	txt_printf
	addq.w	#1,d5
	bra.s	.o
.i:	move.w	#$9F4A,p_desc
	clr.w	p_dclip
	move.w	$9F4E(a5),d0
	add.w	#$24,d0
	move.w	d0,p_x
	move.w	$9F50(a5),d0
	add.w	#$a,d0
	move.w	d0,p_y
	move.l	$A822(a5),p_img
	move.w	#$19,p_idx
	bsr	tm_image
	move.w	#1,RD_VALID(a5)
.f:	SORTIE

; d0.w = n : option n chosen (0x25ed8) : sound 0x5de ; state 1 : 0 closes, 1 the wingman, else the
; target ; state 2 : closed, the message sent (0x267f7)
rd_25ed8:
	ENTREE
	move.w	d0,d4
	bsr	aff_son
	move.b	RD_VALUES(a5,d4.w),d5
	ext.w	d5			; v
	move.b	RD_STATE(a5),d0
	cmp.b	#1,d0
	bne.s	.s2
	tst.w	d5
	beq.s	.cl
	move.w	$662C(a5),d0
	cmp.w	#1,d5
	beq.s	.r
	move.b	$C284(a5),d0
	ext.w	d0
.r:	bsr	rd_recipient
	bsr	rd_25dc4
	SORTIE
.s2:	cmp.b	#2,d0
	bne.s	.cl
	bsr	rd_close
	moveq	#0,d0
	move.b	RD_RECIPIENT(a5),d1
	ext.w	d1
	move.w	d5,d2
	bsr	rd_267f7
	SORTIE
.cl:	bsr	rd_close
	SORTIE

; --- the messages (0x267f7) ----------------------------------------------------------------------
; d0.w = j, d1.w = 1 "yes" / 0 "no" : the reply (0x26678 : 0x24410(j, 0 yes / 1 no))
rd_reply:
	eor.w	#1,d1
	bra	F_24410

; d0.w = j -> d0.w = 1 if busy (order 5) (0x26660). Modifies d1.
rd_busy:
	add.w	d0,d0
	cmp.w	#5,O_ORDRE(a5,d0.w)
	seq	d0
	and.w	#1,d0
	rts

; d0.w = j -> d0.w = 1 if it can return to base, by its role (0x26787)
rd_can_rtb:
	move.l	d4,-(sp)
	move.w	d0,d4
	add.w	d0,d0
	move.w	O_ROLE(a5,d0.w),d1
	cmp.w	#6,d1
	blt.s	.y
	cmp.w	#11,d1
	bgt.s	.y
	beq.s	.n
	cmp.w	#7,d1
	beq.s	.n
	cmp.w	#6,d1
	bne.s	.r10
	move.w	d4,d0
	move.w	#$1388,d1
	bra.s	.e
.r10:	cmp.w	#10,d1
	bne.s	.r8
	moveq	#0,d0
	move.w	#$2710,d1
.e:	bsr	F_45afa
	tst.w	d0
	seq	d0
	and.w	#1,d0
	bra	.f
.r8:	cmp.w	#8,d1
	bne	.nm
	move.w	d4,d0
	add.w	d0,d0
	cmp.w	#8,O_ORDRE(a5,d0.w)
	seq	d0
	and.w	#1,d0
	bra	.f
.y:	moveq	#1,d0
	bra	.f
.n:	moveq	#0,d0
.f:	move.l	(sp)+,d4
	rts
.nm:	NONMOD	222			; (return to base, role 9 : 0x463c0)

; d0.w = j -> d0.w = 1 if engaged : role 10 and an enemy behind the player (0x4549b), or role 11
; and a friend flying (0x45299(0)) (0x26695)
rd_engaged:
	add.w	d0,d0
	move.w	O_ROLE(a5,d0.w),d1
	cmp.w	#$A,d1
	bne.s	.b
	moveq	#0,d0
	bra	F_4549b
.b:	cmp.w	#$B,d1
	bne.s	.n
	moveq	#0,d0
	bra	F_45299
.n:	moveq	#0,d0
	rts

; d0.w = sender, d1.w = j, d2.w = msg : the message msg from sender to j (0x267f7) : 1 attack my
; target, 2 help me, 3 return to base, 4-6 taunts, 7 break and attack, 8 keep formation, 9 form on my
; wing, 10 / 11 radio silence, 12 request landing (not done)
rd_267f7:
	ENTREE
	move.w	d0,d6			; sender
	move.w	d1,d4			; j
	move.w	d2,d5			; msg
	move.b	O_CIBLE(a5,d6.w),d7
	ext.w	d7			; t : the sender's target
	move.w	d4,d3
	add.w	d3,d3			; (j x 2)
	cmp.w	#1,d5
	bne	.m2
	bsr	F_42250			; 1 : attack my target
	cmp.w	d4,d7
	beq	.no
	move.w	d7,d0
	add.w	d0,d0
	move.w	O_EQUIPE(a5,d0.w),d0
	cmp.w	O_EQUIPE(a5,d3.w),d0
	beq	.no
	move.w	d4,d0
	bsr	rd_busy
	tst.w	d0
	bne	.no
	move.w	d4,d0
	move.w	d7,d1
	moveq	#6,d2
	bsr	F_46337
.yes:	move.w	d4,d0
	moveq	#1,d1
	bsr	rd_reply
	SORTIE
.no:	move.w	d4,d0
	moveq	#0,d1
	bsr	rd_reply
	SORTIE
.m2:	cmp.w	#2,d5
	bne.s	.m3
	bsr	F_42250			; 2 : help me : an enemy fighter targeting the sender
	moveq	#0,d7
.h:	move.w	d7,d0
	add.w	d0,d0
	cmp.w	#$C,O_TYPE(a5,d0.w)
	blt.s	.hn
	cmp.w	#9,O_ETAT(a5,d0.w)
	beq.s	.hn
	move.w	O_EQUIPE(a5,d0.w),d1
	cmp.w	O_EQUIPE(a5,d3.w),d1
	beq.s	.hn
	move.b	O_CIBLE(a5,d7.w),d1
	ext.w	d1
	cmp.w	d6,d1
	bne.s	.hn
	move.w	d4,d0
	move.w	d7,d1
	moveq	#6,d2
	bsr	F_46337
	bra	.yes
.hn:	addq.w	#1,d7
	cmp.w	#10,d7
	blt.s	.h
	move.w	d6,d0			; (none : form on my wing)
	move.w	d4,d1
	moveq	#9,d2
	bsr	rd_267f7
	SORTIE
.m3:	cmp.w	#3,d5
	bne.s	.m4
	move.w	d4,d0			; 3 : return to base
	bsr	rd_can_rtb
	tst.w	d0
	beq	.no
	move.w	d4,d0
	bsr	F_453a9
	tst.w	d0
	beq	.no
	clr.w	$6645(a5)
	bra	.yes
.m4:	cmp.w	#7,d5
	bge.s	.m7
	bsr	pourcent		; 4-6 : taunts : a reply (70 %, an ace always)
	cmp.w	#$46,d0
	blt.s	.tr
	move.b	$D1A2(a5,d4.w),d0
	ext.w	d0
	cmp.w	#9,d0
	blt.s	.ta
	cmp.w	#$C,d0
	bgt.s	.ta
.tr:	move.w	d4,d0
	move.w	d5,d1
	subq.w	#2,d1
	bsr	F_24410
.ta:	move.b	O_CIBLE(a5,d4.w),d0	; then it attacks the sender (not busy)
	ext.w	d0
	cmp.w	d6,d0
	beq	.f
	move.w	d4,d0
	bsr	rd_busy
	tst.w	d0
	bne	.f
	move.w	d4,d0
	move.w	d6,d1
	moveq	#6,d2
	bsr	F_46337
.f:	SORTIE
.m7:	bne.s	.m8
	bsr	F_42250			; 7 : break and attack
	cmp.w	#8,O_MODE(a5,d3.w)
	bne	.no
	move.w	d4,d0
	moveq	#9,d1
	bsr	F_457a6
	bra	.yes			; (6645 stays at 1)
.m8:	cmp.w	#8,d5
	bne.s	.m9
	clr.w	$6645(a5)		; 8 : keep formation (0x42245)
	move.w	d4,d0
	bsr	rd_engaged
	tst.w	d0
	beq.s	.k
	move.w	d4,d0			; (0x457d0 : mode 9, the manoeuvre ended)
	bsr	F_2d1c9
	move.w	d4,d0
	moveq	#-1,d1
	bsr	F_45841
	OWS	O_C364,d4,#-1,d0
	OWS	O_MODE,d4,#9,d0
	bra	.no
.k:	move.w	#-$96,$6647(a5)
	bra	.yes
.m9:	cmp.w	#9,d5
	bne.s	.m10
	clr.w	$6645(a5)		; 9 : form on my wing
	move.w	d4,d0
	bsr	rd_engaged
	tst.w	d0
	bne	.no
	move.w	d4,d0
	moveq	#8,d1
	bsr	F_457a6
	move.w	#-$96,$6647(a5)
	bra	.yes
.m10:	cmp.w	#11,d5
	bgt	.nm
	clr.b	RD_SILENCE(a5)		; 10 / 11 : radio silence (the reply first)
	move.w	d4,d0
	moveq	#1,d1
	bsr	rd_reply
	cmp.w	#10,d5
	seq	RD_SILENCE(a5)
	and.b	#1,RD_SILENCE(a5)
	SORTIE
.nm:	NONMOD	223			; (request landing : 0x26470)

; d0.w = j -> d0.w = 1 if an enemy fighter (not in state 9, another team) targets j from behind
; (0x4546b) : CA4A = it ; else CA4A = -1, 0 (0x4549b)
F_4549b:
	ENTREE
	move.w	d0,d4
	moveq	#0,d5
.l:	move.w	d5,d0
	add.w	d0,d0
	cmp.w	#$C,O_TYPE(a5,d0.w)
	blt.s	.n
	cmp.w	#9,O_ETAT(a5,d0.w)
	beq.s	.n
	move.w	O_EQUIPE(a5,d0.w),d1
	move.w	d4,d2
	add.w	d2,d2
	cmp.w	O_EQUIPE(a5,d2.w),d1
	beq.s	.n
	move.b	O_CIBLE(a5,d5.w),d0
	ext.w	d0
	cmp.w	d4,d0
	bne.s	.n
	move.w	d4,d0
	move.w	d5,d1
	bsr	F_4546b
	tst.w	d0
	beq.s	.n
	move.w	d5,G_CA4A(a5)
	moveq	#1,d0
	SORTIE
.n:	addq.w	#1,d5
	cmp.w	#10,d5
	blt.s	.l
	move.w	#-1,G_CA4A(a5)
	moveq	#0,d0
	SORTIE
