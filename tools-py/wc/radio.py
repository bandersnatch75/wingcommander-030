#!/usr/bin/env python3
# The radio (VID-COM: right screen of the cockpit, mode 4): C opens or closes the menu, 1-9 choose
# the recipient (the wingman, the enemy target, a friendly ship), then the message; the message acts
# on the recipient (0x267f7: attack, help, formation, return to base, taunts, radio silence, landing).
# Mode stacks of the two screens: BF32 + 8 i + 2 [D1A0 + i]. Menu state: ADD (0 none, 1 recipient, 2
# message), B03 recipient, AD8 options, ADA (0: to be redrawn), option texts [8EC8 + 2 k] and values
# 8E89 + k, title [8E4A] (built in 8E4C). Same conventions as ia.py (Mem: DGROUP little-endian).
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).parent))
import cockpit  # noqa: E402
import ia  # noqa: E402
import instruments  # noqa: E402
import pilots as P  # noqa: E402
import wctext as T  # noqa: E402

TYPE, TEAM, CLASS, TARGET = ia.TYPE, ia.TEAM, ia.CLASS, ia.TARGET
MODES, DEPTH, KEPT = 0xBF32, 0xD1A0, 0xCA46
STATE, RECIPIENT, COUNT, VALID, SILENCE = 0xADD, 0xB03, 0xAD8, 0xADA, 0xADE
TEXTS, VALUES, TITLE, TITLE_BUF = 0x8EC8, 0x8E89, 0x8E4A, 0x8E4C
MESSAGES = 0xAE9        # texts of the messages 0-12 ("Never mind...", "Attack my target!"...)
WINGMAN = 0x662C
SCREEN_CTX, SCREEN_DESC = 0x9F24, 0x9F4A


def _w(m, a):
    return m.w(a) & 0xFFFF


def _sb8(m, a):                          # (m.b: signed already)
    return m.b(a)


# --- mode stacks of the screens (0x220b9, 0x220c6, 0x220fc, 0x22048, 0x221a9, 0x24c3d) -------------
def depth(m, i):
    return _sb8(m, DEPTH + i)


def _mode_addr(m, i):
    return MODES + 8 * i + 2 * depth(m, i)


def push(m, i, mode):                   # 0x220c6: the screen's message removed, a mode pushed
    m.display(0x21AA4, 0x8D20 + 0xF * i)
    m.sb(DEPTH + i, depth(m, i) + 1)
    m.sw(_mode_addr(m, i), mode)


def pop(m, i):                          # 0x220fc
    m.display(0x21AA4, 0x8D20 + 0xF * i)
    m.sb(DEPTH + i, depth(m, i) - 1)


def set_base(m, i, mode):               # 0x22048: back to the base, its mode
    if ia.F_22029(m, i) != mode:
        m.display(0x21AA4, 0x8D20 + 0xF * i)
    m.sb(DEPTH + i, 0)
    m.sw(_mode_addr(m, i), mode)


def F_221a9(m, i):                      # the mode kept: the screen redrawn at the next image
    m.sw(KEPT + 2 * i, 0)


def F_24c3d(m, i):                      # the pushed modes popped (the face: 0x26004)
    while depth(m, i) > 0:
        if ia.F_22029(m, i) == 6:
            cockpit.F_26004(m)
        else:
            pop(m, i)


def F_24c6d(m, i, mode):
    """Screen i in mode `mode` (W, G: 0 1; T, the fire on a target: 1 3; C: 1 4; N, A: 1 5): view 0 only; a damaged system (0x222c0(3), and (4) for
    the radio): error message (not done); else sound 0x5de; mode changed: pushed modes popped,
    redrawn, mode 4: 0x25e36, else the base's mode; the screens (0x24a1f). Same mode: mode 4 the
    menu refreshed (0x25f58), mode 5 of the right screen the navigation map (0x32e7f : m.map_request), 1 the
    next weapon (G : the next gun), 2 the next damaged system, 3 the next target."""
    if m.w(0x6624) != 0:
        return
    if ia.F_222c0(m, 3) or mode == 4 and ia.F_222c0(m, 4):
        instruments.F_222fa(m, i, 0x17)          # damaged : the noise, mode 0
        return
    cockpit.sound(m, 0x5DE, getattr(m, "ds", 0), 0, 0x7F, i, 1, 1)
    if ia.F_22029(m, i) != mode:
        F_24c3d(m, i)
        F_221a9(m, i)
        if mode == 4:
            F_25e36(m)
        else:
            set_base(m, i, mode)
        instruments.F_24a1f(m)
    elif mode == 4:
        F_25dc4(m)
    elif (i, mode) == (1, 5):
        m.map_request()
    elif mode == 1:
        if m.b(0x6609) == 0x22:
            ia.F_24f77(m)                       # G : the next gun
        else:
            ia.F_24fad(m, -1)                   # the next weapon
    elif mode == 2:
        m.sw(0x8DF2, 0)                         # D : the next damaged system at once
    elif mode == 3:
        instruments.F_24022(m)                  # T : the next target


# --- the menu ------------------------------------------------------------------------------------
def is_open(m):                         # 0x25a18
    return 1 if ia.F_22029(m, 1) == 4 else 0


def close(m):                           # 0x25a64 (the mode popped)
    if is_open(m):
        pop(m, 1)
    else:
        pass                            # (the original stops with "!stop" (0x4e65) : nothing)


def clear(m, valid):                    # 0x2594e
    if valid == 0:
        for k in range(7):
            m.sw(TEXTS + 2 * k, 0)
            m.sb(VALUES + k, 0xFF)
    m.sw(COUNT, 0)
    m.sw(VALID, valid)


def add(m, text, value):                # 0x25993: an option (not the one there before: redrawn)
    n = m.w(COUNT)
    if m.w(VALID) == 1 and (_w(m, TEXTS + 2 * n) != text & 0xFFFF or _sb8(m, VALUES + n) != value):
        m.sw(VALID, 0)
    m.sw(TEXTS + 2 * n, text)
    m.sb(VALUES + n, value)
    m.sw(COUNT, n + 1)


def add_message(m, k):                  # 0x259de
    add(m, _w(m, MESSAGES + 2 * k), k)


def title(m, text, prompt):             # 0x259f5: the prompt on the screen's line, the title
    m.display(0x21BAC, prompt, getattr(m, "ds", 0), m.b(0x2E19) & 0xFF, -1)
    m.sw(TITLE, text)


def _no_wingman(m):                     # 0x25a92
    return 1 if m.w(WINGMAN) == -1 else 0


def _no_target(m):                      # 0x25aa5
    return 1 if ia.F_451dd(m, m.b(TARGET)) else 0


def _someone(m):                        # 0x25aba
    return 1 if not _no_target(m) or not _no_wingman(m) else 0


def _recipient(m, j):                   # 0x25ad6
    m.sb(RECIPIENT, j)
    m.sb(STATE, 2)


def _pilot_name(m, p):                  # name of the pilot p (8: the player ; aces: [ACF + 2 p])
    return _w(m, 0x98CA + 2 * p) + 0xE if p < 8 else _w(m, 0xACF + 2 * p)


def _class_name(m, j):
    return _w(m, 0x49DC + 0x6F * m.o(CLASS, j))


def menu_recipient(m):
    """0x25aea: no wingman: the target; no target (or the wingman): the wingman; else the wingman
    (his name, 1), the target: an enemy fighter ("ENEMY TARGET", 2), a friend (the carrier, or a
    fighter with an enemy near: its class, 3) ; "Never mind" (0)."""
    clear(m, m.w(VALID))
    title(m, 0xC00, 0xC23)
    t = m.b(TARGET)
    if _no_wingman(m):
        _recipient(m, t)
        return
    if _no_target(m) or t == m.w(WINGMAN):
        _recipient(m, m.w(WINGMAN))
        return
    add(m, _pilot_name(m, m.b(0xD1A2 + m.w(WINGMAN))), 1)
    if t != -1:
        if m.o(TEAM, t) == 1 and m.o(TYPE, t) == 0xC:
            add(m, 0xC2A, 2)
        elif m.o(TEAM, t) == 0 and (m.o(TYPE, t) == 0xC and ia.F_45afa(m, 0, 0x36B0)
                                      or m.o(CLASS, t) == 8):
            add(m, _class_name(m, t), 3)
    add_message(m, 0)


def menu_message(m):
    """0x25bdc: the messages possible to the recipient, then the title "To: <name>"."""
    clear(m, m.w(VALID))
    j, a = m.b(RECIPIENT), m.w(WINGMAN)
    if j == a:
        if m.o(0xCDE2, a) == 8 and ia.F_45afa(m, 0, 0x36B0):
            add_message(m, 7)
        if m.w(0x6647) != -1:
            add_message(m, 8)
        elif m.o(0xCDE2, a) != 8:
            add_message(m, 9)
        add_message(m, 11 if m.b(SILENCE) else 10)
    if m.o(TEAM, j) == m.w(0xBE94):
        if m.o(CLASS, j) == 8 and m.b(0xC9C) == 0:
            add_message(m, 0xC)
        t = m.b(TARGET)
        if not _no_target(m) and m.o(TEAM, t) == 1:
            add_message(m, 1)
        if ia.F_4646e(m, 0) < 0x32 and ia.F_45afa(m, 0, 0x36B0):
            add_message(m, 2)
    if j == a:
        add_message(m, 3)
    if m.o(TEAM, j) == 1:
        for k in (4, 5, 6):
            add_message(m, k)
    if m.w(COUNT) == 0:
        close(m)
    else:
        add_message(m, 0)
    if not is_open(m):
        return
    text = T.string_near(m, 0xC37)
    p = m.b(0xD1A2 + j)
    if p == -1:
        name = _class_name(m, j)
    else:
        name = _pilot_name(m, p)
    text += T.string_near(m, name) + T.string_near(m, 0xC4C)
    m.d[TITLE_BUF:TITLE_BUF + len(text) + 1] = text + b"\0"
    title(m, TITLE_BUF, 0xC4E)


def F_25dc4(m):
    """The menu refreshed (each image in mode 4: 0x25f58): by the state; changed: redrawn."""
    if not is_open(m):
        return
    if m.b(STATE) == 1:
        menu_recipient(m)
    if m.b(STATE) == 2:
        menu_message(m)
    if m.w(VALID) == 0:
        F_221a9(m, 1)


def F_25dfc(m):
    """C: the menu opened (no message on, someone to talk to): mode 4 pushed, state 1."""
    if is_open(m):
        close(m)
    if not cockpit.F_221c4(m) and not is_open(m) and _someone(m):
        push(m, 1, 4)
        m.sb(STATE, 1)
        clear(m, 0)
        F_25dc4(m)


def F_25e36(m):
    """The menu (mode 4 new): opened if not; drawn: screen cleared, title, options "\\n%d %s", the
    image 0x19 of [A822], ADA = 1."""
    if not is_open(m):
        F_25dfc(m)
    if not is_open(m):
        return
    instruments.F_2211a(m, 1)
    T.F_7597(m, SCREEN_CTX, m.w(0x9F4E), m.w(0x9F50), _w(m, TITLE), 2)
    for k in range(m.w(COUNT)):
        T.F_10990(m, cockpit.string_ds(m, 0xC55), k + 1, _w(m, TEXTS + 2 * k))
    P.tm_image(m, SCREEN_DESC, m.w(0x9F4E) + 0x24, m.w(0x9F50) + 0xA, m.l(0xA822), 0x19)
    m.sw(VALID, 1)


def F_25ed8(m, n):
    """Option n chosen: sound 0x5de ; state 1: 0 closes, 1 the wingman, else the target ; state 2:
    closed, the message sent (0x267f7)."""
    cockpit.sound(m, 0x5DE, getattr(m, "ds", 0), 0, 0x7F, 0, 1, 1)
    s = m.b(STATE)
    v = _sb8(m, VALUES + n)
    if s == 1:
        if v == 0:
            close(m)
            return
        _recipient(m, m.w(WINGMAN) if v == 1 else m.b(TARGET))
        F_25dc4(m)
    elif s == 2:
        close(m)
        F_267f7(m, 0, m.b(RECIPIENT), v)
    else:
        close(m)


# --- the messages (0x267f7) ----------------------------------------------------------------------
def _reply(m, j, yes):                  # 0x26678: "yes" (0) or "no" (1)
    ia.F_24410(m, j, 0 if yes else 1)


def _can_rtb(m, j, role):               # 0x26787 (role: C94C)
    if role <= 4 or role > 11 or role == 5:
        return 1
    if role in (7, 11):
        return 0
    if role == 6:
        return 1 if not ia.F_45afa(m, j, 0x1388) else 0
    if role == 10:
        return 1 if not ia.F_45afa(m, 0, 0x2710) else 0
    if role == 8:
        return 1 if m.o(0xAE4C, j) == 8 else 0
    return ia.F_463c0(m, j)             # 9 : its objective done (0x463c0)


def _busy(m, j):                        # 0x26660: order 5
    return 1 if m.o(0xAE4C, j) == 5 else 0


def _wont_attack(m, j, t):              # 0x266c6
    return 1 if t == j or m.o(TEAM, t) == m.o(TEAM, j) or _busy(m, j) else 0


def _engaged(m, j):                     # 0x26695: role 10 / 11 and an enemy there
    r = m.o(ia.PILOT, j)
    if r == 0xA:
        return ia.F_4549b(m, 0)
    if r == 0xB:
        return ia.F_45299(m, 0)
    return 0


def _point(m, n, bit):                  # 0x22766 (4 : seen), 0x22789 (1 : visited), 0x227ac (2 : done)
    return 1 if m.b(0xD25E + 0x19 * n) & bit == bit else 0


def F_26470(m):
    """Objectives of the points not yet done (kind D25B + 0x19 n, until -1 ; ship record D25D) : kinds
    0, 1, 3 : done when visited ; 2 by the kind of its ship (record 6E80 + 0x2A r, +6) : 7 / 10 (escort)
    state 6EA6 = 1 (set when its ship is within the radius of the wave 955C of the ship of wave 955E),
    6 state 2, others state 0, the point seen ; then points of victory 0x2e213(0, 5 if the record's +0
    is 0 or 6 else 9, -1) ; kind 4 : state 3."""
    s9 = ia.F_45353(m, m.w(0x955E))
    lim = m.w(0x68A7 + 0x4D * m.w(0x955C))
    n = 0
    while True:
        kind = m.w(0xD25B + 0x19 * n)
        if kind == -1:
            return
        if not _point(m, n, 2) and 0 <= kind <= 4:
            r = m.b(0xD25D + 0x19 * n)
            rec = 0x6E80 + 0x2A * r
            if kind in (0, 1, 3):
                if _point(m, n, 1):
                    instruments.F_227cf(m, n, 2)
            elif kind == 4:
                if m.b(rec + 0x26) == 3:
                    instruments.F_227cf(m, n, 2)
            else:
                what = m.w(rec + 6)
                done = False
                if what in (7, 10):
                    j = ia.F_45353(m, r)
                    if j != -1 and s9 != -1 and ia.F_27e1d(m, j, s9) < lim:
                        m.sb(rec + 0x26, 1)
                    done = m.b(rec + 0x26) == 1 and _point(m, n, 4)
                elif what == 6:
                    done = m.b(rec + 0x26) == 2
                else:
                    done = m.b(rec + 0x26) == 0 and _point(m, n, 4)
                if done:
                    instruments.F_227cf(m, n, 2)
                    ia.F_2e213(m, 0, 5 if m.w(rec) in (0, 6) else 9, -1)
        n += 1


def F_266f9(m):
    """Landing granted ? No with an enemy within 20 000 of the player ; yes if his health is below 50, he
    has victories (9E12), his energy (BE6C) is below 1 000, or a point other than of kind 1 is done, or
    visited (kind other than 2)."""
    if ia.F_45afa(m, 0, 0x4E20):
        return 0
    ok = 0
    if ia.F_4646e(m, 0) < 0x32 or m.w(0x9E12) > 0 or ia.s32(m.l(0xBE6C)) < 0x3E8:
        ok = 1
    for n in range(m.b(0xBD18)):
        kind = m.w(0xD25B + 0x19 * n)
        if kind == 1:
            continue
        if _point(m, n, 2) or (_point(m, n, 1) and kind != 2):
            ok = 1
    return ok


def F_267f7(m, sender, j, msg):
    """Message msg from sender to j: 1 attack my target, 2 help me, 3 return to base, 4-6 taunts, 7
    break and attack, 8 keep formation, 9 form on my wing, 10 / 11 radio silence, 12 request
    landing."""
    t = m.b(TARGET + sender)
    if msg == 1:
        ia.F_42250(m)
        if _wont_attack(m, j, t):
            _reply(m, j, 0)
        else:
            ia.F_46337(m, j, t, 6)
            _reply(m, j, 1)
    elif msg == 2:
        ia.F_42250(m)
        e = -1
        for d in range(10):
            if m.o(TYPE, d) >= 0xC and m.o(ia.STATE, d) != 9 \
                    and m.o(TEAM, d) != m.o(TEAM, j) and m.b(TARGET + d) == sender:
                e = d
                break
        if e == -1:
            F_267f7(m, sender, j, 9)
        else:
            ia.F_46337(m, j, e, 6)
            _reply(m, j, 1)
    elif msg == 3:
        if _can_rtb(m, j, m.o(ia.PILOT, j)) and ia.F_453a9(m, j):
            m.sw(0x6645, 0)
            _reply(m, j, 1)
        else:
            _reply(m, j, 0)
    elif msg in (4, 5, 6):
        if ia.percent(m) < 0x46 or 9 <= _sb8(m, 0xD1A2 + j) <= 0xC:
            ia.F_24410(m, j, msg - 2)
        if m.b(TARGET + j) != sender and not _busy(m, j):
            ia.F_46337(m, j, sender, 6)
    elif msg == 7:
        ia.F_42250(m)
        if m.o(0xCDE2, j) == 8:          # (then the reply only: 6645 stays at 1)
            ia.F_457a6(m, j, 9)
            _reply(m, j, 1)
        else:
            _reply(m, j, 0)
    elif msg == 8:
        ia.F_42245(m)
        if _engaged(m, j):
            ia.F_457d0(m, j, 9)
            _reply(m, j, 0)
        else:
            m.sw(0x6647, -0x96)
            _reply(m, j, 1)
    elif msg == 9:
        ia.F_42245(m)
        if _engaged(m, j):
            _reply(m, j, 0)
        else:
            ia.F_457a6(m, j, 8)
            m.sw(0x6647, -0x96)
            _reply(m, j, 1)
    elif msg in (10, 11):
        m.sb(SILENCE, 0)
        _reply(m, j, 1)
        m.sb(SILENCE, 1 if msg == 10 else 0)
    elif msg == 12:                      # landing requested : objectives updated, clearance (C9C)
        F_26470(m)
        if F_266f9(m):
            m.sb(0xC9C, 1)
            ia.F_24410(m, j, 8)
        else:
            ia.F_24410(m, j, 9)
