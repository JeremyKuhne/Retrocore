# Backlog: the Ad Lib Music Synthesizer Card

Status: **started 2026-12-27.** Phases 1 and 2 are built: the chip, and the card in the machines' own options
(`SoundCard`). No launch or client offers it yet. Jeremy asked for a plan for the AdLib card on the IBM compatible
machines on 2026-12-27; the proposed decisions below go ahead as written unless he changes them.

Ad Lib's card of 1987 is Yamaha's YM3812 sound chip on a half-size board, with a YM3014B converter, an amplifier, a
volume control and a jack. It gives a PC nine voices of FM sound, or six and five drums, and it is the sound card that
most DOS games of the late 1980s support first.

It is a small job for what it brings. The card has two ports and no ROM. Two of its chip's relatives, the YM2413 and
the YM2151, are built, and the machines have a place to plug a card in. The work is in the chip's sound, in mixing it
with the speaker, and in not slowing down the machines that don't have the card.

## Which machines

| Machine | Gets the card | Why |
| --- | --- | --- |
| IBM PC, 5150 (`ibmpc`) | Yes | Ad Lib's guide names it [4, page 5] |
| IBM PC AT, 5170 (`ibmpc`, model `5170`) | Yes | The guide names it too |
| Tandy 1000 and 1000 SX (`tandy1000`) | Yes | They take the PC's 8-bit cards. Tandy's sound chip is at `C0h`, so nothing collides |
| IBM PCjr (`pcjr`) | No | It has no slots for the PC's cards |

The guide also names the PC XT, which Retrocore doesn't have. Ad Lib's own programs need 256 KB, a CGA or an EGA, and
DOS 2.00 or later [4, page 5].

## What the documents say

### The card

The wiring is that of the 1990 card, from Eric Schlaepfer's schematic of a "(nearly) exact clone" [8]. No schematic of
the 1987 card, or by Ad Lib, was found. Ad Lib's manual of 1987 describes the same two ports and registers that match
the YM3812's, but names no Yamaha chip [9, pages 37 to 50].

| Part | Facts |
| --- | --- |
| Ports | `388h` writes the chip's address register and reads its status, and `389h` writes the register. Ad Lib's driver [5] and its test program [6] use these unless their `p` option names another base port. Ad Lib's manual says that only `388h` can be read [9, page 40] |
| Collisions | None with a card that Retrocore has. IBM lists `380h`-`38Fh` for its SDLC adapter, which isn't built (the AT's technical reference, "I/O Address Map") |
| Clock | The chip wants 3.58 MHz [2]. The bus has 14.31818 MHz on its OSC pin, and a quarter of that is 3.579545 MHz. Two flip-flops (U1) divide OSC by four [8] |
| Decoding | `A1`-`A9` and `AEN` are all decoded, and `A0` goes to the chip, so the two ports are there once in the ten bits. `A10`-`A15` aren't connected. A trace selects `388h`; once it is cut, a jumper on P2 selects that or `218h`, `288h` or `318h` [8] |
| Reset | The bus's RESET DRV, inverted, is the chip's reset [8] |
| Wait states | I/O CH RDY isn't connected [8] |
| Interrupt, DMA | The chip's interrupt goes to three pairs of pins (P1), where a jumper takes it to IRQ 2, 3 or 5 [8]. Nothing connects it without one. The driver doesn't use it: it runs from the PC's own timer, on IRQ 0 [5]. The DMA lines aren't connected [8] |
| Sound | Mono, from the YM3812's serial output through a YM3014B: a 10-bit mantissa and a 3-bit exponent, 16 bits of range [3]. A low-pass filter of four poles follows, then a volume control, an LM386 amplifier and a jack. From its parts (two stages of 2.2K and 4,700 pF, with gains of 2.2 and 1.15) it is close to a Butterworth filter that cuts from 15.4 kHz [8]. Not counted are two small RC stages that take less than 1 dB below 20 kHz, capacitors that stop DC, and a transistor that seems to mute the start. It isn't connected to the PC's speaker |

### The YM3812

Page and table numbers are the application manual's [1]. The chip makes a sample every 72 clocks (page 17), 49,716 a
second.

| Part | Facts |
| --- | --- |
| Slots | 18, two to a channel. Unlike the YM2413's, every slot has registers of its own, so there are no built-in tones |
| Waves | Four: the sine, its upper half, both halves turned up, and the rising quarters (table 3-10). Register `01h` bit 5 lets a program choose; without it the chip is a YM3526 |
| Connection | FM, or both slots heard side by side (page 19). The first slot can bend itself by π/16 to 4π (table 3-8) |
| Frequency | A 10-bit number, 3 bits of octave and a multiple (pages 12, 17 and 18) |
| Envelopes | 96 dB in steps of 0.1875 (page 21), twice as fine as the YM2413's. Attack and decay times are printed for every rate (table 3-6) |
| Levels | 0.75 dB steps to 47.25 dB, and a key scale of 1.5, 3 or 6 dB an octave (tables 3-3 to 3-5). Here 1 is 3 dB and 2 is 1.5 dB; Ad Lib's manual agrees [9, page 22]. The YM2413's manual says the same, but that chip does the reverse, so this one is to be checked too |
| Vibrato, tremolo | 6.4 Hz, 7 or 14 cents; 3.7 Hz, 1 or 4.8 dB, at 3.6 MHz (pages 13 and 20) |
| Drums | Bass drum, snare, tom-tom, cymbal and hi-hat on channels 7 to 9, with the program's own settings (table 3-9) |
| Timers | 80 and 320 µs a count at 3.6 MHz (page 10): 288 and 1,152 clocks. Status bit 6 is the first timer's, 5 the second's and 7 either (page 23) |
| Speech mode | Timer 1 keys every channel on and off (pages 9 and 11) |
| Waiting | A program must leave 12 clocks after an address and 84 after a value, 3.4 and 23.5 µs, or "data integrity cannot be assured" (table 2-2). Ad Lib prints the same waits as 3.3 and 23 "msec" [9, page 40], a misprint for microseconds |

### Ad Lib's programs

Read from the dumps, as facts about how the card is used:

- **The driver, `SOUND.COM` 1.51** [5], waits by reading the status port: 6 times after an address and 35 times after
  a value. So the time of a port read matters more than usual.
- **The test, `TEST.EXE` 1.6** [6], looks for the card with timer 1. It writes `60h` and `80h` to register 4 and reads
  the status, writes `FFh` to register 2 and `21h` to register 4, reads the status 200 times, and reads it once more.
  Bits 5 to 7 must be 0 the first time and `C0h` the second, or it says "Adlib board not found!".

That makes a check of the card that Ad Lib wrote itself.

## What is reused, and what is new

- **Reused:** the FM wave table (`FmWave`) and the shape of [`Ym2413`](../../src/Retrocore.Machines.Chips/Ym2413.cs)
  and its tests; the card interface (`IPcCard`), which the PC and the AT share; `PcmIntegrator` for the output.
- **New chip:** `Ym3812` in `Retrocore.Machines.Chips`. It is a class of its own, not a mode of `Ym2413`, because the
  tones, envelopes, waves, connection, status and timers all differ. With wave select off it is a YM3526, for a later
  machine.
- **New card:** `AdLibCard` in `Retrocore.Machines.Pc`, which the Tandy 1000 uses too, as it does the PC's serial and
  hard disk cards.
- **New mixing:** the PC and the AT have only the speaker, so the speaker's output becomes the machine's.

## Design

### The chip runs in batches, not every clock

One sample is 96 of the PC's 4.77 MHz clocks (288 dots of the 14.31818 MHz crystal) on every one of these machines, so
there is nothing to round. The card can't hold the processor, and without a jumper it can't interrupt it, so nobody
can tell when it runs, as long as it has caught up before a port access and before its sound is sent.

`PcSpeaker` already counts every clock and sends its level in batches of up to 1,024. The card's samples join there:

1. `PcSpeaker.Send` splits its batch at the card's sample boundaries, runs the chip for each and adds its level.
2. A read of `388h` or a write to either port sends the batch first, so every sample due before the access has been
   made. What it changes is heard from the next sample. The timers count four and sixteen samples, so whole samples
   are enough for them too.
3. The Tandy's `Tandy1000Sound` does the same with its own batches of dots.
4. The chip runs also when nobody listens. `Tandy1000Sound` sends silence without reading its level when `sound` is
   off, and the card's timers must not stop with it.
5. A reset sends the batch, then clears the chip. The PC and the AT reach the card through `PcCards`, but
   `Tandy1000Bus` names its cards itself, in `In`, `Out` and `Reset`. It also passes all 16 bits of a port, so the
   card masks them to ten, as the serial card does.

So `PcBus` needs nothing from the card each clock, the adapters can still sleep, and a machine without the card pays
one null check a batch. One trap is there today: `PcBus.ReadPort` wakes the adapters but doesn't catch them up first,
as `WritePort` does. The card doesn't depend on it, since it follows the speaker's clocks.

While every envelope is silent and no key is down, the chip only moves its counters.

### Port timing

The bus's own wait states make the driver's waits come out right, and the card adds none. A test measures the driver's
6 and 35 reads against the 12 and 84 clocks on the 8 MHz AT. That is the close one, where the bus cycles of 35
reads take at least 26 µs and 23.5 are needed. An 8088's `IN` takes nine clocks with its wait, so even on the SX at
7.16 MHz they take 44 µs. A write that comes too soon still takes effect, as in `Ym2413`, since no document says what
the chip does with it.

## Proposed decisions

1. **One option, `soundCard`, with `none` and `adlib`.** `none` is the default, as the machines didn't come with one,
   and nothing that runs today changes. A name for the slot, not a yes or no, leaves room for a Sound Blaster.
2. **`sound` keeps its meaning**: `off` silences the card too.
3. **The card and the speaker are mixed into one output**, although the real ones are separate. The real balance was a
   knob, so there is no right value. It is one slot's loudest wave as high, peak to peak, as the speaker's. Nine
   channels at their loudest would pass the output's limit, but real songs don't come near: of three of the Juke Box's,
   the loudest reaches 65% of it, and Ad Lib's test tune 28%.
4. **Only `388h`.** That is what Ad Lib's programs use when they aren't told otherwise. The 1990 card has places for
   three other addresses, which can become an option when a program needs one.
5. **The YM3812 is designed from Yamaha's manual, then checked against ymfm** (BSD-3-Clause), which
   THIRD-PARTY-NOTICES credits for the YM2413 and the YM2151. What it teaches about this chip is added there. The same
   gaps are likely: the noise, the drums' phases, and the precision of the sums. Nuked-OPL3 and DOSBox's cores are
   LGPL and GPL, and are never read.
6. **No interrupt.** The jumper is left off, as Ad Lib's driver doesn't need it. The timers count whole samples, so a
   later option could work out when the next interrupt comes and still run the chip in batches.
7. **The filter is modeled**, in the card and not in the chip: two second-order steps a sample, with coefficients
   fitted to the loss of the circuit's four poles. The usual bilinear ones, matched at the cut, won't do, as the cut
   is too near half the sample rate: they lose 27 dB at 20 kHz, where the circuit loses 10. Once the chip has been
   silent for 32 samples, nothing that 16 bits could show is left in the filter: it is cleared and both steps are
   skipped. The chip's counters go on.
8. **No Sound Blaster, OPL3, AdLib Gold or Micro Channel card here.** They can reuse the chip.

## Phases

Each of phases 1 to 3 is one pull request.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Documents | Answer the [questions](#questions-for-phase-0). Yamaha's manuals, Ad Lib's guide, manual and disks, and the schematic are in the plans repository already | Each question has a cited answer, or is recorded as unknown with the choice made |
| 1. The chip | `Ym3812`, with tests written from the manual before ymfm is opened | The [chip's tests](#tests) pass; a benchmark in `tests/Retrocore.Perf` gives its cost |
| 2. The card | `AdLibCard`, the mixing, and the option on `PcMachine`, `AtMachine` and `Tandy1000Machine` | Ad Lib's test finds the card on all four models, and says that it isn't there without it; the Juke Box plays a song; the machines without the card run as fast as before |
| 3. Clients | `soundCard` in the launches, the machine catalog, VS Code and the Desktop; a row in the hardware view with the voices in use; names for the ports and registers in the SDK's headers for `ibmpc` and `tandy1000`, and a sample that plays a tune; the guides | A project started from VS Code plays its tune; the plan's lasting facts are in the guides and this document is deleted |

The VGA plan being written at the same time also changes `PcCards`, the machine options and the catalog. Whichever
comes second merges the other's change; the ports don't collide.

Phase 3 touches lists that are easy to miss, most of which other tests check:

- the machine catalog, `extension/src/machines.ts`, its exact lists in `extension/src/test/machines.test.ts`, and the
  launch options in `extension/package.json`;
- `addedHardwareOptions` in `extension/src/hardware.ts`, without which a saved machine wouldn't start afresh when the
  card is added or taken out;
- `ExpansionCatalog.cs` in the Desktop, which lists the Tandy's hard disk card today;
- the sound's label in `extension/src/display.ts`, which names only the speaker on the PC, and the built-in sound on
  the Tandy;
- the hardware rows in `tools/Test-IbmPcDap.mjs` and `tools/Test-Tandy1000Dap.mjs`.

## Tests

- **From the manual, for the chip:** every attack and decay time of table 3-6; table 3-5's attenuation; the pitch of
  table 3-7's notes; the four waves; each feedback; the vibrato's and the tremolo's depth and speed; each drum's slot;
  both timers to the sample, with their masks and reset, also with `sound` off; and the speech mode.
- **From the schematic, for the card:** the ports at `388h` and `389h` and at none of the other 1,022; the reset; and
  the loss at the filter's own output, within 1 dB of the four poles' up to 15.4 kHz and within 3 dB at 20 kHz.
- **Ad Lib's own programs, for the card:** `TEST.EXE` on the 5150, the AT at both speeds, and both Tandys, and
  without the card on the 5150 and the SX. Then `SOUND.COM` with `TEST1.COM`. The tests check the
  tune's first notes, their beat and how loud it is. The Juke Box was played by hand on the 5150, the 6 MHz AT and
  both Tandys.
- **Against MAME**, whose `adlib` card fits its `ibm5150`, `ibm5170` and `t1000sx`: the same notes in a recording of
  the test program. The 5150's matched: the same notes, and each octave's share of the sound within 0.4 dB
  to 9.6 kHz. MAME runs only as a program.
- **Speed:** the Desktop's `--benchmark` on the PC, the AT and the Tandy 1000 SX, before and after without the card,
  and then with it silent and with nine voices. `tests/Retrocore.Perf` has no case for these machines, so phase 1 adds
  one for the chip alone. The Desktop's PGO corpus doesn't include them either, so no training is expected, and the
  summary says so.

What stays unproven is how close the sound is to a real card. No recording or capture of one was found, so the guide
will say that it rests on Yamaha's manual, ymfm and the schematic of a reproduction of the 1990 card.

## Questions for phase 0

The schematic answered the questions about the wiring, and Ad Lib's *Programmer's Manual* [9] settled that programs
have no use for a read of `389h`. These are left, and none of them holds up the work:

1. What does a read of `389h` give all the same? The card passes it to the chip [8]. Yamaha's manual says not to use
   it (table 2-1), and Ad Lib's that it can't be read (page 40). The choice is `FFh`.
2. What are the status's bits 0 to 4? Neither manual says ([1], page 23; [9], pages 40 to 42). ymfm has 1 in bits 1 and
   2, and the chip follows it.
3. Did the 1987 card have the 1990 one's filter? To a program the two look alike, but Ad Lib's manual says nothing of
   the output. The choice is yes.

Where Ad Lib's manual and Yamaha's differ, Yamaha's counts. Ad Lib's has three slips:

- Page 47 gives the total level as (63 - TL) × 0.75 dB, which is the wrong way around. Page 22 has it right.
- Page 40 swaps the start bits of the two timers. Bit 0 starts timer 1, as Ad Lib's own test program shows.
- Page 49 describes the waves but not the bit of register `01h` that turns them on, and page 41 has programs clear the
  whole register.

## Later

- The Sound Blaster (1989), which has the same chip at the same ports, with sampled sound besides.
- MSX-AUDIO, whose Y8950 is a YM3526 with sampled sound.

## Documents and disks

In the plans repository's `RetroCore/assets`, with their sources in each folder's README.

1. `docs/adlib/yamaha-ym3812-application-manual.pdf`: *YM3812 FM Operator Type-L (OPLII) Application Manual*, Yamaha,
   June 1994. The scan's text is poor, so read the pages.
2. `docs/adlib/yamaha-ym3812-data-sheet.pdf`: the YM3812's data sheet.
3. `docs/adlib/yamaha-ym3014b-data-sheet.pdf`: the converter's, March 1994.
4. `docs/adlib/adlib-music-synthesizer-card-user-guide-1987.pdf`: Ad Lib's *Music Synthesizer Card and Juke Box
   Playback Program, User Guide*, 1987.
5. `ibmpc-media/adlib-jukebox-150.img`: the Juke Box 1.5 of 1989, with `SOUND.COM` 1.51, `TEST1.COM` and songs.
6. `ibmpc-media/adlib-jukebox-164.img`: the Juke Box 1.64 of 1991, with `TEST.EXE` 1.6.
7. `ibmpc-media/adlib-composer-151.img`: Visual Composer 1.51, and `adlib-demo-1987.zip`: the demo of 1987.
8. `docs/adlib/adlib-1990-reproduction-schematic.pdf`: *Reproduction AdLib Sound Card, OPL2, Circa 1990*, © 2017 Eric
   Schlaepfer, [schlae/adlib](https://github.com/schlae/adlib), licensed under [CC BY
   4.0](https://creativecommons.org/licenses/by/4.0/). Jeremy agreed to its use, with credit, on 2026-12-27. It is
   `Adlib.pdf` of commit `55f137e8`. Phase 2 credits it in THIRD-PARTY-NOTICES and in the card's class remark, for the
   card's wiring and its filter.
9. `docs/adlib/adlib-programmers-manual-1987.pdf`: Ad Lib's *Music Synthesizer Card, Programmer's Manual*, 1987, from
   Jeremy. It has the sound driver's functions (pages 15 to 31), the card's registers (37 to 50), and the layouts of
   the `.INS` and `.ROL` files (63 to 67), which phase 3's sample can use.
