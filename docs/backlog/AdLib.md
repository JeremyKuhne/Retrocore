# Backlog: the Ad Lib Music Synthesizer Card

Status: **proposed 2026-12-27.** Nothing here is built. Jeremy asked for a plan for the AdLib card on the IBM
compatible machines on 2026-12-27; the proposed decisions below go ahead as written unless he changes them.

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

| Part | Facts |
| --- | --- |
| Ports | `388h` writes the chip's address register and reads its status, and `389h` writes the register. Ad Lib's driver [5] and its test program [6] use these unless their `p` option names another base port |
| Collisions | None with a card that Retrocore has. IBM lists `380h`-`38Fh` for its SDLC adapter, which isn't built (the AT's technical reference, "I/O Address Map") |
| Clock | The chip wants 3.58 MHz [2]. The bus has 14.31818 MHz on its OSC pin, and a quarter of that is 3.579545 MHz. That the card divides OSC by four is a [question](#questions-for-phase-0) |
| Interrupt, DMA | No Ad Lib document found says that the card uses either. The driver runs from the PC's own timer, on IRQ 0 [5] |
| Sound | Mono, from the YM3812's serial output through a YM3014B: a 10-bit mantissa and a 3-bit exponent, 16 bits of range [3]. An amplifier, a volume control and a jack follow. It isn't connected to the PC's speaker |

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
| Levels | 0.75 dB steps to 47.25 dB, and a key scale of 1.5, 3 or 6 dB an octave (tables 3-3 to 3-5). Here 1 is 3 dB and 2 is 1.5 dB; the YM2413's manual says the same, but that chip does the reverse, so this one is to be checked too |
| Vibrato, tremolo | 6.4 Hz, 7 or 14 cents; 3.7 Hz, 1 or 4.8 dB, at 3.6 MHz (pages 13 and 20) |
| Drums | Bass drum, snare, tom-tom, cymbal and hi-hat on channels 7 to 9, with the program's own settings (table 3-9) |
| Timers | 80 and 320 µs a count at 3.6 MHz (page 10): 288 and 1,152 clocks. Status bit 6 is the first timer's, 5 the second's and 7 either (page 23) |
| Speech mode | Timer 1 keys every channel on and off (pages 9 and 11) |
| Waiting | A program must leave 12 clocks after an address and 84 after a value, 3.4 and 23.5 µs, or "data integrity cannot be assured" (table 2-2) |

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
there is nothing to round. As far as is known (questions 4 and 5), the card can't interrupt or hold the processor, so
nobody can tell when it runs, as long as it has caught up before a port access and before its sound is sent.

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

The bus's own wait states make the driver's waits come out right, so the card adds none unless its schematic shows
that it does. A test measures the driver's 6 and 35 reads against the 12 and 84 clocks on each machine: the 8 MHz AT
is the close one, where the bus cycles of 35 reads take at least 26 µs and 23.5 are needed. An 8088's `IN` takes nine
clocks with its wait, so even the SX at 7.16 MHz needs 44. A write that comes too soon still takes effect, as in
`Ym2413`, since no document says what the chip does with it.

## Proposed decisions

1. **One option, `soundCard`, with `none` and `adlib`.** `none` is the default, as the machines didn't come with one,
   and nothing that runs today changes. A name for the slot, not a yes or no, leaves room for a Sound Blaster.
2. **`sound` keeps its meaning**: `off` silences the card too.
3. **The card and the speaker are mixed into one output**, although the real ones are separate. The real balance was a
   knob, so there is no right value. The start is one channel's loudest wave as high, peak to peak, as the speaker's.
   Nine such channels would pass the output's limit, so phase 2 listens to real songs and lowers both if they clip.
4. **Only `388h`.** That is what Ad Lib's programs use when they aren't told otherwise. Their `p` options suggest that
   a card at another address existed, but no document found says so.
5. **The YM3812 is designed from Yamaha's manual, then checked against ymfm** (BSD-3-Clause), which
   THIRD-PARTY-NOTICES credits for the YM2413 and the YM2151. What it teaches about this chip is added there. The same
   gaps are likely: the noise, the drums' phases, and the precision of the sums. Nuked-OPL3 and DOSBox's cores are
   LGPL and GPL, and are never read.
6. **No Sound Blaster, OPL3, AdLib Gold or Micro Channel card here.** They can reuse the chip.

## Phases

Each of phases 1 to 3 is one pull request.

| Phase | Work | Done when |
| --- | --- | --- |
| 0. Documents | Answer the [questions](#questions-for-phase-0). Yamaha's manuals, Ad Lib's guide and its disks are in the plans repository already | Each question has a cited answer, or is recorded as unknown with the choice made |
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
- **Ad Lib's own programs, for the card:** `TEST.EXE` with and without the card, on the 5150, the AT at both speeds,
  and both Tandys. Then `SOUND.COM` with `TEST1.COM`, and the Juke Box. Each records the registers written and checks
  that the sound isn't silent.
- **Against MAME**, whose `adlib` card fits its `ibm5150`, `ibm5170` and `t1000sx`: the same port accesses from the
  test program, and the same notes in a recording. MAME runs only as a program.
- **Speed:** the Desktop's `--benchmark` on the PC, the AT and the Tandy 1000 SX, before and after without the card,
  and then with it silent and with nine voices. `tests/Retrocore.Perf` has no case for these machines, so phase 1 adds
  one for the chip alone. The Desktop's PGO corpus doesn't include them either, so no training is expected, and the
  summary says so.

What stays unproven is how close the sound is to a real card. No recording or capture of one was found, so the guide
will say that it rests on Yamaha's manual and ymfm.

## Questions for phase 0

1. Does the card take the chip's clock from OSC divided by four?
2. Which address lines does it decode? If not all ten, the ports are there more than once.
3. Does the bus's RESET DRV reach the chip's reset pin?
4. Is the chip's interrupt pin connected to anything?
5. Does the card hold a cycle with I/O CH RDY?
6. What does a read of `389h` give, and what are the status's bits 0 to 4? The manual marks the first as not to be
   used (table 2-1) and is silent on the rest (page 23).
7. What filter follows the converter, and where does it start to cut?

Until answered, the choices are: yes; all ten; yes; no; no; `FFh`; 0 until ymfm is read, and no filter.

Two documents would answer them:

- **Ad Lib's *Programmer's Manual* for the card.** Web searches name copies, but none has been fetched.
- **A schematic.** None by Ad Lib was found. Eric Schlaepfer's reproduction of the 1990 card
  ([schlae/adlib](https://github.com/schlae/adlib)) has one under CC BY 4.0. That license isn't on the list in
  [AGENTS.md](../../AGENTS.md#reference-material-first-and-license-exposure), so it hasn't been opened and waits for
  Jeremy's decision. If he agrees, the facts it gives are credited.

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
