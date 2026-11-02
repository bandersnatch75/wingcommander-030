; funeral.i - funeral (0x3a385 : the player's after his death, a wingman's dead during the mission ;
; model : tools-py/wc/funeral.py). Ceremony in the launch bay (BRIEFING.VGA block 9 in
; [9AE0]) before a star field (0x3af36 / 0x3b07b, scenery images [9F46]) ; eulogies played by the
; replies' engine (briefing.i : debrief_reply, brief_step ; scene 17 : the ceremony) ; lists
; of the eulogies : mission.bin, 8th part (make_mission.py : BRIEFING.000 block 0). Esc ends it (the
; original : flag 0268:0023, set by its int 8 while Esc is held, cleared before the first eulogy, tested
; after each line and each image : jump to the end, 0x3a9c3) : fu_esc (cine_esc, death.i). To include after
; briefing.i, debriefing.i (db_image, F_54aa, db_542b), ejection.i (ej_text), mission_end.i and death.i.

FU_SCENE	equ	$9ED6		; the scene's buffer (Falcon : the screen from line 24)
FU_FIXED	equ	$9D06		; fixed stars (x, y, image : 6 bytes)
FU_MOVING	equ	$9C86		; moving stars (x, y, dx, image : 8 bytes)

	section	text

; d0.w = p (1 : the player, 0 : a wingman) : until the first eulogy (0x3a385) : 7732 = 1, 23B9 = 0
; ("THE END" hidden), player : 9D60 = file 9 block 1 (letters) ; scene (0x542b), coffin (9AA8, 9AAA :
; 0xB4, 0x46, scale 0x7000 / [9AB2] : 0x70), bay (9A8C, 9A8E) = (0, 0), images 7 and 6 at (0x1E,
; 0), volleys (9B0C = 0x10, 7 lines erased), guard of honour (9AB6 = 2, 9AB0 = 4) ; subtitles
; (0x54aa), scenery of series 0 (0x3eeda), BRIEFING.VGA block 9 in [9AE0] ; scene filled (2E25),
; star field (16 moving to the left) ; eulogies : db_m = the first, fu_m2 = the second ; [9770]
; = 3 (close-ups on 2E25). (Music : no effect here.)
fu_start:
	ENTER
	move.w	d0,fu_p
	tst.w	$9d90(a5)
	bne	.nm
	move.w	#1,$7732(a5)
	SND	$7eeb,#$20,#1,#0	; the music of the funeral (after the current piece)
	moveq	#0,d1			; eulogies : lists 8 i (player : 1 + [239D + 2 [C256]], then 0 ;
	moveq	#6,d4			;  wingman : 6, then 5)
	moveq	#5,d5
	tst.w	d0
	beq.s	.l
	move.b	$c256(a5),d0
	ext.w	d0
	add.w	d0,d0
	move.w	$239d(a5,d0.w),d4
	addq.w	#1,d4
	moveq	#0,d5
.l:	moveq	#0,d0
	move.w	d4,d1
	move.l	data_mission+28,d2
	bsr	br_mission
	move.l	a0,db_m
	moveq	#0,d0
	move.w	d5,d1
	move.l	data_mission+28,d2
	bsr	br_mission
	move.l	a0,fu_m2
	clr.w	$23b9(a5)
	tst.w	fu_p
	beq.s	.s
	handle	#9,#1,d1
	move.l	d1,$9d60(a5)
.s:	bsr	db_542b
	lea	.init(pc),a0
	moveq	#10-1,d0
.i:	moveq	#0,d1
	move.w	(a0)+,d1
	move.w	(a0)+,(a5,d1.l)
	dbra	d0,.i
	lea	$9af0(a5),a0
	moveq	#7-1,d0
.t:	clr.w	(a0)
	addq.l	#4,a0
	dbra	d0,.t
	bsr	F_54aa
	moveq	#0,d0
	bsr	f_3eeda
	handle	#4,#9,d1
	move.l	d1,$9ae0(a5)
	move.w	#FU_SCENE,d0
	move.b	$2e25(a5),d1
	bsr	m_fill
	move.w	#FU_SCENE,d0
	moveq	#-1,d1
	moveq	#$10,d2
	bsr	fu_stars_init
	move.w	#3,$9770(a5)
	moveq	#0,d0
	LEAVE
.nm:	DATAERR	202			; (file of the eulogies [1E6A + 2 [9D90]] : another campaign)
.init:	dc.w	$9aa8,$b4,$9aaa,$46,$9a8e,0,$9a8c,0,$9b16,$1e,$9b18,0,$9ab2,$70,$9b0c,$10
	dc.w	$9ab6,2,$9ab0,4

; 0x34b2e after the replies : subtitle erased (A98E filled with 2E16), face and eyes released
; (0x34af1 : 9890, 9888) ; text context of the scenes (A82A).
fu_eulogy_end:
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	clr.l	$9890(a5)
	clr.l	$9888(a5)
	move.w	#$a82a,TX_CTX(a5)
	rts

; After the first eulogy (fu_eulogy_end first) : scene (2E25) and subtitle (2E16) erased ; 10
; images ; "Company...", 15 images ; "Atten-SHUN!" (sound at the first of the 10 images) ; guard of honour
; at attention (9AB6 = 3), 10 images ; "Prepare arms!", 10 images ; arms presented (9AB0 = 5 ;
; sound), 10 images. Then the second eulogy ready (db_m, [9770] = 3).
fu_ceremony:
	ENTER
	bsr	fu_eulogy_end
	move.w	#FU_SCENE,d0
	move.b	$2e25(a5),d1
	bsr	m_fill
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	moveq	#$a,d0
	bsr	fu_images
	tst.b	fu_esc
	bne	.x
	move.w	#$2475,d0		; "%X%Y%FCompany...%P" (colour 2E18)
	moveq	#1,d1
	bsr	fu_text
	moveq	#$f,d0
	bsr	fu_images
	tst.b	fu_esc
	bne	.x
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$2488,d0		; "%X%YAtten-SHUN!%P"
	moveq	#0,d1
	bsr	fu_text
	moveq	#$a,d0
	move.w	#$636,d1		; ("Atten-SHUN!")
	bsr	fu_images_sound
	tst.b	fu_esc
	bne	.x
	move.w	#3,$9ab6(a5)
	moveq	#$a,d0
	bsr	fu_images
	tst.b	fu_esc
	bne	.x
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$249a,d0		; "%X%YPrepare arms!%P"
	moveq	#0,d1
	bsr	fu_text
	moveq	#$a,d0
	bsr	fu_images
	tst.b	fu_esc
	bne	.x
	move.w	#5,$9ab0(a5)
	moveq	#$a,d0
	move.w	#$60e,d1
	bsr	fu_images_sound
	tst.b	fu_esc
	bne	.x
	move.l	fu_m2,db_m
	move.w	#3,$9770(a5)
.x:	moveq	#0,d0
	LEAVE

; After the second eulogy (fu_eulogy_end first) : scene erased (2E25) ; three volleys (q) : "Fire!"
; (colour 2E18), 10 images, subtitle erased ; 7 lines (table 2383 + bay, scale 0x10 : 9B0C + 1
; at each image), 24 images ; the coffin advances from the second (fu_advance). Then it
; moves away until the 160th image (772C = 0) or the end of the music (with a player : sound.i) ; player : "THE END" from the 110th (23B9). End : letters released (player), scenery
; released (0x3ef82), scene released (0x5490), fade to colour 2E16, screen filled, palette restored.
fu_volleys:
	ENTER
	bsr	fu_eulogy_end
	move.w	#FU_SCENE,d0
	move.b	$2e25(a5),d1
	bsr	m_fill
	moveq	#0,d4			; q
.q:	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$24ae,d0		; "%X%Y%FFire!%P"
	moveq	#1,d1
	bsr	fu_text
	cmp.w	#1,d4
	bne.s	.q1
	SFX	#$606,#0,#$7f,#$64,#2,#$a
.q1:	move.w	#1,$b0(a5)
	moveq	#$a-1,d5
.a:	bsr	fu_image_cine
	tst.b	fu_esc
	bne	.f4
	move.w	d4,d0
	bsr	fu_advance
	dbra	d5,.a
	move.w	#$a98e,d0
	move.b	$2e16(a5),d1
	bsr	m_fill
	move.w	#$10,$9b0c(a5)
	lea	$9af0(a5),a0		; lines : table 2383 + bay
	moveq	#0,d0
.t:	move.w	$2383(a5,d0.w),d1
	add.w	$9a8c(a5),d1
	move.w	d1,(a0)+
	move.w	$2385(a5,d0.w),d1
	add.w	$9a8e(a5),d1
	move.w	d1,(a0)+
	addq.w	#4,d0
	cmp.w	#7*4,d0
	blt.s	.t
	SFX	#$5fe,#0,#$7f,#$64,#1,#$a
	move.w	#1,$b0(a5)
	moveq	#$18-1,d5
.b:	bsr	fu_image_cine
	tst.b	fu_esc
	bne	.f4
	move.w	d4,d0
	bsr	fu_advance
	addq.w	#1,$9b0c(a5)
	dbra	d5,.b
	addq.w	#1,d4
	cmp.w	#3,d4
	blt	.q
	moveq	#0,d4			; si
	move.w	#1,$b0(a5)
	SND	$c942,#0,#0		; (nothing after the piece)
.f:	bsr	fu_image_cine
	tst.b	fu_esc
	bne	.f4
	moveq	#1,d0			; (the bay and images 7 and 6 follow with no condition)
	bsr	fu_advance
	cmp.w	#$a0,$9aa8(a5)
	blt.s	.f1
	addq.w	#1,$9a8c(a5)
	addq.w	#2,$9b16(a5)
.f1:	addq.w	#1,$9b0c(a5)
	addq.w	#1,d4
	cmp.w	#$6e,d4
	bne.s	.f2
	tst.w	fu_p
	beq.s	.f2
	move.w	#1,$23b9(a5)
.f2:	move.w	$772c(a5),d0
	beq.s	.f3
	tst.w	$652(a5)
	beq.s	.f3
	cmp.w	#3,d0
	beq.s	.f3
	move.l	#$7f2e,d0		; with music : until its end
	bsr	call_snd
	tst.w	d0
	beq	.f
	bra.s	.f4
.f3:	cmp.w	#$a0,d4
	ble	.f
.f4:	bsr	fu_end
	moveq	#0,d0
	LEAVE

; End of the funeral (0x3a9c3 ; also reached by Esc) : letters released (player), scenery released
; (0x3ef82), scene released (0x5490), fade to colour 2E16, screen filled, palette restored ; 7732 = 0,
; the music stopped.
fu_end:
	ENTER
	tst.w	fu_p
	beq.s	.r
	clr.l	$9d60(a5)		; (0x70c4)
.r:	clr.l	$9f46(a5)		; scenery released (0x3ef82 : 0x70c4, objects 2E08)
	moveq	#0,d4
.d:	move.w	d4,d0
	add.w	d0,d0
	move.w	$2e08(a5,d0.w),d5
	cmp.w	#-1,d5
	beq.s	.d1
	move.w	#-1,$2e08(a5,d0.w)
	OLS	$c754,d5,#0,d0		; (0x3eeb7 : image released, end of the object)
	move.w	d5,d0
	bsr	F_286e6
.d1:	addq.w	#1,d4
	cmp.w	#4,d4
	blt.s	.d
	clr.w	$9ed6(a5)		; scene released, the whole screen's clip (0x5490)
	clr.w	$9ea8(a5)
	move.w	#$c7,$9eac(a5)
	bsr	ej_fade
	clr.w	$7732(a5)
	SND	$7f11			; the music stopped
	moveq	#0,d0
	LEAVE

; d0.w = q : the coffin moves away (q > 0) : 9AA8 - 1, 9AAA - 1 if 9AA8 is even, scale 9AB2 + 1 ;
; past x 0xA0 : the bay (9A8C + 1) and images 7 and 6 (9B16 + 2) follow.
fu_advance:
	tst.w	d0
	ble.s	.f
	subq.w	#1,$9aa8(a5)
	btst	#0,$9aa8+1(a5)
	bne.s	.i
	subq.w	#1,$9aaa(a5)
.i:	addq.w	#1,$9ab2(a5)
	cmp.w	#$a0,$9aa8(a5)
	bge.s	.f
	addq.w	#1,$9a8c(a5)
	addq.w	#2,$9b16(a5)
.f:	rts

; d0.w = n : B0 = 1, n calls of F_3a15e (images done shown).
fu_images:
	movem.l	d4,-(sp)
	move.w	d0,d4
	move.w	#1,$b0(a5)
	bra.s	.t
.l:	bsr	fu_image_cine
	tst.b	fu_esc
	bne.s	.x
.t:	dbra	d4,.l
.x:	movem.l	(sp)+,d4
	rts

; d0.w = n, d1.w = record : like fu_images, with a sound after the first (pan 0x64, id 1).
fu_images_sound:
	movem.l	d4-d5,-(sp)
	move.w	d0,d4
	moveq	#0,d5
	move.w	d1,d5
	move.w	#1,$b0(a5)
	bsr	fu_image_cine
	SFX	d5,#0,#$7f,#$64,#1,#$a
	subq.w	#1,d4
	bra.s	.t
.l:	bsr	fu_image_cine
	tst.b	fu_esc
	bne.s	.x
.t:	dbra	d4,.l
.x:	movem.l	(sp)+,d4-d5
	rts

; F_3a15e, image done shown (hook_image) ; Esc held : fu_esc.
fu_image_cine:
	bsr	F_3a15e
	tst.w	d0
	beq.s	.f
	bsr	m_image_cine
.f:	bsr	cine_esc
	beq.s	.r
	st	fu_esc
.r:	rts

; d0.w = format (DGROUP), d1.w = 1 : colour 2E18 as argument : 0x109b2 (x 0, y 160) in the
; context of the scenes' subtitles (A82A).
fu_text:
	lea	txt_args,a1
	clr.l	(a1)+
	move.l	#$a0,(a1)+
	tst.w	d1
	beq.s	.c
	moveq	#0,d1
	move.b	$2e18(a5),d1
	move.l	d1,(a1)+
.c:	bsr	ch_ds
	bra	txt_buffer

; --- image of the ceremony (0x3a15e) -----------------------------------------------------------------
; If the counter B0 reaches 0 (B2 steps of B2) : stars, bay (image 0 at (9A8C, 9A8E)), coffin
; (8, at scale 0x7000 / [9AB2], at (9AA8, 9AAA)), guard of honour (1, [9AB6], [9AB0]), volleys (7
; lines : image 9 at scale 0x1000 / [9B0C] at 9AF0 + 4 i, - 6 per image, over above the
; scene), images 7 and 6 at (9B16, 9B18) and (9B16 + 0xB4, 9B18), "THE END" (23B9) -> d0 = 1 if an
; image is done.
F_3a15e:
	subq.w	#1,$b0(a5)
	cmp.w	#1,$b0(a5)
	bge	.r
	ENTER
	move.w	$b2(a5),$b0(a5)
	bsr	fu_stars
	move.w	$9ab2(a5),d1
	move.l	#$7000,d0
	divs.w	d1,d0
	move.w	d0,$9ab4(a5)
	moveq	#0,d3
	bsr	.baie
	move.w	$9aa8(a5),d0
	move.w	$9aaa(a5),d1
	moveq	#8,d3
	move.w	$9ab4(a5),d4
	bsr	.su
	moveq	#1,d3
	bsr	.baie
	move.w	$9ab6(a5),d3
	bsr	.baie
	move.w	$9ab0(a5),d3
	bsr	.baie
	move.w	$9b0c(a5),d1
	move.l	#$1000,d0
	divs.w	d1,d0
	move.w	d0,$9b0e(a5)
	lea	$9af0(a5),a2
	moveq	#7-1,d5
.s:	tst.w	(a2)
	beq.s	.s1
	move.w	(a2),d0
	move.w	2(a2),d1
	moveq	#9,d3
	move.w	$9b0e(a5),d4
	bsr	.su
	subq.w	#6,(a2)
	subq.w	#6,2(a2)
	move.w	2(a2),d0
	cmp.w	$9edc(a5),d0
	bge.s	.s1
	clr.w	(a2)
.s1:	addq.l	#4,a2
	dbra	d5,.s
	move.w	$9b16(a5),d0
	move.w	$9b18(a5),d1
	move.l	$9ae0(a5),d2
	moveq	#7,d3
	bsr	db_image
	move.w	$9b16(a5),d0
	add.w	#$b4,d0
	move.w	$9b18(a5),d1
	move.l	$9ae0(a5),d2
	moveq	#6,d3
	bsr	db_image
	tst.w	$23b9(a5)
	beq.s	.e
	move.w	#$2462,d0		; "THE END" (0x3e665)
	bsr	ch_ds
	move.w	#FU_SCENE,d1
	bsr	ej_text
.e:	moveq	#1,d0
	LEAVE
.r:	moveq	#0,d0
	rts
.baie:	move.w	$9a8c(a5),d0		; image d3 of [9AE0] at (9A8C, 9A8E)
	move.w	$9a8e(a5),d1
	move.l	$9ae0(a5),d2
	bra	db_image
.su:	move.w	#FU_SCENE,p_desc	; image d3 of [9AE0] at (d0, d1) at scale d4 (0x7a8a)
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	$9ae0(a5),p_img
	move.w	d3,p_idx
	clr.w	p_angle
	move.w	d4,p_scl
	clr.w	p_flags
	bra	su_draw

; --- star field (0x3af36, 0x3b07b) --------------------------------------------------------------
; d0.w = descriptor, d1.w = direction (-1 : to the left), d2.w = n : 10 n / 16 fixed stars (images
; 0x20 to 0x25) and n moving ones (kind 0 to 15 : speed [24D2] x direction, image [24F2] + 0 to 3), at random
; within the clip (fixed : x and y from 0).
fu_stars_init:
	ENTER
	move.w	d0,$9d56(a5)
	move.w	d1,$2512(a5)
	moveq	#0,d1
	move.w	d0,d1
	lea	(a5,d1.l),a2		; descriptor
	move.w	8(a2),d6		; w
	sub.w	4(a2),d6
	move.w	$a(a2),d7		; h
	sub.w	6(a2),d7
	move.w	d2,d0
	muls.w	#10,d0
	divs.w	#16,d0
	move.w	d0,$9d44(a5)
	move.w	d2,d0
	lsl.w	#4,d0
	ext.l	d0
	divs.w	#16,d0
	move.w	d0,$9d42(a5)
	lea	FU_FIXED(a5),a3
	move.w	$9d44(a5),d5
	bra.s	.ft
.f:	move.w	d6,d0
	bsr	.h
	move.w	d0,(a3)+
	move.w	d7,d0
	bsr	.h
	move.w	d0,(a3)+
	moveq	#5,d0
	bsr	.h
	add.w	#$20,d0
	move.w	d0,(a3)+
.ft:	dbra	d5,.f
	lea	FU_MOVING(a5),a3
	move.w	$9d42(a5),d5
	bra.s	.mt
.m:	moveq	#$f,d0
	bsr	.h
	move.w	d0,d4			; k
	add.w	d4,d4
	move.w	d6,d0
	bsr	.h
	add.w	4(a2),d0
	move.w	d0,(a3)+
	move.w	d7,d0
	bsr	.h
	add.w	6(a2),d0
	move.w	d0,(a3)+
	move.w	$24d2(a5,d4.w),d0
	muls.w	$2512(a5),d0
	move.w	d0,(a3)+
	moveq	#3,d0
	bsr	.h
	add.w	$24f2(a5,d4.w),d0
	move.w	d0,(a3)+
.mt:	dbra	d5,.m
	LEAVE
.h:	moveq	#0,d1			; d0.w = a -> d0.w = random between a and 0 (0xae23)
	bra	F_ae23

; 0x3b07b : clip filled (2E25), fixed stars, then the moving ones (moved ; next image among
; 4 ; out on one side : a new kind, on the other side).
fu_stars:
	ENTER
	moveq	#0,d0
	move.w	$9d56(a5),d0
	lea	(a5,d0.l),a2		; descriptor
	move.w	$a(a2),d7		; h
	sub.w	6(a2),d7
	move.b	$2e25(a5),d1
	bsr	m_fill
	lea	FU_FIXED(a5),a3
	move.w	$9d44(a5),d5
	bra.s	.ft
.f:	move.w	(a3)+,d0
	move.w	(a3)+,d1
	move.w	(a3)+,d3
	bsr	.img
.ft:	dbra	d5,.f
	lea	FU_MOVING(a5),a3
	move.w	$9d42(a5),d5
	bra	.mt
.m:	move.w	(a3),d0
	move.w	2(a3),d1
	move.w	6(a3),d3
	bsr	.img
	move.w	4(a3),d0
	add.w	d0,(a3)
	move.w	6(a3),d0		; image : (i & 0xFC) + (i + 1) % 4 (signed remainder)
	move.w	d0,d1
	and.w	#$fc,d1
	addq.w	#1,d0
	ext.l	d0
	divs.w	#4,d0
	swap	d0
	add.w	d1,d0
	move.w	d0,6(a3)
	tst.w	$2512(a5)
	bpl.s	.d
	move.w	(a3),d0			; to the left : out on the left -> on the right
	cmp.w	4(a2),d0
	bge.s	.s
	bsr	.sorte
	move.w	d4,d0
	bsr	.h
	neg.w	d0
	add.w	8(a2),d0
	move.w	d0,(a3)
	bsr	.y
	move.w	d4,d0
	neg.w	d0
	move.w	d0,4(a3)
	bra.s	.i
.d:	move.w	(a3),d0			; to the right : out on the right -> on the left
	cmp.w	8(a2),d0
	ble.s	.s
	bsr	.sorte
	move.w	d4,4(a3)
	move.w	d4,d0
	bsr	.h
	add.w	4(a2),d0
	move.w	d0,(a3)
	bsr	.y
.i:	moveq	#3,d0
	bsr	.h
	add.w	$24f2(a5,d6.w),d0
	move.w	d0,6(a3)
.s:	addq.l	#8,a3
.mt:	dbra	d5,.m
	LEAVE
.sorte:	moveq	#$f,d0			; k (d6 = 2 k), speed (d4)
	bsr	.h
	move.w	d0,d6
	add.w	d6,d6
	move.w	$24d2(a5,d6.w),d4
	rts
.y:	move.w	d7,d0
	bsr	.h
	add.w	6(a2),d0
	move.w	d0,2(a3)
	rts
.h:	moveq	#0,d1
	bra	F_ae23
.img:	move.w	$9d56(a5),p_desc	; image d3 of [9F46] at (d0, d1)
	clr.w	p_dclip
	move.w	d0,p_x
	move.w	d1,p_y
	move.l	$9f46(a5),p_img
	move.w	d3,p_idx
	bra	tm_image

	section	bss
fu_p:		ds.w	1		; 1 : the player's funeral, 0 : a wingman's
fu_esc:		ds.b	1		; Esc : to the end (the original's 0268:0023)
	even
fu_m2:		ds.l	1		; next eulogy (replies, like db_m)
	section	text
