# The Dragons

Dragon Data's Dragon 32 of 1982 and Dragon 64 of 1983 follow the same Motorola reference design as Tandy's Color
Computer, so Retrocore runs them as a [`CocoMachine`](../src/Retrocore.Machines.Coco/CocoMachine.cs) on boards of
their own ([`CocoBoard`](../src/Retrocore.Machines.Coco/CocoBoard.cs)). So it does the Dragon 64 that Tano made for
the United States, and Eurohard's Dragon 200 of 1985. This guide covers what differs from the [Color Computer 1 and
2](Coco.md#the-coco-1-and-2): the rest, from the SAM and the VDG to the joysticks and sound, is theirs. The Dragon
200-E, disks, and debugging in the Dragon's BASIC are [planned](backlog/CocoCompatibles.md).

## Starting one

Start Machine and the Desktop list **Dragon 32**, **Dragon 64**, **Tano Dragon 64** and **Dragon 200**. In a launch
each is `"machine": "dragon"`, with a `model`:

| `model` | Machine | MAME's set |
| --- | --- | --- |
| `dragon64`, or none | Dragon 64 | `dragon64`: `d64_1.rom`, `d64_2.rom` |
| `dragon32` | Dragon 32 | `dragon32`: `d32.rom`, or `dragon_data_ltd_1-0.ic18` and `dragon_data_ltd_1-1.ic17` |
| `tano64` | Tano Dragon 64 | `tanodr64`: `tano_1.ic18`, `tano_2.ic17`, or `d64_1.rom` and `d64_2.rom` in older sets |
| `dragon200` | Dragon 200 | `dragon200`: `ic18.rom`, `ic17.rom` |

The set comes from `romDirectory`, `RETROCORE_DRAGON_ROMS` or the cache's `dragon-roms/extract`: the files themselves,
or the set's own folder. The SDK has no source for them yet, so there is no build to run without the dumps, and `roms`
`sdk` is refused.

| Option | On a Dragon |
| --- | --- |
| `ramKilobytes` | On the Dragon 32, 32, the default, or 64. The others have 64. |
| `artifacts` | On the Tano, which is NTSC, as on the Color Computer. |
| `cpu` | `6809`, the default, or `6309`. |
| `cassette`, `fastCassette` | A `.cas` tape or a `.wav` recording, as on the Color Computer. `CLOAD` loads a BASIC program and `CLOADM` machine code; `EXEC` starts one that does not start itself. |
| `cartridge`, `autostart` | A ROM image of up to 16 KB, or a `.dgn` file. |
| `sound` | `speaker` or `off`. |

The Color Computer's options for its ROM versions, video chip, disk controller, RS-232 Pak, Multi-Pak and serial port
are refused, as are `disks` and, on a PAL Dragon, `artifacts`. A program's `source` or `program` loads at `$3000` by
default, once BASIC has started, and debugs as on the Color Computer; ROM code shows as disassembly.

The keys are the Color Computer's: **Escape** for BREAK, **Home** for CLEAR, and **Ctrl+F12** or **Ctrl+Break** for
RESET.

## What differs

| Part | Dragon |
| --- | --- |
| Clock | 0.889 MHz, a sixteenth of 14.218 MHz. That is the Dragon 64's crystal, and MAME's for both; the 32's drawing says 14.32 MHz. The Tano's is the Color Computer's, 0.895 MHz. |
| Field | 312 lines, about 50 a second. The board stops the VDG's clock for 25 lines starting 24 lines after field sync falls, and for 25 more as it rises, and PIA 0 gets no line pulses then. The Tano has the Color Computer's 262. |
| Artifact colors | None but on the Tano: 256-dot graphics show their dots, as artifact colors depend on NTSC. |
| ROM | 16 KB at `$8000-$BFFF`, Microsoft's Extended Color BASIC with other addresses and tokens. |
| Keyboard | The digits are on PIA 0's PA0 and PA1 and the letters on PA2 to PA5, in the Color Computer's columns. |
| RAM strap | PIA 1's PB2 reads low on a Dragon 32. On the others it selects the ROM. |
| Printer | A Centronics port in place of the Color Computer's serial port. |
| Serial port | None on a Dragon 32, and a 6551 at `$FF04-$FF07` on the others. |

**The Dragon 64's board.** Its 6551 takes the addresses where A2 is high in `$FF00-$FF1F`, where a Dragon 32 repeats
PIA 0, and its interrupt drives IRQ. In `$FF20-$FF3F` PIA 1 answers only where A2 is low. PIA 1's PB2 chooses between
two 16 KB ROMs at `$8000`: high, as from reset, the BASIC a Dragon 32 has, with fixes, and low a second one, the same
BASIC to run at `$C000`.

**The 64K mode.** `EXEC 48000`, or `EXEC` alone after power on, copies the second ROM to RAM at `$C000-$FEFF` and runs
it there in the SAM's all-RAM map, with a blue cursor, keys that repeat, and 41,241 bytes free. RESET stays in it. A
cartridge's ROM isn't there in this mode.

**The serial port.** `POKE &H3FF,1` sends `LLIST` and `PRINT #-2` to it in place of the printer port, at 1200 baud,
eight bits, no parity and two stop bits until a program changes them: `&HFF07` has the rate, the bits and the stop
bits, and `&HFF06` the parity. It is the `serial` device: **Record to...** names its file, and what the host sends
goes in while the program has DTR on. The ROM turns DTR on only while it waits for a character, and sends with it off.
Rockwell's data book has that stop the 6551's transmitter, and Synertek's has it stop only the receiver and the
interrupts; the board has Synertek's part, and
[`Acia6551.TransmitterNeedsDtr`](../src/Retrocore.Machines.Chips/Acia6551.cs) tells them apart.

**`DLOAD` can't work.** It and `DLOADM` ask the other end for a file and always end in `?IO ERROR`: in all the ROMs,
the Dragon 200-E's too. The code is the Color Computer's, which takes a clear zero flag from the serial input routine
as a timeout. The Dragon's routine, `SERIN`, returns the flags it was called with, and in a block's loop that flag is
clear. With the flag set on the way in, by an instruction patched into empty ROM, the same machine loads a program.

**The printer.** PIA 0's port B, which strobes the keyboard's columns, carries the character, PIA 1's PA1 strobes it,
inverted, PB0 is busy and CA1 the acknowledge. `LLIST` and `PRINT #-2` go to the `printer` device: name its file with
**Record to...** in Retro Devices. PA1 shares its port with the DAC, on PA2 to PA7, so `SOUND` and `PLAY`, which set
its middle level as they work, print stray characters. So the board's drawing and the ROM have it, with nothing
between them to stop it.

**Cartridges.** A `.dgn` file is a cartridge's ROM after a 16-byte header: `$A1`, a name of eight characters, `$02`,
two zeros, then the load and start addresses, high byte first. No specification was found; that is what the eight in
TOSEC's set of 2012 have, all for `$C000`. A file without the `$A1`, or for another address, is refused.

**Tapes.** The two machines' tapes have the same blocks. More than half of TOSEC's `.cas` files for the Dragon have
had a leader cut to a byte or two, or none, which no ROM could read in real time; the recorder plays whole ones in
their place ([the Color Computer's cassette](Coco.md#the-coco-1-and-2)).

## Sources and checks

*Inside the Dragon* (Smeed and Sommerville, 1983), the *Dragon 64 Supplement* and Dragon Data's drawings SA2120 and CD
41505 are the design's sources. No drawing of the Tano was found: its clock is MAME's, and the rest follows from NTSC.
[the plan](backlog/CocoCompatibles.md#documents-and-dumps) lists them all.
[`DragonMachineTests`](../tests/Retrocore.Tests/DragonMachineTests.cs) checks the Dragon 32's board without a ROM, and
BASIC, printing and tapes with one, and [`Dragon64MachineTests`](../tests/Retrocore.Tests/Dragon64MachineTests.cs)
does the others', with the 64K mode and the serial port;
[`CocoOracleTests`](../tests/Retrocore.Tests/CocoOracleTests.cs) compares its screens with MAME's; and
[`DragonDebugTargetTests`](../tests/Retrocore.Tests/DragonDebugTargetTests.cs) covers the launch, and loads a tape and
starts a cartridge from TOSEC's set. Chuckie Egg and Donkey King load from their tapes, and Chuckie Egg's title screen
and Donkey King's first menu show (2026-12-22, by eye).