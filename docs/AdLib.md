# The Ad Lib card

Ad Lib's Music Synthesizer Card of 1987 gives a PC nine voices of FM sound, or six voices and five drums. Most DOS
games of the late 1980s and early 1990s with music for a sound card can use it. The IBM PC, the PC XT, the PC AT and its clone, the Tandy 1000
and the 1000 SX take it. The PCjr has no slot for it.

## Launching

`"soundCard": "adlib"` in a launch puts the card in a slot, as **Sound card** does in Start Machine and in the
Desktop's settings. `none` is the default, as no machine came with one. The card is heard with the machine's own
sound, and `sound` `off` turns both off. The hardware view says how many of its voices are playing.

The card needs no driver in DOS: a program finds it by its timers. Some programs use Ad Lib's own sound driver,
though, and need its `SOUND.COM` run first. A game may want to be told to use the card, in its setup or on its command
line.

## Programming it

The SDK's `<machines/ibmpc/adlib.inc>` names the ports, the registers and their bits, for the PC, the AT and the Tandys.
[`sample/adlib`](../sample/adlib) looks for the card and plays a tune with them, and a project's target puts the card
in with its own options:

```json
"pc": { "machine": "ibmpc", "environment": "bare", "options": { "soundCard": "adlib" } }
```

After it writes a register's number, a program must give the chip 12 of its clocks, 3.4 microseconds, and after a
value 84, 23.5 microseconds. Ad Lib's driver reads the status 6 times and 35 times, which is long enough on all of
these machines. A write that comes too soon still takes effect here; no document says what the real chip does with it.

## The hardware

| Part | How it works | Class |
| --- | --- | --- |
| Ports | `388h` writes the number of a register and reads the status; `389h` writes the register and reads `FFh`. The card decodes ten bits | `AdLibCard` |
| Chip | Yamaha's YM3812 at 3.58 MHz, a quarter of the crystal's 14.31818. It makes 49,716 samples a second | `Ym3812` |
| Converter | A YM3014B, with a 10-bit mantissa and a 3-bit exponent | `FmConverter` |
| Filter | Four poles that cut from 15.4 kHz, in two digital steps fitted to the circuit's loss. The usual bilinear ones would lose 27 dB at 20 kHz, where the circuit loses 10 | `AdLibCard` |
| Interrupt | The chip's interrupt needs a jumper to reach IRQ 2, 3 or 5, and here it is left off. Ad Lib's driver runs from the PC's timer | |

The chip runs in batches, a sample every 288 dots of the crystal, inside the machine's own sound (`PcSpeaker` and
`Tandy1000Sound`). It catches up before a program reads the status or writes a port, and before the sound is sent, so
its timers are right whether or not anyone listens.

The real card has a jack and a volume knob of its own, so there is no right balance with the speaker. Here one
operator's loudest wave swings as far as the speaker's. Nine loud voices could pass the output's limit, but real songs
don't come near.

### What it rests on

- **The chip** is designed from Yamaha's application manual, which gives its tables of pitch, level, attack and decay.
  What the manual leaves out, such as the noise and the drums' phases, follows Aaron Giles's
  [ymfm](https://github.com/aaronsgiles/ymfm) (BSD-3-Clause), and in two places the chip follows it against the manual.
  `Ym3812`'s remarks and entry 35 of THIRD-PARTY-NOTICES list them.
- **Ad Lib's manual** counts less than Yamaha's where they differ. It has the level's formula the wrong way around (page
  47) and swaps the timers' start bits (page 40). It describes the waves (page 49) but not the bit of register `01h`
  that turns them on.
- **The card** is the 1990 one, from Eric Schlaepfer's schematic of a reproduction. No schematic of the 1987 card was
  found. To a program the two look alike, but the first may have had another filter. Two small RC stages that take less
  than 1 dB below 20 kHz, the capacitors that stop DC and a transistor that seems to mute the start are left out.
- **Its sound** hasn't been compared with a real card, as no recording or capture of one was found. MAME's card plays
  the same notes in Ad Lib's test tune, and each octave's share of the sound is within 0.4 dB up to 9.6 kHz.
- **Unknown:** what the real card gives for a read of `389h`, and why the status's bits 1 and 2 read 1, as ymfm has
  them.

### Tests

`AdLibCardTests` boots DOS and runs Ad Lib's own `TEST.EXE`, and `SOUND.COM` with `TEST1.COM`, on every one of the
machines, with the disks of the plans repository's `RetroCore/assets/ibmpc-media` (`RETROCORE_IBMPC_MEDIA`) and
`tandy1000-media` (`RETROCORE_TANDY1000_MEDIA`).

## Not here

The card's three other addresses, `218h`, `288h` and `318h`, need a trace cut and a jumper. The interrupt needs a
jumper too. As the timers count whole samples, an option for it could work out when the next one comes and still run
the chip in batches. The Sound Blaster, which has the same chip at the same ports, is a card of its own.

## Documents

In the plans repository, `RetroCore/assets/docs/adlib`; its README says where each came from.

- Yamaha's *YM3812 FM Operator Type-L (OPLII) Application Manual*, June 1994, and the data sheets of the YM3812 and
  the YM3014B
- Ad Lib's *Music Synthesizer Card, Programmer's Manual*, 1987: the sound driver's functions, the registers, and the
  layouts of `.INS` and `.ROL` files
- Ad Lib's *Music Synthesizer Card and Juke Box Playback Program, User Guide*, 1987
- *Reproduction AdLib Sound Card, OPL2, Circa 1990*, © 2017 Eric Schlaepfer,
  [schlae/adlib](https://github.com/schlae/adlib), [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/)
