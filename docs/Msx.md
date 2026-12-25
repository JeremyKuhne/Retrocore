# MSX

MSX is a standard that many makers built from 1983: a Z80, a TMS9918A, an AY-3-8910 and Microsoft's MSX BASIC, wired
alike, so that a cartridge or tape runs on all of them. Retrocore's is the Spectravideo SVI-728 (1984), a plain MSX with
64 KB, built from the schematics in its *Service and Technical Manual*.
[`MsxMachine`](../src/Retrocore.Machines.Msx/MsxMachine.cs) runs it. [The backlog](backlog/Msx.md) has what comes next:
bank-switched cartridges, disks, BASIC debugging and more models.

## The ROM

The SVI-728 needs its 32 KB ROM, the BIOS and MSX BASIC 1.0: MAME's `svi728` set, whose file is `728bios.rom`. The
launch looks in `romDirectory`, else `RETROCORE_MSX_ROMS`, else the cache's `msx-roms/extract`, there or in its `svi728`
folder. The SDK has no source for it, so without the file the launch is refused.

## Launching

`"machine": "msx"` starts it, as Start Machine and the Desktop's machine list do.

| Option | What it does |
| --- | --- |
| `model` | `svi728`, the default and only one |
| `video` | `ntsc` (the default), the TMS9918A at 60 Hz, or `pal`, the TMS9929A at 50 Hz |
| `cartridge` | A `.rom` or `.bin` image of up to 64 KB, without bank switching |
| `cassette` | A `.cas` tape or a `.wav` recording |
| `fastCassette` | Runs as fast as it can while the tape's motor is on; `false` plays it at its own speed |
| `printer` | One of the [printers](Printers.md) on the parallel port |
| `sound` | `speaker` (the default) or `off` |
| `controllers` | `false` leaves the joysticks to the display's keys |
| `bootSeconds` | How long the ROM runs before a program loads: 6 seconds, which takes BASIC to its prompt, or 0 with no program |

A program or source file goes in RAM at `$C000` unless it says otherwise. BASIC keeps the RAM at `$8000`-`$FFFF` in the
memory map and its own work area above about `$F380`, so a program there can call the BIOS, whose ROM stays at
`$0000`. A project targets it as `msx`, in the `bare` environment.

## Cartridges

The BIOS looks for `AB` at `$4000` and `$8000` and starts the program whose address follows. An image doesn't say where
it goes, so its header decides: `$8000` for one of up to 16 KB that starts there, `$0000` for one with a header 16 KB in
and none at its start, or of more than 48 KB, and `$4000` for the rest. Cartridges of more than 64 KB, and smaller ones
that switch banks, don't run yet. A cartridge can go in or out while the machine runs; it starts at the next reset
([CartridgeSlots.md](CartridgeSlots.md)).

## Tapes

A tape moves only while the BIOS runs its motor, so it is loaded by typing one of these:

| Written with | Loads with |
| --- | --- |
| `CSAVE"NAME"` | `CLOAD`, then `RUN` |
| `SAVE"CAS:NAME"` | `RUN"CAS:"` |
| `BSAVE"CAS:NAME",...` | `BLOAD"CAS:",R` |

A `.cas` file has the bytes of each block after an 8-byte marker, `1F A6 DE BA CC 13 7D 74`, that stands for the
block's leader. Opening one on the Desktop types the command for the tape's first file. It plays at 1200 baud;
what BASIC saves is recorded at 1200 or 2400 baud, as `SCREEN,,,1` or `SCREEN,,,2` sets.

## The keyboard and joysticks

Keys type their characters. The others are:

| PC | MSX |
| --- | --- |
| Pause | STOP, which pauses a BASIC program |
| Ctrl+C | CTRL+STOP, which breaks it |
| End | SELECT |
| Insert, Delete, Home, Tab, Esc, arrows | The same |
| F1 to F10, or VS Code's buttons | F1 to F10 |
| Ctrl+letter | CTRL with the letter; Ctrl+L is CLS. H, I, J, K, M, R and X have the codes of BS, TAB, RETURN, HOME, RETURN, INS and SELECT, and press those keys |

Each key is held for three frames and let go for three, because the BIOS scans the keyboard at every third interrupt.
GRAPH, CODE and CAPS LOCK can't be typed yet. The first game controller is joystick 1 and the second joystick 2, and the
display's keys can be either.

## The machine

- **The Z80** runs at 3.579545 MHz. Each opcode fetch gets one wait clock.
- **Slots:** the 8255's port A picks one of four for each 16 KB of memory: 0 is the ROM, which repeats at `$8000`, 1 the
  RAM, 2 the cartridge and 3 the expansion bus, which is empty. The debugger shows the memory the Z80 sees.
- **Ports:** the printer at `$90`-`$91`, the video at `$98`-`$99`, the AY-3-8910 at `$A0`-`$A2` and the 8255 at
  `$A8`-`$AB`.
- **Sound:** the AY-3-8910, and the 8255's bit that clicks for a key.

## How it is checked

`MsxOracleTests` match MAME 0.289's `svi728` instruction for instruction, with T-states and registers, for the first
1.6 seconds, and dot for dot on BASIC's screen and six cartridges' at 7.9 seconds. MAME's picture runs on a rounded
clock, which later moves an interrupt by an instruction. `MsxRomTests` type, save and load programs in BASIC, and
`MsxDebugTargetTests` load tapes as the Desktop does.
