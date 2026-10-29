# The DSP as a coprocessor for the geometry of the flight (study and prototype, 2026-10-25)

Goal : move to the DSP56001 (free during the flight) part of the computations of the flight, to the bit
like the original, to free the 68030 (which stays alone in drawing : the DSP does not write into the ST-RAM).
Candidate : the projection of the objects (`F_28d7b`, loop.i), ~3.3 ms per turn on the 030 (memprof68,
cost fitted on the machine ; 64-bit `muls.l` / `divs.l` cost more there than the average of the model :
rather ~4 ms), at each turn (25 per second, two turns per frame on the 030).

## What the projection does, per object (~23 per turn in the bench)

Position minus camera (68030), then : length `d` (`m_long`) ; rejection if too close ; frame of the
camera (`v_frame` : 3 scalar products, 9 24.8 products each truncated) written into
`G_CAMERA[i]` (DGROUP) ; rejection if behind ; `fdiv(z, d)` ; scale (`fdiv`, `fmul`, bounds) ;
position on the screen (2 `fmul`, 2 `fdiv`) ; fragments : `fdiv`, `fmul`. Per turn : ~30 lengths, ~60
divisions, ~250 products (with the ships, `F_29246`). The branches (rejections) depend on the
results : the DSP must do the whole sequence, the 68030 only write the results (DGROUP).

## Prototype : the computations to the bit on the DSP

`src/geom.a56` (loaded by `src/loader.a56` : Dsp_ExecBoot then the binary through the host port,
like Tempest ; 766 words at P:$40-$335) : commands fmul, fdiv, length, tables, echo, bench.
- 32-bit integers in a1:a0 (48 signed bits). Transfer : 2 words of 24 bits (bits 24-31 sign
  extended, then 0-23).
- `fmul` : on the absolute values, 23-bit members (signed 24-bit multiplier) :
  product mod 2^40 = X0 Y0 + ((X1 Y0 + X0 Y1) mod 2^17) 2^23, then >> 8, sign put back.
- `fdiv` : the long division of the original equals floor(|a| x 256 / |b|) mod 2^32, sign put back
  (b = 0 : 2^(bits(|a|) + 8) - 1) : checked in Python on 300 000 cases. Quotient < 2^23 : estimated
  by `div` on the operands brought below 2^23, corrected by the exact remainder (q D on 56 bits) ;
  else 40 turns bit by bit.
- `length` : like flight.py ; factor of the tree of the original replaced by its 81 segments in q
  (table sent at the launch : 81 starts, 81 factors, 256 indices per packet of 16), 16 / 16 division
  by `div` + correction, `mul32x16_8` with 23-bit members.
- The DSP's `cmp` does not accept a 48-bit pair (x) : `sub` then `add`.

Check : `scripts/geom_test.sh [N]` (DSPT.PRG in Hatari, `tools-py/wc/test_geom.py`) :
**0 gap over 3 x 5 000 cases** (values of all sizes, edge cases : 0, +-1, 2^23, 2^24,
-2^31...), against flight.py, and flight.i (68030) on the same cases.

## Measures (Hatari 2.6.1, 68030 16 MHz, DSP 32 MHz ; to confirm on the machine)

| | DSP round trip | DSP computation alone | 68030 (flight.i) |
|---|---|---|---|
| fmul | 18 us | 3.5 us | 6 us |
| fdiv | 22 us | 5.75 us | 9 us |
| length | 38 us | 20 us | 37 us |
| word of the host port | ~1.75 us | | |

(Hatari underestimates the 68030 by about 2 times on the memory ; the DSP and the host port, to see
on the machine : DSPT.PRG is to put into the kit.)

The host port costs more than the computations themselves : one call per operation does not pay. The
data of an object must be sent once, the whole projection done on the DSP, and the
results received once.

## Expected gain for the projection

Per object : input ~9 words (relative position, type, radius, size ; frame of the camera and
constants once per turn), output ~13 words (frame `G_CAMERA[i]`, depth, x, y, scale,
rejection, fragment) : ~40 us of host port. Computation on the DSP with the current code : ~85 us (length 20,
9 + 3 products 40, 4 divisions 23) ; rewritten in registers (without going through the memory) : ~45 us.
The 68030 : ~140 us per object (3.3 ms / 23).

- Without overlapping (the 68030 waits) : 40 + 45 = 85 us instead of 140 : ~1.3 ms per turn.
- With overlapping (the DSP computes object k while the 68030 sends k + 1 and writes the
  results of k - 1 ; `F_29246`, `p_view_object` stay on the 68030) : the 68030 only pays the
  host port : ~2.3 ms per turn, ~4.5 ms per pair of turns (one frame in 2 at 25 turns/s), i.e.
  ~8 % of the time of the 030.
- Possible next step : `F_29246` (ships : ~1 ms per turn), the collisions.

## What remains to do to integrate it

1. Whole projection on the DSP (sequence of the computations and of the rejections of `F_28d7b`, outputs for the DGROUP),
   with fmul / fdiv in registers (speed gain of the DSP).
2. On the 68030 side : loop of `F_28d7b` in two passes (sending, then receiving and writes in the
   same order), or in a pipeline object by object.
3. Exactness : aff68 (DGROUP, screen) and IAT as they are : a DSP in Unicorn does not exist ; for
   aff68, a Python model of the DSP program (the same formulas : flight.py) plugged in place of the
   host port, and the bit-by-bit check in Hatari (geom_test.sh, then the whole flight with
   CHECK_TC and a comparison of the DGROUP).
4. Coexistence with the music (later) : tick of the sound in a "host command" interrupt (study
   of Tempest, `docs/dsp_calcul.md`).

Estimated cost : 2 to 3 days. Gain : ~4.5 ms per pair of turns on the 030 (to confirm on the machine).

## Integration (2026-10-25) : `-DDSP_GEOM` (VOLG, VOLAG, VOLBG)

- `geom.a56`, command 7 (one turn) : header (LIM, K, L16, axes of the camera), then per object type,
  v, R, size ; answer : state (visible, frame, scale), frame `G_CAMERA[i]`, scale,
  depth, x, y, image of a fragment. The whole sequence of computations and rejections of `F_28d7b`, values of
  32 bits brought back to 32 signed bits between two operations (`st32`) : same overflows as the 68030.
- Host port of the DSP by interrupts : fast reception into a ring (X:$1000), sending by
  interrupt from a ring (X:$1400), stopped when it is empty : the DSP computes while the
  68030 sends and reads.
- 68030 (`F_28d7b_dsp`, loop.i ; `dsp_geom` set at the launch except on the TT) : pass A (sending, object
  by object) and pass B (all the writes of the original, in the order of the objects, as soon as the
  result of an object is there) interleaved. Pass B possible later than the reading of the inputs :
  `F_29246` and `p_view_object` only write into object i and object 63 (checked in the code).
- Traps : a56 encodes `jclr #n,x:address` with a short address (6 bits) : the state variable is at
  X:$1F ; the type sent must have the top of d0 at zero (the long written provides the 24 bits).

## Check

1. DSP program against the model : `scripts/geom_test.sh 5000` : **0 gap over 5 000
   projections** (all the states : rejected, frame only, visible, scale).
2. 68030 side and order of the writes : `DEFS=DSP_GEOM aff68.py` (host port emulated, model of the DSP) :
   **0 gap**, 4 opponents, SKIP 1 and 3, 200 turns (~5 000 objects projected each).
3. End to end, real DSP (Hatari) : `scripts/geom_tip.sh` (VOLA without / with, sum of the DGROUP
   after each turn, `-DSUM_STATE`) : **identical at each of the 401 turns**, one frame per turn, in 2
   and in 3. CHECK_TC 0.

## Measures (Hatari ; to redo on the machine : VOLB / VOLBG, DSPT)

VOLB -> VOLBG : turn without a frame 8.15 -> 7.03 ms (-14 %), drawn turn 25.0 -> 23.8. Profile of
Hatari : the projection and its computations (~8 % of the cycles) replaced by the path of the DSP on the 68030 side
(sending, reading, writes : 5.5 %, wait for the host port included). The real 030 pays the memory
about twice as much as Hatari : the gain should be bigger there, if the DSP keeps up (its computation
per object, ~60 us, has not been optimised yet : registers instead of the memory).

## Exit and relaunch (2026-10-25)

Like Tempest : program loaded by `Dsp_ExecBoot` (resets the DSP : no hang at the
relaunch, unlike `Dsp_ExecProg`), and at the exit command 8 puts the DSP at rest
(interrupts of the host port off, waiting). Checked in Hatari : `RELVOLG.PRG` (two flights in
a row by Pexec, `VOLRG.PRG` = VOLAG without waiting for a key, `-DNO_WAIT`) : two "End of the flight",
then "TWO RUNS DONE". On the machine : test E7 of Tempest to redo with RELVOLG.

## Optimisation of the DSP (2026-10-25)

- Profile of the DSP by Hatari (`dspprofile`, cycles per label of the a56 listing : tool
  `dspprof.py` of the session, to take into tools-py if needed) : the code in external P and the
  data in external X cost ~4 cycles per instruction, the internal code ~2.
- `fmul` in registers (23-bit members by `asl` / `lsr`, no more memory) ; `factor` in
  closed form (m = bits(A | B), shifts by `rep` with the count in a register, table of the numbers of
  bits of 256 words ; checked in Python on 400 000 pairs) ; the routines called for each object in
  internal P (P:$40-$1B4 : host port, fmul, udiv, bits, factor, mul16, st32 / lda / ldb ;
  `end_int` checked by dsp.py), their variables in internal X.
- Result (Hatari) : computation alone per object 46 -> ~46 us (the bench mixes the states) ; VOLBG turn
  without a frame 7.03 -> 6.93 ms. The DSP is not the limiting factor : per object the 68030 goes through
  ~20 words of host port (~1.75 us each) and its writes, more than the computation of the DSP during this
  time (`dg_read` only waits ~1 % of the cycles). The next step, if needed, is on the 68030 side : fewer
  words (packed values : 3 values of 32 bits in 4 words), reads and writes in place.

## Lighter host port on the 68030 side (2026-10-25)

Packed command 7 : per object 6 words sent instead of 10 (type and size in one word, low 24 bits
of v0, v1, v2 written as they are, their high bytes in one word, radius in 16 bits) and 7 words
received instead of 11 for a visible object (state and scale in one word, frame in 3 + 1, depth,
x, y in 2) ; writes and reads of the port in place (macros `DGE`, `DGL`, no more calls). Exact :
geom_test (3 000 projections), aff68 with the model of the DSP, DGROUP identical at each turn
(geom_tip). Hatari : VOLBG 6.93 -> 6.97 ms per turn without a frame (noise) : its host port costs
almost nothing ; on the machine, each word goes through slow I/O accesses : this is where
the ~40 % fewer words must show (VOLBG in the kit).
