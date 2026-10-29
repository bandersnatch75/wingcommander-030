#!/usr/bin/env python3
# Briefing minimal d'une mission de la campagne : les replies de BRIEFING.000 en sub-titres, without
# les scenes (salle, plan, visages animes). Sous-title comme l'original (verifie au pixel near sur
# les 24 replies de la mission 1 : check_briefing.py) : font 0 de FONTS.FNT, paragraph centre
# en y = 160 sur toute la width, colour du parleur (table 2E34), codes remplaces (0x355e4).
# BRIEFING.000 : block 4 x series + number ; en head, 10 decalages (words longs) : replies et textes
# du briefing, du debriefing, puis des conversations du bar. Replique (13 raw) : scene (0 title,
# 1-5 salle, plan..., 20 commandant, 21 ailier, 29 player ; 254 : over), parleur (colour), ?, duration,
# decalages du name, du wctext, de la phonetique (motion des levres), de l'animation.
import struct
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import ia  # noqa: E402
import mission  # noqa: E402
import pilots as P  # noqa: E402
import wctext as T  # noqa: E402

FILE = "BRIEFING.000"
COLOURS = 0x2E34                # colour du parleur (words)
DIGITS = 0x9772                # wctext after les codes
LOCALS = 0xFC00                  # contexte (0x11) et descripteur (0x10) du sub-title (cockpit.LOCALS)
Y_SUBTITLE = 160
END = 254


BRIEFING, DEBRIEFING = 0, 2              # parties de BRIEFING.000 (replies ; textes : la suivante)


def replies(series, num, part=BRIEFING):
    """Repliques du briefing (ou du debriefing) de la mission : (scene, parleur, c, duration, wctext,
    phonetique, animation, condition)."""
    return replies_block(mission.block(FILE, 4 * series + num), 4 * part, 4 * part + 4)


def replies_block(b, orec, otxt):
    """Repliques d'un block de BRIEFING.000 : en head, aux decalages orec et otxt, ceux des replies
    et de leurs textes (words bas des words longs, comme 0x3a385)."""
    rec = struct.unpack_from("<H", b, orec)[0]
    txt = struct.unpack_from("<H", b, otxt)[0]

    def s(o):
        return b[txt + o:b.index(b"\0", txt + o)]
    out, k = [], rec
    while True:
        a, p, c, d, o1, o2, o3, o4 = struct.unpack_from("<BBBH4H", b, k)
        out.append((a, p, c, d, s(o2), s(o3), s(o4), s(o1)))
        if a == END:
            break
        k += 13
    return out


def scene_played(r, prev):
    """Scene de la reply r (0x34b2e) : au-dela de 0x3b (6 bits), step de preparation : celle de la
    precedente continue (255 : la rest d'un gros plan)."""
    return prev if r[0] & 0x3F > 0x3B else r[0] & 0x3F


# --- conditions des replies (0x3455c) ------------------------------------------------------------
def _state_wingman(m, p):
    """0x344c2 : ailier p (C260 + 2 p : mission de sa mort, 4 series + mission ; 0 vivant) : 3 vivant,
    1 mort pendant cette mission, 2 before ; plus tard : l'original rend ax tel quel (C255)."""
    v = m.w(0xC260 + 2 * p)
    if v == 0:
        return 3
    cur = ia.m16(m.b(0xC256) * 4 + m.b(0xC255))
    if cur == v:
        return 1
    return 2 if cur > v else m.b(0xC255)


def _all_objectives(m):                  # 0x34494 : objectifs 0 a BD18 - 1 every filled (0x227ac)
    return 1 if all(m.b(0xD25E + 0x19 * k) & 2 for k in range(m.b(0xBD18))) else 0


def condition(m, cond):
    """0x3455c : condition d'une reply (raw : operation, puis des nombres separes par des
    virgules, le last etant la reply aim) -> number de la reply aim (premiere operation
    vraie), ou None. Operations : 1 aller ; 2 / 3 C27E < / >= a ; 4 / 5 ailier p (0x344c2) != / == 3 ;
    6 / 7 victoires (9E12) nulles / non ; 8 / 9 victoires de l'ailier (9E16) ; 10 2FFA nul ; 11 / 12
    objectif k non rempli / rempli (0x227ac) ; 13 976E == 4 ; 14 976E < 3 ; 15 976E == 3 ; 16 2FFC !=
    1 ; 17 2FFE nul ; 18 2FFE == 1 et C27A == 1 ; 19 3000 != 1 ; 20-23 ship_class C242 != 0, 2, 3, 1 ; 24
    C242 != 1 et C242 < 3002 ; 25 C242 == 1 ou C242 >= 3002 ; 26 2FFE == 1 et C27A > 1 ; 27 / 28
    objectif k bit 2 (0x22766) / non ; 29 / 30 ailier == 2 / == 1 ; 31 / 32 flag 1 de C270 + p non /
    aye (0x44d10) ; 33 flags 2 et 1 non ; 34 flag 2 ; 35 points filled == possibles (0x402af,
    0x4026e) ; 36 < ; 37 / 38 every les objectifs / non (0x34494) ; other : rien."""
    i = 0

    def number():                        # 0x34518 : jusqu'a ',' ou ')' (atoi)
        nonlocal i
        j = i
        while cond[i] not in (0x2C, 0x29):
            i += 1
        t = cond[j:i].strip()
        i += 1
        try:
            return int(t)
        except ValueError:
            n = b""
            for ch in t:
                if not (48 <= ch <= 57 or (not n and ch in b"+-")):
                    break
                n += bytes([ch])
            return int(n) if n not in (b"", b"+", b"-") else 0
    while i < len(cond):
        op = cond[i]
        i += 1
        c = m.w(0xC242)
        if op == 1:
            return number()
        if op in (2, 3, 4, 5, 11, 12, 27, 28, 29, 30, 31, 32, 33, 34):
            a = number()
            n = number()
            if op == 2:
                true = m.w(0xC27E) < a
            elif op == 3:
                true = m.w(0xC27E) >= a
            elif op == 4:
                true = _state_wingman(m, a) != 3
            elif op == 5:
                true = _state_wingman(m, a) == 3
            elif op == 11:
                true = not m.b(0xD25E + 0x19 * a) & 2
            elif op == 12:
                true = bool(m.b(0xD25E + 0x19 * a) & 2)
            elif op == 27:
                true = bool(m.b(0xD25E + 0x19 * a) & 4)
            elif op == 28:
                true = not m.b(0xD25E + 0x19 * a) & 4
            elif op == 29:
                true = _state_wingman(m, a) == 2
            elif op == 30:
                true = _state_wingman(m, a) == 1
            else:
                f = m.d[(0xC270 + a) & 0xFFFF]
                if op == 31:
                    true = f & 1 == 0
                elif op == 32:
                    true = f & 1 != 0
                elif op == 33:
                    true = f & 2 == 0 and f & 1 == 0
                else:
                    true = f & 2 != 0
        elif 6 <= op <= 38 and op not in (27, 28):
            n = number()
            true = {6: m.w(0x9E12) == 0, 7: m.w(0x9E12) != 0, 8: m.w(0x9E16) == 0, 9: m.w(0x9E16) != 0,
                    10: m.w(0x2FFA) == 0, 13: m.w(0x976E) == 4, 14: m.w(0x976E) < 3, 15: m.w(0x976E) == 3,
                    16: m.w(0x2FFC) != 1, 17: m.w(0x2FFE) == 0,
                    18: m.w(0x2FFE) == 1 and m.w(0xC27A) == 1, 19: m.w(0x3000) != 1, 20: c != 0, 21: c != 2,
                    22: c != 3, 23: c != 1, 24: c != 1 and c < m.w(0x3002),
                    25: c == 1 or c >= m.w(0x3002), 26: m.w(0x2FFE) == 1 and m.w(0xC27A) > 1,
                    35: _points(m, True) == _points(m, False), 36: _points(m, True) < _points(m, False),
                    37: _all_objectives(m) != 0, 38: _all_objectives(m) == 0}.get(op)
            if true is None:             # (operations without effet : seul le number est lu)
                continue
        else:
            continue
        if true:
            return n
    return None


def _points(m, filled):
    return mission.F_402af(m) if filled else mission.F_4026e(m)


def cont(m, reps):
    """Repliques jouees (0x34b2e : conditions evaluees before chaque reply, skip without la play) :
    numeros inside l'order, jusqu'a la over (254)."""
    k, out = 0, []
    while reps[k][0] != END:
        if reps[k][7]:
            n = condition(m, reps[k][7])
            if n is not None and n != k:
                k = n
                continue
        out.append(k)
        k += 1
    return out


def _strcat(m, t):
    n = len(T.string_near(m, DIGITS))
    m.d[DIGITS + n:DIGITS + n + len(t) + 1] = t + b"\0"


def _dec(v, width=0):
    return b"%0*d" % (width, v) if width else b"%d" % v


def F_355e4(m, src):
    """Texte src (raw) avec ses codes remplaces inside DIGITS : $C callsign du player ([C240] +
    0xE), $N / $P sound name, $R sound grade (17BE ; '.' double evite), $S name de la series (9574), $T heure
    ([9556] : raw heure, minutes : %02d:%02d), $D date ([9558] : jour, annee : %03d.%03d de l'annee
    puis du jour), $E (12E8, 12E6), $K / $L (9E12, 9E16 : %d) ; A, W : outside model ; other : rien."""
    m.d[DIGITS] = 0
    p = m.w(0xC240) & 0xFFFF
    i = 0
    while True:
        q = src.find(b"$", i)
        if q < 0:
            break
        _strcat(m, src[i:q])
        c = src[q + 1] if q + 1 < len(src) else 0
        i = q + 2
        if c == 0x43:
            _strcat(m, T.string_near(m, p + 0xE))
        elif c in (0x4E, 0x50):
            _strcat(m, T.string_near(m, p))
        elif c == 0x52:
            _strcat(m, T.string_near(m, m.w(0x17BE + 2 * m.w(p + 0x1E))))
            n = len(T.string_near(m, DIGITS))
            if m.d[DIGITS + n - 1] == 0x2E and i < len(src) and src[i] == 0x2E:
                m.d[DIGITS + n - 1] = 0
        elif c == 0x53:
            _strcat(m, T.string_near(m, 0x9574))
        elif c == 0x54:
            a = m.w(0x9556) & 0xFFFF
            _strcat(m, _dec(m.b(a), 2) + b":" + _dec(m.b(a + 1), 2))
        elif c == 0x44:
            a = m.w(0x9558) & 0xFFFF
            _strcat(m, _dec(m.w(a + 2), 3) + b"." + _dec(m.w(a), 3))
        elif c == 0x45:
            _strcat(m, _dec(m.w(0x12E8), 3) + b"." + _dec(m.w(0x12E6), 3))
        elif c == 0x4B:
            _strcat(m, _dec(m.w(0x9E12)))
        elif c == 0x4C:
            _strcat(m, _dec(m.w(0x9E16)))
        elif c in (0x41, 0x57):
            raise ia.NonModelise("code $%c du briefing (0x355e4)" % c)
    _strcat(m, src[i:])
    return DIGITS


SCENE = 0x9ED6                   # descripteur du buffer de la scene
TABLE_SCENE = 0x830C + 2 * 24    # (Falcon : lines 24 a 151 de l'scrn, TABLE_VGA de world.py)


def begin(m):
    """Ecran efface (noir) before la premiere reply ; sur le Falcon, buffer de la scene = l'scrn a
    partir de la line 24 (l'original : buffer outside scrn recopie en y = 24) ; images de la salle."""
    P.tm_fill(m, 0x9EA2, 0)
    for k, v in enumerate((0xA000, TABLE_SCENE, 0, 0, 319, 127, 0, 0xA000)):
        m.sw(SCENE + 2 * k, v)
    load_images(m)


def subtitle(m, r):
    """Replique r : zone du sub-title (y 160 a 199) effacee, wctext centre (font 0, colour du
    parleur [2E34 + 2 p]). Contexte et descripteur inside LOCALS (copies de 9EE6 et de l'scrn 9EA2) ;
    font 0 chargee une fois, gardee en 9EB4 (comme 0x74e5)."""
    c, desc = LOCALS, LOCALS + 0x12
    m.d[desc:desc + 0x10] = bytes(m.d[0x9EA2:0x9EB2])
    for k, v in enumerate((0, Y_SUBTITLE, 319, 199)):
        m.sw(desc + 4 + 2 * k, v)
    P.tm_fill(m, desc, 0)
    m.d[c:c + 0x11] = bytes(m.d[0x9EE6:0x9EE6 + 0x11])
    m.sw(c, desc)
    if m.l(0x9EB4) == 0:
        m.sl(0x9EB4, m.boundary(0x72DB, 0, 0, 0))
    m.sl(c + 6, m.l(0x9EB4))
    m.sb(c + 0xA, m.w(0x9886) if r[1] == 0xFF else m.w(COLOURS + 2 * r[1]))   # (0xff : le precedent)
    F_355e4(m, r[4])
    T.F_7597(m, c, 0, Y_SUBTITLE, DIGITS, 2)


# --- scenes (premiere image de chacune ; animations : play, plus bas) ----------------------------
# Tampon de la scene : descripteur (320 x 128 ; l'original : 9ED6, outside scrn, recopie en y = 24) ;
# images : [988C] BRIEFING.VGA block 0 (bgs), [975A] block 1 (scrn wall), [975E] block 3 (gestes du
# commandant), [987E] block 4 (body du public), [9872] block 5 (tetes), [9888] block 2 (commandant
# ahead l'scrn) ; fname 4 = BRIEFING.VGA.
# Public : 8 fiches de 16 raw en 136E (x, y du body, x, y de la head, scale, presence 1378,
# image de la head 1379, number d'images 137A, table des images par trame [137B]) ; par trame f :
# angle de la head 14E8 + 0x18 p + 2 f, decalages 1428 / 1488 + 0xC p + f (raw).
FILE_BRIEFING = 4
FILE_COCKPIT = 8                 # COCKPIT.VGA (block 2 : frame du plan de navigation)
IMAGES = ((0x988C, 0), (0x975A, 1), (0x975E, 3), (0x987E, 4), (0x9872, 5))
AUDIENCE = IMAGES[3:]              # (body et tetes : rendus par les scenes du commandant)


def load_images(m):
    """Images de la salle (0x33310 : begin du briefing ; 0x10:0x23b = chargement d'un block)."""
    for a, block in IMAGES:
        if m.l(a) == 0:
            m.sl(a, m.boundary(0x72DB, FILE_BRIEFING, block, 0))


def F_35151(m, D, p, f, v):
    """Pilot p du public, trame f : head (SUPERTM, image [1379] (+ v si v < [137A]), angle, scale
    [1376]) puis body (image f, without angle) ; rien si absent (1378 = 0)."""
    a = 0x136E + 16 * p
    if m.b(a + 0xA) == 0:
        return
    di = m.b(a + 0xB)
    if m.b(a + 0xC) > v:
        di += v
    scl = m.w(a + 8)
    angle = m.w(0x14E8 + 0x18 * p + 2 * f)
    x = ia.m16(m.w(a + 4) + m.b(0x1428 + 0xC * p + f))
    y = ia.m16(m.w(a + 6) + m.b(0x1488 + 0xC * p + f))
    P.su_draw(m, D, x, y, m.l(0x9872), di, angle, scl, 0)
    P.su_draw(m, D, m.w(a), ia.m16(m.w(a + 2) + 0xA), m.l(0x987E), f, 0, scl, 0)


def _room(m, D, wall, v):
    for a, block in AUDIENCE:                   # (public render par une scene du commandant : recharge)
        if m.l(a) == 0:
            m.sl(a, m.boundary(0x72DB, FILE_BRIEFING, block, 0))
    P.tm_image(m, D, 0, 0, m.l(0x988C), 0)
    P.tm_image(m, D, 0xF1, 0x3C, m.l(0x975A), wall)
    P.tm_image(m, D, 0xF1, 0x40, m.l(0x975A), 0x16)
    for p in range(8):
        F_35151(m, D, p, 0, v(p))


def _commander(m, D, image):
    """Commandant ahead l'scrn (block 2 de BRIEFING.VGA, loaded pour la scene) : bgs 1 et 2 (x -0x60
    et 0xE0), commandant en (0xF0, 0x7F), bg 3 en (0xFC, 0x7F)."""
    for a in (0x9888, 0x987E, 0x9872):           # (images rendues : 0x10:0x24)
        if m.l(a):
            m.boundary(0x70C4, a, 0)
            m.sl(a, 0)
    m.sl(0x9888, m.boundary(0x72DB, FILE_BRIEFING, 2, 0))
    P.tm_image(m, D, -0x60, 0, m.l(0x988C), 1)
    P.tm_image(m, D, 0xE0, 0, m.l(0x988C), 2)
    P.tm_image(m, D, 0xF0, 0x7F, m.l(0x9888), image)
    P.tm_image(m, D, 0xFC, 0x7F, m.l(0x988C), 3)


FILE_FACES = 6                         # TALKING.VGA
# 0x357c2 : bg des gros plans selon [1659] (0 -> 4, 1 -> 5... ; -1 (5-7, au-dela de 13) : rempli de
# 2E16 ; 2, 8 : effet de zoom (0x4c0:0x2a), outside model)
BGS_FACE = {0: 4, 1: 5, 3: 1, 4: 2, 5: -1, 6: -1, 7: -1, 9: 2, 10: 0, 11: 1, 12: 0, 13: 1}


def _face(m, D, si):
    """Gros plan du parleur si (scene 20 + si : 0x357c2 puis 0x35b0c(-1, -1)) : bg [165D] (image de
    [988C]), visage (TALKING.VGA block si, image 0) ; eyes et mouth (positions 12EA + 8 si) : par
    l'animation, step sur la premiere image ; before-plans [9AE0] (1659 = 5 : image 10 ; 6 : 10 et 11)."""
    c = m.w(0x1659)
    if c in (2, 8):                      # stars behind the character (the bar : 0x34b2e mode 2)
        import funeral
        m.sw(0x165D, c // 8)             # (2 : background 0, stars in the scene cut at y 0x4C ; 8 :
        m.display(0x3EEDA, 0)          #  background 1, stars in the whole scene)
        if c == 2:
            m.d[0x9D46:0x9D56] = m.d[D:D + 0x10]
            m.sw(0x9D50, 0x4C)
        funeral.stars_init(m, 0x9D46 if c == 2 else D, -1, 0x10)
        m.sw(0x165F, 1)
    else:
        m.sw(0x165D, BGS_FACE.get(c, -1))
    if m.w(0x165B) != si and m.l(0x9888):
        m.boundary(0x70C4, 0x9888, 0)
        m.sl(0x9888, 0)
    if m.l(0x9888) == 0:
        m.sl(0x9888, m.boundary(0x72DB, FILE_FACES, si, 0))
    m.sw(0x165B, si)
    if m.l(0x9890) == 0:
        m.sl(0x9890, m.boundary(0x72DB, FILE_FACES, 0xB, 0))
    for k, a in enumerate((0x98A4, 0x98A6, 0x98A0, 0x98A2)):
        m.sw(a, m.w(0x12EA + 8 * si + 2 * k))
    _face_image(m, D, -1, -1)


def _face_image(m, D, mouth, eyes):
    """0x35b0c : image d'un gros plan : bg (selon [9770] et [165D]), visage [9888] image 0, eyes
    (image eyes + 0xB en (98A4, 98A6)) et mouth (image mouth + 1 en (98A0, 98A2)) si > -1,
    before-plans [9AE0] (1659 = 5 : image 10 ; 6 : 10 et 11)."""
    c = m.w(0x1659)
    if m.w(0x165F) == 1:                 # (stars : 0x3b07b)
        import funeral
        funeral.stars(m)
    t = m.w(0x9770)
    if t == 3:
        P.tm_fill(m, D, m.b(0x2E25) & 0xFF)
    elif not 0 <= t <= 5:
        P.tm_fill(m, D, m.b(0x2E16) & 0xFF)
    elif m.w(0x165D) != -1:
        P.tm_image(m, D, 0, 0, m.l(0x988C), m.w(0x165D))
    else:
        P.tm_fill(m, D, m.b(0x2E16) & 0xFF)
    P.tm_image(m, D, 0, 0, m.l(0x9888), 0)
    if eyes > -1:
        P.tm_image(m, D, m.w(0x98A4), m.w(0x98A6), m.l(0x9888), eyes + 0xB)
    if mouth > -1:
        P.tm_image(m, D, m.w(0x98A0), m.w(0x98A2), m.l(0x9888), mouth + 1)
    if m.w(0x1661):                      # accessory (scene + 0x40) : [9890] image max(speaker, 1)
        P.tm_image(m, D, 0, 0, m.l(0x9890), max(m.w(0x165B), 1))
    if c in (5, 6):
        if c == 6:
            P.tm_image(m, D, 0, 0, m.l(0x9AE0), 0xA)
        P.tm_image(m, D, 0, 0, m.l(0x9AE0), 0xB if c == 6 else 0xA)


def _room_debrief(m, D):
    """0x3422f : salle du debriefing (BRIEFING.VGA block 6, [988C]) : bg (images 2, 3 en x [164F]),
    plans (4, 5 en [1651] ; 8 en [1657] ; 7 en [1653]), l'ailier de la series (D90 : image D90 + 9, et
    6, en [1655]) s'il est vivant (C260)."""
    img = m.l(0x988C)
    P.tm_image(m, D, m.w(0x164F), 0, img, 2)
    P.tm_image(m, D, ia.m16(m.w(0x164F) + 0x140), 0, img, 3)
    P.tm_image(m, D, ia.m16(m.w(0x1651) - 1), 0x7F, img, 4)
    P.tm_image(m, D, m.w(0x1651), 0x7F, img, 5)
    P.tm_image(m, D, m.w(0x1657), 0x7F, img, 8)
    a = m.w(0xD90)
    if m.w(0xC260 + 2 * a) == 0:
        if a != 0:
            P.tm_image(m, D, m.w(0x1655), 0x20, img, a + 9)
        P.tm_image(m, D, m.w(0x1655), 0x20, img, 6)
        if a == 0:
            P.tm_image(m, D, m.w(0x1655), 0x20, img, a + 9)
    P.tm_image(m, D, m.w(0x1653), 0x7F, img, 7)


def scene(m, D, s, c=0xFE):
    """Premiere image de la scene s au buffer D (c : 3e octet de la reply, kept en 1659 sauf FE) :
    0 salle et scrn wall (0x33c57, trame 0), 1 salle (0x33da0), 5 over (0x33e5e, trame 0) ; 2 et 3
    commandant ahead l'scrn (0x35061 ; 0x34037 : image [15FA] de sound animation) ; 20 a 30 gros plan
    du parleur s - 20 (0x357c2). Autres scenes (4 : plan de navigation) : outside model."""
    if c != 0xFE:
        m.sw(0x1659, c - 256 if c > 127 else c)
    if 20 <= s <= 30:
        _face(m, D, s - 20)
    elif s == 0:
        _room(m, D, 0, lambda p: m.b(m.w(0x137B + 16 * p) & 0xFFFF))
    elif s == 1:
        _room(m, D, 0x15, lambda p: 0)
    elif s == 5:
        _room(m, D, 0, lambda p: 0)
    elif s == 2:
        _commander(m, D, 0)
        m.boundary(0x70C4, 0x9888, 0)           # (render after l'image : 0x35061)
        m.sl(0x9888, 0)
    elif s == 3:
        _commander(m, D, m.b(0x15FA))
    elif s in (10, 11):                  # (debriefing : rien before l'animation)
        pass
    else:
        raise ia.NonModelise("scene %d du briefing" % s)


TABLE_PLAN = 0x830C + 2 * 4     # (Falcon : plan a l'scrn a partir de la line 4)


def prepare(m, series, num):
    """Avant le briefing (comme l'original au begin du briefing) : payload de la mission (0x3601a) et
    points de navigation (0x31c3e), que le plan montre."""
    mission.F_3601a(m, series, num)
    mission.F_31c3e(m)


def plan(m):
    """Scene 4 (0x3633b, 0x32c84) : zone de la scene effacee (2E16), point choisi 660D = [1659], plan
    de navigation (navmap.F_32a62 : frame COCKPIT.VGA block 2 en [117C], positions des points de
    ship 0x22b25) inside un buffer de 260 x 156 que l'original recopie a l'scrn en y = 4 ; sur le
    Falcon, ce buffer est l'scrn a partir de la line 4 (puis le descripteur de la scene est render ;
    font 2 rendue : 0x7550)."""
    import navmap
    P.tm_fill(m, SCENE, m.b(0x2E16) & 0xFF)
    m.sb(0x660D, m.w(0x1659))
    saved = bytes(m.d[SCENE:SCENE + 0x10])
    m.sl(0x117C, m.boundary(0x72DB, FILE_COCKPIT, 2, 0))
    for k, v in enumerate((0xA000, TABLE_PLAN, 0, 0, 0x103, 0x9B, 0, 0xA000)):
        m.sw(SCENE + 2 * k, v)
    P.tm_fill(m, SCENE, m.b(0x2E16) & 0xFF)
    for n in range(m.b(0xBD18)):
        mission.F_22b25(m, n)
    navmap.F_32a62(m, 0x12C4, 0)
    m.sl(0x9EBC, 0)
    m.d[SCENE:SCENE + 0x10] = saved


def end_plan(m):
    """Fin de la scene 4 (0x3633b) : scrn rempli de 2E16 de la line 4 (haut de la recopie du plan,
    9EA8 = 4) a la line 151."""
    d = LOCALS + 0x12
    m.d[d:d + 0x10] = bytes(m.d[0x9EA2:0x9EB2])
    for k, v in enumerate((0, 4, 319, 0x97)):
        m.sw(d + 4 + 2 * k, v)
    P.tm_fill(m, d, m.b(0x2E16) & 0xFF)


def reply(m, r, prev):
    """Replique r (prev : scene de la precedente, None au begin) : [1659] = 3e octet (sauf FE) ; scene
    redessinee si elle change (le plan, scene 4 : a chaque reply, le point choisi following [1659]) ;
    sub-title."""
    if r[2] != 0xFE:
        m.sw(0x1659, r[2] - 256 if r[2] > 127 else r[2])
    if prev == 4 and r[0] != 4:
        end_plan(m)
    if r[0] == 4:
        plan(m)
    elif r[0] != prev:
        scene(m, SCENE, r[0])
    subtitle(m, r)


# --- animations (un step par retour de balayage du VGA : 70 Hz ; durees en ticks de 60 Hz) -----------
# Chaque reply est jouee step a step (play : generateur) : a chaque step, "image" si une image est
# affichee (l'original : 0x54f8, waiting du retour de balayage puis recopie du buffer), sinon "step".
# Sur le Falcon, 7 step every les 5 VBL (70 Hz) ; l'image affichee est le last state.
IMAGE, STEP = "image", "step"


def steps_of(duration):
    """Duree en ticks de 60 Hz -> step de 70 Hz."""
    return duration * 7 // 6


def list_phonetic(m, t):
    """0x3553e : mouth de chaque lettre (table 167A ; '$' : 9) et sound number de step (chiffres qui
    suivent, 1 sinon) ; others caracteres : rien. Fin : -1."""
    out, i = [], 0
    while i < len(t):
        c = t[i]
        i += 1
        if c == 0x24:
            v = 9
        elif 0x61 <= c <= 0x7A:
            v = m.w(0x167A + 2 * c)
        else:
            continue
        n, ch = 1, b""
        while i < len(t) and 0x30 <= t[i] <= 0x39:
            ch += t[i:i + 1]
            i += 1
            n = int(ch)
        out.append((v, n))
    return out + [(-1, 0)]


def list_animation(t):
    """0x354a0 : "RA45,81,01," -> R : reprise (-2) ; sinon (chiffre hexadecimal, number jusqu'a la
    virgule) : image des eyes et sound number de step. Fin : -1."""
    out, i, k = [], 0, 0
    while i < len(t):
        c = t[i]
        i += 1
        if c == 0x52:
            out.append((-2, k))
            continue
        v = c - 0x37 if 0x41 <= c <= 0x46 else c - 0x30
        ch = b""
        while i < len(t) and t[i] != 0x2C:
            ch += t[i:i + 1]
            i += 1
        i += 1
        out.append((v, int(ch or b"0")))
        k += 1
    return out + [(-1, 0)]


class _List:
    """Lecture d'une lst (0x3595f, 0x36424) : compteur de step ; au first step, l'element 0 est
    saute (le pointeur advance before la read, comme l'original)."""

    def __init__(self, l):
        self.l, self.k, self.n, self.v = l, 0, 0, 0

    def step(self):
        """-> "over" la premiere fois que la over est lue, sinon None ; self.v : value current."""
        n = self.n
        self.n -= 1
        if n != 0:
            return None
        if self.l[self.k][0] != -1:
            self.k += 1
        if self.l[self.k][0] == -2:
            self.k = 0
        v, c = self.l[self.k]
        if v == -1:
            self.v = -1
            return "over"
        self.v, self.n = v, 2 * c
        return None

    def finished(self):
        return self.l[self.k][0] == -1


def s16(v):
    v &= 0xFFFF
    return v - 0x10000 if v & 0x8000 else v


def _wait(n):
    for _ in range(n):
        yield STEP


def _ceremony(m, r, d):
    """Scene 17 (preparation : 165B = -1 ; animation 0x3a314) : sub-title (0x355e4 ; A98E rempli de
    2E16, 0x109b2 "%X%Y%F%s%P" : x 0, y 160, colour [9886]) ; puis une image de la ceremony
    (funeral.F_3a15e, B0 = 1 d'abord) par step jusqu'a la over de la duration."""
    import cockpit
    import funeral
    if r[0] == 17:
        m.sw(0x165B, -1)
    F_355e4(m, r[4])
    P.tm_fill(m, 0xA98E, m.b(0x2E16) & 0xFF)
    T.F_d820(m, 0xA82A)                  # (contexte des scenes : les others sub-titres, LOCALS)
    T.F_109b2(m, cockpit.string_ds(m, 0x246A), 0, 0xA0, m.w(0x9886) & 0xFF, DIGITS)
    m.sw(0xB0, 1)
    for _ in range(steps_of(d)):
        yield IMAGE if funeral.F_3a15e(m) else STEP


def _room_frame(m, si):                 # 0x33c57 : trame si (scrn wall si, tetes du public)
    _room(m, SCENE, si, lambda p: m.b((m.w(0x137B + 16 * p) & 0xFFFF) + si))


def play(m, r, prev):
    """Replique r jouee step a step (prev : scene de la precedente, None au begin) : preparation de la
    scene si elle change (premiere image : affichee), sub-title, puis l'animation de la scene ;
    attentes de la duration de la reply (0x7adb, minuterie 0x2d0:0xe)."""
    if r[0] != 0xFF:                         # (accessory : bit 0x40 of the scene)
        m.sw(0x1661, 1 if r[0] & 0x40 else 0)
    if r[2] != 0xFE:
        m.sw(0x1659, r[2] - 256 if r[2] > 127 else r[2])
    s_, d = scene_played(r, prev), r[3]
    if r[1] != 0xFF:                         # colour du parleur (0xff : celle du precedent)
        m.sw(0x9886, m.w(COLOURS + 2 * r[1]))
    if prev == 4 and s_ != 4:
        end_plan(m)
    if s_ == 4:
        plan(m)
        subtitle(m, r)
        yield IMAGE
        yield from _wait(steps_of(d))
        return
    if s_ == 17:                             # 0x3a314 : ceremony des funeral (funeral.py)
        yield from _ceremony(m, r, d)
        return
    change = s_ != prev
    if change and s_ in (1, 2) or change and 20 <= s_ <= 30:
        scene(m, SCENE, s_)                  # (0x33da0, 0x35061, 0x357c2 : affichee)
        subtitle(m, r)
        yield IMAGE
    else:
        subtitle(m, r)
    if s_ == 0:                              # 0x33c57 : 22 frames
        for si in range(0x16):
            _room_frame(m, si)
            yield IMAGE
        yield from _wait(steps_of(d))
    elif s_ == 1:                            # 0x36424 (1) : rien, waiting
        yield from _wait(steps_of(d))
    elif s_ == 2:                            # 0x36424 (2) : gestes du commandant (block 3)
        ph = _List(list_phonetic(m, r[5]))
        while not ph.finished():
            if ph.step() == "over":
                minuterie = steps_of(d)
            if ph.v > -1:
                P.tm_image(m, SCENE, 0xE1, 0x22, m.l(0x975E), ph.v)
            yield IMAGE
            if ph.finished():
                if minuterie <= 0:               # (minuterie echue : output without waiting)
                    return
                break
        yield from _wait(steps_of(d))
    elif s_ == 3:                            # 0x34037 : travelling (32 frames)
        x0, xc, xf, di = -0x60, 0xF0, 0xFC, 0
        v8 = va = vc = 0
        _commander(m, SCENE, m.b(0x15FA))
        for si in range(0x20):
            P.tm_image(m, SCENE, x0, 0, m.l(0x988C), 1)
            P.tm_image(m, SCENE, s16(x0 + 0x140), 0, m.l(0x988C), 2)
            P.tm_image(m, SCENE, xc, 0x7F, m.l(0x9888), m.b(0x15FA + di))
            P.tm_image(m, SCENE, xf, 0x7F, m.l(0x988C), 3)
            yield IMAGE
            if di < 0x22:
                di += 1
            if si < 0xC:
                v8, va, vc = m.w(0x15B2 + 2 * si), m.w(0x15CA + 2 * si), m.w(0x15E2 + 2 * si)
            if si > 0x18:
                v8 = m.w(0x15B2 + 2 * (0x23 - si))
            x0, xc, xf = s16(x0 + v8), s16(xc + va), s16(xf + vc)
        yield from _wait(steps_of(d))
        m.boundary(0x70C4, 0x9888, 0)
        m.sl(0x9888, 0)
    elif s_ == 10:                           # 0x3436e : travelling de la salle du debriefing (48)
        for a, v in ((0x164F, 0), (0x1651, 0x50), (0x1653, 0x116), (0x1655, 0xC8), (0x1657, 0x158)):
            m.sw(a, v)
        for si in range(0x30):
            t = m.b(0x161D + si)
            for a, k in ((0x164F, 0), (0x1651, 1), (0x1657, 2), (0x1655, 3), (0x1653, 3)):
                m.sw(a, m.w(a) - ia.maxi(t + k, 0))
            _room_debrief(m, SCENE)
            yield IMAGE
        yield from _wait(steps_of(d))
    elif s_ == 11:                           # 0x36424 (11) : gestes du commandant inside cette salle
        ph = _List(list_phonetic(m, r[5]))
        while not ph.finished():
            if ph.step() == "over":
                minuterie = steps_of(d)
            _room_debrief(m, SCENE)
            if ph.v > -1:
                P.tm_image(m, SCENE, m.w(0x1657), 0x35, m.l(0x988C), ph.v + 0x11)
            yield IMAGE
            if ph.finished():
                if minuterie <= 0:
                    return
                break
        yield from _wait(steps_of(d))
    elif s_ == 5:                            # 0x33e5e : le public se leve (40 frames)
        standing = list(m.d[0x15A8:0x15B2])
        for p in range(8):
            m.sb(0x137D + 16 * p, 0)
        for _ in range(0x28):
            for a, block in AUDIENCE:
                if m.l(a) == 0:
                    m.sl(a, m.boundary(0x72DB, FILE_BRIEFING, block, 0))
            P.tm_image(m, SCENE, 0, 0, m.l(0x988C), 0)
            P.tm_image(m, SCENE, 0xF1, 0x3C, m.l(0x975A), 0)
            P.tm_image(m, SCENE, 0xF1, 0x40, m.l(0x975A), 0x16)
            for p in range(8):
                if standing[p] == 0 and ia.random(m, 5) == 0:
                    standing[p] = 1
                f = m.b(0x137D + 16 * p)
                F_35151(m, SCENE, p, f, 0)
                if standing[p] == 1 and f < 0xB:
                    m.sb(0x137D + 16 * p, f + 1)
            yield IMAGE
        yield from _wait(steps_of(d))
    elif 20 <= s_ <= 30:                     # 0x3595f : gros plan, mouth et eyes
        ph = _List(list_phonetic(m, r[5]))
        an = _List(list_animation(r[6]) if r[6] else [(-1, 0)])
        minuterie = None
        m.sw(0xB0, 1)
        while not (ph.finished() and an.finished()):
            if ph.step() == "over" and minuterie is None:
                minuterie = steps_of(d)
            an.step()
            if an.v == 0xA:
                an.v = -1
            m.sw(0xB0, m.w(0xB0) - 1)            # (an image every [B2] steps)
            if m.w(0xB0) < 1:
                m.sw(0xB0, m.w(0xB2))
                _face_image(m, SCENE, ph.v, an.v)
                yield IMAGE
            else:
                yield STEP
            if minuterie is not None:            # (0x260:6 : minuterie echue)
                if minuterie <= 0:
                    return
                minuterie -= 1
        if minuterie is None:
            _face_image(m, SCENE, -1, -1)
            yield IMAGE
            yield from _wait(steps_of(d))
    else:
        raise ia.NonModelise("animation de la scene %d du briefing" % s_)


# --- debriefing du commandant (0x35cf8) -------------------------------------------------------------
def debriefing_start(m, series, num):
    """0x35cf8, before les replies : music selon la reussite (points filled > 70 % ou aucun
    point : 0x21, sinon 0x22 ; outside model), payload de la mission (0x3601a), scene et contexte des
    sub-titres (0x542b, 0x54aa ; A98E rempli de 2E16), salle du debriefing (BRIEFING.VGA block 6 en
    [988C])."""
    pts, rem = mission.F_4026e(m), mission.F_402af(m)
    k = 0x21 if pts == 0 or int(rem * 100 / pts) > 0x46 else 0x22
    m.display(0x3F764, k)
    m.display(0x7EEB, k, 2, 1)
    mission.F_3601a(m, series, num)
    m.display(0x542B)
    mission.F_54aa(m)
    if hasattr(m, "ram"):
        P.tm_fill(m, m.w(0xA82A) & 0xFFFF, m.b(0x2E16) & 0xFF)
    T.F_d820(m, 0xA82A)
    m.sl(0x988C, m.display_l(0x72DB, FILE_BRIEFING, 6, 0))


def debriefing_end(m):
    """0x35cf8, after les replies : images rendues, font 0, scene rendue (0x5490), music."""
    m.display(0x10612, m.l(0x988C))
    m.sl(0x988C, 0)
    m.display(0x10612, m.l(0x989C))
    m.display(0x7550, 0)
    m.display(0x5490)
    m.display(0x7F11)
    m.display(0x3F7B4, 0x21)
    m.display(0x3F7B4, 0x22)


def promotion(m):
    """0x406fa (without ejection) : draw 0 a 5 ; C27C + draw > 7 -> C27C = 0, promotion (2FFC) si le
    grade (+0x1E de la fiche C240) est sub 3 (9D90 nul) ou sub 4 (9D90 positif) ; 2FFA aussi."""
    r = ia.F_ae23(m, 5, 0)
    if (m.w(0xC27C) + r) & 0xFFFF > 7:
        m.sw(0xC27C, 0)
        g = m.w((m.w(0xC240) & 0xFFFF) + 0x1E)
        p = 1 if (m.w(0x9D90) == 0 and g < 3) or (m.w(0x9D90) > 0 and g < 4) else 0
        m.sw(0x2FFC, p)
        m.sw(0x2FFA, 1 if m.w(0x2FFA) or p else 0)
