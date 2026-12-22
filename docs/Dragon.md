# The Dragon 32

Dragon Data's Dragon 32 of 1982 follows the same Motorola reference design as Tandy's Color Computer, so Retrocore runs
it as a [`CocoMachine`](../src/Retrocore.Machines.Coco/CocoMachine.cs) on a board of its own
([`CocoBoard.Dragon32`](../src/Retrocore.Machines.Coco/CocoBoard.cs)). This guide covers what differs from the
[Color Computer 1 and 2](Coco.md#the-coco-1-and-2): the rest, from the SAM and the VDG to the joysticks and sound, is
theirs. The Dragon 64 and the machines after it, disks, and debugging in the Dragon's BASIC are
[planned](backlog/CocoCompatibles.md).

## Starting one

Start Machine and the Desktop list **Dragon 32**. In a launch it is `"machine": "dragon"`, with `model` `dragon32` or
none. Its BASIC is MAME's `dragon32` set, one file, `d32.rom`, from `romDirectory`, `RETROCORE_DRAGON_ROMS` or the
cache's `dragon-roms/extract`, or the `dragon32` folder in one of them. The SDK has no source for it yet, so there is no
build to run without the dump, and `roms` `sdk` is refused.

| Option | On a Dragon 32 |
| --- | --- |
| `ramKilobytes` | 32, the default, or 64. |
| `cpu` | `6809`, the default, or `6309`. |
| `cassette`, `fastCassette` | A `.cas` tape or a `.wav` recording, as on the Color Computer. `CLOAD` loads a BASIC program and `CLOADM` machine code; `EXEC` starts one that does not start itself. |
| `cartridge`, `autostart` | A ROM image of up to 16 KB, or a `.dgn` file. |
| `sound` | `speaker` or `off`. |

The Color Computer's options for its ROM versions, video chip, artifact colors, disk controller, RS-232 Pak, Multi-Pak
and serial port are refused, as are `disks`. A program's `source` or `program` loads at `$3000` by default, once BASIC
has started, and debugs as on the Color Computer; ROM code shows as disassembly.

The keys are the Color Computer's: **Escape** for BREAK, **Home** for CLEAR, and **Ctrl+F12** or **Ctrl+Break** for
RESET.

## What differs

| Part | Dragon 32 |
| --- | --- |
| Clock | 0.889 MHz, a sixteenth of 14.218 MHz. That is the Dragon 64's crystal, and MAME's for both; the 32's drawing says 14.32 MHz. |
| Field | 312 lines, about 50 a second. The board stops the VDG's clock for 25 lines starting 24 lines after field sync falls, and for 25 more as it rises, and PIA 0 gets no line pulses then. |
| Artifact colors | None: 256-dot graphics show their dots, as artifact colors depend on NTSC. |
| ROM | 16 KB at `$8000-$BFFF`, Microsoft's Extended Color BASIC with other addresses and tokens. |
| Keyboard | The digits are on PIA 0's PA0 and PA1 and the letters on PA2 to PA5, in the Color Computer's columns. |
| RAM strap | PIA 1's PB2 reads low. |
| Printer | A Centronics port in place of the serial port. |

**The printer.** PIA 0's port B, which strobes the keyboard's columns, carries the character, PIA 1's PA1 strobes it,
inverted, PB0 is busy and CA1 the acknowledge. `LLIST` and `PRINT #-2` go to the `printer` device: name its file with
**Record to...** in Retro Devices. PA1 shares its port with the DAC, on PA2 to PA7, so `SOUND` and `PLAY`, which set its middle level
as they work, print stray characters. So the board's drawing and the ROM have it, with nothing between them to
stop it.

**Cartridges.** A `.dgn` file is a cartridge's ROM after a 16-byte header: `$A1`, a name of eight characters, `$02`, two
zeros, then the load and start addresses, high byte first. No specification was found; that is what the eight in TOSEC's
set of 2012 have, all for `$C000`. A file without the `$A1`, or for another address, is refused.

**Tapes.** The two machines' tapes have the same blocks. More than half of TOSEC's `.cas` files for the Dragon have had
a leader cut to a byte or two, or none, which no ROM could read in real time; the recorder plays whole ones in their place
([the Color Computer's cassette](Coco.md#the-coco-1-and-2)).

## Sources and checks

*Inside the Dragon* (Smeed and Sommerville, 1983) and Dragon Data's drawing SA2120 are the design's sources;
[the plan](backlog/CocoCompatibles.md#documents-and-dumps) lists them all.
[`DragonMachineTests`](../tests/Retrocore.Tests/DragonMachineTests.cs) checks the board without a ROM, and BASIC,
printing and tapes with one; [`CocoOracleTests`](../tests/Retrocore.Tests/CocoOracleTests.cs) compares its screens with
MAME's; and [`DragonDebugTargetTests`](../tests/Retrocore.Tests/DragonDebugTargetTests.cs) covers the launch, and loads
a tape and starts a cartridge from TOSEC's set. Chuckie Egg and Donkey King load from their tapes, and Chuckie Egg's
title screen and Donkey King's first menu show (2026-12-22, by eye).
