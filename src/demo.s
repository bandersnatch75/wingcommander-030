; demo.s - squelette d'un programme du portage (atari-port-kit) : a garder comme modele, puis
; a remplacer par le jeu.
;
; Montre les regles du framework (FRAMEWORK.md) :
; - logique a 50 Hz fixe : un tick par tick de 50 Hz ecoule (horloge50, 4 au plus), quel que
;   soit le nombre d'images affichees (RGB 50 Hz, VGA 60 Hz, TT, CT60) ;
; - rendu separe : la logique produit un etat (carre_x, carre_y, carre_coul), le rendu le
;   dessine dans l'ecran cache, puis show_screen (Falcon, VGA, TT, memoire rapide) ;
; - donnees generees par Python (tools-py/make_demo.py), compressees (DEMO.DAT, lzb.i),
;   constantes partagees dans build/data/demo.i ;
; - variantes de test par -D : AUTOTEST (joystick simule : captures sans intervention),
;   FIGE=n (un tick par image, puis l'image n reste : captures comparables au pixel pres).
;
; Commandes : joystick, joypad ou fleches = deplacer le carre ; feu / Espace = couleur ;
; Echap = quitter.

VSETMODE_MODE	equ	$23		; BPS8 (3) | PAL (32) : 320x200, 256 couleurs
SCR_SIZE	equ	320*200

	include	"falcon.i"
	include	"ikbd.i"
	include	"lzb.i"
	include	"demo.i"		; (genere : DEMO_TAILLE, DEMO_PAL, DEMO_FOND...)

SQUARE		equ	32		; cote du carre (px)
MAX_TICKS	equ	4		; ticks rattrapes au plus par image

main:
	bsr	install_ikbd
	move.l	palette_addr,a0		; sauver la palette du systeme (rendue en sortie)
	lea	pal_saved,a1
	move.w	#255,d0
.ps:	move.l	(a0)+,(a1)+
	dbra	d0,.ps
	move.l	a6,screen_front		; deux ecrans : a6 (falcon.i) et un second, avec la meme
	move.l	#SCR_SIZE,d0		;  marge VGA (image centree) ; TT : en memoire rapide
	move.l	vga_margin,d1
	bsr	alloc_margin_tt
	beq	.memoire
	move.l	d0,screen_back
	move.w	#3,-(sp)		; tampon des donnees : Mxalloc(taille, 3) = n'importe
	move.l	#DEMO_SIZE,-(sp)	;  quelle memoire (memoire rapide si possible)
	move.w	#$44,-(sp)
	trap	#1
	addq.l	#8,sp
	tst.l	d0
	beq	.memoire
	move.l	d0,tampon
	lea	name_demo,a0
	move.l	tampon,a1
	bsr	lzb_load
	bmi	.fichier
	bsr	vsync			; palette du programme
	move.l	tampon,a0
	add.l	#DEMO_PAL,a0
	move.l	palette_addr,a1
	move.w	#255,d0
.pp:	move.l	(a0)+,(a1)+
	dbra	d0,.pp

	move.w	#WIN_X0+(WIN_W-SQUARE)/2,square_x	; etat initial
	move.w	#(200-SQUARE)/2,square_y
	move.w	#DEMO_WHITE,square_col
	bsr	clock50
	move.l	d0,derniere

.boucle:
	ifd	FREEZE			; -DFIGE=n : un tick par image, puis l'image n reste
	addq.l	#1,images
	cmp.l	#FREEZE,images
	bls.s	.fg
.freeze:	bsr	vsync
	tst.b	keys+KEY_ESC
	beq.s	.freeze
	bra	.fin
.fg:	moveq	#1,d1
	else
	bsr	clock50		; ticks de 50 Hz ecoules depuis l'image precedente
	move.l	d0,d1
	sub.l	derniere,d1
	move.l	d0,derniere
	cmp.l	#MAX_TICKS,d1
	bls.s	.nt
	moveq	#MAX_TICKS,d1
.nt:
	endc
	subq.w	#1,d1
	bmi.s	.rendu
.tick:	bsr	logique
	dbra	d1,.tick
	tst.w	quitter
	bne.s	.fin
.rendu:	move.l	screen_back,a0	; rendu : l'etat, dans l'ecran cache
	bsr	dessiner
	move.l	screen_back,a0
	bsr	show_screen		; affiche a la prochaine VBL
	bsr	vsync
	move.l	screen_front,d0		; les deux ecrans echangent leur role
	move.l	screen_back,screen_front
	move.l	d0,screen_back
	bra	.boucle

.memoire:
	move.l	#msg_memory,exit_msg
	bra.s	.sortie
.fichier:
	move.l	#msg_file,exit_msg
	bra.s	.sortie
.fin:	lea	pal_saved,a0		; rendre la palette du systeme
	move.l	palette_addr,a1
	move.w	#255,d0
.pr:	move.l	(a0)+,(a1)+
	dbra	d0,.pr
.sortie:
	bsr	remove_ikbd
	rts

; Un tick de 50 Hz : commandes -> etat. Jamais de dessin ici.
logique:
	movem.l	d0-d2,-(sp)
	ifd	AUTOTEST		; joystick simule (scenario deterministe) : droite, arret,
	moveq	#0,d0			;  gauche avec le feu, bas, arret
	move.l	tick,d1
	cmp.l	#100,d1
	bhs.s	.a1
	bset	#JOY_RIGHT,d0
	bra.s	.cmd
.a1:	cmp.l	#150,d1
	blo.s	.cmd
	cmp.l	#250,d1
	bhs.s	.a2
	bset	#JOY_LEFT,d0
	bset	#JOY_FIRE,d0
	bra.s	.cmd
.a2:	cmp.l	#300,d1
	bhs.s	.cmd
	bset	#JOY_DOWN,d0
	else
	bsr	controls_read		; joystick, joypad, clavier, et les appuis brefs releves a chaque VBL
	endc
.cmd:	tst.b	keys+KEY_ESC
	beq.s	.e
	move.w	#1,quitter
.e:	move.w	square_x,d1		; 2 px par tick, dans la fenetre
	btst	#JOY_RIGHT,d0
	beq.s	.g
	addq.w	#2,d1
.g:	btst	#JOY_LEFT,d0
	beq.s	.xl
	subq.w	#2,d1
.xl:	cmp.w	#WIN_X0,d1
	bge.s	.x1
	move.w	#WIN_X0,d1
.x1:	cmp.w	#WIN_X0+WIN_W-SQUARE,d1
	ble.s	.x2
	move.w	#WIN_X0+WIN_W-SQUARE,d1
.x2:	move.w	d1,square_x
	move.w	square_y,d1
	btst	#JOY_DOWN,d0
	beq.s	.h
	addq.w	#2,d1
.h:	btst	#JOY_UP,d0
	beq.s	.yl
	subq.w	#2,d1
.yl:	tst.w	d1
	bge.s	.y1
	moveq	#0,d1
.y1:	cmp.w	#200-SQUARE,d1
	ble.s	.y2
	move.w	#200-SQUARE,d1
.y2:	move.w	d1,square_y
	btst	#JOY_FIRE,d0		; feu : couleur suivante tous les 5 ticks (1-199)
	beq.s	.f
	move.l	tick,d1
	divu	#5,d1
	swap	d1
	tst.w	d1
	bne.s	.f
	move.w	square_col,d1
	addq.w	#8,d1
	cmp.w	#200,d1
	blo.s	.c
	sub.w	#199,d1
.c:	move.w	d1,square_col
.f:	addq.l	#1,tick
	movem.l	(sp)+,d0-d2
	rts

; Rendu : a0 = ecran. Le fond est recopie en entier (simple ; un vrai moteur ne redessine que
; ce qui change : la memoire est le facteur limitant, voir FRAMEWORK.md), puis le carre.
dessiner:
	movem.l	d0-d7/a0-a4,-(sp)
	move.l	a0,a1
	move.l	tampon,a0
	add.l	#DEMO_BG,a0
	move.w	#SCR_SIZE/40-1,d0
.c:	movem.l	(a0)+,d1-d7/a2-a4
	movem.l	d1-d7/a2-a4,(a1)
	lea	40(a1),a1
	dbra	d0,.c
	movem.l	(sp),d0-d7/a0-a4
	move.w	square_x,d0
	move.w	square_y,d1
	move.w	#SQUARE,d2
	move.w	#SQUARE,d3
	move.w	square_col,d4
	bsr.s	rectangle
	movem.l	(sp)+,d0-d7/a0-a4
	rts

; Rectangle plein en 8 plans entrelaces (groupe de 16 px = 8 mots, plan 0 en premier), a un x
; quelconque : par groupe, masque des pixels couverts, puis chaque plan = (mot et non masque)
; ou (masque si le bit du plan est dans la couleur). a0 = ecran, d0.w = x, d1.w = y,
; d2.w = largeur, d3.w = hauteur, d4.w = couleur. Preserve les registres.
rectangle:
	movem.l	d0-d7/a0-a2,-(sp)
	mulu	#320,d1
	add.l	d1,a0			; a0 = ligne y
	move.w	d0,d5
	add.w	d2,d5
	subq.w	#1,d5			; d5 = dernier x
	move.w	d0,d6
	lsr.w	#4,d6			; d6 = groupe
.g:	move.w	d6,d7
	lsl.w	#4,d7			; d7 = x du groupe
	moveq	#-1,d1			; masque : pixels de max(x0, gx) a min(x1, gx + 15)
	move.w	d0,d2
	sub.w	d7,d2
	ble.s	.ga
	lsr.w	d2,d1
.ga:	move.w	d7,d2
	add.w	#15,d2
	sub.w	d5,d2
	ble.s	.gb
	lsr.w	d2,d1			; (bits bas mis a 0)
	lsl.w	d2,d1
.gb:	lea	rect_plans,a2		; mot de chaque plan : masque ou 0
	moveq	#0,d2
.p:	clr.w	(a2)
	btst	d2,d4
	beq.s	.p0
	move.w	d1,(a2)
.p0:	addq.l	#2,a2
	addq.w	#1,d2
	cmp.w	#8,d2
	bne.s	.p
	not.w	d1			; d1 = pixels gardes
	move.l	a0,a1
	add.w	d7,a1			; groupe : 16 octets
	move.w	d3,d2
	subq.w	#1,d2
.l:	lea	rect_plans,a2
	rept	8
	move.w	(a1),d7
	and.w	d1,d7
	or.w	(a2)+,d7
	move.w	d7,(a1)+
	endr
	lea	320-16(a1),a1
	dbra	d2,.l
	addq.w	#1,d6			; groupe suivant
	move.w	d6,d7
	lsl.w	#4,d7
	cmp.w	d5,d7
	bls	.g
	movem.l	(sp)+,d0-d7/a0-a2
	rts

	section	data
name_demo:	dc.b	"DEMO.DAT",0
msg_memory:	dc.b	"Memoire insuffisante",13,10,0
msg_file:	dc.b	"DEMO.DAT illisible (make, puis emu/hd/)",13,10,0
	even

	section	bss
screen_front:	ds.l	1		; affiche
screen_back:	ds.l	1		; en cours de dessin
tampon:		ds.l	1		; donnees (DEMO.DAT decompresse)
derniere:	ds.l	1		; horloge50 a l'image precedente
images:		ds.l	1		; (FIGE)
tick:		ds.l	1		; ticks de logique depuis le depart
quitter:	ds.w	1
square_x:	ds.w	1		; etat produit par la logique, lu par le rendu
square_y:	ds.w	1
square_col:	ds.w	1
rect_plans:	ds.w	8
pal_saved:	ds.l	256
