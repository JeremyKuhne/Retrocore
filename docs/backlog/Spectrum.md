# Backlog: the ZX Spectrum computers

Status: **started, 2026-12-25.** Jeremy asked for the Spectrum machines. The 16K, 48K, 128 and +2 run, in
[`Retrocore.Machines.Spectrum`](../../src/Retrocore.Machines.Spectrum), and [their guide](../Spectrum.md) says how to use them. The
[decisions](#decisions) and the [phases](#phases) go ahead as written unless he changes them.

Sinclair's Spectrum (1982) is a Z80, a ROM, RAM and one custom chip, the ULA, which makes the picture and shares the
first 16K of RAM with the Z80. The Spectrum+ (1984) is the same board in a better case. The 128 (1986) adds banks of
RAM, a second ROM and a sound chip; Amstrad's +2 (1986) is a 128 with a cassette recorder in its case, and its +2A and
+3 (1987) are a new board with four ROMs, more ways to arrange the RAM and, in the +3, a floppy disk drive.

## Decisions

1. **The order is the 48K, then the 128 and +2, then the +2A and +3**, each a superset of the one before.
2. **One machine id, `spectrum`**, with the computer as its `model`: `48k` by default, and `16k`, `128k`, `plus2`,
   `plus2a` and `plus3`. The Spectrum+ is a `48k`: its keyboard's extra keys, which each close two of the
   Spectrum's contacts, are there on every model.
3. **The British ROMs**, 50 Hz. The Spanish 128, the Timex machines and clones are left out.
4. **Issue 3 of the 48K board**, one of the two the service manual is mostly about, where issues differ.

## The hardware

From the *Servicing Manual for ZX Spectrum*, by its section numbers, and the ROM's disassembly.

| Part | What it does | In Retrocore |
| --- | --- | --- |
| CPU | A Z80A at 3.5 MHz, a quarter of the ULA's 14 MHz crystal (5.1). The ULA stops its clock while it reads the RAM that the CPU is about to use (3.8) | `Retrocore.Cpu.Z80`, `SpectrumMachine` |
| Memory | 16K of ROM, 16K of RAM at `$4000` shared with the ULA, and on the 48K 32K more at `$8000` (4) | `SpectrumBus` |
| Video | 256 by 192 dots, with two colours of 15 in each square of eight by eight, and a border (5.2) | `SpectrumUla` |
| Interrupt | The ULA's, 50 times a second (3.7) | `SpectrumUla` |
| Port `$FE` | Any even port: the border, tape output and loudspeaker written; the keyboard and the tape input read (5) | `SpectrumBus` |
| Keyboard | Eight half-rows of five keys, on A8 to A15 and D0 to D4 | `SpectrumKeyboard` |
| Sound | The loudspeaker, on the tape's pin (5.4.3) | `SpectrumAudio` |

The manual says that the ULA stops the clock but not when, nor how many T-states a line, a frame or an interrupt has. Those were
measured with programs run on MAME, twice: once while the machine was written and once again, from the manual and MAME's
traces alone, by an agent that had seen neither the code nor the first results. Both gave:

- 224 T-states to a line, 312 lines to a frame, and an interrupt 32 T-states long that starts it.
- From T-state 14335 on, in the first 128 T-states of each of 192 lines, an access to the shared RAM waits 6, 5, 4, 3,
  2, 1, 0 or 0 T-states by its place in each eight. Opcode fetches, reads and writes wait once, as they start; an
  internal T-state waits by the address left on the bus.
- A port's cycle waits once, in its second T-state, if the port is the ULA's, and before its first if its address is
  one of the shared RAM's; a port that isn't the ULA's at such an address waits in all four.
- A port that nothing answers reads the ULA's reads: bitmap, attribute, bitmap, attribute in four of every eight
  T-states from 14338, and `$FF` otherwise.

The border's colour changes in steps of eight dots, and flashing squares change every 16 frames, measured once.

## The 128 and +2

From the *Spectrum 128 Service Manual*, by its section numbers, and the *comp.sys.sinclair* FAQ's 128K reference.

- The clock is 3,546,894 Hz, a line has 228 T-states and a frame 311 lines. The RAM's waits start at T-state 14361, in
  the 48K's pattern. The interrupt's 36 T-states are in neither document: MAME's traces show them.
- A write to a port with A1 and A15 at 0, such as `$7FFD`, sets the bank register: the page at `$C000`, the screen's
  page (5 or 7), the ROM, and the lock that keeps it all until a reset. The manual's logic clocks it on a read too, so
  a read writes what is on the bus (4.12.11). The FAQ says that a read does nothing special.
- The odd pages are the ULA's, by the FAQ and by MAME. The manual says pages 4 to 7. A port's address counts as shared
  when an odd page is at `$C000`.
- The AY-3-8912 answers ports with A15 at 1 and A1 at 0: `$FFFD` chooses and reads a register, `$BFFD` writes it. The
  loudspeaker's pin and the chip are mixed through 68K and 39K resistors (table 5.2).

## Checked against MAME

`SpectrumOracleTests` runs MAME's `spectrum` next to this machine. They take the same instructions at the same
T-states for the ROM's first 3 seconds, and for 1.2 seconds of `SpectrumInstructionProgram`, which runs nearly every
instruction of the Z80 in and on the shared RAM, with the refresh address in it and out of it. Their pictures are the
same after the ROM starts, and with a border and attributes that change all through the frame. MAME times an
instruction with a prefix that does nothing otherwise than the same one without it, so the program leaves those out.

The 128 matches `spec128` in the same way, and the +2 `specpls2` as its ROM starts, but for three things in which this
machine follows the documents. The tests allow for the first two, and leave the border out of the changing picture's comparison.

- MAME's picture starts 2 T-states later after the interrupt.
- MAME ends a write to the bank register up to 6 T-states sooner while the picture is drawn.
- MAME's border changes about a T-state away from this machine's.

## Tapes, snapshots and joysticks

- `SpectrumTape` is a `.tzx` tape's blocks, or a `.tap`'s as the same standard blocks. `SpectrumTapeSignal` plays them
  as the *TZX Format* 1.20 says. A tape with a CSW recording in it (block `$18`) is refused.
- The Spectrum can't start a recorder. `SpectrumCassette` starts itself when a program with interrupts off reads port
  `$FE` 64 times in a tight loop, and stops 1.2 seconds after the last such read, or at a block that says to.
- `SpectrumTapeListener` turns what the ROM's SAVE writes back into blocks. Other ways of writing are not kept.
- Of 27 programs tried from MAME's `spectrum_cass` list, 25 load on the 48K and reach their menu or first screen.
  *Castlevania* loads on the 128, which it needs, and *Shadow of the Unicorn* needs the Mikro-Plus, which isn't modelled. All 18 of its cartridges start.
- `SpectrumSnapshot` reads `.sna` files, and versions 1 to 3 of `.z80` files, of a 16K, 48K, 128 or +2.
- A Kempston interface answers ports with A5 to A7 at 0. Sinclair and cursor interfaces press number keys.

## Phases

1. **The 16K and 48K.** Done: see above.
2. **Tapes and snapshots.** Done: see [the guide](../Spectrum.md#tapes).
3. **Launch and debug** in VS Code and the Desktop. Done.
4. **The 128 and +2**: RAM and ROM banks at port `$7FFD`, the AY-3-8912, and their timing. Done.
5. **The +2A and +3**: port `$1FFD`, the four ROMs, the printer port, and the +3's disk drive with the uPD765 (`Upd765`).
6. **The ROM as source**, and Spectrum BASIC's language and debugging.

The Interface 1 and its Microdrives are not planned: Amstrad's permission for the ROMs doesn't cover its ROM.

## Documents

In the plans repository, `RetroCore/assets/docs/spectrum`; its `README.txt` says where each came from. The first is the
one the machine follows.

- *Servicing Manual for ZX Spectrum*, with the schematics, and the service manuals of the 128 and the +2A and +3
- Sinclair's *ZX Spectrum BASIC Programming*, and the +2's and +3's manuals
- *The Complete Spectrum ROM Disassembly*, by Ian Logan and Frank O'Hara
- The TZX format's description

The ROMs are in `RetroCore/assets/spectrum-roms`, and MAME's cassettes, cartridges and +3 disks in
`RetroCore/assets/spectrum-media`. Amstrad, which has the copyright of the ROMs, lets emulators carry them with their copyright messages
if nothing is charged for them; `amstrad-rom-permissions.txt` has its words.
